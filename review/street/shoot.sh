#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository, with bin/native built, that this may switch between commits)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/build_native.py > "$OUT/native-$1.log" 2>&1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	cp "$HERE/street-shots.gd.txt" tools/showcase/street-shots.gd
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/street-shots.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' > tools/showcase/street-shots.tscn
	python3 tools/launch.py film --res 1920x1080 --window minimized --timeout 900 --engine=tools/showcase/street-shots.tscn -- --perf=0 --preset=cinematic --set=dof:false --scenario=attack --seed=3 --nohud --mood=day "--lineups=$HERE/street.json" "--pictures=$OUT" --when=$1 --settle=90 > "$OUT/street-$1.log" 2>&1
	rm -f tools/showcase/street-shots.*
}
#one before 34a99b9d3ffb8a9d71bf3cd1f824c825a5ee2454
one after 469deab7ef4f3e85ddd97069c4b37620d1172025
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add street shots" && git pull -q --rebase && git push -q
