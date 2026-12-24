class_name WildlifeSpawns
extends RefCounted
## Where each kind of animal turns up, and how many: a flock of small birds
## or ducks, a soaring bird or bat, herons and cranes at the water's edge,
## a rat or hare, crabs on the sand, deer, coyotes or a bear, a school of
## fish, dolphins. Wildlife's per-frame ticks ask for one (Wildlife._appear)
## when a group is wanted and there's room.


static func flock(wl: Wildlife, f: Wildlife.Flock) -> void:
	var spot := Vector3.INF
	f.shore = false
	if not f.duck:
		# where there's a beach about, the first flock is its sanderlings (and now and then another)
		var others := 0
		for o: Wildlife.Flock in wl._flocks:
			if o.on and o.shore:
				others += 1
		if others == 0 or (others == 1 and wl.rng.randf() < 0.3):
			spot = wl._shore_spot(wl.focus, wl.reach * 0.9)
			f.shore = spot.x != INF
	for k in (0 if f.shore else 12):
		var q := wl._around(0.1, 0.9)
		if (wl._fresh(q) if f.duck else wl._feeding(q)) and wl._threat(q, 30.0, 60.0) < 0:
			spot = q
			break
	if spot.x == INF:
		return
	var li := wl.level - 1
	var fs: int = Wildlife.FLOCK_SIZE[li]
	if f.duck:
		f.kind = Wildlife.DRAKE
		f.resize(wl.rng.randi_range(3, 6))
	elif f.shore:
		f.kind = Wildlife.SANDERLING
		f.along = 1.0 if wl.rng.randf() < 0.5 else -1.0
		f.resize(wl.rng.randi_range(5, 9))
	else:
		# pigeons about the town, sparrows anywhere, starlings out on the fields
		var town := wl.world.town_rect.size.x > 0.0 and wl.world.town_rect.grow(15.0).has_point(Vector2(spot.x, spot.z))
		var r := wl.rng.randf()
		f.kind = (Wildlife.PIGEON if r < 0.55 else Wildlife.SPARROW) if town else (Wildlife.STARLING if r < 0.45 else Wildlife.SPARROW)
		f.resize(fs + wl.rng.randi_range(-2, 3) - (3 if f.kind == Wildlife.PIGEON else 0))
	f.sz = 1.9 if f.kind == Wildlife.PIGEON else (1.25 if f.kind == Wildlife.STARLING or f.shore else 1.0)
	f.cruise = wl.rng.randf_range(5.0, 8.0) if f.duck else wl.rng.randf_range(5.0, 12.0)
	f.speed = wl.rng.randf_range(13.0, 16.0) if f.duck else wl.rng.randf_range(9.0, 12.0)
	# a loose cloud, wider than it is tall and longer than it is wide, thicker
	# in the middle; starlings bunch closer than sparrows. Ducks fly in a line
	# or a ragged V, each just off the wing of the one ahead.
	var spread := Vector3(2.6, 0.9, 3.2) * sqrt(f.sz) * (0.8 if f.kind == Wildlife.STARLING else 1.0)
	f.k = wl.rng.randf() * 100.0
	var arm := 1.0 if wl.rng.randf() < 0.5 else -1.0
	for i in f.n:
		f.sp[i] = ((Wildlife.DRAKE if wl.rng.randf() < 0.5 else Wildlife.HEN) if f.duck else f.kind) / Wildlife.BIRD_ROWS
		if f.duck:
			var rank := (i + 1) >> 1
			var side := arm if i % 2 == 1 or wl.rng.randf() < 0.3 else -arm
			f.slot[i] = Vector3(side * rank * 1.0, rank * 0.12, rank * 1.4) + Vector3(wl.rng.randf_range(-0.2, 0.2), wl.rng.randf_range(-0.1, 0.1), wl.rng.randf_range(-0.2, 0.2))
		else:
			var u := Vector3(wl.rng.randf_range(-1, 1), wl.rng.randf_range(-1, 1), wl.rng.randf_range(-1, 1))
			f.slot[i] = u * u.length() * 0.8 * spread  # (more of them towards the middle)
		f.ph[i] = wl.rng.randf() * TAU
		f.lag[i] = wl.rng.randf_range(0.0, 0.35)
		f.bank[i] = 0.0
	f.on = true
	f.leaving = false
	f.goal = spot
	f.gy = wl._surf(spot) if f.duck else wl._gy(spot)
	if wl._first:
		# the battle opens with them already down
		f.c = spot
		f.p.fill(spot)
		f.hd = wl.rng.randf() * TAU
		wl._land(f)
		f.mix = 1.0
		f.stay = wl.rng.randf_range(5.0, 60.0)
		return
	# otherwise they fly in from beyond the camera's surroundings
	var a := wl.rng.randf() * TAU
	for k in 6:
		if wl._unseen(wl.focus + Vector3(cos(a), 0.0, sin(a)) * wl.reach * 1.15 + Vector3(0, 10, 0), Wildlife.SEE_SMALL):
			break
		a += TAU / 6.0
	f.c = wl.focus + Vector3(cos(a), 0.0, sin(a)) * wl.reach * 1.15
	f.c.y = f.cruise
	f.air = true
	f.mix = 1.0
	var to := spot - f.c
	f.hd = atan2(-to.x, -to.z)
	f.turn = 0.0
	var hb := Basis(Vector3.UP, f.hd)
	for i in f.n:
		f.p[i] = f.c + hb * f.slot[i]
		f.v[i] = Vector3(-sin(f.hd), 0.0, -cos(f.hd)) * f.speed
		f.bh[i] = f.hd


static func soarer(wl: Wildlife, s: Wildlife.Soarer) -> void:
	var bat := s.kind == Wildlife.BAT
	for o: Wildlife.Soarer in wl._soarers:
		if o.lead == s:
			o.lead = null  # (that one's gone: this is another bird)
	s.lead = null
	s.glide = 0.0
	s.pend = false
	s.thermal = wl.rng.randf_range(5.0, 30.0)
	var sea := not wl.world.water.coast.is_empty() and absf(wl.world.water.coast_x(wl.focus.z) - wl.focus.x) < wl.reach
	if not bat:
		s.kind = Wildlife.GULL if sea and wl.rng.randf() < 0.75 else (Wildlife.BUZZARD if wl.rng.randf() < 0.35 else Wildlife.CROW)
		if s.kind != Wildlife.GULL and wl.rng.randf() < float(Wildlife.EAGLE_ODDS.get(wl._country, 0.1)) and not wl._eagle_about():
			var wet := sea or wl._country == Biomes.MARSH or wl._near_water(wl.focus)
			if wet:
				s.kind = Wildlife.BALD_EAGLE if wl.rng.randf() < 0.55 else (Wildlife.SEA_EAGLE if wl.rng.randf() < 0.7 else Wildlife.EAGLE)
			else:
				s.kind = Wildlife.BALD_EAGLE if wl.rng.randf() < 0.3 else Wildlife.EAGLE
	match s.kind:
		Wildlife.BAT:
			s.r = wl.rng.randf_range(4.0, 9.0)
			s.alt = wl.rng.randf_range(3.0, 7.0)
		Wildlife.CROW:
			s.r = wl.rng.randf_range(12.0, 30.0)
			s.alt = wl.rng.randf_range(14.0, 30.0)
		Wildlife.GULL:
			s.r = wl.rng.randf_range(15.0, 40.0)
			s.alt = wl.rng.randf_range(12.0, 35.0)
		Wildlife.BUZZARD:
			s.r = wl.rng.randf_range(25.0, 45.0)
			s.alt = wl.rng.randf_range(35.0, 60.0)
		Wildlife.EAGLE, Wildlife.SEA_EAGLE, Wildlife.BALD_EAGLE:
			s.r = wl.rng.randf_range(40.0, 70.0)
			s.alt = wl.rng.randf_range(60.0, 110.0)
	var speed := 6.0 if bat else (7.0 if s.kind == Wildlife.BUZZARD else (9.5 if Wildlife._eagle(s) else 9.0))
	s.w = speed / s.r * (1.0 if wl.rng.randf() < 0.5 else -1.0)
	s.k = wl.rng.randf() * 100.0
	s.drift = Vector3.ZERO if bat else wl._wind_drift()
	s.climb = 0.0
	s.scared = 0.0
	s.lift = 0.0
	s.heave = 1.0
	s.flap = 0.0
	s.rest = wl.rng.randf_range(0.5, 4.0)
	# somewhere it isn't seen arriving (a bat over open ground or the trees)
	for k in 8:
		var c := wl._around(0.0, 0.85)
		if s.kind == Wildlife.GULL:
			c.z = clampf(wl.focus.z + wl.rng.randf_range(-0.7, 0.7) * wl.reach, -MapDims.HALF, MapDims.HALF)
			c.x = wl.world.water.coast_x(c.z) + wl.rng.randf_range(-25.0, 50.0)
		s.c = c
		s.a = wl.rng.randf() * TAU
		s.p = s.c + Vector3(cos(s.a) * s.r, s.alt, sin(s.a) * s.r)
		if wl._unseen(s.p, 400.0) and (not bat or wl._field(c)):
			break
	s.hd = s.a
	s.alt0 = s.alt
	s.on = true
	if not bat:
		wl._company(s)


static func wader(wl: Wildlife, w: Wildlife.Wader) -> void:
	w.clear()
	w.air = false
	var odds: float = (Wildlife.CRANE_ODDS if w.crane else Wildlife.HERON_ODDS).get(wl._country, 0.3)
	if wl.rng.randf() >= odds:
		w.wait = wl.rng.randf_range(20.0, 45.0)
		return
	var cross := w.crane and wl.rng.randf() < 0.35
	var q := Vector3.INF
	if cross:
		# a skein going over, high up, across the camera's surroundings
		var a := wl.rng.randf() * TAU
		q = wl.focus + Vector3(cos(a), 0.0, sin(a)) * wl.reach * 1.25
		q.y = wl._gy(Vector3(clampf(q.x, -MapDims.HALF + 3.0, MapDims.HALF - 3.0), 0.0, clampf(q.z, -MapDims.HALF + 3.0, MapDims.HALF - 3.0))) + wl.rng.randf_range(45.0, 70.0)
	else:
		q = wader_place(wl, w.crane)
	if q.x == INF:
		w.wait = wl.rng.randf_range(6.0, 12.0)
		return
	var num := 1
	if w.crane:
		num = wl.rng.randi_range(4, 12 if wl._country == Biomes.MARSH or wl._country == Biomes.STEPPE else 7)
	w.c = q
	for i in num:
		var s := wl.rng.randf_range(0.92, 1.08)
		var r := Wildlife.CRANE
		if not w.crane:
			r = Wildlife.BLUE_HERON if wl.rng.randf() < Wildlife.BLUE_ODDS else Wildlife.HERON
			s *= 1.15 if r == Wildlife.BLUE_HERON else 1.0  # (a great blue stands taller than a grey)
		var at := q
		if w.crane and not cross:
			for tries in 4:
				at = q + Vector3(wl.rng.randf_range(-6.0, 6.0), 0.0, wl.rng.randf_range(-6.0, 6.0))
				if wl._wader_spot(at, true):
					break
				at = q
			at.y = wl._gy(at)
		w.add(at, wl.rng.randf() * TAU, s, r)
	w.on = true
	w.cry = wl.rng.randf_range(2.0, 6.0)
	if cross:
		w.air = true
		w.hd = atan2(-(wl.focus.x - q.x), -(wl.focus.z - q.z)) + wl.rng.randf_range(-0.5, 0.5)
		w.speed = wl.rng.randf_range(13.0, 15.0)
		w.alt = q.y - wl._gy(wl.focus)
		w.ph = wl.rng.randf() * TAU
		for i in w.n:
			w.lift[i] = 1.0
		wl._wader_fly(w, 0.0)


## Somewhere near the camera's focus a heron or cranes might be: round the
## edges of ponds and along rivers, out on the bogs (cranes: the open fields too).
static func wader_place(wl: Wildlife, crane: bool) -> Vector3:
	var wm: WaterMap = wl.world.water
	for k in 14:
		var q := Vector3.INF
		var pick := wl.rng.randi() % 3
		if pick == 0 and not wm.bogs.is_empty():
			var bg: Dictionary = wm.bogs[wl.rng.randi() % wm.bogs.size()]
			var a := wl.rng.randf() * TAU
			q = (bg.c as Vector3) + Vector3(cos(a), 0.0, sin(a)) * float(bg.r) * wl.rng.randf_range(0.0, 0.8)
		elif pick == 1 and not crane and not wm.ponds.is_empty():
			var pd: Dictionary = wm.ponds[wl.rng.randi() % wm.ponds.size()]
			var a := wl.rng.randf() * TAU
			q = (pd.c as Vector3) + Vector3(cos(a), 0.0, sin(a)) * float(pd.r) * wl.rng.randf_range(0.82, 1.0)
		elif pick == 1 and not crane and not wm.rivers.is_empty():
			var rv: Dictionary = wm.rivers[wl.rng.randi() % wm.rivers.size()]
			var pts: PackedVector3Array = rv.pts
			if pts.size() >= 2:
				var j := wl.rng.randi() % (pts.size() - 1)
				var along := pts[j + 1] - pts[j]
				var off := Vector3(-along.z, 0.0, along.x).normalized() * float(rv.w) * 0.5 * wl.rng.randf_range(0.8, 1.0) * (1.0 if wl.rng.randf() < 0.5 else -1.0)
				q = pts[j].lerp(pts[j + 1], wl.rng.randf()) + off
		else:
			q = wl._around(0.2, 0.95)
		q.y = 0.0
		if Wildlife._d2(q, wl.focus) > wl.reach * wl.reach * 0.9 or not wl._wader_spot(q, crane):
			continue
		q.y = wl._gy(q)
		if wl._unseen(q + Vector3(0.0, 1.0, 0.0), 300.0):
			return q
	return Vector3.INF


static func crab(wl: Wildlife, c: Wildlife.Crab) -> void:
	for k in 8:
		var z := wl.focus.z + wl.rng.randf_range(-0.9, 0.9) * wl.reach
		var q := Vector3(wl.world.water.coast_x(z) - wl.rng.randf_range(0.6, 9.0), 0.0, z)
		if absf(q.x - wl.focus.x) > wl.reach or not wl._crab_sand(q) or not wl._unseen(q, Wildlife.SEE_CRAB) or wl._threat(q, 8.0, 20.0) >= 0:
			continue
		c.p = q
		c.yaw = wl.rng.randf() * TAU
		c.state = Wildlife.Crab.SIT
		c.timer = wl.rng.randf_range(0.3, 4.0)
		c.size = wl.rng.randf_range(1.3, 2.1)
		c.slot = wl.rng.randi() % 4
		c.ph = wl.rng.randf() * TAU
		c.on = true
		return


static func runner(wl: Wildlife, r: Wildlife.Runner) -> void:
	for k in 14:
		var q := wl._around(0.05, 0.9)
		if not wl._unseen(q, Wildlife.SEE_RAT):
			continue
		if (hare_spot(wl, q) if r.hare else rat_spot(wl, q)) and wl._threat(q, 25.0 if r.hare else 8.0, 40.0) < 0:
			r.p = q
			r.home = q
			r.yaw = wl.rng.randf() * TAU
			r.state = Wildlife.Runner.SIT
			r.timer = wl.rng.randf_range(0.5, 4.0)
			r.up = 0.0
			r.zig = wl.rng.randf() * 7.0
			r.on = true
			return


## Beside a wall, or among the rubble.
static func rat_spot(wl: Wildlife, q: Vector3) -> bool:
	if not wl._feeding(q):
		return false
	if wl.world.terrain.rubble[wl.world.terrain.idx_of(q)] > 0:
		return true
	for k in 8:
		var a := TAU * k / 8.0
		if wl._solid(q + Vector3(cos(a), 0, sin(a)) * 1.3):
			return true
	return false


## Out in the grass, well clear of the town and of buildings.
static func hare_spot(wl: Wildlife, q: Vector3) -> bool:
	if not wl._field(q) or wl.world.terrain.kind_at(q) != TerrainMap.GROUND or wl.world.atmo.grass_amount(q) < 0.45:
		return false
	if wl.world.town_rect.size.x > 0.0 and wl.world.town_rect.grow(25.0).has_point(Vector2(q.x, q.z)):
		return false
	for k in 4:
		var a := TAU * k / 4.0
		if wl._solid(q + Vector3(cos(a), 0, sin(a)) * 8.0):
			return false
	return true


static func herd(wl: Wildlife, h: Wildlife.Herd) -> void:
	var sp := h.kind - Wildlife.DEER
	# (they're rarely about: most chances, there's none)
	if wl.rng.randf() > float(Wildlife.BEAST_ODDS[sp]):
		h.wait = wl._beast_wait(sp)
		return
	var shy: Vector2 = Wildlife.SHY_BEAST[sp]
	for k in 12:
		var q := wl._around(0.3, 0.95)
		if wl._unseen(q, Wildlife.SEE_BEAST) and beast_spot(wl, q, sp) and wl._threat(q, shy.x * 1.6, shy.y * 1.6) < 0:
			place_herd(wl, h, q)
			return


## A herd out at q: a few deer (or a buck on his own), a coyote or a pair, a
## bear (now and then a sow with her cub).
static func place_herd(wl: Wildlife, h: Wildlife.Herd, q: Vector3) -> void:
	var sp := h.kind - Wildlife.DEER
	var n := 1
	match sp:
		0:
			n = 1 if wl.rng.randf() < 0.2 else wl.rng.randi_range(2, 5)
		1:
			n = 1 if wl.rng.randf() < 0.55 else (2 if wl.rng.randf() < 0.8 else 3)
		_:
			n = 2 if wl.rng.randf() < 0.2 else 1
	h.resize(n)
	h.hd = wl.rng.randf() * TAU
	for i in n:
		var o := q + Vector3(wl.rng.randf_range(-4.0, 4.0), 0.0, wl.rng.randf_range(-4.0, 4.0)) * (1.0 if sp == 0 else 0.5)
		h.p[i] = o if i > 0 and wl._passable(o, false) else q
		h.yaw[i] = h.hd + wl.rng.randf_range(-1.2, 1.2)
		h.aim[i] = h.yaw[i]
		h.spd[i] = 0.0
		h.go[i] = 0.0
		h.ph[i] = wl.rng.randf()
		h.head[i] = 1.0 if wl.rng.randf() < 0.6 else 0.0
		h.act[i] = Wildlife.Herd.A_GRAZE
		h.tmr[i] = wl.rng.randf_range(0.5, 4.0)
		h.lag[i] = 0.0
		h.hop[i] = 0.0
		h.sz[i] = wl.rng.randf_range(0.9, 1.08)
		h.buck[i] = 0
	if sp == 0:
		# (a deer alone is most often a buck; with the does, now and then one
		# walks with them, the biggest of them)
		if n == 1 and wl.rng.randf() < 0.7 or n > 1 and wl.rng.randf() < 0.3:
			h.buck[0] = 1
			h.sz[0] = maxf(h.sz[0], 1.06)
	if sp == 2 and n == 2:
		h.sz[1] = wl.rng.randf_range(0.42, 0.5)  # (a cub, with its mother)
	h.c = q
	h.mode = Wildlife.Herd.GRAZE
	h.timer = 0.0
	h.rise = 0.0
	h.shown = false
	h.owed = 0.0
	h.on = true


## Where each is found: deer at the edge of the woods (among the trees or in
## the grass beside them), a coyote where there's a little cover about, a bear
## only deep in the forest; none of them in or by the town.
static func beast_spot(wl: Wildlife, q: Vector3, sp: int) -> bool:
	if not wl._in_map(q) or wl._solid(q) or wl.world.water.on_deck(q) or wl._town(q):
		return false
	var k := wl.world.terrain.kind_at(q)
	if k != TerrainMap.GROUND and k != TerrainMap.WOODS and k != TerrainMap.MUD:
		return false
	var w := wl._woodland(q)
	match sp:
		0:
			return w >= 0.2
		1:
			return w >= 0.1 and w <= 0.7
	return w >= 0.55


static func school(wl: Wildlife, s: Wildlife.School) -> void:
	for k in 10:
		var q := wl._around(0.0, 1.0)
		if wl._fish_water(q):
			s.c = q
			s.sea = wl._sea(q)
			# mostly shoals of small fish; now and then a few big ones about together
			s.big = wl.rng.randf() < 0.3
			var li := wl.level - 1
			if s.big:
				s.resize(wl.rng.randi_range(2, 4))
				s.sz = wl.rng.randf_range(1.25, 1.55)
				s.speed = wl.rng.randf_range(0.3, 0.55)
			else:
				s.resize(wl.rng.randi_range(5, 8) + li * 4)
				s.sz = wl.rng.randf_range(0.6, 0.8)
				s.speed = wl.rng.randf_range(0.5, 0.95)
			var spread := Vector2(1.6, 2.4) if s.big else Vector2(0.55, 0.9) * sqrt(s.n / 6.0)
			s.yaw = wl.rng.randf() * TAU
			s.aim = s.yaw
			var hb := Basis(Vector3.UP, s.yaw)
			for i in s.n:
				s.off[i] = Vector3(wl.rng.randf_range(-spread.x, spread.x), 0.0, wl.rng.randf_range(-spread.y, spread.y))
				s.p[i] = q + hb * s.off[i]
				s.v[i] = Vector3(-sin(s.yaw), 0.0, -cos(s.yaw)) * s.speed
				s.fy[i] = s.yaw
				s.ph[i] = wl.rng.randf() * TAU
				s.depth[i] = wl.rng.randf_range(0.45, 1.0) + (0.2 if s.big else 0.0)
				s.go[i] = -wl.rng.randf_range(0.01, 1.0)
			s.dart = 0.0
			s.jumper = -1
			s.next_jump = wl.rng.randf_range(3.0, 20.0)
			s.on = true
			return


static func pod(wl: Wildlife, s: Wildlife.Pod) -> void:
	if wl.world.water.coast.is_empty():
		return
	for k in 10:
		var q := wl._around(0.15, 1.0)
		if not wl._open_sea(q):
			continue
		s.c = q
		s.n = wl.rng.randi_range(2, 5)
		s.off.resize(s.n)
		s.cyc.resize(s.n)
		s.dur.resize(s.n)
		s.beat.resize(s.n)
		s.was.resize(s.n)
		s.size.resize(s.n)
		s.leap.resize(s.n)
		var base := wl.rng.randf()
		for i in s.n:
			s.off[i] = Vector3(wl.rng.randf_range(-4.0, 4.0), 0.0, wl.rng.randf_range(-3.0, 5.0))
			s.cyc[i] = fmod(base + wl.rng.randf_range(0.0, 0.2), 1.0)  # (they tend to come up together)
			s.dur[i] = wl.rng.randf_range(2.8, 4.2)
			s.beat[i] = wl.rng.randf() * TAU
			s.was[i] = -1.0
			s.leap[i] = 0
			s.size[i] = wl.rng.randf_range(0.85, 1.1)
		if s.n >= 4:
			s.size[s.n - 1] = 0.6  # a calf
			s.off[s.n - 1] = s.off[0] + Vector3(1.2, 0.0, 0.6)
		s.yaw = wl.rng.randf() * TAU
		s.aim = s.yaw
		s.speed = wl.rng.randf_range(3.5, 5.5)
		s.on = true
		return
