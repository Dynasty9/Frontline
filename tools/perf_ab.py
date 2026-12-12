"""Compare the simulation's cost on two builds, paired, so a small win can be told from noise.

A single run of the stress battle moves by a millisecond or more from one run to
the next (other processes, the CPU's clock), which is more than most single
fixes save. So this runs the same seeded battle on both builds in turn, several
rounds, and reports each build's median and spread, and the median of the paired
differences. (Not --fixed-fps: the --perf-at window is timed by the wall clock,
so at real speed both builds measure the same stretch of the battle.)

    python tools/perf_ab.py --base origin/main
    python tools/perf_ab.py --base origin/main --mode combat --rounds 7
    python tools/perf_ab.py --base /path/to/other/checkout --system soldiers --system squads
    python tools/perf_ab.py --base /path/to/old/checkout --base-godot /path/to/old/godot   (an engine upgrade)

--base is a git ref (checked out once into <temp>/frontline_perf_ab/<commit>, with this
checkout's native library copied in) or the path of another checkout. The
working tree, uncommitted changes included, is the other build.
"""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import statistics
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
NATIVE = ["bin/native", "frontline_sim.gdextension"]


def base_checkout(ref: str) -> Path:
    if Path(ref).is_dir():
        return Path(ref).resolve()
    sha = subprocess.check_output(["git", "rev-parse", ref], cwd=ROOT, text=True).strip()
    # outside this checkout: a second project inside it changes how this one runs
    path = Path(tempfile.gettempdir()) / "frontline_perf_ab" / sha[:12]
    if not path.exists():
        subprocess.check_call(["git", "worktree", "add", "--detach", str(path), sha], cwd=ROOT)
    for rel in NATIVE:
        src, dst = ROOT / rel, path / rel
        if src.is_dir() and not dst.exists():
            shutil.copytree(src, dst)
        elif src.is_file() and not dst.exists():
            shutil.copy2(src, dst)
    return path


def run(godot: str, tree: Path, a, extra: list) -> dict:
    cmd = [godot, "--headless", "--path", str(tree), "--",
           "--scenario=stress", f"--units={a.units}", f"--vehicles={a.vehicles}", f"--stress-mode={a.mode}",
           f"--map-size={a.map_size}", f"--seed={a.seed}", f"--perf-at={a.warmup}", f"--perf-duration={a.duration}",
           f"--quit-after={a.warmup + a.duration + 2}"] + extra
    out = subprocess.run(cmd, cwd=tree, capture_output=True, text=True, timeout=1800).stdout
    line = next((l for l in out.splitlines() if l.startswith("PERF ticks=")), None)
    if line is None:
        sys.exit(f"no PERF line from {tree}:\n{out[-2000:]}")
    means = json.loads(re.search(r"means_ms=(\{.*\})", line).group(1))
    means["tick p50"] = float(re.search(r"p50_ms=(\S+)", line).group(1))
    means["tick total"] = sum(v for k, v in means.items() if k != "tick p50")
    return means


def spread(xs: list) -> float:
    """Median absolute deviation: how far a typical run strays from the median."""
    m = statistics.median(xs)
    return statistics.median(abs(x - m) for x in xs)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--base", required=True, help="git ref or checkout path to compare against")
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    p.add_argument("--base-godot", help="run the base build on this Godot instead (to measure an engine upgrade)")
    p.add_argument("--rounds", type=int, default=5)
    p.add_argument("--mode", choices=["idle", "march", "combat"], default="idle")
    p.add_argument("--units", type=int, default=480)
    p.add_argument("--vehicles", type=int, default=20)
    p.add_argument("--map-size", type=int, default=2048)
    p.add_argument("--seed", type=int, default=3)
    p.add_argument("--warmup", type=float, default=10)
    p.add_argument("--duration", type=float, default=15)
    p.add_argument("--system", action="append", help="systems to report (default: soldiers, tick total, tick p50)")
    p.add_argument("extra", nargs="*", help="after --: more arguments for the game")
    a = p.parse_args()
    base = base_checkout(a.base)
    godot = {"base": a.base_godot or a.godot, "this": a.godot}
    for name, tree in (("base", base), ("this", ROOT)):
        subprocess.run([godot[name], "--headless", "--path", str(tree), "--import"], capture_output=True, timeout=1800)
    systems = a.system or ["soldiers", "tick total", "tick p50"]
    res = {"base": [], "this": []}
    for r in range(a.rounds):
        # alternate who goes first, so a drift in the machine falls on both alike
        order = [("base", base), ("this", ROOT)] if r % 2 == 0 else [("this", ROOT), ("base", base)]
        for name, tree in order:
            res[name].append(run(godot[name], tree, a, a.extra))
        print(f"round {r + 1}/{a.rounds}: " + "  ".join(
            f"{s} {res['base'][-1].get(s, 0):.2f} -> {res['this'][-1].get(s, 0):.2f}" for s in systems), flush=True)
    print(f"\n{a.mode}, {a.units} men, {a.rounds} rounds (ms per tick; median ± typical deviation)")
    print(f"{'':16}{'base':>16}{'this':>16}{'change':>16}")
    for s in systems:
        b = [x.get(s, 0.0) for x in res["base"]]
        t = [x.get(s, 0.0) for x in res["this"]]
        d = [y - x for x, y in zip(b, t)]
        mb = statistics.median(b)
        pct = 100.0 * statistics.median(d) / mb if mb else 0.0
        print(f"{s:16}{statistics.median(b):10.2f} ±{spread(b):4.2f}{statistics.median(t):10.2f} ±{spread(t):4.2f}"
              f"{statistics.median(d):+9.2f} ({pct:+.0f}%)")
    # the paired differences say more than the two medians: if every round moved
    # the same way, the change is real even when it is smaller than the spread
    for s in systems:
        d = [y.get(s, 0.0) - x.get(s, 0.0) for x, y in zip(res["base"], res["this"])]
        faster = sum(1 for x in d if x < 0)
        print(f"{s}: faster in {faster} of {len(d)} rounds")


if __name__ == "__main__":
    main()
