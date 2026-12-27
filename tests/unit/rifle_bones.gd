extends UnitTest
## The bones a man's rifle pose reaches for every frame (RifleDriver) are
## looked up by name once, when he's built, and kept by number: each must be
## the bone of that name, or his feet, hands and hips would be posed on the
## wrong joints.

const RifleDriver := preload("res://scripts/game/soldiers/rifle_animation_controller.gd")

var _world: World


func before_each() -> void:
	_world = World.new()


func after_each() -> void:
	_world.free()


func test_each_bone_kept_by_number_is_the_one_named() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return  # (no animated character here)
	var m := SoldierModel.new()
	m.host_world = _world
	add_child(m)
	m.build("rifleman", 0, 38)
	var driver: RifleDriver = m.rifle_driver
	check(driver != null, "the rifleman has his rifle driver")
	if driver == null:
		return
	var bones: Dictionary = m.skinned.bones
	eq(driver._hips, bones["Hips"], "the hips")
	eq(driver._spine, bones["Spine"], "the spine")
	eq(driver._finger, bones["LeftHandMiddle1"], "the support hand's finger")
	for side in 2:
		var prefix := "Left" if side == 0 else "Right"
		eq(driver._upleg[side], bones[prefix + "UpLeg"], prefix + " thigh")
		eq(driver._leg[side], bones[prefix + "Leg"], prefix + " shin")
		eq(driver._foot[side], bones[prefix + "Foot"], prefix + " foot")
		eq(driver._toe[side], bones[prefix + "ToeBase"], prefix + " toe")
		eq(driver._arm[side], bones[prefix + "Arm"], prefix + " upper arm")
		eq(driver._forearm[side], bones[prefix + "ForeArm"], prefix + " forearm")
		eq(driver._hand[side], bones[prefix + "Hand"], prefix + " hand")
		eq(driver._sole[side], m.skinned.target_rest[bones[prefix + "Foot"]].origin.y, prefix + " sole's height")
		eq(driver._toe_rest[side], m.skinned.target_rest[bones[prefix + "ToeBase"]].origin.y, prefix + " toe's height")
