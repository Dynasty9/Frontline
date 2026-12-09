#!/usr/bin/env python3
"""Run the game (or any tool that runs it) under the Tracy profiler, and say
where the slow frames went.

Needs a Godot compiled with Tracy (profiler=tracy; .github/workflows/tracy.yml
builds one for Linux and Windows and keeps it as an artifact) and Tracy's
command-line tools tracy-capture and tracy-csvexport from the same Tracy
version. Point at them with --tracy-dir (or FL_TRACY_DIR), a folder holding
godot(.exe), tracy-capture(.exe) and tracy-csvexport(.exe).

    python tools/tracy_run.py --out build/tracy/stress -- \\
        python tools/benchmark_scaling.py --godot {godot} --output build/tracy/stress/bench ...

    python tools/tracy_run.py --out build/tracy/aivai -- \\
        {godot} --headless --path . -- --aivai --quit-after=60

{godot} in the command becomes the Tracy build's path. The capture starts
listening before the game does and ends when the game closes, so the whole
run is in it, every thread, the engine's insides and every GDScript function
by name. Written to --out:

    capture.tracy   open it in the Tracy app (tracy-profiler) for the full picture
    zones.tsv       every kind of zone: count, total, mean, worst
    summary.txt     the busiest zones, then the slowest frames each as a tree

    python tools/tracy_run.py --summarize DIR   re-reads DIR/capture.tracy
"""
from __future__ import annotations

import argparse
import csv
import io
import os
import shutil
import subprocess
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXE = ".exe" if os.name == "nt" else ""
FRAME_ZONE = "Main::iteration"  # (main/main.cpp: one per frame)


@dataclass
class Zone:
    name: str
    src: str
    start: int  # ns since the capture began
    ns: int
    thread: str
    kids: list[Zone] = field(default_factory=list)

    @property
    def end(self) -> int:
        return self.start + self.ns


def tool(folder: Path, name: str) -> Path:
    for p in (folder / (name + EXE), folder / name):
        if p.exists():
            return p
    found = shutil.which(name)
    if found:
        return Path(found)
    sys.exit(f"tracy_run: no {name} in {folder} or on PATH (build it with .github/workflows/tracy.yml)")


def read_tsv(text: str) -> list[dict[str, str]]:
    return list(csv.DictReader(io.StringIO(text), delimiter="\t", quoting=csv.QUOTE_NONE))


def export(csvexport: Path, capture: Path, *flags: str) -> list[dict[str, str]]:
    out = subprocess.run([str(csvexport), "-s", "\t", *flags, str(capture)], capture_output=True, text=True,
                         encoding="utf-8", errors="replace", check=True).stdout
    return read_tsv(out)


def zones_of(rows: list[dict[str, str]]) -> list[Zone]:
    out = []
    for r in rows:
        try:
            out.append(Zone(r["name"], f"{r['src_file']}:{r['src_line']}", int(r["ns_since_start"]),
                            int(r["exec_time_ns"]), r["thread"]))
        except (KeyError, ValueError):
            continue
    return out


def nest(zones: list[Zone]) -> list[Zone]:
    """Each thread's zones as trees (a zone inside another's time is its child)."""
    roots: list[Zone] = []
    by_thread: dict[str, list[Zone]] = {}
    for z in zones:
        by_thread.setdefault(z.thread, []).append(z)
    for zs in by_thread.values():
        zs.sort(key=lambda z: (z.start, -z.ns))
        stack: list[Zone] = []
        for z in zs:
            while stack and z.start >= stack[-1].end:
                stack.pop()
            if stack:
                stack[-1].kids.append(z)
            else:
                roots.append(z)
            stack.append(z)
    return roots


def slow_frames(roots: list[Zone], top: int) -> list[Zone]:
    frames = []

    def walk(z: Zone) -> None:
        if z.name == FRAME_ZONE:
            frames.append(z)
            return
        for k in z.kids:
            walk(k)

    for r in roots:
        walk(r)
    return sorted(frames, key=lambda z: -z.ns)[:top]


def tree_lines(z: Zone, min_ns: int, depth: int = 0, max_depth: int = 8) -> list[str]:
    ms = z.ns / 1e6
    lines = [f"{'  ' * depth}{ms:8.2f} ms  {z.name}" + (f"  ({z.src})" if z.src.startswith("res://") else "")]
    if depth >= max_depth:
        return lines
    kids = sorted(z.kids, key=lambda k: -k.ns)
    shown = [k for k in kids if k.ns >= min_ns]
    for k in shown:
        lines += tree_lines(k, min_ns, depth + 1, max_depth)
    covered = sum(k.ns for k in z.kids)
    if z.kids and z.ns - covered >= min_ns:
        lines.append(f"{'  ' * (depth + 1)}{(z.ns - covered) / 1e6:8.2f} ms  (in {z.name} itself)")
    rest = sum(k.ns for k in kids if k.ns < min_ns)
    if rest >= min_ns:
        lines.append(f"{'  ' * (depth + 1)}{rest / 1e6:8.2f} ms  ({len(kids) - len(shown)} smaller)")
    return lines


def summarize(zone_rows: list[dict[str, str]], events: list[Zone], frames: int, busiest: int) -> str:
    out = ["Busiest zones (whole run, every thread):", f"{'total ms':>10} {'count':>8} {'mean ms':>9} {'worst ms':>9}  zone"]
    rows = []
    for r in zone_rows:
        try:
            rows.append((int(r["total_ns"]), int(r["counts"]), float(r["mean_ns"]), int(r["max_ns"]), r["name"], r["src_file"]))
        except (KeyError, ValueError):
            continue
    rows.sort(key=lambda r: -r[0])
    for t, n, mean, worst, name, src in rows[:busiest]:
        where = f"  ({src})" if src.startswith("res://") else ""
        out.append(f"{t / 1e6:10.1f} {n:8d} {mean / 1e6:9.3f} {worst / 1e6:9.2f}  {name}{where}")
    roots = nest(events)
    slow = slow_frames(roots, frames)
    if slow:
        out += ["", f"Slowest frames ({FRAME_ZONE}), each as a tree of what ran in it:"]
        for f in slow:
            out += ["", f"frame at {f.start / 1e9:.2f} s:"] + tree_lines(f, min_ns=max(500_000, f.ns // 100))
    else:
        out += ["", f"No {FRAME_ZONE} zones: is this a Tracy build of Godot?"]
    return "\n".join(out) + "\n"


def analyse(out: Path, csvexport: Path, frames: int, busiest: int) -> str:
    capture = out / "capture.tracy"
    zone_rows = export(csvexport, capture)
    with (out / "zones.tsv").open("w", encoding="utf-8") as f:
        if zone_rows:
            w = csv.DictWriter(f, fieldnames=list(zone_rows[0].keys()), delimiter="\t")
            w.writeheader()
            w.writerows(zone_rows)
    events = zones_of(export(csvexport, capture, "-u"))
    text = summarize(zone_rows, events, frames, busiest)
    (out / "summary.txt").write_text(text, encoding="utf-8")
    return text


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--tracy-dir", default=os.environ.get("FL_TRACY_DIR", str(Path.home() / "godot-tracy")))
    p.add_argument("--out", help="Folder for the capture and its summary")
    p.add_argument("--port", type=int, default=8086, help="The port the game's Tracy client listens on")
    p.add_argument("--frames", type=int, default=5, help="How many of the slowest frames to break down")
    p.add_argument("--busiest", type=int, default=30, help="How many zones to list by total time")
    p.add_argument("--timeout", type=float, default=1800)
    p.add_argument("--summarize", metavar="DIR", help="Only summarize DIR/capture.tracy again")
    p.add_argument("command", nargs=argparse.REMAINDER)
    a = p.parse_args()
    folder = Path(a.tracy_dir)
    csvexport = tool(folder, "tracy-csvexport")
    if a.summarize:
        print(analyse(Path(a.summarize), csvexport, a.frames, a.busiest), end="")
        return
    cmd = a.command[1:] if a.command[:1] == ["--"] else a.command
    if not a.out or not cmd:
        p.error("give --out and a command after --")
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    godot = tool(folder, "godot")
    cmd = [str(godot) if c == "{godot}" else c.replace("{godot}", str(godot)) for c in cmd]
    env = dict(os.environ, TRACY_PORT=str(a.port), FL_TRACY_GODOT=str(godot))
    # (listening first: Tracy's client keeps what it records until someone connects)
    with (out / "capture.log").open("w", encoding="utf-8") as log:
        cap = subprocess.Popen([str(tool(folder, "tracy-capture")), "-o", str(out / "capture.tracy"), "-f",
                                "-a", "127.0.0.1", "-p", str(a.port)], stdout=log, stderr=subprocess.STDOUT)
        time.sleep(0.5)
        code = subprocess.call(cmd, cwd=ROOT, env=env, timeout=a.timeout)
        try:
            cap.wait(timeout=300)  # (it saves once the game has gone)
        except subprocess.TimeoutExpired:
            cap.terminate()
            sys.exit("tracy_run: the capture never finished (did the game connect?); see capture.log")
    if not (out / "capture.tracy").exists():
        sys.exit("tracy_run: no capture was saved; see capture.log")
    print(analyse(out, csvexport, a.frames, a.busiest), end="")
    print(f"\ncapture: {out / 'capture.tracy'} (open in tracy-profiler)")
    sys.exit(code)


if __name__ == "__main__":
    main()
