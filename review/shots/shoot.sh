#!/bin/bash
# shoot.sh TREE before|after vehicles|buildings   (TREE: an imported checkout; pictures land in review/shots/out)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1 WHEN=$2 WHAT=$3; OUT=$HERE/out; mkdir -p "$OUT"
cp "$HERE/vehicle-in-world.gd.txt" "$TREE/tools/showcase/vehicle-in-world.gd"
cp "$HERE/cinematic-buildings.gd.txt" "$TREE/tools/showcase/cinematic-buildings.gd"
cp "$HERE/cinematic-buildings.tscn.txt" "$TREE/tools/showcase/cinematic-buildings.tscn"
cd "$TREE" || exit 1
jpg() { sips -s format jpeg -s formatOptions 88 "$1" --out "${1%.png}.jpg" >/dev/null && rm "$1"; }
push() { (cd "$HERE" && git add -A out && git commit -qm "Add shots: $1" && git pull -q --rebase && git push -q); }
if [ "$WHAT" = vehicles ]; then
	for n in $(python3 "$HERE/sets.py"); do
		f="$OUT/$n-$WHEN"; [ -f "$f.jpg" ] && continue
		python3 tools/launch.py film --timeout 420 --engine=tools/showcase/vehicle-in-world.tscn -- --scenario=attack --seed=3 --nohud --mood=day --set=dof:false $(python3 "$HERE/sets.py" "$n") --screenshot="$f.png" --shot-at=3 --quit-after=4 > "$OUT/$n-$WHEN.log" 2>&1
		if [ -f "$f.png" ]; then jpg "$f.png"; rm "$OUT/$n-$WHEN.log"; else tail -40 "$OUT/$n-$WHEN.log" > "$OUT/t" && mv "$OUT/t" "$OUT/$n-$WHEN.log"; fi
		push "$n $WHEN"
	done
else
	for set in walls:low_wall_stone,tall_wall,church roofs:watchtower,barracks,dock weapons:mortar_pit:0,at_post:0,at_post:1; do
		if [ "$WHEN" = after ]; then
			case $set in weapons:*) need=assets/arms/mortar.res ;; *) need=assets/town/rubble_wall_color.jpg ;; esac
			[ -f "$need" ] || continue
		fi
		d="$OUT/${set%%:*}-$WHEN"; ls "$d"/*.jpg >/dev/null 2>&1 && continue
		mkdir -p "$d"
		match=(); [ -f "$OUT/${set%%:*}-before/capture.json" ] && match=("--building-match=$OUT/${set%%:*}-before/capture.json")
		python3 tools/launch.py film --timeout 420 --engine=tools/showcase/cinematic-buildings.tscn -- "--building-out=$d" "--building-kinds=${set#*:}" --building-single "${match[@]}" > "$d/log" 2>&1
		tail -20 "$d/log" > "$d/t"; mv "$d/t" "$d/log"
		for p in "$d"/*.png; do [ -f "$p" ] && jpg "$p"; done
		push "${set%%:*} $WHEN"
	done
fi
