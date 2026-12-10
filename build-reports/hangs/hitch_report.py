"""Summarise a --hitch-log jsonl and the run's stdout (slow builds, readbacks)."""
import json, sys, re, collections

path, stdout = sys.argv[1], sys.argv[2]
hitches, seconds = [], []
for line in open(path, encoding="utf-8"):
    line = line.strip()
    if not line:
        continue
    d = json.loads(line)
    if "summary" in d:
        print("summary:", json.dumps(d["summary"])[:600]); continue
    (seconds if "second" in d else hitches).append(d)

out = []
p = out.append
p(f"hitch entries: {len(hitches)}, per-second lines: {len(seconds)}")
if seconds:
    tot = sum(s["frames"] for s in seconds)
    p(f"battle seconds logged: {seconds[0]['second']:.0f}..{seconds[-1]['second']:.0f}, frames {tot}, mean fps {tot / max(1, len(seconds)):.1f}")
    p("per-second keys: " + ", ".join(seconds[0].keys()))
for lim in (33, 50, 100, 250):
    p(f"frames > {lim} ms: {sum(1 for h in hitches if h['ms'] > lim)}")
# split by battle time windows
wins = [(0, 30), (30, 60), (60, 120), (120, 180), (180, 240), (240, 400)]
p("\nby battle time (t): frames >33 / >50 / >100, ms total over 16.7")
for a, b in wins:
    hs = [h for h in hitches if a <= h["t"] < b]
    p(f"  {a:>3}-{b:<3}s  {sum(h['ms'] > 33 for h in hs):>4} {sum(h['ms'] > 50 for h in hs):>4} {sum(h['ms'] > 100 for h in hs):>4}  {sum(max(0, h['ms'] - 16.7) for h in hs):8.0f}")
p("\ncause (perf_probe.cause_of) for frames > 33 ms:")
cz = collections.Counter(); czms = collections.Counter()
for h in hitches:
    if h["ms"] > 33:
        cz[h["cause"]] += 1; czms[h["cause"]] += h["ms"]
for c, n in cz.most_common(25):
    p(f"  {n:>4}  {czms[c]:8.0f} ms  {c}")
p("\nview systems named in frames > 33 ms (count, ms summed):")
vz = collections.Counter(); vzms = collections.Counter()
for h in hitches:
    if h["ms"] > 33:
        for name, ms in h.get("views", []):
            vz[name] += 1; vzms[name] += ms
for c, n in vz.most_common(25):
    p(f"  {n:>4}  {vzms[c]:8.1f} ms  {c}")
p("\nnodes added / removed in frames > 33 ms (count summed):")
ad = collections.Counter(); rm = collections.Counter()
for h in hitches:
    if h["ms"] > 33:
        for name, n in h.get("added", []):
            ad[name] += n
        for name, n in h.get("removed", []):
            rm[name] += n
p("  added:   " + ", ".join(f"{k} {v}" for k, v in ad.most_common(15)))
p("  removed: " + ", ".join(f"{k} {v}" for k, v in rm.most_common(15)))
comp = sum(h.get("compiles", 0) for h in hitches if h["ms"] > 33)
p(f"\npipeline compiles inside frames > 33 ms: {comp}; in all seconds: {sum(s.get('compiles', 0) for s in seconds)}")
p("\nworst 15 frames:")
for h in sorted(hitches, key=lambda h: -h["ms"])[:15]:
    v = ", ".join(f"{k} {m:.1f}" for k, m in h.get("views", [])[:4])
    a = ", ".join(f"{k} {n}" for k, n in h.get("added", [])[:3])
    r = ", ".join(f"{k} {n}" for k, n in h.get("removed", [])[:3])
    p(f"  t={h['t']:6.1f}s {h['ms']:6.1f} ms (median {h['median']:.1f}) sim {h['sim']:.1f} view {h['view']:.1f} rcpu {h['rcpu']:.1f} gpu {h['gpu']:.1f} comp {h['compiles']} nodes {h['nodes']}")
    p(f"      cause: {h['cause']}")
    if v: p(f"      views: {v}")
    if a: p(f"      added: {a}")
    if r: p(f"      removed: {r}")

# stdout: slow builds, scenery, readbacks
txt = open(stdout, encoding="utf-8", errors="replace").read().splitlines()
sb = collections.Counter(); sbms = collections.Counter(); sbmax = {}
for l in txt:
    m = re.match(r"SLOW BUILD ([\d.]+) ms (\S+)", l)
    if m:
        k = m.group(2); ms = float(m.group(1)); sb[k] += 1; sbms[k] += ms; sbmax[k] = max(sbmax.get(k, 0), ms)
p("\nSLOW BUILD lines by kind (count, ms total, worst):")
for k, n in sb.most_common(30):
    p(f"  {n:>4} {sbms[k]:8.1f} {sbmax[k]:6.1f}  {k}")
other = collections.Counter()
for l in txt:
    m = re.match(r"(SLOW [A-Z ]+?) [\d.]+ ms", l)
    if m and m.group(1) != "SLOW BUILD":
        other[m.group(1)] += 1
p("other SLOW lines: " + ", ".join(f"{k} {v}" for k, v in other.most_common()))
rb = [l for l in txt if "READBACK" in l.upper()]
p(f"\nreadback lines: {len(rb)}")
for l in rb[-1:]:
    for part in l.split(", "):
        p("  " + part)
err = [l for l in txt if "SCRIPT ERROR" in l or l.startswith("ERROR")]
p(f"\nerror lines: {len(err)}")
for l in err[:15]:
    p("  " + l)
print("\n".join(out))
