class_name FirstPersonArms
extends Node3D
## One of the commander's own arms in the first-person view: a glove with bones
## in every finger and the sleeve behind it, modelled for a lens a forearm's
## length off (tools/weapons/gloves.py, sleeves.py) and only ever drawn there.
##
## The node is his hand: at the wrist, its fingers forward along -z and its back
## up. How the hand closes on each thing he holds is worked out beforehand
## (tools/weapons/hold_rifle.py) and read from HOLDS: where the hand is in the
## rifle's frame, how the forearm leaves the wrist and how each finger bends.
## `take` puts it in one, `move` part of the way between two.
##
## The browser's build leaves the models out; `has` says so.

const FOLDER := "res://assets/arms/first_person/gloves/%s"
const HOLDS := "res://assets/arms/first_person/gloves/holds.json"
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Pinky", "Thumb"]
## The middle of what he has in his palm, in the hand's own frame.
const PALM := Vector3(0.0, -0.045, -0.062)
## How far the joints of his first finger close as he pulls the trigger (rad).
const PULL: Array[float] = [0.02, 0.16, 0.12]

## What each side's sleeves are printed in if nothing says otherwise (Camo.PATTERNS).
const SIDE_PRINT: Dictionary[String, String] = {"tactical": "slate_digital", "work": "woodland"}

## One way of holding something: the hand's place in the frame of what it
## holds, and the turn of each bone against the one before it.
class Hold:
	extends RefCounted
	var at := Transform3D.IDENTITY
	var bones: Array[Quaternion] = []


	## The same with the other hand, on the mirror image of what's held.
	func mirrored() -> Hold:
		var out := Hold.new()
		out.at = Transform3D(Basis(_other(at.basis.get_rotation_quaternion())), at.origin * Vector3(-1.0, 1.0, 1.0))
		for turn in bones:
			out.bones.append(_other(turn))
		return out


	## Between this and `to`, the hand itself left where it is.
	func toward(to: Hold, much: float) -> Hold:
		var out := Hold.new()
		out.at = at
		for i in bones.size():
			out.bones.append(bones[i].slerp(to.bones[i], much))
		return out


	static func _other(q: Quaternion) -> Quaternion:
		return Quaternion(q.x, -q.y, -q.z, q.w)


static var _holds: Dictionary[String, Hold] = {}
static var _joints: Dictionary = {}
static var _kept: Dictionary[String, Resource] = {}
static var _leather: Dictionary[String, StandardMaterial3D] = {}

var left := false
var skeleton: Skeleton3D
var sleeve: MeshInstance3D
var _kind := ""  # of glove
var _bends: Array[Vector3] = []  # the line each joint of the first finger closes about


## Are the gloves in this build?
static func has() -> bool:
	return ResourceLoader.exists(FOLDER % "tactical_right.res")


## Its files, for the menu to have read before a battle (World.view_assets).
static func files() -> PackedStringArray:
	var out := PackedStringArray()
	if not has():
		return out
	for side: String in ["right", "left"]:
		out.append(FOLDER % ("sleeve_%s.res" % side))
		for kind: String in ["tactical", "work"]:
			out.append(FOLDER % ("%s_%s.res" % [kind, side]))
	for of: String in ["tactical", "work", "sleeve"]:
		for picture: String in ["colour", "normal", "surface"]:
			out.append(FOLDER % ("%s_%s.jpg" % [of, picture]))
	return out


## Reads them all and keeps them, as a battle's view is built.
static func keep() -> void:
	for path in files():
		_keep(path)


## An arm in the gloves `kind` ("tactical", or "work" for the Rebels' leather),
## its sleeve printed like the uniform `look` wears.
static func make(kind: String, is_left: bool, look: SkinnedRifleman = null) -> FirstPersonArms:
	_read()
	var arm := FirstPersonArms.new()
	arm.left = is_left
	var side := "left" if is_left else "right"
	arm.name = "SupportArm" if is_left else "RightArm"
	arm.skeleton = Skeleton3D.new()
	arm.add_child(arm.skeleton)
	var skin := Skin.new()
	for bone: String in ["ForeArm", "Hand"]:
		arm.skeleton.add_bone(bone)
		skin.add_bind(skin.get_bind_count(), Transform3D.IDENTITY)
	for finger in FINGERS:
		var points: Array = _joints[finger]
		for j in 3:
			var i := arm.skeleton.add_bone(finger + str(j + 1))
			var at: Vector3 = points[j]
			var from: Vector3 = points[j - 1] if j > 0 else Vector3.ZERO
			if is_left:
				at.x = -at.x
				from.x = -from.x
			arm.skeleton.set_bone_parent(i, i - 1 if j > 0 else 1)
			arm.skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at - from))
			arm.skeleton.set_bone_pose_position(i, at - from)
			skin.add_bind(i, Transform3D(Basis.IDENTITY, -at))
	# (the first finger closes down toward the palm: about the line across it)
	var knuckles: Array = _joints["Index"]
	for j in 3:
		var along: Vector3 = ((knuckles[j + 1] as Vector3) - (knuckles[j] as Vector3)).normalized()
		var across := along.cross(Vector3.UP).normalized()
		arm._bends.append(-across * Vector3(1.0, -1.0, -1.0) if is_left else -across)
	var glove := MeshInstance3D.new()
	glove.name = "Glove"
	glove.mesh = _keep(FOLDER % ("%s_%s.res" % [kind, side]))
	glove.skin = skin
	glove.material_override = _glove(kind)
	arm.skeleton.add_child(glove)
	glove.skeleton = glove.get_path_to(arm.skeleton)
	arm.sleeve = MeshInstance3D.new()
	arm.sleeve.name = "Sleeve"
	arm.sleeve.mesh = _keep(FOLDER % ("sleeve_%s.res" % side))
	arm._kind = kind
	arm.dress(look)
	arm.add_child(arm.sleeve)
	for mi: MeshInstance3D in [glove, arm.sleeve]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# (bent fingers reach out of the box the open hand was measured in)
		mi.extra_cull_margin = 0.2
	return arm


## Prints his sleeve like the uniform `look` wears (his side's own, if null).
func dress(look: SkinnedRifleman) -> void:
	sleeve.material_override = _cloth(_kind, look)
	if look != null and not Mats.per_material:
		sleeve.set_instance_shader_parameter(&"camo_seed", look.camo_seed)


## How a hand holds `what`: "m4 grip", "akm magazine", "bar", ...
static func hold(what: String) -> Hold:
	_read()
	return _holds[what]


## Puts the hand, its fingers and the forearm as they are in `one`.
func take(one: Hold) -> void:
	transform = one.at
	bend(one)


## Bends the fingers and the wrist as in `one`, the trigger finger `pull` (0 to
## 1) of the way through its pull, and leaves the hand where it is.
func bend(one: Hold, pull := 0.0) -> void:
	for i in one.bones.size():
		var turn := one.bones[i]
		# (bone 1 is the hand itself; the first finger's three come next)
		var bone := i if i == 0 else i + 1
		if pull > 0.0 and bone >= 2 and bone <= 4:
			turn = turn * Quaternion(_bends[bone - 2], PULL[bone - 2] * pull)
		skeleton.set_bone_pose_rotation(bone, turn)
	sleeve.basis = Basis(one.bones[0])


static func _read() -> void:
	if not _holds.is_empty() and not _joints.is_empty():
		return
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HOLDS))
	var joints: Dictionary = all["joints"]
	for finger: String in joints:
		_joints[finger] = (joints[finger] as Array).map(func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2]))
	var holds: Dictionary = all["holds"]
	for what: String in holds:
		var row: Dictionary = holds[what]
		var one := Hold.new()
		var at: Array = row["at"]
		one.at = Transform3D(Basis(_turn(row["turn"])), Vector3(at[0], at[1], at[2]))
		var bones: Dictionary = row["bones"]
		one.bones.append(_turn(bones["ForeArm"]))
		for finger in FINGERS:
			for j: String in ["1", "2", "3"]:
				one.bones.append(_turn(bones[finger + j]))
		_holds[what] = one


static func _turn(q: Array) -> Quaternion:
	return Quaternion(q[0], q[1], q[2], q[3]).normalized()


static func _keep(path: String) -> Resource:
	if not _kept.has(path):
		_kept[path] = load(path)
	return _kept[path]


static func _glove(kind: String) -> StandardMaterial3D:
	if _leather.has(kind):
		return _leather[kind]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _keep(FOLDER % (kind + "_colour.jpg"))
	m.normal_enabled = true
	m.normal_texture = _keep(FOLDER % (kind + "_normal.jpg"))
	var surface: Texture2D = _keep(FOLDER % (kind + "_surface.jpg"))
	m.ao_enabled = true
	m.ao_texture = surface
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	# (it throws no shadow on itself, this near the lens: see ViewmodelRifle)
	m.ao_light_affect = 0.6
	m.roughness = 1.0
	m.roughness_texture = surface
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic_specular = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_leather[kind] = m
	return m


static func _cloth(kind: String, look: SkinnedRifleman) -> ShaderMaterial:
	# (his character may still be on its way as he drops in: his side's own print till then)
	var pattern: String = look.camo_pattern if look != null and look.camo_pattern != "" else SIDE_PRINT[kind]
	var plain := Color(0.4, 0.38, 0.28)
	return Camo.sleeve_material(pattern, plain, _keep(FOLDER % "sleeve_colour.jpg"), _keep(FOLDER % "sleeve_normal.jpg"), _keep(FOLDER % "sleeve_surface.jpg"))
