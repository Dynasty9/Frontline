"""Slow main-thread frames of a Tracy capture during a battle load.

    python loadfreeze-frames.py DIR [label]
DIR holds marks.tsv (Main::iteration and _load_done rows) and main.sorted.tsv (thread-1 zones
sorted by start). Writes DIR/load_frames.txt.
"""
import sys
from collections import defaultdict

d = sys.argv[1]
label = sys.argv[2] if len(sys.argv) > 2 else d
rows = [l.rstrip("\n").split("\t") for l in open(d + "/marks.tsv", encoding="utf-8", errors="replace")]
frames = sorted((int(r[3]), int(r[4])) for r in rows if r[0] == "Main::iteration")
lift = max(int(r[3]) + int(r[4]) for r in rows if r[0] == "_load_done")
stage0 = min(int(r[3]) for r in rows if r[0] == "_load_stage")
first = frames[0][0]

load_frames = [f for f in frames if f[0] <= lift]
slow = [f for f in load_frames if f[1] > 50e6]
top5 = sorted(load_frames, key=lambda f: -f[1])[:5]
post = [f for f in frames if lift < f[0] <= lift + 30e9 and f[1] > 200e6]
wins = sorted(set(slow) | set(top5) | set(post) | {(0, first)})


class Z:
	__slots__ = ("name", "src", "start", "ns", "kids")

	def __init__(s, name, src, start, ns):
		s.name, s.src, s.start, s.ns, s.kids = name, src, start, ns, []


def label_of(z):
	if z.src.startswith("res://"):
		return "%s (%s)" % (z.name, z.src.replace("res://scripts/", ""))
	return z.name


def analyse(win, zs):
	zs.sort(key=lambda z: (z.start, -z.ns))
	roots, stack = [], []
	for z in zs:
		while stack and z.start >= stack[-1].start + stack[-1].ns:
			stack.pop()
		(stack[-1].kids if stack else roots).append(z)
		stack.append(z)
	selfs = defaultdict(int)
	gd_self = 0

	def walk(z, path):
		nonlocal gd_self
		p = path + (label_of(z),)
		s = z.ns - sum(k.ns for k in z.kids)
		selfs[p] += s
		if z.src.startswith("res://"):
			gd_self += s
		for k in z.kids:
			walk(k, p)

	covered = 0
	for r in roots:
		walk(r, ())
		covered += r.ns
	return selfs, gd_self, roots


def short(p):
	# drop the engine's frame scaffolding, keep the tail
	skip = {"Main::iteration", "SceneTree::process", "SceneTree::physics_process", "Main::iteration::process"}
	q = [x for x in p if x not in skip]
	if len(q) > 6:
		q = q[:1] + ["..."] + q[-5:]
	return " > ".join(q)


results = {}
wi = 0
cur = []
src = open(d + "/main.sorted.tsv", encoding="utf-8", errors="replace")
next(src, None)
for line in src:
	c = line.split("\t")
	try:
		st = int(c[3]); ns = int(c[4])
	except (ValueError, IndexError):
		continue
	while wi < len(wins) and st >= wins[wi][0] + wins[wi][1]:
		results[wins[wi]] = analyse(wins[wi], cur)
		cur = []
		wi += 1
	if wi >= len(wins):
		break
	w0, wl = wins[wi]
	if st >= w0:
		cur.append(Z(c[0], "%s:%s" % (c[1], c[2]), st, ns))
while wi < len(wins):
	results[wins[wi]] = analyse(wins[wi], cur)
	cur = []
	wi += 1

out = []
P = out.append
P("Load freeze frames: %s" % label)
P("Times are seconds since the Tracy capture began (the game started ~1 s in). Tracy inflates GDScript 1.5-3x.")
P("first frame %.2f s | world created (the long frame) ~%.2f s | first _load_stage %.2f s | curtain lift (last _load_done) %.2f s = %.1f s after the first frame" % (first / 1e9, top5[0][0] / 1e9, stage0 / 1e9, lift / 1e9, (lift - first) / 1e9))
P("call paths: the 3 paths with most self time (time in that zone not covered by a child zone), outermost engine frames left out")
P("frames up to the lift: %d; over 50 ms: %d, totalling %.1f s; over 1 s: %d" % (len(load_frames), len(slow), sum(f[1] for f in slow) / 1e9, sum(1 for f in slow if f[1] > 1e9)))
P("")


def block(f, title="", n=3):
	selfs, gd, roots = results.get(f, ({}, 0, []))
	P("%s%7.2f s  %8.1f ms  (%.2f s after the first frame)" % (title, f[0] / 1e9, f[1] / 1e6, (f[0] - first) / 1e9))
	for p, s in sorted(selfs.items(), key=lambda kv: -kv[1])[:n]:
		P("      %8.1f ms self  %s" % (s / 1e6, short(p)))


P("== Startup before the first frame (engine and autoload init) ==")
block((0, first), n=8)
P("")
P("== The 5 longest frames up to the lift ==")
for f in top5:
	block(f, n=12)
P("")
P("== Every frame over 50 ms up to the lift, in order ==")
for f in slow:
	block(f)
P("")
P("== Frames over 200 ms in the 30 s after the lift ==")
for f in post:
	block(f)
open(d + "/load_frames.txt", "w", encoding="utf-8").write("\n".join(out) + "\n")
print("\n".join(out[:60]))
