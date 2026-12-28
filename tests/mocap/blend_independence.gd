extends "res://tests/mocap/skinned_demo.gd"

const MIXAMO_CLIPS_PATH := "res://scripts/game/soldiers/mixamo_clips.gd"
const RIFLE_ANIMATION_CONTROLLER_PATH := "res://scripts/game/soldiers/rifle_animation_controller.gd"

func _ready() -> void:
	super._ready()
	load(MIXAMO_CLIPS_PATH).install(soldier, true)
	var first = load(RIFLE_ANIMATION_CONTROLLER_PATH).new()
	first.setup(soldier)
	var other := SkinnedRifleman.new()
	add_child(other)
	assert(other.build())
	other.position.x = 4.0
	load(MIXAMO_CLIPS_PATH).install(other, true)
	var second_ctl = load(RIFLE_ANIMATION_CONTROLLER_PATH).new()
	second_ctl.setup(other)
	assert(first._clip(first.PACK + "walking") == second_ctl._clip(second_ctl.PACK + "walking"), "Men wearing one model share its clip tables")
	for velocity in [Vector3(0,0,-2.4), Vector3(0,0,2.4), Vector3(-1.4,0,-1.4), Vector3(1.4,0,1.4)]:
		for frame in 60:
			first.advance(1.0 / 60.0, velocity, false, true)
			var poses: Array[Transform3D] = []
			for bone in soldier.skeleton.get_bone_count(): poses.append(soldier.skeleton.get_bone_pose(bone))
			var weights: PackedFloat64Array = first.blend_weights.duplicate()
			second_ctl.advance(1.0 / 30.0, -velocity, true, true)
			assert(first.blend_weights == weights)
			for bone in poses.size():
				assert(soldier.skeleton.get_bone_pose(bone).is_equal_approx(poses[bone]), "Shared clip tables changed another actor")
	first.reset()
	first.advance(1.0 / 60.0, Vector3.ZERO, false, true)
	assert(first.state == "Idle")
	print("BLEND INDEPENDENCE PASS shared tables, separate phases/weights/poses and return to idle")
	get_tree().quit()

func _physics_process(_dt: float) -> void: pass
