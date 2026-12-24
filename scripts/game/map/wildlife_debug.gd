class_name WildlifeDebug
extends RefCounted
## Wildlife's debugging aids, made only when one of their switches is set
## (from_env), so a normal battle carries none of it:
##   FL_DEBUG_WILDLIFE: every five seconds, what wildlife costs, how many of each
##     kind are drawn, what took fright at what, and where one of each is.
##   FL_WILDLIFE_FOLLOW=KIND (birds, waders, heron, cranes, eagle, nest, ducks,
##     soarer, bat, rat, hare, fish, crab, dolphins, deer, coyote, bear, dead):
##     the camera keeps on the first of that kind about.
##   FL_WILDLIFE_LOOK=dx,dy,dz (with FOLLOW): the camera that far off it and
##     looking at it.

var wl: Wildlife
var report := false  # FL_DEBUG_WILDLIFE
var follow := ""  # FL_WILDLIFE_FOLLOW
var _look_off := PackedFloat64Array()  # FL_WILDLIFE_LOOK
var us := 0  # (FL_DEBUG_WILDLIFE) what wildlife cost since the last report, and over how many frames and seconds
var _n := 0
var _t := 0.0
var fright := {}  # (FL_DEBUG_WILDLIFE) what took fright at what, since the last report
var _look_q := Vector3.INF  # (FL_WILDLIFE_LOOK) where the camera looks, eased
var _look_xf := Transform3D.IDENTITY  # (FL_WILDLIFE_LOOK) the camera, as last placed
var _look_eye := Vector3.INF  # (FL_WILDLIFE_LOOK) where the camera is, eased behind a bird put off its nest
var _launched: Wildlife.Soarer = null  # (FOLLOW=nest) the last bird put off its nest, followed up as it climbs away
var _launched_t := 0.0  # and how long ago
var _followed_nest := Vector3.INF  # (FOLLOW=nest) the nest the camera keeps on (the first found with its bird home)


## The debugging the environment asks for, or null if none.
static func from_env(w: Wildlife) -> WildlifeDebug:
	if not OS.has_environment("FL_DEBUG_WILDLIFE") and not OS.has_environment("FL_WILDLIFE_FOLLOW"):
		return null
	var d := WildlifeDebug.new()
	d.wl = w
	d.report = OS.has_environment("FL_DEBUG_WILDLIFE")
	d.follow = OS.get_environment("FL_WILDLIFE_FOLLOW")
	if OS.has_environment("FL_WILDLIFE_LOOK"):
		d._look_off = OS.get_environment("FL_WILDLIFE_LOOK").split_floats(",")
		w.process_priority = 1000  # (after the camera rig: its framing is what's kept)
	return d


## After each frame's wildlife (begun at t0, usec): the report, and the camera kept on what it follows.
func after_tick(t0: int, dt: float) -> void:
	if report:
		_report(t0, dt)
	_follow(dt)


## A fright (or a death) counted for the report: what, and at what.
func frightened(what: String, at: String) -> void:
	var k := what + "@" + at
	fright[k] = int(fright.get(k, 0)) + 1


## A bald eagle put off its nest at p: followed up as it climbs away, if it's the nest followed.
func launched(s: Wildlife.Soarer, p: Vector3) -> void:
	if _followed_nest.x == INF or p.distance_to(_followed_nest) < 1.0:
		_launched = s
		_launched_t = 0.0


## The camera kept on the first of FOLLOW's kind (at its own height: a flock in
## the air, a soaring bird, framed against the sky); with LOOK, that far off it
## and looking at it, in the air too (the camera's own focus keeps to the
## ground). Once it's gone (put up, flown off) the camera stays where it was
## rather than going back to the battle's.
func _follow(dt: float) -> void:
	if follow == "":
		return
	var q := one_of(follow)
	if q.x != INF:
		wl.world.cam.focus(wl.world.cam.focus_pos.lerp(q, minf(1.0, dt * 3.0)))
		if _look_off.size() == 3:
			_look_q = _look_q.lerp(q, minf(1.0, dt * 4.0)) if _look_q.x != INF else q
			var eye := _look_q + Vector3(_look_off[0], _look_off[1], _look_off[2])
			if _launched != null and _launched.on:
				# (a bird off its nest: the camera holds and turns to watch it go,
				# then keeps 9-20 m off it, below it, so it climbs against the sky)
				_launched_t += dt
				var bird := _launched.p
				var off := Vector3(_look_eye.x - bird.x, 0.0, _look_eye.z - bird.z)
				var dist := off.length()
				var want := bird + (off / maxf(dist, 0.01)) * clampf(dist, 9.0, 20.0)
				want.y = maxf(wl._gy(want) + 1.8, bird.y - 4.0)
				var rate := 0.0 if _launched_t < 1.2 else minf(1.4, (_launched_t - 1.2) * 0.6)
				if dist < 7.0:
					rate = 3.0  # (never so close it fills the frame)
				_look_eye = _look_eye.lerp(want, minf(1.0, dt * rate))
				eye = _look_eye
			else:
				_look_eye = eye
			_look_xf = Transform3D(Basis.looking_at(_look_q - eye), eye)
	if _look_xf != Transform3D.IDENTITY:
		wl.world.cam.cam.global_transform = _look_xf


## (FL_DEBUG_WILDLIFE) Every five seconds: what it costs, how many of each are
## drawn, what took fright at what, and where one of each is.
func _report(t0: int, dt: float) -> void:
	us += Time.get_ticks_usec() - t0
	_n += 1
	_t += dt
	if _t < 5.0:
		return
	var drawn: Array = []
	for b: Variant in wl._b:
		drawn.append((b as Wildlife.Batch).drawn())
	print("WILDLIFE %.3f ms/frame  drawn %s (song big duck rat hare fish dolphin crab deer coyote bear heron crane eagle perched)  reach %d  fright %s" % [us / 1000.0 / maxf(1.0, _n), str(drawn), int(wl.reach), str(fright)])
	fright.clear()
	var at := ""
	for k: String in ["birds", "waders", "heron", "cranes", "eagle", "nest", "ducks", "soarer", "bat", "rat", "hare", "fish", "dolphins", "crab", "deer", "coyote", "bear"]:
		var q := one_of(k)
		if q.x != INF:
			at += "  %s %d,%d" % [k, int(q.x), int(q.z)]
	var down := 0
	var up := 0
	for f: Variant in wl._flocks:
		if f.on:
			if f.air:
				up += 1
			else:
				down += 1
	print("WILDLIFE at" + at + "  (flocks down %d, up %d)" % [down, up])
	for f: Wildlife.Flock in wl._flocks:
		if f.on and f.shore and not f.air:
			# (sanderlings: how far each stands up the sand from the water's edge just now, m)
			var from_edge := ""
			for i in f.n:
				from_edge += " %.1f" % (wl._swash_edge(f.p[i].z) - f.p[i].x)
			print("WILDLIFE waders %d at %d,%d from the water's edge:%s" % [f.n, int(f.c.x), int(f.c.z), from_edge])
	if wl.t < 6.0:  # (the first report: where the water is, to look at the fish and ducks)
		var wat := ""
		for r: Variant in wl.world.water.rivers:
			var pts: PackedVector3Array = r.pts
			wat += "  river %d,%d" % [int(pts[pts.size() / 2].x), int(pts[pts.size() / 2].z)]
		for pd: Variant in wl.world.water.ponds:
			wat += "  pond %d,%d" % [int(pd.c.x), int(pd.c.z)]
		print("WILDLIFE water" + wat)
	us = 0
	_n = 0
	_t = 0.0


## (debugging) Where the first of a kind is (a flock down on the ground
## first); INF if there's none about.
func one_of(kind: String) -> Vector3:
	if kind == "dead":
		return (wl._dead[0] as Wildlife.Carcass).p if not wl._dead.is_empty() else Vector3.INF
	if kind == "nest":
		# (the one nest, then its bird once it's put up: never another's)
		if _launched != null and _launched.on:
			return _launched.p
		if _followed_nest.x == INF and wl._nests != null:
			_followed_nest = wl._nests.one_home()
		return _followed_nest
	var groups: Array = {"birds": wl._flocks, "ducks": wl._ducks, "soarer": wl._soarers, "bat": wl._bats, "rat": wl._runners, "hare": wl._runners,
		"fish": wl._schools, "dolphins": wl._pods, "crab": wl._crabs, "deer": wl._herds, "coyote": wl._herds, "bear": wl._herds}.get(kind, [])
	var flying := Vector3.INF
	if kind == "heron" or kind == "cranes" or kind == "eagle":
		for w: Wildlife.Wader in wl._waders:
			if kind != "eagle" and w.on and w.crane == (kind == "cranes"):
				return w.c
		for s: Wildlife.Soarer in wl._soarers:
			if kind == "eagle" and s.on and Wildlife._eagle(s):
				return s.p
		return Vector3.INF
	if kind == "waders":
		for f: Wildlife.Flock in wl._flocks:
			if f.on and f.shore:
				return f.c
	for e: Variant in groups:
		if not e.on or (e is Wildlife.Runner and e.hare != (kind == "hare")) or (e is Wildlife.Herd and Wildlife.BEAST_NAME[e.kind - Wildlife.DEER] != kind):
			continue
		if e is Wildlife.Herd:
			return e.c
		if e is Wildlife.Runner or e is Wildlife.Soarer or e is Wildlife.Crab:
			return e.p
		if e is Wildlife.Flock and e.air:
			if flying.x == INF:
				flying = e.c
			continue
		return e.c
	return flying
