extends UnitTest
## A soldier's skeletons are worked out when he is posed, not every frame
## (MocapCharacter.still_unless_posed): hundreds of them stand idle or hidden
## in a battle. Posed, the body and all that hangs on it still follow.

var man: SkinnedRifleman
var updates := 0


func before_each() -> void:
	super()
	updates = 0
	man = SkinnedRifleman.new()
	man.model_asset = MocapCharacter.Assets.SWAT
	add_child(man)


func after_each() -> void:
	man.free()
	super()


func _count() -> void:
	updates += 1


func test_an_idle_skeleton_is_left_alone() -> void:
	if not man.build():
		check(false, "the soldier builds")
		return
	await get_tree().process_frame
	await get_tree().process_frame
	for skel: Skeleton3D in [man.skeleton, man.source.skeleton]:
		check(not skel.is_processing_internal(), "nothing runs each frame for a skeleton nobody poses")
	man.skeleton.skeleton_updated.connect(_count)
	for i in 5:
		await get_tree().process_frame
	check(updates == 0, "five idle frames work nothing out (%d updates)" % updates)


func test_a_posed_skeleton_still_moves_what_hangs_on_it() -> void:
	if not man.build():
		check(false, "the soldier builds")
		return
	var hand := int(man.bones["RightHand"])
	var held := BoneAttachment3D.new()
	man.skeleton.add_child(held)
	held.bone_idx = hand
	await get_tree().process_frame
	await get_tree().process_frame
	man.skeleton.skeleton_updated.connect(_count)
	var before := held.global_position
	var arm := int(man.bones["RightArm"])
	man.skeleton.set_bone_pose_rotation(arm, man.skeleton.get_bone_pose_rotation(arm) * Quaternion(Vector3.RIGHT, 0.8))
	await get_tree().process_frame
	await get_tree().process_frame
	var at := man.skeleton.global_transform * man.skeleton.get_bone_global_pose(hand).origin
	check(updates >= 1, "a moved bone works the body out")
	check(held.global_position.distance_to(before) > 0.05, "what he holds moved with his arm")
	check(held.global_position.distance_to(at) < 0.001, "and is where his hand is")
