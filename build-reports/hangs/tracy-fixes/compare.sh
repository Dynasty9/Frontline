#!/bin/bash
# compare.sh ALL_CSV BATTLE_START_S DURATION_S
# Main-thread frames in [start, start+dur], and the zones the fixes target.
f=$1; s=$2; d=$3
grep -a -E '^(Main::iteration|add_surface_from_arrays|_check_bake|_bake_static|rename_absolute|RenderingServer::sync|_shadow_proxy|_emit_group|_job_step|step|_build|wait_for_task_completion),' "$f" | awk -F, -v s="$s" -v d="$d" '
BEGIN { lo = s * 1e9; hi = (s + d) * 1e9 }
$4 < lo || $4 > hi { next }
{ ms = $5 / 1e6; src = $2; sub(/.*\//, "", src); key = $1 " " src ":" $3 }
$1 == "Main::iteration" && $6 == "1" {
	n++; if (ms > 33) a++; if (ms > 50) b++; if (ms > 100) c++; if (ms > 250) e++
	if ($4 > lo + 3e9 && ms > mx) { mx = ms; mxt = $4 / 1e9 }
	if (ms > 50) list = list sprintf("    %8.1f s %7.1f ms\n", $4 / 1e9, ms)
	next
}
$1 != "Main::iteration" {
	th = ($6 == "1") ? "main" : "worker"
	k = th " " key; cnt[k]++; tot[k] += ms; if (ms > mxz[k]) mxz[k] = ms
	if (ms > 10) over[k]++
}
END {
	printf "window %.1f..%.1f s: frames %d, >33 %d, >50 %d, >100 %d, >250 %d; max after the first 3 s %.1f ms at %.1f s\n", s, s + d, n, a, b, c, e, mx, mxt
	printf "frames > 50 ms:\n%s", list
	printf "zones: max ms, count, total ms, count > 10 ms, thread name src\n"
	for (k in cnt) printf "  %8.1f %7d %9.1f %4d  %s\n", mxz[k], cnt[k], tot[k], over[k], k | "sort -rn"
}'
