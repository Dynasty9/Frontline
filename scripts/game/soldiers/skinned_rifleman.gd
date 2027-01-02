class_name SkinnedRifleman
extends Node3D
## Retarget in rest space, then satisfy contacts on the receiving body. Mesh
## weights and bone lengths stay authored; only the pelvis translates.

const Assets := preload("res://scripts/autoload/infantry_assets.gd")
const RifleMagazine := preload("res://scripts/game/soldiers/rifle_magazine.gd")
const SoldierLevels := preload("res://scripts/game/soldiers/soldier_levels.gd")

## A man's limbs and what he carries as he was last posed (capture_motion).
class MotionFrame:
	var dt := 0.0  # since the pose before it (none: nothing kept)
	var at := Vector3.ZERO
	var skeleton := Transform3D.IDENTITY
	var limbs: Array[Transform3D] = []  # in the skeleton's space
	var weapon := Transform3D.IDENTITY
	var magazine := Transform3D.IDENTITY
	var has_magazine := false
	var tool := Transform3D.IDENTITY
	var has_tool := false

	func _init() -> void:
		limbs.resize(SkinnedRagdoll.PARTS.size())

var model_asset := Assets.SWAT if "--swat-units" in OS.get_cmdline_user_args() or "--swat" in OS.get_cmdline_user_args() else Assets.SOLDIER
var native_player: AnimationPlayer
## Every captured clip, shared by all the men (MixamoClips.libraries): ask this
## what there is. His own player is given only the ones he has played (play_native).
var native_clips: AnimationLibrary
var _native_clip := ""
var native_socket := Transform3D.IDENTITY
var native_support_basis := Basis.IDENTITY
var native_fingers := {}
var native_rifle_arms := {}
var native_hits := {}
var native_hit_clip: Animation
var native_hit_tracks: Array = []
var native_hit_time := INF
var native_hit_strength := 0.0
var native_sockets := {}
var magazine: RifleMagazine
## Whether the source character he is animated from is ever shown itself (the
## motion viewer's source preview): otherwise it comes without its meshes.
static var show_source := false
var source: MocapCharacter
var visual: Node3D
var skeleton: Skeleton3D
var bones := {}
var mapping: Array[int] = []
var corrections: Array[Basis] = []
var target_rest: Array[Transform3D] = []
var weapon: Node3D
var socket := Transform3D.IDENTITY
var support_basis := Basis.IDENTITY
var reaction := ImpactResponse.new()
var flinch := HitReflex.new()
var dead := false
## Down but alive, his body the physics' (fall_wounded): `dead` is set as well,
## since nothing else may pose him, until he's moved or got up (rise).
var fallen := false
## The last round he felt, for the way he goes down if it was the one: [part,
## way it went, when (ms)].
var last_hit := []
var ragdoll: SkinnedRagdoll
var ratio := 1.0
var feet := [{"locked": false, "point": Vector3.ZERO}, {"locked": false, "point": Vector3.ZERO}]
var foot_offsets: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var ground_y := 0.0
var kneel_weight := 0.0
var cover_weight := 0.0
var ground_height: Callable
var ground_normal: Callable
const TRANSITION_SECONDS := 0.24
const FALLEN_POSE := 39  # _pose_mode: as the physics left him
## Where a role's own weapon sits on the character's rifle grip, and where the
## supporting palm goes on it (the character's own carbine: under its handguard).
var prop_at := Vector3.ZERO
var support_at := Vector3(0, 0.055, 0.26)
var _pose_mode := -1
var _transition_duration := TRANSITION_SECONDS
var _transition_time := TRANSITION_SECONDS
var _transition_pose: Array[Transform3D] = []
var _transition_gun := Basis.IDENTITY
var _transition_from_prone := false
var grip_error := 0.0
var max_grip_error := 0.0
var foot_error := 0.0
var last_velocity := Vector3.ZERO
## His limbs as last posed, and how fast each was moving and turning, by part:
## what his ragdoll carries on with (capture_motion).
var motion_poses: Dictionary:
	get:
		_work_out_motion()
		return _motion_poses
var limb_velocity: Dictionary:
	get:
		_work_out_motion()
		return _limb_velocity
var limb_spin: Dictionary:
	get:
		_work_out_motion()
		return _limb_spin
var _motion_poses := {}
var _limb_velocity := {}
var _limb_spin := {}
var _motion_now := MotionFrame.new()
var _motion_before := MotionFrame.new()
var _motion_worked_out := true
var _motion_bones := PackedInt32Array()  # SkinnedRagdoll.PARTS' bones
var _last_position := Vector3.ZERO
var _socket_ready := false
## The pose being worked out for him away from his skeleton, while it is
## (RifleDriver.advance): his joints are read from it and set in it.
var working: ManPose
var procedural_corrections := {}
var recoil := ImpactResponse.new()
var solve_contacts := true
var hold_weapon := true
var _activity_clip := ""
var _activity_clock := 0.0
var grenade_prop: Node3D
var _sling_socket := Transform3D.IDENTITY
var weapon_stowed := false
var equip_time := 1.0
var equip_fraction := 1.0
var _ladder_draw := false
var equip_previous := Transform3D.IDENTITY
var equip_start := Transform3D.IDENTITY
var equip_poses: Array[Transform3D] = []
var shovel: Node3D
var dig_soil: MeshInstance3D
var _dig_last := Vector3.INF
var _dig_loaded := false
var _dig_flying := false
var _dig_velocity := Vector3.ZERO
var ladder: Structure
var ladder_contacts := {}


## The camouflage his uniform is reprinted in ("" leaves the texture's own),
## his webbing's colour (null leaves it black), and where on the pattern he
## was cut from.
var camo_pattern := ""
var camo_gear: Variant = null
var camo_seed := Vector2.ZERO
## What he wears over his uniform, item -> tint (SoldierGear.outfit); none: the
## character as he came, helmet, vest and all.
var worn := {}
var kit: MeshInstance3D
## His side's key colour from afar (Mats.man_key; a negative red: none).
var side_key := Vector3(-1, -1, -1)


func build(clips: Dictionary = MocapCharacter.CLIPS, role_prop: Node3D = null, uniform_tint := Color.WHITE) -> bool:
	if not (build_source(clips) and build_skin(role_prop, uniform_tint)):
		return false
	put_on()
	return true


## The first half of build(): the character his motion is read from. (A man
## coming up close is made a step a frame: see SoldierModel.step.)
func build_source(clips: Dictionary = MocapCharacter.CLIPS) -> bool:
	source = MocapCharacter.new()
	source.drawn = show_source
	add_child(source)
	if not source.build(clips, model_asset == Assets.SWAT):
		return false
	source.visible = false
	return true


## The second half of build(): the character he wears, set to follow the
## source's skeleton.
func build_skin(role_prop: Node3D = null, uniform_tint := Color.WHITE) -> bool:
	if not ResourceLoader.exists(model_asset):
		push_error("Character asset missing: " + model_asset)
		return false
	visual = Assets.scene(model_asset).instantiate()
	add_child(visual)
	visual.rotation.y = PI if model_asset.ends_with(".fbx") else 0.0
	if model_asset.ends_with("Swat.fbx"):
		for mesh in visual.find_children("*", "MeshInstance3D", true, false):
			if not worn.is_empty():
				mesh.mesh = SoldierGear.body_of(mesh.mesh, mesh.skin)
			mesh.mesh = SoldierLevels.of(mesh.mesh)
			for surface: Variant in mesh.mesh.get_surface_count():
				if camo_pattern != "" or camo_gear != null:
					# his uniform reprinted in his side's camouflage (Camo), lit
					# by the light probes like the rest of him (the shared
					# material, made once: no copy of his own is needed)
					mesh.set_surface_override_material(surface, Camo.swat_material(mesh.mesh.surface_get_material(surface), surface, camo_pattern, camo_gear, side_key))
					if not Mats.per_material:
						mesh.set_instance_shader_parameter(&"camo_seed", camo_seed)
					continue
				var material: StandardMaterial3D = mesh.mesh.surface_get_material(surface).duplicate()
				# FBX imports the supplied normal maps with zero strength.
				material.albedo_color *= uniform_tint
				material.normal_scale = 1.0
				material.metallic = 0.0
				material.roughness = 0.85
				material.metallic_specular = 0.25
				# (the same, reading the light probes: a man indoors or under trees takes their shade)
				var skin := LightProbes.skin_material(material)
				skin.set_shader_parameter("man_key", side_key)
				mesh.set_surface_override_material(surface, skin)
			SoldierLevels.cast_through_lighter(mesh)

	skeleton = visual.find_children("*", "Skeleton3D", true, false)[0]
	MocapCharacter.still_unless_posed(skeleton)
	for player in visual.find_children("*", "AnimationPlayer", true, false):
		player.free()
	for i in skeleton.get_bone_count():
		var bone_name := String(skeleton.get_bone_name(i)).replace("mixamorig_", "").replace("mixamorig:", "")
		bones[bone_name] = i
		var src := source.skeleton.find_bone(bone_name)
		mapping.append(src)
		var rest := global_transform.affine_inverse() * skeleton.global_transform * skeleton.get_bone_global_rest(i)
		rest.basis = rest.basis.orthonormalized()
		target_rest.append(rest)
		var correction := Basis.IDENTITY
		if src >= 0:
			var sr := global_transform.affine_inverse() * source.skeleton.global_transform * source.skeleton.get_bone_global_rest(src)
			correction = sr.basis.orthonormalized().inverse() * rest.basis
		corrections.append(correction)
	ratio = target_rest[int(bones["Hips"])].origin.y / source.skeleton.get_bone_global_rest(int(source.bone_map["Hips"])).origin.y
	if model_asset.ends_with("Swat.fbx"):
		var source_hip := source.global_transform.affine_inverse() * source.skeleton.global_transform * source.skeleton.get_bone_global_rest(int(source.bone_map["Hips"]))
		ratio = target_rest[int(bones["Hips"])].origin.y / source_hip.origin.y
	weapon = source.weapon
	weapon.reparent(self)
	weapon.visible = true
	magazine = RifleMagazine.new()
	if role_prop:
		# Keep each role’s own prop on the same animated grip.
		for imported in weapon.find_children("*", "MeshInstance3D", true, false):
			imported.hide()
		var grip := Node3D.new()
		weapon.add_child(grip)
		grip.rotation.y = PI
		grip.position = prop_at
		for part in role_prop.get_children():
			if part is MeshInstance3D and not part.is_queued_for_deletion():
				part.reparent(grip, false)
	else:
		magazine.setup(self)
	_last_position = global_position
	if OS.has_environment("FL_DEBUG_MOCAP"):
		print("SKINNED_RIFLEMAN bones=%d height_ratio=%.3f" % [bones.size(), ratio])
	return true


## Puts what he wears on him (worn), once build_skin has made him.
func put_on() -> void:
	if worn.is_empty() or kit != null:
		return
	for mesh: Node in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.name != &"ShadowProxy":
			kit = SoldierGear.dress(mesh as MeshInstance3D, worn, side_key)
			return


func pose(dt: float, speed: float, clip := "") -> void:
	if dead:
		if is_instance_valid(ragdoll):
			ragdoll.draw()
		return
	_begin_pose(0)
	if magazine != null: magazine.update(0.0, false)
	weapon.visible = true
	last_velocity = (global_position - _last_position) / maxf(dt, 0.001)
	_last_position = global_position
	source.advance(dt, speed, clip)
	_retarget_source()
	_apply_hit(dt)
	_blend_pose(dt)
	if solve_contacts:
		_ground_feet(speed, dt)
	weapon.visible = hold_weapon
	if hold_weapon:
		_seat_weapon(dt)


func _retarget_source(upper_body: Array[bool] = []) -> void:
	for i in skeleton.get_bone_count():
		if not upper_body.is_empty() and upper_body[i]: continue
		skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)
	for i in skeleton.get_bone_count():
		if not upper_body.is_empty() and upper_body[i]: continue
		if mapping[i] < 0:
			continue
		var src := source.skeleton.global_transform * source.skeleton.get_bone_global_pose(mapping[i])
		var current := world_pose(i)
		current.basis = src.basis.orthonormalized() * corrections[i]
		if i == int(bones["Hips"]):
			current.origin = global_position + (src.origin - source.global_position) * ratio
		set_world(i, current)


func world_pose(index: int) -> Transform3D:
	if working != null: return working.joint(index)
	var p := skeleton.global_transform * skeleton.get_bone_global_pose(index)
	p.basis = p.basis.orthonormalized()
	return p


func set_world(index: int, p: Transform3D) -> void:
	if working != null:
		working.set_joint(index, p)
		return
	var local := skeleton.global_transform.affine_inverse() * p
	local.basis = local.basis.orthonormalized()
	skeleton.set_bone_global_pose(index, local)


func joint(nm: String) -> Transform3D:
	return world_pose(int(bones[nm]))


## Analytic two-bone IK retains both lengths and the authored bend plane.
func solve_limb(a: String, b: String, c: String, goal: Vector3, pole: Vector3) -> void:
	var ia: int = bones[a]
	var ib: int = bones[b]
	var ic: int = bones[c]
	var pa := world_pose(ia)
	var pb := world_pose(ib)
	var pc := world_pose(ic)
	var upper := pa.origin.distance_to(pb.origin)
	var lower := pb.origin.distance_to(pc.origin)
	var offset := goal - pa.origin
	var distance := clampf(offset.length(), absf(upper - lower) + 0.001, upper + lower - 0.001)
	var axis := offset.normalized()
	var bend := pole - axis * pole.dot(axis)
	if bend.length_squared() < 0.001:
		bend = Vector3.RIGHT - axis * axis.x
	bend = bend.normalized()
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var elbow := pa.origin + axis * along + bend * sqrt(maxf(0.0, upper * upper - along * along))
	pa.basis = Basis(Quaternion((pb.origin - pa.origin).normalized(), (elbow - pa.origin).normalized())) * pa.basis
	set_world(ia, pa)
	pb = world_pose(ib)
	var endpoint := world_pose(ic)
	pb.basis = Basis(Quaternion((endpoint.origin - pb.origin).normalized(), (goal - pb.origin).normalized())) * pb.basis
	set_world(ib, pb)
	endpoint = world_pose(ic)
	endpoint.basis = pc.basis
	set_world(ic, endpoint)


func _ground_feet(speed: float, dt: float) -> void:
	var goals: Array[Vector3] = []
	var lower_pelvis := 0.0
	for side in 2:
		var prefix := "Left" if side == 0 else "Right"
		var ankle := joint(prefix + "Foot")
		var sample_point: Vector3 = feet[side].point if feet[side].locked else ankle.origin
		var height: float = ground_height.call(sample_point) if ground_height.is_valid() else ground_y
		var floor_height := height + target_rest[int(bones[prefix + "Foot"])].origin.y
		var src_index: int = source.bone_map[prefix + "Foot"]
		var src := source.skeleton.get_bone_global_pose(src_index).origin
		var src_rest := source.skeleton.get_bone_global_rest(src_index).origin
		var planted := speed < 0.2 or src.y < src_rest.y + 0.045
		var state: Dictionary = feet[side]
		if planted and not state.locked:
			state.point = Vector3(ankle.origin.x, floor_height, ankle.origin.z)
		state.locked = planted
		var goal := ankle.origin
		if planted:
			goal = state.point
			goal.y = floor_height
		else:
			goal.y = maxf(goal.y, floor_height + maxf(0.0, src.y - src_rest.y) * ratio)
		if goal.distance_to(ankle.origin) > 0.35:
			state.locked = false
			goal.x = ankle.origin.x
			goal.z = ankle.origin.z
		# Release a stretched plant over several frames instead of snapping to the moving clip.
		var offset := Vector2(goal.x - ankle.origin.x, goal.z - ankle.origin.z)
		foot_offsets[side] = foot_offsets[side].move_toward(offset, dt * 4.0)
		goal.x = ankle.origin.x + foot_offsets[side].x
		goal.z = ankle.origin.z + foot_offsets[side].y
		var hip := joint(prefix + "UpLeg").origin
		var knee := joint(prefix + "Leg").origin
		var length := hip.distance_to(knee) + knee.distance_to(ankle.origin) - 0.004
		var horizontal := Vector2(goal.x - hip.x, goal.z - hip.z).length_squared()
		var reach_y := sqrt(maxf(0.01, length * length - horizontal))
		lower_pelvis = maxf(lower_pelvis, hip.y - goal.y - reach_y)
		goals.append(goal)
	if lower_pelvis > 0.0:
		var pelvis := joint("Hips")
		pelvis.origin.y -= minf(lower_pelvis, 0.2)
		set_world(int(bones["Hips"]), pelvis)
	for side in 2:
		var prefix := "Left" if side == 0 else "Right"
		solve_limb(prefix + "UpLeg", prefix + "Leg", prefix + "Foot", goals[side], global_basis * Vector3.FORWARD)
		if feet[side].locked:
			var foot := joint(prefix + "Foot")
			foot.basis = global_basis * target_rest[int(bones[prefix + "Foot"])].basis
			set_world(int(bones[prefix + "Foot"]), foot)
			foot_error = maxf(foot_error, foot.origin.distance_to(goals[side]))


func ground_kneel(dt: float, planted: bool, mounted := false) -> void:
	kneel_weight = move_toward(kneel_weight, 1.0 if planted else 0.0, dt * 6.0)
	var weight := kneel_weight * smoothstep(0.0, _transition_duration, _transition_time)
	if weight <= 0.0: return
	for prefix: String in ["Left", "Right"]:
		var ankle := joint(prefix + "Foot")
		var knee := joint(prefix + "Leg").origin
		var hip := joint(prefix + "UpLeg").origin
		var goal := ankle.origin
		if mounted and prefix == "Left":
			# Keep the supporting boot beside the gunner, clear of the tripod platform.
			goal = global_position + global_basis * Vector3(-0.3, 0, 0.05)
			knee = hip + global_basis * Vector3(-1, 0, -0.1)
		var floor_y: float = ground_height.call(goal) if ground_height.is_valid() else ground_y
		var desired := ankle.basis
		if prefix == "Left":
			# The forward foot supports his weight; the trailing knee stays folded.
			desired = global_basis * target_rest[int(bones[prefix + "Foot"])].basis
			goal.y = floor_y + target_rest[int(bones[prefix + "Foot"])].origin.y
		else:
			var toe_offset := joint(prefix + "ToeBase").origin - ankle.origin
			var toe_clearance := target_rest[int(bones[prefix + "ToeBase"])].origin.y
			goal.y = floor_y + toe_clearance - toe_offset.y
		goal = ankle.origin.lerp(goal, weight)
		solve_limb(prefix + "UpLeg", prefix + "Leg", prefix + "Foot", goal, knee - hip)
		var corrected := joint(prefix + "Foot")
		corrected.basis = ankle.basis.slerp(desired, weight)
		set_world(int(bones[prefix + "Foot"]), corrected)


func ground_cover(dt: float, planted: bool) -> void:
	cover_weight = move_toward(cover_weight, 1.0 if planted else 0.0, dt * 6.0)
	var weight := cover_weight * smoothstep(0.0, _transition_duration, _transition_time)
	for prefix: String in ["Left", "Right"]:
		var ankle := joint(prefix + "Foot")
		var hip := joint(prefix + "UpLeg").origin
		var knee := joint(prefix + "Leg").origin
		var goal := ankle.origin
		var height: float = ground_height.call(goal) if ground_height.is_valid() else ground_y
		var normal: Vector3 = ground_normal.call(goal) if ground_normal.is_valid() else Vector3.UP
		goal.y = height + target_rest[int(bones[prefix + "Foot"])].origin.y / maxf(normal.y, 0.2)
		# The procedural rig's leg proportions must not push the receiving boots underground.
		solve_limb(prefix + "UpLeg", prefix + "Leg", prefix + "Foot", ankle.origin.lerp(goal, weight), knee - hip)
		var foot := joint(prefix + "Foot")
		var planted_basis := Basis(Quaternion(Vector3.UP, normal)) * global_basis * target_rest[int(bones[prefix + "Foot"])].basis
		foot.basis = ankle.basis.slerp(planted_basis, weight)
		set_world(int(bones[prefix + "Foot"]), foot)


func _seat_weapon(dt: float, authored_gun: Node3D = null, minimum_muzzle_y := -INF, support_held := true) -> void:
	var hand_pose := joint("RightHand")
	if not _socket_ready:
		if native_player != null:
			# Cover poses use the same calibrated hand attachment as captured rifle motion.
			socket = native_socket
			# Fallback poses restore this rig's own finger lengths.
			socket.origin = hand_pose.affine_inverse() * joint("RightHandMiddle1").origin + socket.basis.y * 0.035
			support_basis = native_support_basis
		else:
			var grip := hand_pose.origin.lerp(joint("RightHandMiddle1").origin, 0.65)
			var aim := Transform3D(global_basis * Basis(Vector3.UP, PI), grip + Vector3.UP * 0.035)
			socket = hand_pose.affine_inverse() * aim
			support_basis = aim.basis.inverse() * joint("LeftHand").basis
		_socket_ready = true
	if authored_gun != null:
		# Unsupported sample actions still have an authored gameplay aim axis.
		# Match that axis through the hand socket instead of inheriting wrist roll.
		hand_pose.basis = authored_gun.global_basis * Basis(Vector3.UP, PI) * socket.basis.inverse()
		set_world(int(bones["RightHand"]), hand_pose)
	if _transition_time < _transition_duration:
		var weight := smoothstep(0.0, _transition_duration, _transition_time)
		var desired := (hand_pose * socket).basis
		hand_pose.basis = _transition_gun.slerp(desired, weight) * socket.basis.inverse()
		set_world(int(bones["RightHand"]), hand_pose)
	var gun_pose := hand_pose * socket
	if authored_gun != null:
		gun_pose.origin = authored_gun.global_position
	gun_pose.origin += global_basis * recoil.step(dt)
	# The receiving arms differ from the procedural rig; keep the barrel above its cover.
	gun_pose.origin.y = maxf(gun_pose.origin.y, minimum_muzzle_y - (gun_pose.basis * Vector3(0, 0.03, 0.6)).y)
	var left := joint("LeftHand")
	left.basis = gun_pose.basis * support_basis
	set_world(int(bones["LeftHand"]), left)
	var finger_offset := (joint("LeftHandMiddle1").origin - left.origin) * 0.65
	var right_goal := hand_pose.origin + gun_pose.origin - (hand_pose * socket).origin
	# Different shoulder widths can put an otherwise valid socket just beyond
	# the support arm's reach. Move the held assembly, then solve both arms;
	# never stretch a forearm or let either hand detach from its grip.
	for iteration in 3:
		var shifted := false
		var support2 := gun_pose * support_at - finger_offset
		for side: Variant in (["Left", "Right"] if support_held else ["Right"]):
			var shoulder := joint(side + "Arm").origin
			var elbow := joint(side + "ForeArm").origin
			var wrist := joint(side + "Hand").origin
			var reach := shoulder.distance_to(elbow) + elbow.distance_to(wrist) - 0.008
			var goal := support2 if side == "Left" else right_goal
			var delta := goal - shoulder
			if delta.length() > reach:
				var shift := shoulder + delta.normalized() * reach - goal
				gun_pose.origin += shift
				right_goal += shift
				shifted = true
		if not shifted: break
	solve_limb("RightArm", "RightForeArm", "RightHand", right_goal, global_basis * Vector3(1,-0.5,0.2))
	weapon.global_transform = joint("RightHand") * socket
	if not support_held: return
	var support := weapon.global_transform * support_at
	solve_limb("LeftArm", "LeftForeArm", "LeftHand", support - finger_offset, global_basis * Vector3(-1, -0.5, 0.2))
	grip_error = joint("LeftHand").origin.distance_to(support - finger_offset)
	max_grip_error = maxf(max_grip_error, grip_error)



func hit(direction: Vector3, strength := 1.0, part := NervousSystem.Part.CHEST) -> void:
	last_hit = [part, direction, Time.get_ticks_msec()]
	flinch.take(part, strength, global_basis.inverse() * direction)
	reaction.kick(Vector3(direction.z, direction.x * 0.25, -direction.x) * strength * 2.5)
	# Further impacts add momentum without rewinding or erasing the current flinch.
	if native_hit_clip != null and native_hit_time < native_hit_clip.length and native_hit_strength > 0.0:
		return
	var prone := _pose_mode == 10 or (_pose_mode >= 30 and _pose_mode <= 37)
	var captured: Array = native_hits.get(prone, native_hits.get(false, []))
	if not captured.is_empty():
		native_hit_clip = captured[0]
		native_hit_tracks = captured[1]
	native_hit_time = 0.0
	# This clip recoils backward; do not play it against side or rear impacts.
	var frontal := maxf(0.0, direction.normalized().dot(global_basis.z.normalized()))
	native_hit_strength = clampf(strength, 0.0, 1.0) * 0.35 * frontal * frontal


## `nerves`: what's left of him as he goes down (none: he drops as he is).
func kill(impulse: Vector3, kind := 1, nerves: NervousSystem = null) -> void:
	if dead:
		return
	dead = true
	if grenade_prop != null: grenade_prop.hide()
	ragdoll = SkinnedRagdoll.new()
	get_parent().add_child(ragdoll)
	ragdoll.build(self, last_velocity, impulse, kind, nerves)


## He goes down wounded: on his feet for as long as they'll have him, then on
## the ground holding the wound, until rise().
func fall_wounded(impulse: Vector3, nerves: NervousSystem) -> void:
	if dead:
		return
	kill(impulse, 0, nerves)
	fallen = true


## The wounded man has died where he lies.
func expire() -> void:
	fallen = false
	if is_instance_valid(ragdoll) and ragdoll.driven():
		ragdoll.reflexes.nerves.expire()


## Somebody has hold of him, or he's crawling, or on his feet again: he's posed
## from here, out of the heap he was lying in.
func rise() -> void:
	if not fallen:
		return
	if is_instance_valid(ragdoll): ragdoll.finish()
	dead = false
	fallen = false
	reset_motion()
	_pose_mode = FALLEN_POSE
	_socket_ready = false


## His pose kept, for how fast his limbs are moving should he die in the next
## moment. Every man near the camera does this every time he's posed and few of
## them die, so the last two poses are kept as they stand, and the sums made
## only when they're asked for (_work_out_motion).
func capture_motion(dt: float) -> void:
	if dead: return
	if dt <= 0.0 or dt > 0.1:
		_forget_motion()
		return
	if _motion_bones.is_empty():
		for part: Array in SkinnedRagdoll.PARTS:
			_motion_bones.append(int(bones[part[0]]))
	var frame := _motion_before
	_motion_before = _motion_now
	_motion_now = frame
	frame.dt = dt
	frame.at = global_position
	frame.skeleton = skeleton.global_transform
	var limbs := frame.limbs
	for i in _motion_bones.size():
		limbs[i] = skeleton.get_bone_global_pose(_motion_bones[i])
	frame.weapon = weapon.global_transform
	frame.has_magazine = magazine.mesh != null and magazine.mesh.visible
	if frame.has_magazine:
		frame.magazine = magazine.mesh.global_transform
	frame.has_tool = shovel != null and shovel.visible
	if frame.has_tool:
		frame.tool = shovel.global_transform
	_motion_worked_out = false


func _forget_motion() -> void:
	_motion_poses.clear()
	_limb_velocity.clear()
	_limb_spin.clear()
	_motion_now.dt = 0.0
	_motion_before.dt = 0.0
	_motion_worked_out = true


## How each part moved from the pose before last to the last.
func _work_out_motion() -> void:
	if _motion_worked_out:
		return
	_motion_worked_out = true
	for part: Array in SkinnedRagdoll.PARTS:
		_forget_part(part[0])
	for nm: String in ["weapon", "magazine", "tool"]:
		_forget_part(nm)
	for frame: MotionFrame in [_motion_before, _motion_now]:
		if frame.dt <= 0.0:
			continue  # (his first pose: there's none before it)
		for i in _motion_bones.size():
			_sample_motion(SkinnedRagdoll.PARTS[i][0], frame.skeleton * frame.limbs[i], frame.dt, frame.at)
		_sample_motion("weapon", frame.weapon, frame.dt, frame.at)
		# (a magazine or a tool put away and out again starts afresh)
		if frame.has_magazine:
			_sample_motion("magazine", frame.magazine, frame.dt, frame.at)
		else:
			_forget_part("magazine")
		if frame.has_tool:
			_sample_motion("tool", frame.tool, frame.dt, frame.at)
		else:
			_forget_part("tool")


func _forget_part(nm: String) -> void:
	_motion_poses.erase(nm)
	_limb_velocity.erase(nm)
	_limb_spin.erase(nm)


## `at`: where he stood.
func _sample_motion(nm: String, pose_v: Transform3D, dt: float, at := global_position) -> void:
	# Travel is supplied by gameplay; retain only motion around the actor root.
	pose_v.origin -= at
	# Store a unit basis once; its transpose is the inverse next frame.
	pose_v.basis = pose_v.basis.orthonormalized()
	if _motion_poses.has(nm):
		var previous: Transform3D = _motion_poses[nm]
		_limb_velocity[nm] = ((pose_v.origin - previous.origin) / dt).limit_length(8.0)
		var rot := (pose_v.basis * previous.basis.transposed()).get_rotation_quaternion()
		var angle := wrapf(rot.get_angle(), -PI, PI)
		_limb_spin[nm] = (rot.get_axis() * angle / dt).limit_length(12.0)
	_motion_poses[nm] = pose_v


func bind_procedural(model: Variant) -> void:
	var old_l: Vector3 = model.arm_l.rotation
	var old_r: Vector3 = model.arm_r.rotation
	model.arm_l.rotation.z = -PI * 0.5
	model.arm_r.rotation.z = PI * 0.5
	for key: Variant in MocapRetarget.MAP:
		var nm: String = MocapRetarget.MAP[key]
		var node: Node3D = model.get(key)
		var rest := global_basis.inverse() * node.global_basis
		procedural_corrections[key] = rest.inverse() * target_rest[int(bones[nm])].basis
	model.arm_l.rotation = old_l
	model.arm_r.rotation = old_r
	var slung: Transform3D = model.torso.global_transform * Transform3D(Basis.from_euler(Vector3(0.8, PI * 0.5, 0)) * Basis(Vector3.UP, PI), Vector3(0, 0.32, 0.2))
	_sling_socket = (global_transform * target_rest[int(bones["Spine2"])]).affine_inverse() * slung


func pose_procedural(model: Variant, dt: float, posture := -1) -> void:
	if dead: return
	# A posture change must blend from the corrected skin, including contact IK.
	# A slide changes the whole body even when the gameplay posture remains crouched.
	_begin_pose(22 if model.last_act == Soldier.Act.VAULT else (20 + posture if model.last_act == Soldier.Act.SLIDE else (3 + posture if posture >= 0 else 1)))
	if magazine != null: magazine.update(0.0, false)
	last_velocity = (global_position - _last_position) / maxf(dt, 0.001)
	_last_position = global_position
	for state: Variant in feet: state.locked = false
	# Contact IK leaves local counter-rotations on feet and spine. Clear those
	# before transferring a crouch/prone pose, so the soles follow the shins.
	for bone_name: String in ["Spine", "Spine1", "Neck", "LeftShoulder", "RightShoulder", "LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase"]:
		if bones.has(bone_name):
			var index: int = bones[bone_name]
			skeleton.set_bone_pose_rotation(index, skeleton.get_bone_rest(index).basis.get_rotation_quaternion())
	for i in skeleton.get_bone_count():
		skeleton.set_bone_pose_position(i, skeleton.get_bone_rest(i).origin)
	# Weapon grips must not inherit the last reload's open fingers.
	if model.crew or (model.gun.visible and not model.weapon_slung):
		for index: Variant in native_fingers:
			skeleton.set_bone_pose_rotation(index, native_fingers[index])
	# Unsupported sample actions retain the gameplay pose on this same skin.
	for key: Variant in MocapRetarget.MAP:
		var nm: String = MocapRetarget.MAP[key]
		var index: int = bones[nm]
		var node: Node3D = model.get(key)
		var p := world_pose(index)
		p.basis = node.global_basis * (procedural_corrections[key] as Basis)
		if key == "hips":
			p.origin = global_position + (node.global_position - global_position) * ratio
		set_world(index, p)
	if posture in [Soldier.Post.LEAN_L, Soldier.Post.LEAN_R] and model.gun.visible and not model.weapon_slung and not model.crew:
		# Keep the captured rifle hold while the torso leans around cover.
		for index: Variant in native_rifle_arms:
			skeleton.set_bone_pose_rotation(index, native_rifle_arms[index])
	_apply_hit(dt)
	_blend_pose(dt)
	if model.last_act == Soldier.Act.CRAWL:
		for side: String in ["Left", "Right"]:
			var sgn := -1.0 if side == "Left" else 1.0
			var shoulder := joint(side + "Arm").origin
			var swing := sin(model.phase) * sgn
			var goal := shoulder + global_basis * Vector3(sgn * 0.16, 0, -0.25 - swing * 0.12)
			goal.y = (ground_height.call(goal) if ground_height.is_valid() else ground_y) + 0.07
			var weight := smoothstep(0.0, _transition_duration, _transition_time)
			goal = joint(side + "Hand").origin.lerp(goal, weight)
			solve_limb(side + "Arm", side + "ForeArm", side + "Hand", goal, global_basis * Vector3(sgn, -0.2, 0.1))
			var hand := joint(side + "Hand")
			var finger := hand.basis.inverse() * (joint(side + "HandMiddle1").origin - hand.origin).normalized()
			var thumb := hand.basis.inverse() * (joint(side + "HandThumb1").origin - hand.origin).normalized()
			var palm := finger.cross(thumb).normalized() * -sgn
			var normal: Vector3 = ground_normal.call(goal) if ground_normal.is_valid() else Vector3.UP
			var down := -normal
			var forward := (global_basis * Vector3.FORWARD).slide(normal).normalized()
			var planted := Basis(forward, down.cross(forward), down) * Basis(finger, palm.cross(finger), palm).inverse()
			hand.basis = hand.basis.slerp(planted, weight)
			set_world(int(bones[side + "Hand"]), hand)

	if model.crew:
		var spine := joint("Spine")
		spine.basis = Basis(global_basis.x.normalized(), -0.22) * spine.basis
		set_world(int(bones["Spine"]), spine)
		# Mounted grips belong to the gun; solve this skin's lengths after pose blending.
		for side: String in ["Left", "Right"]:
			var hand := joint(side + "Hand")
			hand.basis = global_basis * target_rest[int(bones[side + "Hand"])].basis
			set_world(int(bones[side + "Hand"]), hand)
			var palm_offset := (joint(side + "HandMiddle1").origin - hand.origin) * 0.65
			var target: Vector3 = model.crew_l if side == "Left" else model.crew_r
			var outward := -1.0 if side == "Left" else 1.0
			solve_limb(side + "Arm", side + "ForeArm", side + "Hand", target - palm_offset, global_basis * Vector3(outward, -0.5, 0.2))
	weapon.visible = model.gun.visible
	if weapon.visible:
		if model.weapon_slung:
			# A back-mounted rifle must not pull either hand out of the activity pose.
			weapon.global_transform = model.gun.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO).translated_local(-prop_at)
		else:
			_seat_weapon(dt, model.gun, global_position.y + model.cover_h + 0.05 if model.over_wall else global_position.y + 0.10, model.last_act != Soldier.Act.VAULT)


func finish_equipment(dt: float, stow: bool, urgent := false) -> void:
	if native_player == null or dead: return
	if stow != weapon_stowed:
		weapon_stowed = stow
		equip_time = 0.0
		equip_start = equip_previous
	var duration := (0.12 if urgent else 0.65) if stow else (0.9 if _ladder_draw else 0.45)
	if equip_time >= duration:
		equip_fraction = 1.0
		if not stow: _ladder_draw = false
		equip_previous = global_transform.affine_inverse() * weapon.global_transform
		return
	if shovel != null: shovel.visible = false
	equip_time = minf(equip_time + dt, duration)
	var fraction := equip_time / duration
	equip_fraction = fraction
	var clip := "mixamo_transition__Grab_Rifle_From_Back"
	if not native_clips.has_animation(clip): return
	equip_poses.resize(skeleton.get_bone_count())
	for i in equip_poses.size(): equip_poses[i] = skeleton.get_bone_pose(i)
	play_native(clip)
	native_player.seek(native_clips.get_animation(clip).length * (1.0 - fraction if stow else fraction), true)
	# Keep the gameplay legs and torso; only the arms reach for the sling.
	var weight := 0.0 if urgent else smoothstep(0.0, 0.15, fraction) * (1.0 - smoothstep(0.75, 1.0, fraction))
	for bone_name: Variant in bones:
		var i: int = bones[bone_name]
		var arm: bool = "Arm" in bone_name or "Hand" in bone_name or "Shoulder" in bone_name
		var target := skeleton.get_bone_pose(i)
		skeleton.set_bone_pose(i, equip_poses[i].interpolate_with(target, weight) if arm else equip_poses[i])
	var held := joint("RightHand") * native_socket
	var back := joint("Spine2") * _sling_socket
	var goal := back if stow else held
	weapon.global_transform = (global_transform * equip_start).interpolate_with(goal, smoothstep(0.0, 1.0, fraction))
	weapon.visible = true
	# The hand carries the rifle until the sling takes its weight (and on draw).
	var carrying := 1.0 - smoothstep(0.6, 0.9, fraction) if stow else smoothstep(0.1, 0.4, fraction)
	if urgent:
		equip_previous = global_transform.affine_inverse() * weapon.global_transform
		return
	var hand := joint("RightHand")
	var grip := weapon.global_transform * native_socket.affine_inverse()
	solve_limb("RightArm", "RightForeArm", "RightHand", hand.origin.lerp(grip.origin, carrying), global_basis * Vector3(1, -0.3, 0))
	hand = joint("RightHand")
	hand.basis = hand.basis.slerp(grip.basis, carrying)
	set_world(int(bones["RightHand"]), hand)
	equip_previous = global_transform.affine_inverse() * weapon.global_transform


func revive() -> void:
	if fallen:
		rise()
		return
	if not dead: return
	if is_instance_valid(ragdoll): ragdoll.finish()
	dead = false
	reset_motion()
	_pose_mode = -1
	_transition_time = _transition_duration
	_socket_ready = false
	for state: Variant in feet: state.locked = false


func reset_motion() -> void:
	weapon_stowed = false
	equip_time = 1.0
	equip_fraction = 1.0
	_ladder_draw = false
	if weapon != null: equip_previous = global_transform.affine_inverse() * weapon.global_transform
	foot_offsets = [Vector2.ZERO, Vector2.ZERO]
	for foot: Variant in feet: foot.locked = false
	_forget_motion()
	last_velocity = Vector3.ZERO
	_last_position = global_position
	flinch.clear()
	reaction.offset = Vector3.ZERO
	reaction.velocity = Vector3.ZERO
	native_hit_time = INF
	recoil.offset = Vector3.ZERO
	recoil.velocity = Vector3.ZERO


func fire_kick(strength: float) -> void:
	recoil.kick(Vector3(0, 0, minf(strength, 1.5) * 0.5))


func _begin_pose(mode: int) -> void:
	if shovel != null: shovel.visible = mode == 21
	if mode != 21 and dig_soil != null:
		dig_soil.visible = false
		_dig_loaded = false
		_dig_flying = false
		_dig_last = Vector3.INF
	if mode == _pose_mode: return
	_transition_from_prone = _pose_mode in [5, 10] or (_pose_mode >= 30 and _pose_mode <= FALLEN_POSE)
	foot_offsets = [Vector2.ZERO, Vector2.ZERO]
	if _pose_mode >= 0:
		# Lowering or lifting the whole body needs longer than an aiming crossfade.
		_transition_duration = 0.16 if mode == 22 or _pose_mode == 22 else (0.65 if mode >= 3 or _pose_mode >= 3 else TRANSITION_SECONDS)
		_transition_pose.resize(skeleton.get_bone_count())
		for i in skeleton.get_bone_count():
			_transition_pose[i] = skeleton.get_bone_pose(i)
		_transition_gun = weapon.global_basis.orthonormalized()
		_transition_time = 0.0
	_pose_mode = mode


func _blend_pose(dt: float) -> void:
	if _transition_time >= _transition_duration: return
	_transition_time = minf(_transition_time + dt, _transition_duration)
	var weight := smoothstep(0.0, _transition_duration, _transition_time)
	# Blend rotations and pelvis height before solving contacts. Blending the
	# final IK result would pull planted feet and hands away from their anchors.
	if working != null:
		working.blend_from(_transition_pose, weight)
		return
	for i in skeleton.get_bone_count():
		var target := skeleton.get_bone_pose(i)
		skeleton.set_bone_pose(i, _transition_pose[i].interpolate_with(target, weight))


func _apply_hit(dt: float) -> void:
	# Every living stance receives the same impact layer before the hands are
	# seated on the rifle. Crouching or going prone must not swallow the hit.
	var hit_v := reaction.step(dt)
	if flinch.active():
		flinch.step(dt)
		var bend := flinch.trunk()
		if not bend.is_zero_approx():
			var turn := global_basis.orthonormalized()
			var by := turn * Basis.from_euler(bend / 3.0) * turn.inverse()
			for bone_name: String in ["Spine", "Spine1", "Spine2"]:
				var spine := joint(bone_name)
				spine.basis = by * spine.basis
				set_world(int(bones[bone_name]), spine)
			var head := joint("Head")
			head.basis = turn * Basis.from_euler(flinch.head()) * turn.inverse() * head.basis
			set_world(int(bones["Head"]), head)
	if native_hit_clip != null and native_hit_time < native_hit_clip.length:
		native_hit_time += dt
		var t := minf(native_hit_time, native_hit_clip.length)
		var weight := native_hit_strength * smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(native_hit_clip.length - 0.12, native_hit_clip.length, t))
		# Add the captured flinch without replacing locomotion, grips or planted feet.
		for entry: Variant in native_hit_tracks:
			var rot: Quaternion = native_hit_clip.rotation_track_interpolate(entry[1], t)
			var delta: Quaternion = entry[2].inverse() * rot
			if working != null: working.turn(entry[0], delta, weight)
			else: skeleton.set_bone_pose_rotation(entry[0], skeleton.get_bone_pose_rotation(entry[0]) * Quaternion.IDENTITY.slerp(delta, weight))
	if hit_v.is_zero_approx(): return
	for bone_name: String in ["Spine", "Spine1", "Spine2"]:
		var index: int = bones[bone_name]
		var current := world_pose(index)
		current.basis = Basis.from_euler(hit_v / 3.0) * current.basis
		set_world(index, current)


## The blow shifts his hips, and a struck leg gives: done before his boots are
## planted, so it's his knees that take it up. `stride` is how far through one he is.
func rock_pelvis(stride: float) -> void:
	if not flinch.active(): return
	var shift := flinch.pelvis(stride)
	if shift.is_zero_approx(): return
	var hips := joint("Hips")
	hips.origin += global_basis * shift
	set_world(int(bones["Hips"]), hips)


## The support hand goes to the wound. A wound in that arm itself: it's drawn in
## against his belly.
func clutch_wound() -> void:
	var weight := flinch.clutching()
	if weight <= 0.0: return
	const AT := {
		NervousSystem.Part.CHEST: ["Spine2", 0.02, 0.17], NervousSystem.Part.BELLY: ["Spine", 0.06, 0.17], NervousSystem.Part.PELVIS: ["Hips", 0.02, 0.16],
		NervousSystem.Part.LEFT_ARM: ["Spine", 0.1, 0.19], NervousSystem.Part.RIGHT_ARM: ["RightArm", -0.12, 0.08],
		NervousSystem.Part.LEFT_LEG: ["LeftUpLeg", -0.16, 0.13], NervousSystem.Part.RIGHT_LEG: ["RightUpLeg", -0.16, 0.13]}
	var spot: Array = AT[flinch.part]
	var hand := joint("LeftHand")
	var palm := (joint("LeftHandMiddle1").origin - hand.origin) * 0.8
	var goal := joint(spot[0]).origin + global_basis * Vector3(0.0, float(spot[1]), -float(spot[2])) - palm
	solve_limb("LeftArm", "LeftForeArm", "LeftHand", hand.origin.lerp(goal, weight), global_basis * Vector3(-1, -0.5, 0.2))


func apply_native_recoil(dt: float, weapon_socket: Transform3D) -> void:
	var kick := recoil.step(dt).z
	if is_zero_approx(kick): return
	# Rotate the captured arms and rifle together so recoil cannot separate either grip.
	var axis := (joint("RightHand") * weapon_socket).basis.x.normalized()
	var spine := joint("Spine2")
	spine.basis = Basis(axis, -kick * 3.0) * spine.basis
	set_world(int(bones["Spine2"]), spine)


## Starts one of the captured clips, from its first frame. A player that's given
## a clip looks over every track of every clip it has before it next plays, so
## with all of them (139 clips, 18,000 tracks) that was the largest part of
## making a man as he came near the camera. He gets each as he first needs it.
func play_native(clip: String) -> void:
	if not native_player.has_animation(clip):
		native_player.get_animation_library(&"").add_animation(clip, native_clips.get_animation(clip))
	native_player.play(clip, 0.0)


func pose_native(dt: float, clip: String) -> void:
	if dead:
		if is_instance_valid(ragdoll): ragdoll.draw()
		return
	_begin_pose(2)
	if _native_clip != clip:
		play_native(clip)
		_native_clip = clip
	native_player.advance(dt)
	_apply_hit(dt)
	_blend_pose(dt)
	apply_native_recoil(dt, native_sockets.get(clip, native_socket))
	# These previews preserve the captured limbs, including hand releases in
	# reloads and transitions. Weapon placement follows one fixed hand socket.
	var hand_pose := joint("RightHand")
	weapon.global_transform = hand_pose * native_sockets.get(clip, native_socket)
	weapon.visible = hold_weapon
	magazine.update(native_player.current_animation_position, "reloading" in clip)
	last_velocity = Vector3.ZERO


func pose_activity(dt: float, clip: String, throw_time := -1.0, prone_throw := false, move_speed := 0.0, keep_rifle := false, action_time := -1.0) -> void:
	if _activity_clip != clip or _pose_mode not in [20, 21, 24]:
		_activity_clock = 0.0
		ladder_contacts.clear()
		# Preserve the outgoing pose when changing activities, including two clips in mode 20.
		if _pose_mode in [20, 21, 24]: _pose_mode = 19
	_begin_pose(24 if throw_time >= 0.0 else (21 if clip.ends_with("Digging") else 20))
	var terrain_step := clip in ["mixamo_rifle_locomotion__jump_up", "mixamo_rifle_locomotion__jump_down"]
	if terrain_step or clip.ends_with("Rifle_Punch"): _transition_duration = 0.16
	var full_body_throw := clip == "mixamo_prone__Throw_Grenade"
	var lower: Array[Transform3D] = []
	if throw_time >= 0.0:
		for i in skeleton.get_bone_count(): lower.append(skeleton.get_bone_pose(i))
	if _activity_clip != clip or native_player.current_animation != clip:
		play_native(clip)
		_activity_clip = clip
	if throw_time >= 0.0:
		var sample_time := minf(throw_time / 0.6, 1.0) * native_clips.get_animation(clip).length
		if clip == "mixamo_activities__Crouch_Throw_Grenade":
			# Keep the captured release at the shared visual grenade release, omitting the long pin-pull lead-in.
			sample_time = lerpf(1.2, 1.75, clampf(throw_time / 0.36, 0.0, 1.0)) if throw_time < 0.36 else lerpf(1.75, 2.3, clampf((throw_time - 0.36) / 0.24, 0.0, 1.0))
		native_player.seek(sample_time, true)
	else:
		var animation := native_clips.get_animation(clip)
		var travel: Vector3 = animation.get_meta("root_travel", Vector3.ZERO)
		var rate := move_speed * animation.length / travel.length() if move_speed > 0.0 and travel.length() > 0.05 else 1.0
		if terrain_step:
			rate = 1.0  # the simulation carries the body, the clip supplies the leg motion
		if clip.ends_with("Climbing_Ladder"):
			# A detached preview has no ladder elevation to drive its cycle.
			rate = (4.25 / Soldier.LADDER_SECONDS) * animation.length / maxf(0.1, animation.get_meta("climb_distance", 0.5))
		_activity_clock += dt * rate
		if clip.ends_with("Climbing_Ladder") and is_instance_valid(ladder):
			_activity_clock = clampf(global_position.y - ladder.position.y, 0.0, 3.3) * animation.length / (2.0 * 4.2 / 13.6)
		var sample_time := fmod(_activity_clock, animation.length) if animation.loop_mode != Animation.LOOP_NONE else minf(_activity_clock, animation.length)
		if clip.ends_with("Rifle_Punch") and action_time >= 0.0:
			# Omit the long walk-up so the strike meets the authoritative melee hit.
			sample_time = lerpf(0.45, 1.1, clampf(action_time / 0.55, 0.0, 1.0))
		native_player.seek(sample_time, true)
		if clip.ends_with("Climbing_Ladder"):
			var hips := joint("Hips")
			hips.basis = Basis(global_basis.y, PI) * hips.basis
			set_world(int(bones["Hips"]), hips)
	if throw_time >= 0.0 and not full_body_throw:
		var native_hips := skeleton.get_bone_pose(int(bones["Hips"])).basis
		for bone_name: Variant in bones:
			if bone_name == "Hips" or "Leg" in bone_name or "Foot" in bone_name or "Toe" in bone_name or (prone_throw and ("Spine" in bone_name or bone_name in ["Neck", "Head"])):
				var index: int = bones[bone_name]
				skeleton.set_bone_pose(index, lower[index])
		if not prone_throw:
			var spine_index: int = bones["Spine"]
			var spine := skeleton.get_bone_pose(spine_index)
			spine.basis = lower[int(bones["Hips"])].basis.inverse() * native_hips * spine.basis
			skeleton.set_bone_pose(spine_index, spine)
	_apply_hit(dt)
	_blend_pose(0.0 if throw_time >= 0.0 and not full_body_throw else dt)
	if throw_time < 0.0 and not terrain_step and not clip.ends_with("Climbing_Ladder") and not clip.ends_with("Rifle_Punch"): _ground_feet(move_speed, dt)
	# The sling follows the captured torso, leaving both hands free.
	weapon.global_transform = joint("RightHand") * native_socket if keep_rifle else joint("Spine2") * _sling_socket
	weapon.visible = true
	if clip.ends_with("Digging"):
		if shovel == null:
			shovel = Node3D.new()
			add_child(shovel)
			var shaft := MeshInstance3D.new()
			var handle := CylinderMesh.new()
			handle.top_radius = 0.014
			handle.bottom_radius = 0.014
			handle.height = 1.1
			shaft.mesh = handle
			var wood := StandardMaterial3D.new()
			wood.albedo_color = Color(0.22, 0.13, 0.06)
			wood.roughness = 0.85
			shaft.material_override = wood
			shovel.add_child(shaft)
			var blade := MeshInstance3D.new()
			var spade := BoxMesh.new()
			spade.size = Vector3(0.2, 0.28, 0.025)
			blade.mesh = spade
			blade.position.y = -0.64
			var steel := StandardMaterial3D.new()
			steel.albedo_color = Color(0.13, 0.15, 0.14)
			steel.metallic = 0.65
			steel.roughness = 0.6
			blade.material_override = steel
			shovel.add_child(blade)
		var right := joint("RightHandMiddle1").origin
		var left := joint("LeftHandMiddle1").origin
		var up := (right - left).normalized()
		var forward := global_basis.z.slide(up).normalized()
		if forward.length_squared() < 0.01: forward = global_basis.x.slide(up).normalized()
		shovel.global_transform = Transform3D(Basis(up.cross(forward).normalized(), up, forward), right - up * 0.22)
		_dig_soil(dt)
	magazine.update(0.0, false)
	last_velocity = Vector3.ZERO


## One reusable clod follows the blade, then flies free as the shovel lifts.
func _dig_soil(dt: float) -> void:
	var tip := shovel.to_global(Vector3(0, -0.64, 0))
	var ground: float = ground_height.call(tip) if ground_height.is_valid() else ground_y
	if dig_soil == null:
		dig_soil = Res.mi(self, Res.sphere(0.09, 6), Res.mat(Color(0.18, 0.13, 0.08)), Vector3.ZERO, Vector3.ZERO, false)
		dig_soil.scale = Vector3(1.3, 0.65, 1.0)
		dig_soil.visible = false
	var velocity := (tip - _dig_last) / maxf(0.001, dt) if _dig_last != Vector3.INF else Vector3.ZERO
	_dig_last = tip
	if _dig_flying:
		_dig_velocity.y -= dt * 9.8
		dig_soil.global_position += _dig_velocity * dt
		var floor_y: float = ground_height.call(dig_soil.global_position) if ground_height.is_valid() else ground_y
		if dig_soil.global_position.y <= floor_y + 0.05:
			_dig_flying = false
			dig_soil.visible = false
	elif _dig_loaded:
		dig_soil.global_position = tip
		if tip.y > ground + 0.55 and velocity.y > 0.4:
			_dig_loaded = false
			_dig_flying = true
			_dig_velocity = velocity.limit_length(2.5) + global_basis.x * 0.8
	elif tip.y < ground + 0.18:
		_dig_loaded = true
		dig_soil.visible = true
		dig_soil.global_position = tip


func calibrate_native_weapon() -> void:
	var hand_pose := joint("RightHand")
	var right := joint("RightHandMiddle1").origin
	var left := joint("LeftHandMiddle1").origin
	var span := left - right
	var horizontal := Vector3(span.x, 0, span.z)
	var pitch := atan2(span.y, horizontal.length()) - atan2(0.045, 0.26)
	var forward := horizontal.normalized() * cos(pitch) + Vector3.UP * sin(pitch)
	var orientation := Basis.looking_at(forward, Vector3.UP, true)
	native_socket = hand_pose.affine_inverse() * Transform3D(orientation, right + orientation.y * 0.035)

func sync_grenade(model: SoldierModel) -> void:
	if model.nade.visible and grenade_prop == null:
		grenade_prop = model.nade.duplicate() as Node3D
		add_child(grenade_prop)
	if grenade_prop == null: return
	grenade_prop.visible = model.nade.visible and not dead
	if grenade_prop.visible:
		var hand := joint("RightHand")
		grenade_prop.global_transform = Transform3D(hand.basis, hand.origin.lerp(joint("RightHandMiddle1").origin, 0.8))


func _ladder_contacts(dt: float) -> void:
	if native_player == null or not _activity_clip.ends_with("Climbing_Ladder") or not native_clips.has_animation(_activity_clip): return
	_ladder_draw = true
	var frame := Transform3D(Basis(Vector3.UP, ladder.yaw), ladder.position)
	var root := frame.affine_inverse() * global_position
	var transfer := clampf((root.y - 3.3) / 0.95, 0.0, 1.0)
	var phase := fmod(_activity_clock / native_clips.get_animation(_activity_clip).length, 1.0)
	for bone_name: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
		var hand: bool = bone_name.ends_with("Hand")
		var left: bool = bone_name.begins_with("Left")
		var side := "Left" if left else "Right"
		var end := joint(bone_name)
		var contact := end.origin.lerp(joint(side + "HandMiddle1").origin, 0.65) if hand else end.origin.lerp(joint(side + "ToeBase").origin, 0.65) - Vector3.UP * 0.045
		var local := frame.affine_inverse() * contact
		var start := (0.9 if left else 0.4) if hand else (0.8 if left else 0.3)
		var planted_phase := fposmod(phase - start, 1.0)
		var planted := planted_phase < (0.65 if hand else 0.5)
		var entry := smoothstep(0.0, 0.18, planted_phase)
		var release := 1.0 - smoothstep(0.45 if hand else 0.32, 0.65 if hand else 0.5, planted_phase)
		var weight := entry * release if planted else 0.0
		if not ladder_contacts.has(bone_name) or (planted and not ladder_contacts[bone_name].planted):
			var rung := clampf(roundf(local.y / (4.2 / 13.6) - 0.6), 0.0, 12.0)
			var height := (rung + 0.6) * 4.2 / 13.6
			var previous_goal: Vector3 = ladder_contacts[bone_name].get("goal", end.origin) if ladder_contacts.has(bone_name) else end.origin
			ladder_contacts[bone_name] = {"goal": previous_goal, "point": Vector3(clampf(local.x, -0.19, 0.19), height + (0.0 if hand else 0.025), lerpf(1.95, 1.42, height / 4.2)), "planted": planted}
			if hand and local.y > 4.0:
				ladder_contacts[bone_name].point = Vector3(-0.24 if left else 0.24, clampf(local.y, 4.2, 5.2), 1.42)
		ladder_contacts[bone_name].planted = planted
		var target: Vector3 = ladder_contacts[bone_name].point
		if transfer > 0.0:
			if not ladder_contacts[bone_name].has("exit_start"): ladder_contacts[bone_name].exit_start = local
			var exit_start: Vector3 = ladder_contacts[bone_name].exit_start
			# Keep a support on the ladder while the other boot steps over the platform lip.
			var step := smoothstep(0.0 if left else 0.35, 0.65 if left else 1.0, transfer)
			if hand:
				target = exit_start.lerp(Vector3(-0.24 if left else 0.24, 4.7, 1.42), smoothstep(0.0, 0.3, transfer))
				target = target.lerp(root + Vector3(-0.24 if left else 0.24, 0.88, -0.12), smoothstep(0.35, 1.0, transfer))
				weight = 1.0
			else:
				target = exit_start.lerp(Vector3(-0.12 if left else 0.12, 4.29, 1.0), step)
				target.y += sin(step * PI) * 0.16
				weight = 1.0
		var goal := contact.lerp(frame * target, weight) + end.origin - contact
		# Ease onto a new contact instead of snapping a released limb to the next rung.
		if ladder_contacts[bone_name].has("goal"): goal = (ladder_contacts[bone_name].goal as Vector3).move_toward(goal, dt * 2.5)
		ladder_contacts[bone_name].goal = goal
		solve_limb(side + ("Arm" if hand else "UpLeg"), side + ("ForeArm" if hand else "Leg"), bone_name, goal, frame.basis * (Vector3(-1 if left else 1, -0.1, 0.2) if hand else Vector3(0, 0.1, -1)))
