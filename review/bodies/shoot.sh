#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository, with bin/native built at the "after" commit, that this may switch between commits)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	cp "$HERE/body-shots.gd.txt" tools/showcase/body-shots.gd
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/body-shots.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' > tools/showcase/body-shots.tscn
	for s in "attack land" "naval water"; do set -- $1 $2 $s
		python3 tools/launch.py film --res 1920x1080 --window minimized --timeout 900 --engine=tools/showcase/body-shots.tscn -- --perf=0 --preset=cinematic --set=dof:false --scenario=$3 --seed=3 --nohud --mood=day "--lineups=$HERE/$4.json" "--pictures=$OUT" --when=$1 --settle=90 > "$OUT/$4-$1.log" 2>&1
	done
	rm -f tools/showcase/body-shots.*
}
one before 22b1aff2fed4c98a057d8164c541c25a1b972c17
one after d09efd387692b1bfc8eb38ab3cf46976a436edd4
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add body shots" && git pull -q --rebase && git push -q
