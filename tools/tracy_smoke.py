"""Check Tracy before a long capture, with one rotating box in an empty project.

    python tools/tracy_smoke.py --tracy-dir PATH --out build/smoke
    python tools/tracy_smoke.py --godot PATH_TO_GODOT --out build/control

Use a fresh output directory for each run. The second form checks the fixture
alone. Keep frames.csv on success too. Times bracket Godot draw signals, not GPU
execution or presentation. Tracy adds overhead. Use the same renderer for pairs.
"""
import argparse
import math
import os
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from tracy_run import EXE, FRAME_ZONE, read_tsv


def frames(out: Path) -> str:
    lines = (out / "godot.log").read_text(encoding="utf-8", errors="replace").splitlines()
    rows = [line.removeprefix("SMOKE,") for line in lines if line.startswith("SMOKE,")]
    header = "frame,total_us,to_pre_draw_us,draw_us,to_next_frame_us,draws"
    (out / "frames.csv").write_text("\n".join([header, *rows]) + "\n", encoding="utf-8")
    if len(rows) != 180 or any(line.startswith(("SCRIPT ERROR:", "ERROR:")) for line in lines):
        raise ValueError(f"expected 180 clean frames, got {len(rows)}. See godot.log")
    times = []
    for i, row in enumerate(rows):
        frame, total, pre, draw, post, draws = map(int, row.split(","))
        if frame != i or draws != 1 or min(pre, draw, post) < 0 or pre + draw + post != total:
            raise ValueError(f"invalid draw interval at frame {i}. See frames.csv")
        times.append(total)
    times.sort()
    values = [f"p{p}={times[math.ceil(len(times) * p / 100) - 1] / 1000:.3f}ms" for p in (50, 95, 99)]
    counts = [f">{limit/1000:g}ms={sum(t > limit for t in times)}" for limit in (16700, 33000, 50000)]
    return " ".join(values + counts)


def smoke(out, engine, folder, port, renderer, report):
    capture = out / "capture.tracy"
    env = dict(os.environ, TRACY_PORT=str(port))
    with tempfile.TemporaryDirectory() as tmp, (out / "godot.log").open("wb") as log:
        project = Path(tmp)
        (project / "project.godot").write_text(
            "config_version=5\n[display]\nwindow/size/viewport_width=640\n"
            "window/size/viewport_height=360\nwindow/vsync/vsync_mode=0\n", encoding="utf-8")
        shutil.copyfile(Path(__file__).with_name("tracy_fixture") / "smoke.gd", project / "smoke.gd")
        cmd = [engine, "--path", tmp, "--audio-driver", "Dummy", "--rendering-method", renderer,
               "--script", "smoke.gd", "--quit-after", "240"]
        cap = None
        late = False
        with (out / "capture.log").open("wb") as helper:
            try:
                if folder:
                    cap = subprocess.Popen([folder / ("tracy-capture" + EXE), "-o", capture,
                                            "-a", "127.0.0.1", "-p", str(port)],
                                           stdout=helper, stderr=subprocess.STDOUT)
                    report(f"capture pid={cap.pid} port={port}")
                    time.sleep(0.5)
                    early = cap.poll()
                    report(f"capture before Godot: {early if early is not None else 'running'}")
                report(f"starting {engine} renderer={renderer}")
                game = subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT, timeout=45)
                report(f"Godot exit={game.returncode}")
                if cap:
                    at_exit = cap.poll()
                    report(f"capture at Godot exit: {at_exit if at_exit is not None else 'running'}")
                    try:
                        report(f"capture exit={cap.wait(timeout=10)}")
                    except subprocess.TimeoutExpired:
                        report("capture still running 10s after Godot exited")
                        late = True
            finally:
                if cap and cap.poll() is None:
                    cap.kill()
                    report(f"stopped capture exit={cap.wait()}")
    report(frames(out))
    if game.returncode:
        raise ValueError("Godot failed. See godot.log")
    if folder:
        if late or early is not None or cap.returncode or not capture.is_file() or not capture.stat().st_size:
            raise ValueError("capture failed or empty. See capture.log and status.log")
        result = subprocess.run([folder / ("tracy-csvexport" + EXE), "-s", "\t", capture],
                                capture_output=True, timeout=15, encoding="utf-8", errors="replace")
        (out / "export.log").write_text(result.stderr, encoding="utf-8")
        report(f"export exit={result.returncode}")
        iterations = sum(int(r.get("counts") or 0) for r in read_tsv(result.stdout) if r.get("name") == FRAME_ZONE)
        if result.returncode or not iterations:
            raise ValueError(f"no verified {FRAME_ZONE} in capture. See export.log")
        report(f"verified {iterations} {FRAME_ZONE} zones")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--godot", type=Path, help="control only, path to a stock executable")
    mode.add_argument("--tracy-dir", type=Path, help="matching Godot and Tracy tools")
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument("--port", type=int, default=8086)
    parser.add_argument("--renderer", default="gl_compatibility")
    args = parser.parse_args()
    folder = args.tracy_dir.resolve() if args.tracy_dir else None
    engine = folder / ("godot" + EXE) if folder else args.godot.resolve()
    out = args.out.resolve()
    if out.exists():
        parser.error("choose a new output directory to avoid reusing an old capture")
    out.mkdir(parents=True)
    start = time.monotonic()
    with (out / "status.log").open("w", encoding="utf-8") as status:
        def report(msg):
            print(f"{time.monotonic()-start:.3f}s {msg}", file=status, flush=True)
            print(msg, flush=True)

        try:
            smoke(out, engine, folder, args.port, args.renderer, report)
        except (OSError, ValueError, subprocess.TimeoutExpired) as exc:
            report(str(exc))
            raise SystemExit(1) from exc


if __name__ == "__main__":
    main()
