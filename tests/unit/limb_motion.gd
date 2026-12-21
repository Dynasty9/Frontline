extends UnitTest
## How fast a man's limbs were moving as he died (SkinnedRifleman.limb_velocity
## and limb_spin), which his ragdoll carries on with. It is worked out from his
## last two poses when it's asked for, and must come to what working it out at
## every pose came to.

const DT := 1.0 / 30.0

var _man: SkinnedRifleman
# the sums made at every pose, by hand: what each part's motion should be
var _poses := {}
var _speeds := {}
var _spins := {}


func before_each() -> void:
	_man = SkinnedRifleman.new()
	_man.model_asset = MocapCharacter.Assets.SWAT
	add_child(_man)
	check(_man.build(), "the rifleman builds")
	_poses.clear()
	_speeds.clear()
	_spins.clear()


func _sample(nm: String, pose: Transform3D, dt: float) -> void:
	pose.origin -= _man.global_position
	pose.basis = pose.basis.orthonormalized()
	if _poses.has(nm):
		var last: Transform3D = _poses[nm]
		_speeds[nm] = ((pose.origin - last.origin) / dt).limit_length(8.0)
		var turn := (pose.basis * last.basis.transposed()).get_rotation_quaternion()
		_spins[nm] = (turn.get_axis() * wrapf(turn.get_angle(), -PI, PI) / dt).limit_length(12.0)
	_poses[nm] = pose


func _sample_all(dt: float) -> void:
	for part: Array in SkinnedRagdoll.PARTS:
		_sample(part[0], _man.skeleton.global_transform * _man.skeleton.get_bone_global_pose(int(_man.bones[part[0]])), dt)
	_sample("weapon", _man.weapon.global_transform, dt)
	if _man.magazine.mesh != null and _man.magazine.mesh.visible:
		_sample("magazine", _man.magazine.mesh.global_transform, dt)
	else:
		for kept: Dictionary in [_poses, _speeds, _spins]:
			kept.erase("magazine")


## `magazine`: whether his magazine shows (as he's posed: as the pose left it).
func _step(i: int, dt: float, magazine: Variant = null) -> void:
	_man.position += Vector3(0.05, 0.0, 0.11)
	_man.rotation.y = sin(i * 0.4)
	_man.pose(dt, 2.4)
	if magazine != null:
		_man.magazine.mesh.visible = magazine
	_man.capture_motion(dt)
	_sample_all(dt)


func _same(what: String) -> void:
	var speeds := _man.limb_velocity
	var spins := _man.limb_spin
	eq(speeds.size(), _speeds.size(), what + ": the parts whose speed is known")
	eq(spins.size(), _spins.size(), what + ": the parts whose spin is known")
	for nm: String in _speeds:
		near(speeds[nm], _speeds[nm], 0.0001, "%s: %s's speed" % [what, nm])
		near(spins[nm], _spins[nm], 0.0001, "%s: %s's spin" % [what, nm])


func test_the_same_however_seldom_it_is_asked_for() -> void:
	_man.position = Vector3(812.0, 40.0, -655.0)
	for i in 40:
		_step(i, DT if i % 3 else DT * 0.5)
		if i in [0, 1, 2, 9, 10, 25, 39]:
			_same("pose %d" % i)
			_same("pose %d, asked again" % i)


func test_a_magazine_seen_again_starts_afresh() -> void:
	check(_man.magazine.mesh != null, "he has a magazine")
	for i in 12:
		var shows := i < 3 or i in [5, 8, 9, 10, 11]
		_step(i, DT, shows)
		if i in [2, 3, 5, 8, 9, 11]:
			eq(_speeds.has("magazine"), i in [2, 9, 11], "pose %d: its speed is known once it has shown twice running" % i)
			_same("pose %d" % i)


func test_a_long_gap_or_a_reset_forgets_it() -> void:
	for gap: float in [0.0, 0.5]:
		_step(0, DT)
		_step(1, DT)
		_man.capture_motion(gap)
		check(_man.limb_velocity.is_empty() and _man.limb_spin.is_empty() and _man.motion_poses.is_empty(), "nothing kept over a gap of %.1f s" % gap)
		_poses.clear()
		_speeds.clear()
		_spins.clear()
		_step(2, DT)
		_same("the first pose after it")
		_step(3, DT)
		_same("the second")
	_man.reset_motion()
	check(_man.limb_velocity.is_empty() and _man.limb_spin.is_empty() and _man.motion_poses.is_empty(), "nothing kept when he's reset")


func test_his_ragdoll_carries_it_on() -> void:
	for i in 10:
		_step(i, DT)
	_man.kill(Vector3.ZERO, 2)
	for part: Array in SkinnedRagdoll.PARTS:
		var body: RigidBody3D = _man.ragdoll.bodies[part[0]]
		near(body.angular_velocity, _spins[part[0]], 0.0001, "%s spins on" % part[0])
	check((_spins["LeftForeArm"] as Vector3).length() > 0.1, "his arm was moving")
