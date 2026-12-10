#!/usr/bin/env bash
# Plays a battle's orders twice on Linux, once with the system's maths and once
# with every maths-library answer one bit off (wobble_libm.c, standing in for
# another computer's), and names the first thing that differs between them.
#
#   GODOT=~/godot/godot tools/xplat/wobble.sh [ORDERS.flr] [SECONDS] [TICKS]
#
# Prints "identical" when nothing the game does leans on the system's maths.
set -euo pipefail
cd "$(dirname "$0")/../.."
orders=${1:-tests/fixtures/xplat/battle.flr}
seconds=${2:-4}
ticks=${3:-90}
godot=${GODOT:-godot}
out=${WOBBLE_OUT:-build/xplat}
mkdir -p "$out"
cc -O2 -fno-builtin -shared -fPIC -o "$out/wobble_libm.so" tools/xplat/wobble_libm.c -ldl -lm
rm -rf "$out/plain" "$out/wobbled"
play() {
  "$godot" --headless --fixed-fps 30 --path . -- --play-orders="$orders" --state-dump="$PWD/$out/$1" \
    --state-dump-ticks="$ticks" --quit-after="$seconds" > "$out/$1.log" 2>&1
}
play plain &
LD_PRELOAD="$PWD/$out/wobble_libm.so" play wobbled &
wait
python3 tools/xplat/compare.py "$out/plain" "$out/wobbled"
