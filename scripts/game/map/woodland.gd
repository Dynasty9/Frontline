class_name Woodland
extends RefCounted
## Cosmetic woodland strata follow real canopies without changing cover or gameplay RNG.

const JoinedLods := preload("res://scripts/game/rendering/joined_lods.gd")

var meshes: Array[Mesh] = []
var materials: Array[ShaderMaterial] = []
var aabbs: Array[AABB] = []  # the meshes' bounds, read on Grass's worker thread (place)
## The scanned stump: standing on its own here and there, and pressed down
## round the foot of every tree as its root flare.
const STUMP := 6
## What each casts its shadow with. The scan is some fifty loose pieces that
## nearly meet, so the importer calls its lighter versions half a metre off and
## the renderer never drew one: every tree near the camera put 2,200 triangles
## of flare into each shadow map, an eighth of all a town's shadows drew. The
## first of those versions (1,085) is really within a few centimetres, and a
## standing stump casts with it. The ones after have lost pieces of the top, so
## a flare, pressed to a quarter of the height, casts with one made here, the
## pieces joined first where they come within a twentieth of a metre (some
## 550). (tests/unit/root_flares.gd holds both to the full scan's shadow.)
const FLARE_JOINS := 20.0
const FLARE_MOST := 0.4
var stump_shadow: Mesh
var flare_shadow: Mesh

func setup() -> void:
	meshes = [preload("res://assets/foliage/woodland/fern_02-0.res"), preload("res://assets/foliage/woodland/dead_tree_trunk_02-0.res"), _litter(), _fungi(), _butterfly(), preload("res://assets/foliage/woodland/fern_02-1.res"), preload("res://assets/foliage/woodland/tree_stump_01-0.res"), preload("res://assets/foliage/woodland/nettle_plant-0.res"), preload("res://assets/foliage/woodland/nettle_plant-4.res"), preload("res://assets/foliage/woodland/rock_moss_set_01-0.res"), preload("res://assets/foliage/woodland/rock_moss_set_01-2.res"), preload("res://assets/foliage/woodland/grass_medium_01-3.res"), preload("res://assets/foliage/woodland/grass_medium_01-4.res"), preload("res://assets/foliage/woodland/pine_sapling_small-0-leaves.res"), preload("res://assets/foliage/woodland/pine_sapling_small-0-trunk.res"), preload("res://assets/foliage/woodland/pine_sapling_small-1-leaves.res"), preload("res://assets/foliage/woodland/pine_sapling_small-1-trunk.res")]
	meshes.append(preload("res://assets/foliage/woodland/shrub_02-1.res"))
	meshes.append(_well())
	var types := [0, 1, 2, 3, 4, 0, 1, 5, 5, 6, 6, 5, 5, 5, 1, 5, 1, 5, 7]
	var scans := ["fern_02", "dead_tree_trunk_02", "", "", "", "fern_02", "tree_stump_01", "nettle_plant", "nettle_plant", "rock_moss_set_01", "rock_moss_set_01", "grass_medium_01", "grass_medium_01", "pine_sapling_small-twig", "pine_sapling_small-bark", "pine_sapling_small-twig", "pine_sapling_small-bark"]
	scans.append("shrub_02")
	scans.append("")
	var flags := CloudShadow.BACKLIGHT | CloudShadow.NO_SPECULAR | CloudShadow.FOLD | CloudShadow.PROBES_VERTEX
	var shader := CloudShadow.make(MapDims.shader(SHADER), flags)
	# (the light off GrassLight's maps, where there are any: the grass's)
	var packed := CloudShadow.make(MapDims.shader("#define WOOD_PACKED\n#define PROBE_V_LOCAL\n" + SHADER), flags | CloudShadow.PROBES_MAP) if Grass._light_map() and PACK else shader
	var solid := CloudShadow.make(MapDims.shader("#define WOOD_SOLID\n" + SHADER), flags) if OPAQUE_SOLIDS else shader
	for i in meshes.size():
		var material := ShaderMaterial.new()
		material.shader = (packed if types[i] in PACKED else shader) if types[i] in CUT_OUT else solid
		if i in COST_KINDS:
			material.shader = _cost_shader(flags)
		material.set_shader_parameter("kind", types[i])
		material.set_shader_parameter("evergreen", i in [13, 15])  # (the pine saplings' needles keep their green in winter)
		if scans[i] != "":
			material.set_shader_parameter("surface", load("res://assets/foliage/woodland/%s-color.png" % scans[i]))
			material.set_shader_parameter("surface_map", load("res://assets/foliage/woodland/%s-surface.png" % scans[i]))
		elif i == 4:
			material.set_shader_parameter("surface", load("res://assets/foliage/woodland/small-tortoiseshell.jpg"))
		else:
			material.set_shader_parameter("surface", Pictures.of("res://assets/foliage/broadleaf.png"))
		materials.append(material)
		aabbs.append(meshes[i].get_aabb())
	var scan: ArrayMesh = meshes[STUMP]
	var arrays := scan.surface_get_arrays(0)
	stump_shadow = _version(scan, arrays, MergeLods.engine_lods(scan, 0)[0][1])
	flare_shadow = _version(scan, arrays, JoinedLods.levels(arrays, FLARE_MOST, false, FLARE_JOINS).values().back())


## `mesh` drawn with only these triangles over its corners (`arrays`).
static func _version(mesh: ArrayMesh, arrays: Array, triangles: PackedInt32Array) -> ArrayMesh:
	arrays = arrays.duplicate()
	arrays[Mesh.ARRAY_INDEX] = triangles
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mesh.surface_get_format(0))
	return out


## The trees whose floor reaches into a chunk (main thread: the world's index).
static func trees_near(grass: Grass, cell: Vector2i) -> Array[Vector3]:
	var origin := Vector3(cell.x * Grass.CHUNK, 0, cell.y * Grass.CHUNK)
	var trees: Array[Vector3] = []
	for tree: Variant in grass.atmo.world.structures_near(origin + Vector3(16, 0, 16), 32.0):
		if tree.skind == StructureKind.TREE and (int(tree.variant) & 16) == 0:
			trees.append(tree.position)
	return trees


## Where the forest floor's plants go in a chunk: on Grass's worker thread, from
## the job's own copies of the ground (Grass.ChunkJob), never the live world.
static func place(job: Grass.ChunkJob, aabbs_v: Array[AABB]) -> void:
	var cell := job.cell
	var trees := job.trees
	if trees.is_empty():
		return
	var origin := Vector3(cell.x * Grass.CHUNK, 0, cell.y * Grass.CHUNK)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + job.seed + 81731
	var transforms := []
	var colors := []
	for i in aabbs_v.size():
		transforms.append([])
		colors.append([])
	for i in (1200 if job.level == 2 else 400):
		var p := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		if absf(p.x) >= job.half or absf(p.z) >= job.half or job.is_blocked(p):
			continue
		# (the trees before the ground: a far cheaper test, and drawing nothing from the generator)
		var distance := INF
		for tree: Vector3 in trees:
			distance = minf(distance, Vector2(p.x - tree.x, p.z - tree.z).length())
		if distance < 0.65 or distance > 6.0 or job.amount(p) <= 0.1:
			continue
		var patch := job.noise.get_noise_2d(p.x * 2.5, p.z * 2.5)
		if rng.randf() > smoothstep(-0.4, 0.25, patch):
			continue
		var choice := rng.randf()
		var kind := 0 if rng.randf() < 0.4 else 5
		if choice > 0.97 and transforms[4].is_empty():
			kind = 4
		elif choice > 0.965 and distance < 3.0:
			kind = 3
		elif choice > 0.94 and distance > 2.5 and transforms[13].size() + transforms[15].size() < 4:
			kind = 13 if rng.randf() < 0.5 else 15
		elif choice > 0.92 and transforms[6].is_empty():
			kind = 6
		elif choice > 0.88 and transforms[1].is_empty() and distance > 2.4:
			kind = 1
		elif choice > 0.85 and transforms[9].size() + transforms[10].size() < 3:
			kind = 9 if rng.randf() < 0.5 else 10
		elif choice > 0.78:
			kind = 2
		elif choice > 0.6:
			kind = 11 if rng.randf() < 0.5 else 12
		elif choice > 0.55:
			kind = 17
		elif choice > 0.48:
			kind = 7 if rng.randf() < 0.65 else 8
		var damp := job.moisture(p)
		if kind in [0, 3, 5] and damp < 0.25:
			continue
		var yaw := rng.randf() * TAU
		var scale := rng.randf_range(0.7, 1.4)
		if kind == 1:
			scale = rng.randf_range(0.65, 1.0)
		elif kind in [9, 10]:
			scale = rng.randf_range(0.22, 0.5)
		elif kind in [13, 15]:
			scale = rng.randf_range(1.1, 1.8)
		elif kind == 5:
			scale = rng.randf_range(1.2, 2.0)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale * rng.randf_range(0.8, 1.15), scale))
		var bounds := aabbs_v[kind]
		var clear := true
		# Sample the complete footprint, including the ends of four-metre fallen trunks.
		for x in range(floori(bounds.position.x * scale), ceili(bounds.end.x * scale) + 1):
			for z in range(floori(bounds.position.z * scale), ceili(bounds.end.z * scale) + 1):
				if job.is_blocked(p + Basis(Vector3.UP, yaw) * Vector3(x, 0, z)):
					clear = false
		if not clear:
			continue
		if kind == 1:
			p.y -= 0.55 * scale  # heavy wood settles into litter; thin broken twigs do not prop it up
		if kind in [9, 10]:
			p.y -= 0.3 * scale
		transforms[kind].append(Transform3D(basis, p))
		colors[kind].append(Color(rng.randf(), rng.randf(), damp, 0))
		if kind in [13, 15]:
			transforms[kind + 1].append(Transform3D(basis, p))
			colors[kind + 1].append(colors[kind].back())
	# Plants root beside solid deadwood and stones, rather than through their tops.
	var obstacles := []
	for kind: int in [1, 6, 9, 10]:
		for pose: Transform3D in transforms[kind]:
			obstacles.append([pose.affine_inverse(), aabbs_v[kind]])
	for kind: int in [0, 3, 5, 7, 8, 11, 12, 13, 15, 17]:
		for index in range(transforms[kind].size() - 1, -1, -1):
			var pose: Transform3D = transforms[kind][index]
			for obstacle: Array in obstacles:
				var local: Vector3 = obstacle[0] * pose.origin
				var bounds: AABB = obstacle[1]
				if local.x < bounds.position.x or local.x > bounds.end.x or local.z < bounds.position.z or local.z > bounds.end.z:
					continue
				transforms[kind].remove_at(index)
				colors[kind].remove_at(index)
				if kind in [13, 15]:
					transforms[kind + 1].remove_at(index)
					colors[kind + 1].remove_at(index)
				break
	# Broad root skirts bury the seam where a tree's vertical trunk meets the soil.
	for tree: Vector3 in trees:
		if floori(tree.x / Grass.CHUNK) != cell.x or floori(tree.z / Grass.CHUNK) != cell.y or job.is_blocked(tree) or job.amount(tree) <= 0.1:
			continue
		var scale := rng.randf_range(0.55, 0.8)
		transforms[6].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scale, 0.24, scale)), Vector3(tree.x, -0.04, tree.z)))
		colors[6].append(Color(rng.randf(), 0, 0.5, 1))
		# (in snow, the well round the trunk the crown kept the snow off)
		var well := rng.randf_range(1.0, 1.7)
		transforms[18].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(well, 1.0, well)), Vector3(tree.x, 0, tree.z)))
		colors[18].append(Color(rng.randf(), rng.randf(), 0.5, 0))
	job.wood_xf = transforms
	job.wood_cd = colors


## The kinds (the shader's `kind`) drawn through holes in their pictures (ferns,
## nettles, grasses, needles, litter, the snow's well). The rest (deadwood,
## stumps, stones, toadstools, butterflies) are solid, and drawn as solid: a
## shader that can cut a hole in a pixel can't be drawn front to back with the
## hidden pixels skipped, nor its shadow without running it (FL_WOOD_ALL_CUT=1:
## all with holes, as before, to compare).
const CUT_OUT: Array[int] = [0, 2, 5, 7]
## The kinds (likewise) small enough to take their light as a whole plant:
## ferns, nettles, grasses, saplings' needles, the shrub (FL_WOOD_PACK=0: at
## every corner, as the rest do, to compare).
const PACKED: Array[int] = [0, 5]
static var PACK := OS.get_environment("FL_WOOD_PACK") != "0"
static var OPAQUE_SOLIDS := not OS.has_environment("FL_WOOD_ALL_CUT")


## The scans' lighter versions are taken this much sooner than the engine
## would (its lod_bias). By its own measure a stump's first lighter version,
## within a few centimetres of the scan, would wait till it was 900 m off: so
## every stump, rock and nettle in reach drew all its triangles, two or three
## thousand on something a few dozen pixels across (1.7 ms of the frame close
## to the ground on the MacBook). At 0.05 it comes in at about 50 m.
## The saplings' needles and the ferns keep the engine's choice: their
## lighter versions change the fronds' shapes where the eye can tell. So do
## the fallen trunk and the shrub: their lighter versions leave out the loose
## twigs and the pale dry stems.
const LIGHTER := 0.05
const FULL_DETAIL: Array[int] = [0, 1, 5, 13, 15, 17]
## FL_WOOD_LOD_BIAS=b: every kind at that bias instead (1: the engine's own), to compare.
static var LOD_BIAS := float(OS.get_environment("FL_WOOD_LOD_BIAS")) if OS.has_environment("FL_WOOD_LOD_BIAS") else 0.0


## Measuring what one kind's drawing is made of: FL_WOOD_COST=solid,unshaded,...
## leaves those parts out of the kinds in FL_WOOD_COST_KIND (5, the big fern,
## unless told): solid (no holes cut), unshaded (no lights), norecv (no shadows
## read), noprobes (the engine's own ambient), nomap (no surface map), nomarks
## (no burnt or thawed ground).
static var COST_KINDS: Array[int] = _cost_kinds()


static func _cost_kinds() -> Array[int]:
	var out: Array[int] = []
	if OS.has_environment("FL_WOOD_COST"):
		var kinds := OS.get_environment("FL_WOOD_COST_KIND") if OS.has_environment("FL_WOOD_COST_KIND") else "5"
		for part in kinds.split(",", false):
			out.append(int(part))
	return out


static func _cost_shader(flags: int) -> Shader:
	var parts := OS.get_environment("FL_WOOD_COST").split(",", false)
	var src := SHADER
	if "unshaded" in parts:
		src = src.replace("render_mode cull_disabled,", "render_mode unshaded, cull_disabled,")
	if "norecv" in parts:
		src = src.replace("render_mode cull_disabled,", "render_mode shadows_disabled, cull_disabled,")
	if "nomap" in parts:
		src = src.replace("vec4 detail = texture(surface_map, UV);", "vec4 detail = vec4(0.5, 0.5, 1.0, 0.9);")
	if "nomarks" in parts:
		src = src.replace("vec2 marks = terrain_heights(scar, uv);", "vec2 marks = vec2(0.0);")
	if "solid" in parts:
		src = "#define WOOD_SOLID\n" + src
	if "noprobes" in parts:
		flags &= ~CloudShadow.PROBES_VERTEX
	return CloudShadow.make(MapDims.shader(src), flags)


## FL_WOOD_LOD=5:0.5,0:0.3: those kinds at those lod_bias, the rest as they are.
static var LOD_OF: Dictionary = _lod_of()


static func _lod_of() -> Dictionary:
	var out := {}
	for part in OS.get_environment("FL_WOOD_LOD").split(",", false):
		out[int(part.get_slice(":", 0))] = float(part.get_slice(":", 1))
	return out


## The kinds that cast shadows (FL_WOOD_CASTERS=1,6,...: only these, to price
## each one's shadow; empty: none).
static var CASTERS: Array[int] = _casters()


static func _casters() -> Array[int]:
	var out: Array[int] = [1, 6, 9, 10, 13, 14, 15, 16]
	if OS.has_environment("FL_WOOD_CASTERS"):
		out.clear()
		for part in OS.get_environment("FL_WOOD_CASTERS").split(",", false):
			out.append(int(part))
	return out


## The forest floor's meshes for what place() worked out (main thread).
func add_nodes(grass: Grass, job: Grass.ChunkJob, nodes: Array) -> void:
	var transforms := job.wood_xf
	var colors := job.wood_cd
	for i in transforms.size():
		if transforms[i].is_empty():
			continue
		# Reserve fauna placements even when hidden, so weather and Wildlife settings
		# do not change the random sequence and rearrange plants, rocks or deadwood.
		if i == 4 and (grass.atmo.mood not in ["day", "golden"] or int(Settings.get_v("wildlife")) == 0):
			continue
		if i == 18 and grass.atmo.mood != "snow":
			continue
		materials[i].set_shader_parameter("deform_tex", grass.mat.get_shader_parameter("deform_tex"))
		materials[i].set_shader_parameter("trench_mask", grass.mat.get_shader_parameter("trench_mask"))
		materials[i].set_shader_parameter("scar", grass.scar_tex)
		var node := grass._mm(meshes[i], materials[i], transforms[i], colors[i], 95.0 if i in [1, 6, 9, 10, 13, 14, 15, 16] else 65.0, StringName("Wood%d_" % i))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i in CASTERS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.lod_bias = LOD_BIAS if LOD_BIAS > 0.0 else float(LOD_OF.get(i, 1.0 if i in FULL_DETAIL else LIGHTER))
		# Wind and butterfly flight move beyond the imported mesh bounds.
		node.extra_cull_margin = 1.5
		if i == STUMP and i in CASTERS:
			_cast_lighter(node, transforms[i], colors[i])
		nodes.append(node)


## Has a patch's stumps and root flares cast their shadows through lighter
## copies under them, which only the shadow maps see.
func _cast_lighter(node: MultiMeshInstance3D, transforms: Array, colors: Array) -> void:
	for flares: bool in [false, true]:
		var xf := []
		var cd := []
		for i in transforms.size():
			if ((colors[i] as Color).a > 0.5) == flares:
				xf.append(transforms[i])
				cd.append(colors[i])
		if xf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = flare_shadow if flares else stump_shadow
		mm.instance_count = xf.size()
		mm.custom_aabb = node.multimesh.custom_aabb
		mm.buffer = Grass.instance_buffer(xf, cd)
		var caster := MultiMeshInstance3D.new()
		caster.name = &"FlareShadows" if flares else &"StumpShadows"
		caster.multimesh = mm
		caster.material_override = node.material_override
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.gi_mode = GeometryInstance3D.GI_MODE_DISABLED  # (what it stands in for is there already)
		caster.visibility_range_end = node.visibility_range_end
		caster.visibility_range_end_margin = node.visibility_range_end_margin
		caster.visibility_range_fade_mode = node.visibility_range_fade_mode
		caster.extra_cull_margin = node.extra_cull_margin
		caster.set_meta(&"shadow_proxy", true)
		node.add_child(caster)
	node.set_meta(&"shadow", node.cast_shadow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A tree's well in the snow: a disc a metre across before its scale, its
## vertex colour red how far out from the trunk (0 at it, 1 at the rim).
static func _well() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 0.35, 0.7, 1.0]
	for r in rings.size() - 1:
		for i in 20:
			var a0 := TAU * i / 20.0
			var a1 := TAU * (i + 1) / 20.0
			var quad := [Vector3(cos(a0), 0, sin(a0)) * rings[r], Vector3(cos(a1), 0, sin(a1)) * rings[r], Vector3(cos(a1), 0, sin(a1)) * rings[r + 1], Vector3(cos(a0), 0, sin(a0)) * rings[r + 1]]
			for index: int in [0, 2, 1, 0, 3, 2]:
				var p: Vector3 = quad[index]
				st.set_normal(Vector3.UP)
				st.set_color(Color(p.length(), 0, 0))
				st.set_uv(Vector2(p.x, p.z) * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(p + Vector3(0, 0.012, 0))
	return MeshArrays.commit(st)

static func _quad(st: SurfaceTool, points: Array, uv: Array, color := Color.WHITE) -> void:
	for index: int in [0, 2, 1, 0, 3, 2]:
		st.set_normal(Vector3.UP)
		st.set_color(color)
		st.set_uv(uv[index])
		st.add_vertex(points[index])

const UVS := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]

static func _litter() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	for i in 18:
		var center := Vector3(rng.randf_range(-0.65, 0.65), 0.003 + i * 0.0004, rng.randf_range(-0.65, 0.65))
		var angle := rng.randf() * TAU
		var side := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.02, 0.035)
		var along := Vector3(-sin(angle), 0.04, cos(angle)) * rng.randf_range(0.045, 0.075)
		_quad(st, [center-side-along, center+side-along, center+side+along, center-side+along], [Vector2(0.42, 0.24), Vector2(0.72, 0.24), Vector2(0.72, 0.005), Vector2(0.42, 0.005)])
	return MeshArrays.commit(st)

static func _fungi() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5519
	for i in 3:
		var radius := rng.randf_range(0.035, 0.075)
		var height := rng.randf_range(0.055, 0.12)
		var p := Vector3(rng.randf_range(-0.17, 0.17), 0, rng.randf_range(-0.13, 0.13))
		var lean := Vector2(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.012, 0.012))
		var profiles := [
			[Vector2(0.012, 0), Vector2(0.007, height * 0.5), Vector2(0.009, height)],
			[Vector2(0.001, height + radius * 0.26), Vector2(radius * 0.35, height + radius * 0.4), Vector2(radius * 0.75, height + radius * 0.27), Vector2(radius, height), Vector2(radius * 0.94, height - radius * 0.08), Vector2(radius * 0.4, height - radius * 0.12), Vector2(0.008, height * 0.85)]
		]
		for component in profiles.size():
			var profile: Array = profiles[component]
			for ring in profile.size() - 1:
				for segment in 16:
					for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var section: Vector2 = profile[ring + corner.y]
						var angle := TAU * (segment + corner.x) / 16.0
						var ripple := 1.0 + sin(angle * 5.0 + i) * 0.045
						var point := Vector3(cos(angle) * section.x * ripple, section.y, sin(angle) * section.x * ripple)
						point += Vector3(lean.x, 0, lean.y) * (section.y / height)
						st.set_color(Color(float(component), float(i) / 3.0, 0, 1))
						st.set_uv(Vector2(float(segment + corner.x) / 16.0, section.x / radius))
						st.set_smooth_group(0)
						st.add_vertex(p + point)
	st.generate_normals()
	return MeshArrays.commit(st)

static func _butterfly() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Trace the photographed wing; texture coordinates retain the real markings.
	var outline := [Vector2(208, 327), Vector2(207, 280), Vector2(207, 213), Vector2(211, 150), Vector2(218, 94), Vector2(237, 83), Vector2(268, 111), Vector2(290, 145), Vector2(315, 174), Vector2(344, 180), Vector2(365, 197), Vector2(389, 207), Vector2(413, 215), Vector2(418, 244), Vector2(420, 273), Vector2(431, 297), Vector2(436, 324), Vector2(417, 339), Vector2(389, 352), Vector2(350, 361), Vector2(305, 360), Vector2(257, 348)]
	for side: float in [-1.0, 1.0]:
		for i in range(1, outline.size() - 1):
			var triangle := [outline[0], outline[i], outline[i + 1]]
			if side < 0.0:
				triangle.reverse()
			for pixel: Vector2 in triangle:
				var offset: Vector2 = pixel - outline[0]
				var span := maxf(0.0, offset.dot(Vector2(0.274, -0.962))) * 0.00012
				var along: float = offset.dot(Vector2(0.962, 0.274)) * 0.00012 - 0.008
				st.set_normal(Vector3.UP)
				st.set_color(Color(1, 0, 0))
				st.set_uv(pixel / Vector2(593, 526))
				st.add_vertex(Vector3((span + 0.001) * side, 0, along))
	var body := [Vector2(-0.014, 0.0003), Vector2(-0.011, 0.0025), Vector2(-0.004, 0.0022), Vector2(0.006, 0.0015), Vector2(0.015, 0.0001)]
	for ring in body.size() - 1:
		for segment in 8:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var section: Vector2 = body[ring + corner.y]
				var angle := TAU * (segment + corner.x) / 8.0
				st.set_normal(Vector3(cos(angle), sin(angle), 0))
				st.set_color(Color(0, 0, 0))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(Vector3(cos(angle) * section.y, sin(angle) * section.y + 0.001, section.x))
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.001, 0.002, -0.013)
		var tip := Vector3(side * 0.005, 0.005, -0.025)
		_quad(st, [base - Vector3(0.00015, 0, 0), base + Vector3(0.00015, 0, 0), tip + Vector3(0.0003, 0, 0), tip - Vector3(0.0003, 0, 0)], UVS, Color(0, 0, 0))
	return MeshArrays.commit(st)

const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform sampler2DArray scar : filter_linear, repeat_disable;
uniform int kind = 0;
uniform bool evergreen = false;
global uniform float snow_cover;  // how deep the snow weather lies (Atmosphere._snow_tick)
// TERRAIN_TEXTURE_HELPER
// CLOUD_SHADOW
#ifdef WOOD_PACKED
// What a whole plant shares, handed to its pixels once a triangle and packed
// two to a word, not blended across it: a Mac's graphics card writes every
// number of every corner to memory, and a fern has 1,200 corners (GRASS_PACKED
// in Grass does the same). The light, the burnt ground and the thawed snow are
// read where the plant stands.
varying flat uvec4 wood_a;  // variation damp, burnt thawed, probe k e.x, e.y e.z
varying flat uvec2 wood_b;  // probe t.x t.y, t.z
varying vec2 wood_h;  // root_light, rise
#define PROBE_V_AT origin
#else
varying vec3 wpos;
varying float variation;
varying float damp;
varying float burnt;
varying float thawed;  // (snow) melted off by a fire or an engine (SnowMelt)
varying float rise;  // metres above its root
varying float root_light;
#endif
// (a hash without sin, so it holds steady at the map's far corners)
float wood_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float wood_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wood_hash(i), wood_hash(i + vec2(1.0, 0.0)), f.x), mix(wood_hash(i + vec2(0.0, 1.0)), wood_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
#ifdef WOOD_PACKED
	vec3 wpos;
	float variation;
	float damp;
	float burnt;
	float thawed;
	float rise;
	float root_light;
	float probe_v_k;
	vec3 probe_v_e;
	vec3 probe_v_t;
#endif
	root_light = smoothstep(0.0, 0.35, VERTEX.y);
	variation = INSTANCE_CUSTOM.r;
	damp = INSTANCE_CUSTOM.b;
	vec3 origin = MODEL_MATRIX[3].xyz;
	float scale = max(length(MODEL_MATRIX[1].xyz), 0.05);
	if (kind == 0 || kind == 5) {
		float gust = sin(TIME * 1.3 + origin.x * 0.2 + origin.z * 0.13) + sin(TIME * 2.7 + origin.z) * 0.3;
		VERTEX.x += gust * 0.045 * VERTEX.y * VERTEX.y;
		VERTEX.z += gust * 0.025 * VERTEX.y;
	}
	if (kind == 4) {
		float time = TIME * mix(0.85, 1.15, INSTANCE_CUSTOM.g) + variation * 50.0;
		float phase = time * 30.0;
		float fold = 0.35 + sin(phase) * 0.85;
		VERTEX.y += abs(VERTEX.x) * sin(fold) * COLOR.r;
		VERTEX.x *= mix(1.0, cos(fold), COLOR.r);
		vec2 velocity = vec2(cos(time * 0.8) * 0.44 + cos(time * 1.7) * 0.17, -sin(time * 0.65) * 0.36);
		float heading = atan(velocity.x, velocity.y);
		VERTEX.xz = mat2(vec2(cos(heading), -sin(heading)), vec2(sin(heading), cos(heading))) * VERTEX.xz;
		VERTEX += vec3(sin(time * 0.8) * 0.55 + sin(time * 1.7) * 0.1, 0.8 + sin(time * 1.7) * 0.18, cos(time * 0.65) * 0.55);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = (wpos.xz + __MAP_HALF__) / __MAP_SIZE__;
	float height = terrain_height(deform_tex, uv);
#ifdef WOOD_PACKED
	vec2 marks = terrain_heights(scar, (origin.xz + __MAP_HALF__) / __MAP_SIZE__);
#else
	vec2 marks = terrain_heights(scar, uv);
#endif
	burnt = marks.r;
	thawed = marks.g;
	rise = VERTEX.y * scale;
	// In snow the leaf litter, the toadstools and the root flares on the
	// woodland floor are buried (until a fire or an engine thaws them out
	// again; a flare is a heavy scan, and every tree has one in each shadow
	// cascade); round each trunk is a well the crown kept the snow off,
	// where the needles show (kind 7: only in snow).
	if ((kind == 2 || kind == 3 || (kind == 6 && INSTANCE_CUSTOM.a > 0.5)) && snow_cover * (1.0 - thawed) > 0.3) VERTEX *= 0.0;
	if (kind == 7 && snow_cover * (1.0 - thawed) < 0.25) VERTEX *= 0.0;
	if (textureLod(trench_mask, uv, 0.0).r > 0.3 || height - terrain_geology(deform_tex, uv) < -0.12 || (kind == 4 && burnt > 0.1)) VERTEX *= 0.0;
	VERTEX.y += height / scale;
	wpos.y += height;
	// PROBE_V_HERE
#ifdef WOOD_PACKED
	wood_h = vec2(root_light, rise);
	wood_a = uvec4(packHalf2x16(vec2(variation, damp)), packHalf2x16(vec2(burnt, thawed)), packHalf2x16(vec2(probe_v_k, probe_v_e.x)), packHalf2x16(probe_v_e.yz));
	wood_b = uvec2(packHalf2x16(probe_v_t.xy), packHalf2x16(vec2(probe_v_t.z, 0.0)));
#endif
}
void fragment() {
#ifdef WOOD_PACKED
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float root_light = wood_h.x;
	float rise = wood_h.y;
	vec2 pk_vd = unpackHalf2x16(wood_a.x);
	vec2 pk_bt = unpackHalf2x16(wood_a.y);
	vec2 pk_ke = unpackHalf2x16(wood_a.z);
	float variation = pk_vd.x;
	float damp = pk_vd.y;
	float burnt = pk_bt.x;
	float thawed = pk_bt.y;
	float probe_v_k = pk_ke.x;
	vec3 probe_v_e = vec3(pk_ke.y, unpackHalf2x16(wood_a.w));
	vec3 probe_v_t = vec3(unpackHalf2x16(wood_b.x), unpackHalf2x16(wood_b.y).x);
#endif
	vec4 photograph = texture(surface, UV);
	if (OUTPUT_IS_SRGB) photograph.rgb = mix(photograph.rgb / 12.92, pow((photograph.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), photograph.rgb));
	vec3 col = photograph.rgb;
#ifndef WOOD_SOLID
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.25;
	if (kind == 0 || kind == 2 || kind == 5) {
		ALPHA = photograph.a;
	}
#endif
	if (kind == 0 || kind == 5) col *= mix(vec3(0.62,0.76,0.55), vec3(0.88,0.92,0.72), variation) * mix(0.6, 1.0, root_light);
	if (kind == 1) col *= mix(vec3(0.55,0.52,0.43), vec3(0.8,0.83,0.65), variation);
	if (kind == 6) col *= mix(vec3(0.9), vec3(0.6,0.7,0.57), damp);
	if (kind == 2) col = vec3(dot(col, vec3(0.3,0.5,0.2))) * mix(vec3(0.5,0.38,0.22), vec3(0.8,0.58,0.32), variation);
	if (kind == 3) {
		float top = smoothstep(-0.1, 0.5, (INV_VIEW_MATRIX * vec4(NORMAL,0.0)).y);
		float grain = sin(UV.x * 173.0 + sin(UV.y * 59.0)) * 0.5 + 0.5;
		float gills = pow(abs(sin(UV.x * 150.8)), 4.0);
		vec3 stem = vec3(0.25, 0.19, 0.11) * (0.85 + grain * 0.15);
		vec3 cap = mix(vec3(0.075, 0.035, 0.012), vec3(0.2, 0.105, 0.04), COLOR.g + UV.y * 0.3);
		cap *= 0.85 + grain * 0.15;
		col = mix(stem, mix(vec3(0.18, 0.13, 0.075) * (0.65 + gills * 0.35), cap, top), COLOR.r);
	}
	if (kind == 7) {
		// (needles and dead leaves, darker in the damp; the rim ragged)
		float litter = wood_noise(wpos.xz * 4.1) * 0.6 + wood_noise(wpos.xz * 13.0) * 0.4;
		col = mix(vec3(0.035, 0.026, 0.017), vec3(0.085, 0.06, 0.035), litter) * mix(1.1, 0.75, damp);
#ifndef WOOD_SOLID
		ALPHA = 1.0 - smoothstep(0.55, 0.85, COLOR.r + (wood_noise(wpos.xz * 2.3 + variation * 9.0) - 0.5) * 0.45);
#endif
	}
	if (kind == 4) {
		vec3 wing = photograph.rgb * 0.8;
		if (!FRONT_FACING) wing = mix(vec3(dot(wing, vec3(0.3, 0.5, 0.2))), wing, 0.25) * vec3(0.45, 0.4, 0.32);
		col = mix(vec3(0.012, 0.009, 0.006), wing, COLOR.r);
	}
	col *= 1.0 - burnt * 0.85;
	// Snow (the snow weather): ferns and nettles die back to winter brown, the
	// saplings' needles keep their green. The stems' feet stand buried; on
	// deadwood, stumps and mossy stones it lies on the tops with crisp edges,
	// and the plants hold it in clumps on their upper leaves, one more than the
	// next. Not where it has burnt or thawed.
	float snowed = 0.0;
	if (snow_cover > 0.0 && kind != 4 && kind != 7) {
		float lies = snow_cover * (1.0 - thawed) * (1.0 - burnt);
		if ((kind == 0 || kind == 5) && !evergreen) {
			col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.15, 0.95, 0.68), snow_cover * 0.65);
		}
		vec3 up_n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		float clump = wood_noise(wpos.xz * 1.9 + wpos.y * 1.3) * 0.65 + wood_noise(wpos.xz * 5.3 - wpos.y * 2.1) * 0.35;
		float plant = wood_noise(wpos.xz * 0.37 + 5.1);
		float buried = 1.0 - smoothstep(0.04, 0.12 + 0.08 * clump, rise);
		float top = 0.0;
		if (kind == 1 || kind == 6) {
			top = smoothstep(0.0, 0.08, (up_n.y - 0.5) * 2.4 + (clump - 0.5) * 1.3 + (plant - 0.5) * 0.4 - (1.0 - lies) * 1.6);
		} else {
			top = smoothstep(0.0, 0.14, abs(up_n.y) * 0.8 + (clump - 0.5) * 1.6 + (plant - 0.5) * 0.8 - 0.84 - (1.0 - lies) * 1.6);
		}
		snowed = max(top, buried * lies);
		col = mix(col, vec3(0.8, 0.83, 0.88) * (0.92 + 0.08 * clump), snowed);
	}
	if (OUTPUT_IS_SRGB) col = mix(col * 12.92, 1.055 * pow(max(col,vec3(0.0)),vec3(1.0/2.4)) - 0.055, step(vec3(0.0031308),col));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	if (kind == 0 || kind == 1 || kind == 5 || kind == 6) {
		vec4 detail = texture(surface_map, UV);
		NORMAL_MAP = vec3(detail.rg, 1.0);
		NORMAL_MAP_DEPTH = kind == 1 || kind == 6 ? 0.85 : 0.4;
		ROUGHNESS = clamp(detail.a, 0.65, 1.0);
		AO = detail.b * mix(0.75, 1.0, root_light);
		AO_LIGHT_AFFECT = 0.5;
	}
	ROUGHNESS = mix(ROUGHNESS, 0.85, snowed);
	BACKLIGHT = kind == 0 || kind == 5 ? vec3(0.05,0.08,0.02) * (1.0 - snowed) : vec3(0.0);
	if (kind == 0 || kind == 2 || kind == 4 || kind == 5 || kind == 7) {
		vec3 normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		normal.y = abs(normal.y);
		NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	}
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""
