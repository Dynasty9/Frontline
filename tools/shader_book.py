#!/usr/bin/env python3
"""Collects the shaders battles use, for an export to compile (assets/shader_book).

Godot's shader baker compiles the shaders of materials saved as files, and the
game makes most of its own in code. So before an export this plays a few short
battles without drawing them, started as a player starts one (a battle only
watched has no barracks). Between them they cover the countries, the weather,
the map sizes and the graphics presets, and they save one material for each
different shader (scripts/test/shader_book.gd). Import the project again
afterwards.

    python3 tools/shader_book.py [--godot PATH] [--jobs N]
"""
import argparse
import concurrent.futures
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
BOOK = ROOT / "assets" / "shader_book"
BATTLES = [
    ["--map-size=1024", "--seed=3", "--biome=valley", "--mood=day", "--preset=cinematic", "--team=0"],
    ["--map-size=2048", "--seed=3", "--biome=marsh", "--mood=rain", "--preset=high", "--team=1"],
    ["--map-size=3072", "--seed=3", "--biome=desert", "--mood=sandstorm", "--preset=medium", "--team=0"],
    ["--map-size=1024", "--seed=7", "--biome=steppe", "--mood=snow", "--preset=low", "--team=1"],
    ["--map-size=2048", "--seed=7", "--biome=forest", "--mood=rain_night", "--preset=ultra", "--team=0"],
]
TIMEOUT = 420


def play(godot: str, battle: list[str], folder: pathlib.Path) -> int:
    command = [godot, "--path", str(ROOT), "--rendering-driver", "dummy", "--audio-driver", "Dummy",
               "--resolution", "320x180", "--", "--aivai", "--local-server", *battle, f"--shader-book={folder}",
               "--shader-book-at=4", "--quit-after=6"]
    if sys.platform.startswith("linux") and not os.environ.get("DISPLAY"):
        command = ["xvfb-run", "-a", *command]
    log = folder.with_suffix(".log")
    with log.open("wb") as out:
        try:
            subprocess.run(command, stdout=out, stderr=subprocess.STDOUT, timeout=TIMEOUT, check=False)
        except subprocess.TimeoutExpired:
            pass
    found = len(list(folder.glob("*.tres"))) if folder.exists() else 0
    print(f"{' '.join(battle)}: {found} shaders", flush=True)
    if found == 0:
        print(log.read_text(errors="replace")[-1200:])
    return found


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=os.environ.get("GODOT", str(pathlib.Path.home() / "godot" / "godot")))
    parser.add_argument("--jobs", type=int, default=2, help="battles at a time")
    options = parser.parse_args()
    shutil.rmtree(BOOK, ignore_errors=True)
    BOOK.mkdir(parents=True)
    with tempfile.TemporaryDirectory() as scratch, concurrent.futures.ThreadPoolExecutor(options.jobs) as pool:
        folders = [pathlib.Path(scratch) / str(i) for i in range(len(BATTLES))]
        found = list(pool.map(lambda battle, folder: play(options.godot, battle, folder), BATTLES, folders))
        for folder in folders:
            for page in folder.glob("*.tres") if folder.exists() else []:
                shutil.copy(page, BOOK / page.name)
    print(f"{len(list(BOOK.glob('*.tres')))} different shaders in {BOOK.relative_to(ROOT)}")
    return 0 if all(found) else 1


if __name__ == "__main__":
    sys.exit(main())
