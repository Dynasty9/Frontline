import json, sys
for f in sys.argv[1:]:
    rows=[json.loads(l) for l in open(f)]
    L=[r for r in rows if r.get("load")]
    menu=[r for r in L if not r["world"]]
    pre=[r for r in L if r["world"] and not r.get("loaded", False)]
    lift=[r for r in L if r.get("loaded")]
    H=[r for r in rows if "cause" in r]
    print("==", f)
    print(" menu/warm-up frames >=50 ms (no world yet): %d, sum %.1f s; worst %s" % (len(menu), sum(r["ms"] for r in menu)/1000, ["%.0f@%d c=%d" % (r["ms"], r["at"], r["compiles"]) for r in sorted(menu, key=lambda r: -r["ms"])[:5]]))
    print(" load frames >=50 ms (world, before lift): %d, sum %.1f s; >1 s: %s" % (len(pre), sum(r["ms"] for r in pre)/1000, ["%.0f@%d c=%d" % (r["ms"], r["at"], r["compiles"]) for r in pre if r["ms"] > 1000]))
    print("  top5:", ["%.0f@%d c=%d" % (r["ms"], r["at"], r["compiles"]) for r in sorted(pre, key=lambda r: -r["ms"])[:5]])
    print(" lift frames (loaded, first second):", ["%.0f@%d c=%d" % (r["ms"], r["at"], r["compiles"]) for r in lift])
    H30=[r for r in H if r["t"] <= 31]
    print(" post-lift (first 30 s) frames >=50: %d sum %.1f s; worst:" % (len(H30), sum(r["ms"] for r in H30)/1000), ["%.0f ms t=%.1f %s" % (r["ms"], r["t"], r["cause"][:45]) for r in sorted(H30, key=lambda r: -r["ms"])[:5]])
