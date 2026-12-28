extends UnitTest
## A man close up is posed in native code (ManPose) and his skeleton given the
## result: it must hold what the captured clips hold, bend a limb as
## SkinnedRifleman does in script, and leave his boots on the ground and his
## hands on his rifle.

const RifleDriver := preload("res://scripts/game/soldiers/rifle_animation_controller.gd")
const STEP := 1.0 / 30.0
const SLOPE := 0.12

var _world: World
var _man: SkinnedRifleman
var _driver: RifleDriver


func before_each() -> void:
	super()
	_world = World.new()
	var model := SoldierModel.new()
	model.host_world = _world
	add_child(model)
	model.build("rifleman", 0, 7)
	_man = model.skinned
	_driver = model.rifle_driver
	if _driver == null:
		return
	_man.ground_height = func(at: Vector3) -> float: return SLOPE * at.x
	_man.ground_normal = func(_at: Vector3) -> Vector3: return Vector3(-SLOPE, 1, 0).normalized()


func after_each() -> void:
	_world.free()


## The most any joint is from where the clip's own player puts it.
func _off_the_clip(clip: String, seconds: float) -> float:
	_driver._play(clip, seconds)
	_driver._give_pose()
	var posed: Array[Vector3] = []
	for i in _man.skeleton.get_bone_count():
		posed.append(_man.world_pose(i).origin)
	_man.play_native(clip)
	_man.native_player.seek(seconds, true)
	var off := 0.0
	for i in posed.size():
		off = maxf(off, posed[i].distance_to(_man.world_pose(i).origin))
	return off


func test_a_pose_is_the_captured_clips() -> void:
	if _driver == null:
		return  # (no animated character here)
	for clip: String in [RifleDriver.PACK + "walking", RifleDriver.PACK + "rifle_run", RifleDriver.PRONE_PACK + "Prone_Forward", RifleDriver.PRONE_PACK + "Prone_Reloading"]:
		var length := _man.native_clips.get_animation(clip).length
		var off := 0.0
		for k in 23:
			off = maxf(off, _off_the_clip(clip, length * k / 23.0))
		check(off < 0.006, "%s: a joint %.4f m from the clip's" % [clip, off])


func test_a_limb_bends_as_it_does_in_script() -> void:
	if _driver == null:
		return
	var pose := _driver._pose
	for k in 40:
		var clip := RifleDriver.PACK + "walking"
		var goal := _man.joint("LeftHand").origin + Vector3(sin(k * 1.3), cos(k * 0.7), sin(k * 2.1)) * 0.3
		var pole := Vector3(-1, -0.5, 0.2)
		_driver._play(clip, k * STEP)
		pose.reach(0, goal, pole)
		_driver._give_pose()
		var native: Array[Transform3D] = [_man.joint("LeftArm"), _man.joint("LeftForeArm"), _man.joint("LeftHandMiddle1")]
		_driver._play(clip, k * STEP)
		_driver._give_pose()
		_man.solve_limb("LeftArm", "LeftForeArm", "LeftHand", goal, pole)
		var script: Array[Transform3D] = [_man.joint("LeftArm"), _man.joint("LeftForeArm"), _man.joint("LeftHandMiddle1")]
		for i in 3:
			check(native[i].origin.distance_to(script[i].origin) < 0.0005, "reach %d, joint %d: %.5f m apart" % [k, i, native[i].origin.distance_to(script[i].origin)])


## Walks a while, then looks at each frame of what follows.
func _follow(speed: float, crouching: bool, seen: Callable) -> void:
	for step in 90:
		_man.position += Vector3(0, 0, -speed) * STEP
		_driver.advance(STEP, Vector3(0, 0, -speed), crouching, true)
		if step >= 30:
			seen.call()


func test_his_hands_stay_on_his_rifle() -> void:
	if _driver == null:
		return
	for crouching: bool in [false, true]:
		for speed: float in [0.0, 1.4, 4.0]:
			var off := [0.0, 0.0]
			_follow(speed, crouching, func() -> void:
				var gun := _man.weapon.global_transform
				var hand := _man.joint("LeftHand").origin
				var palm := hand.lerp(_man.joint("LeftHandMiddle1").origin, 0.65)
				off[0] = maxf(off[0], palm.distance_to(gun * RifleDriver.SUPPORT_AT))
				off[1] = maxf(off[1], (_man.joint("RightHand") * _driver.socket).origin.distance_to(gun.origin)))
			check(off[0] < 0.01 and off[1] < 0.001, "at %.1f m/s, crouched %s: left palm %.4f m off, right %.4f" % [speed, crouching, off[0], off[1]])


func test_his_boots_stand_still_on_a_slope() -> void:
	if _driver == null:
		return
	for crouching: bool in [false, true]:
		for foot: String in ["LeftFoot", "RightFoot"]:
			var sole: float = _man.target_rest[int(_man.bones[foot])].origin.y
			var stood: Array[Vector3] = []
			var off := [0.0, 0.0]
			_follow(0.0, crouching, func() -> void:
				var at := _man.joint(foot).origin
				if stood.is_empty():
					stood.append(at)
				off[0] = maxf(off[0], Vector2(at.x - stood[0].x, at.z - stood[0].z).length())
				off[1] = maxf(off[1], SLOPE * at.x + sole - at.y))
			check(off[0] < 0.02, "%s, crouched %s: slid %.4f m" % [foot, crouching, off[0]])
			check(off[1] < 0.01, "%s, crouched %s: %.4f m into the ground" % [foot, crouching, off[1]])
