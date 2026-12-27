#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository, with bin/native built, that this may switch between commits)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	cp "$HERE/field-shots.gd.txt" tools/showcase/field-shots.gd
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/field-shots.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' > tools/showcase/field-shots.tscn
	python3 tools/launch.py film --res 1920x1080 --window minimized --timeout 900 --engine=tools/showcase/field-shots.tscn -- --perf=0 --preset=cinematic --set=dof:false --scenario=attack --seed=3 --nohud --mood=day "--lineups=$HERE/field.json" "--pictures=$OUT" --when=$1 --settle=90 > "$OUT/field-$1.log" 2>&1
	python3 tools/launch.py look --res 1920x1080 --window minimized --timeout 900 -- --perf=0 --preset=cinematic --set=dof:false --scenario=stone_ford --seed=3 --nohud --mood=day --focus=-40,0 --zoom=14 "--screenshot=$OUT/ford-$1.png" --shot-at=60 --quit-after=62 > "$OUT/ford-$1.log" 2>&1
	python3 tools/launch.py look --res 1920x1080 --window minimized --timeout 900 -- --perf=0 --preset=cinematic --set=dof:false --scenario=bridge_ai --seed=3 --nohud --mood=day --focus=-28,8 --zoom=13 "--screenshot=$OUT/bank-$1.png" --shot-at=8 --quit-after=10 > "$OUT/bank-$1.log" 2>&1
	rm -f tools/showcase/field-shots.*
	for p in "$OUT"/*-$1.png; do [ -f "$p" ] && sips -s format jpeg -s formatOptions 92 "$p" --out "${p%.png}.jpg" >/dev/null && rm "$p"; done
}
one before 22b1aff2fed4c98a057d8164c541c25a1b972c17
one after b5ae1f3fc29774be1dd2e0bf7c588d18ece9cd78
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add field shots" && git pull -q --rebase && git push -q
