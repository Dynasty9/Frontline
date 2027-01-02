#!/usr/bin/env python3
"""Packs an export's compiled shaders together, a fifth of their size.

Godot compresses each version of each shader by itself, so a Mac export's came
to 519 MB, which no download format can squeeze further. Most of them are near
copies of each other: opened up, laid side by side and compressed together they
take about 100 MB. The game puts the same files back once, at its first start
after an update (scripts/autoload/compiled_shaders.gd, which says how).

The few the engine needs before any script runs go beside the archive as they
are, in first/, and into the export itself (addons/first_shaders).

    python3 tools/shader_archive.py baked.pck assets/compiled_shaders
    python3 tools/shader_archive.py --check GODOT baked.pck assets/compiled_shaders

The second has the game unpack the archive and compares every file.
Needs the zstandard module. Blocks are at most 128 MB opened up: Godot opens
nothing with a longer window, and each is opened whole.
"""
import concurrent.futures
import hashlib
import json
import pathlib
import shutil
import struct
import subprocess
import sys
import tempfile

import zstandard

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAGIC = b"FLSH"
VERSION = 1
BLOCK = 126 << 20
WINDOW = 27
FRAME = b"\x28\xb5\x2f\xfd"
ARCHIVE = "metal.shaders"
# The shaders of the 3D world's materials, which are nearly all of it. The rest
# are the engine's own, and it makes those as it starts.
WORLD = "SceneForwardClusteredShaderRD/"
# ...as it does these of the world's, its own materials (by their text's hash)
STARTING = ("188dbcfb", "d405ec8e", "a7847977")
LIBRARY = b"MTLB"  # (where a compiled library starts, after its source)


def read_pack(path: pathlib.Path) -> dict[str, bytes]:
    """The compiled shaders in a Godot 4.8 pack: where each goes in shader_cache -> its bytes."""
    with path.open("rb") as f:
        magic, version, _, _, _, flags = struct.unpack("<4s5I", f.read(24))
        if magic != b"GDPC" or version < 3:
            sys.exit(f"{path} isn't a pack this can read (version {version})")
        base, listing = struct.unpack("<2Q", f.read(16))
        f.seek(listing)
        places = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            name = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode()
            at, size = struct.unpack("<2Q", f.read(16))
            f.read(20)
            if "shader_cache/" in name:
                places.append((name.split("shader_cache/", 1)[1], base + at, size))
        out = {}
        for name, at, size in places:
            f.seek(at)
            out[name] = f.read(size)
        return out


def open_up(data: bytes) -> tuple[list[tuple[bytes, bytes, bytes]], bytes]:
    """A file as [(bytes as they are, a source, its library)], and the bytes after the last."""
    pieces, done, look = [], 0, 0
    while (at := data.find(FRAME, look)) >= 0:
        frame = zstandard.ZstdDecompressor().decompressobj()
        try:
            opened = frame.decompress(data[at:])
        except zstandard.ZstdError:
            look = at + 4  # (those four bytes by chance)
            continue
        if not frame.eof:
            look = at + 4
            continue
        cut = opened.find(LIBRARY)
        cut = len(opened) if cut < 0 else cut
        pieces.append((data[done:at], opened[:cut], opened[cut:]))
        done = look = len(data) - len(frame.unused_data)
    return pieces, data[done:]


def pack_block(files: list[tuple[str, int, list, bytes]]) -> tuple[bytes, int, list]:
    first, second = [], []  # what's as it is and the sources, then the libraries
    seen: dict[bytes, tuple[int, int]] = {}  # a part -> which list, where in it
    sizes = [0, 0]

    def put(part: bytes, which: int) -> tuple[int, int]:
        if part not in seen:
            seen[part] = (which, sizes[which])
            (second if which else first).append(part)
            sizes[which] += len(part)
        return seen[part]

    plans = []
    for name, size, pieces, tail in files:
        places = []
        for plain, source, library in pieces:
            for part, which in ((plain, 0), (source, 0), (library, 1)):
                places.append((put(part, which), len(part)))
        places.append((put(tail, 0), len(tail)))
        plans.append((name, size, places))
    listing = []
    for name, size, places in plans:
        cuts: list[int] = []
        for (which, at), length in places:
            cuts += [at + (sizes[0] if which else 0), length]
        listing.append({"path": name, "size": size, "cuts": cuts})
    raw = b"".join(first + second)
    how = zstandard.ZstdCompressionParameters.from_level(19, window_log=WINDOW, enable_ldm=True)
    return zstandard.ZstdCompressor(compression_params=how).compress(raw), len(raw), listing


def archive(files: dict[str, bytes]) -> bytes:
    opened = [(name, len(data), *open_up(data)) for name, data in files.items()]

    def length(f: tuple) -> int:
        return sum(len(part) for piece in f[2] for part in piece) + len(f[3])

    # the likest next to each other: the same shader's, by how long they are
    opened.sort(key=lambda f: (f[0].split("/")[:2], length(f), f[0]))
    blocks: list[list] = [[]]
    room = BLOCK
    for f in opened:
        if blocks[-1] and length(f) > room:
            blocks.append([])
            room = BLOCK
        blocks[-1].append(f)
        room -= length(f)
    with concurrent.futures.ThreadPoolExecutor() as pool:
        packed = list(pool.map(pack_block, blocks))
    index, at = [], 0
    for data, raw, listing in packed:
        index.append({"at": at, "size": len(data), "raw": raw, "files": listing})
        at += len(data)
    text = json.dumps(index, separators=(",", ":")).encode()
    small = zstandard.ZstdCompressor(level=19).compress(text)
    body = small + b"".join(data for data, _, _ in packed)
    head = struct.pack("<I16s2I", VERSION, hashlib.sha256(body).digest()[:16], len(text), len(small))
    return MAGIC + head + body


def is_first(name: str) -> bool:
    return not name.startswith(WORLD) or name.rsplit("/", 1)[1].startswith(STARTING)


def check(godot: str, pack: pathlib.Path, made: pathlib.Path) -> int:
    with tempfile.TemporaryDirectory() as scratch:
        script = pathlib.Path(scratch) / "unpack.gd"
        script.write_text("extends SceneTree\nfunc _init() -> void:\n"
                          "\tvar a := OS.get_cmdline_user_args()\n"
                          "\tprint(load('res://scripts/autoload/compiled_shaders.gd').unpack(a[0], a[1]))\n\tquit()\n")
        cache = pathlib.Path(scratch) / "cache"
        subprocess.run([godot, "--headless", "--path", str(ROOT), "-s", str(script), "--", str((made / ARCHIVE).resolve()), str(cache)],
                       check=True, timeout=300)
        files = read_pack(pack)
        found = {name: (made / "first" if is_first(name) else cache) / name for name in files}
        wrong = [name for name, path in found.items() if not path.is_file() or path.read_bytes() != files[name]]
    print(f"{len(files) - len(wrong)} of {len(files)} files came back the same")
    return 1 if wrong or not files else 0


def main() -> int:
    if len(sys.argv) == 5 and sys.argv[1] == "--check":
        return check(sys.argv[2], pathlib.Path(sys.argv[3]), pathlib.Path(sys.argv[4]))
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    files = read_pack(pathlib.Path(sys.argv[1]))
    if not files:
        sys.exit("the pack holds no compiled shaders")
    first = {name: data for name, data in files.items() if is_first(name)}
    data = archive({name: data for name, data in files.items() if name not in first})
    out = pathlib.Path(sys.argv[2])
    shutil.rmtree(out, ignore_errors=True)
    for name, plain in first.items():
        (out / "first" / name).parent.mkdir(parents=True, exist_ok=True)
        (out / "first" / name).write_bytes(plain)
    out.mkdir(parents=True, exist_ok=True)
    (out / ARCHIVE).write_bytes(data)
    print(f"{len(files)} files, {sum(map(len, files.values())) / 1e6:.0f} MB: {len(files) - len(first)} packed into"
          f" {len(data) / 1e6:.0f} MB, {len(first)} as they are, {sum(map(len, first.values())) / 1e6:.0f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
