"""Where a run's time goes inside GDScript: each script's own time, and the calls it makes into the engine.

Godot's script profiler, driven from the command line. A small debugger
(tools/script_profile_server.gd) listens, the game connects to it with
--remote-debug, and for a window of wall-clock seconds the profiler times every
GDScript function, with calls into the engine (physics, AStar, the Rust
extension, the RenderingServer...) timed on their own. The report splits a tick
or a frame into the script's own work and engine calls, then lists the
functions and files that cost the most.

    python tools/script_profile.py --godot ~/godot/godot
    python tools/script_profile.py --start 15 --stop 35 -- --scenario=stress --units=480 --vehicles=20 \\
        --stress-mode=combat --map-size=2048 --seed=3 --quit-after=60
    python tools/script_profile.py --report build/script_profile.json   # report an earlier run again

The profiler slows GDScript (about 40% on the stress battle), and the editor
binary runs debug GDScript: compare shares and functions, not absolute times.
Without arguments after --, it runs the headless 480 + 20 combat stress battle,
so it measures the host's simulation. A rendered client run (e.g. under xvfb
with --rendering-driver dummy and --local-server) measures the view scripts.
"""
import argparse
import collections
import json
import os
from pathlib import Path
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
STRESS = ["--scenario=stress", "--units=480", "--vehicles=20", "--stress-mode=combat",
          "--map-size=2048", "--seed=3", "--quit-after=60"]


def run(a, game_args):
    out = Path(a.output).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    if out.exists():
        out.unlink()
    server = subprocess.Popen([a.godot, "--headless", "--script", str(ROOT / "tools/script_profile_server.gd"),
                               "--", str(out), str(a.start), str(a.stop), str(a.port)],
                              stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(1.5)
    game = [a.godot] + ([] if a.rendered else ["--headless"]) + ["--path", str(ROOT),
            "--remote-debug", f"tcp://127.0.0.1:{a.port}", "--"] + game_args
    subprocess.run(game, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        server.wait(timeout=30)
    except subprocess.TimeoutExpired:
        server.kill()
    if not out.exists():
        sys.exit("no profile written: did the game run past --stop seconds?")
    return out


def split(sig):
    path, line, name = sig.split("::", 2)
    return path.replace("res://scripts/", "").replace("res://", ""), int(line), name


def report(path, top):
    d = json.loads(Path(path).read_text())
    rows = d["funcs"]
    # A function the profiler caught mid-call when it was switched on can report
    # the whole uptime in one frame. No real frame takes a second here.
    bogus = [r for r in rows if r["worst_frame"] > 1.0]
    for r in bogus:
        r["total"] -= r["worst_frame"]
        if r["self"] > r["worst_frame"] / 2:
            r["self"] -= r["worst_frame"]
    script = [(split(r["sig"]), r) for r in rows if split(r["sig"])[1] != 0]
    engine = [(split(r["sig"]), r) for r in rows if split(r["sig"])[1] == 0]
    ticks = [r for (_, _, n), r in script if n == "World._physics_process"]
    if ticks and ticks[0]["calls"] > 0:
        per, unit = ticks[0]["calls"], "tick"
        print(f"{per} simulation ticks, {1000 * ticks[0]['total'] / per:.1f} ms a tick with the profiler on")
    else:
        per, unit = max(d["frames"], 1), "frame"
        print(f"{per} frames, {1000 * d['frame_s'] / per:.1f} ms a frame")
    ms = lambda s: 1000 * s / per
    own = sum(r["self"] for _, r in script)
    eng = sum(r["self"] for _, r in engine)
    print(f"GDScript's own time {ms(own):.2f} ms/{unit}; calls into the engine {ms(eng):.2f} ms/{unit}")
    if bogus:
        print(f"(left out {len(bogus)} impossible one-frame samples)")

    print(f"\nEngine calls from scripts, ms/{unit}:")
    by_call, calls = collections.Counter(), collections.Counter()
    for (_, _, n), r in engine:
        by_call[n] += r["self"]
        calls[n] += r["calls"]
    for n, t in by_call.most_common(top // 2):
        print(f"  {ms(t):6.3f}  {calls[n] / per:8.1f} calls  {n}")

    print(f"\nGDScript functions by their own time, ms/{unit} (total includes what they call):")
    for (f, line, n), r in sorted(script, key=lambda x: -x[1]["self"])[:top]:
        print(f"  {ms(r['self']):6.3f}  total {ms(r['total']):6.2f}  {r['calls'] / per:8.1f} calls  {f}:{line} {n}")

    print(f"\nBy file, ms/{unit}: own time, engine calls")
    own_f, eng_f = collections.Counter(), collections.Counter()
    for (f, _, _), r in script:
        own_f[f] += r["self"]
    for (f, _, _), r in engine:
        eng_f[f] += r["self"]
    for f in sorted(set(own_f) | set(eng_f), key=lambda f: -(own_f[f] + eng_f[f]))[:top // 2]:
        print(f"  {ms(own_f[f]):6.2f}  {ms(eng_f[f]):6.2f}  {f}")


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    p.add_argument("--start", type=float, default=15.0, help="wall seconds after the game connects")
    p.add_argument("--stop", type=float, default=35.0)
    p.add_argument("--port", type=int, default=6007)
    p.add_argument("--output", default=str(ROOT / "build/script_profile.json"))
    p.add_argument("--rendered", action="store_true", help="run the game with a window (default headless)")
    p.add_argument("--report", help="only report an earlier profile")
    p.add_argument("--top", type=int, default=30)
    a, rest = p.parse_known_args()
    if rest and rest[0] == "--":
        rest = rest[1:]
    if a.report:
        report(a.report, a.top)
        return
    report(run(a, rest or STRESS), a.top)


if __name__ == "__main__":
    main()
