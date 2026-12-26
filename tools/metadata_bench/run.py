"""Measure integer metadata tables in fresh Godot processes on Linux."""

import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LIB = Path("bin/native/libfrontline_sim.so")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def prepare(project, engine):
    if git("status", "--porcelain", "--", "native", "tools/build_native.py"):
        sys.exit("Use a clean native checkout and rebuild with tools/build_native.py.")
    built = ROOT / "native/target/release" / LIB.name
    if not built.exists() or not (ROOT / LIB).exists() or sha(built) != sha(ROOT / LIB):
        sys.exit("Run tools/build_native.py to build and stage the native extension.")
    shutil.copytree(HERE / "fixture", project, dirs_exist_ok=True)
    (project / LIB.parent).mkdir(parents=True)
    shutil.copy(ROOT / LIB, project / LIB)
    if sha(project / LIB) != sha(built):
        sys.exit("The fixture library differs from the release build.")
    shutil.copy(ROOT / "frontline_sim.gdextension", project)
    (project / ".godot").mkdir()
    (project / ".godot/extension_list.cfg").write_text(
        "res://frontline_sim.gdextension\n"
    )
    return " ".join(
        [
            "PIN",
            git("rev-parse", "HEAD"),
            git("rev-parse", "HEAD:native"),
            git("rev-parse", "HEAD:native/Cargo.lock"),
            sha(built),
            sha(engine),
        ]
    )


def measure(project, engine, log):
    command = [
        sys.executable,
        "tools/machine_queue.py",
        "run",
        "sim",
        "--label",
        "metadata tables",
        "--",
        str(engine),
        "--headless",
        "--fixed-fps",
        "30",
        "--path",
        str(project),
        "--",
    ]
    for pair in range(4):
        for width in (128000, 288000):
            modes = ["dict", "packed"]
            if (pair + int(width == 288000)) % 2:
                modes.reverse()
            for mode in modes:
                print(log.name, pair, width, mode, flush=True)
                result = subprocess.run(
                    command + [str(width), mode],
                    cwd=ROOT,
                    text=True,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    timeout=180,
                )
                print("RUN", pair, width, mode, file=log)
                print(result.stdout, file=log, flush=True)
                if (
                    result.returncode
                    or "ERROR" in result.stdout
                    or "PASS" not in result.stdout
                ):
                    sys.exit(result.stdout)


def main():
    engine = Path(os.environ["GODOT"]).resolve()
    with tempfile.TemporaryDirectory() as tmp:
        project = Path(tmp)
        pin = prepare(project, engine)
        for name in ("raw.txt", "tails.txt"):
            if name == "tails.txt":
                shutil.copy(project / "tail.gd", project / "main.gd")
            with Path(name).open("x") as log:
                print(pin, file=log)
                measure(project, engine, log)
    subprocess.run([sys.executable, str(HERE / "summarize.py")], check=True)


if __name__ == "__main__":
    main()
