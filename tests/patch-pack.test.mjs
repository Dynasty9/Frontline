// The tool that cuts a release into pieces for patching (tools/patch_pack.mjs):
// the cuts follow the content, so a file that changes in one place still
// shares the rest with its older self, and the pack gives every piece back.
// (update-patch.test.mjs has the game update itself from what this makes.)

import { test } from "node:test";
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { deflateRawSync, inflateSync } from "node:zlib";
import { AVERAGE, compare, cuts, pack, readZip } from "../tools/patch_pack.mjs";
import { noise, zip } from "./lib/patch-fixtures.mjs";

test("pieces are cut within their size limits and cover the file", () => {
  const data = noise(4 << 20, 1);
  const ends = cuts(data);
  assert.equal(ends.at(-1), data.length);
  let start = 0;
  for (const end of ends.slice(0, -1)) {
    assert.ok(end - start >= AVERAGE / 4 && end - start <= AVERAGE * 4, `a piece of ${end - start} bytes`);
    start = end;
  }
  const mean = data.length / ends.length;
  assert.ok(mean > AVERAGE / 2 && mean < AVERAGE * 2, `pieces average ${mean} bytes`);
  assert.deepEqual(cuts(Buffer.alloc(0)), []);
  assert.deepEqual(cuts(Buffer.alloc(100)), [100]);
  // nothing in it to cut at: every piece is as long as a piece may be
  assert.deepEqual(cuts(Buffer.alloc(AVERAGE * 9)), [AVERAGE * 4, AVERAGE * 8, AVERAGE * 9]);
});

test("a file that grows in the middle keeps nearly all its pieces", () => {
  const old = noise(8 << 20, 2);
  // 1000 bytes put in a third of the way through: everything after it moves
  const at = old.length / 3;
  const fresh = Buffer.concat([old.subarray(0, at), noise(1000, 3), old.subarray(at)]);
  const a = pack([{ path: "Frontline.exe", data: old }], { platform: "windows", version: "1.0.0" });
  const b = pack([{ path: "Frontline.exe", data: fresh }], { platform: "windows", version: "1.0.1" });
  const r = compare(a.manifest, b.manifest);
  assert.equal(r.total, fresh.length);
  assert.ok(r.reused > 0.97 * fresh.length, `only ${r.reused} of ${fresh.length} bytes reused`);
  assert.ok(r.download < 0.03 * fresh.length && r.requests <= 2, `fetches ${r.download} bytes in ${r.requests} requests`);
  // and nothing at all when nothing changed
  assert.deepEqual(compare(a.manifest, a.manifest), { total: old.length, reused: old.length, download: 0, requests: 0, pack: a.manifest.pack.size });
});

test("the pack gives every file back, and holds each piece once", () => {
  const shared = noise(1 << 20, 4);
  const text = Buffer.from("plain text squeezes well. ".repeat(20000));
  const files = [
    { path: "Frontline.exe", data: Buffer.concat([shared, text]) },
    { path: "copy/of/it", data: shared },
    { path: "empty", data: Buffer.alloc(0) },
  ];
  const { manifest, parts } = pack(files, { platform: "linux", version: "2.0.0" });
  const whole = Buffer.concat(parts);
  assert.equal(manifest.format, 1);
  assert.deepEqual(manifest.pack, { name: "Frontline-linux.pack", size: whole.length, sha256: createHash("sha256").update(whole).digest("hex") });
  // (the pieces at the ends of the shared megabyte differ between the two files, and noise doesn't squeeze)
  assert.ok(whole.length < shared.length + text.length / 2, "the second copy is in the pack again, or the text wasn't squeezed");
  for (const [i, f] of manifest.files.entries()) {
    const rebuilt = Buffer.concat(
      f.chunks.map((k) => {
        const [, size, at, bytes] = manifest.chunks[k];
        const stored = whole.subarray(at, at + bytes);
        return bytes === size ? stored : inflateSync(stored);
      }),
    );
    assert.ok(rebuilt.equals(files[i].data), f.path);
    assert.equal(f.sha256, createHash("sha256").update(files[i].data).digest("hex"));
  }
});

test("a release's zip is read as the game reads it", () => {
  const files = [
    { path: "Frontline.app/Contents/MacOS/Frontline", data: noise(70000, 5) },
    { path: "LICENSE", data: Buffer.from("MIT ".repeat(300)) },
  ];
  // stored, as the test fixtures write them
  assert.deepEqual(readZip(zip(files)), files);
  // and deflated, with a folder entry, as the release's are
  const squeezed = zip([{ path: "Frontline.app/", data: Buffer.alloc(0) }, ...files], (data) => deflateRawSync(data));
  assert.deepEqual(readZip(squeezed), files);
  assert.throws(() => readZip(Buffer.from("not a zip at all, whatever it says")), /not a zip/);
});
