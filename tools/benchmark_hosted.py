"""Measure a hosted multiplayer battle as players play one: a host's game (its
simulation in a background process, as the menu hosts) and players joining it,
on this computer or across a network.

Each copy reports its frames, its load and its line to the host (NETWATCH: the
round trip, jitter, packet loss and the gaps between updates, sampled once a
second over the measured window). The host's run also copies its simulation's
tick report.

  # everything on this computer: the host and one player
  python tools/benchmark_hosted.py --godot G --output build/hosted/local --role pair
  # two computers: the host on one...
  python tools/benchmark_hosted.py --godot G --output build/hosted/host --role host
  # ...and a player on the other, joining it by its address
  python tools/benchmark_hosted.py --godot G --output build/hosted/join --role join --address 192.168.1.20
  # or as players find each other: the host listed with the matchmaker (its log
  # says "ONLINE listed as lobby ID") and the player joining by that battle's link,
  # through the hole punching that gets past routers and firewalls
  python tools/benchmark_hosted.py --godot G --output build/hosted/host --role host --list
  python tools/benchmark_hosted.py --godot G --output build/hosted/join --role join --lobby ID

Each side's measuring starts --warmup seconds after its own battle has loaded
and lasts --duration; a host waits for --players players before it starts.
"""
import argparse
import json
import os
from pathlib import Path
import re
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
NETWATCH = re.compile(r"NETWATCH ping=(-?\d+) jitter=(\d+) loss=([\d.]+)% rate=([\d.]+) gap=([\d.]+)")

p = argparse.ArgumentParser()
p.add_argument("--godot", required=True)
p.add_argument("--output", required=True)
p.add_argument("--role", choices=["pair", "host", "join"], default="pair")
p.add_argument("--address", default="127.0.0.1", help="The host's address (--role join)")
p.add_argument("--port", type=int, default=27150)
p.add_argument("--list", action="store_true", help="(--role host) List the battle with the matchmaker (named Benchmark, room for --players)")
p.add_argument("--lobby", default="", help="(--role join) Join the listed battle with this id, through the matchmaker")
p.add_argument("--players", type=int, default=2, help="Players the host waits for before the battle starts")
p.add_argument("--map-size", type=int, choices=[1024, 2048, 3072], default=2048)
p.add_argument("--warmup", type=float, default=60)
p.add_argument("--duration", type=float, default=30)
p.add_argument("--width", type=int, default=1600)
p.add_argument("--height", type=int, default=900)
p.add_argument("--join-width", type=int, default=1280, help="(--role pair) the joining copy's window")
p.add_argument("--join-height", type=int, default=800)
p.add_argument("--preset", choices=["low", "medium", "high", "ultra"], default="high")
p.add_argument("--set", default="", help="Settings to override, key:value,key:value, after the preset")
p.add_argument("--zoom", type=float, default=130)
p.add_argument("--headless", action="store_true", help="No windows (the line and the simulation only)")
p.add_argument("--timeout", type=float, default=900)
p.add_argument("--linger", type=float, default=None,
               help="Seconds the host's battle stays up after its own report, for players on other computers still measuring (default 120 with --role host)")
a = p.parse_args()

out = Path(a.output).resolve()
out.mkdir(parents=True, exist_ok=True)
if any(out.glob("*.json")):
    raise SystemExit("Use a fresh output directory to avoid stale benchmark results")
user_data = os.environ.get("APPDATA") or str(Path.home() / ("Library/Application Support" if sys.platform == "darwin" else ".local/share"))
sessions = [Path(user_data) / name / "app_userdata/Frontline/local_servers" for name in ("Godot", "godot")]


def command(name, width, height, role_args):
    cmd = [str(Path(a.godot).resolve()), "--path", str(ROOT), "--log-file", str(out / f"{name}.engine.log")]
    cmd += ["--headless"] if a.headless else ["--resolution", f"{width}x{height}", "--position", "-12000,-12000"]
    cmd += ["--", "--novsync", "--set=" + ",".join(["fps_cap:0"] + [kv for kv in a.set.split(",") if kv]), f"--preset={a.preset}",
            f"--port={a.port}", f"--perf-at={a.warmup}", f"--perf-duration={a.duration}",
            f"--perf-json={out / (name + '.json')}", f"--quit-after={a.timeout - 30}", "--focus=0,0", f"--zoom={a.zoom}"]
    if not a.headless:
        cmd += ["--offscreen"]
    if not (a.list or a.lobby):
        cmd += ["--no-stun"]  # (a direct join: no matchmaker)
    return cmd + role_args


def launch(name, cmd):
    log = (out / f"{name}.log").open("w", encoding="utf-8")
    env = dict(os.environ, FL_DEBUG_NET_WATCH="1", FL_DEBUG_LOAD="1", FL_DEBUG_ONLINE="1")
    proc = subprocess.Popen(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, env=env,
                            creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
    return {"name": name, "proc": proc, "log": log, "started": time.monotonic()}


host_args = ["--host", "--relay", "--team=0", f"--players={a.players}", "--ai-allies", f"--map-size={a.map_size}"]
if a.list:
    host_args += ["--list", "--battle-name=Benchmark", f"--max-players={a.players}"]
copies = []
if a.role in ("pair", "host"):
    copies.append(launch("host", command("host", a.width, a.height, host_args)))
if a.role == "pair":
    time.sleep(8)  # (the host's door open first)
    copies.append(launch("join", command("join", a.join_width, a.join_height, ["--join=127.0.0.1", "--team=1"])))
if a.role == "join":
    joining = [f"frontline://join/{a.lobby}"] if a.lobby else [f"--join={a.address}", "--team=1"]
    copies.append(launch("join", command("join", a.width, a.height, joining)))

begun = time.time()
deadline = time.monotonic() + a.timeout
# done once every copy has written its report (or quit)
while time.monotonic() < deadline and not all(c["proc"].poll() is not None or (out / (c["name"] + ".json")).exists() for c in copies):
    time.sleep(1)
time.sleep(3)
linger = a.linger if a.linger is not None else (120 if a.role == "host" else 0)
if linger > 0:
    print(f"(the battle stays up {linger:.0f} s more for the players still measuring)", flush=True)
    time.sleep(linger)
# (the host's game leaving ends the battle: the joining copies report first)
for c in sorted(copies, key=lambda c: c["name"] == "host"):
    if c["proc"].poll() is None:
        c["proc"].terminate()
        try:
            c["proc"].wait(timeout=20)
        except subprocess.TimeoutExpired:
            c["proc"].kill()
    c["log"].close()


def line_report(name, window_s):
    """The NETWATCH samples over the last `window_s` seconds the copy logged."""
    rows = [NETWATCH.search(l) for l in (out / f"{name}.log").read_text(encoding="utf-8", errors="replace").splitlines()]
    rows = [r for r in rows if r][-int(window_s):]
    if not rows:
        return None
    col = lambda i, f=float: [f(r.group(i)) for r in rows]
    summary = lambda xs: {"mean": round(statistics.fmean(xs), 2), "max": max(xs)}
    return {"samples": len(rows), "ping_ms": summary(col(1, int)), "jitter_ms": summary(col(2, int)), "loss_pct": summary(col(3)),
            "sim_rate": summary(col(4)), "gap_ms": summary(col(5))}


result = {"arguments": vars(a), "copies": {}}
for c in copies:
    report = out / (c["name"] + ".json")
    client = json.loads(report.read_text()) if report.exists() else None
    result["copies"][c["name"]] = {
        "exit_code": c["proc"].returncode,
        "fps": client and client.get("fps"), "frames": client and client.get("frames"),
        "loading_ms": client and client.get("loading_ms"), "line": line_report(c["name"], a.duration)}
if a.role in ("pair", "host"):
    # the simulation's own report: the newest session report written since we began
    reports = [f for d in sessions if d.exists() for f in d.glob("*.perf.json") if f.stat().st_mtime >= begun]
    if reports:
        sim = json.loads(max(reports, key=lambda f: f.stat().st_mtime).read_text())
        (out / "simulation.json").write_text(json.dumps(sim, indent=2), encoding="utf-8")
        result["simulation"] = {"ticks": sim.get("ticks"), "loading_ms": sim.get("loading_ms")}
(out / "result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result, indent=2))
raise SystemExit(0 if all(v["frames"] for v in result["copies"].values()) else 1)
