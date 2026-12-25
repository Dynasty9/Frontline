"""Refresh tests/timings.json from CI's own runs of the tests.

    python3 .github/scripts/test_times.py [--runs=8] [--branch=main] [--dry-run]

tests/run.mjs deals the test files out to CI's shards by the times in
tests/timings.json, so they should be what the files take on CI's machines, not
on someone's desk. This reads the last passing Check runs on a branch and
writes each file's median. A file those runs don't have keeps the time it had;
one that's gone is dropped. Needs gh, signed in.
"""

import argparse
import json
import re
import statistics
import subprocess
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TIMES = ROOT / "tests/timings.json"
# run.mjs's closing table: "  ok   171.5 s  unit.test.mjs"
ROW = re.compile(r"  ok +(\d+\.\d) s  ([\w.-]+\.test\.mjs)")


def times_in(log: str) -> dict[str, float]:
    """Each file's time in one shard's log."""
    return {name: float(secs) for secs, name in ROW.findall(log)}


def medians(logs: list[str]) -> dict[str, int]:
    """Each file's median time over every log it's in, in whole seconds."""
    seen = defaultdict(list)
    for log in logs:
        for name, secs in times_in(log).items():
            seen[name].append(secs)
    return {name: max(1, round(statistics.median(secs))) for name, secs in seen.items()}


def gh(path: str) -> str:
    return subprocess.run(["gh", "api", path], capture_output=True, text=True, check=True).stdout


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--runs", type=int, default=8, help="how many passing runs to read")
    parser.add_argument("--branch", default="main")
    parser.add_argument("--dry-run", action="store_true", help="print the times, write nothing")
    args = parser.parse_args()

    api = "repos/{owner}/{repo}/actions"
    runs = json.loads(gh(f"{api}/workflows/check.yml/runs?branch={args.branch}&status=success&per_page={args.runs}"))["workflow_runs"]
    jobs = [j["id"] for r in runs for j in json.loads(gh(f"{api}/runs/{r['id']}/jobs?per_page=100"))["jobs"]
            if j["name"].startswith("Tests (shard")]
    with ThreadPoolExecutor(8) as pool:
        found = medians(list(pool.map(lambda job: gh(f"{api}/jobs/{job}/logs"), jobs)))
    if not found:
        raise SystemExit(f"no test times in the last {args.runs} passing Check runs on {args.branch}")

    old = json.loads(TIMES.read_text(encoding="utf-8"))
    files = sorted(p.name for p in (ROOT / "tests").glob("*.test.mjs"))
    new = {f: found.get(f, old.get(f)) for f in files if f in found or f in old}
    for name in files:
        if new.get(name) != old.get(name):
            print(f"{name}: {old.get(name, 'no time')} -> {new.get(name, 'no time')}")
    print(f"{len(found)} files timed in {len(runs)} runs; {sum(f not in new for f in files)} files still have no time")
    if not args.dry_run:
        TIMES.write_text(json.dumps(new, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
