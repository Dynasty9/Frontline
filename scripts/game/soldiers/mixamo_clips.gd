extends RefCounted
## Mixamo clips stay in separate pack namespaces; matching filenames can differ.
static var libraries := {}
const STEP_UP := "mixamo_rifle_locomotion__jump_up"
const STEP_DOWN := "mixamo_rifle_locomotion__jump_down"
const ROOT := "res://assets/local_mocap/mixamo/"

## Every clip in the packs, by key (read only: it's kept). The folders were
## listed again for each man whose full model was built, three or four
## milliseconds of the frame he walked up to the camera.
static var _files := {}
static var _paths := {}  # gameplay (bool) -> the clips install loads

static func files() -> Dictionary:
	if not _files.is_empty():
		return _files
	var result := {}
	for folder: String in ["shooter", "basic_shooter", "activities", "rifle_locomotion", "pro_rifle", "prone", "pistol", "injured", "gestures"]:
		if not DirAccess.dir_exists_absolute(ROOT + folder):
			continue
		for file in DirAccess.get_files_at(ROOT + folder):
			file = file.trim_suffix(".remap")
			if file.to_lower().ends_with(".fbx"):
				result["mixamo_" + folder + "__" + file.get_basename().replace(" ", "_")] = ROOT + folder + "/" + file
	for file: String in ["Rifle Kneel To Prone.fbx", "Rifle Prone To Kneel.fbx", "Rifle Crouch Walk.fbx", "Rifle Put Away.fbx", "Grab Rifle From Back.fbx", "Put Back Rifle.fbx"]:
		if ResourceLoader.exists(ROOT + file):
			result["mixamo_transition__" + file.get_basename().replace(" ", "_")] = ROOT + file
	_files = result
	return result

## The clips install loads (read only: kept, as files() is).
static func _paths_for(gameplay: bool) -> Dictionary:
	if _paths.has(gameplay):
		return _paths[gameplay]
	var paths := files().duplicate()
	if gameplay:
		for key: Variant in paths.keys():
			if key in [STEP_UP, STEP_DOWN]: continue
			if not key.begins_with("mixamo_gestures__") and not key.begins_with("mixamo_injured__") and not key.begins_with("mixamo_prone__") and not key.begins_with("mixamo_basic_shooter__") and not key.begins_with("mixamo_activities__") and not key.begins_with("mixamo_transition__") and not key.begins_with("mixamo_rifle_locomotion__walk_crouching_"): paths.erase(key)
	_paths[gameplay] = paths
	return paths

## The clip library install gives a man of `actor`'s model, worked out a
## clip at a time for `budget_us` (or all of it: -1). Reading and fitting the
## hundred-odd clips was half a second of the frame the first man was drawn
## in full: World._view_warm_up has it done over frames of the loading screen.
## True once it's made (it's kept: libraries).
static var _building := {}  # cache key -> [library, its keys, how many are in]


static func prepare(actor: SkinnedRifleman, gameplay: bool, budget_us: int) -> bool:
	var cache_key := actor.model_asset + str(gameplay)
	if libraries.has(cache_key):
		return true
	var paths := _paths_for(gameplay)
	var job: Array = _building.get(cache_key, [])
	if job.is_empty():
		job = [AnimationLibrary.new(), paths.keys(), 0]
		_building[cache_key] = job
	var library: AnimationLibrary = job[0]
	var keys: Array = job[1]
	var began := Time.get_ticks_usec()
	while int(job[2]) < keys.size():
		var key: String = keys[int(job[2])]
		job[2] = int(job[2]) + 1
		_add_clip(library, actor, key, String(paths[key]))
		if budget_us >= 0 and Time.get_ticks_usec() - began >= budget_us:
			break
	if int(job[2]) < keys.size():
		return false
	libraries[cache_key] = library
	_building.erase(cache_key)
	return true


## What install measures by posing a man in the clips (his grip, his fingers,
## where the rifle sits through each reload): the same for every man of a model,
## since it's all in the hand's or his own frame. Only the first is posed
## through them; doing it for each man was several milliseconds of the frame he
## walked up to the camera. Cache key -> {...} (read only: the men share it).
static var _measured := {}


## Gives `actor` his clips. With `as_played` his player is handed each the
## first time he plays it (SkinnedRifleman.play_clip) rather than all of them
## now. The engine goes through every track of every clip a player has when it
## first plays: 139 clips, 18,000 tracks, 2 ms for each man and 3 to 7 in the
## middle of a battle, the largest part of the frame he came up close. Few men
## ever play more than a handful (they walk and crouch by the driver's tables).
static func install(actor: SkinnedRifleman, gameplay := false, as_played := false) -> Dictionary:
	var paths := _paths_for(gameplay)
	actor.native_player = AnimationPlayer.new()
	actor.native_player.name = "MixamoClips"
	actor.add_child(actor.native_player)
	actor.native_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var cache_key := actor.model_asset + str(gameplay)
	prepare(actor, gameplay, -1)
	var library: AnimationLibrary = libraries[cache_key]
	actor._clips = library
	actor._own_clips = AnimationLibrary.new() if as_played else null
	actor.native_player.add_animation_library("", actor._own_clips if as_played else library)
	# (a man with a weapon of his own has no magazine to measure)
	var measured_key := cache_key + str(actor.magazine.mesh != null)
	if not _measured.has(measured_key):
		_measured[measured_key] = _measure(actor, library, paths)
	var m: Dictionary = _measured[measured_key]
	actor.native_hits = m.hits
	if actor.native_hits.has(false):
		actor.native_hit_clip = actor.native_hits[false][0]
		actor.native_hit_tracks = actor.native_hits[false][1]
	actor.native_rifle_arms = m.arms
	actor.native_fingers = m.fingers
	actor.native_support_basis = m.support
	actor.native_sockets = m.sockets
	actor.native_socket = m.socket
	actor.magazine.hand_socket = m.magazine
	actor.weapon.transform = m.weapon
	actor._socket_ready = false
	actor.play_clip("mixamo_basic_shooter__rifle_aiming_idle")
	actor.native_player.advance(0.0)
	return paths


static func _measure(actor: SkinnedRifleman, library: AnimationLibrary, paths: Dictionary) -> Dictionary:
	var hits := {}
	var arms := {}
	var fingers := {}
	var sockets := {}
	for hit_key: String in ["mixamo_basic_shooter__hit_reaction", "mixamo_prone__Rifle_Prone_Hit_Reaction"]:
		if not library.has_animation(hit_key): continue
		var hit_clip := library.get_animation(hit_key)
		var tracks: Array = []
		for name: String in ["Spine", "Spine1", "Spine2", "Neck", "Head"]:
			var index: int = actor.bones[name]
			var path := NodePath(String(actor.get_path_to(actor.skeleton)) + ":" + String(actor.skeleton.get_bone_name(index)))
			var track := hit_clip.find_track(path, Animation.TYPE_ROTATION_3D)
			if track >= 0: tracks.append([index, track, hit_clip.rotation_track_interpolate(track, 0.0)])
		hits[hit_key.begins_with("mixamo_prone__")] = [hit_clip, tracks]
	actor.play_clip("mixamo_basic_shooter__rifle_aiming_idle")
	actor.native_player.advance(0.0)
	actor.calibrate_native_weapon()
	var aim_socket := actor.native_socket
	for side: String in ["Left", "Right"]:
		for part: String in ["Shoulder", "Arm", "ForeArm", "Hand"]:
			var index: int = actor.bones[side + part]
			arms[index] = actor.skeleton.get_bone_pose_rotation(index)
	for name: Variant in actor.bones:
		if "Hand" in name and not name.ends_with("Hand"):
			var index: int = actor.bones[name]
			fingers[index] = actor.skeleton.get_bone_pose_rotation(index)
	var support := (actor.joint("RightHand") * aim_socket).basis.inverse() * actor.joint("LeftHand").basis
	for key: Variant in paths:
		if "reloading" not in key: continue
		actor.play_clip(key)
		actor.native_player.advance(0.0)
		actor.calibrate_native_weapon()
		sockets[key] = actor.native_socket
		actor.native_player.seek(0.4, true)
		actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
		actor.magazine.calibrate()
	return {"hits": hits, "arms": arms, "fingers": fingers, "sockets": sockets, "socket": aim_socket, "support": support,
		"magazine": actor.magazine.hand_socket, "weapon": actor.weapon.transform}


static func _retarget(animation: Animation, source: Skeleton3D, actor: SkinnedRifleman) -> void:
	var source_space := source.transform
	var parent := source.get_parent() as Node3D
	while parent != null:
		source_space = parent.transform * source_space
		parent = parent.get_parent() as Node3D
	source_space = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * source_space
	var target_space := actor.global_transform.affine_inverse() * actor.skeleton.global_transform
	var space := target_space.basis.inverse() * source_space.basis
	var source_bones := {}
	var corrections := {}
	for i in source.get_bone_count():
		var name := String(source.get_bone_name(i)).replace("mixamorig_", "").replace("mixamorig:", "")
		if not actor.bones.has(name): continue
		source_bones[name] = i
		var target: int = actor.bones[name]
		corrections[i] = (source_space.basis * source.get_bone_global_rest(i).basis).orthonormalized().inverse() * (target_space.basis * actor.skeleton.get_bone_global_rest(target).basis).orthonormalized()
	var source_hips: int = source_bones["Hips"]
	var source_height := (source_space * source.get_bone_global_rest(source_hips)).origin.y
	var motion_scale := actor.target_rest[int(actor.bones["Hips"])].origin.y / source_height
	for track in animation.get_track_count():
		var name := String(animation.track_get_path(track).get_concatenated_subnames()).replace("mixamorig_", "").replace("mixamorig:", "")
		if not source_bones.has(name): continue
		var src: int = source_bones[name]
		var target: int = actor.bones[name]
		var rest := actor.skeleton.get_bone_rest(target)
		var kind := animation.track_get_type(track)
		if kind == Animation.TYPE_ROTATION_3D:
			var parent_correction: Basis = corrections.get(source.get_bone_parent(src), source_space.basis.orthonormalized().inverse() * target_space.basis.orthonormalized())
			for frame in animation.track_get_key_count(track):
				var rotation: Quaternion = animation.track_get_key_value(track, frame)
				animation.track_set_key_value(track, frame, (parent_correction.inverse() * Basis(rotation) * corrections[src]).get_rotation_quaternion())
		elif kind == Animation.TYPE_POSITION_3D:
			var base := source.get_bone_rest(src).origin
			if name == "Hips" and animation.track_get_key_count(track) > 1:
				var travel: Vector3 = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1) - animation.track_get_key_value(track, 0)
				travel.y = 0.0
				animation.set_meta("root_travel", space * travel * motion_scale)
			for frame in animation.track_get_key_count(track):
				var offset := Vector3.ZERO
				if name == "Hips":
					var position: Vector3 = animation.track_get_key_value(track, frame)
					offset = space * Vector3(0, position.y - base.y, 0) * motion_scale
				# Animation translations must not replace the receiving body's limb lengths.
				animation.track_set_key_value(track, frame, rest.origin + offset)

## One clip read, fitted to `actor`'s rig and added to `library`.
static func _add_clip(library: AnimationLibrary, actor: SkinnedRifleman, key: String, clip_path: String) -> void:
	var scene := (load(clip_path) as PackedScene).instantiate()
	var players := scene.find_children("*", "AnimationPlayer", true, false)
	var rigs := scene.find_children("*", "Skeleton3D", true, false)
	if players.is_empty() or rigs.is_empty():
		push_error("Mixamo animation missing: " + clip_path)
		scene.free()
		return
	var source: Skeleton3D = rigs[0]
	var player: AnimationPlayer = players[0]
	var animation: Animation
	if player.has_animation("mixamo_com"):
		animation = player.get_animation("mixamo_com").duplicate(true)
	else:
		for name in player.get_animation_list():
			if name != "RESET" and name != "Take 001":
				animation = player.get_animation(name).duplicate(true)
				break
	if animation == null:
		scene.free()
		return
	for track in range(animation.get_track_count() - 1, -1, -1):
		var bone := String(animation.track_get_path(track).get_concatenated_subnames())
		var canonical := bone.replace("mixamorig_", "").replace("mixamorig:", "")
		if not actor.bones.has(canonical):
			animation.remove_track(track)
			continue
		var index: int = actor.bones[canonical]
		animation.track_set_path(track, NodePath(String(actor.get_path_to(actor.skeleton)) + ":" + String(actor.skeleton.get_bone_name(index))))
	# FBX may omit constant tracks. Restore every bone's defaults at each
	# clip so a reload cannot leave fingers in the previous aiming pose.
	for i in source.get_bone_count():
		var canonical := String(source.get_bone_name(i)).replace("mixamorig_", "").replace("mixamorig:", "")
		if not actor.bones.has(canonical): continue
		var target: int = actor.bones[canonical]
		var path := NodePath(String(actor.get_path_to(actor.skeleton)) + ":" + String(actor.skeleton.get_bone_name(target)))
		var rest := source.get_bone_rest(i)
		if animation.find_track(path, Animation.TYPE_ROTATION_3D) < 0:
			var track := animation.add_track(Animation.TYPE_ROTATION_3D)
			animation.track_set_path(track, path)
			animation.rotation_track_insert_key(track, 0.0, rest.basis.get_rotation_quaternion())
		if animation.find_track(path, Animation.TYPE_POSITION_3D) < 0:
			var track := animation.add_track(Animation.TYPE_POSITION_3D)
			animation.track_set_path(track, path)
			animation.position_track_insert_key(track, 0.0, rest.origin)
	_retarget(animation, source, actor)
	if key == "mixamo_activities__Climbing_Ladder":
		# The server supplies ladder elevation; retain only the captured body's bob.
		var path := NodePath(String(actor.get_path_to(actor.skeleton)) + ":" + String(actor.skeleton.get_bone_name(int(actor.bones["Hips"]))))
		var track := animation.find_track(path, Animation.TYPE_POSITION_3D)
		var first: Vector3 = animation.track_get_key_value(track, 0)
		var last: Vector3 = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
		animation.set_meta("climb_distance", absf(last.y - first.y))
		for frame in animation.track_get_key_count(track):
			var position: Vector3 = animation.track_get_key_value(track, frame)
			position.y += actor.target_rest[int(actor.bones["Hips"])].origin.y - lerpf(first.y, last.y, animation.track_get_key_time(track, frame) / animation.length)
			animation.track_set_key_value(track, frame, position)
	animation.loop_mode = Animation.LOOP_LINEAR
	if key.ends_with("Rifle_Punch"): animation.loop_mode = Animation.LOOP_NONE
	for action: String in ["Smash", "Dive_Roll", "Jump", "Stop", "Start", "Turn", "Throw", "Reloading", "Death", "Reaction", "Transition", "To_Prone", "To_Kneel", "To_Stand", "To_Down", "To_Aim", "to_kneel", "to_stand", "Getting_Up", "transition", "reloading", "hit_reaction", "dying", "toss", "jump", "start", "stop", "turn", "Entering", "Exiting"]:
		if action in key: animation.loop_mode = Animation.LOOP_NONE
	library.add_animation(key, animation)
	scene.free()
