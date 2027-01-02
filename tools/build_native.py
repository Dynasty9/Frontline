"""Build the numeric simulation extension and stage Godot's export inputs.

On a Mac it builds for both Intel and Apple silicon and joins the two into one
library (lipo), as the Mac app is one download for both. Every platform's copy
of the game must have the extension, or none: it does the battle's sums, and
the script fallback rounds differently, so a replay (a battle played again
from its orders) comes out the same only where the same sums are done.

--web builds the browser's instead, for whatever machine this is. It needs
Emscripten's emcc, in the version Godot's web engine was compiled by (EMSCRIPTEN:
the browser's console names it as the game starts) and a nightly Rust, since the
standard library has to be built for it too.

--checks keeps the checks on every call between the library and the engine, which
the game goes without as they cost it a tenth of a big battle's tick (native/Cargo.toml):
for the tests, and to find out why the library crashes. The sums are the same."""
from pathlib import Path
import argparse
import os
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
EMSCRIPTEN = "6.0.12"
NIGHTLY = "nightly-2026-12-25"
WASM = "wasm32-unknown-emscripten"
parser = argparse.ArgumentParser()
parser.add_argument("--target", help="Optional Rust target triple for cross compilation")
parser.add_argument("--web", action="store_true", help="Build the browser's copy")
parser.add_argument("--checks", action="store_true", help="Check every call between the library and the engine (for tests)")
args = parser.parse_args()
base = ["cargo", "+1.94.0", "build", "--locked", "--release", "--manifest-path", str(ROOT / "native/Cargo.toml")]
if args.checks:
    base.append("--no-default-features")
destination = ROOT / "bin/native"
destination.mkdir(parents=True, exist_ok=True)
mac = "apple" in args.target if args.target else sys.platform == "darwin"
if args.web:
    emcc = shutil.which("emcc")
    version = subprocess.run([emcc, "--version"], capture_output=True, text=True, check=True).stdout if emcc else "no emcc on the PATH"
    if f" {EMSCRIPTEN} " not in version:
        sys.exit(f"The browser's extension needs Emscripten {EMSCRIPTEN}: {version.splitlines()[0]}")
    subprocess.run(["rustup", "toolchain", "install", NIGHTLY, "--profile", "minimal", "--component", "rust-src", "--target", WASM], cwd=ROOT, check=True)
    cmd = [base[0], f"+{NIGHTLY}", *base[2:], "-Zbuild-std", "--target", WASM, "--features", "web"]
    # a side module, loaded by the engine's own; what it needs is in there already
    flags = "-C link-args=-sSIDE_MODULE=2 -Z default-visibility=hidden -Z link-native-libraries=no"
    subprocess.run(cmd, cwd=ROOT, check=True, env={**os.environ, "RUSTFLAGS": flags})
    library = "frontline_sim.wasm"
    shutil.copy2(ROOT / "native/target" / WASM / "release" / library, destination / library)
elif mac and not args.target:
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
# (The same bytes from every machine: the release unpacks each platform's build
# into one folder at once, and with Windows line endings in one copy, two written
# over each other could leave a scrap of the longer one at the end.)
(ROOT / "frontline_sim.gdextension").write_bytes('''[configuration]
entry_symbol = "gdext_rust_init"
compatibility_minimum = "4.6"
reloadable = false

[libraries]
windows.x86_64 = "res://bin/native/frontline_sim.dll"
linux.x86_64 = "res://bin/native/libfrontline_sim.so"
macos = "res://bin/native/libfrontline_sim.dylib"
web.wasm32 = "res://bin/native/frontline_sim.wasm"
'''.encode())
print(f"Staged {destination / library}")
