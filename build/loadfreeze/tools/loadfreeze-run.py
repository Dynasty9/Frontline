"""Run an exported Frontline (Frontline.console.exe + .pck in FOLDER) on the hidden desktop,
optionally under tracy-capture, for the load-freeze measurements.

    python loadfreeze-run.py FOLDER [--tracy] -- GAME SWITCHES
run with > FOLDER/stdout.txt 2>&1
"""
import os, subprocess, sys, time
sys.path.insert(0, r"C:\Users\dines\source\repos\Frontline-loadfreeze\tools")
import launch  # DesktopProcess

folder = os.path.abspath(sys.argv[1])
tracy = "--tracy" in sys.argv
game = sys.argv[sys.argv.index("--") + 1:]
env_extra = {"FL_DEBUG_LOAD": "1"}
os.environ.update(env_extra)
cap = None
if tracy:
	cap = subprocess.Popen([r"D:\tracy-godot\tracy\capture\build\Release\tracy-capture.exe", "-o",
		os.path.join(folder, "game.tracy"), "-f", "-p", "8086"],
		stdout=open(os.path.join(folder, "cap.txt"), "w"), stderr=subprocess.STDOUT)
	time.sleep(1.0)
exe = os.path.join(folder, "Frontline.console.exe")
cmd = [exe, "--audio-driver", "Dummy", "--resolution", "2560x1440", "--", "--perf=0", "--preset=high", "--novsync",
	"--set=fps_cap:0", *game]
print("CMD", subprocess.list2cmdline(cmd), flush=True)
t0 = time.time()
p = launch.DesktopProcess(cmd, folder, 0)
try:
	rc = p.wait(timeout=900)
except subprocess.TimeoutExpired:
	launch._kill_tree(p)
	rc = 124
print("RUNNER game exit %s after %.1f s" % (rc, time.time() - t0), flush=True)
if cap:
	try:
		cap.wait(timeout=120)
	except subprocess.TimeoutExpired:
		cap.kill()
# leftover children (the local server) from this folder
subprocess.run(["powershell", "-NoProfile", "-Command",
	"Get-CimInstance Win32_Process | ? { $_.ExecutablePath -like '%s\\*' } | %% { Stop-Process -Id $_.ProcessId -Force; \"killed leftover $($_.ProcessId)\" }" % folder])
