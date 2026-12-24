#!/bin/bash
# shoot.sh TREE before|after vehicles|buildings   (TREE: an imported checkout; pictures land in review/shots/out)
# Each call is one run of the game that takes every picture, so it waits for its turn in the queue once.
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1 WHEN=$2 WHAT=$3; OUT=$HERE/out; mkdir -p "$OUT"
S=$TREE/tools/showcase
for n in vehicle-shots cinematic-buildings; do
	cp "$HERE/$n.gd.txt" "$S/$n.gd"
	printf '[gd_scene load_steps=2 format=3]\n[ext_resource type="Script" path="res://tools/showcase/%s.gd" id="1"]\n[node name="Stage" type="Node"]\nscript = ExtResource("1")\n' "$n" > "$S/$n.tscn"
done
cd "$TREE" || exit 1
if [ "$WHAT" = vehicles ]; then
	python3 "$HERE/sets.py" > "$OUT/lineups.json"
	SCENE=tools/showcase/vehicle-shots.tscn
	ARGS=(--scenario=attack --seed=3 --nohud --mood=day --set=dof:false "--lineups=$OUT/lineups.json" "--pictures=$OUT" "--when=$WHEN")
	done_yet() { ls "$OUT"/ground-front-$WHEN.jpg; }
else
	D=$OUT/buildings-$WHEN; [ -f "$TREE/assets/arms/mortar.res" ] && D=$OUT/weapons-$WHEN; mkdir -p "$D"
	SCENE=tools/showcase/cinematic-buildings.tscn
	ARGS=("--building-out=$D" --building-single --building-kinds=low_wall_stone,tall_wall,church,watchtower,barracks,dock,mortar_pit:0,at_post:0,at_post:1)
	[ -f "$OUT/buildings-before/capture.json" ] && ARGS+=("--building-match=$OUT/buildings-before/capture.json")
	done_yet() { ls "$D"/*post:1.png "$D"/*post_1.png 2>/dev/null | head -1 | grep .; }
fi
LOG=$OUT/$WHAT-$WHEN.log
# (this Godot refuses launch.py's hidden Mac window, --embedded: a small-footprint window instead)
python3 tools/launch.py film --res 2560x1440 --window minimized --timeout 900 --engine=$SCENE -- "${ARGS[@]}" > "$LOG" 2>&1
if ! done_yet >/dev/null 2>&1; then
	python3 tools/machine_queue.py run render --label "Frontline shots $WHAT $WHEN" -- "$GODOT" --path "$TREE" --windowed --resolution 2560x1440 --position 0,0 --fixed-fps 30 --audio-driver Dummy $SCENE -- --perf=0 --preset=cinematic "${ARGS[@]}" >> "$LOG" 2>&1
fi
for p in "$OUT"/buildings-*/*.png "$OUT"/weapons-*/*.png; do
	[ -f "$p" ] && sips -s format jpeg -s formatOptions 90 "$p" --out "${p%.png}.jpg" >/dev/null && rm "$p"
done
grep -v "queued for the render slot" "$LOG" | tail -60 > "$LOG.t"; mv "$LOG.t" "$LOG"
cd "$HERE" && git add -A out && git commit -qm "Add shots: $WHAT $WHEN" && git pull -q --rebase && git push -q
