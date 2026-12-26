class_name FirstPersonArms
extends RefCounted
## The commander's own arms and carbine for the first-person view, taken from
## the infantry character every man on foot wears: his sleeves, gloves and
## fingers posed round the grip and the handguard as the character holds its
## rifle to aim, and the textured carbine in them.
##
## The character is posed once, in the aiming idle, and its skin worked out
## on the processor (bone by bone, as the graphics card would each frame), and
## only what hangs from the arms is kept: a still mesh of the forearms and
## hands, a few thousand triangles, no skeleton to animate, no shadow. It's
## given in the frame `CommanderHands` poses its gun in: forward is -z, the
## origin the knuckle of the trigger hand on the grip, and where the sight and
## muzzle are in it.
##
## Without the infantry pack (the browser build leaves it out) there's nothing
## to bake and the hands build their own simple rifle as before.

const Assets := preload("res://scripts/autoload/infantry_assets.gd")
## The bones whose flesh is kept: from the elbow to the fingertips (the upper
## arm runs back to a shoulder behind the lens, and carries the straps of the
## character's kit).
const ARM_BONES: Array[String] = ["ForeArm", "Hand"]
## How far the sleeve goes on past the elbow, straight back, so that its end is
## out of the picture in the widest field of view.
const SLEEVE_ON := 0.3
## On the carbine (its own frame: forward +z): the middle of the reflex
## sight's window, and the muzzle.
const SIGHT := Vector3(0.0, 0.155, 0.14)
const MUZZLE := Vector3(0.0, 0.102, 0.625)
## The reflex sight's window (in the gun's frame: x across, y up, z along),
## painted on the carbine's housing as if solid: its faces are taken out so
## the eye looks through it; and whatever stands inside the window's frame
## (the painted inner housing) goes too.
const WINDOW := AABB(Vector3(-0.0125, 0.168, -0.185), Vector3(0.025, 0.036, 0.1))
const WINDOW_INSIDE := AABB(Vector3(-0.0095, 0.166, -0.185), Vector3(0.019, 0.03, 0.1))

## The carbine's magazine below its well, in the gun's frame: taken off the
## rest of it, so the hand that changes it has it to carry.
const MAGAZINE := AABB(Vector3(-0.017, -0.12, -0.21), Vector3(0.034, 0.19, 0.112))

## How far the fingers of his other hand stay curled round what they hold, of
## how far the character has them.
const OPENED := 0.75

## The baked pose, once a game: {} without the assets.
static var _baked: Dictionary = {}
static var _tried := false


## All in the gun's frame, {} if the character or the carbine isn't there:
## "right_arm" the arm whose hand is on the grip, its finger along the trigger
## guard, "right_fist" and "left_fist" the same closed on a wheel, and its
## mirror image, "support_arm" the one that holds the handguard (each an ArrayMesh
## with the character's two surfaces, "arm_mats" its own materials for them,
## "cut_ends" where the first and last were cut at the elbow), "rifle" and
## "magazine" [[Mesh, Transform3D, Material]], and where the "sight", "muzzle"
## and "support" hand are.
## `host` is any node in the scene tree, to pose the character under (hidden,
## and gone again before the frame is drawn).
static func baked(host: Node) -> Dictionary:
	if not _tried and host.is_inside_tree():
		_tried = true
		_baked = _bake(host)
	return _baked


static func _bake(host: Node) -> Dictionary:
	if not ResourceLoader.exists(Assets.SWAT) or not ResourceLoader.exists(Assets.Rifle.SCENE):
		return {}
	var mc := MocapCharacter.new()
	var holder := Node3D.new()  # (posed and read, never drawn)
	holder.visible = false
	holder.add_child(mc)
	host.add_child(holder)
	var t0 := Time.get_ticks_usec()
	if not mc.build(MocapCharacter.MIXAMO_CLIPS, true):
		holder.free()
		return {}
	mc.advance(0.0, 0.0, "idle")
	if OS.has_environment("FL_DEBUG_LOAD"):
		print("FIRST PERSON ARMS character posed in %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var skel := mc.skeleton
	# his other hand opened a little: seen this close the character's is shut
	# tighter than a handguard or a magazine is thick
	for finger: String in ["Index", "Middle", "Ring", "Pinky"]:
		for joint: String in ["1", "2", "3"]:
			var bone: int = mc.bone_map["LeftHand" + finger + joint]
			skel.set_bone_pose_rotation(bone, skel.get_bone_rest(bone).basis.get_rotation_quaternion().slerp(skel.get_bone_pose_rotation(bone), OPENED))
	var weapon_at := mc.weapon.global_transform
	# The gun's frame: the carbine's own (forward +z) turned to face -z, its
	# origin on the carbine's centre line level with the trigger hand's knuckle.
	var knuckle := weapon_at.affine_inverse() * (skel.global_transform * skel.get_bone_global_pose(mc.hand).origin)
	var grip := Vector3(0.0, knuckle.y, knuckle.z)
	var to_gun := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -grip) * weapon_at.affine_inverse()
	var out := {}
	out["rifle"] = _rifle(mc.weapon, to_gun, false)
	out["magazine"] = _rifle(mc.weapon, to_gun, true)
	out["muzzle"] = to_gun * (weapon_at * MUZZLE)
	out["sight"] = to_gun * (weapon_at * SIGHT)
	# where the support hand's knuckles close round the handguard
	out["support"] = to_gun * (skel.global_transform * skel.get_bone_global_pose(int(mc.bone_map["LeftHandMiddle1"])).origin)
	for mesh: Node in mc.character.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.skin == null:
			continue
		var right := ArrayMesh.new()
		var support := ArrayMesh.new()
		var mats: Array[Material] = []
		var cut_right: Array[Vector3] = []
		var cut_support: Array[Vector3] = []
		for surface in mi.mesh.get_surface_count():
			var arm := _skin_arm(mi, surface, skel, mc.bone_map, to_gun, "Right", cut_right)
			var hand := _skin_arm(mi, surface, skel, mc.bone_map, to_gun, "Left", cut_support)
			if arm.is_empty() or hand.is_empty():
				continue
			right.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arm)
			support.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hand)
			mats.append(mi.mesh.surface_get_material(surface))
		out["right_arm"] = right
		out["support_arm"] = support
		out["arm_mats"] = mats
		out["cut_ends"] = {"right_arm": cut_right, "support_arm": cut_support}
		# for a vehicle's wheel or tiller, that hand as a whole fist, the
		# trigger finger closed like the rest, and its mirror image
		for joint: String in ["1", "2", "3"]:
			skel.set_bone_pose_rotation(int(mc.bone_map["RightHandIndex" + joint]), skel.get_bone_pose_rotation(int(mc.bone_map["RightHandMiddle" + joint])))
		var fist := ArrayMesh.new()
		var other := ArrayMesh.new()
		for surface in mi.mesh.get_surface_count():
			var arm := _skin_arm(mi, surface, skel, mc.bone_map, to_gun, "Right", [])
			if not arm.is_empty():
				fist.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arm)
				other.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _mirrored(arm))
		out["right_fist"] = fist
		out["left_fist"] = other
		out["surfaces"] = mi.mesh.get_surface_count()
		break
	holder.free()
	if OS.has_environment("FL_DEBUG_LOAD"):
		print("FIRST PERSON ARMS baked in %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	return out if out.has("right_arm") else {}


## The carbine's meshes (or its magazine's alone), each with its place in the
## gun's frame.
static func _rifle(weapon: Node3D, to_gun: Transform3D, magazine: bool) -> Array:
	var parts: Array = []
	for m: Node in weapon.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var xf := to_gun * mi.global_transform
		var mesh := _cut(mi.mesh, xf, magazine)
		if mesh.get_surface_count() > 0:
			parts.append([mesh, xf, mi.material_override])
	return parts


## The carbine's mesh with the faces of its sight's window (those facing the
## eye or the target, inside `WINDOW`) cut out, its charging handle
## (ViewmodelCarbine has a better one) and its magazine too; or
## (`magazine`) the magazine and nothing else.
static func _cut(mesh: Mesh, xf: Transform3D, magazine: bool) -> Mesh:
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if index.is_empty():
			index.resize(verts.size())
			for i in verts.size():
				index[i] = i
		var kept := PackedInt32Array()
		for i in range(0, index.size(), 3):
			var a := xf * verts[index[i]]
			var b := xf * verts[index[i + 1]]
			var c := xf * verts[index[i + 2]]
			var n := (b - a).cross(c - a).normalized()
			var mid := (a + b + c) / 3.0
			if (MAGAZINE.has_point(a) and MAGAZINE.has_point(b) and MAGAZINE.has_point(c)) != magazine:
				continue
			if ViewmodelCarbine.HANDLE.has_point(a) and ViewmodelCarbine.HANDLE.has_point(b) and ViewmodelCarbine.HANDLE.has_point(c):
				continue
			if (absf(n.z) > 0.7 and WINDOW.has_point(mid)) or WINDOW_INSIDE.has_point(mid):
				continue
			kept.append_array([index[i], index[i + 1], index[i + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		# (the importer's extra channels, unused by the rifle's material, need
		# their packing flags to go back in: left out)
		for extra: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			arrays[extra] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(surface))
	return out


## Mesh arrays turned into their mirror image across x = 0.
static func _mirrored(arrays: Array) -> Array:
	var out := arrays.duplicate(true)
	for channel: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		var points: PackedVector3Array = out[channel]
		for i in points.size():
			points[i].x = -points[i].x
		out[channel] = points
	var tangents: PackedFloat32Array = out[Mesh.ARRAY_TANGENT]
	for i in range(0, tangents.size(), 4):
		tangents[i] = -tangents[i]
		tangents[i + 3] = -tangents[i + 3]
	out[Mesh.ARRAY_TANGENT] = tangents
	var index: PackedInt32Array = out[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		var b := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = b
	out[Mesh.ARRAY_INDEX] = index
	return out


## One arm (`side`, "Left" or "Right") of one surface of the character, skinned
## to the pose, as mesh arrays in the gun's frame ([] if none of it is that
## arm). Where it was cut at the elbow, each edge goes on straight back by
## SLEEVE_ON, in the cloth before it turned about; where that ends goes in `cut`.
static func _skin_arm(mi: MeshInstance3D, surface: int, skel: Skeleton3D, bone_map: Dictionary, to_gun: Transform3D, side: String, cut: Array[Vector3]) -> Array:
	var src := mi.mesh.surface_get_arrays(surface)
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = src[Mesh.ARRAY_TANGENT] if src[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var uvs: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var per := bones.size() / verts.size()
	# each bind's matrix: the bone's posed place times its bind pose, and
	# whether it's one of the arm's
	var skin := mi.skin
	var bind_xf: Array[Transform3D] = []
	var bind_arm: Array[bool] = []
	for b in skin.get_bind_count():
		var bone_name := String(skin.get_bind_name(b)).replace("mixamorig_", "").replace("mixamorig:", "")
		var bone: int = int(bone_map.get(bone_name, skin.get_bind_bone(b)))
		bind_xf.append(skel.global_transform * skel.get_bone_global_pose(bone) * skin.get_bind_pose(b))
		var arm := false
		for part: String in ARM_BONES:
			if bone_name == side + part or (part == "Hand" and bone_name.begins_with(side + "Hand")):
				arm = true
		bind_arm.append(arm)
	var keep := PackedInt32Array()
	keep.resize(verts.size())
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_t := PackedFloat32Array()
	var out_uv := PackedVector2Array()
	for v in verts.size():
		keep[v] = -1
		var arm_w := 0.0
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		var t := Vector3.ZERO
		var has_t := tangents.size() >= (v + 1) * 4
		var tv := Vector3(tangents[v * 4], tangents[v * 4 + 1], tangents[v * 4 + 2]) if has_t else Vector3.ZERO
		for k in per:
			var w: float = weights[v * per + k]
			if w <= 0.0:
				continue
			var b: int = bones[v * per + k]
			var xf := bind_xf[b]
			p += xf * verts[v] * w
			n += xf.basis * norms[v] * w
			t += xf.basis * tv * w
			if bind_arm[b]:
				arm_w += w
		if arm_w < 0.5:
			continue
		keep[v] = out_v.size()
		out_v.append(to_gun * p)
		out_n.append((to_gun.basis * n).normalized())
		var tg := (to_gun.basis * t).normalized()
		out_t.append_array([tg.x, tg.y, tg.z, tangents[v * 4 + 3] if has_t else 1.0])
		out_uv.append(uvs[v])
	var elbow := skel.get_bone_global_pose(int(bone_map[side + "ForeArm"])).origin
	var wrist := skel.get_bone_global_pose(int(bone_map[side + "Hand"])).origin
	var back := (to_gun.basis * (skel.global_transform.basis * (elbow - wrist))).normalized()
	var out_i := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var a := keep[index[i]]
		var b := keep[index[i + 1]]
		var c := keep[index[i + 2]]
		if a >= 0 and b >= 0 and c >= 0:
			out_i.append_array([a, b, c])
			continue
		var edge := PackedInt32Array([a, b] if c < 0 else ([b, c] if a < 0 else [c, a]))
		if edge[0] < 0 or edge[1] < 0:
			continue
		# (which way the picture runs along the arm, from the corner lost)
		var lost: int = index[i + (2 if c < 0 else (0 if a < 0 else 1))]
		var run := maxf(0.01, (_skinned(verts[lost], lost, per, bones, weights, bind_xf, to_gun) - (out_v[edge[0]] + out_v[edge[1]]) * 0.5).length())
		var per_metre := (uvs[lost] - (out_uv[edge[0]] + out_uv[edge[1]]) * 0.5) / run
		var on := out_v.size()
		for k in edge:
			out_v.append(out_v[k] + back * SLEEVE_ON)
			out_n.append(out_n[k])
			for t in 4:
				out_t.append(out_t[k * 4 + t])
			out_uv.append(out_uv[k] - per_metre * SLEEVE_ON)
			cut.append(out_v[out_v.size() - 1])
		out_i.append_array([edge[0], edge[1], on + 1, edge[0], on + 1, on])
	if out_i.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_TANGENT] = out_t
	arrays[Mesh.ARRAY_TEX_UV] = out_uv
	arrays[Mesh.ARRAY_INDEX] = out_i
	return arrays


## Where the pose puts one of the character's vertices, in the gun's frame.
static func _skinned(at: Vector3, v: int, per: int, bones: PackedInt32Array, weights: PackedFloat32Array, bind_xf: Array[Transform3D], to_gun: Transform3D) -> Vector3:
	var p := Vector3.ZERO
	for k in per:
		p += bind_xf[bones[v * per + k]] * at * weights[v * per + k]
	return to_gun * p
