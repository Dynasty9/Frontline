"""Check that a change leaves every battle as it was: the same seeds, played on two builds.

A faster way to work something out must not change a fight. This plays a set of
seeded battles on this checkout and on another, each recorded with the game's
own fingerprints (BattleOrders.fingerprint: every soldier and vehicle as the
players are sent it, posture, activity and facing included, the battle's dice
and its clock, every 2 seconds), and says of each battle whether every
fingerprint matches, or when the two first part. It exits 1 if any does.

    python tools/same_battle.py --base origin/main
    python tools/same_battle.py --base origin/main --only stress,hills --jobs 2
    python tools/same_battle.py --base /path/to/other/checkout

--base is a git ref (checked out once into <temp>/frontline_perf_ab/<commit>, as
tools/perf_ab.py does, with a native library built from its own source) or the
path of another checkout, built already. The working tree, uncommitted changes
included, is the other build: build its native library first. A battle whose
fingerprints match can still differ in something no player is sent; the test
port's `hash` and the unit tests look at the rest.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

from perf_ab import ROOT, base_checkout

# name: (seconds of battle, the game's arguments)
BATTLES = {
    "attack": (90, ["--scenario=attack", "--seed=3"]),
    "breach": (90, ["--scenario=breach", "--seed=2"]),
    "tank": (90, ["--scenario=tank", "--seed=1"]),
    "tactics": (90, ["--scenario=tactics", "--seed=5"]),
    "trenches": (90, ["--scenario=trenches", "--seed=2"]),
    "stress": (60, ["--scenario=stress", "--units=160", "--vehicles=6", "--stress-mode=combat", "--map-size=1024", "--seed=5"]),
    "march": (40, ["--scenario=stress", "--units=160", "--vehicles=6", "--stress-mode=march", "--map-size=1024", "--seed=5"]),
    "hills": (40, ["--scenario=stress", "--units=480", "--vehicles=20", "--stress-mode=combat", "--map-size=2048",
                   "--stress-generated", "--scenery=0", "--seed=3"]),
    "ai": (240, ["--aivai", "--map-size=2048", "--seed=3"]),
}


def fingerprints(recording: str) -> list:
    """Each fingerprint in a battle's recorded orders (JSON lines), in order."""
    return [m.group(1) for m in re.finditer(r'^(.*"@sum".*)$', recording, re.M)]


def first_difference(a: list, b: list):
    """Where two battles' fingerprints first part (None: nowhere)."""
    for i, (x, y) in enumerate(zip(a, b)):
        if x != y:
            return i
    return None if len(a) == len(b) else min(len(a), len(b))


def play(godot: str, tree: Path, name: str, folder: Path) -> list:
    secs, args = BATTLES[name]
    out = folder / f"{name}.flr"
    run = subprocess.run([godot, "--headless", "--fixed-fps", "30", "--path", str(tree), "--", *args,
                          f"--record-orders={out}", f"--quit-after={secs}"],
                         cwd=tree, capture_output=True, text=True, timeout=1800)
    errors = [line for line in (run.stdout + run.stderr).splitlines() if "SCRIPT ERROR" in line]
    if errors or not out.exists():
        raise RuntimeError(f"{name} in {tree} went wrong (exit {run.returncode}):\n" + "\n".join(errors[:5] or run.stdout.splitlines()[-20:]))
    sums = fingerprints(out.read_text(errors="replace"))
    if len(sums) < secs // 2 - 1:
        raise RuntimeError(f"{name} in {tree}: only {len(sums)} fingerprints in {secs} s")
    return sums


def prepare(godot: str, base: str) -> Path:
    given = Path(base).is_dir()
    tree = base_checkout(base)
    if not given and not (tree / ".same_battle_built").exists():
        subprocess.run([sys.executable, "tools/build_native.py"], cwd=tree, check=True, capture_output=True)
        subprocess.run([godot, "--headless", "--path", str(tree), "--import"], check=True, capture_output=True, timeout=1800)
        (tree / ".same_battle_built").touch()
    return tree


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--base", required=True, help="git ref or checkout path to compare against")
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    p.add_argument("--only", help="comma-separated names (default: all of " + ", ".join(BATTLES) + ")")
    p.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) - 1), help="games at once")
    a = p.parse_args()
    names = a.only.split(",") if a.only else list(BATTLES)
    if unknown := [n for n in names if n not in BATTLES]:
        p.error("no such battle: " + ", ".join(unknown))
    base = prepare(a.godot, a.base)
    subprocess.run([a.godot, "--headless", "--path", str(ROOT), "--import"], capture_output=True, timeout=1800)
    start = time.time()
    bad = 0
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(a.jobs) as pool:
        jobs = {}
        for name in sorted(names, key=lambda n: -BATTLES[n][0]):  # (the longest first)
            for side, tree in (("base", base), ("this", ROOT)):
                folder = Path(tmp) / side
                folder.mkdir(exist_ok=True)
                jobs[name, side] = pool.submit(play, a.godot, tree, name, folder)
        for name in names:
            try:
                was, now = jobs[name, "base"].result(), jobs[name, "this"].result()
            except RuntimeError as e:
                bad += 1
                print(f"{name}: {e}")
                continue
            at = first_difference(was, now)
            if at is None:
                print(f"{name}: the same, {len(now)} fingerprints", flush=True)
            else:
                bad += 1
                tick = json.loads(now[at])[0] if at < len(now) and now[at].startswith("[") else (at + 1) * 60
                print(f"{name}: DIFFERS from tick {tick} (fingerprint {at + 1} of {len(now)})", flush=True)
    print(f"{len(names) - bad} of {len(names)} battles the same ({time.time() - start:.0f} s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
