#!/usr/bin/env python3
"""The slowest frames (and battle ticks) of a stutter trace, as indented trees.

A trace written by the game (PerfTrace: --trace-spikes, or the console's
`trace`) opens as a timeline and flame chart in https://ui.perfetto.dev. This
reads the same file in a terminal: each of the slowest frames with the spans
inside it nested under it, and what the simulation (when it ran apart) was
doing over the same milliseconds.

    python tools/trace_top.py TRACE.json [--frames 3] [--min-ms 0.5]
"""
import argparse
import json
import sys

ROOTS = ("frame", "battle tick")


def tree(spans, root, min_ms, depth, out):
    """Prints the spans inside `root`, nested by time, biggest first."""
    end = root["ts"] + root["dur"]
    inside = [s for s in spans if s is not root and s["ts"] >= root["ts"] and s["ts"] + s["dur"] <= end + 1]
    # the direct children: inside root and not inside another span inside it
    kids = []
    for s in sorted(inside, key=lambda s: (s["ts"], -s["dur"])):
        if any(k["ts"] <= s["ts"] and s["ts"] + s["dur"] <= k["ts"] + k["dur"] + 1 for k in kids):
            continue
        kids.append(s)
    for k in sorted(kids, key=lambda s: -s["dur"]):
        if k["dur"] / 1000.0 < min_ms:
            continue
        out.append("%s%-28s %8.1f ms" % ("  " * depth, k["name"], k["dur"] / 1000.0))
        tree(inside, k, min_ms, depth + 1, out)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("trace")
    ap.add_argument("--frames", type=int, default=3, help="how many of the slowest to show")
    ap.add_argument("--min-ms", type=float, default=0.5, help="leave out spans shorter than this")
    a = ap.parse_args()
    with open(a.trace, encoding="utf-8") as f:
        events = json.load(f)
    if isinstance(events, dict):
        events = events.get("traceEvents", [])
    names = {e["pid"]: e["args"]["name"] for e in events if e.get("ph") == "M" and e.get("name") == "process_name"}
    spans = {}
    for e in events:
        if e.get("ph") == "X":
            spans.setdefault(e["pid"], []).append(e)
    t0 = min((s["ts"] for ss in spans.values() for s in ss), default=0)
    for pid, ss in sorted(spans.items()):
        roots = sorted((s for s in ss if s["name"] in ROOTS), key=lambda s: -s["dur"])[: a.frames]
        if not roots:
            continue
        print("== %s: the %d slowest of %d %ss" % (names.get(pid, pid), len(roots), sum(1 for s in ss if s["name"] in ROOTS), roots[0]["name"]))
        for r in roots:
            print("%s %.1f ms at +%.3f s" % (r["name"], r["dur"] / 1000.0, (r["ts"] - t0) / 1e6))
            out = []
            tree(ss, r, a.min_ms, 1, out)
            print("\n".join(out))
            # what the other process did meanwhile
            for other, os_ in spans.items():
                if other == pid:
                    continue
                over = [s for s in os_ if s["name"] in ROOTS and s["ts"] < r["ts"] + r["dur"] and s["ts"] + s["dur"] > r["ts"]]
                if over:
                    busy = sum(s["dur"] for s in over) / 1000.0
                    print("  (meanwhile %s: %d %ss, %.1f ms)" % (names.get(other, other), len(over), over[0]["name"], busy))
            print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
