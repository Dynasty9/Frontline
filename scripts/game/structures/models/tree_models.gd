class_name TreeModels
## The battlefield's trees: broadleaves, conifers and the burnt snags fire
## leaves, each one of a few shared shapes of its kind (see tree_model), built
## from the scanned bark and leaf-card parts. (Out of Structure, which places
## them: a tree is a structure the map plants.)


## the tree that falls when it is felled is the one that stood: broadleaf
## (a third are conifers); variant 1 is an orchard tree, 2 an alpine conifer,
## 3 a tall forest spruce (the pine forest's), 4 a street tree (always a broadleaf: a town plants limes and planes). With 16 set the
## fire has been through it: the same tree as a bare black snag. Every part
## of it is merged, so the parts go straight into the merged meshes (a
## battlefield has over a thousand trees, of twenty-odd parts each); `root`
## starts out empty.
##
## A tree is one of TREE_SHAPES shapes of its kind, its id choosing which and
## turning and sizing it, and it draws with that shape's meshes. Building every
## tree from its scanned parts (tens of thousands of leaf-card corners) took
## some 15 ms a tree: half a minute of a host's loading, a slow frame for each
## tree a client streamed in, and a read-back of each from the graphics card
## when the trees were merged into blocks. A wood of shared shapes, turned and
## sized, is how a game's forest is usually planted.
static func tree_model(root: Node3D, id: int, v: int) -> void:
	var snag := (v & 16) != 0
	var kind := v & 15
	var conifer := kind == 2 or kind == 3 or (kind == 0 and (id * 2654435761) % 100 < 34)
	var shape := posmod(hash(id * 92821 + 5), TREE_SHAPES)
	var template := _tree_shape(kind, conifer, snag, shape)
	# its own turn about the trunk, up to a sixth bigger or smaller, and its
	# crown a little wider one way than the other (so the same shape twice in
	# a row doesn't show)
	var turn := float(posmod(hash(id * 31 + 7), 3600)) / 3600.0 * TAU
	var font_size := 0.84 + 0.32 * float(posmod(hash(id * 17 + 3), 1000)) / 1000.0
	var wide := 0.9 + 0.2 * float(posmod(hash(id * 13 + 11), 1000)) / 1000.0
	var pose := Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(Vector3(font_size * wide, font_size, font_size / wide)), Vector3.ZERO)
	for part: Node3D in template.get_children():
		var copy := _copy_part(part)
		for meta in part.get_meta_list():
			copy.set_meta(meta, part.get_meta(meta))
		copy.transform = pose * part.transform
		root.add_child(copy)


## A copy of one of a tree shape's merged meshes. Not Node.duplicate: that
## reads every one of the shader's per-object values back from the renderer,
## and with the renderer on its own thread each read waits for it (a stall for
## every tree streamed into view). A shape's meshes come from Bake.commit and
## carry nothing but these, and per-object values only through Mats.set_inst.
static func _copy_part(part: Node3D) -> Node3D:
	var mi := part as MeshInstance3D
	if mi == null or mi.get_script() != null or mi.get_child_count() > 0:
		return part.duplicate() as Node3D
	var copy := MeshInstance3D.new()
	copy.name = mi.name
	copy.mesh = mi.mesh
	copy.skin = mi.skin
	copy.material_override = mi.material_override
	copy.material_overlay = mi.material_overlay
	for i in mi.get_surface_override_material_count():
		copy.set_surface_override_material(i, mi.get_surface_override_material(i))
	copy.cast_shadow = mi.cast_shadow
	copy.layers = mi.layers
	copy.gi_mode = mi.gi_mode
	copy.visible = mi.visible
	copy.lod_bias = mi.lod_bias
	copy.extra_cull_margin = mi.extra_cull_margin
	copy.custom_aabb = mi.custom_aabb
	copy.visibility_range_begin = mi.visibility_range_begin
	copy.visibility_range_begin_margin = mi.visibility_range_begin_margin
	copy.visibility_range_end = mi.visibility_range_end
	copy.visibility_range_end_margin = mi.visibility_range_end_margin
	copy.visibility_range_fade_mode = mi.visibility_range_fade_mode
	copy.transparency = mi.transparency
	copy.ignore_occlusion_culling = mi.ignore_occlusion_culling
	var own: Dictionary = mi.get_meta(&"inst_own", {})
	for param: StringName in own:
		copy.set_instance_shader_parameter(param, own[param])
	return copy


const TREE_SHAPES := 24
static var _tree_shapes := {}  # kind/conifer/snag/shape -> the shape's parts, out of the tree


## One of the shapes the trees of a kind come in, made the first time it's
## wanted: every tree of that shape is a copy of it, turned and sized.
static func _tree_shape(kind: int, conifer: bool, snag: bool, shape: int) -> Node3D:
	var key := "%d/%s/%s/%d" % [kind, conifer, snag, shape]
	var template: Node3D = _tree_shapes.get(key)
	if template == null:
		template = Node3D.new()
		_snag = snag
		var rng := RandomNumberGenerator.new()
		rng.seed = (shape + 1) * 7919 + kind + (100 if conifer else 0)
		var bake := Mats.Bake.new()
		if kind == 3:
			_forest_spruce(bake, rng)
		elif conifer:
			_conifer(bake, rng)
		else:
			_broadleaf(bake, rng, kind == 1)
		_snag = false
		bake.commit(template)
		_tree_shapes[key] = template
	return template


## The kinds of living tree a map plants (tree_model: a kind, and whether it
## came out a conifer), each in TREE_SHAPES shapes.
const TREE_KINDS: Array[Array] = [[0, false], [0, true], [1, false], [2, true], [3, true]]
static var _trees_warmed := 0


## The trees' shapes made ahead, for up to `budget_us` a call (and at least
## one), while the menu is up: a battle's opening view has a few hundred trees
## in some eighty of the shapes, each a couple of milliseconds to make the
## first time, a sixth of a second of every loading screen. They're kept from
## one battle to the next. True once they're all made.
static func warm_tree_shapes(budget_us: int) -> bool:
	var started := Time.get_ticks_usec()
	var kept := Mats.keep_flat
	Mats.keep_flat = true  # (as a view's trees are built: their triangles kept for the blocks they're merged into)
	while _trees_warmed < TREE_KINDS.size() * TREE_SHAPES:
		var kind: Array = TREE_KINDS[_trees_warmed / TREE_SHAPES]
		_tree_shape(kind[0], kind[1], false, _trees_warmed % TREE_SHAPES)
		_trees_warmed += 1
		if Time.get_ticks_usec() - started >= budget_us:
			break
	Mats.keep_flat = kept
	return _trees_warmed >= TREE_KINDS.size() * TREE_SHAPES


## The shapes let go (they were never in the tree): the tests, and the game's end.
static func clear_tree_shapes() -> void:
	_trees_warmed = 0
	for template: Node3D in _tree_shapes.values():
		template.free()
	_tree_shapes.clear()


static var _snag := false  # building a burnt tree: charred limbs, no leaves
const C_CHAR := Color(0.07, 0.06, 0.05)


## The scanned trees' meshes, held for the battle. Loaded where each tree
## was built, one that no tree held any more was freed, and the next tree to
## load it had it read back from the graphics card again to merge it (a
## mesh's flattened triangles stay with it: Mats._flat).
static var _scans := {}


static func _scan(path: String) -> Mesh:
	var mesh: Mesh = _scans.get(path)
	if mesh == null:
		mesh = load(path)
		_scans[path] = mesh
		# its lighter versions go with it into the blocks it's merged into
		# (MergeLods.LOD_LADDER); a crown's leaf cards are thinned card by card there
		# instead, as the import's simplified leaves are torn cards
		if not path.ends_with("leaves.res"):
			MergeLods.carry_lods(mesh, _bark_chains(mesh, path, -1), BARK_LOD_BIAS)
	return mesh


## A tree's bark is mostly inside its crown: its lighter versions may show
## well before they would on a bare trunk (MergeLods.carry_lods' bias), and its
## boughs, all of them inside the crown, go altogether once even the lightest
## would be under a pixel.
const BARK_LOD_BIAS := 0.2


static func _bark_chains(mesh: Mesh, path: String, after: int) -> Dictionary:
	var chains := {}
	for si in mesh.get_surface_count():
		var chain := MergeLods.engine_lods(mesh, si, after)
		if path.ends_with("branches.res") and not chain.is_empty():
			chain.append([float(chain[-1][0]) * 2.0, PackedInt32Array()])
		chains[si] = chain
	return chains


## A scanned part at one of the lighter levels of detail its import baked.
## Merged into blocks, a tree is drawn whole at every distance (no engine LOD
## picks for it), so the parts the leaves hide (a fir's trunk and boughs, a
## field tree's trunk) are planted at their first reduced level: half the
## corners, the same outline under the crown.
static func _scan_lod(path: String, lod: int) -> Mesh:
	var key := "%s#%d" % [path, lod]
	var mesh: Mesh = _scans.get(key)
	if mesh != null:
		return mesh
	var full := _scan(path)
	var reduced := ArrayMesh.new()
	for si in full.get_surface_count():
		var arrays := full.surface_get_arrays(si)
		var surface: Dictionary = RenderingServer.mesh_get_surface(full.get_rid(), si)
		var lods: Array = surface.get("lods", [])
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if lod < lods.size() and not indices.is_empty():
			var data: PackedByteArray = lods[lod]["index_data"]
			var wide: bool = (surface["index_data"] as PackedByteArray).size() >= indices.size() * 4
			var picked := PackedInt32Array()
			picked.resize(data.size() / (4 if wide else 2))
			for i in picked.size():
				picked[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
			arrays[Mesh.ARRAY_INDEX] = picked
		reduced.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# (the lighter versions after this one: the same vertices)
	MergeLods.carry_lods(reduced, _bark_chains(full, path, lod), BARK_LOD_BIAS)
	_scans[key] = reduced
	return reduced


## The greens a field tree's leaves come in (the photographed leaf, tinted):
## the yellow green of a young or sunlit crown, a deep summer green, an
## olive, a blue-grey green, and one already turning. A row of trees in a real
## field is never one colour.
const LEAF_PALETTE: Array[Color] = [Color(0.18, 0.26, 0.12), Color(0.22, 0.29, 0.1), Color(0.14, 0.22, 0.11),
	Color(0.2, 0.24, 0.11), Color(0.15, 0.23, 0.15), Color(0.25, 0.26, 0.1), Color(0.17, 0.28, 0.1)]


## Scanned branches break up the repeated forks in mature woodland trees.
## Orchard trees keep their compact, deliberately pruned crowns.
static func _broadleaf(bake: Mats.Bake, rng: RandomNumberGenerator, small: bool) -> void:
	if not small:
		# One scanned tree grown into many: no two trees in a field grow alike.
		# Some shoot up tall and narrow where they were crowded as saplings,
		# some spread low and broad in the open, most lean a little towards the
		# light, and a third forked at the foot into two stems (a coppiced or
		# storm-split tree), each crown of its own.
		var factor := rng.randf_range(1.35, 2.15)
		var habit := rng.randf()
		var tall := 1.0
		var broad := 1.0
		if habit < 0.3:
			tall = rng.randf_range(1.1, 1.25)
			broad = rng.randf_range(0.78, 0.9)
		elif habit < 0.6:
			tall = rng.randf_range(0.78, 0.9)
			broad = rng.randf_range(1.12, 1.3)
		var yaw_v := rng.randf() * TAU
		var lean := rng.randf_range(0.0, 0.09)
		var leaf2 := Res.vary(LEAF_PALETTE[rng.randi() % LEAF_PALETTE.size()], 0.04, rng)
		var color := C_CHAR if _snag else Res.vary(Color(0.3, 0.24, 0.18), 0.08, rng)
		var stems: Array[Transform3D] = []
		var lean_axis := Vector3(cos(yaw_v), 0, sin(yaw_v))
		stems.append(Transform3D(Basis(lean_axis, lean) * Basis(Vector3.UP, yaw_v).scaled(Vector3(factor * broad * rng.randf_range(0.88, 1.12), factor * tall, factor * broad)), Vector3.ZERO))
		if rng.randf() < 0.28:
			# the second stem, smaller, leaning away from the first
			var side := yaw_v + rng.randf_range(2.4, 3.9)
			var away := Vector3(cos(side), 0, sin(side))
			var s2 := factor * rng.randf_range(0.62, 0.8)
			var axis := away.cross(Vector3.UP)
			stems.append(Transform3D(Basis(axis, -rng.randf_range(0.1, 0.2)) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s2 * broad, s2 * tall, s2 * broad)),
				away * rng.randf_range(0.35, 0.6)))
		for i in stems.size():
			var pose := stems[i]
			_bark_part(bake, _scan_lod("res://assets/foliage/woodland/tree_small_02-0-trunk.res", 0), pose, color)
			# (the second stem's limbs, half hidden in the first one's crown, at
			# their lighter level of detail)
			var limbs2 := "res://assets/foliage/woodland/tree_small_02-0-branches.res"
			_bark_part(bake, _scan(limbs2) if i == 0 else _scan_lod(limbs2, 0), pose, color)
			if not _snag:
				bake.part(_scan("res://assets/foliage/woodland/tree_small_02-0-leaves.res"), Mats.leaf_cards(false), pose, Res.vary(leaf2, 0.02, rng))
		return
	var k := 0.62 if small else 1.0
	var bark := Res.vary(Color(0.3, 0.24, 0.18), 0.08, rng)
	if _snag:
		bark = C_CHAR
	var leaf: Color = [Color(0.17, 0.27, 0.11), Color(0.2, 0.29, 0.12), Color(0.15, 0.24, 0.12), Color(0.23, 0.29, 0.11)][rng.randi() % 4]
	leaf = Res.vary(leaf, 0.06, rng)
	var fork := rng.randf_range(1.9, 2.7) * k
	var crown := rng.randf_range(4.6, 5.6) * k  # where the limbs end
	var spread := rng.randf_range(1.3, 2.0) * k
	var top := Vector3(rng.randf_range(-0.25, 0.25) * k, fork, rng.randf_range(-0.25, 0.25) * k)
	_bark(bake, Vector3.ZERO, top, 0.3 * k, 0.2 * k, bark)
	_bark_part(bake, Res.cyl(0.26 * k, 0.46 * k, 0.45 * k, 8), Mats.place(Vector3(0, 0.22 * k, 0)), bark)
	var limbs := rng.randi_range(3, 4)
	var a0 := rng.randf() * TAU
	for i in limbs:
		var a := a0 + TAU * i / limbs + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(a), 0, sin(a))
		var end := top + out * spread * rng.randf_range(0.7, 1.1)
		end.y = crown + rng.randf_range(-0.6, 0.5) * k
		var mid := top.lerp(end, 0.45) + out * 0.25 * k
		_bark(bake, top, mid, 0.17 * k, 0.12 * k, bark)
		_bark(bake, mid, end, 0.12 * k, 0.05 * k, bark)
		_bark(bake, end, end + (out + Vector3(0, 0.5, 0)).normalized() * 1.2 * k, 0.05 * k, 0.015, bark)
		for j in rng.randi_range(3, 4):
			var off := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.45, 0.75), rng.randf_range(-1.0, 1.0)) * k
			var lc := Res.vary(leaf, 0.05, rng)
			if off.y > 0.3 * k:
				lc = lc.lightened(0.04)
			elif off.y < 0.0:
				lc = lc.darkened(0.14)
			_leaves(bake, end + off, rng.randf_range(0.95, 1.35) * k, rng.randf_range(0.72, 0.88), lc)
	# the heart of the crown and its top
	_leaves(bake, Vector3(top.x, crown - 0.2 * k, top.z), 1.5 * k, 0.8, leaf.darkened(0.18))
	_leaves(bake, Vector3(top.x, crown + 0.9 * k, top.z), 1.35 * k, 0.8, leaf.lightened(0.05))


## Mature firs keep the scanned gaps and bare lower branches of two real trees.
static func _conifer(bake: Mats.Bake, rng: RandomNumberGenerator) -> void:
	var variant_v := rng.randi_range(0, 1)
	var height := rng.randf_range(9.0, 13.5)
	var factor := height / (14.06 if variant_v == 0 else 14.52)
	var pose := Mats.place(Vector3.ZERO, Vector3(0, rng.randf() * TAU, 0), Vector3(factor, factor, factor))
	var path := "res://assets/foliage/woodland/fir_tree_01-%d-" % variant_v
	_bark_part(bake, _scan_lod(path + "trunk.res", 0), pose, C_CHAR if _snag else Color(0.32, 0.26, 0.19))
	if not _snag:
		bake.part(_scan(path + "leaves.res"), Mats.leaf_cards(true), pose, Res.vary(Color(0.13, 0.21, 0.14), 0.08, rng))


## A forest spruce: grown tall and straight among its neighbours, its lower
## trunk bare where the shade killed the boughs, then a full, dense cone of
## drooping sprays to a narrow spire. Its crown is broad enough that a stand
## of them closes overhead (a dark roof of needles from above, a wall of
## trunks and low boughs from inside), as the scanned fir's open crown never
## does. Built of whorls of fir-card sprays, about as many cards as the scan.
static func _forest_spruce(bake: Mats.Bake, rng: RandomNumberGenerator) -> void:
	var height := rng.randf_range(13.0, 25.0)
	var base := height * rng.randf_range(0.22, 0.34)  # the lowest live boughs
	var reach := rng.randf_range(2.7, 4.4) * clampf(height / 19.0, 0.8, 1.15)  # the crown's widest
	var bark := C_CHAR if _snag else Res.vary(Color(0.27, 0.2, 0.15), 0.06, rng)
	var lean := Vector3(rng.randf_range(-0.012, 0.012), 1.0, rng.randf_range(-0.012, 0.012)).normalized()
	# (the thick of the trunk stops inside the crown's top: a distant tree's thinned
	# crown would leave it standing out of the canopy as a bare brown stick)
	_bark(bake, Vector3.ZERO, lean * height * 0.55, 0.24, 0.15, bark)
	_bark(bake, lean * height * 0.55, lean * height * 0.8, 0.15, 0.05, bark)
	# the leader, joining the top sprays: thin enough to go (MergeLods.small_part)
	# by the levels where the solid top below takes over
	_bark(bake, lean * height * 0.8, lean * height * 0.98, 0.05, 0.012, bark)
	_bark_part(bake, Res.cyl(0.24, 0.36, 0.5, 8), Mats.place(Vector3(0, 0.25, 0)), bark)
	# the dead stubs of the shaded-out lower boughs
	for i in rng.randi_range(4, 7):
		var stub_y := rng.randf_range(2.5, base)
		var a := rng.randf() * TAU
		var at := lean * stub_y
		_bark(bake, at, at + Vector3(cos(a), -0.25, sin(a)) * rng.randf_range(0.5, 1.2), 0.035, 0.01, bark)
	if _snag:
		return
	var needle := Res.vary(Color(0.055, 0.1, 0.075), 0.04, rng)
	var sprays := Res.foliage_cards(true)
	var cards := Mats.leaf_cards(true)
	var y := base
	var spin := rng.randf() * TAU
	while y < height - 0.6:
		var t := (y - base) / (height - base)
		# a spruce's cone: widest a little above the lowest boughs
		var r := reach * minf(1.0, 0.75 + t * 2.5) * pow(1.0 - t, 0.95)
		var n := clampi(int(round(3.0 + 6.0 * r / reach)), 3, 9)
		spin += 2.399963
		var at := lean * y
		for i in n:
			var a := spin + TAU * i / n + rng.randf_range(-0.25, 0.25)
			var out := Vector3(cos(a), 0, sin(a))
			var s := maxf(0.55, r * rng.randf_range(0.5, 0.62))
			var p := at + out * maxf(0.2, r - s * 0.75) + Vector3(0, -0.12 * r + rng.randf_range(-0.35, 0.35), 0)
			var shade := needle.darkened(0.25 * (1.0 - t)) if t < 0.5 else needle.lightened(0.06 * t)
			bake.part(sprays, cards, Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(s, s * 0.72, s)), p), Res.vary(shade, 0.025, rng))
			# a second, inner spray filling the crown towards the trunk
			if r > 1.4 and i % 2 == 0:
				bake.part(sprays, cards, Transform3D(Basis(Vector3.UP, -a + 1.1).scaled(Vector3(s * 0.75, s * 0.65, s * 0.75)), at + out * r * 0.35 + Vector3(0, 0.4, 0)), Res.vary(needle.darkened(0.3), 0.02, rng))
		y += rng.randf_range(0.75, 1.0) * lerpf(1.0, 0.7, t)
	# the spire
	bake.part(sprays, cards, Transform3D(Basis.from_scale(Vector3(0.45, 1.1, 0.45)), lean * (height - 0.7)), needle.lightened(0.05))
	# and the dense growth about the leader, inside those sprays: far off they
	# thin out to specks with sky between them, and this is the treetop then
	var skirt := (height * 0.99 - height * TIP_FROM) / TIP_SKIRTS
	for i in TIP_SKIRTS:
		var foot := height * TIP_FROM + skirt * i
		var r := maxf(0.14, reach * (height - foot) / (height - base) * 0.45)
		var rise := skirt * (1.0 if i == TIP_SKIRTS - 1 else 1.7)
		bake.part(_tip_skirt(), cards, Transform3D(Basis(Vector3.UP, i * 2.399963).scaled(Vector3(r, rise, r)), lean * foot), needle)


## Where up a spruce's height its solid top begins, and in how many skirts.
const TIP_FROM := 0.5
const TIP_SKIRTS := 6
## A spot on the fir photograph that is needles all over, no gaps.
const SOLID_NEEDLES := Vector2(0.2068, 0.538)


## How far off a skirt's shape counts as, for a skirt a metre across: drawn
## from the levels where the sprays begin to thin (MergeLods.CARD_ERROR), some
## 200 m away, and not before.
const SKIRT_ERROR := 0.065


## One skirt of a spruce's solid top: a five-sided cone a metre high and wide,
## in the sprays' own photograph, so that it takes the light as they do. It's
## only for the distance: close by, a smooth cone would show between the
## whorls. A level of a merged mesh can draw the mesh's corners in any order,
## so the cone's are laid out here as triangles with no area (nothing drawn),
## and its lighter version joins them up.
static func _tip_skirt() -> ArrayMesh:
	if _skirt != null:
		return _skirt
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	# (corner 0 the point, then 2, 3, 5, 6 and 8 round the foot)
	for corner: int in [-1, -1, 0, 1, 1, 2, 3, 3, 4]:
		var out := Vector3(cos(corner * TAU / 5.0), 0, sin(corner * TAU / 5.0)) if corner >= 0 else Vector3.ZERO
		v.append(out if corner >= 0 else Vector3.UP)
		# (lit from above, as the sprays' drooping cards are)
		n.append((out * 0.5 + Vector3.UP).normalized())
		uv.append(SOLID_NEEDLES)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	_skirt = MeshArrays.kept_mesh(arrays)
	var cone := PackedInt32Array([2, 0, 3, 3, 0, 5, 5, 0, 6, 6, 0, 8, 8, 0, 2])
	_skirt.set_meta(&"lod_parts", {0: [[0, v.size(), [[SKIRT_ERROR, cone]], 1.0]]})
	return _skirt


static var _skirt: ArrayMesh


static func _bark(bake: Mats.Bake, a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:
	if _snag:
		col = C_CHAR
	var y := b - a
	var length := y.length()
	y /= length
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_bark_part(bake, Res.cyl(r1, r0, 1.0, 7), Transform3D(Basis(x, y * length, z), (a + b) * 0.5), col)


## A piece of trunk or limb, in bark tinted towards `col` (Mats.apply's tint).
static func _bark_part(bake: Mats.Bake, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	var tint := Mats.tint_for("bark", col)
	bake.part(mesh, Mats.get_mat("bark"), xf, tint if tint != Color(1, 1, 1) else (null as Variant))


static func _leaves(bake: Mats.Bake, p: Vector3, r: float, squash: float, col: Color) -> void:
	if _snag:
		return
	bake.part(Res.foliage_cards(false), Mats.leaf_cards(false), Mats.place(p, Vector3.ZERO, Vector3(r, r * squash, r)), col)


## A tree structure's model (StructureModels).
static func tree(job: StructureModelJob) -> void:
	tree_model(job.st.model, job.st.eid, job.st.variant)
