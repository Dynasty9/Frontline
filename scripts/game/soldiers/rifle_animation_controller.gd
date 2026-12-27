extends RefCounted
## The caller supplies movement in the rifleman's local frame. Input and
## collision belong to the caller, so RTS units can use the same pose driver.
const PRONE_CLIP := "mixamo_transition__Rifle_Kneel_To_Prone"
var prone_time := 0.0
const PRONE_PACK := "mixamo_prone__"
const PRONE_MOTIONS := ["Prone_Idle", "Prone_Forward", "Moving_Backward_In_Prone_Position", "Prone_Forward_Stop", "Prone_Backwards_Stop", "Prone_Firing_Rifle", "Prone_Reloading", "Prone_Backwards_Start"]
var prone_clip := ""
var prone_clock := 0.0
var prone_moving := false
var prone_backwards := false
var prone_recovery := 0.0
const PACK := "mixamo_basic_shooter__"
const JUMP_CLIP := "mixamo_activities__Rifle_Jump_In_Place"
const CROUCH_PACK := "mixamo_rifle_locomotion__walk_crouching_"
const CROUCH_DIRECTIONS := ["forward", "forward_right", "right", "backward_right", "backward", "backward_left", "left", "forward_left"]
var has_crouch_pack := false
var crouch_phase := 0.0
var crouch_direction := 0.0
var crouch_blends: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var crouch_strides: Array[float] = []
var crouch_offsets: Array[float] = []
const LOCOMOTION := ["rifle_aiming_idle", "walking", "rifle_run", "walking_backwards", "run_backwards", "strafe_left", "strafe_right"]
static var foot_path_cache := {}
var foot_paths := {}
# A clip's bone poses sampled once per character model (Baked), so a man's
# pose is a few table reads and blends. Seeking the AnimationPlayer (and an
# AnimationTree for blends) for every clip he mixed cost some 2 ms a man, and
# a battle poses a dozen men a frame.
static var _bakes := {}  # model asset -> {clip: Baked}
static var _setups := {}  # model asset -> what setup() measures by seeking clips
var _clips := {}  # clip -> Baked, this man's shortcut into _bakes
# A mix of clips is built as the AnimationTree mixed them: each clip's offset
# from the bind pose, by its share of the weight (rotations one after another).
var _rest_pos := PackedVector3Array()
var _rest_rot: Array[Quaternion] = []
var _rest_inv: Array[Quaternion] = []
var _mix_pos := PackedVector3Array()
var _mix_rot: Array[Quaternion] = []
var blend_weights: Array[float] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var actor: SkinnedRifleman
var phase := 0.0
var elapsed := 0.0
var crouch_weight := 0.0
var stance_crouched := false
var stance_clock := 10.0
var stance_from: Array[Transform3D] = []
var crouch_drop := 0.0
var _crouch_phase := INF
var _crouch_transform := Transform3D.IDENTITY
var _crouch_poses: Array[Transform3D] = []
var action := ""
var action_time := 0.0
var action_weight := 0.0
var state := "Idle"
var poses: Array[Transform3D] = []
var upper: Array[bool] = []
## The bones a frame's pose reaches for, found by name once (setup): left
## then right where there are two. A name looked up a few dozen times a man
## a frame added up to more than the arithmetic it fed.
var _hips := 0
var _spine := 0
var _finger := 0
var _upleg := PackedInt32Array([0, 0])
var _leg := PackedInt32Array([0, 0])
var _foot := PackedInt32Array([0, 0])
var _toe := PackedInt32Array([0, 0])
var _arm := PackedInt32Array([0, 0])
var _forearm := PackedInt32Array([0, 0])
var _hand := PackedInt32Array([0, 0])
## The soles' and toes' rest heights (target_rest), left then right.
var _sole := PackedFloat32Array([0.0, 0.0])
var _toe_rest := PackedFloat32Array([0.0, 0.0])
var phase_offsets := {}
var stride_lengths := {}
var blend_velocity := Vector3.ZERO
var diagonal_weight := 0.0
var pelvis_drop := 0.0
var contact_weights := [0.0, 0.0]
var slope_normals := [Vector3.UP, Vector3.UP]
var socket := Transform3D.IDENTITY
var support_grip := Transform3D.IDENTITY
var jump_count := 0
var jump_launch_speed := 0.0
var jump_landing_time := -1.0
var reload_count := 0
var max_contact_change := 0.0
var worst_contact_time := 0.0
var contact_offsets := [Vector3.ZERO, Vector3.ZERO]
var contacts_sampled := false
var previous_support: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var previous_corrections := [Vector3.ZERO, Vector3.ZERO]
var plant_yaw := [0.0, 0.0]
var pivot_foot := -1
var pivot_time := 0.0
var pivot_from := Vector3.ZERO
var plant_ready := [true, true]
var plant_weights := [0.0, 0.0]

func setup(character: SkinnedRifleman) -> void:
	actor = character
	_hips = actor.bones["Hips"]
	_spine = actor.bones["Spine"]
	_finger = actor.bones["LeftHandMiddle1"]
	for side in 2:
		var prefix := "Left" if side == 0 else "Right"
		_upleg[side] = actor.bones[prefix + "UpLeg"]
		_leg[side] = actor.bones[prefix + "Leg"]
		_foot[side] = actor.bones[prefix + "Foot"]
		_toe[side] = actor.bones[prefix + "ToeBase"]
		_arm[side] = actor.bones[prefix + "Arm"]
		_forearm[side] = actor.bones[prefix + "ForeArm"]
		_hand[side] = actor.bones[prefix + "Hand"]
		_sole[side] = actor.target_rest[_foot[side]].origin.y
		_toe_rest[side] = actor.target_rest[_toe[side]].origin.y
	poses.resize(actor.skeleton.get_bone_count())
	_crouch_poses.resize(poses.size())
	_rest_pos.resize(poses.size())
	_rest_rot.resize(poses.size())
	_rest_inv.resize(poses.size())
	_mix_pos.resize(poses.size())
	_mix_rot.resize(poses.size())
	for i in poses.size():
		var rest := actor.skeleton.get_bone_rest(i)
		_rest_pos[i] = rest.origin
		_rest_rot[i] = rest.basis.get_rotation_quaternion()
		_rest_inv[i] = _rest_rot[i].inverse()

	upper.resize(poses.size())
	for i in poses.size():
		var parent := i
		while parent >= 0:
			if parent == int(actor.bones["Spine"]): upper[i] = true
			parent = actor.skeleton.get_bone_parent(parent)
	socket = actor.native_socket
	# Where each clip's left swing peaks, and the grip, are the same for every
	# man wearing this model: seeking through them all (some 450 seeks) once a
	# man was a hitch each time soldiers came close.
	var measured: Dictionary = _setups.get(actor.model_asset, {})
	for clip: Variant in LOCOMOTION:
		if clip == "rifle_aiming_idle":
			if measured.is_empty():
				_sample(clip, 0.0)
				support_grip = (actor.joint("RightHand") * socket).affine_inverse() * actor.joint("LeftHand")
				# Seat the glove under this M4 handguard, within reach throughout the run.
				support_grip.origin += Vector3(0.0, 0.04, -0.03)
			continue
		var animation := actor.native_clips.get_animation(PACK + clip)
		var travel: Vector3 = animation.get_meta("root_travel", Vector3.ZERO)
		var stride := (actor.skeleton.global_basis * travel).length()
		# shortcut: in-place clips need an authored stride when they replace these traveling clips.
		stride_lengths[clip] = stride if stride > 0.1 else 1.8
		if not measured.is_empty():
			continue
		# These packs start on different feet. Align the left swing apex before
		# blending directions or speeds so the legs do not cancel each other.
		var length := actor.native_clips.get_animation(PACK + clip).length
		var peak_height := -INF
		for frame in 32:
			_sample(clip, length * float(frame) / 32.0)
			var height := actor.joint("LeftFoot").origin.y
			if height > peak_height:
				peak_height = height
				phase_offsets[clip] = float(frame) / 32.0
	has_crouch_pack = CROUCH_DIRECTIONS.all(func(direction: String) -> bool: return actor.native_clips.has_animation(CROUCH_PACK + direction))
	if has_crouch_pack:
		for direction: Variant in CROUCH_DIRECTIONS:
			var clip: String = CROUCH_PACK + direction
			var animation := actor.native_clips.get_animation(clip)
			var travel: Vector3 = animation.get_meta("root_travel", Vector3.ZERO)
			crouch_strides.append(maxf(0.3, (actor.skeleton.global_basis * travel).length()))
			if not measured.is_empty():
				continue
			var peak := -INF
			var offset := 0.0
			for frame in 32:
				actor.play_native(clip)
				actor.native_player.seek(animation.length * frame / 32.0, true)
				var height := actor.joint("LeftFoot").origin.y
				if height > peak:
					peak = height
					offset = frame / 32.0
			crouch_offsets.append(offset)
	if measured.is_empty():
		_setups[actor.model_asset] = {"grip": support_grip, "phases": phase_offsets, "crouch": crouch_offsets}
		# (the first man's tables for what anyone might do next, behind the
		# loading screen, rather than a hitch the first time someone stands,
		# walks, runs or sidesteps up close, crouches or reloads)
		var common: Array[String] = [PACK + "reloading", "mixamo_activities__Rifle_Stand_To_Kneel", "mixamo_activities__Rifle_Kneel_To_Stand"]
		for clip: String in LOCOMOTION: common.append(PACK + clip)
		if has_crouch_pack:
			for direction: Variant in CROUCH_DIRECTIONS: common.append(CROUCH_PACK + direction)
		for clip in common:
			if actor.native_clips.has_animation(clip): _clip(clip)
	else:
		support_grip = measured.grip
		phase_offsets = measured.phases
		crouch_offsets.assign(measured.crouch)
	if not foot_path_cache.has(actor.model_asset):
		var paths := {}
		for clip: Variant in LOCOMOTION:
			var points := PackedVector3Array()
			var length := actor.native_clips.get_animation(PACK + clip).length
			for frame in 64:
				_sample(clip, length * frame / 64.0)
				for joint_name: String in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
					points.append(actor.to_local(actor.joint(joint_name).origin))
			paths[clip] = points
		foot_path_cache[actor.model_asset] = paths
	foot_paths = foot_path_cache[actor.model_asset]
	_sample("rifle_aiming_idle", 0.0)

func _blend_foot_paths() -> void:
	# Fully crouched legs replace this standing pose below.
	if crouch_weight == 1.0: return
	var weight := diagonal_weight
	if weight == 0.0: return
	var goals: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in LOCOMOTION.size():
		if blend_weights[i] <= 0.0001: continue
		var clip: String = LOCOMOTION[i]
		var cycle := fposmod(phase + float(phase_offsets.get(clip, 0.0)), 1.0)
		if i == 0: cycle = fposmod(elapsed / actor.native_clips.get_animation(PACK + clip).length, 1.0)
		var sample := cycle * 64.0
		var frame := int(sample)
		var points: PackedVector3Array = foot_paths[clip]
		for joint_index in 4:
			var point := points[frame * 4 + joint_index].lerp(points[((frame + 1) % 64) * 4 + joint_index], sample - frame)
			if i != 0: point = point.lerp(points[joint_index], smoothstep(0.9, 1.0, cycle))
			goals[joint_index] += point * blend_weights[i]
	for i in poses.size(): actor.skeleton.set_bone_pose(i, poses[i])
	# Blended joint rotations can collapse a diagonal swing toward the floor.
	for side in 2:
		var ankle := actor.world_pose(_foot[side])
		var toe_direction := actor.world_pose(_toe[side]).origin - ankle.origin
		var pole := actor.world_pose(_leg[side]).origin - actor.world_pose(_upleg[side]).origin
		actor.solve_limb_at(_upleg[side], _leg[side], _foot[side], ankle.origin.lerp(actor.to_global(goals[side]), weight), pole)
		var foot := actor.world_pose(_foot[side])
		var turn := Quaternion(toe_direction.normalized(), (actor.global_basis * (goals[side + 2] - goals[side])).normalized())
		foot.basis = Basis(Quaternion.IDENTITY.slerp(turn, weight)) * ankle.basis
		actor.set_world(_foot[side], foot)
		for index: int in [_upleg[side], _leg[side], _foot[side]]:
			poses[index] = actor.skeleton.get_bone_pose(index)

func request_action(next: String) -> bool:
	if actor.dead or action != "": return false
	action = next
	action_time = 0.0
	if next == "rifle_jump":
		jump_count += 1
		jump_launch_speed = 0.0
		jump_landing_time = -1.0
	if next == "reloading": reload_count += 1
	return true

func reset() -> void:
	stance_crouched = false
	stance_clock = 10.0
	crouch_phase = 0.0
	crouch_direction = 0.0
	crouch_blends.fill(0.0)
	crouch_blends[0] = 1.0
	_crouch_phase = INF
	prone_time = 0.0
	prone_clip = ""
	prone_recovery = 0.0
	prone_clock = 0.0
	prone_moving = false
	prone_backwards = false
	action = ""
	phase = 0.0
	blend_velocity = Vector3.ZERO
	diagonal_weight = 0.0
	crouch_weight = 0.0
	crouch_drop = 0.0
	pelvis_drop = 0.0
	contacts_sampled = false
	pivot_foot = -1
	contact_offsets = [Vector3.ZERO, Vector3.ZERO]
	contact_weights = [0.0, 0.0]
	slope_normals = [Vector3.UP, Vector3.UP]
	for foot: Variant in actor.feet: foot.locked = false
	plant_ready = [true, true]
	plant_weights = [0.0, 0.0]

func _sample(clip: String, seconds: float) -> void:
	actor.play_native(PACK + clip)
	actor.native_player.seek(seconds, true)


## Every bone's local pose through one clip, FPS frames a second (the captures'
## own rate) and the clip's last instant, for one character model.
class Baked:
	const FPS := 30.0
	var length := 0.0
	var frames := 1  # intervals: frames + 1 poses of every bone
	var bones := 0
	var poses: Array[Transform3D] = []
	var pos := PackedVector3Array()  # the same poses as their position and rotation tracks
	var rot: Array[Quaternion] = []

	## Where a time falls in the table: whole part the frame, fraction the
	## blend to the next (clamped to the clip).
	func frame_of(seconds: float) -> float:
		return minf(clampf(seconds / length, 0.0, 1.0) * frames, frames - 0.0001) if length > 0.0 else 0.0


func _clip(clip: String) -> Baked:
	var baked: Baked = _clips.get(clip)
	if baked != null:
		return baked
	var shared: Dictionary = _bakes.get_or_add(actor.model_asset, {})
	baked = shared.get(clip)
	if baked == null:
		baked = Baked.new()
		var animation := actor.native_clips.get_animation(clip)
		var skeleton := actor.skeleton
		baked.length = animation.length
		baked.frames = maxi(1, ceili(animation.length * Baked.FPS))
		baked.bones = skeleton.get_bone_count()
		baked.poses.resize((baked.frames + 1) * baked.bones)
		baked.pos.resize(baked.poses.size())
		baked.rot.resize(baked.poses.size())
		# (the skeleton is posed again by whoever asked for the clip)
		for frame in baked.frames + 1:
			actor.play_native(clip)
			actor.native_player.seek(animation.length * frame / baked.frames, true)
			for i in baked.bones:
				var k := frame * baked.bones + i
				baked.poses[k] = skeleton.get_bone_pose(i)
				baked.pos[k] = skeleton.get_bone_pose_position(i)
				baked.rot[k] = skeleton.get_bone_pose_rotation(i)
		shared[clip] = baked
	_clips[clip] = baked
	return baked


## The clips' poses mixed by blend_weights, each eased back to its first frame
## over the last tenth of its cycle so the loop closes without a pop. One clip
## is read straight from its table; several are mixed as the AnimationTree's
## Blend2 chain did (deterministic: offsets from the bind pose, by weight).
func _locomotion_pose() -> void:
	var count := 0
	var total := 0.0
	for weight in blend_weights:
		if weight > 0.0001:
			count += 1
			total += weight
	if count == 0:
		return
	var bones := poses.size()
	if count > 1:
		for bone in bones:
			_mix_pos[bone] = Vector3.ZERO
			_mix_rot[bone] = Quaternion.IDENTITY
	for i in LOCOMOTION.size():
		var weight := blend_weights[i]
		if weight <= 0.0001: continue
		var clip: String = LOCOMOTION[i]
		var baked := _clip(PACK + clip)
		var cycle := fposmod(phase + float(phase_offsets.get(clip, 0.0)), 1.0)
		var seconds := fposmod(elapsed, baked.length) if i == 0 else cycle * baked.length
		var seam := smoothstep(0.90, 1.0, cycle) if i != 0 else 0.0
		var at := baked.frame_of(seconds)
		var a := int(at) * bones
		var f := at - floorf(at)
		if count == 1:
			var table := baked.poses
			for bone in bones:
				var sample := table[a + bone].interpolate_with(table[a + bones + bone], f)
				poses[bone] = sample.interpolate_with(table[bone], seam) if seam > 0.0 else sample
			return
		var share := weight / total
		_mix(baked, a, f, share * (1.0 - seam))
		if seam > 0.0: _mix(baked, 0, 0.0, share * seam)
	for bone in bones:
		poses[bone] = Transform3D(Basis((_rest_rot[bone] * _mix_rot[bone]).normalized()), _rest_pos[bone] + _mix_pos[bone])

## One sampled clip's part in a mix: its offset from the bind pose, by weight.
func _mix(baked: Baked, a: int, f: float, weight: float) -> void:
	if weight <= 0.0: return
	var bones := poses.size()
	var pos := baked.pos
	var rot := baked.rot
	for bone in bones:
		_mix_pos[bone] += (pos[a + bone].lerp(pos[a + bones + bone], f) - _rest_pos[bone]) * weight
		var q := rot[a + bone].slerp(rot[a + bones + bone], f)
		_mix_rot[bone] = (_mix_rot[bone] * Quaternion.IDENTITY.slerp(_rest_inv[bone] * q, weight)).normalized()

func advance(dt: float, velocity: Vector3, crouching: bool, grounded: bool, reload_progress := -1.0) -> void:
	if actor.dead:
		if is_instance_valid(actor.ragdoll): actor.ragdoll.draw()
		return
	if crouching != stance_crouched:
		stance_crouched = crouching
		stance_clock = 0.0
		stance_from.clear()
		for i in poses.size(): stance_from.append(actor.skeleton.get_bone_pose(i))
	stance_clock += dt
	elapsed += dt
	blend_velocity = blend_velocity.lerp(velocity, 1.0 - exp(-12.0 * dt))
	var speed := Vector2(blend_velocity.x, blend_velocity.z).length()
	diagonal_weight = smoothstep(0.0, 0.15, minf(absf(blend_velocity.x), absf(blend_velocity.z)) / maxf(speed, 0.001))
	crouch_weight = move_toward(crouch_weight, 1.0 if crouching and grounded else 0.0, dt * 5.0)
	var moving := clampf(speed / 1.4, 0.0, 1.0)
	var run := clampf((speed - 1.4) / 2.0, 0.0, 1.0)
	var denominator := maxf(absf(blend_velocity.x) + absf(blend_velocity.z), 0.001)
	var forward := moving * maxf(-blend_velocity.z, 0.0) / denominator
	var backward := moving * maxf(blend_velocity.z, 0.0) / denominator
	var left := moving * maxf(-blend_velocity.x, 0.0) / denominator
	var right := moving * maxf(blend_velocity.x, 0.0) / denominator
	var stride := Vector2(right * float(stride_lengths.strafe_right) - left * float(stride_lengths.strafe_left), backward * lerpf(stride_lengths.walking_backwards, stride_lengths.run_backwards, run) - forward * lerpf(stride_lengths.walking, stride_lengths.rifle_run, run)).length()
	if moving > 0.0001: phase += dt * speed * moving / maxf(stride, 0.0001)
	blend_weights[0] = 1.0 - moving
	blend_weights[1] = forward * (1.0 - run)
	blend_weights[2] = forward * run
	blend_weights[3] = backward * (1.0 - run)
	blend_weights[4] = backward * run
	blend_weights[5] = left
	blend_weights[6] = right
	_locomotion_pose()
	_blend_foot_paths()
	state = "Run" if run > 0.5 else ("Move" if speed > 0.1 else "Idle")
	if crouch_weight > 0.0:
		# Keep the crouch pelvis and legs while preserving directional rifle aim.
		var hips := _hips
		var spine := _spine
		var aim_basis := poses[hips].basis * poses[spine].basis
		if has_crouch_pack:
			# Adjacent clips share a gait phase; never turn a forward step sideways.
			if speed > 0.05: crouch_direction = fposmod(atan2(blend_velocity.x, -blend_velocity.z), TAU) / (PI / 4.0)
			var direction := crouch_direction
			var first := int(direction) % 8
			var second := (first + 1) % 8
			var weight := direction - floorf(direction)
			if speed > 0.05:
				crouch_phase += dt * speed / lerpf(crouch_strides[first], crouch_strides[second], weight)
			var total := 0.0
			for index in 8:
				var target := (1.0 - weight if index == first else (weight if index == second else 0.0))
				crouch_blends[index] = lerpf(crouch_blends[index], target, 1.0 - exp(-6.0 * dt))
				if crouch_blends[index] < 0.0001: continue
				total += crouch_blends[index]
				var baked := _clip(CROUCH_PACK + CROUCH_DIRECTIONS[index])
				var at := baked.frame_of(fposmod(crouch_phase + crouch_offsets[index], 1.0) * baked.length)
				var bones := poses.size()
				var a := int(at) * bones
				var f := at - floorf(at)
				var table := baked.poses
				for i in bones:
					if not upper[i]:
						var sample := table[a + i].interpolate_with(table[a + bones + i], f)
						_crouch_poses[i] = sample if total == crouch_blends[index] else _crouch_poses[i].interpolate_with(sample, crouch_blends[index] / total)
		else:
			# A stopped crouch keeps its captured phase; reuse only the pre-contact local pose.
			if _crouch_phase != phase or _crouch_transform != actor.global_transform:
				actor.source.player.play("crouch", 0.0)
				actor.source._clip = "crouch"
				var length := actor.source.player.get_animation("crouch").length
				actor.source.player.seek(fmod(phase, 1.0) * length, true)
				actor.source.advance(0.0, speed, "crouch")
				actor._retarget_source(upper)
				for i in poses.size():
					if not upper[i]: _crouch_poses[i] = actor.skeleton.get_bone_pose(i)
				_crouch_phase = phase
				_crouch_transform = actor.global_transform

		for i in poses.size():
			if not upper[i]: poses[i] = poses[i].interpolate_with(_crouch_poses[i], crouch_weight)
		# Local upper-body poses would otherwise inherit the unarmed pelvis lean.
		poses[spine].basis = poses[hips].basis.inverse() * aim_basis
		state = "Crouch walk" if speed > 0.1 else "Crouch"
	var stance_clip := "mixamo_activities__Rifle_Stand_To_Kneel" if crouching else "mixamo_activities__Rifle_Kneel_To_Stand"
	if grounded and actor.native_clips.has_animation(stance_clip):
		var stance_length := actor.native_clips.get_animation(stance_clip).length
		var stance_weight := 1.0 - smoothstep(0.05, 0.35, speed)
		if not crouching: stance_weight *= 1.0 - smoothstep(stance_length - 0.12, stance_length, stance_clock)
		if stance_weight > 0.0:
			var hips := _hips
			var spine := _spine
			var aim := poses[hips].basis * poses[spine].basis
			var baked := _clip(stance_clip)
			var at := baked.frame_of(minf(stance_clock, stance_length))
			var bones := poses.size()
			var a := int(at) * bones
			var f := at - floorf(at)
			var table := baked.poses
			for i in bones:
				if upper[i]: continue
				var sample := table[a + i].interpolate_with(table[a + bones + i], f)
				if stance_clock < 0.12 and stance_from.size() == poses.size():
					sample = stance_from[i].interpolate_with(sample, smoothstep(0.0, 0.12, stance_clock))
				poses[i] = poses[i].interpolate_with(sample, stance_weight)
			poses[spine].basis = poses[hips].basis.inverse() * aim
	if reload_progress >= 0.0:
		action = "reloading"
		action_time = clampf(reload_progress, 0.0, 1.0) * actor.native_clips.get_animation(PACK + action).length
	var target_socket := actor.native_socket
	if action != "":
		if reload_progress < 0.0: action_time += dt
		var action_clip := JUMP_CLIP if action == "rifle_jump" and actor.native_clips.has_animation(JUMP_CLIP) else PACK + action
		var animation := actor.native_clips.get_animation(action_clip)
		var length := animation.length
		var t := minf(action_time, length)
		if action == "rifle_jump":
			jump_launch_speed = maxf(jump_launch_speed, velocity.y)
			# The captured clip is one flight; keep its apex and landing tied to the collision body.
			var flight := clampf(0.5 - velocity.y / maxf(jump_launch_speed * 2.0, 0.01), 0.0, 1.0)
			t = lerpf(16.0 / 30.0, 1.0, flight) if action_clip == JUMP_CLIP else length * flight
			if grounded:
				jump_landing_time = maxf(jump_landing_time, 0.0) + dt
				t = lerpf(1.0, length, clampf(jump_landing_time / 0.18, 0.0, 1.0)) if action_clip == JUMP_CLIP else length
		var baked := _clip(action_clip)
		var bones := poses.size()
		var at := baked.frame_of(t)
		var a := int(at) * bones
		var f := at - floorf(at)
		var table := baked.poses
		var hips_index := _hips
		var action_hips := table[a + hips_index].interpolate_with(table[a + bones + hips_index], f).basis
		action_weight = minf(smoothstep(0.0, 0.18, t), 1.0 - smoothstep(length - 0.22, length, t))
		if action == "rifle_jump":
			action_weight = smoothstep(0.0, 0.08, action_time) * (1.0 - smoothstep(0.0, 0.18, maxf(jump_landing_time, 0.0)))
		for i in bones:
			if action == "reloading" and not upper[i]: continue
			var sample := table[a + i].interpolate_with(table[a + bones + i], f)
			if action == "reloading" and i == _spine:
				sample.basis = poses[_hips].basis.inverse() * action_hips * sample.basis
			# The collision body supplies jump height, avoiding double root lift.
			if action == "rifle_jump" and i == _hips:
				var landing_height := sample.origin.y
				sample.origin = poses[i].origin
				if grounded and action_clip == JUMP_CLIP: sample.origin.y = landing_height
			poses[i] = poses[i].interpolate_with(sample, action_weight)
		target_socket = actor.native_socket.interpolate_with(actor.native_sockets.get(PACK + action, actor.native_socket), action_weight)
		state = "Reload" if action == "reloading" else "Jump"
		if (action == "rifle_jump" and jump_landing_time >= 0.18) or (action != "rifle_jump" and action_time >= length):
			action = ""
			action_weight = 0.0
	for i in poses.size(): actor.skeleton.set_bone_pose(i, poses[i])
	actor._blend_pose(dt)
	# Settle into cover at rest; retain the authored leg clearance while walking.
	var cover_drop := maxf(0.12, actor.world_pose(_hips).origin.y - actor.global_position.y - 0.62)
	var settle := cover_drop * crouch_weight * (1.0 - smoothstep(0.05, 0.35, Vector2(velocity.x, velocity.z).length()))
	crouch_drop = move_toward(crouch_drop, settle, dt * 0.4)
	if crouch_drop > 0.0:
		var pelvis := actor.world_pose(_hips)
		pelvis.origin.y -= crouch_drop
		actor.set_world(_hips, pelvis)
	if grounded and action != "rifle_jump":
		_contacts(speed, dt)
	else:
		pivot_foot = -1
		for foot: Variant in actor.feet: foot.locked = false
		plant_ready = [true, true]
		plant_weights = [0.0, 0.0]
		contacts_sampled = false
		contact_offsets = [Vector3.ZERO, Vector3.ZERO]
		contact_weights = [0.0, 0.0]
		pelvis_drop = 0.0
	actor._apply_hit(dt)
	socket = socket.interpolate_with(target_socket, 1.0 - exp(-20.0 * dt))
	if actor._transition_time < actor._transition_duration:
		var right_hand := actor.world_pose(_hand[1])
		var weight := smoothstep(0.0, actor._transition_duration, actor._transition_time)
		right_hand.basis = actor._transition_gun.slerp((right_hand * socket).basis, weight) * socket.basis.inverse()
		actor.set_world(_hand[1], right_hand)
	actor.apply_native_recoil(dt, socket)
	actor.weapon.global_transform = actor.world_pose(_hand[1]) * socket
	var grip_weight := 1.0 if action == "rifle_jump" else 1.0 - action_weight
	# After a hands-free action the support hand meets the rifle as it leaves the sling.
	if actor.weapon_stowed: grip_weight = 0.0
	elif actor.equip_fraction < 1.0: grip_weight *= smoothstep(0.0, 1.0, actor.equip_fraction)
	# Rising from prone needs the supporting hand to leave the ground before regripping.
	if actor._transition_from_prone: grip_weight *= smoothstep(0.0, actor._transition_duration, actor._transition_time)
	_hold_rifle(grip_weight)
	actor.weapon.visible = true
	actor.magazine.update(action_time, action == "reloading")
	actor.last_velocity = actor.global_basis * velocity

func _hold_rifle(grip_weight: float) -> void:
	var frame_grip := support_grip
	var finger := actor.world_pose(_hand[0]).affine_inverse() * actor.world_pose(_finger).origin * 0.65
	frame_grip.origin = Vector3(0, 0.055, 0.26) - frame_grip.basis * finger
	# During recovery the blended shoulders can put the rifle beyond arm reach.
	# Move the held assembly inward before solving either hand.
	if grip_weight == 1.0:
		var gun := actor.weapon.global_transform
		# (the arms stay where they are while the rifle is moved in: each
		# shoulder and its reach measured once, not on every pass)
		var shoulders: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var reaches: Array[float] = [0.0, 0.0]
		for side in 2:
			var shoulder := actor.world_pose(_arm[side]).origin
			var elbow := actor.world_pose(_forearm[side]).origin
			var wrist := actor.world_pose(_hand[side]).origin
			shoulders[side] = shoulder
			reaches[side] = shoulder.distance_to(elbow) + elbow.distance_to(wrist) - 0.008
		for iteration in 3:
			for side in 2:
				var shoulder := shoulders[side]
				var reach := reaches[side]
				var goal := (gun * frame_grip).origin if side == 0 else (gun * socket.affine_inverse()).origin
				var delta := goal - shoulder
				if delta.length() > reach: gun.origin += shoulder + delta.normalized() * reach - goal
		var hand_goal := gun * socket.affine_inverse()
		actor.solve_limb_at(_arm[1], _forearm[1], _hand[1], hand_goal.origin, actor.global_basis * Vector3(1, -0.5, 0.2))
		actor.weapon.global_transform = actor.world_pose(_hand[1]) * socket
	# Keep the captured grip through locomotion blends; actions release it gradually.
	var hand := actor.world_pose(_hand[0])
	var grip := hand.interpolate_with(actor.weapon.global_transform * frame_grip, grip_weight)
	var pole := actor.world_pose(_forearm[0]).origin - actor.world_pose(_arm[0]).origin
	actor.solve_limb_at(_arm[0], _forearm[0], _hand[0], grip.origin, pole)
	hand = actor.world_pose(_hand[0])
	hand.basis = grip.basis
	actor.set_world(_hand[0], hand)

func advance_prone(dt: float, velocity := Vector3.ZERO, act := Soldier.Act.IDLE, progress := 0.0) -> void:
	if not actor.native_clips.has_animation(PRONE_PACK + "Prone_Idle"):
		_legacy_prone(dt)
		return
	var entry := PRONE_PACK + "Crouch_To_Prone" if actor.native_clips.has_animation(PRONE_PACK + "Crouch_To_Prone") else PRONE_CLIP
	var entry_length := actor.native_clips.get_animation(entry).length
	# A dive is over in half a second: the lie-down keeps pace with the body hitting
	# the ground instead of kneeling slowly after he has already landed.
	prone_time += dt * (maxf(1.0, entry_length * 0.85 / Soldier.DIVE_SECONDS) if act == Soldier.Act.DIVE else 1.0)
	var moving := velocity.length() > 0.1
	var backwards := velocity.z > 0.1
	var motion := "Prone_Idle"
	if moving:
		motion = "Moving_Backward_In_Prone_Position" if backwards else "Prone_Forward"
		if backwards and (not prone_moving or (prone_clip.ends_with("Prone_Backwards_Start") and prone_clock < actor.native_clips.get_animation(prone_clip).length)) and actor.native_clips.has_animation(PRONE_PACK + "Prone_Backwards_Start"):
			motion = "Prone_Backwards_Start"
	elif prone_moving:
		motion = "Prone_Backwards_Stop" if prone_backwards else "Prone_Forward_Stop"
	elif prone_clip.ends_with("_Stop") and prone_clock < actor.native_clips.get_animation(prone_clip).length:
		motion = prone_clip.trim_prefix(PRONE_PACK)
	elif act == Soldier.Act.RELOAD:
		motion = "Prone_Reloading"
	elif act == Soldier.Act.SHOOT:
		motion = "Prone_Firing_Rifle"
	if not actor.native_clips.has_animation(PRONE_PACK + motion): motion = "Prone_Idle"
	var clip := PRONE_PACK + motion
	if prone_time < entry_length: clip = entry
	if clip != prone_clip:
		actor._begin_pose(10 if clip == entry else 30 + PRONE_MOTIONS.find(motion))
		prone_clip = clip
		prone_clock = 0.0
	var animation := actor.native_clips.get_animation(clip)
	var rate := 1.0
	if moving and clip != entry:
		var travel: Vector3 = animation.get_meta("root_travel", Vector3.ZERO)
		if travel.length() > 0.01: rate = clampf(velocity.length() * animation.length / travel.length(), 0.2, 3.0)
	prone_clock += dt * rate
	var sample := fmod(prone_clock, animation.length) if animation.loop_mode != Animation.LOOP_NONE else minf(prone_clock, animation.length)
	if clip == entry: sample = minf(prone_time, entry_length)
	elif motion == "Prone_Reloading": sample = clampf(progress, 0.0, 1.0) * animation.length
	actor.play_native(clip)
	actor.native_player.seek(sample, true)
	actor._blend_pose(dt)
	actor._apply_hit(dt)
	actor.apply_native_recoil(dt, actor.native_socket)
	actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
	if clip != entry and motion in ["Prone_Idle", "Prone_Firing_Rifle"]:
		socket = actor.native_socket
		_hold_rifle(smoothstep(0.0, actor._transition_duration, actor._transition_time))
	actor.weapon.visible = true
	# shortcut: prone magazine events reuse standing timing until the new reload is calibrated.
	actor.magazine.update(progress * actor.native_clips.get_animation(PACK + "reloading").length, motion == "Prone_Reloading")
	actor.last_velocity = actor.global_basis * velocity
	prone_moving = moving
	prone_backwards = backwards if moving else prone_backwards
	state = motion

func recover_prone(dt: float, speed := 0.0) -> bool:
	var clip := "mixamo_transition__Rifle_Prone_To_Kneel"
	if actor.native_clips.has_animation(PRONE_PACK + "Prone_To_Crouch_Transition"): clip = PRONE_PACK + "Prone_To_Crouch_Transition"
	if not actor.native_clips.has_animation(clip):
		prone_clip = ""
		return false
	var animation := actor.native_clips.get_animation(clip)
	if prone_recovery >= animation.length:
		prone_clip = ""
		prone_recovery = 0.0
		return false
	prone_clip = clip
	actor._begin_pose(38)
	# Getting up to move off, he is on his feet in a few steps: the rise hurries with
	# his pace so it never drags along the ground behind him.
	prone_recovery += dt * (1.0 + clampf(speed, 0.0, 3.0) * 1.2)
	actor.play_native(clip)
	actor.native_player.seek(minf(prone_recovery, animation.length), true)
	actor._blend_pose(dt)
	actor._apply_hit(dt)
	actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
	actor.weapon.visible = true
	state = "Prone recovery"
	return true

func _legacy_prone(dt: float) -> void:
	action = ""
	state = "Prone"
	prone_time += dt
	var length := actor.native_clips.get_animation(PRONE_CLIP).length
	actor.play_native(PRONE_CLIP)
	actor.native_player.seek(minf(prone_time, length), true)
	actor._blend_pose(dt)
	actor._apply_hit(dt)
	actor.apply_native_recoil(dt, actor.native_socket)
	actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
	var hand := actor.joint("LeftHand")
	var grip := hand
	grip.origin += actor.weapon.global_basis.y * 0.065 * smoothstep(length - 0.3, length, prone_time)
	var pole := actor.joint("LeftForeArm").origin - actor.joint("LeftArm").origin
	actor.solve_limb("LeftArm", "LeftForeArm", "LeftHand", grip.origin, pole)
	hand = actor.joint("LeftHand")
	hand.basis = grip.basis
	actor.set_world(int(actor.bones["LeftHand"]), hand)
	actor.weapon.visible = true
	actor.magazine.update(0.0, false)
	actor.last_velocity = Vector3.ZERO

func reload_in_place(progress: float) -> void:
	# Low cover and prone reloads keep the firing shoulder and grounded body.
	var seconds := clampf(progress, 0.0, 1.0) * actor.native_clips.get_animation(PACK + "reloading").length
	var hand := actor.joint("LeftHand")
	var fingers := actor.joint("LeftHandMiddle1").origin - hand.origin
	var magwell := actor.weapon.global_transform * Vector3(0, -0.035, 0.145) - fingers
	var pouch := actor.joint("Hips").origin + actor.global_basis * Vector3(-0.19, 0.12, -0.12)
	var reach := smoothstep(0.0, 0.25, seconds) * (1.0 - smoothstep(2.1, 2.55, seconds))
	var stow := smoothstep(0.4, 0.75, seconds) * (1.0 - smoothstep(1.12, 1.85, seconds))
	var target := hand.origin.lerp(magwell.lerp(pouch, stow), reach)
	actor.solve_limb("LeftArm", "LeftForeArm", "LeftHand", target, actor.global_basis * Vector3(-1, -0.3, 0.1))
	actor.magazine.update(seconds, true)

func overlay_reload(progress: float) -> void:
	# Preserve the grounded crouch; only the captured upper body handles the rifle.
	for i in poses.size(): poses[i] = actor.skeleton.get_bone_pose(i)
	var previous_weapon := actor.weapon.global_transform
	var clip := PACK + "reloading"
	var length := actor.native_clips.get_animation(clip).length
	action = "reloading"
	action_time = clampf(progress, 0.0, 1.0) * length
	var weight := minf(smoothstep(0.0, 0.18, action_time), 1.0 - smoothstep(length - 0.22, length, action_time))
	_sample("reloading", action_time)
	var action_hips := actor.skeleton.get_bone_pose(int(actor.bones["Hips"])).basis
	for i in poses.size():
		var target := actor.skeleton.get_bone_pose(i)
		if i == int(actor.bones["Spine"]):
			target.basis = poses[int(actor.bones["Hips"])].basis.inverse() * action_hips * target.basis
		actor.skeleton.set_bone_pose(i, poses[i].interpolate_with(target, weight) if upper[i] else poses[i])
	var reload_socket: Transform3D = actor.native_sockets.get(clip, actor.native_socket)
	actor.weapon.global_transform = previous_weapon.interpolate_with(actor.joint("RightHand") * reload_socket, weight)
	actor.magazine.update(action_time, true)

func _contacts(speed: float, dt: float) -> void:
	var goals: Array[Vector3] = []
	var poles: Array[Vector3] = []
	var lower_pelvis := 0.0
	var follow := 1.0 - exp(-16.0 * dt)
	var yaw := actor.global_rotation.y
	if speed > 0.25 or actor._transition_time < actor._transition_duration:
		pivot_foot = -1
	for side in 2:
		var ankle := actor.world_pose(_foot[side])
		# Running rolls over the forefoot instead of pinning the ankle in space.
		var forefoot := clampf((speed - 1.4) / 2.0, 0.0, 1.0)
		var toe := actor.world_pose(_toe[side]).origin
		# Preserve diagonal toe contact while the ankle rolls over it.
		var support := ankle.origin.lerp(toe, lerpf(forefoot, 1.0, diagonal_weight * (1.0 - crouch_weight)))
		var support_speed := Vector2(support.x - previous_support[side].x, support.z - previous_support[side].z).length() / maxf(dt, 0.001) if contacts_sampled else 0.0
		previous_support[side] = support
		var foot: Dictionary = actor.feet[side]
		var sole_height: float = _sole[side]
		var lift := ankle.origin.y - actor.global_position.y - sole_height
		var toe_lift: float = toe.y - actor.global_position.y - _toe_rest[side]
		var support_lift := lerpf(lift, toe_lift, forefoot)
		var stance := 1.0 - smoothstep(0.015, 0.12, lift)
		var idle := 1.0 - smoothstep(0.05, 0.35, speed)
		contact_weights[side] = lerpf(contact_weights[side], maxf(stance, idle * crouch_weight), follow)
		if actor._transition_time < actor._transition_duration:
			foot.locked = false
			plant_ready[side] = true
		elif idle > 0.0:
			if not foot.locked:
				plant_yaw[side] = yaw
				foot.point = support + Vector3(contact_offsets[side].x, 0, contact_offsets[side].z)
			foot.locked = true
		elif support_lift > 0.065:
			foot.locked = false
			plant_ready[side] = true
		# A low swing foot is not planted until its world motion slows near landing.
		elif plant_ready[side] and ((support_lift < 0.025 and support_speed < maxf(0.8, speed * 0.75)) or (diagonal_weight > 0.99 and toe_lift < 0.005)):
			# Plant the corrected foot where it is, not the raw clip underneath its release offset.
			plant_yaw[side] = yaw
			foot.point = support + Vector3(contact_offsets[side].x, 0, contact_offsets[side].z)
			foot.locked = true
			plant_ready[side] = false
			# The retained correction already reaches this anchor.
			plant_weights[side] = 1.0
		# Earlier diagonal toe contact needs more travel before stretch release.
		var separation := Vector2(support.x - foot.point.x, support.z - foot.point.z).length()
		# On a standing turn, replant one boot before the hips pull the other
		# across it. Keep the supporting boot on its world-space contact.
		var pivot_lift := 0.0
		if pivot_foot == -1 and speed <= 0.25 and foot.locked and separation > 0.14 and absf(angle_difference(plant_yaw[side], yaw)) > PI / 12.0:
			pivot_foot = side
			pivot_time = 0.0
			pivot_from = foot.point
		if pivot_foot == side:
			pivot_time = minf(1.0, pivot_time + dt / 0.17)
			foot.point = pivot_from.lerp(support, smoothstep(0.0, 1.0, pivot_time))
			pivot_lift = 0.055 * sin(PI * pivot_time)
			if pivot_time >= 1.0:
				plant_yaw[side] = yaw
				pivot_foot = -1
		if idle == 0.0 and separation > lerpf(0.28, 0.40, diagonal_weight): foot.locked = false
		if crouch_weight > 0.5 and idle == 0.0 and foot.locked:
			var hip2 := actor.world_pose(_upleg[side]).origin
			var knee2 := actor.world_pose(_leg[side]).origin
			var reach := hip2.distance_to(knee2) + knee2.distance_to(ankle.origin)
			var anchor: Vector3 = foot.point
			anchor.y = ankle.origin.y
			# Lift off before the planted leg reaches full extension during a reversal.
			if hip2.distance_to(anchor) > reach * 0.94: foot.locked = false

		plant_weights[side] = move_toward(plant_weights[side], 1.0 if foot.locked else 0.0, dt * 12.0)
		var goal := ankle.origin
		# Keep planted support fixed until release rather than sliding toward the next pose.
		goal.x += (foot.point.x - support.x) * plant_weights[side]
		goal.z += (foot.point.z - support.z) * plant_weights[side]
		var floor_y: float = actor.ground_height.call(goal) if actor.ground_height.is_valid() else actor.ground_y
		# Keep a fast swing clear of the ground before it decelerates into contact.
		var swing_clearance := 0.045 * smoothstep(maxf(0.8, speed * 0.75), maxf(1.4, speed * 1.5), support_speed) if not foot.locked else 0.0
		goal.y = floor_y + sole_height + pivot_lift + maxf(lift, swing_clearance) * (1.0 - idle * crouch_weight)
		var offset: Vector3 = (goal - ankle.origin)
		# Follow a planted toe quickly; ease released feet back to the authored swing.
		var correction_speed := lerpf(4.0, 6.0, diagonal_weight) if foot.locked else 3.0
		if not foot.locked: correction_speed = lerpf(correction_speed, 1.2, crouch_weight)
		# Bound release distance per pose update so sparse updates do not add a large jump to the swing.
		var correction_step := dt * correction_speed if foot.locked else minf(dt * correction_speed, 0.08)
		var horizontal_offset := Vector2(contact_offsets[side].x, contact_offsets[side].z).move_toward(Vector2(offset.x, offset.z), correction_step)
		contact_offsets[side] = (contact_offsets[side] as Vector3).lerp(offset, follow)
		contact_offsets[side].x = horizontal_offset.x
		contact_offsets[side].z = horizontal_offset.y
		goal = ankle.origin + contact_offsets[side]
		# Ground clearance remains a hard constraint, unlike the contact weight.
		floor_y = actor.ground_height.call(goal) if actor.ground_height.is_valid() else actor.ground_y
		goal.y = maxf(goal.y, floor_y + sole_height)
		var normal: Vector3 = actor.ground_normal.call(goal) if actor.ground_normal.is_valid() else Vector3.UP
		slope_normals[side] = (slope_normals[side] as Vector3).slerp(normal, follow).normalized()
		var hip := actor.world_pose(_upleg[side]).origin
		var knee := actor.world_pose(_leg[side]).origin
		var length := hip.distance_to(knee) + knee.distance_to(ankle.origin) - 0.004
		var horizontal := Vector2(goal.x - hip.x, goal.z - hip.z).length_squared()
		lower_pelvis = maxf(lower_pelvis, hip.y - goal.y - sqrt(maxf(0.01, length * length - horizontal)))
		goals.append(goal)
		var pole := knee - hip
		if crouch_weight > 0.0:
			pole = actor.global_basis * Vector3(-0.15 if side == 0 else 0.15, 0, -1)
		poles.append(pole)
	pelvis_drop = move_toward(pelvis_drop, minf(lower_pelvis, 0.25), dt * 0.4) if crouch_weight > 0.5 else lerpf(pelvis_drop, minf(lower_pelvis, 0.25), follow)
	var pelvis := actor.world_pose(_hips)
	pelvis.origin.y -= pelvis_drop
	actor.set_world(_hips, pelvis)
	for side in 2:
		var before := actor.world_pose(_foot[side])
		actor.solve_limb_at(_upleg[side], _leg[side], _foot[side], goals[side], poles[side])
		var ankle := actor.world_pose(_foot[side])
		# Apply the slope to the authored toe-off rotation, not a replacement
		# rest pose. Fade it through the contact phase rather than flipping it.
		var tilt := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, slope_normals[side]), contact_weights[side])
		# A stopped crouch plants both soles instead of freezing a lifted swing foot.
		var flat_weight := (1.0 - smoothstep(0.05, 0.35, speed)) * crouch_weight
		var foot_basis := before.basis.slerp(actor.global_basis * actor.target_rest[_foot[side]].basis, flat_weight)
		ankle.basis = Basis(tilt) * foot_basis
		actor.set_world(_foot[side], ankle)
		var toe_index := _toe[side]
		var toe_rotation := actor.skeleton.get_bone_pose_rotation(toe_index)
		actor.skeleton.set_bone_pose_rotation(toe_index, toe_rotation.slerp(actor.skeleton.get_bone_rest(toe_index).basis.get_rotation_quaternion(), flat_weight))
		var correction := ankle.origin - before.origin
		if contacts_sampled and correction.distance_to(previous_corrections[side]) > max_contact_change:
			max_contact_change = correction.distance_to(previous_corrections[side])
			worst_contact_time = elapsed
		previous_corrections[side] = correction
	contacts_sampled = true
