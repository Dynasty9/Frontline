class_name BodyReflexes
extends RefCounted
## The muscles of a man going down. His body is the same jointed one the dead
## have (SkinnedRagdoll), but while his NervousSystem lasts its joints pull
## towards a pose, his legs carry him, he steps to where he'd otherwise fall,
## a hand goes to the wound, the other goes out to meet the ground, and he curls
## up round it. When his nerves go, so does all of that, and only the weight is left.
##
## The pulling itself is the physics engine's own (a spring in each joint), so
## the script only says what to pull towards, sixty times a second while he's on
## his feet and fifteen once he's down.

enum {STAGGER, FALL, GROUND}

const SWING := 0.26  # a step takes this long (s)
const STRIDE := 0.78  # and goes no further than this (m)
const UNSTEADY := 0.13  # his weight this far outside his feet: he steps (m)
const LEASH := 1.1  # further than this from where he was hit, he's drawn back (m)
const GRAVITY := 9.8
const SHOVE := 1.1  # how far off balance the blow puts him

## How firmly each joint is held by a man wide awake (N m a radian), and how
## much it resists being turned at all.
const GRIP := {
	"Spine2": [260.0, 22.0], "Head": [45.0, 3.5],
	"LeftArm": [42.0, 4.0], "RightArm": [42.0, 4.0],
	"LeftForeArm": [26.0, 1.8], "RightForeArm": [26.0, 1.8],
	"LeftUpLeg": [110.0, 11.0], "RightUpLeg": [110.0, 11.0],
	"LeftLeg": [90.0, 7.0], "RightLeg": [90.0, 7.0],
	"LeftFoot": [30.0, 2.0], "RightFoot": [30.0, 2.0],
}
const LIMP := 0.9  # what's left of the resistance in a body with no life in it
const SIDES: Array[String] = ["Left", "Right"]

var nerves: NervousSystem
var phase := STAGGER
var done := false  # nothing of him left to drive: the body is only a body
var steps := 0  # he has taken, staggering
var _rag: SkinnedRagdoll
var _joints := {}  # part -> its joint
var _hinge := {}  # part -> [axis it bends about, which way is bent]
var _hips: RigidBody3D
var _chest: RigidBody3D
var _head: RigidBody3D
var _feet: Array[RigidBody3D] = []
var _thighs: Array[RigidBody3D] = []
var _shins: Array[RigidBody3D] = []
var _fore: Array[RigidBody3D] = []
var _hand: Array[Vector3] = []  # where the palm is, in the forearm's own space
var _mass := 0.0
var _height := 0.95  # his pelvis, as he stood
var _sole := 0.1  # and his ankles
var _reach := 0.9  # hip to ankle, the leg straight
var _thigh_len := 0.45
var _shin_len := 0.45
var _began := Vector3.ZERO
var _planted: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _swing := [-1.0, -1.0]  # how far through a step each foot is, or -1
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _wound_body: RigidBody3D
var _wound := Vector3.ZERO  # in that body's own space
var _backwards := Vector3.ZERO  # he goes over backwards, this way (or zero: he folds)
var _fell_at := 0.0
var _down_at := 0.0
var _still := 0.0
var _wait := 0.0
var _held := -1.0  # how firmly the joints were last set
var _forced: Array[RigidBody3D] = []


func _init(rag: SkinnedRagdoll, brain: NervousSystem, blow: Vector3) -> void:
	_rag = rag
	nerves = brain
	_hips = rag.bodies["Hips"]
	_chest = rag.bodies["Spine2"]
	_head = rag.bodies["Head"]
	var actor := rag.actor
	for side in SIDES:
		_feet.append(rag.bodies[side + "Foot"])
		_thighs.append(rag.bodies[side + "UpLeg"])
		_shins.append(rag.bodies[side + "Leg"])
		_fore.append(rag.bodies[side + "ForeArm"])
		var wrist := actor.joint(side + "Hand")
		_hand.append(actor.joint(side + "ForeArm").affine_inverse() * wrist.origin.lerp(actor.joint(side + "HandMiddle1").origin, 0.8))
	for body: RigidBody3D in rag.bodies.values():
		_mass += body.mass
	_thigh_len = actor.joint("LeftUpLeg").origin.distance_to(actor.joint("LeftLeg").origin)
	_shin_len = actor.joint("LeftLeg").origin.distance_to(actor.joint("LeftFoot").origin)
	_reach = _thigh_len + _shin_len
	_sole = actor.target_rest[int(actor.bones["LeftFoot"])].origin.y
	_began = _hips.global_position
	_height = _began.y - _floor(_began)
	for side in 2:
		_planted[side] = _feet[side].global_position
	_find_wound(blow)
	_strike(blow)
	_wire()
	# (a man on his knee or his belly has no feet to keep)
	if _height < 0.68 or nerves.part == NervousSystem.Part.HEAD:
		_fall()


## Thrown by a blast, he has nothing to stand on.
func thrown() -> void:
	_fall()


func _floor(at: Vector3) -> float:
	var actor := _rag.actor
	return actor.ground_height.call(at) if actor.ground_height.is_valid() else actor.ground_y


## The wound: on the side of the struck part the round came from.
func _find_wound(blow: Vector3) -> void:
	const AT := {
		NervousSystem.Part.HEAD: ["Head", 0.5], NervousSystem.Part.CHEST: ["Spine2", 0.72], NervousSystem.Part.BELLY: ["Spine2", 0.25],
		NervousSystem.Part.PELVIS: ["Hips", 0.5], NervousSystem.Part.LEFT_ARM: ["LeftArm", 0.55], NervousSystem.Part.RIGHT_ARM: ["RightArm", 0.55],
		NervousSystem.Part.LEFT_LEG: ["LeftUpLeg", 0.6], NervousSystem.Part.RIGHT_LEG: ["RightUpLeg", 0.6]}
	var row: Array = AT[nerves.part]
	_wound_body = _rag.bodies[row[0]]
	var shape: CollisionShape3D = _wound_body.get_child(0)
	var capsule := shape.shape as CapsuleShape3D
	var along := (float(row[1]) - 0.5) * (capsule.height - capsule.radius * 2.0)
	var middle := shape.transform * Vector3(0.0, along, 0.0)
	# (he can't reach his own back: a round from behind comes out in front)
	var front := -_rag.actor.global_basis.z
	var out := front
	if blow.length_squared() > 0.0001:
		out = -Defs.flat(blow).normalized()
		if out.dot(front) < 0.25:
			out = (out.slide(front) + front).normalized()
	_wound = middle + _wound_body.global_basis.inverse() * out * (capsule.radius + 0.03)


## The blow is taken where it landed: an arm is flung back, a leg is knocked
## from under him, a shoulder turns him.
func _strike(blow: Vector3) -> void:
	if blow.length_squared() < 0.0001:
		return
	var away := Defs.flat(blow).normalized()
	if nerves.seed_f < 0.5 and nerves.part in [NervousSystem.Part.CHEST, NervousSystem.Part.LEFT_ARM, NervousSystem.Part.RIGHT_ARM] and away.dot(_rag.actor.global_basis.z) > 0.4:
		_backwards = away
	# (his rig and his plates stop it, and all of him goes with them: enough to
	# put him off his feet unless he finds them again)
	var limb := nerves.part > NervousSystem.Part.PELVIS
	for body: RigidBody3D in _rag.bodies.values():
		if not body in _feet:
			body.linear_velocity += Defs.flat(blow) * SHOVE * (0.55 if limb else 1.0)
	var at := _wound_body.global_transform * _wound
	var light := clampf(8.0 / _wound_body.mass, 0.6, 3.0)
	_wound_body.linear_velocity += blow * light * 0.6
	var spin := (at - _chest.global_position).cross(blow) * 5.0
	spin.y += blow.length() * (1.5 if nerves.seed_f > 0.5 else -1.5)
	_chest.angular_velocity += spin.limit_length(3.5)


## Gives each joint its muscle.
func _wire() -> void:
	for i in _rag.joints.size():
		var nm: String = SkinnedRagdoll.PARTS[i + 1][0]
		var rid := _rag.joints[i]
		_joints[nm] = rid
		if nm.ends_with("ForeArm") or (nm.ends_with("Leg") and not nm.ends_with("UpLeg")):
			# (which axis it bends about, and which way: whichever it was given room on)
			for axis: Vector3.Axis in [Vector3.AXIS_X, Vector3.AXIS_Y]:
				var low := PhysicsServer3D.generic_6dof_joint_get_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT)
				var high := PhysicsServer3D.generic_6dof_joint_get_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT)
				if high - low > 1.0:
					_hinge[nm] = [axis, 1.0 if high > -low else -1.0]
		for axis: Vector3.Axis in SkinnedRagdoll.AXES:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_SPRING, true)
	_hold(1.0)


## How firmly the joints are held, all of them together.
func _hold(firm: float) -> void:
	if absf(firm - _held) < 0.04 and not (firm == 0.0 and _held != 0.0):
		return
	_held = firm
	for nm: String in _joints:
		var grip: Array = GRIP[nm]
		var stiff := float(grip[0]) * firm
		if phase != STAGGER and nm.contains("Leg"):
			stiff *= 0.45 if phase == FALL else 0.8
		var damp := maxf(float(grip[1]) * sqrt(firm), LIMP * float(grip[1]) * 0.12)
		for axis: Vector3.Axis in SkinnedRagdoll.AXES:
			PhysicsServer3D.generic_6dof_joint_set_param(_joints[nm], axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_SPRING_STIFFNESS, stiff)
			PhysicsServer3D.generic_6dof_joint_set_param(_joints[nm], axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_SPRING_DAMPING, damp)


## Pulls a part towards `turn` from its parent, both as they stand in the bind
## pose, in his own axes (x his right, y up, z behind him).
func _aim(nm: String, turn: Basis) -> void:
	var e := turn.get_euler(EULER_ORDER_ZYX)
	for axis: Vector3.Axis in SkinnedRagdoll.AXES:
		PhysicsServer3D.generic_6dof_joint_set_param(_joints[nm], axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_SPRING_EQUILIBRIUM_POINT, -e[axis])


## Bends a knee or an elbow by so much.
func _bend(nm: String, angle: float) -> void:
	var hinge: Array = _hinge[nm]
	PhysicsServer3D.generic_6dof_joint_set_param(_joints[nm], hinge[0], PhysicsServer3D.G6DOF_JOINT_ANGULAR_SPRING_EQUILIBRIUM_POINT, angle * float(hinge[1]))


## An arm: `forward` and `out` from hanging at his side.
func _aim_arm(side: int, forward: float, out: float, elbow: float) -> void:
	var sgn := 1.0 if side == 0 else -1.0
	_aim(SIDES[side] + "Arm", Basis(Vector3.RIGHT, forward) * Basis(Vector3.BACK, sgn * (PI * 0.5 - out)))
	_bend(SIDES[side] + "ForeArm", elbow)


func _push(body: RigidBody3D, force: Vector3) -> void:
	body.constant_force += force
	if not body in _forced:
		_forced.append(body)


func _twist(body: RigidBody3D, torque: Vector3) -> void:
	body.constant_torque += torque
	if not body in _forced:
		_forced.append(body)


## One physics step. What his muscles are doing holds from one look to the next.
func step(dt: float) -> void:
	if done:
		return
	nerves.age += dt
	_wait -= dt
	if _wait > 0.0:
		return
	var every := 1.0 / 60.0 if phase != GROUND or nerves.age < _down_at + 1.0 else 1.0 / 15.0
	_wait = every - dt * 0.5
	for body in _forced:
		body.constant_force = Vector3.ZERO
		body.constant_torque = Vector3.ZERO
	_forced.clear()
	var awake := nerves.awake()
	if awake <= 0.01:
		# gone: nothing holds him but his own stiffness
		_hold(0.0)
		done = true
		return
	_hold(nerves.tone())
	match phase:
		STAGGER: _stagger(every)
		FALL: _falling()
		GROUND: _on_the_ground()
	_clutch()


# --- on his feet ----------------------------------------------------------------------

func _stagger(dt: float) -> void:
	var at := _hips.global_position
	var floor_y := _floor(at)
	var h := at.y - floor_y
	var upright := _hips.global_basis * (_rag.actor.target_rest[int(_rag.actor.bones["Hips"])].basis.inverse() * Vector3.UP)
	var legs := [nerves.leg(0), nerves.leg(1)]
	if h < _height * 0.66 or upright.y < 0.5 or float(legs[0]) + float(legs[1]) < 0.3:
		_fall()
		return
	# where his weight is, and where it'll be by the time it could be stopped
	var weight := (at * 0.45 + _chest.global_position * 0.55)
	var v := _hips.linear_velocity * 0.45 + _chest.linear_velocity * 0.55
	var ahead := weight + v * sqrt(maxf(h, 0.3) / GRAVITY)
	_step(dt, ahead, v, legs)
	var carried := 0.0
	var support := Vector3.ZERO
	for side in 2:
		var share := float(legs[side]) * (0.3 if float(_swing[side]) >= 0.0 else 1.0)
		carried += share
		support += _feet[side].global_position * share
	support /= maxf(carried, 0.01)
	carried = minf(carried / 1.25, 1.0)
	# His legs push him up, along the line from his feet through his weight: so
	# leaning tips him further, as it does anyone, until a foot gets under it.
	var sag := 0.05 + nerves.startle() * 0.1 + (1.0 - carried) * 0.18
	var lift := clampf(_mass * GRAVITY + 2600.0 * (_height - sag - h) - 320.0 * _hips.linear_velocity.y, 0.0, _mass * GRAVITY * 1.7) * carried
	var tip := Defs.flat(weight - support) / maxf(h, 0.4)
	var push := Vector3.UP * lift + tip.limit_length(0.6) * lift * 0.75 - Defs.flat(v) * 45.0 * carried
	var strayed := Defs.flat(at - _began)
	if strayed.length() > LEASH:
		push -= strayed.normalized() * (strayed.length() - LEASH) * 500.0
	_push(_hips, push * 0.55)
	_push(_chest, push * 0.45)
	for side in 2:
		if float(_swing[side]) < 0.0:
			_push(_feet[side], Vector3.DOWN * lift * 0.4 * float(legs[side]))
	# he folds over a wound in the body, and leans off a leg that won't hold him
	var bow := 0.16 + nerves.startle() * 0.3
	var will := nerves.will()
	match nerves.part:
		NervousSystem.Part.BELLY: bow += 0.65 * will
		NervousSystem.Part.CHEST: bow += 0.3 * will
		NervousSystem.Part.LEFT_LEG, NervousSystem.Part.RIGHT_LEG: bow += 0.35 * will
	if _backwards != Vector3.ZERO:
		bow = lerpf(bow, -0.35, smoothstep(nerves.stands_for * 0.5, nerves.stands_for, nerves.age))
	var facing := Defs.flat(_hips.global_basis * (_rag.actor.target_rest[int(_rag.actor.bones["Hips"])].basis.inverse() * Vector3.FORWARD)).normalized()
	var lean := (Vector3.UP + facing * bow * 0.45 - Defs.flat(v) * 0.08).normalized()
	_twist(_hips, (upright.cross(lean) * 420.0 - _hips.angular_velocity * 34.0) * carried)
	_aim("Spine2", Basis(Vector3.RIGHT, -bow * 0.6))
	_aim("Head", Basis(Vector3.RIGHT, -0.25 - nerves.startle() * 0.35 - will * 0.15))
	for side in 2:
		_leg_pose(side)
		_arm_pose(side, v)


## Steps to where his weight is going, one foot at a time: the one left behind.
func _step(dt: float, ahead: Vector3, v: Vector3, legs: Array) -> void:
	var swinging := false
	for side in 2:
		var foot := _feet[side]
		if float(_swing[side]) < 0.0:
			# planted: it stays where it came down
			var slip := Defs.flat(_planted[side] - foot.global_position)
			if slip.length() > 0.3:
				_planted[side] = foot.global_position
			elif float(legs[side]) > 0.25:
				foot.linear_velocity = slip / 0.05 + Vector3.UP * (_floor(foot.global_position) + _sole - foot.global_position.y) / 0.08
				foot.angular_velocity *= 0.5
			continue
		swinging = true
		_swing[side] = float(_swing[side]) + dt / SWING
		var t := minf(float(_swing[side]), 1.0)
		# (he can think again about where, until it's nearly down)
		if t < 0.6:
			_to[side] = _foothold(side, ahead, v)
		var goal := _from[side].lerp(_to[side], smoothstep(0.0, 1.0, minf(t + dt / SWING, 1.0)))
		goal.y += sin(t * PI) * 0.13
		foot.linear_velocity = ((goal - foot.global_position) / dt * 0.6).limit_length(7.0)
		foot.angular_velocity *= 0.5
		if t >= 1.0:
			_swing[side] = -1.0
			_planted[side] = _to[side]
	if swinging:
		return
	var middle := (_planted[0] + _planted[1]) * 0.5
	var off := Defs.flat(ahead - middle)
	if off.length() < UNSTEADY:
		return
	var side := 0 if off.dot(Defs.flat(_planted[0] - _planted[1])) < 0.0 else 1
	if float(legs[side]) < 0.25:
		side = 1 - side
		if float(legs[1 - side]) < 0.25 and float(legs[side]) < 0.6:
			return  # (no good leg to step with, or none to stand on)
	_swing[side] = 0.0
	_from[side] = _feet[side].global_position
	_to[side] = _foothold(side, ahead, v)
	steps += 1


func _foothold(side: int, ahead: Vector3, v: Vector3) -> Vector3:
	var rest := _rag.actor.target_rest[int(_rag.actor.bones["Hips"])].basis.inverse()
	var right := Defs.flat(_hips.global_basis * (rest * Vector3.RIGHT)).normalized()
	var goal := ahead + Defs.flat(v) * 0.1 + right * (-0.17 if side == 0 else 0.17)
	var stride := Defs.flat(goal - _from[side])
	goal = _from[side] + stride.limit_length(STRIDE)
	goal.y = _floor(goal) + _sole
	return goal


## The knee bent as far as it is from hip to foot (so his leg doesn't fight the
## foot it's carrying), the thigh no more than steadied.
func _leg_pose(side: int) -> void:
	var span := clampf(_thighs[side].global_position.distance_to(_feet[side].global_position), 0.25, _reach - 0.01)
	var inside := acos(clampf((_thigh_len * _thigh_len + _shin_len * _shin_len - span * span) / (2.0 * _thigh_len * _shin_len), -1.0, 1.0))
	var knee := PI - inside
	_bend(SIDES[side] + "Leg", knee)
	_aim(SIDES[side] + "UpLeg", Basis(Vector3.RIGHT, knee * 0.5))
	_aim(SIDES[side] + "Foot", Basis(Vector3.RIGHT, knee * 0.4))


## An arm with nothing better to do goes out for balance, the faster he's going
## over the wider.
func _arm_pose(side: int, v: Vector3) -> void:
	if nerves.arm_hit(side):
		_aim_arm(side, 0.1, 0.05, 0.3)
		return
	var flail := clampf(Defs.flat(v).length() / 2.2 - 0.15, 0.0, 1.0) * nerves.will()
	_aim_arm(side, 0.45 - flail * 0.2, 0.15 + flail * 1.0, lerpf(1.1, 0.5, flail))


# --- going down -----------------------------------------------------------------------

func _fall() -> void:
	if phase != STAGGER:
		return
	phase = FALL
	_fell_at = nerves.age
	_held = -1.0


func _falling() -> void:
	var at := _hips.global_position
	var h := at.y - _floor(at)
	var v := _chest.linear_velocity
	var over := Defs.flat(_chest.global_position - at) + Defs.flat(v) * 0.25
	var into := over.normalized() if over.length() > 0.05 else -_rag.actor.global_basis.z
	var rest := _rag.actor.target_rest[int(_rag.actor.bones["Spine2"])].basis.inverse()
	var chest_front := _chest.global_basis * (rest * Vector3.FORWARD)
	var forwards := into.dot(Defs.flat(chest_front).normalized())
	var will := nerves.will()
	# his knees fold under him; he tucks his chin going back, and lifts his face going forward
	var legs := maxf(nerves.leg(0), nerves.leg(1))
	for side in 2:
		_bend(SIDES[side] + "Leg", lerpf(1.3, 0.6, legs))
		_aim(SIDES[side] + "UpLeg", Basis(Vector3.RIGHT, 0.75))
		_aim(SIDES[side] + "Foot", Basis.IDENTITY)
	if _backwards != Vector3.ZERO and h > 0.4:
		_push(_chest, _backwards * 170.0)
	_aim("Spine2", Basis(Vector3.RIGHT, -0.3 if _backwards == Vector3.ZERO else 0.0))
	_aim("Head", Basis(Vector3.RIGHT, 0.35 if forwards > 0.3 else -0.5))
	# a hand goes out to meet the ground
	var chest := _chest.global_position
	var side_way := Vector3.UP.cross(into)
	for side in 2:
		if nerves.arm_hit(side) or (side == _clutching() and nerves.part in [NervousSystem.Part.BELLY, NervousSystem.Part.CHEST]):
			continue
		_aim_arm(side, 1.2 if forwards > -0.2 else -0.5, 0.45, 0.5)
		var right := (_chest.global_basis * (rest * Vector3.RIGHT)).dot(side_way)
		var out := side_way * signf(right if absf(right) > 0.05 else 1.0) * (0.24 if side == 1 else -0.24)
		var meet := chest + into * 0.42 + out
		meet.y = _floor(meet) + 0.05
		_draw_hand(side, meet, Vector3.ZERO, 260.0, 130.0 * will, null)
	# his legs go last, and take a little of the weight all the way down
	if legs > 0.0 and h > 0.35:
		_push(_hips, Vector3.UP * _mass * GRAVITY * 0.45 * legs)
	_still = _still + 1.0 / 60.0 if h < 0.34 and _chest.global_position.y - _floor(chest) < 0.5 else 0.0
	if _still > 0.12 or nerves.age > _fell_at + 3.0:
		phase = GROUND
		_down_at = nerves.age
		_held = -1.0


# --- on the ground --------------------------------------------------------------------

## Curled round the wound, a knee working, his back arching as it comes in waves.
func _on_the_ground() -> void:
	var t := nerves.age + nerves.seed_f * 20.0
	var settled := smoothstep(0.0, 1.2, nerves.age - _down_at)
	var wave := sin(t * 2.1) * 0.5 + sin(t * 3.7 + 1.3) * 0.3
	var curl := lerpf(0.5, 1.0, nerves.seed_f) * settled
	# He won't stay on his face: he heaves himself over on to his side, or his
	# back if that's how he fell, and rocks there.
	var rest := _rag.actor.target_rest[int(_rag.actor.bones["Spine2"])].basis.inverse()
	var along := (_chest.global_position - _hips.global_position).normalized()
	var front := _chest.global_basis * (rest * Vector3.FORWARD)
	var awake := nerves.awake()
	if absf(along.y) < 0.6:
		var level := along.cross(Vector3.UP).normalized() * (1.0 if nerves.seed_f > 0.5 else -1.0)
		if front.y > 0.25 and nerves.age < _down_at + 1.0 or _backwards != Vector3.ZERO:
			level = Vector3.UP
		elif front.y > -0.2:
			level = Vector3.UP * 0.25 + front.slide(Vector3.UP).normalized()
		level = (level + Vector3.UP * wave * 0.3).normalized()
		var turn := front.slide(along).normalized().signed_angle_to(level.slide(along).normalized(), along)
		var roll := clampf(turn * 90.0, -75.0, 75.0) * awake * settled - _chest.angular_velocity.dot(along) * 9.0
		_twist(_chest, along * roll * 0.6)
		_twist(_hips, along * roll * 0.4)
	_aim("Spine2", Basis(Vector3.RIGHT, -0.1 - 0.25 * curl + wave * 0.12) * Basis(Vector3.UP, wave * 0.1))
	_aim("Head", Basis(Vector3.RIGHT, -0.15 + wave * 0.25) * Basis(Vector3.UP, sin(t * 1.3) * 0.45))
	for side in 2:
		var hurt := nerves.part == (NervousSystem.Part.LEFT_LEG if side == 0 else NervousSystem.Part.RIGHT_LEG)
		var push := maxf(0.0, sin(t * 1.7 + side * 2.4)) * 0.55
		var bent := (curl + push) * (1.25 if hurt else 1.0)
		_aim(SIDES[side] + "UpLeg", Basis(Vector3.RIGHT, bent * 0.95))
		_bend(SIDES[side] + "Leg", 0.15 + bent * 1.25)
		_aim(SIDES[side] + "Foot", Basis(Vector3.RIGHT, -0.3 * push))
		if side != _clutching():
			_aim_arm(side, 0.2 + wave * 0.2, 0.3, 0.9 + wave * 0.3)


# --- his hands ------------------------------------------------------------------------

## The hand that goes to the wound (0 the left): the support hand, unless that's
## the arm that was hit.
func _clutching() -> int:
	return 1 if nerves.part == NervousSystem.Part.LEFT_ARM else 0


func _clutch() -> void:
	if nerves.part == NervousSystem.Part.HEAD:
		return
	var side := _clutching()
	var will := nerves.will(0.06)
	if will <= 0.0:
		return
	_draw_hand(side, _wound_body.global_transform * _wound, _wound_body.linear_velocity, 340.0, 110.0 * will, _wound_body)
	# both, on a belly wound, once he has let go of his rifle
	if nerves.part == NervousSystem.Part.BELLY and not _rag.holding_weapon() and phase != FALL:
		_draw_hand(1, _wound_body.global_transform * (_wound + Vector3(0.0, 0.05, 0.0)), _wound_body.linear_velocity, 260.0, 80.0 * nerves.will(0.3), _wound_body)


## Pulls a palm towards `goal`, pulling back on what it's going to (`on`).
func _draw_hand(side: int, goal: Vector3, goal_v: Vector3, pull: float, most: float, on: RigidBody3D) -> void:
	var arm := _fore[side]
	var offset := arm.global_basis * _hand[side]
	var palm := arm.global_position + offset
	var v := arm.linear_velocity + arm.angular_velocity.cross(offset)
	var force := ((goal - palm) * pull - (v - goal_v) * 14.0).limit_length(most)
	_push(arm, force)
	_twist(arm, offset.cross(force))
	if on != null:
		_push(on, -force * 0.8)
