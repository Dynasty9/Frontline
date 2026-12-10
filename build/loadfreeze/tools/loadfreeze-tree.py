"""Print the main-thread call tree (top-down) of frames starting at given capture times.

    python loadfreeze-tree.py DIR T1 [T2 ...]   (T in seconds, as in load_frames.txt)
Needs DIR/marks.tsv and DIR/main.sorted.tsv. Zones under max(2 ms, 0.5% of the frame) are summed per parent.
"""
import sys

d = sys.argv[1]
want = [float(t) for t in sys.argv[2:]]
frames = sorted((int(r[3]), int(r[4])) for r in (l.rstrip("\n").split("\t") for l in open(d + "/marks.tsv", encoding="utf-8", errors="replace")) if r[0] == "Main::iteration")
wins = []
for t in want:
	f = min(frames, key=lambda f: abs(f[0] / 1e9 - t))
	wins.append(f)
wins.sort()


class Z:
	__slots__ = ("name", "src", "start", "ns", "kids")

	def __init__(s, name, src, start, ns):
		s.name, s.src, s.start, s.ns, s.kids = name, src, start, ns, []


def lab(z):
	return "%s (%s)" % (z.name, z.src.replace("res://scripts/", "")) if z.src.startswith("res://") else z.name


def tree(z, out, min_ns, depth=0):
	out.append("%s%8.1f ms  %s" % ("  " * depth, z.ns / 1e6, lab(z)))
	kids = sorted(z.kids, key=lambda k: -k.ns)
	shown = [k for k in kids if k.ns >= min_ns]
	for k in shown:
		tree(k, out, min_ns, depth + 1)
	small = [k for k in kids if k.ns < min_ns]
	if small and sum(k.ns for k in small) >= min_ns:
		names = {}
		for k in small:
			names[lab(k)] = names.get(lab(k), 0) + k.ns
		top = sorted(names.items(), key=lambda kv: -kv[1])[:3]
		out.append("%s%8.1f ms  (%d smaller: %s)" % ("  " * (depth + 1), sum(k.ns for k in small) / 1e6, len(small), ", ".join("%s %.1f" % (n, v / 1e6) for n, v in top)))
	selfns = z.ns - sum(k.ns for k in z.kids)
	if z.kids and selfns >= min_ns:
		out.append("%s%8.1f ms  (self)" % ("  " * (depth + 1), selfns / 1e6))


cur, wi = [], 0
res = {}
src = open(d + "/main.sorted.tsv", encoding="utf-8", errors="replace")
for line in src:
	c = line.split("\t")
	try:
		st = int(c[3]); ns = int(c[4])
	except (ValueError, IndexError):
		continue
	while wi < len(wins) and st >= wins[wi][0] + wins[wi][1]:
		res[wins[wi]] = cur; cur = []; wi += 1
	if wi >= len(wins):
		break
	if st >= wins[wi][0]:
		cur.append(Z(c[0], "%s:%s" % (c[1], c[2]), st, ns))
while wi < len(wins):
	res[wins[wi]] = cur; cur = []; wi += 1

for f in wins:
	zs = sorted(res[f], key=lambda z: (z.start, -z.ns))
	roots, stack = [], []
	for z in zs:
		while stack and z.start >= stack[-1].start + stack[-1].ns:
			stack.pop()
		(stack[-1].kids if stack else roots).append(z)
		stack.append(z)
	out = ["", "### frame at %.2f s: %.1f ms" % (f[0] / 1e9, f[1] / 1e6), "```"]
	min_ns = max(2_000_000, f[1] // 200)
	for r in sorted(roots, key=lambda r: -r.ns):
		if r.ns >= min_ns:
			tree(r, out, min_ns)
	out.append("```")
	print("\n".join(out))
