"""Build the numeric simulation extension and stage Godot's export inputs.

On a Mac it builds for both Intel and Apple silicon and joins the two into one
library (lipo), as the Mac app is one download for both. Every platform's copy
of the game must have the extension, or none: it does the battle's sums, and
the script fallback rounds differently, so a replay (a battle played again
from its orders) comes out the same only where the same sums are done."""
from pathlib import Path
import argparse
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("--target", help="Optional Rust target triple for cross compilation")
args = parser.parse_args()
base = ["cargo", "+1.94.0", "build", "--locked", "--release", "--manifest-path", str(ROOT / "native/Cargo.toml")]
destination = ROOT / "bin/native"
destination.mkdir(parents=True, exist_ok=True)
mac = "apple" in args.target if args.target else sys.platform == "darwin"
if mac and not args.target:
    # one library for both kinds of Mac
    built = []
    for triple in ["x86_64-apple-darwin", "aarch64-apple-darwin"]:
        subprocess.run(["rustup", "target", "add", "--toolchain", "1.94.0", triple], cwd=ROOT, check=True)
        subprocess.run(base + ["--target", triple], cwd=ROOT, check=True)
        built.append(str(ROOT / "native/target" / triple / "release/libfrontline_sim.dylib"))
    library = "libfrontline_sim.dylib"
    subprocess.run(["lipo", "-create", "-output", str(destination / library)] + built, cwd=ROOT, check=True)
else:
    cmd = list(base)
    target_dir = ROOT / "native/target"
    if args.target:
        cmd += ["--target", args.target]
        target_dir /= args.target
    subprocess.run(cmd, cwd=ROOT, check=True)
    windows = "windows" in args.target if args.target else sys.platform == "win32"
    library = "frontline_sim.dll" if windows else ("libfrontline_sim.dylib" if mac else "libfrontline_sim.so")
    shutil.copy2(target_dir / "release" / library, destination / library)
(ROOT / "frontline_sim.gdextension").write_text('''[configuration]
entry_symbol = "gdext_rust_init"
compatibility_minimum = "4.6"
reloadable = false

[libraries]
windows.x86_64 = "res://bin/native/frontline_sim.dll"
linux.x86_64 = "res://bin/native/libfrontline_sim.so"
macos = "res://bin/native/libfrontline_sim.dylib"
''', encoding="utf-8")
print(f"Staged {destination / library}")
