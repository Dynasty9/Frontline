class_name WildlifeNests
extends RefCounted
## (view) The stick nests out on the country power poles (BuildingNest) and
## the bald eagles that keep them. Most of the time one sits on its nest, or
## stands on the rim of it, looking about: now and then it shifts round to
## face the other way along the line, or rouses, half-opening its wings and
## shaking them. It sits tight longer than a small bird would, but men
## walking up the road, a vehicle, gunfire or a shell nearby put it up, and
## it goes off low over the fields beating hard and climbs away to soar
## (one of Wildlife's soaring birds from then on). Some while later, when
## nobody is looking at the nest, it's back.
##
## Like the rest of Wildlife it's only for the eye, made up on each player's
## game. A nest is a few numbers; only those within sight of the camera are
## looked at each frame, and a far one costs one distance check. A sitting
## bird within sight is always drawn (a few at most): the frustum test
## Wildlife's groups use is taken before a look camera moves, and a perched
## bird has no flock to share it.

## How far off a sitting bird is drawn at all.
const SEE := 420.0
## How close men (x) and vehicles (y) come before it goes.
const SHY := Vector2(55.0, 110.0)
## How long it's away once it's been put up (s), before it may come back.
const AWAY := Vector2(80.0, 200.0)
## How many nests in a hundred have their bird at home when the battle starts.
const HOME_ODDS := 70

var nests: Array[Nest] = []
## (FL_WILDLIFE_FOLLOW=nest: for a look at one, the birds sit tight however
## near the fighting is, and go only when FL_NEST_FLUSH says)
var _sit_tight := OS.get_environment("FL_WILDLIFE_FOLLOW") == "nest"
var _flush_at := float(OS.get_environment("FL_NEST_FLUSH")) if OS.has_environment("FL_NEST_FLUSH") else -1.0


class Nest:
	var pole := Vector3.ZERO  # the pole's foot
	var yaw := 0.0  # the pole's turn (the line runs along its x)
	var side := 1.0  # which side of the pole's top the bird sits, and so which way along the line it faces
	var at := Transform3D.IDENTITY  # where it sits, facing the way it faces
	var home := false
	var away := 0.0  # time before it may come back
	var shift := 0.0  # time before it next shifts round
	var rouse := 0.0  # rousing (shaking out its wings) for this much longer
	var look := 0.0  # its turn off straight ahead, looking about
	var look_to := 0.0
	var look_t := 0.0  # until it next looks somewhere else


## The nests on the map's power poles (Decor "pole" entries carrying one).
func _init(decor: Array) -> void:
	for e: Array in decor:
		if String(e[0]) != "pole" or not (e[3] is int) or int(e[3]) != BuildingNest.ON_POLE:
			continue
		var n := Nest.new()
		n.pole = e[1]
		n.yaw = float(e[2])
		var h := posmod(hash(Vector2i(roundi(n.pole.x), roundi(n.pole.z))), 100)
		n.home = h < HOME_ODDS
		n.side = 1.0 if h % 2 == 0 else -1.0
		n.at = BuildingNest.perch(n.pole, n.yaw, n.side)
		n.shift = 20.0 + h * 0.6
		n.look_t = 2.0 + h * 0.05
		nests.append(n)


## Each frame: the birds within sight of the camera sit, look about and take
## fright; one that's away comes home unseen.
func tick(w: Wildlife, dt: float) -> void:
	if nests.is_empty():
		return
	var b: Wildlife.Batch = w._b[Wildlife.EAGLE_M]
	# (FL_NEST_FLUSH=seconds: every bird on its nest is put up then, for a look at it going)
	if _flush_at >= 0.0 and w.t >= _flush_at:
		_flush_at = -1.0
		for n: Nest in nests:
			if n.home:
				_put_up(w, n, n.at.origin + Basis(Vector3.UP, n.yaw).x * 30.0)
	for n: Nest in nests:
		var p := n.at.origin
		if w.cam_pos.distance_squared_to(p) > SEE * SEE:
			# (out of sight: a bird that's away can be back by the time anyone looks)
			if not n.home:
				n.away -= dt
				if n.away <= 0.0:
					n.home = true
			continue
		if not n.home:
			n.away -= dt
			if n.away <= 0.0 and w._unseen(p, SEE):
				n.home = true
			continue
		var near := w._threat(p, SHY.x, SHY.y) if w._scanned and not _sit_tight else -1
		if near >= 0:
			w._fright("eagle", "near")
			_put_up(w, n, w._threats[near])
			continue
		_idle(w, n, dt)
		# sat up on the nest's rim, body tilted up, wings folded (or rousing:
		# half-opened and shaken, the shader's flap and fold)
		var face := n.at.basis.rotated(Vector3.UP, n.look)
		var bas := face * Basis(Vector3.RIGHT, 0.55)
		var fold := 1.0
		var flap := 0.5
		if n.rouse > 0.0:
			var k := sin(n.rouse / 1.4 * PI)
			fold = 1.0 - 0.55 * k
			flap = 0.5 + 0.18 * sin(w.t * 26.0) * k
		b.put(p, bas, Wildlife.SOAR_SIZE[Wildlife.BALD_EAGLE], Color(flap, Wildlife.BALD_EAGLE / Wildlife.BIRD_ROWS, fold, 0.0))


## Looking about: its head and body turn this way and that, now and then it
## swings round to face the other way along the line, or rouses.
func _idle(w: Wildlife, n: Nest, dt: float) -> void:
	n.look_t -= dt
	if n.look_t <= 0.0:
		n.look_t = w.rng.randf_range(1.5, 5.0)
		n.look_to = w.rng.randf_range(-0.9, 0.9)
	n.look = move_toward(n.look, n.look_to, dt * 2.2)
	n.shift -= dt
	if n.shift <= 0.0:
		n.shift = w.rng.randf_range(40.0, 90.0)
		if w.rng.randf() < 0.5:
			n.side = -n.side
			n.at = BuildingNest.perch(n.pole, n.yaw, n.side)
			n.look = 0.0
		else:
			n.rouse = 1.4
	n.rouse = maxf(0.0, n.rouse - dt)


## Something came too close: off the nest, away from it, and up to soar.
func _put_up(w: Wildlife, n: Nest, from_p: Vector3) -> void:
	n.home = false
	n.away = w.rng.randf_range(AWAY.x, AWAY.y)
	w.launch_eagle(n.at.origin, from_p)


## Gunfire or a shell at `p`, heard `r` around: a bird on its nest goes too
## (from a little further: it's sat up high, and wary).
func startle(w: Wildlife, p: Vector3, r: float) -> void:
	for n: Nest in nests:
		if n.home and not _sit_tight and Wildlife._d2(n.at.origin, p) < r * r * 2.0 and w.cam_pos.distance_squared_to(n.at.origin) < SEE * SEE:
			w._fright("eagle", "fire")
			_put_up(w, n, p)


## (debugging) Where the first nest with its bird at home is; INF if none.
func one_home() -> Vector3:
	for n: Nest in nests:
		if n.home:
			return n.at.origin
	return Vector3.INF
