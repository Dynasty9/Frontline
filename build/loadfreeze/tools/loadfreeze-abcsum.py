import json, re, sys, os
base = "D:/tracy-godot/run/loadfreeze-abc"
for name in sys.argv[1:]:
    d = os.path.join(base, name)
    out = open(os.path.join(d, "stdout.txt"), encoding="utf-8", errors="replace").read()
    m = re.search(r"client ready ([0-9.]+) s", out)
    rows = [json.loads(l) for l in open(os.path.join(d, "load.jsonl"))]
    L = [r for r in rows if r.get("load")]
    menu = [r for r in L if not r["world"]]
    pre = [r for r in L if r["world"] and not r.get("loaded", False)]
    lift = [r for r in L if r.get("loaded")]
    H = [r for r in rows if "cause" in r and r["t"] <= 31]
    fg = open(os.path.join(d, "foreign.txt")).read().strip()
    print("== %s  client ready %s s%s" % (name, m.group(1) if m else "?", "  [OTHER GODOT RUNNING]" if fg else ""))
    print(" menu frames >=50: %d, %.1f s, worst %s" % (len(menu), sum(r["ms"] for r in menu) / 1000, ["%.0f c=%d" % (r["ms"], r["compiles"]) for r in sorted(menu, key=lambda r: -r["ms"])[:3]]))
    print(" load frames >=50 (world, before lift): %d, %.1f s" % (len(pre), sum(r["ms"] for r in pre) / 1000))
    print(" load frames >250 ms:", ", ".join("%.0f@%.1fs c=%d%s" % (r["ms"], r["at"] / 1000, r["compiles"], (" f=%.2f" % r["frac"]) if "frac" in r else "") for r in pre if r["ms"] > 250))
    print(" lift (loaded, first second):", ", ".join("%.0f c=%d" % (r["ms"], r["compiles"]) for r in lift))
    print(" post-lift 30 s >=50: %d, %.1f s:" % (len(H), sum(r["ms"] for r in H) / 1000), ", ".join("%.0f t=%.1f c=%d" % (r["ms"], r["t"], r["compiles"]) for r in H))
    pieces = [l for l in out.splitlines() if re.match(r"LOAD view: [a-z].* \d+ ms", l) and "entities built" not in l and "last waited" not in l and "light baked" not in l and "first soldier" not in l]
    if pieces:
        print(" pieces:", " | ".join(re.sub(r"\s+", " ", p.replace("LOAD view: ", "")) for p in pieces[:40]))
