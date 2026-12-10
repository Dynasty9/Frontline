#!/bin/bash
# usage: loadfreeze-join.sh CLIENTFOLDER PORT [--tracy] [extra client args]
C=$1; PORT=$2; shift 2
H=D:/tracy-godot/run/loadfreeze-plain/run2
mkdir -p $C/host
D:/tracy-godot/run/loadfreeze-plain/run2/Frontline.console.exe --headless -- --host --team=0 --players=2 --seed=3 --map-size=2048 --port=$PORT --quit-after=600 > $C/host/stdout.txt 2>&1 &
HP=$!
sleep 45
FL_PROBE_LOAD=1 python D:/tracy-godot/run/loadfreeze-run.py $C "$@" > $C/stdout.txt 2>&1
kill $HP 2>/dev/null
powershell -NoProfile -Command "Get-CimInstance Win32_Process | ? { \$_.ExecutablePath -like 'D:\tracy-godot\run\loadfreeze-plain\run2\*' } | % { Stop-Process -Id \$_.ProcessId -Force; \"killed host \$(\$_.ProcessId)\" }"
