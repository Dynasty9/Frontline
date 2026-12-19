class_name SandbagWalls
extends RefCounted
## Sandbag walls (Structure): the runs of filled sacks round an FOB, a gun pit
## or a trench, laid course on course as one MultiMesh of a single pillow
## mesh, each sack in its side's mix of cloth, dusty on top and earthy below.

## (one pillow mesh for every wall, made the first time one is laid)
static var _bag_mesh: ArrayMesh


## A filled sandbag in a unit box (its length along x): a pillow pressed flat
## top and bottom by the bags above it, slumped along the middle, the tied
## neck at +x narrower, lower and folded under (`segs` facets round it and
## `rings` along it: fewer for a bag that's one of many in a merged model).
static func pillow(segs := 16, rings := 9) -> ArrayMesh:
	var k := 0.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid := []
	for r in rings + 1:
		var row := []
		var th := PI * float(r) / rings
		for sg in segs + 1:
			var ph := TAU * float(sg) / segs
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var p := Vector3(signf(n.x) * pow(absf(n.x), k), signf(n.y) * pow(absf(n.y), k * 1.9), signf(n.z) * pow(absf(n.z), k * 1.1)) * 0.5
			var e := smoothstep(0.2, 0.5, p.x)
			p.y = p.y * (1.0 - 0.3 * e) - 0.07 * e
			p.z *= 1.0 - 0.18 * e
			if p.y > 0.0:
				p.y -= 0.06 * (1.0 - 4.0 * p.x * p.x) * (p.y / 0.5)
			row.append(p)
		grid.append(row)
	for r in rings:
		for sg in segs:
			var q := [grid[r][sg], grid[r][sg + 1], grid[r + 1][sg + 1], grid[r + 1][sg]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[idx])
	st.index()
	st.generate_normals()
	# (lighter versions of its own: a FOB lays some eight hundred of them, each
	# drawn in full in every shadow cascade wherever it stood)
	return ModelLod.with_levels(st.commit())


## The bags each side fills, as [colour (against the bag cloth), share]: the
## Coalition's coyote and tan polypropylene with some olive; the Rebels'
## hessian, faded feed sacks and surplus grey-green; a mix for the rest. All
## of them muted and close in tone, as sacks are a season out in the sun and
## the dust: no lot stands out of a wall brighter or redder than the earth
## they're filled with (the first lots, nearly white feed sacks and a
## near-orange hessian, read as candy against the scanned ground and walls).
const BAG_COLS := [
	[[Color(1.0, 0.98, 1.04), 0.55], [Color(1.1, 1.1, 1.2), 0.25], [Color(0.84, 0.92, 0.95), 0.2]],
	[[Color(0.94, 0.92, 0.98), 0.45], [Color(1.12, 1.16, 1.32), 0.3], [Color(0.86, 0.96, 1.1), 0.1], [Color(1.0, 1.0, 1.0), 0.15]],
	[[Color(1.0, 1.0, 1.0), 0.5], [Color(0.94, 0.92, 0.98), 0.3], [Color(1.12, 1.16, 1.32), 0.2]],
]


## The dust of the ground they stand on, against the bag cloth: a dull
## grey-brown that tones every lot down toward the earth round them.
const BAG_DUST := Color(0.84, 0.82, 0.9)


const BAG_CLOTH := Color(0.5, 0.45, 0.33)  # the "bag" surface's own colour


## Bags filled from a trench's own spoil and left out in it: all one hessian,
## caked in the same earth, so a parapet reads as part of the ground.
const TRENCH_BAGS := [[Color(0.86, 0.82, 0.76), 1.0]]


## Stacks individual sandbags to fill each part box the way they're laid in
## the field: courses of stretchers (along the wall) and, in a thick wall,
## headers (across it, ends to the face) between them, joints broken from one
## course to the next, each course set back a little from the one below so the
## face leans back; the odd bag a different colour, turned or askew.
static func lay(owner: Structure, list: Array, rng: RandomNumberGenerator, parent: Node3D = null) -> void:
	if _bag_mesh == null:
		_bag_mesh = pillow()
	var pal: Array = BAG_COLS[owner.team] if owner.team >= 0 and owner.team <= 1 else BAG_COLS[2]
	if owner._trench_bags():
		pal = TRENCH_BAGS
	var lot := rng.randi() % pal.size()  # most of a wall's bags come from one lot
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for p: Variant in list:
		var s: Vector3 = p.s
		var along_x := s.x >= s.z
		var length := s.x if along_x else s.z
		var depth := s.z if along_x else s.x
		var rows := maxi(1, int(round(s.y / 0.19)))
		var rh := s.y / rows
		var pb := Basis(Vector3.UP, float(p.r))
		var headers := depth >= 0.62 and length >= 0.9 and rows > 1
		for row in rows:
			var y := -s.y * 0.5 + rh * (row + 0.5)
			var dr := depth * (1.0 - 0.16 * float(row) / float(rows - 1)) if depth > 0.5 and rows > 2 else depth
			if headers and row % 2 == 1:
				var hn := maxi(1, int(round(dr / 0.6)))
				var cnt := maxi(1, int(floor(length / 0.3)))
				var bw := length / cnt
				for d in hn:
					var dz := (float(d) + 0.5) / hn * dr - dr * 0.5
					for i in cnt:
						var a := (float(i) + 0.5) * bw - length * 0.5
						bag(owner, xf, cols, p, pb, along_x, Vector3(a, y, dz), PI * 0.5, Vector3(dr / hn * 1.03, rh * 1.12, bw * 1.08), row == rows - 1, rng, pal, lot)
				continue
			var deep := maxi(1, int(round(dr / 0.42)))
			var n := maxi(1, int(ceil(length / 0.5)))
			var bl := length / n
			var course := row / 2 if headers else row
			var shifted := course % 2 == 1
			var cnt2 := n - 1 if shifted else n
			if cnt2 <= 0:
				continue
			for d in deep:
				var dz2 := (float(d) + 0.5) / deep * dr - dr * 0.5
				for i in cnt2:
					var a2 := (float(i) + 0.5) * bl - length * 0.5 + (0.5 * bl if shifted else 0.0)
					bag(owner, xf, cols, p, pb, along_x, Vector3(a2, y, dz2), 0.0, Vector3(bl * 1.04, rh * 1.12, minf(0.42, dr / deep) * 1.05), row == rows - 1, rng, pal, lot)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bag_mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
	mm.custom_aabb = Structure.bounds_of(mm.mesh, xf)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Mats.get_mat("bag")
	mmi.lod_bias = widest(xf)
	mmi.add_child(_shadow_of(mmi))
	(parent if parent else owner.model).add_child(mmi)


## The longest side of the biggest of these bags. The bag's mesh is a metre
## across and each sack is laid at about half that, but the renderer reckons
## how far off a lighter version of it is in the mesh's own metres: told the
## size (lod_bias), it steps down at the distance a bag that size should.
static func widest(xf: Array[Transform3D]) -> float:
	var most := 0.0
	for x in xf:
		var s := x.basis.get_scale()
		most = maxf(most, maxf(s.x, maxf(s.y, s.z)))
	return most if most > 0.0 else 1.0


## The wall's shadow, cast by the same bags in a lighter version, as a
## building's is by its shadow proxy: the sun draws every bag again into each
## of its shadow maps, and a shadow a few texels across shows none of a sack's
## roundness. It shares the wall's MultiMesh, so it holds no bags of its own.
static func _shadow_of(wall: MultiMeshInstance3D) -> MultiMeshInstance3D:
	var shade := MultiMeshInstance3D.new()
	shade.name = &"BagShadow"
	shade.multimesh = wall.multimesh
	shade.material_override = wall.material_override
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shade.lod_bias = wall.lod_bias * ShadowProxies.SHADOW_LOD_BIAS
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shade


## One bag: `lp` in the wall's own frame (along it, up, across it), `turn`
## more about the vertical (headers lie across), `sz` its size.
static func bag(owner: Structure, xf: Array[Transform3D], cols: Array[Color], p: Dictionary, pb: Basis, along_x: bool, lp: Vector3, turn: float, sz: Vector3, top: bool, rng: RandomNumberGenerator, pal: Array, lot: int) -> void:
	lp += Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.012, 0.012), rng.randf_range(-0.025, 0.025))
	var q := lp if along_x else Vector3(lp.z, lp.y, lp.x)
	var yaw_v := (0.0 if along_x else PI / 2) + turn + rng.randf_range(-0.09, 0.09) + (PI if rng.randf() < 0.5 else 0.0)
	var b := pb * Basis(Vector3.UP, yaw_v) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05)) * Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
	xf.append(Transform3D(b.scaled_local(sz), p.p + pb * q))
	# the colour: mostly the wall's lot, bleached a little on top
	var pick := lot
	if rng.randf() < 0.45:
		var r := rng.randf()
		for i in pal.size():
			r -= float(pal[i][1])
			if r <= 0.0:
				pick = i
				break
	var c: Color = pal[pick][0]
	var k := rng.randf_range(0.9, 1.04) + (0.05 if top else 0.0)
	if owner._trench_bags():
		c = c.lerp(Structure.C_DIRT * 1.5, 0.4 if top else 0.55)
		k = rng.randf_range(0.9, 1.0) + (0.04 if top else 0.0)
	else:
		# the earth they were filled from and the dust of the fighting on
		# them: more on the lower courses, where boots and rain splash it
		# (how much, from his tone's own draw: the generator gives the same
		# bags in the same places as before)
		c = c.lerp(BAG_DUST, 0.15 + 1.4 * absf(k - 0.97) + (0.0 if top else 0.15))
	var want := Color(clampf(BAG_CLOTH.r * c.r * k, 0.0, 1.0), clampf(BAG_CLOTH.g * c.g * k, 0.0, 1.0), clampf(BAG_CLOTH.b * c.b * k, 0.0, 1.0)).srgb_to_linear()
	var base := BAG_CLOTH.srgb_to_linear()
	cols.append(Color(want.r / base.r, want.g / base.g, want.b / base.b))


# --- surfaces --------------------------------------------------------------------
