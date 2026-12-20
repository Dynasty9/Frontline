"""Run one reproducible scaling case. Report measured frames, never inferred FPS."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]


def within_budget(samples, metric, limit_ms):
    return samples.get("count", 0) > 0 and samples.get(metric, float("inf")) <= limit_ms


def rss(pid):
    if sys.platform == "darwin":
        # (no /proc on a Mac: ps gives the resident set in KiB)
        try:
            return int(subprocess.run(["ps", "-o", "rss=", "-p", str(pid)], capture_output=True, text=True, timeout=5).stdout.strip()) * 1024
        except (OSError, ValueError, subprocess.SubprocessError):
            return None
    if os.name != "nt":
        try:
            return int(Path(f"/proc/{pid}/statm").read_text().split()[1]) * os.sysconf("SC_PAGE_SIZE")
        except (OSError, ValueError):
            return None
    class Counters(ctypes.Structure):
        _fields_ = [("cb", ctypes.c_ulong), ("faults", ctypes.c_ulong)] + [
            (name, ctypes.c_size_t) for name in ("peak", "working", "pool_peak", "pool", "nonpaged_peak", "nonpaged", "pagefile", "pagefile_peak")]
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.OpenProcess.restype = ctypes.c_void_p
    kernel.CloseHandle.argtypes = [ctypes.c_void_p]
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    psapi.GetProcessMemoryInfo.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_ulong]
    handle = kernel.OpenProcess(0x410, False, pid)
    if not handle:
        return None
    counters = Counters()
    counters.cb = ctypes.sizeof(counters)
    try:
        return counters.working if psapi.GetProcessMemoryInfo(handle, ctypes.byref(counters), counters.cb) else None
    finally:
        kernel.CloseHandle(handle)


p = argparse.ArgumentParser()
p.add_argument("--godot", required=True)
p.add_argument("--output", required=True)
p.add_argument("--exported", action="store_true")
p.add_argument("--details", action="store_true", help="Time individual soldier methods; adds profiling overhead")
p.add_argument("--rendered", action="store_true")
p.add_argument("--nohud", action="store_true", help="Hide the HUD to isolate its rendering cost")
p.add_argument("--tail", type=int, default=None, help="Seconds the game runs on after the measurement before it quits (default 15, 60 with --draw-census, 300 with a profile; a slow renderer's census needs far more)")
p.add_argument("--settings-profile", action="store_true", help="After the measurement, time what each graphics setting costs (client.settings.json); the settings file is not changed")
p.add_argument("--ground-profile", action="store_true", help="After the measurement, time each part of the ground shader on the graphics card (client.ground.json)")
p.add_argument("--draw-census", action="store_true", help="After the measurement, attribute draw calls to the scripts that own them (client.draws.json)")
p.add_argument("--require-target", action="store_true", help="Require --rendered with measured frames at most 16.67 ms and simulation ticks at most 33.33 ms")
p.add_argument("--local-server", action="store_true")
p.add_argument("--generated", action="store_true")
p.add_argument("--commanders", action="store_true")
p.add_argument("--map-size", type=int, choices=[1024, 2048, 3072], default=1024)
p.add_argument("--units", type=int, default=500)
p.add_argument("--vehicles", type=int, default=0)
p.add_argument("--mode", choices=["idle", "march", "combat"], default="combat")
p.add_argument("--seed", type=int, default=3)
p.add_argument("--warmup", type=float, default=15)
p.add_argument("--duration", type=float, default=10)
p.add_argument("--zoom", type=float, default=130)
p.add_argument("--width", type=int, default=1280)
p.add_argument("--height", type=int, default=720)
p.add_argument("--preset", choices=["low", "medium", "high", "ultra"], default="high")
p.add_argument("--timeout", type=float, default=300)
p.add_argument("--set", default="", help="Settings to override, key:value,key:value (as the game's --set), after the preset")
p.add_argument("--render-thread", choices=["unsafe", "safe", "separate"], help="Godot's renderer thread model for the client (default: the project's)")
a = p.parse_args()
out = Path(a.output).resolve()
out.mkdir(parents=True, exist_ok=True)
report_path = out / "client.json"
if report_path.exists():
    raise SystemExit("Use a fresh output directory to avoid stale benchmark results")
cmd = [str(Path(a.godot).resolve()), "--log-file", str(out / "engine.log")]
if not a.exported:
    cmd += ["--path", str(ROOT)]
if a.rendered:
    cmd += ["--resolution", f"{a.width}x{a.height}", "--position", "-12000,-12000"]
    if a.render_thread:
        cmd += ["--render-thread", a.render_thread]
else:
    cmd += ["--headless"]
cmd += ["--", "--novsync", "--set=" + ",".join(["fps_cap:0"] + [kv for kv in a.set.split(",") if kv]), "--scenario=stress", f"--units={a.units}", f"--map-size={a.map_size}",
        f"--preset={a.preset}",
        f"--vehicles={a.vehicles}",
        f"--stress-mode={a.mode}", f"--seed={a.seed}", "--team=-1", f"--perf-at={a.warmup}",
        f"--perf-json={report_path}", f"--perf-duration={a.duration}", f"--quit-after={a.warmup+a.duration+(a.tail if a.tail is not None else (300 if a.ground_profile or a.settings_profile else 60 if a.draw_census else 15))}", "--focus=0,0", f"--zoom={a.zoom}"]
with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as port_socket:
    port_socket.bind(("127.0.0.1", 0))
    cmd.append(f"--port={port_socket.getsockname()[1]}")
if a.rendered:
    cmd += ["--offscreen", f"--screenshot={out / 'battle.png'}", f"--shot-at={a.warmup+a.duration+2}"]
if a.details:
    cmd += ["--perf-details"]
if a.nohud:
    cmd += ["--nohud"]
if a.draw_census:
    cmd += ["--draw-census"]
if a.settings_profile:
    cmd += ["--settings-profile"]
if a.ground_profile:
    cmd += ["--ground-profile"]
    os.environ["FL_GROUND_PROFILE"] = "1"
if a.local_server:
    cmd += ["--local-server"]
if a.generated:
    cmd += ["--stress-generated", "--scenery=0"]
if a.commanders:
    cmd += ["--stress-commanders"]
# (Godot's user:// for the project: %APPDATA% on Windows, ~/Library/Application
# Support on a Mac, ~/.local/share elsewhere)
user_data = os.environ.get("APPDATA") or str(Path.home() / ("Library/Application Support" if sys.platform == "darwin" else ".local/share"))
sessions = next((d for d in (Path(user_data) / name / "app_userdata/Frontline/local_servers" for name in ("Godot", "godot")) if d.exists()),
                Path(user_data) / "Godot/app_userdata/Frontline/local_servers")
server_report = None
server_log = None
server_pid = None
client_pid = None
memory = []
started = time.monotonic()
with (out / "stdout.log").open("w", encoding="utf-8") as log:
    proc = subprocess.Popen(cmd, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                            creationflags=subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0)
    client_pid = proc.pid
    while proc.poll() is None and time.monotonic() - started < a.timeout:
        if a.local_server and server_report is None:
            for config in sessions.glob("*.json"):
                try:
                    data = json.loads(config.read_text())
                    if data.get("parent_pid") == proc.pid or data.get("benchmark_output") == str(report_path):
                        server_report = config.with_suffix(".perf.json")
                        server_log = config.with_suffix(".log")
                        server_pid = data.get("child_pid")
                        client_pid = data.get("parent_pid", proc.pid)
                        break
                except (OSError, ValueError):
                    pass
        memory.append({"wall_seconds": time.monotonic()-started, "client_rss": rss(client_pid), "server_rss": rss(server_pid) if server_pid else None})
        time.sleep(0.5)
    timed_out = proc.poll() is None
    if timed_out:
        proc.terminate()
        proc.wait(timeout=20)
    # A broken development build may exit before its normal child cleanup.
    # Only the PIDs recorded by this benchmark's private launch are ours.
    for owned_pid in ({client_pid, server_pid} if timed_out else {server_pid}) - {None, proc.pid}:
        try:
            os.kill(owned_pid, 15)
        except OSError:
            pass
if server_report and server_report.exists():
    shutil.copy2(server_report, out / "server.json")
if server_log and server_log.exists():
    shutil.copy2(server_log, out / "server.log")
result = {"arguments": vars(a), "wall_seconds": time.monotonic()-started,
          "memory": memory,
          "exit_code": proc.returncode, "timed_out": timed_out,
          "client": json.loads(report_path.read_text()) if report_path.exists() else None,
          "draws": json.loads((out / "client.draws.json").read_text()) if (out / "client.draws.json").exists() else None,
          "server": json.loads((out / "server.json").read_text()) if (out / "server.json").exists() else None}
result["errors"] = [f"{path.name}: {line}" for path in [out / "stdout.log", out / "server.log"] if path.exists()
                    for line in path.read_text(encoding="utf-8", errors="replace").splitlines()
                    if "ERROR:" in line and "resources still in use at exit" not in line]
frames = (result["client"] or {}).get("frames", {})
ticks = (result["server"] or result["client"] or {}).get("ticks", {})
frame_budget_ms = 1000 / 60
tick_budget_ms = 1000 / 30
result["budgets"] = {
    "render_60_fps_every_sample": within_budget(frames, "max_ms", frame_budget_ms) if a.rendered else None,
    "render_60_fps_p99": within_budget(frames, "p99_ms", frame_budget_ms) if a.rendered else None,
    "simulation_30hz_every_sample": within_budget(ticks, "max_ms", tick_budget_ms),
    "simulation_30hz_p95": within_budget(ticks, "p95_ms", tick_budget_ms),
}
target_failed = result["budgets"]["render_60_fps_every_sample"] is not True or not result["budgets"]["simulation_30hz_every_sample"]
(out / "result.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
print(json.dumps(result, indent=2))
raise SystemExit(1 if timed_out or proc.returncode != 0 or not result["client"] or (a.local_server and not result["server"]) or result["errors"] or (a.require_target and target_failed) else 0)
