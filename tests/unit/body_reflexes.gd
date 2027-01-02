extends UnitTest
## A man going down under his own nerves, in the real physics: he keeps his feet
## a moment, holds the wound, ends on the ground, and can be picked up from there.

var _man: SkinnedRifleman
var _hz := 0


func before_each() -> void:
	_hz = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 120
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	_man = SkinnedRifleman.new()
	_man.model_asset = MocapCharacter.Assets.SWAT
	add_child(_man)
	check(_man.build(), "the rifleman builds")
	_man.pose(0.1, 0.0, "idle")


func after_each() -> void:
	Engine.physics_ticks_per_second = _hz


func _shoot(part: NervousSystem.Part, mortal: bool) -> void:
	var nerves := NervousSystem.new(part, mortal, 4)
	if mortal:
		_man.kill(Vector3(0, 0, 0.8), 0, nerves)
	else:
		_man.fall_wounded(Vector3(0, 0, 0.8), nerves)


func _wait(seconds: float) -> void:
	var until := _man.ragdoll.elapsed + seconds
	while is_instance_valid(_man.ragdoll) and _man.ragdoll.elapsed < until:
		await get_tree().physics_frame


func _hips() -> float:
	return (_man.ragdoll.bodies["Hips"] as RigidBody3D).global_position.y


func test_wounded_he_staggers_then_goes_down_holding_it() -> void:
	_shoot(NervousSystem.Part.BELLY, false)
	var stood := _hips()
	await _wait(0.5)
	check(_hips() > stood * 0.85, "half a second on he's still on his feet (%.2f m)" % _hips())
	check(_man.ragdoll.reflexes.steps > 0, "and has stepped to stay there")
	check(_man.ragdoll.holding_weapon(), "his rifle still in his hand")
	await _wait(4.0)
	check(_hips() < 0.45, "then he's down (%.2f m)" % _hips())
	check(not _man.ragdoll.holding_weapon(), "and has let the rifle go")
	check(_man.ragdoll.driven(), "but not still: he's alive")
	var r := _man.ragdoll.reflexes
	var wound := r._wound_body.global_transform * r._wound
	var palm := r._fore[0].global_transform * r._hand[0]
	check(palm.distance_to(wound) < 0.3, "his hand on the wound (%.2f m off)" % palm.distance_to(wound))
	for body: RigidBody3D in _man.ragdoll.bodies.values():
		check(body.global_position.is_finite() and body.linear_velocity.length() < 6.0, "no part of him is flung about")


func test_picked_up_he_is_posed_again() -> void:
	_shoot(NervousSystem.Part.RIGHT_LEG, false)
	await _wait(0.4)
	_man.rise()
	check(not _man.dead and not _man.fallen, "he's his own again")
	eq(_man.weapon.get_parent(), _man, "his rifle with him")
	_man.pose(1.0 / 60.0, 0.0, "idle")
	check(_man._transition_time < _man._transition_duration, "and he's eased out of the heap, not snapped")


func test_killed_his_nerves_go_and_only_weight_is_left() -> void:
	_shoot(NervousSystem.Part.HEAD, true)
	await _wait(0.3)
	check(not _man.ragdoll.driven(), "a head shot leaves nothing to drive")
	check(_hips() < 0.85, "he's dropping already (%.2f m)" % _hips())


## Most men die at the end of a game tick, just as the physics is about to step.
func test_shot_as_the_tick_ends_he_starts_from_how_he_stood() -> void:
	_man.position = Vector3(3, 0, 5)
	_man.reset_motion()
	_man.pose(0.1, 0.0, "idle")
	var stood := {}
	for part: Array in SkinnedRagdoll.PARTS:
		stood[part[0]] = _man.joint(part[0]).origin
	await get_tree().create_timer(0.05, true, true).timeout
	_shoot.call_deferred(NervousSystem.Part.CHEST, true)
	for i in 4:
		await get_tree().physics_frame
	for nm: String in stood:
		var moved := (_man.ragdoll.bodies[nm] as RigidBody3D).global_position.distance_to(stood[nm])
		check(moved < 0.2, "%s is where it was (%.2f m off)" % [nm, moved])
