class_name ShadowProxies
extends RefCounted
## The sun draws its shadow maps in four cascades, and every mesh in one is
## drawn again into it: a house merged into a mesh per material (plaster,
## brick, timber, glass, its paint and fittings) was a dozen draws a cascade,
## and a town in view several thousand a frame, more than the scene itself.
## A shadow needs only the shape, not the materials, so a model's opaque
## surfaces cast it together, from one mesh of all their triangles that is
## drawn into the shadow maps only (the meshes the eye sees cast none). Our
## surface shader moves no vertex, and writes depth for every pixel but the
## ground cut away under a crater, so the shape is exactly the one they cast;
## foliage (cut-out leaves, swaying) and anything else casts its own.
##
## Mats.merge_static and StructureView give merged models their proxies.


## Whether a merged group may cast through the proxy: it casts, is drawn with
## the surface shader, and is not ground cut away under a crater.
static func _proxy_eligible(g: Dictionary) -> bool:
	var m: ShaderMaterial = g.mat
	return int(g.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.shader == Mats.shader() and m.get_shader_parameter("crater_cut") != true


## The groups that would cast through a proxy, by key.
static func casters_of(groups: Dictionary) -> Array:
	var out := []
	for key: Variant in groups:
		if _proxy_eligible(groups[key]):
			out.append(key)
	return out


## How many groups cast a shadow at all.
static func casting_count(groups: Dictionary) -> int:
	var n := 0
	for g: Dictionary in groups.values():
		if int(g.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			n += 1
	return n


## A merged mesh that now casts its shadow through the proxy beside it. It
## remembers what it cast, so merging it again (a damaged house, a block of
## houses batched) still knows.
static func cast_through_proxy(mi: MeshInstance3D, shadow: int) -> void:
	mi.set_meta(&"shadow", shadow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## What a mesh casts, the proxy aside.
static func shadow_of(mi: GeometryInstance3D) -> int:
	return int(mi.get_meta(&"shadow", mi.cast_shadow))


## One shadows-only mesh of the `keys` groups' triangles, under `root`.
static func add_proxy(root: Node3D, groups: Dictionary, keys: Array) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var lod := {}
	for key: Variant in keys:
		MergeLods.add_lod(lod, groups[key].get("lod", []), v.size(), 1.0)
		v.append_array(groups[key].v)
		n.append_array(groups[key].n)
	var mi := shadow_proxy_node(v, n, false, lod.get("lod", []))
	root.add_child(mi)
	return mi


## A shadows-only mesh of these triangles (a plain list, with their normals,
## which the shadow's normal bias reads). `dynamic` lets parts be blanked out
## of it later (StructureView's batches).
static func shadow_proxy_node(v: PackedVector3Array, n: PackedVector3Array, dynamic := false, lod: Array = []) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var lods := {}
	if not lod.is_empty():
		MergeLods.grow_iota(v.size())
		lods = MergeLods.lod_surface(arrays, lod, v.size(), MergeLods.iota_table)
	var am := ArrayMesh.new()
	Mats.pack(am, arrays, lods, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if dynamic else 0)
	if Mats.bench:
		Mats.bench_note(am, arrays, lods)
	return shadow_proxy_of(am)


## A shadows-only instance of a mesh made for it (see shadow_proxy_node).
static func shadow_proxy_of(am: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = &"ShadowProxy"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.lod_bias = SHADOW_LOD_BIAS
	mi.set_meta(&"shadow_proxy", true)
	return mi


## A merged mesh that can't share a proxy (it alone casts in its block, or its
## material isn't the surface shader: a wood's crowns, paving cut over a
## crater) casts instead through a shadows-only twin: the same mesh and
## material, so its leaves sway and its holes show in the shadow as before,
## but at `bias`, so each of the sun's maps takes a lighter version of it.
## The same draws as the mesh casting for itself.
static func cast_through_twin(mi: MeshInstance3D, bias: float) -> MeshInstance3D:
	var twin := MeshInstance3D.new()
	twin.name = &"ShadowTwin"
	twin.mesh = mi.mesh
	twin.material_override = mi.material_override
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.lod_bias = mi.lod_bias * bias
	twin.layers = mi.layers
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return twin


## How much sooner a shadow proxy steps down its levels of detail than the
## meshes it shadows for (GeometryInstance3D.lod_bias; 1 is the same). The sun
## draws a block's proxy into each of its four shadow maps, three times the
## triangles the view itself draws, and a shadow a few texels across shows
## none of the detail: at a quarter, a 3 km battle's shadows were some 1.6
## million triangles lighter and looked the same.
const SHADOW_LOD_BIAS := 0.25
## The same for a distant mesh's shadow (attach_distance_lod): from 100 m
## out a cascade's texel is wider than the detail its first levels keep.
const DISTANT_SHADOW_LOD_BIAS := 0.1


## One shape drawn many times over (a track's shoes, a wall's sandbags) casts
## through a second, shadows-only instance of the same MultiMesh under it. The
## two share the transforms, so laying the shoes afresh moves both at once, but
## each picks its own level of detail: cast by the MultiMesh the eye sees, every
## pad and pin of a track was drawn into all four shadow maps, four times what
## the rest of the tank cast.
static func cast_copies_through_proxy(mmi: MultiMeshInstance3D) -> MultiMeshInstance3D:
	var proxy := MultiMeshInstance3D.new()
	proxy.name = &"ShadowProxy"
	proxy.multimesh = mmi.multimesh
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	proxy.lod_bias = SHADOW_LOD_BIAS
	proxy.set_meta(&"shadow_proxy", true)
	mmi.set_meta(&"shadow", mmi.cast_shadow)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.add_child(proxy)
	return proxy
