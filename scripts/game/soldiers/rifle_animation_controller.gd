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
var crouch_blends := PackedFloat64Array([1, 0, 0, 0, 0, 0, 0, 0])
var crouch_strides: Array[float] = []
var crouch_offsets: Array[float] = []
const LOCOMOTION := ["rifle_aiming_idle", "walking", "rifle_run", "walking_backwards", "run_backwards", "strafe_left", "strafe_right"]
static var foot_path_cache := {}
var foot_paths := {}
# A clip's bone poses sampled once per character model (PoseClip), so a man's
# pose is a few table reads and blends. Seeking the AnimationPlayer (and an
# AnimationTree for blends) for every clip he mixed cost some 2 ms a man, and
# a battle poses a dozen men a frame.
static var _bakes := {}  # model asset -> {clip: PoseClip}
static var _setups := {}  # model asset -> what setup() measures by seeking clips
const CLIP_FPS := 30.0  # the captures' own rate
var _clips := {}  # clip -> PoseClip, this man's shortcut into _bakes
# His pose is worked out here (ManPose, native) and given to his skeleton once
# it's whole: the clips mixed, his boots planted, his hands on the rifle.
var _pose := ManPose.new()
var blend_weights := PackedFloat64Array([1, 0, 0, 0, 0, 0, 0])
var actor: SkinnedRifleman
var phase := 0.0
var elapsed := 0.0
var crouch_weight := 0.0
var stance_crouched := false
var stance_clock := 10.0
var crouch_drop := 0.0
var _crouch_phase := INF
var _crouch_transform := Transform3D.IDENTITY
var action := ""
var action_time := 0.0
var action_weight := 0.0
var state := "Idle"
var upper: Array[bool] = []
var phase_offsets := {}
var stride_lengths := {}
var blend_velocity := Vector3.ZERO
var diagonal_weight := 0.0
var socket := Transform3D.IDENTITY
var support_grip := Transform3D.IDENTITY
var jump_count := 0
var jump_launch_speed := 0.0
var jump_landing_time := -1.0
var reload_count := 0
## The most a foot's correction has changed from one pose to the next.
var max_contact_change: float:
	get: return _pose.most_change()
	set(change): _pose.set_most_change(change)
## The boot he is moving round as he turns on the spot (0 the left), or -1.
var pivot_foot: int:
	get: return _pose.pivot()
## Whether each boot may be planted when it next comes down, and how firmly
## each is held where it was.
var plant_ready: Array[bool]:
	get: return _pose.ready()
var plant_weights: Array:
	get: return Array(_pose.planted())
	set(weights): _pose.set_planted(PackedFloat64Array(weights))

func setup(character: SkinnedRifleman) -> void:
	actor = character
	_pose.setup(actor.skeleton, actor.bones, actor.target_rest)
	upper.resize(actor.skeleton.get_bone_count())
	for i in upper.size():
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
		# walks, runs or sidesteps up close, crouches, lies down or reloads)
		var common: Array[String] = [PACK + "reloading", "mixamo_activities__Rifle_Stand_To_Kneel", "mixamo_activities__Rifle_Kneel_To_Stand"]
		for clip: String in LOCOMOTION: common.append(PACK + clip)
		if has_crouch_pack:
			for direction: Variant in CROUCH_DIRECTIONS: common.append(CROUCH_PACK + direction)
		for motion: String in PRONE_MOTIONS: common.append(PRONE_PACK + motion)
		common.append_array([PRONE_PACK + "Crouch_To_Prone", PRONE_PACK + "Prone_To_Crouch_Transition"])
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
	for clip: String in LOCOMOTION:
		_pose.add_gait(_clip(PACK + clip), float(phase_offsets.get(clip, 0.0)), foot_paths[clip])
	if has_crouch_pack:
		for i in CROUCH_DIRECTIONS.size():
			_pose.add_crouch(_clip(CROUCH_PACK + CROUCH_DIRECTIONS[i]), crouch_offsets[i])
	_sample("rifle_aiming_idle", 0.0)

func _blend_foot_paths() -> void:
	# Fully crouched legs replace this standing pose below.
	if crouch_weight == 1.0 or diagonal_weight == 0.0: return
	_pose.follow_paths(blend_weights, phase, elapsed, diagonal_weight)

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
	_pose.lift_feet(true)
	for foot: Variant in actor.feet: foot.locked = false

func _sample(clip: String, seconds: float) -> void:
	actor.play_native(PACK + clip)
	actor.native_player.seek(seconds, true)


## Every bone's pose through one of the captured clips.
func _clip(clip: String) -> PoseClip:
	var baked: PoseClip = _clips.get(clip)
	if baked != null:
		return baked
	var shared: Dictionary = _bakes.get_or_add(actor.model_asset, {})
	baked = shared.get(clip)
	if baked == null:
		baked = PoseClip.new()
		var animation := actor.native_clips.get_animation(clip)
		baked.length = animation.length
		baked.frames = maxi(1, ceili(animation.length * CLIP_FPS))
		baked.bones = actor.skeleton.get_bone_count()
		# (the skeleton is posed again by whoever asked for the clip)
		for frame in baked.frames + 1:
			actor.play_native(clip)
			actor.native_player.seek(animation.length * frame / baked.frames, true)
			baked.add_frame(actor.skeleton)
		shared[clip] = baked
	_clips[clip] = baked
	return baked


func advance(dt: float, velocity: Vector3, crouching: bool, grounded: bool, reload_progress := -1.0) -> void:
	if actor.dead:
		if is_instance_valid(actor.ragdoll): actor.ragdoll.draw()
		return
	if crouching != stance_crouched:
		stance_crouched = crouching
		stance_clock = 0.0
		_pose.hold_stance(actor.skeleton)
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
	_pose.begin(actor.global_transform, actor.skeleton.global_transform)
	_pose.walk(blend_weights, phase, elapsed)
	_blend_foot_paths()
	state = "Run" if run > 0.5 else ("Move" if speed > 0.1 else "Idle")
	if crouch_weight > 0.0:
		if has_crouch_pack:
			# Adjacent clips share a gait phase; never turn a forward step sideways.
			if speed > 0.05: crouch_direction = fposmod(atan2(blend_velocity.x, -blend_velocity.z), TAU) / (PI / 4.0)
			var direction := crouch_direction
			var first := int(direction) % 8
			var second := (first + 1) % 8
			var weight := direction - floorf(direction)
			if speed > 0.05:
				crouch_phase += dt * speed / lerpf(crouch_strides[first], crouch_strides[second], weight)
			for index in 8:
				var target := (1.0 - weight if index == first else (weight if index == second else 0.0))
				crouch_blends[index] = lerpf(crouch_blends[index], target, 1.0 - exp(-6.0 * dt))
			_pose.walk_crouched(crouch_blends, crouch_phase)
		else:
			# A stopped crouch keeps its captured phase; reuse only the pre-contact local pose.
			if _crouch_phase != phase or _crouch_transform != actor.global_transform:
				actor.source.player.play("crouch", 0.0)
				actor.source._clip = "crouch"
				var length := actor.source.player.get_animation("crouch").length
				actor.source.player.seek(fmod(phase, 1.0) * length, true)
				actor.source.advance(0.0, speed, "crouch")
				actor._retarget_source(upper)
				_pose.take_crouch(actor.skeleton)
				_crouch_phase = phase
				_crouch_transform = actor.global_transform
		# He keeps the crouch's pelvis and legs, and the walk's directional aim.
		_pose.blend_crouch(crouch_weight)
		state = "Crouch walk" if speed > 0.1 else "Crouch"
	var stance_clip := "mixamo_activities__Rifle_Stand_To_Kneel" if crouching else "mixamo_activities__Rifle_Kneel_To_Stand"
	if grounded and actor.native_clips.has_animation(stance_clip):
		var stance_length := actor.native_clips.get_animation(stance_clip).length
		var stance_weight := 1.0 - smoothstep(0.05, 0.35, speed)
		if not crouching: stance_weight *= 1.0 - smoothstep(stance_length - 0.12, stance_length, stance_clock)
		if stance_weight > 0.0:
			_pose.change_stance(_clip(stance_clip), stance_clock, stance_weight)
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
		action_weight = minf(smoothstep(0.0, 0.18, t), 1.0 - smoothstep(length - 0.22, length, t))
		if action == "reloading":
			_pose.reload(_clip(action_clip), t, action_weight)
		elif action == "rifle_jump":
			action_weight = smoothstep(0.0, 0.08, action_time) * (1.0 - smoothstep(0.0, 0.18, maxf(jump_landing_time, 0.0)))
			# The collision body supplies jump height, avoiding double root lift.
			_pose.act(_clip(action_clip), t, action_weight, 2 if grounded and action_clip == JUMP_CLIP else 1)
		else:
			_pose.act(_clip(action_clip), t, action_weight, 0)
		target_socket = actor.native_socket.interpolate_with(actor.native_sockets.get(PACK + action, actor.native_socket), action_weight)
		state = "Reload" if action == "reloading" else "Jump"
		if (action == "rifle_jump" and jump_landing_time >= 0.18) or (action != "rifle_jump" and action_time >= length):
			action = ""
			action_weight = 0.0
	actor.working = _pose
	actor._blend_pose(dt)
	# Settle into cover at rest; retain the authored leg clearance while walking.
	var cover_drop := maxf(0.12, actor.joint("Hips").origin.y - actor.global_position.y - 0.62)
	var settle := cover_drop * crouch_weight * (1.0 - smoothstep(0.05, 0.35, Vector2(velocity.x, velocity.z).length()))
	crouch_drop = move_toward(crouch_drop, settle, dt * 0.4)
	if crouch_drop > 0.0:
		_pose.sink(crouch_drop)
	actor.rock_pelvis(phase)
	if grounded and action != "rifle_jump":
		var changing := actor._transition_time < actor._transition_duration
		_pose.plant(speed, dt, crouch_weight, diagonal_weight, changing, actor.feet, actor.ground_height, actor.ground_normal, actor.ground_y)
	else:
		_pose.lift_feet(false)
		for foot: Variant in actor.feet: foot.locked = false
	actor._apply_hit(dt)
	socket = socket.interpolate_with(target_socket, 1.0 - exp(-20.0 * dt))
	if actor._transition_time < actor._transition_duration:
		var right_hand := actor.joint("RightHand")
		var weight := smoothstep(0.0, actor._transition_duration, actor._transition_time)
		right_hand.basis = actor._transition_gun.slerp((right_hand * socket).basis, weight) * socket.basis.inverse()
		actor.set_world(int(actor.bones["RightHand"]), right_hand)
	actor.apply_native_recoil(dt, socket)
	actor.weapon.global_transform = actor.joint("RightHand") * socket
	var grip_weight := 1.0 if action == "rifle_jump" else 1.0 - action_weight
	# After a hands-free action the support hand meets the rifle as it leaves the sling.
	if actor.weapon_stowed: grip_weight = 0.0
	elif actor.equip_fraction < 1.0: grip_weight *= smoothstep(0.0, 1.0, actor.equip_fraction)
	# Rising from prone needs the supporting hand to leave the ground before regripping.
	if actor._transition_from_prone: grip_weight *= smoothstep(0.0, actor._transition_duration, actor._transition_time)
	_hold_on(grip_weight * (1.0 - actor.flinch.clutching()))
	actor.clutch_wound()
	_give_pose()
	actor.weapon.visible = true
	actor.magazine.update(action_time, action == "reloading")
	actor.last_velocity = actor.global_basis * velocity

## A clip's pose begun on, for the whole of him.
func _play(clip: String, seconds: float) -> void:
	_pose.begin(actor.global_transform, actor.skeleton.global_transform)
	_pose.play(_clip(clip), seconds)
	actor.working = _pose

## Both hands on the rifle in the pose being worked out.
func _hold_on(grip_weight: float) -> void:
	actor.weapon.global_transform = _pose.hold(actor.weapon.global_transform, socket, support_grip.basis, actor.support_at, grip_weight)

## The pose is worked out: his skeleton takes it.
func _give_pose() -> void:
	actor.working = null
	var skeleton := actor.skeleton
	var positions := _pose.positions()
	var turns := _pose.turns()
	for i in positions.size():
		var turn := turns[i]
		skeleton.set_bone_pose_position(i, positions[i])
		skeleton.set_bone_pose_rotation(i, Quaternion(turn.x, turn.y, turn.z, turn.w))

## Both hands on the rifle, in whatever pose he has just been put in.
func _hold_rifle(grip_weight: float) -> void:
	_pose.begin(actor.global_transform, actor.skeleton.global_transform)
	var skeleton := actor.skeleton
	var positions := PackedVector3Array()
	var turns := PackedVector4Array()
	for i in upper.size():
		var turn := skeleton.get_bone_pose_rotation(i)
		positions.append(skeleton.get_bone_pose_position(i))
		turns.append(Vector4(turn.x, turn.y, turn.z, turn.w))
	_pose.take(positions, turns)
	_hold_on(grip_weight)
	_give_pose()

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
	_play(clip, sample)
	actor._blend_pose(dt)
	actor._apply_hit(dt)
	actor.apply_native_recoil(dt, actor.native_socket)
	actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
	if clip != entry and motion in ["Prone_Idle", "Prone_Firing_Rifle"]:
		socket = actor.native_socket
		_hold_on(smoothstep(0.0, actor._transition_duration, actor._transition_time) * (1.0 - actor.flinch.clutching()))
		actor.clutch_wound()
	_give_pose()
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
	_play(clip, minf(prone_recovery, animation.length))
	actor._blend_pose(dt)
	actor._apply_hit(dt)
	actor.weapon.global_transform = actor.joint("RightHand") * actor.native_socket
	_give_pose()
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
	var held: Array[Transform3D] = []
	for i in upper.size(): held.append(actor.skeleton.get_bone_pose(i))
	var previous_weapon := actor.weapon.global_transform
	var clip := PACK + "reloading"
	var length := actor.native_clips.get_animation(clip).length
	action = "reloading"
	action_time = clampf(progress, 0.0, 1.0) * length
	var weight := minf(smoothstep(0.0, 0.18, action_time), 1.0 - smoothstep(length - 0.22, length, action_time))
	_sample("reloading", action_time)
	var action_hips := actor.skeleton.get_bone_pose(int(actor.bones["Hips"])).basis
	for i in upper.size():
		var target := actor.skeleton.get_bone_pose(i)
		if i == int(actor.bones["Spine"]):
			target.basis = held[int(actor.bones["Hips"])].basis.inverse() * action_hips * target.basis
		actor.skeleton.set_bone_pose(i, held[i].interpolate_with(target, weight) if upper[i] else held[i])
	var reload_socket: Transform3D = actor.native_sockets.get(clip, actor.native_socket)
	actor.weapon.global_transform = previous_weapon.interpolate_with(actor.joint("RightHand") * reload_socket, weight)
	actor.magazine.update(action_time, true)
