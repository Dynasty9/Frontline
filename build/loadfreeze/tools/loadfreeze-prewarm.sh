#!/bin/bash
# usage: loadfreeze-prewarm.sh NAME [--tracy]  (waits for a quiet PC, runs solo with --prewarm=ready --curtain)
N=$1; shift
D=D:/tracy-godot/run/loadfreeze-prewarm/$N
mkdir -p $D
if [ "$1" == "--tracy" ]; then cp D:/tracy-godot/run/loadfreeze-base/{Frontline.exe,Frontline.console.exe,Frontline.pdb,Frontline.pck,frontline_sim.dll} $D/
else cp D:/tracy-godot/run/loadfreeze-plain/run3/{Frontline.exe,Frontline.console.exe,Frontline.pck,frontline_sim.dll} $D/; fi
for i in $(seq 1 90); do if ! tasklist | grep -qi -E "godot|frontline"; then break; fi; echo "busy $(date +%T)"; sleep 10; done
bash D:/tracy-godot/run/loadfreeze-watch.sh > $D/foreign.txt 2>&1 & W=$!
FL_PROBE_LOAD=1 python D:/tracy-godot/run/loadfreeze-run.py $D "$@" -- --local-server --seed=3 --map-size=2048 --quit-after=35 --prewarm=ready --curtain --hitch-log=$D/load.jsonl --hitch-ms=50 > $D/stdout.txt 2>&1
kill $W
grep -E "^LOAD view: [0-9]+ entities|RUNNER" $D/stdout.txt
echo "foreign: $(awk '{print $3}' $D/foreign.txt | sort -u | tr '\n' ' ')"
