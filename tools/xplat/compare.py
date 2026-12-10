"""Compare two --state-dump folders: the same replay played on two computers.

    python3 tools/xplat/compare.py DUMP_A DUMP_B [--json OUT]

Says, in the order the game makes them, the first thing that differs: each map
array (the first cell that differs, and both values), then the structures
placed on the map, then each tick's soldiers and vehicles. Exits 0 when the
two are identical to the bit, 1 when they differ. With --json it also writes
the findings for the crossplatform workflow's summary.
"""

import argparse
import json
import struct
import sys
from pathlib import Path

# The map arrays in the order the map is built (landform first, then the ground
# laid over it), so the first that differs is nearest the cause.
ORDER = ["landform_heights", "landform_rocky", "landform_reserve", "landform_calm", "landform_drainage", "dh",
         "slopes", "vehicle_slopes", "base", "woods", "solid", "cov", "cdir", "crater"]
WIDTH = {".f32": (4, "<f"), ".f64": (8, "<d"), ".bin": (1, "<B")}


def map_files(folder: Path) -> dict[str, Path]:
    return {p.stem.removeprefix("map_"): p for p in folder.glob("map_*.*")}


def compare_array(name: str, a: Path, b: Path) -> dict | None:
    da, db = a.read_bytes(), b.read_bytes()
    if da == db:
        return None
    size, fmt = WIDTH[a.suffix]
    finding = {"what": f"map {name}", "cells_a": len(da) // size, "cells_b": len(db) // size}
    n = min(len(da), len(db)) // size
    differ = 0
    first = -1
    chunk = 65536 * size
    for start in range(0, n * size, chunk):
        end = min(start + chunk, n * size)
        if da[start:end] == db[start:end]:
            continue  # (most of a map is the same: look cell by cell only where it isn't)
        for i in range(start // size, end // size):
            if da[i * size:(i + 1) * size] != db[i * size:(i + 1) * size]:
                differ += 1
                if first < 0:
                    first = i
    finding["cells_differing"] = differ
    if first >= 0:
        va = struct.unpack_from(fmt, da, first * size)[0]
        vb = struct.unpack_from(fmt, db, first * size)[0]
        side = int(round((len(da) // size) ** 0.5))
        finding["first"] = {"index": first, "x": first % side if side else first, "y": first // side if side else 0,
                            "a": va, "b": vb}
    return finding


def first_line_diff(what: str, a: Path, b: Path) -> dict | None:
    la = a.read_text().splitlines() if a.exists() else []
    lb = b.read_text().splitlines() if b.exists() else []
    if la == lb:
        return None
    tick = ""
    for i in range(max(len(la), len(lb))):
        x = la[i] if i < len(la) else "(none)"
        y = lb[i] if i < len(lb) else "(none)"
        if x.startswith("TICK"):
            tick = x.split(" ")[1]
        if x != y:
            return {"what": what, "line": i + 1, "tick": tick, "a": x, "b": y, "lines_a": len(la), "lines_b": len(lb),
                    "differing": sum(1 for p, q in zip(la, lb) if p != q) + abs(len(la) - len(lb))}
    return None


def compare(a: Path, b: Path) -> list[dict]:
    findings = []
    fa, fb = map_files(a), map_files(b)
    for name in sorted(set(fa) | set(fb), key=lambda n: (ORDER.index(n) if n in ORDER else len(ORDER), n)):
        if name not in fa or name not in fb:
            findings.append({"what": f"map {name}", "missing_from": "a" if name not in fa else "b"})
            continue
        f = compare_array(name, fa[name], fb[name])
        if f:
            findings.append(f)
    for what, file in [("structures", "structures.txt"), ("ticks", "ticks.txt")]:
        f = first_line_diff(what, a / file, b / file)
        if f:
            findings.append(f)
    return findings


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("a", type=Path)
    ap.add_argument("b", type=Path)
    ap.add_argument("--json", type=Path)
    args = ap.parse_args()
    findings = compare(args.a, args.b)
    if not findings:
        print("identical")
    for f in findings:
        print(json.dumps(f))
    if args.json:
        args.json.write_text(json.dumps({"identical": not findings, "findings": findings}, indent=2))
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
