class_name WildlifeKills
extends RefCounted
## Animals hit: a round's flight killing the birds and beasts it passes
## through, a blast killing and throwing what's close and stunning fish, and
## the body each one leaves; and the quarry a bored man might take a shot at.
## Wildlife keeps shot, blast and quarry as one-line calls, and the bodies'
## falling and lying there (its per-frame tick).


## Something a bored man by `from`, facing `fwd`, might take a shot at: the
## nearest animal in his arc within `range_m` that's out where he can see it
## (sitting, feeding, grazing, not already running), as [where a round would
## hit it, Personality.Q_*], or [] if there's none. A hunter only looks at
## game: deer, hares, ducks and the coyote after the scraps.
static func quarry(wl: Wildlife, from: Vector3, fwd: Vector3, range_m: float, game_only: bool) -> Array:
	if wl.level <= 0:
		return []
	var best: Array = []
	var bd := range_m * range_m
	for r: Wildlife.Runner in wl._runners:
		if not r.on or r.state == Wildlife.Runner.FLEE or (game_only and not r.hare):
			continue
		var mesh := Wildlife.HARE if r.hare else Wildlife.RAT
		var d := WildlifeKills.in_arc(from, fwd, r.p, bd)
		if d >= 0.0:
			bd = d
			best = [r.p + Vector3(0.0, Wildlife.REST_Y[mesh], 0.0), Personality.Q_HARE if r.hare else Personality.Q_RAT]
	for h: Wildlife.Herd in wl._herds:
		if not h.on or h.kind == Wildlife.BEAR or h.mode == Wildlife.Herd.FLEE:
			continue
		var by: float = Wildlife.BACK_Y[h.kind - Wildlife.DEER]
		for i in h.n:
			var d := WildlifeKills.in_arc(from, fwd, h.p[i], bd)
			if d >= 0.0:
				bd = d
				best = [Vector3(h.p[i].x, wl._gy(h.p[i]) + by * h.sz[i] * 0.8, h.p[i].z), Personality.Q_DEER if h.kind == Wildlife.DEER else Personality.Q_COYOTE]
	for g in 2:
		for f: Wildlife.Flock in (wl._flocks if g == 0 else wl._ducks):
			if not f.on or f.air or f.n <= 0 or (game_only and not f.duck):
				continue
			var mesh := Wildlife.DUCK if f.duck else Wildlife.SONG
			var q := Vector3(f.p[0].x, f.gy + Wildlife.REST_Y[mesh] * f.sz, f.p[0].z)
			var d := WildlifeKills.in_arc(from, fwd, q, bd)
			if d >= 0.0:
				bd = d
				best = [q, Personality.Q_DUCK if f.duck else Personality.Q_BIRD]
	return best


## How far (squared) `q` is from `from` if it's in front of him (within 50
## degrees), past arm's length and nearer than `bd`; else -1.
static func in_arc(from: Vector3, fwd: Vector3, q: Vector3, bd: float) -> float:
	var to := Vector3(q.x - from.x, 0.0, q.z - from.z)
	var d := to.length_squared()
	if d >= bd or d < 64.0:
		return -1.0
	return d if to.dot(fwd) > 0.64 * sqrt(d) else -1.0


static func shot(wl: Wildlife, a: Vector3, b: Vector3) -> void:
	var ab := b - a
	var ll := ab.length_squared()
	if ll < 0.01 or Wildlife._seg_d2(Vector3(a.x, 0, a.z), Vector3(ab.x, 0, ab.z), maxf(ab.x * ab.x + ab.z * ab.z, 0.0001), Vector3(wl.focus.x, 0, wl.focus.z)) > pow(wl.reach + 20.0, 2.0):
		return
	var dir := ab / sqrt(ll)
	for g in 2:
		for f: Wildlife.Flock in (wl._flocks if g == 0 else wl._ducks):
			if not f.on:
				continue
			var mid := f.c if f.air else Vector3(f.c.x, f.gy, f.c.z)
			var d2 := Wildlife._seg_d2(a, ab, ll, mid)
			if d2 > 10.0 * 10.0 and Wildlife._d2(b, mid) > 12.0 * 12.0:
				continue
			var mesh := Wildlife.DUCK if f.duck else Wildlife.SONG
			var hr: float = Wildlife.HIT_R[mesh] * f.sz
			for i in range(f.n - 1, -1, -1):
				var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy + Wildlife.REST_Y[mesh] * f.sz, f.p[i].z)
				if Wildlife._seg_d2(a, ab, ll, q) < hr * hr:
					kill_bird(wl, f, i, dir)
			if f.on and not f.air:
				wl._fright("ducks" if f.duck else "birds", "round")
				wl._take_off(f, a + ab * Wildlife._seg_t(a, ab, ll, mid))
	for g in 2:
		for s: Wildlife.Soarer in (wl._soarers if g == 0 else wl._bats):
			if not s.on:
				continue
			var d2 := Wildlife._seg_d2(a, ab, ll, s.p)
			var mesh := Wildlife._soar_mesh(s)
			var hr: float = Wildlife.HIT_R[mesh] * float(Wildlife.SOAR_SIZE[s.kind])
			if d2 < hr * hr:
				kill(wl, mesh, s.p, Vector3(-sin(s.hd), 0.0, -cos(s.hd)) * 6.0 + dir * 2.0, s.hd, Wildlife.SOAR_SIZE[s.kind], Color(0.62, s.kind / Wildlife.BIRD_ROWS, 0.35, 0.0), Wildlife.FEATHER[s.kind])
				s.on = false
			elif d2 < 12.0 * 12.0 and s.scared <= 0.0:
				wl._scare(s, a + ab * Wildlife._seg_t(a, ab, ll, s.p))
	for w: Wildlife.Wader in wl._waders:
		if not w.on or (Wildlife._seg_d2(a, ab, ll, w.c) > 40.0 * 40.0 and Wildlife._d2(b, w.c) > 30.0 * 30.0):
			continue
		var wm := Wildlife.CRANE_M if w.crane else Wildlife.HERON_M
		for i in range(w.n - 1, -1, -1):
			var q: Vector3 = w.p[i] + Vector3(0.0, Wildlife.WADER_BODY * w.sz[i], 0.0)
			var hr: float = Wildlife.HIT_R[wm] * w.sz[i]
			if Wildlife._seg_d2(a, ab, ll, q) < hr * hr:
				kill_wader(wl, w, i, dir * 2.0 + Vector3(0.0, 1.0, 0.0))
		if w.on and not w.air:
			wl._fright("cranes" if w.crane else "heron", "round")
			wl._wader_off(w, a + ab * Wildlife._seg_t(a, ab, ll, w.c))
	for r: Wildlife.Runner in wl._runners:
		if not r.on:
			continue
		var mesh := Wildlife.HARE if r.hare else Wildlife.RAT
		var q := r.p + Vector3(0.0, Wildlife.REST_Y[mesh], 0.0)
		var d2 := Wildlife._seg_d2(a, ab, ll, q)
		if d2 < Wildlife.HIT_R[mesh] * Wildlife.HIT_R[mesh]:
			kill(wl, mesh, q, dir * 1.5 + Vector3(0.0, 1.5, 0.0), r.yaw, 1.0, Color(0.0, (Wildlife.C_HARE if r.hare else Wildlife.C_RAT) / 8.0, 0.0, 0.0))
			r.on = false
		elif r.state != Wildlife.Runner.FLEE and (d2 < 6.0 * 6.0 or Wildlife._d2(b, r.p) < 8.0 * 8.0):
			wl._fright("hare" if r.hare else "rat", "round")
			wl._flee(r, b)
	for c: Wildlife.Crab in wl._crabs:
		if not c.on:
			continue
		var cq := c.p + Vector3(0.0, Wildlife.REST_Y[Wildlife.CRAB], 0.0)
		var cd2 := Wildlife._seg_d2(a, ab, ll, cq)
		if cd2 < Wildlife.HIT_R[Wildlife.CRAB] * Wildlife.HIT_R[Wildlife.CRAB] * c.size * c.size:
			kill(wl, Wildlife.CRAB, cq, dir * 1.5 + Vector3(0.0, 1.5, 0.0), c.yaw, c.size, Color(0.0, Wildlife.C_CRAB / 8.0, 0.0, 1.0))
			c.on = false
		elif c.state != Wildlife.Crab.FLEE and (cd2 < 4.0 * 4.0 or Wildlife._d2(b, c.p) < 6.0 * 6.0):
			wl._fright("crab", "round")
			wl._crab_flee(c)
	for h: Wildlife.Herd in wl._herds:
		if not h.on or Wildlife._seg_d2(a, ab, ll, h.c) > 30.0 * 30.0 and Wildlife._d2(b, h.c) > 30.0 * 30.0:
			continue
		var by: float = Wildlife.BACK_Y[h.kind - Wildlife.DEER]
		for i in range(h.n - 1, -1, -1):
			var s := h.sz[i]
			var q := Vector3(h.p[i].x, wl._gy(h.p[i]) + by * s * 0.8, h.p[i].z)
			var fw := Vector3(-sin(h.yaw[i]), 0.0, -cos(h.yaw[i])) * 0.42 * s
			var hr: float = Wildlife.HIT_R[h.kind] * s
			for k in 3:
				if Wildlife._seg_d2(a, ab, ll, q + fw * (k - 1)) < hr * hr:
					kill_beast(wl, h, i, dir * 1.2 + Vector3(0.0, 0.6, 0.0))
					break
		if h.on and h.mode != Wildlife.Herd.FLEE:
			wl._fright(Wildlife.BEAST_NAME[h.kind - Wildlife.DEER], "round")
			wl._bolt(h, b)
	# into the water: a fish right under where it struck, and a dolphin at the surface
	var wet: bool = wl.world.water.wet_at(b) and b.y < 0.3
	for sc: Wildlife.School in wl._schools:
		if not sc.on or not wet or Wildlife._d2(sc.c, b) > 6.0 * 6.0:
			continue
		for i in range(sc.n - 1, -1, -1):
			var q := sc.p[i]
			if Wildlife._d2(q, b) < pow(0.45 * sc.sz, 2.0):
				q.y = wl._surf(q) - sc.depth[i]
				kill(wl, Wildlife.FISH, q, Vector3.ZERO, sc.fy[i], sc.sz, Color(0.0, (Wildlife.C_SEAFISH if sc.sea else Wildlife.C_FISH) / 8.0, 0.0, 0.0))
				sc.remove(i)
		if sc.on:
			wl._dart(sc, b)
	for pd: Wildlife.Pod in wl._pods:
		if not pd.on or Wildlife._d2(pd.c, b) > 15.0 * 15.0 and Wildlife._seg_d2(a, ab, ll, pd.c) > 15.0 * 15.0:
			continue
		var hb := Basis(Vector3.UP, pd.yaw)
		for i in range(pd.n - 1, -1, -1):
			var y := Wildlife._breath_y(pd.cyc[i], pd.leap[i] == 1)
			if y < -0.5:
				continue  # (under the water: the round never gets to it)
			var q := wl._dolphin_at(pd, hb, i)
			q.y = wl._surf(q) + y
			var hr: float = Wildlife.HIT_R[Wildlife.DOLPHIN] * pd.size[i]
			if Wildlife._seg_d2(a, ab, ll, q) < hr * hr:
				kill(wl, Wildlife.DOLPHIN, q, Vector3.ZERO, pd.yaw, pd.size[i], Color(0.0, Wildlife.C_DOLPHIN / 8.0, 0.0, 1.0))
				pd.remove(i)
		if pd.on:
			pd.aim = Wildlife._yaw_away(pd.c, b)
			pd.hurry = 6.0


static func blast(wl: Wildlife, p: Vector3, size: float) -> void:
	var kr := 1.5 + 2.5 * size
	var kr2 := kr * kr
	for g in 2:
		for f: Wildlife.Flock in (wl._flocks if g == 0 else wl._ducks):
			if not f.on or Wildlife._d2(f.c, p) > pow(kr + 6.0, 2.0):
				continue
			for i in range(f.n - 1, -1, -1):
				var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy, f.p[i].z)
				if q.distance_squared_to(p) < kr2:
					kill_bird(wl, f, i, (q - p).normalized(), (q - p).normalized() * (4.0 + 5.0 * size) + Vector3(0.0, 3.0 + 3.0 * size, 0.0))
	for g in 2:
		for s: Wildlife.Soarer in (wl._soarers if g == 0 else wl._bats):
			if s.on and s.p.distance_squared_to(p) < kr2 * 1.5:
				var mesh := Wildlife._soar_mesh(s)
				kill(wl, mesh, s.p, (s.p - p).normalized() * 6.0, s.hd, Wildlife.SOAR_SIZE[s.kind], Color(0.62, s.kind / Wildlife.BIRD_ROWS, 0.35, 0.0), Wildlife.FEATHER[s.kind])
				s.on = false
	for r: Wildlife.Runner in wl._runners:
		if r.on and Wildlife._d2(r.p, p) < kr2:
			var mesh := Wildlife.HARE if r.hare else Wildlife.RAT
			var away := r.p - p
			away.y = 0.0
			kill(wl, mesh, r.p + Vector3(0.0, Wildlife.REST_Y[mesh], 0.0), away.normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 3.0 + 2.0 * size, 0.0), r.yaw, 1.0,
				Color(0.0, (Wildlife.C_HARE if r.hare else Wildlife.C_RAT) / 8.0, 0.0, 0.0))
			r.on = false
	for c: Wildlife.Crab in wl._crabs:
		if c.on and Wildlife._d2(c.p, p) < kr2:
			var flung := c.p - p
			flung.y = 0.0
			kill(wl, Wildlife.CRAB, c.p + Vector3(0.0, Wildlife.REST_Y[Wildlife.CRAB], 0.0), flung.normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 3.0 + 2.0 * size, 0.0), c.yaw, c.size,
				Color(0.0, Wildlife.C_CRAB / 8.0, 0.0, 1.0))
			c.on = false
	for h: Wildlife.Herd in wl._herds:
		if not h.on or Wildlife._d2(h.c, p) > pow(kr + 15.0, 2.0):
			continue
		for i in range(h.n - 1, -1, -1):
			if Wildlife._d2(h.p[i], p) < kr2 * 1.2:
				var away := h.p[i] - p
				away.y = 0.0
				kill_beast(wl, h, i, away.normalized() * (1.0 + 1.5 * size) + Vector3(0.0, 1.0 + size, 0.0))
	for w: Wildlife.Wader in wl._waders:
		if not w.on or Wildlife._d2(w.c, p) > pow(kr + 25.0, 2.0):
			continue
		for i in range(w.n - 1, -1, -1):
			var q: Vector3 = w.p[i] + Vector3(0.0, Wildlife.WADER_BODY * w.sz[i], 0.0)
			if q.distance_squared_to(p) < kr2 * 1.2:
				kill_wader(wl, w, i, (q - p).normalized() * (3.0 + 4.0 * size) + Vector3(0.0, 2.0 + 2.0 * size, 0.0))
	if wl.world.water.wet_at(p) and p.y < 1.0:
		var fr := 3.0 + 6.0 * size
		for sc: Wildlife.School in wl._schools:
			if not sc.on or Wildlife._d2(sc.c, p) > pow(fr + 3.0, 2.0):
				continue
			for i in range(sc.n - 1, -1, -1):
				var q := sc.p[i]
				if Wildlife._d2(q, p) < fr * fr:
					q.y = wl._surf(q) - sc.depth[i]
					kill(wl, Wildlife.FISH, q, Vector3.ZERO, sc.fy[i] + wl.rng.randf_range(-1, 1), sc.sz, Color(0.0, (Wildlife.C_SEAFISH if sc.sea else Wildlife.C_FISH) / 8.0, 0.0, 0.0))
					sc.remove(i)
		for pd: Wildlife.Pod in wl._pods:
			if not pd.on:
				continue
			var hb := Basis(Vector3.UP, pd.yaw)
			for i in range(pd.n - 1, -1, -1):
				var q := wl._dolphin_at(pd, hb, i)
				if Wildlife._d2(q, p) < pow(1.5 + 2.0 * size, 2.0):
					q.y = wl._surf(q) + Wildlife._breath_y(pd.cyc[i], pd.leap[i] == 1)
					kill(wl, Wildlife.DOLPHIN, q, Vector3.ZERO, pd.yaw, pd.size[i], Color(0.0, Wildlife.C_DOLPHIN / 8.0, 0.0, 1.0))
					pd.remove(i)


static func kill_bird(wl: Wildlife, f: Wildlife.Flock, i: int, dir: Vector3, thrown := Vector3.INF) -> void:
	var mesh := Wildlife.DUCK if f.duck else Wildlife.SONG
	var q := f.p[i] if f.air else Vector3(f.p[i].x, f.gy + Wildlife.REST_Y[mesh] * f.sz, f.p[i].z)
	var v := thrown
	if v.x == INF:
		# shot: out of the air with the way it was flying; on the ground, knocked over
		v = Vector3(-sin(f.hd) * f.speed * 0.5, f.vy, -cos(f.hd) * f.speed * 0.5) if f.air else dir * 0.6 + Vector3(0.0, 0.8, 0.0)
	var sp: int = int(f.sp[i] * Wildlife.BIRD_ROWS + 0.5)
	kill(wl, mesh, q, v, f.yaw[i] if not f.air else f.hd, f.sz, Color(0.62, f.sp[i], 0.35, 0.0), Wildlife.FEATHER[sp])
	f.remove(i)


## Something killed at p, moving at v: a puff of blood (and feathers, from a
## bird), the rest nearby take fright, and the body falls and lies there.
static func kill(wl: Wildlife, mesh: int, p: Vector3, v: Vector3, yaw: float, sz: float, c: Color, feather := Color(0, 0, 0, 0)) -> void:
	wl._fright(["bird", "crow", "duck", "rat", "hare", "fish", "dolphin", "crab", "deer", "coyote", "bear", "heron", "crane", "eagle"][mesh], "killed")
	var k := Wildlife.Carcass.new()
	k.b = mesh
	k.p = p
	k.v = v
	k.yaw = yaw
	k.sz = sz
	k.c = c
	k.side = 1.0 if wl.rng.randf() < 0.5 else -1.0
	k.tumble = wl.rng.randf_range(4.0, 9.0) if v.length() > 2.0 and (mesh < Wildlife.DEER or mesh == Wildlife.EAGLE_M) else 0.0  # (a deer doesn't cartwheel)
	k.water = mesh == Wildlife.FISH or mesh == Wildlife.DOLPHIN or (wl.world.water.wet_at(p) and wl.world.terrain.deform_at(p) < WaterMap.LEVEL - 0.1)
	if wl._dead.size() >= Wildlife.DEAD_MAX:
		# room for it: the oldest out of sight goes (the oldest of all if none is)
		var gone := 0
		for i in wl._dead.size():
			if wl._unseen((wl._dead[i] as Wildlife.Carcass).p, 60.0):
				gone = i
				break
		wl._dead.remove_at(gone)
	wl._dead.append(k)
	var g: GunFx = wl.world.fx.gunfx if wl.world.fx else null
	if g and wl.cam_pos.distance_to(p) < 130.0 and mesh != Wildlife.FISH:
		var s := sqrt(sz) * (2.0 if mesh == Wildlife.DOLPHIN or mesh >= Wildlife.DEER else (1.0 if mesh == Wildlife.BIG or mesh == Wildlife.DUCK or mesh == Wildlife.HARE else 0.6))
		g.puff(p, v * 0.2 + Vector3(0.0, 0.4, 0.0), 0.02 * s, 0.14 * s, 0.35, Color(0.3, 0.03, 0.02, 0.6), 8.0, 0.0, 1.0, 0.2)
		if feather.a > 0.0:
			for i in int(4 + 6 * s):
				var fv := Vector3(wl.rng.randf_range(-1, 1), wl.rng.randf_range(0.2, 1.2), wl.rng.randf_range(-1, 1)) * wl.rng.randf_range(0.8, 2.2) + v * 0.15
				var fl := wl.rng.randf_range(0.025, 0.045) * s
				g.chunk(p, fv, Vector3(fl * 0.6, fl * 0.06, fl), wl.rng.randf_range(6.0, 10.0), feather * wl.rng.randf_range(0.85, 1.15), wl._gy(p), 5.0, 3.6)
	if mesh == Wildlife.RAT and wl.cam_pos.distance_to(p) < 35.0:
		wl._call("squeak", p, -9.0, wl.rng.randf_range(1.1, 1.3), true)
	wl.startle(p, 14.0)


## A heron or crane killed (the rest go up).
static func kill_wader(wl: Wildlife, w: Wildlife.Wader, i: int, v: Vector3) -> void:
	var r: int = int(w.row[i])
	var mesh := Wildlife.CRANE_M if w.crane else Wildlife.HERON_M
	var q: Vector3 = w.p[i] + Vector3(0.0, (Wildlife.WADER_BODY if w.air and w.lift[i] > 0.0 else Wildlife.REST_Y[mesh]) * w.sz[i], 0.0)
	kill(wl, Wildlife.CRANE_M if w.crane else Wildlife.HERON_M, q, v, w.yaw[i], w.sz[i], Color(0.62, r / Wildlife.BIRD_ROWS, 0.35, 0.0), Wildlife.FEATHER[r])
	w.remove(i)


static func kill_beast(wl: Wildlife, h: Wildlife.Herd, i: int, v: Vector3) -> void:
	var sp := h.kind - Wildlife.DEER
	var q := h.p[i]
	q.y = wl._gy(q) + float(Wildlife.BACK_Y[sp]) * h.sz[i] * 0.5
	kill(wl, h.kind, q, v, h.yaw[i], h.sz[i], Color(0.0, sp / 8.0 + h.buck[i] * 0.1, 0.0, 0.0))
	h.remove(i)
	if h.on and h.mode != Wildlife.Herd.FLEE:
		wl._bolt(h, q)
