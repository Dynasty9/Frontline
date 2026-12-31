class_name RoundRide
extends Node3D
## A film's shot that goes with a round: from beside the gun as it fires, close
## behind the round all the way across, to what it does when it gets there
## (MissionScene shows it, MissionScript.scene asks for it).
##
## A missile is a thing in the battle, so the camera finds the real one and
## gives chase. A tank's dart is not: it crosses in a tenth of a second and the
## battle only ever draws its streak. So the film shows one of its own, slowed
## to `fly` seconds, shedding the three petals that held it in the barrel, and
## the mission's script lands the real blow as it arrives.

const FROM := Vector3(-2.7, 0.8, 1.9)  # the lens before the gun fires: along the shot from the muzzle, above it, to its side (m)
const WITH := Vector3(-2.3, 0.42, 0.85)  # and with a dart in flight
const WITH_MISSILE := Vector3(-3.6, 1.0, 1.7)  # (further out: its motor's smoke is right behind it)
const SHORT := 15.0  # it pulls up this far short of what's hit (m)
const OFF := Vector2(2.9, 5.2)  # by then it has risen and swung out to this: above, to the side (m)
const EASE := 1.45  # over 1, the dart leaves slowly and arrives fast
const PLATE := 2.6  # what a round strikes is this far out from a tank's middle (m)
const CLEAR := 1.1  # a dart's path is bowed to keep this far off the ground (m)
const DART := 1.25  # its length (m): nearly twice life, or it's a splinter on the screen
const PETALS := 0.55  # the share of the way over which the petals peel off and are left behind
const SAND := Color(0.72, 0.6, 0.44, 0.3)
const SAND_EVERY := 5.0  # the shock it drags along flicks the sand up this often (m)

var world: World
var side := 1.0  # which side of the shot the camera is on
var _lead := 0.35
var _fly := 1.1
var _missile := false
var _shooter := 0
var _into := 0
var _from := Vector3.ZERO
var _hit := Vector3.ZERO
var _bow := 0.0  # how high a dart's path is bowed at its middle (m)
var _fired := false
var _round: Projectile
var _landed := -1.0  # when a missile got there (s into the shot)
var _p := Vector3.ZERO  # the missile, and which way it's going
var _dir := Vector3.RIGHT
var _dart: Node3D
var _tail: MeshInstance3D
var _petals: Array[Node3D] = []
var _dusted := 0.0
var _cam := Vector3.INF
var _look := Vector3.INF


static func rides(shot: Dictionary) -> bool:
	return shot.has("round") or shot.has("missile")


func start(w: World, shot: Dictionary) -> void:
	world = w
	_missile = shot.has("missile")
	_shooter = int(shot.get("missile" if _missile else "round", 0))
	_into = int(shot.get("into", 0))
	_lead = float(shot.get("lead", _lead))
	_fly = float(shot.get("fly", _fly))
	side = float(shot.get("side", side))
	_hit = shot.get("at", Vector3.ZERO)
	_from = _hit - Vector3(60, 0, 0)
	_aim()
	if not _missile:
		_make_dart()


## How far along the way a dart is, 0 to 1, `t` seconds after it left.
static func gone(t: float, fly: float) -> float:
	return pow(clampf(t / maxf(fly, 0.01), 0.0, 1.0), EASE)


## How high the middle of a dart's path has to be bowed to clear the ground.
static func bow(from: Vector3, to: Vector3, ground: Callable) -> float:
	var most := 0.0
	for i: int in range(2, 19):
		var u := i / 20.0
		var p := from.lerp(to, u)
		most = maxf(most, (float(ground.call(p)) + CLEAR - p.y) / (4.0 * u * (1.0 - u)))
	return minf(most, 7.0)


## Where the shooter's gun and what it's laid on are at the moment. Either may
## be gone already: then the shot is made from where they were last.
func _aim() -> void:
	var gun := world.entity(_shooter) as Vehicle
	if gun != null and not gun.gone:
		_from = (gun.turret_pos() + Vector3(0, 0.5, 0) if _missile else gun.barrel_tip()) + _drawn(gun)
	var it := world.entity(_into) as Vehicle
	if it != null and not it.gone:
		_hit = it.position + _drawn(it) + Vector3(0, 1.75, 0)
		# (its front plate, not its middle)
		_hit -= Defs.flat(_hit - _from).normalized() * PLATE
	if _from.distance_to(_hit) > 1.0:
		_dir = (_hit - _from).normalized()
	_p = _from


## A vehicle is drawn between the battle's ticks, not where the last one left it.
func _drawn(v: Vehicle) -> Vector3:
	return (v.global_transform * v.draw_offset()).origin - v.global_position


## The camera, `t` seconds into the shot.
func place(t: float, dt: float) -> Transform3D:
	if not _fired and t < _lead:
		_aim()
	elif not _fired:
		_fired = true
		_bow = bow(_from, _hit, world.ground_y)
		if not _missile and world.fx:
			world.fx._cannon(_from, _hit, world.entity(_shooter), &"Effects", true)
	return _chase(t, dt) if _missile else _with_dart(t)


func focus() -> Vector3:
	return _hit


func _at(u: float) -> Vector3:
	return _from.lerp(_hit, u) + Vector3(0, 4.0 * _bow * u * (1.0 - u), 0)


func _with_dart(t: float) -> Transform3D:
	var since := t - _lead
	var u := gone(since, _fly)
	var far := _from.distance_to(_hit)
	var p := _at(u)
	var dir := (_at(minf(u + 0.02, 1.0)) - _at(maxf(u - 0.02, 0.0))).normalized()
	_show_dart(p, dir, u, since)
	# (off the gun and in behind the dart over the first stretch, out and up over the last)
	var on := smoothstep(0.0, 0.22, u)
	# (it lets the dart run on ahead, and rises and swings out no faster than
	# that, so the dart is still in the picture as it gets there)
	var off := pow(clampf((u - 0.4) / 0.6, 0.0, 1.0), 2.0)
	var by := FROM.lerp(WITH, on)
	var along := u * far + lerpf(by.x, -SHORT, off)
	var after := maxf(since - _fly, 0.0)
	along -= 2.2 * (1.0 - exp(-1.6 * after))  # (knocked back by what goes up in front of it, and drifting)
	return _lens(_at(clampf(along / far, 0.0, 1.0)) + dir * minf(along, 0.0), dir, Vector2(lerpf(by.y, OFF.x, off), lerpf(by.z, OFF.y, off)),
		(p + dir * minf(9.0, (1.0 - u) * far)).lerp(_hit, smoothstep(0.6, 1.0, u) * 0.6), after)


## After a missile: it steers and it weaves, and the camera is always a little
## late in going with it.
func _chase(t: float, dt: float) -> Transform3D:
	if not is_instance_valid(_round) and _fired and _landed < 0.0:
		for x: Projectile in world.projectiles:
			if x.ptype == ProjectileKind.ATGM and x.position.distance_to(_from) < 14.0:
				_round = x
				break
	if is_instance_valid(_round) and not _round.gone and _landed < 0.0:
		var now: Vector3 = _round.model.global_position if _round.model else _round.position
		if now.distance_to(_p) > 0.02:
			_dir = _dir.slerp((now - _p).normalized(), clampf(dt * 7.0, 0.0, 1.0)).normalized()
		_p = now
	elif _round != null and _landed < 0.0:
		_landed = t
	var left := Defs.flat(_hit - _p).length()
	var off := 1.0 if _landed >= 0.0 else 1.0 - smoothstep(SHORT * 0.5, SHORT * 2.2, left)
	var by := FROM.lerp(WITH_MISSILE, smoothstep(0.0, 14.0, _p.distance_to(_from)))
	var after := maxf(t - _landed, 0.0) if _landed >= 0.0 else 0.0
	var flat := Defs.flat(_hit - _from).normalized()
	var want := _p + _dir * by.x
	# (it doesn't follow it in)
	var over := Defs.flat(want - _hit).dot(flat) + SHORT
	if over > 0.0:
		want -= flat * over
	var went := _lens(want, _dir, Vector2(lerpf(by.y, OFF.x, off), lerpf(by.z, OFF.y, off)), (_p + _dir * 9.0).lerp(_hit, off), after)
	if _cam == Vector3.INF:
		_cam = went.origin
		_look = went.origin - went.basis.z * 20.0
	_cam = _cam.lerp(went.origin, 1.0 - exp(-dt * 14.0))
	_look = _look.lerp(went.origin - went.basis.z * 20.0, 1.0 - exp(-dt * 9.0))
	return Transform3D(Basis.looking_at(_look - _cam, Vector3.UP), _cam)


func _lens(along: Vector3, dir: Vector3, off: Vector2, look: Vector3, after: float) -> Transform3D:
	var right := dir.cross(Vector3.UP).normalized() * side
	var from := along + right * off.y + Vector3(0, off.x, 0)
	from.y = maxf(from.y, world.ground_y(from) + MissionScene.EYE)
	if after > 0.0:
		# (what flies off it flies up: the lens goes some of the way with it, shaken)
		look += Vector3(0, 1.9 * (1.0 - exp(-3.0 * after)), 0)
		var hard := 0.32 * exp(-3.4 * after)
		look += Vector3(0, sin(after * 71.0), 0) * hard + right * sin(after * 53.0 + 1.0) * hard
	return Transform3D(Basis.looking_at(look - from, Vector3.UP), from)


# --- the dart ---------------------------------------------------------------------------

func _show_dart(p: Vector3, dir: Vector3, u: float, since: float) -> void:
	_dart.visible = since >= 0.0 and u < 1.0
	if not _dart.visible:
		return
	_dart.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.BACK, since * 0.6), p)
	# (its tracer is what shows of it further off)
	var glow := 1.0 + 6.0 * smoothstep(0.55, 1.0, u)
	_tail.scale = Vector3(glow, 1.0, glow)
	# the petals open like a flower and the air takes them back past the lens
	var k := u / PETALS
	for i: int in _petals.size():
		var petal := _petals[i]
		petal.visible = k < 1.0
		# (between two of them is where the camera is)
		var a := atan2(WITH.y, WITH.z * side) + TAU * (i + 0.5) / _petals.size()
		var out := Vector3(cos(a), sin(a), 0.0)
		petal.position = out * (0.045 + 1.5 * k * k) + Vector3(0, 0, -0.1 + 3.6 * k * k)
		petal.basis = Basis(out.cross(Vector3.FORWARD).normalized(), -minf(k * 2.4, 2.0) - 5.0 * k * k) * Basis(Vector3.BACK, a)
	# the shock off its nose flicks up the sand it passes over
	var went := u * _from.distance_to(_hit)
	while world.fx and _dusted < went:
		_dusted += SAND_EVERY
		var g := _at(clampf(_dusted / _from.distance_to(_hit), 0.0, 1.0))
		g.y = world.ground_y(g) + 0.15
		world.fx.gunfx.puff(g, Vector3(0, 0.9, 0) + dir * 1.5, 0.25, 1.3, 1.6, SAND, 2.4, 0.1)


func _make_dart() -> void:
	_dart = Node3D.new()
	_dart.visible = false
	add_child(_dart)
	_part(_tube(0.021, 0.021, DART), Vector3.ZERO, "metal_dark")
	_part(_tube(0.021, 0.001, 0.2), Vector3(0, 0, -DART * 0.5 - 0.1), "metal_dark")
	for i: int in 6:
		var fin := BoxMesh.new()
		fin.size = Vector3(0.006, 0.085, 0.17)
		var a := TAU * i / 6.0
		_part(fin, Vector3(-sin(a), cos(a), 0.0) * 0.055 + Vector3(0, 0, DART * 0.5 - 0.09), "metal_dark", a)
	# the tracer burning in its tail
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.55, 0.2)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.45, 0.14)
	glow.emission_energy_multiplier = 14.0
	var tail := MeshInstance3D.new()
	_tail = tail
	tail.mesh = _tube(0.001, 0.017, 0.42)
	tail.material_override = glow
	tail.rotation.x = -PI * 0.5
	tail.position.z = DART * 0.5 + 0.21
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dart.add_child(tail)
	for i: int in 3:
		var petal := Node3D.new()
		var body := MeshInstance3D.new()
		body.mesh = _petal_mesh()
		petal.add_child(Mats.apply(body, "aluminium"))
		_dart.add_child(petal)
		_petals.append(petal)


## A third of a sabot: a shell of light alloy round the dart, a scoop at its
## front for the air to get under and a thick saddle where it filled the bore.
## Made about its own middle, facing +X.
func _petal_mesh() -> ArrayMesh:
	# [along it, how far out its skin is] (m), front to back
	var skin := [Vector2(-0.27, 0.062), Vector2(-0.255, 0.07), Vector2(-0.2, 0.047), Vector2(-0.09, 0.041), Vector2(-0.055, 0.074), Vector2(0.03, 0.076), Vector2(0.05, 0.046), Vector2(0.17, 0.034), Vector2(0.28, 0.026)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(k: int, a: float, inner: bool) -> Vector3:
		var p: Vector2 = skin[k]
		var out := (p.y - 0.012 if k == 0 else 0.022) if inner else p.y
		return Vector3(cos(a) * out - 0.045, sin(a) * out, p.x)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for v: Vector3 in [a, b, c, a, c, d]:
			st.set_uv(Vector2(v.z * 4.0, v.y * 4.0))
			st.add_vertex(v)
	const WAYS := 7
	const HALF := PI / 3.0 - 0.03
	for k: int in skin.size() - 1:
		for w: int in WAYS:
			var a := lerpf(-HALF, HALF, float(w) / WAYS)
			var b := lerpf(-HALF, HALF, float(w + 1) / WAYS)
			quad.call(ring.call(k, a, false), ring.call(k + 1, a, false), ring.call(k + 1, b, false), ring.call(k, b, false))
			quad.call(ring.call(k, b, true), ring.call(k + 1, b, true), ring.call(k + 1, a, true), ring.call(k, a, true))
			if k == 0:
				quad.call(ring.call(0, a, false), ring.call(0, b, false), ring.call(0, b, true), ring.call(0, a, true))
			if k == skin.size() - 2:
				quad.call(ring.call(k + 1, b, false), ring.call(k + 1, a, false), ring.call(k + 1, a, true), ring.call(k + 1, b, true))
		for e: float in [-HALF, HALF]:
			var f: Array = [ring.call(k, e, false), ring.call(k, e, true), ring.call(k + 1, e, true), ring.call(k + 1, e, false)]
			if e > 0.0:
				f.reverse()
			quad.callv(f)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


func _tube(bottom: float, top: float, long: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = long
	m.radial_segments = 12
	m.rings = 1
	return m


func _part(mesh: Mesh, at: Vector3, mat: String, roll := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	# (a cylinder stands on end: its top goes to the front, which is -Z)
	mi.basis = Basis(Vector3.BACK, roll) if mesh is BoxMesh else Basis(Vector3.RIGHT, -PI * 0.5)
	_dart.add_child(Mats.apply(mi, mat, Color(1.7, 1.68, 1.64)))
