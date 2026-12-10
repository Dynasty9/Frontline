"""Long frames in an unwrapped Tracy CSV (tracy-csvexport -u).

usage: long_frames.py all.csv T0 [LIM_MS]
Counts main-thread frames (Main::iteration) after T0 s over 33/50/100/250 ms, then for every
frame over LIM ms (default 250) prints every thread's zones during it, nested (>= 0.5 ms)."""
import csv, sys, collections

path, T0 = sys.argv[1], float(sys.argv[2])
LIM = float(sys.argv[3]) if len(sys.argv) > 3 else 250.0
csv.field_size_limit(10**8)

def rows():
	with open(path, encoding='utf-8', errors='replace') as fh:
		rd = csv.reader(fh); head = next(rd)
		ix = {k: i for i, k in enumerate(head)}
		for r in rd:
			if len(r) < len(head): continue
			yield r[ix['name']], r[ix['src_file']], r[ix['src_line']], int(r[ix['ns_since_start']]), int(r[ix['exec_time_ns']]), r[ix['thread']]

# pass 1: frames, and which thread is main / render
frames = collections.defaultdict(list)
draw_threads = collections.Counter()
for name, sf, sl, s, d, th in rows():
	if name == 'Main::iteration':
		frames[th].append((s, d))
	elif name == 'viewport->draw_viewports':
		draw_threads[th] += 1
main = max(frames, key=lambda t: len(frames[t]))
render = draw_threads.most_common(1)[0][0] if draw_threads else '?'
fr = sorted(f for f in frames[main] if f[0] >= T0 * 1e9)
ms = [d / 1e6 for s, d in fr]
print(f'main thread {main}, render thread {render}; frames after t={T0:.0f} s: {len(fr)}')
if ms:
	srt = sorted(ms)
	q = lambda p: srt[min(len(srt) - 1, int(p * (len(srt) - 1)))]
	print('p50 %.1f p95 %.1f p99 %.1f max %.1f ms' % (q(.5), q(.95), q(.99), srt[-1]))
for lim in (33, 50, 100, 250, 1000):
	print(f'frames > {lim} ms: {sum(m > lim for m in ms)}')
long = [(s, d) for s, d in fr if d > LIM * 1e6]
print(f'\nframes > {LIM:.0f} ms: ' + ', '.join('t=%.1f %.0f ms' % (s / 1e9, d / 1e6) for s, d in long))
if not long:
	sys.exit()

# pass 2: zones overlapping the long frames
wins = [(s - 5e6, s + d) for s, d in long]
hits = collections.defaultdict(list)  # frame index -> [(th, s, d, name, src)]
for name, sf, sl, s, d, th in rows():
	if d < 500_000: continue
	e = s + d
	for i, (a, b) in enumerate(wins):
		if s < b and e > a:
			hits[i].append((th, s, d, name, sf.replace('\\', '/').split('/')[-1] + ':' + sl))
for i, (s0, d0) in enumerate(long):
	print('\n######## frame t=%.3f s  %.1f ms' % (s0 / 1e9, d0 / 1e6))
	byth = collections.defaultdict(list)
	for th, s, d, name, src in hits[i]:
		byth[th].append((s, d, name, src))
	order = sorted(byth, key=lambda t: (t != main, t != render, -sum(z[1] for z in byth[t])))
	for th in order:
		zs = sorted(byth[th], key=lambda z: (z[0], -z[1]))
		label = 'main' if th == main else 'render' if th == render else 'thread'
		print(f' -- {label} {th}')
		st = []; shown = 0
		for s, d, name, src in zs:
			while st and s >= st[-1]: st.pop()
			if len(st) <= 16 and shown < 70:
				print('   %+8.1f %s%7.1f ms  %s  %s' % ((s - s0) / 1e6, '  ' * len(st), d / 1e6, name[:56], src))
				shown += 1
			st.append(s + d)
