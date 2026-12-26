#!/bin/bash
# shoot.sh TREE   (TREE: a clean checkout of the repository, with bin/native built, that this may switch between commits)
HERE=$(cd "$(dirname "$0")" && pwd); TREE=$1; OUT=$HERE/out; mkdir -p "$OUT"; cd "$TREE" || exit 1
one() {  # one WHEN COMMIT
	git checkout -q -f $2 || exit 1
	python3 tools/machine_queue.py run build --label "Frontline import $1" -- "$GODOT" --headless --path "$TREE" --import > "$OUT/import-$1.log" 2>&1
	git show faf4f6724363dc874f9ee7c40160b002295e8bda:tools/showcase/wildlife-motion.gd > tools/showcase/wildlife-motion.gd
	[ $1 = before ] && sed -i '' 's/Vector3(0.0, 0.6, 0.46)/Vector3(0.0, 0.58, 0.36)/' tools/showcase/wildlife-motion.gd
	mkdir -p "$OUT/$1"
	python3 tools/launch.py film --res 1920x1080 --window minimized --timeout 1200 --engine=--script --engine=tools/showcase/wildlife-motion.gd -- --perf=0 --scenario=naval --seed=3 --mood=day --preset=cinematic --nohud --set=wildlife:2 --wl-stage=lineup "--wl-out=$OUT/$1" --wl-shots=big,deer,coyote,bear,hare,fish,dolphin,pets > "$OUT/lineup-$1.log" 2>&1
	git checkout -q -f $2
}
one before 4628106c4daad13903e7d3b3776eb0f253ed59da
one after faf4f6724363dc874f9ee7c40160b002295e8bda
for l in "$OUT"/*.log; do tail -40 "$l" > "$l.t"; mv "$l.t" "$l"; done
cd "$HERE" && git add -A . && git commit -qm "Add animal shots" && git pull -q --rebase && git push -q
