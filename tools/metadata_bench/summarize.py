from pathlib import Path
from statistics import median
import json


def read(name):
    lines = Path(name).read_text().splitlines()
    assert lines.count("PASS") == 16 and not any("ERROR" in l for l in lines)
    return [json.loads(l) for l in lines if l.startswith("[")]


rows = read("raw.txt")
print(
    "per table, stage, baseline MB, prototype MB, saved MB, baseline ms, prototype ms"
)
for n in [128000, 288000]:
    for stage in ["fresh", "temporary", "turnover", "fragmented", "empty"]:
        groups = [[r for r in rows if r[:3] == [n, p, stage]] for p in [False, True]]
        assert all(len(g) == 4 for g in groups)
        mem = [median(r[5] for r in g) / 1e6 for g in groups]
        times = [median(r[6] for r in g) / 1000 for g in groups]
        print(n, stage, *[round(v, 3) for v in [*mem, mem[0] - mem[1], *times]])
tails = read("tails.txt")
assert (
    Path("raw.txt").read_text().splitlines()[0]
    == Path("tails.txt").read_text().splitlines()[0]
)
print(
    "width, phase, operation, original / prototype medians of p50 p95 p99 max (us per 64) or half (single us) or isolated (bytes)"
)
for n in [128000, 288000]:
    for stage, op in [
        ("fresh", "write"),
        ("turnover", "write"),
        ("turnover", "erase"),
        ("temporary", "write"),
        ("temporary", "erase"),
        ("drain", "erase"),
        ("half", "erase"),
        ("isolated", "bytes"),
    ]:
        groups = [
            [r[5] for r in tails if r[:4] == [n, p, stage, op]] for p in [False, True]
        ]
        assert all(len(g) == 4 for g in groups)
        print(n, stage, op, *[[median(col) for col in zip(*g)] for g in groups])
        if stage == "half":
            print("half erase samples", groups)
