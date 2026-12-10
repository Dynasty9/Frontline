import json, sys
for f in sys.argv[1:]:
    rows=[json.loads(l) for l in open(f)]
    L=[r for r in rows if r.get("load")]
    pre=[r for r in L if not r.get("loaded", False)]
    H=[r for r in rows if "cause" in r]
    print("==", f)
    print(" load frames >=50 ms: %d, sum %.1f s; >1 s: %s" % (len(pre), sum(r["ms"] for r in pre)/1000, ["%.0f@%d" % (r["ms"], r["at"]) for r in pre if r["ms"] > 1000]))
    print(" top5 load:", ["%.0f ms@%d comp=%d" % (r["ms"], r["at"], r["compiles"]) for r in sorted(pre, key=lambda r: -r["ms"])[:5]])
    print(" just after lift (loaded, t<1s):", ["%.0f@%d comp=%d" % (r["ms"], r["at"], r["compiles"]) for r in L if r.get("loaded")])
    print(" post-lift hitches >=50: %d sum %.1f s; worst:" % (len(H), sum(r["ms"] for r in H)/1000), ["%.0f ms t=%.1f %s" % (r["ms"], r["t"], r["cause"][:40]) for r in sorted(H, key=lambda r: -r["ms"])[:4]])
