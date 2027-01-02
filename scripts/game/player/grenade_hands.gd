class_name GrenadeHands
extends Node3D
## The player's own hands round a grenade, as he sees them (`HandGrenade` says
## where he's got to): it comes up in his right hand, a finger of his left goes
## through the ring and hauls the pin out, the lever springs away, and his arm
## goes back and over. His weapon is out of the picture meanwhile
## (CommanderHands.lowered).
##
## Built at full size and drawn small and near, as CommanderHands is.

signal sounded(what: String)

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## Where the grenade is and how it's turned, in the view's frame: [when (s, or
## how far through), where, turn, how it gets there].
const UP := [
	[0.0, Vector3(0.17, -0.36, -0.22), Vector3(-0.5, -0.4, -0.5), EASE],
	[0.13, Vector3(0.1, -0.19, -0.28), Vector3(-0.05, -0.2, -0.3), EASE],
	[0.28, Vector3(0.055, -0.072, -0.3), Vector3(0.3, -0.02, -0.12), EASE],
	[0.37, Vector3(0.05, -0.068, -0.295), Vector3(0.32, 0.02, -0.08), EASE],
	[0.43, Vector3(0.078, -0.064, -0.29), Vector3(0.24, -0.1, -0.22), BLOW],
	[HandGrenade.PIN, Vector3(0.1, -0.062, -0.295), Vector3(0.18, -0.12, -0.2), EASE],
]
## Kept back, ready to go; then his arm back past his ear, over, and down across him.
const READY := [Vector3(0.112, -0.06, -0.29), Vector3(0.14, -0.14, -0.22)]
const OVER := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.42, Vector3(0.2, 0.05, -0.2), Vector3(0.75, -0.25, -0.45), EASE],
	[0.55, Vector3(0.21, 0.075, -0.17), Vector3(0.9, -0.25, -0.45), EASE],
	[1.0, Vector3(0.045, 0.0, -0.47), Vector3(-0.7, 0.15, 0.1), BLOW],
]
const DOWN := [
	[0.0, Vector3(0.045, 0.0, -0.47), Vector3(-0.7, 0.15, 0.1), EASE],
	[0.4, Vector3(-0.03, -0.17, -0.43), Vector3(-0.55, 0.28, 0.0), AWAY],
	[1.0, Vector3(0.0, -0.5, -0.28), Vector3(-0.2, 0.3, -0.2), BLOW],
]

## His left hand, off its place at the ring, in the grenade's own frame; and how open it is.
const TO_RING := [
	[0.0, Vector3(-0.2, -0.26, 0.1), Vector3.ZERO, 1.0, EASE],
	[0.17, Vector3(-0.09, -0.07, 0.03), Vector3.ZERO, 0.7, EASE],
	[0.29, Vector3.ZERO, Vector3.ZERO, 0.0, EASE],
	[0.37, Vector3(-0.003, 0.0, 0.0), Vector3.ZERO, 0.0, EASE],
	[0.43, Vector3(-0.1, -0.01, -0.01), Vector3(0.0, 0.1, 0.1), 0.0, AWAY],
	[HandGrenade.PIN, Vector3(-0.27, -0.24, 0.03), Vector3(0.0, 0.2, 0.2), 0.0, EASE],
]
const PULLED := 0.375  # when the pin comes away (s)
const LEVER_LASTS := 0.3  # how long the lever is seen going: off over his head, and not down past him again (s)
## The grenade flies on from his fingers as he sees it till the battle's own one
## is there to take its place (`handed_over`); if none comes, this long (s).
const ALONE := 0.3
const GATHERS := 0.07  # it's seen to gather its speed over about this long (s): at full speed from the first it was half its size a frame on

var thing: Node3D
var body: MeshInstance3D
var lever: MeshInstance3D
var pin: MeshInstance3D
var right: FirstPersonArms
var left: FirstPersonArms
var dressed := false
var _kind := "m67"
var _grip: FirstPersonArms.Hold
var _ring: FirstPersonArms.Hold
var _open: FirstPersonArms.Hold
var _open_right: FirstPersonArms.Hold
var _was := HandGrenade.Step.NONE
var _was_t := 0.0
var _flies: MeshInstance3D  # the grenade just out of his hand
var _flies_from := Transform3D.IDENTITY
var _flies_t := -1.0  # and since when (s)
var _handed := false  # the battle's own one has it from here
var _flown := -1.0  # how long the lever's been gone (s)
var _flew_from := Transform3D.IDENTITY  # and where the grenade was as it went
var _clock := 0.0
var _sway := Vector2.ZERO


## Are its models in this build? (The browser's leaves them out.)
static func has() -> bool:
	return FirstPersonArms.has() and ViewmodelRifle.has("m67")


static func make(team: int, look: SkinnedRifleman = null) -> GrenadeHands:
	var h := GrenadeHands.new()
	h.name = "GrenadeHands"
	h._kind = ViewmodelRifle.THROWN[0 if team == 0 else 1]
	h._build(team, look)
	return h


func _build(team: int, look: SkinnedRifleman) -> void:
	scale = Vector3.ONE * CommanderHands.SCALE
	dressed = look != null
	thing = Node3D.new()
	add_child(thing)
	var parts := ViewmodelRifle.add(thing, _kind)
	body = parts["body"]
	lever = parts["lever"]
	pin = parts["pin"]
	var gloves := "tactical" if team == 0 else "work"
	right = FirstPersonArms.make(gloves, false, look)
	left = FirstPersonArms.make(gloves, true, look)
	thing.add_child(right)
	thing.add_child(left)
	_grip = FirstPersonArms.hold(_kind + " grip")
	_ring = FirstPersonArms.hold(_kind + " ring")
	_open = FirstPersonArms.hold("open")
	_open_right = FirstPersonArms.hold("open").mirrored()
	for m in thing.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flies = MeshInstance3D.new()
	_flies.mesh = body.mesh
	for i in body.get_surface_override_material_count():
		_flies.set_surface_override_material(i, body.get_surface_override_material(i))
	_flies.material_override = body.material_override
	_flies.cast_shadow = body.cast_shadow
	_flies.visible = false
	add_child(_flies)
	visible = false


## Prints his sleeves like his own uniform, once his character's there.
func dress(look: SkinnedRifleman) -> void:
	dressed = true
	right.dress(look)
	left.dress(look)


## This frame, `dt` on: his hands as they are at `it`. `turn` how fast his head
## is turning (rad/s), `step` and `stride` his walk, as CommanderHands.pose has them.
func pose(dt: float, it: HandGrenade, step: float, stride: float, turn: Vector2) -> void:
	visible = it.busy()
	if not visible:
		_was = HandGrenade.Step.NONE
		_flies_t = -1.0
		return
	_clock += dt
	_tell(it)
	var at := Vector3.ZERO
	var rot := Vector3.ZERO
	match it.step:
		HandGrenade.Step.PIN:
			var up := _of(UP, it.t)
			at = up[0]
			rot = up[1]
		HandGrenade.Step.HELD:
			var last: Array = UP[UP.size() - 1]
			var u := smoothstep(0.0, 0.25, it.t)
			at = (last[1] as Vector3).lerp(READY[0], u)
			rot = (last[2] as Vector3).lerp(READY[1], u)
			# (the longer he keeps it, the tighter he holds it)
			var shake := smoothstep(0.8, HandGrenade.FUZE, it.burnt) * 0.0016
			at += Vector3(sin(_clock * 41.0), sin(_clock * 53.0 + 1.0), 0.0) * shake
			_from = [at, rot]
		HandGrenade.Step.ARM:
			if _was == HandGrenade.Step.PIN:
				_from = [UP[UP.size() - 1][1], UP[UP.size() - 1][2]]
			var i := RifleReload.step_of(OVER, it.t / HandGrenade.ARM)
			var u := RifleReload.along(OVER, i, it.t / HandGrenade.ARM)
			at = (_from[0] if i == 1 else OVER[i - 1][1] as Vector3).lerp(OVER[i][1], u)
			rot = (_from[1] if i == 1 else OVER[i - 1][2] as Vector3).lerp(OVER[i][2], u)
		HandGrenade.Step.AFTER:
			var over := _of(DOWN, it.t / HandGrenade.AFTER)
			at = over[0]
			rot = over[1]
	_sway = _sway.lerp(Vector2(clampf(turn.x * 0.02, -0.06, 0.06), clampf(turn.y * 0.02, -0.05, 0.05)), 1.0 - exp(-dt * 10.0))
	at += Vector3(sin(step) * 0.009, -absf(cos(step)) * 0.011 + sin(_clock * 1.7) * 0.002, 0.0) * maxf(stride, 0.3)
	rot += Vector3(_sway.y, _sway.x, sin(step) * 0.02 * stride)
	if it.step == HandGrenade.Step.PIN and _was != it.step:
		_handed = false
		_flies_t = -1.0
	elif it.step == HandGrenade.Step.AFTER and _was == HandGrenade.Step.ARM and not _handed:
		_flies_t = 0.0
		_flies_from = thing.transform * body.transform
		_fresh = true
	thing.transform = Transform3D(Basis.from_euler(rot), at)
	_fingers(dt, it)
	_fly(dt)
	_was = it.step


var _from: Array = [READY[0], READY[1]]


var _fresh := false  # just let go of


## The grenade on its way from his open hand, this frame.
func _fly(dt: float) -> void:
	if _flies_t >= 0.0:
		_flies_t = _flies_t + dt if _flies_t < ALONE else -1.0
	_flies.visible = _flies_t >= 0.0 and not _handed
	if _flies.visible:
		_flies.transform = Transform3D(Basis(Vector3.RIGHT, -_flies_t * 14.0) * _flies_from.basis, _flies_from.origin + _gone(_flies_t))
		if _fresh:
			# (it didn't come here from wherever the last one went: no smear across the picture)
			_fresh = false
			RenderingServer.instance_teleport(_flies.get_instance())


## How far it's gone from his hand, `t` after it left.
static func _gone(t: float) -> Vector3:
	return HandGrenade.thrown(Vector3.FORWARD) * (t - GATHERS * (1.0 - exp(-t / GATHERS)))


## The battle's own grenade is there: it's that one he sees from now on. Where
## his own had got to (in the world), for that one to be drawn on from.
func handed_over() -> Vector3:
	_handed = true
	_flies.visible = false
	body.visible = false
	var view := get_parent_node_3d()
	# (drawn small and near, it looks to be as far off as it would be full size)
	return view.global_transform * (_flies_from.origin + _gone(_flies_t) if _flies_t >= 0.0 else thing.position)


## Which finger does what: his right closed on it till it goes, his left at the
## ring, the pin on that finger as it's drawn, the lever on its way.
func _fingers(dt: float, it: HandGrenade) -> void:
	var gone := it.step == HandGrenade.Step.AFTER
	body.visible = not gone and not _handed
	right.transform = _grip.at
	var opening := smoothstep(0.7, 1.0, it.t / HandGrenade.ARM) * 0.7 if it.step == HandGrenade.Step.ARM else (lerpf(0.7, 1.0, smoothstep(0.0, 0.3, it.t / HandGrenade.AFTER)) if gone else 0.0)
	right.bend(_grip.toward(_open_right, opening))
	# (his left has the ring on its finger as it goes, and isn't seen again)
	left.visible = it.step == HandGrenade.Step.PIN
	pin.visible = left.visible
	if left.visible:
		var i := RifleReload.step_of(TO_RING, it.t)
		var u := RifleReload.along(TO_RING, i, it.t)
		var off := (TO_RING[i - 1][1] as Vector3).lerp(TO_RING[i][1], u)
		var tilt := (TO_RING[i - 1][2] as Vector3).lerp(TO_RING[i][2], u)
		var moved := Transform3D(Basis.IDENTITY, off) * _about(pin_at(), Basis.from_euler(tilt))
		left.transform = moved * _ring.at
		left.bend(_ring.toward(_open, lerpf(TO_RING[i - 1][3], TO_RING[i][3], u)))
		pin.transform = moved if it.t >= PULLED else Transform3D.IDENTITY
	# the lever, thrown up and out to his left by its spring, turning over
	if _flown >= 0.0:
		_flown += dt
	lever.visible = not gone and (_flown < 0.0 or _flown < LEVER_LASTS)
	if _flown < 0.0:
		lever.transform = Transform3D.IDENTITY
	else:
		var spin := Basis(Vector3(0.9, 0.2, 0.35).normalized(), _flown * 19.0)
		var way := Vector3(-0.7, 2.7, 0.35) * _flown + Vector3.DOWN * 4.9 * _flown * _flown
		# (it's on its own from there, whatever his arm does next)
		lever.transform = thing.transform.affine_inverse() * _flew_from * Transform3D(Basis.IDENTITY, way) * _about(Vector3(0.0, 0.03, 0.025), spin)


## The grenade itself, for the battle's own one to look the same as it leaves him.
func likeness() -> MeshInstance3D:
	return _flies.duplicate() as MeshInstance3D


## Where the ring hangs on it.
func pin_at() -> Vector3:
	return Vector3(-0.02, 0.04, 0.0)


## What's heard, each at its moment.
func _tell(it: HandGrenade) -> void:
	if it.step == HandGrenade.Step.PIN:
		if _was != it.step:
			_flown = -1.0
			_was_t = -1.0
			sounded.emit("own_frag_up")
		if _was_t < PULLED and it.t >= PULLED:
			sounded.emit("own_pin")
		_was_t = it.t
	elif it.live() and _flown < 0.0:
		_flown = 0.0
		_flew_from = thing.transform
		sounded.emit("own_spoon")
	if it.step == HandGrenade.Step.ARM and it.t >= HandGrenade.ARM * 0.45 and _was_t >= 0.0:
		_was_t = -1.0
		sounded.emit("own_throw")


static func _of(table: Array, now: float) -> Array:
	var i := RifleReload.step_of(table, now)
	var u := RifleReload.along(table, i, now)
	return [(table[i - 1][1] as Vector3).lerp(table[i][1], u), (table[i - 1][2] as Vector3).lerp(table[i][2], u)]


static func _about(at: Vector3, turn: Basis) -> Transform3D:
	return Transform3D(turn, at - turn * at)
