// Patches: what lets the game update itself by downloading only what changed.
//
// A release's download for a platform is a zip of a few very large files (the
// game is one executable with everything packed inside), and from one release
// to the next almost all of it is the same bytes. So every release also
// publishes, for each platform, the same files cut into pieces:
//
//   Frontline-<platform>.manifest.json   every file in the zip as a list of
//                                        pieces, and where each piece is in the pack
//   Frontline-<platform>.pack            every distinct piece, compressed, end to end
//
// The game (scripts/autoload/updater.gd) reads the manifest of the release it
// is and of the release it wants, keeps the pieces it already has on disk, and
// fetches only the others out of the pack (HTTP range requests). It checks
// every rebuilt file against the SHA-256 in the manifest, and falls back to
// the whole zip if anything is missing or wrong. Any release can be patched
// to any other: nothing is built per pair of versions.
//
// The pieces are cut where the content says so (a rolling hash, "content-
// defined chunking"), not every N bytes, so a file that grows near its start
// still shares everything after the growth with its older self.
//
//   node tools/patch_pack.mjs build ZIP OUT_DIR PLATFORM VERSION
//       writes OUT_DIR/Frontline-PLATFORM.manifest.json and .pack
//   node tools/patch_pack.mjs compare OLD_MANIFEST NEW_MANIFEST
//       prints what updating from one to the other downloads
//
// No dependencies. tests/patch-pack.test.mjs checks it.

import { createHash } from "node:crypto";
import { closeSync, openSync, readFileSync, writeFileSync, writeSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";
import { deflateSync, inflateRawSync } from "node:zlib";

export const FORMAT = 1;
/// Pieces average about this many bytes, and are never under a quarter or
/// over four times it.
export const AVERAGE = 32 * 1024;
/// The game joins two pieces it needs into one request when no more than this
/// much unwanted pack lies between them (updater.gd PATCH_JOIN_GAP): here only
/// so `compare` counts requests as the game would make them.
export const JOIN_GAP = 256 * 1024;

// the rolling hash's table: fixed for ever, since changing it moves every cut
const GEAR = new Uint32Array(256);
{
  let s = 0x9e3779b9;
  for (let i = 0; i < 256; i++) {
    // xorshift32
    s ^= s << 13;
    s >>>= 0;
    s ^= s >>> 17;
    s ^= s << 5;
    s >>>= 0;
    GEAR[i] = s;
  }
}

/// Where to cut `data`: the end offset of each piece, in order.
export function cuts(data, average = AVERAGE) {
  const min = average >> 2;
  const max = average << 2;
  const mask = (average - 1) >>> 0; // average is a power of two
  const out = [];
  const n = data.length;
  let start = 0;
  while (start < n) {
    let end = Math.min(start + max, n);
    if (n - start > min) {
      let h = 0;
      // the hash only remembers its last 32 bytes, so warming it up over the
      // tail of the minimum gives the same cuts as hashing the whole piece
      for (let i = start + min - 32; i < end; i++) {
        h = ((h << 1) + GEAR[data[i]]) >>> 0;
        if (i >= start + min && (h & mask) === 0) {
          end = i + 1;
          break;
        }
      }
    }
    out.push(end);
    start = end;
  }
  return out;
}

/// The files in a zip, as the game's own unzipping sees them: [{path, data}],
/// folders left out. Reads the plain zips the release makes (stored or
/// deflated entries, no zip64).
export function readZip(buf) {
  let eocd = buf.length - 22;
  while (eocd >= 0 && buf.readUInt32LE(eocd) !== 0x06054b50) eocd--;
  if (eocd < 0) throw new Error("not a zip: no end-of-central-directory record");
  const count = buf.readUInt16LE(eocd + 10);
  let at = buf.readUInt32LE(eocd + 16);
  if (count === 0xffff || at === 0xffffffff) throw new Error("zip64 archives aren't supported");
  const files = [];
  for (let i = 0; i < count; i++) {
    if (buf.readUInt32LE(at) !== 0x02014b50) throw new Error("damaged zip: bad central directory entry");
    const method = buf.readUInt16LE(at + 10);
    const packed = buf.readUInt32LE(at + 20);
    const size = buf.readUInt32LE(at + 24);
    const nameLen = buf.readUInt16LE(at + 28);
    const extraLen = buf.readUInt16LE(at + 30);
    const commentLen = buf.readUInt16LE(at + 32);
    const local = buf.readUInt32LE(at + 42);
    const path = buf.toString("utf8", at + 46, at + 46 + nameLen);
    at += 46 + nameLen + extraLen + commentLen;
    if (path.endsWith("/")) continue;
    if (packed === 0xffffffff || size === 0xffffffff) throw new Error("zip64 archives aren't supported");
    const dataAt = local + 30 + buf.readUInt16LE(local + 26) + buf.readUInt16LE(local + 28);
    const raw = buf.subarray(dataAt, dataAt + packed);
    let data;
    if (method === 0) data = raw;
    else if (method === 8) data = inflateRawSync(raw, { maxOutputLength: Math.max(size, 1) });
    else throw new Error(`${path}: zip compression method ${method} isn't supported`);
    if (data.length !== size) throw new Error(`${path}: unpacked to ${data.length} bytes, the zip says ${size}`);
    files.push({ path, data });
  }
  return files;
}

const sha256 = (data) => createHash("sha256").update(data).digest("hex");

/// Cut `files` ([{path, data}]) into pieces. Returns the manifest and the pack
/// as a list of buffers to write end to end.
export function pack(files, { platform = "", version = "", average = AVERAGE } = {}) {
  const chunks = []; // [id, size, offset in the pack, bytes in the pack]
  const index = new Map(); // id -> its place in chunks
  const parts = [];
  const whole = createHash("sha256");
  let offset = 0;
  const listed = files.map(({ path, data }) => {
    const ids = [];
    let start = 0;
    for (const end of cuts(data, average)) {
      const piece = data.subarray(start, end);
      start = end;
      // a piece is known by the first half of its SHA-256: a name, not a
      // safeguard (the game checks each rebuilt file against its full hash)
      const id = sha256(piece).slice(0, 32);
      let k = index.get(id);
      if (k === undefined) {
        // stored as it is when squeezing it gains nothing (the game tells by
        // the two sizes being equal)
        const squeezed = deflateSync(piece, { level: 9 });
        const stored = squeezed.length < piece.length ? squeezed : piece;
        k = chunks.length;
        index.set(id, k);
        chunks.push([id, piece.length, offset, stored.length]);
        parts.push(stored);
        whole.update(stored);
        offset += stored.length;
      }
      ids.push(k);
    }
    return { path, size: data.length, sha256: sha256(data), chunks: ids };
  });
  const name = `Frontline-${platform}.pack`;
  return {
    manifest: { format: FORMAT, version, platform, pack: { name, size: offset, sha256: whole.digest("hex") }, files: listed, chunks },
    parts,
  };
}

/// What updating an installation described by `old` to `fresh` (two manifests)
/// takes: how much of the new files is already there, and what the game
/// fetches from the pack.
export function compare(old, fresh, joinGap = JOIN_GAP) {
  const have = new Set(old.chunks.map((c) => c[0]));
  const need = new Set();
  let total = 0;
  let reused = 0;
  for (const f of fresh.files) {
    total += f.size;
    for (const k of f.chunks) {
      const c = fresh.chunks[k];
      if (have.has(c[0])) reused += c[1];
      else need.add(k);
    }
  }
  let download = 0;
  let requests = 0;
  let last = -Infinity;
  for (const k of [...need].sort((a, b) => a - b)) {
    const [, , at, bytes] = fresh.chunks[k];
    if (at - last > joinGap) requests++;
    else download += at - last;
    download += bytes;
    last = at + bytes;
  }
  return { total, reused, download, requests, pack: fresh.pack.size };
}

function mb(n) {
  return `${(n / 1048576).toFixed(1)} MB`;
}

function main(argv) {
  const [command, ...args] = argv;
  if (command === "build" && args.length === 4) {
    const [zip, outDir, platform, version] = args;
    const { manifest, parts } = pack(readZip(readFileSync(zip)), { platform, version });
    const fd = openSync(join(outDir, manifest.pack.name), "w");
    for (const p of parts) writeSync(fd, p);
    closeSync(fd);
    writeFileSync(join(outDir, `Frontline-${platform}.manifest.json`), JSON.stringify(manifest));
    const size = manifest.files.reduce((a, f) => a + f.size, 0);
    console.log(`${platform} v${version}: ${manifest.files.length} files, ${mb(size)}, in ${manifest.chunks.length} pieces; pack ${mb(manifest.pack.size)}`);
  } else if (command === "compare" && args.length === 2) {
    const [old, fresh] = args.map((p) => JSON.parse(readFileSync(p, "utf8")));
    const r = compare(old, fresh);
    console.log(
      `v${old.version} -> v${fresh.version} (${fresh.platform}): downloads ${mb(r.download)} in ${r.requests} requests ` +
        `(${((100 * r.download) / r.pack).toFixed(1)}% of the ${mb(r.pack)} pack); ${((100 * r.reused) / r.total).toFixed(1)}% of the game is reused`,
    );
  } else {
    console.error("usage: patch_pack.mjs build ZIP OUT_DIR PLATFORM VERSION | compare OLD_MANIFEST NEW_MANIFEST");
    process.exit(2);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) main(process.argv.slice(2));
