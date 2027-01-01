#!/usr/bin/env python3
"""Close-ups of the small fires, the same views every time: closeups.py OUT_FOLDER
Run it from the game's folder, inside a render slot, with close_camera.patch applied.
Each view is held for HOLD seconds; its last six frames 0.1 s apart make one strip."""
import math, os, subprocess, sys
out = sys.argv[1]; only = sys.argv[2:]
raw = "build/closeups"; os.makedirs(out, exist_ok=True); os.makedirs(raw, exist_ok=True)
HOLD = 1.6
# name: scenario, light, when it starts, then its views:
# view, look at x, z, how high, from how far, pitch, heading
RUNS = {
    "day": ("fire", "day", 9.0, [
        ("grass_low", 0.5, -24, 0.5, 7, -10, -1.9), ("grass_above", 1.5, -24, 0.0, 10, -48, -1.9),
        ("hedge_end_low", 2, -18, 0.8, 8, -8, -0.5), ("hedge_end_above", 2, -18, 0.3, 11, -45, -0.5),
        ("crate_low", 12, -26, 1.1, 7, -6, 2.6), ("crate_above", 12, -26, 0.8, 9, -42, 2.6)]),
    "dusk": ("fire", "dusk", 9.0, [
        ("grass_low", 0.5, -24, 0.5, 7, -10, -1.9), ("grass_above", 1.5, -24, 0.0, 10, -48, -1.9)]),
    "roof": ("burn", "day", 9.0, [
        ("roof_low", -6, -40, 4.6, 12, 4, -0.4), ("roof_above", -6, -40, 4.6, 12, -38, -0.4)]),
    # (later, with the windows fully alight)
    "window": ("burn", "day", 20.0, [
        ("roof_later", -6, -40, 4.6, 12, 4, -0.4), ("roof_later_above", -6, -40, 4.6, 12, -38, -0.4),
        ("front", -4.7, -37, 1.7, 5, -2, 0.0), ("side", -4.7, -37, 1.7, 5, -4, 1.0)]),
    "wreck": ("burn", "day", 9.0, [
        ("tank_low", -10, -10, 1.6, 11, -5, -0.5), ("tank_above", -10, -10, 1.2, 12, -42, -0.5),
        ("pool_low", 12, -12, 0.8, 9, -7, -0.6), ("pool_above", 12, -12, 0.3, 12, -48, -0.6)]),
    "wood": ("fire", "day", 9.0, [
        ("tree_low", -28, -34, 2.8, 12, -4, -0.7), ("tree_above", -28, -34, 2.5, 14, -42, -0.7)]),
}
# One turn round a fire at eye height in ORBIT seconds; the strip is 16 frames 0.25 s apart.
ORBIT = 4.0
ORBITS = {
    "orbit_tank": ("burn", "day", 9.0, -10, -10, 1.6, 11, -4),
    "orbit_grass": ("fire", "day", 9.0, 1.5, -24, 0.5, 6, -11),
}


def film(run, scene, mood, keys, lift, end):
    avi = os.path.abspath(f"{raw}/{run}.avi"); log = f"{raw}/{run}.log"
    cmd = ["python3", "tools/launch.py", "film", "--res", "1600x900", "--engine=--write-movie", f"--engine={avi}",
           "--engine=--fixed-fps", "--engine=60", "--", "--nohud", "--seed=3", "--set=edge_pan:false",
           f"--scenario={scene}", f"--mood={mood}", "--cam-path=" + ";".join(keys), f"--quit-after={end:.2f}"]
    cmd += os.environ.get("FL_EXTRA", "").split()  # further game settings, e.g. --set=vol_fog:false
    with open(log, "w") as f:
        r = subprocess.run(cmd, stdout=f, stderr=subprocess.STDOUT, env={**os.environ, "FL_CAM_LIFT": ";".join(lift)})
    text = open(log, errors="replace").read()
    errors = text.count("SCRIPT ERROR") + text.count("SHADER ERROR")
    length = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", avi]))
    print(f"{run}: exit {r.returncode}, {errors} errors, {length:.2f} s filmed of {end:.2f}", flush=True)
    return avi, length, errors + r.returncode


bad = 0
for run, (scene, mood, start, views) in RUNS.items():
    if only and run not in only: continue
    keys, lift = [], []
    for i, (_, x, z, high, far, pitch, yaw) in enumerate(views):
        t0 = 0.0 if i == 0 else start + i * HOLD
        t1 = start + (i + 1) * HOLD
        for t in (t0, t0 + 0.05, t0 + 0.1, t1 - 0.1, t1 - 0.05, t1 - 0.01):
            keys.append(f"{t:.2f},{x},{z},{far},{pitch},{yaw}")
        lift.append(f"{t0:.2f},{high}")
    end = start + len(views) * HOLD
    avi, length, wrong = film(run, scene, mood, keys, lift, end)
    bad += wrong
    for i, (view, *_rest) in enumerate(views):
        # (counted back from the end, which is the same moment of the battle every time)
        at = length - (len(views) - 1 - i) * HOLD - 0.7
        base = f"{out}/{run}_{view}"
        pick = "select='lt(n,36)*not(mod(n,6))'"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{at:.3f}", "-i", avi, "-vf", pick + ",scale=1066:-1,tile=2x3", "-frames:v", "1", "-q:v", "3", base + "_strip.jpg"], check=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{at:.3f}", "-i", avi, "-frames:v", "1", "-q:v", "2", base + ".jpg"], check=True)
    os.remove(avi)
for run, (scene, mood, start, x, z, high, far, pitch) in ORBITS.items():
    if only and run not in only: continue
    steps = 32
    keys = [f"0.00,{x},{z},{far},{pitch},0.0"] + [f"{start + ORBIT * i / steps:.3f},{x},{z},{far},{pitch},{math.tau * i / steps:.4f}" for i in range(steps + 1)]
    avi, length, wrong = film(run, scene, mood, keys, [f"0,{high}"], start + ORBIT)
    bad += wrong
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{length - ORBIT:.3f}", "-i", avi, "-vf", "select='not(mod(n,15))',scale=800:-1,tile=4x4", "-frames:v", "1", "-q:v", "3", f"{out}/{run}.jpg"], check=True)
    os.remove(avi)
sys.exit(1 if bad else 0)
