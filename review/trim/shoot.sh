#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository this may switch between commits; GODOT: the Godot 4.8 binary)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/build_native.py > "$OUT/native-$1.log" 2>&1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	cp "$HERE/trim-shots.gd.txt" tools/showcase/trim-shots.gd
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/trim-shots.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' > tools/showcase/trim-shots.tscn
	python3 tools/launch.py film --res 1600x900 --window minimized --timeout 900 --engine=tools/showcase/trim-shots.tscn -- --perf=0 --preset=cinematic --set=dof:false --scenario=attack --seed=3 --nohud --mood=day "--pictures=$OUT" --when=$1 --settle=120 > "$OUT/shots-$1.log" 2>&1
	rm -f tools/showcase/trim-shots.*
}
one before 34a99b9d3ffb8a9d71bf3cd1f824c825a5ee2454
one after 8ffa560f546d9c2ec5801f2a80213490716dd3e6
for p in "$OUT"/*.png; do sips -s format jpeg -s formatOptions 85 "$p" --out "${p%.png}.jpg" >/dev/null && rm "$p"; done
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add trim pictures" && git push -q
