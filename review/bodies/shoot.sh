#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository, with bin/native built at the "after" commit, that this may switch between commits)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	cp "$HERE/body-shots.gd.txt" tools/showcase/body-shots.gd
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/body-shots.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' > tools/showcase/body-shots.tscn
	for s in "attack land" "naval water"; do set -- $1 $2 $s
		python3 tools/launch.py film --res 1920x1080 --window minimized --timeout 900 --engine=tools/showcase/body-shots.tscn -- --perf=0 --preset=cinematic --scenario=$3 --seed=3 --nohud --mood=day "--lineups=$HERE/$4.json" "--pictures=$OUT" --when=$1 --settle=90 > "$OUT/$4-$1.log" 2>&1
	done
	rm -f tools/showcase/body-shots.*
}
one before 728441a9a37aa3ea4191db42fc96ac08fc7612c4
one after 435c4c0a766864d5ab24541ba14bf3972bdd5f7a
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add body shots" && git pull -q --rebase && git push -q
