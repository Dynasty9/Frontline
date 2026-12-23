class_name MocapCharacter
extends Node3D
## Source-rig adapter for Mixamo SWAT and the legacy mannequin evaluator.
## Shared local clips never affect the authoritative simulation.

const Assets := preload("res://scripts/autoload/infantry_assets.gd")
const BASE := Assets.BASE
const MIXAMO_BASE := Assets.MIXAMO_BASE
const CLIPS := Assets.CLIPS
const MIXAMO_CLIPS := Assets.MIXAMO_CLIPS
static var shared_libraries := {}

var skeleton: Skeleton3D
var player: AnimationPlayer
var tree: AnimationTree
var character: Node3D
var weapon: Node3D
var hand := -1
var bone_map := {}
var rest_global := {}
var _clip := ""
var weapon_socket := Transform3D.IDENTITY
## Whether its own character is ever drawn. The animated soldiers only read
## its skeleton (SkinnedRifleman wears a character of his own), so theirs
## comes without its meshes: each one was skinned to the skeleton, and every
## pose then moved its skin as well, unseen.
var drawn := true


func build(clips: Dictionary = CLIPS, mixamo := "--swat-units" in OS.get_cmdline_user_args() or "--swat" in OS.get_cmdline_user_args()) -> bool:
	var base := MIXAMO_BASE if mixamo else BASE
	if mixamo: clips = MIXAMO_CLIPS
	var asset := Assets.SWAT if mixamo else Assets.MANNEQUIN
	if not ResourceLoader.exists(asset):
		push_error("Character source missing: " + asset)
		return false
	character = Assets.scene(asset).instantiate()
	for camera in character.find_children("*", "Camera3D", true, false):
		camera.free()
	if not drawn:
		for mesh in character.find_children("*", "MeshInstance3D", true, false):
			mesh.free()
	add_child(character)
	character.rotation.y = PI  # the vendor faces +Z; Frontline faces -Z
	skeleton = character.find_children("*", "Skeleton3D", true, false)[0]
	still_unless_posed(skeleton)
	for i in skeleton.get_bone_count():
		if mixamo:
			skeleton.set_bone_name(i, String(skeleton.get_bone_name(i)).replace("mixamorig_", "").replace("mixamorig:", ""))
		bone_map[skeleton.get_bone_name(i)] = i
		rest_global[skeleton.get_bone_name(i)] = skeleton.get_bone_global_rest(i)
	if mixamo:
		for mesh in character.find_children("*", "MeshInstance3D", true, false):
			if mesh.skin == null: continue
			mesh.skin = mesh.skin.duplicate()
			for bind: Variant in mesh.skin.get_bind_count():
				mesh.skin.set_bind_name(bind, String(mesh.skin.get_bind_name(bind)).replace("mixamorig_", "").replace("mixamorig:", ""))
	# The FBX contains old absolute texture paths. Bind the supplied texture
	# explicitly instead of depending on the artist's original folder layout.
	if not mixamo:
		var material := StandardMaterial3D.new()
		material.albedo_texture = load(BASE + "MotusMan/MotusMan_v55.fbm/MCG_diff.jpg")
		material.roughness = 0.72
		for mesh in character.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = material
	for old in character.find_children("*", "AnimationPlayer", true, false):
		(old as AnimationPlayer).stop()
		old.queue_free()
	player = AnimationPlayer.new()
	player.name = "Clips"
	add_child(player)
	var library: AnimationLibrary = shared_libraries.get(base) if clips == CLIPS or mixamo else null
	if library == null:
		library = AnimationLibrary.new()
		for key: Variant in clips:
			var source := (load(base + clips[key]) as PackedScene).instantiate()
			var players := source.find_children("*", "AnimationPlayer", true, false)
			if players.is_empty():
				push_error("No animation in " + clips[key])
				source.free()
				return false
			var imported: AnimationPlayer = players[0]
			var source_skeleton: Skeleton3D = source.find_children("*", "Skeleton3D", true, false)[0]
			var animation: Animation
			for nm in imported.get_animation_list():
				if nm != "RESET":
					animation = imported.get_animation(nm).duplicate(true)
					break
			if animation == null:
				source.free()
				return false
			for track in range(animation.get_track_count() - 1, -1, -1):
				var path := animation.track_get_path(track)
				var bone := String(path.get_concatenated_subnames()).replace("mixamorig_", "").replace("mixamorig:", "")
				if not bone_map.has(bone):
					animation.remove_track(track)
					continue
				animation.track_set_path(track, NodePath(String(get_path_to(skeleton)) + ":" + bone))
				if animation.track_get_type(track) == Animation.TYPE_POSITION_3D and bone == "Hips":
					# In-place locomotion keeps body bob, but never moves the entity.
					var rest: Vector3 = skeleton.get_bone_rest(int(bone_map[bone])).origin
					for k in animation.track_get_key_count(track):
						var value: Vector3 = animation.track_get_key_value(track, k)
						value.x = rest.x
						value.z = rest.z
						animation.track_set_key_value(track, k, value)
			# FBX removes constant tracks. Carry those constants across too, or
			# fingers/shoulders silently inherit the target mesh's T pose.
			for bone_name: Variant in bone_map:
				var source_index := source_skeleton.find_bone(bone_name)
				if source_index < 0: source_index = source_skeleton.find_bone("mixamorig_" + bone_name)
				if source_index < 0: source_index = source_skeleton.find_bone("mixamorig:" + bone_name)
				if source_index < 0:
					continue
				var path := NodePath(String(get_path_to(skeleton)) + ":" + bone_name)
				var rest := source_skeleton.get_bone_rest(source_index)
				if animation.find_track(path, Animation.TYPE_ROTATION_3D) < 0:
					var track := animation.add_track(Animation.TYPE_ROTATION_3D)
					animation.track_set_path(track, path)
					animation.rotation_track_insert_key(track, 0.0, rest.basis.get_rotation_quaternion())
				if animation.find_track(path, Animation.TYPE_POSITION_3D) < 0 and bone_name != "Hips":
					var track := animation.add_track(Animation.TYPE_POSITION_3D)
					animation.track_set_path(track, path)
					animation.position_track_insert_key(track, 0.0, rest.origin)
			animation.loop_mode = Animation.LOOP_NONE if key == "relax" else Animation.LOOP_LINEAR
			library.add_animation(key, animation)
			source.free()
		if clips == CLIPS or mixamo:
			shared_libraries[base] = library
	player.add_animation_library("", library)
	var blend := AnimationNodeBlendSpace1D.new()
	blend.min_space = 0.0
	blend.max_space = 3.0
	for entry: Variant in [["idle", 0.0], ["walk", 1.4], ["jog", 3.0]]:
		var node := AnimationNodeAnimation.new()
		node.animation = entry[0]
		blend.add_blend_point(node, entry[1], -1, entry[0])
	tree = AnimationTree.new()
	tree.name = "Locomotion"
	add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.tree_root = blend
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	weapon = Assets.Rifle.instantiate()
	if weapon == null: return false
	add_child(weapon)
	hand = skeleton.find_bone("RightHandMiddle1")
	_calibrate_weapon_socket()
	if OS.has_environment("FL_DEBUG_MOCAP"):
		print("MOCAP loaded bones=%d clips=%d hand=%d" % [skeleton.get_bone_count(), library.get_animation_list().size(), hand])
	return true


## Leaves a skeleton alone until somebody moves one of its bones. Godot gives
## every skeleton a helper for physics bones, and a skeleton with any such helper
## works its whole body out again each frame, posed or not, seen or not. The
## game's ragdolls move the bones themselves (SkinnedRagdoll), so nothing here
## needs it, and a battle has hundreds of skeletons, most of them standing idle
## or hidden behind the distant figures.
static func still_unless_posed(skel: Skeleton3D) -> void:
	skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL


func advance(dt: float, speed: float, clip := "") -> void:
	if clip == "":
		if _clip != "":
			player.stop()
			tree.active = true
		tree.set("parameters/blend_position", speed)
		tree.advance(dt)
	else:
		tree.active = false
		if _clip != clip:
			player.play(clip, 0.2)
		player.advance(dt)
	_clip = clip
	update_weapon()


func _calibrate_weapon_socket() -> void:
	# The supplied notes identify RightHandMiddle1 as the animated attachment.
	# Calibrate its imported axes once in the aiming reference. The trigger
	# knuckle sits lower than the support knuckle; their line is not the barrel.
	tree.active = false
	player.play("idle", 0.0)
	player.advance(0.0)
	_clip = "idle"
	var grip := skeleton.global_transform * skeleton.get_bone_global_pose(hand)
	var left := skeleton.global_transform * skeleton.get_bone_global_pose(int(bone_map["LeftHandMiddle1"])).origin
	var span := left - grip.origin
	var horizontal := Vector3(span.x, 0.0, span.z)
	var pitch := atan2(span.y, horizontal.length()) - atan2(0.045, 0.26)
	var direction := horizontal.normalized() * cos(pitch) + Vector3.UP * sin(pitch)
	var orientation := Basis.looking_at(direction, Vector3.UP, true)
	weapon_socket = grip.affine_inverse() * Transform3D(orientation, grip.origin + orientation.y * 0.035)
	update_weapon()


func update_weapon() -> void:
	if hand < 0:
		return
	# Retain authored roll and pitch through lowering, walking and jogging.
	# Re-aiming between the hands each frame would change the attachment.
	weapon.global_transform = skeleton.global_transform * skeleton.get_bone_global_pose(hand) * weapon_socket
