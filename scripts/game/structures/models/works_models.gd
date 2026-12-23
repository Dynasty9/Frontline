class_name WorksModels
extends RefCounted
## The field defences, modelled on the real things and built where the
## structure's parts (its cover and collision) already are. Local -z faces the
## enemy, y = 0 is the ground.
##
##   wire        - triple-strand concertina: two coils of razor wire side by
##                 side on the ground, a third in the groove on top, wired to
##                 steel pickets (wooden stakes for the Rebels), a barbed strand
##                 strained along each row of pickets
##   tank_trap   - a Czech hedgehog: three steel angles (Rebels: old rails) at
##                 right angles through one point, gusseted and bolted, standing
##                 on three ends
##   mines       - the mines dug in under rings of loosened earth, a cordon of
##                 pickets and tape round the field, red triangles hung on it
##                 (only its own side ever sees any of this)
##   concrete_wall - precast T-walls: slabs on a wide foot, haunched, with
##                 lifting loops, set side by side
##   hesco       - a line of HESCO cells: welded mesh lined with geotextile,
##                 filled with earth, coil joints at the corners
##   barricade   - the Rebels' improvised wall: oil drums, tyres, a sheet of
##                 roofing, rubble, pallets and sacks, whatever was to hand
##   ammo_cache  - stores on pallets under a tarp: cans and crates of rounds,
##                 rockets and grenades, a red flag on a stake
##   camo_net    - a camouflage net pitched over a centre pole and draped to the
##                 ground on four corner poles, guyed out
## and the weapons in the mortar pit and the anti-tank post.

const OD := Color(0.36, 0.38, 0.26)  # olive drab
const OD_DARK := Color(0.25, 0.27, 0.19)
const RUST := Color(0.36, 0.2, 0.11)
const ROUND_OD := Color(0.3, 0.33, 0.22)
const ROUND_BAND := Color(0.75, 0.62, 0.2)  # the yellow band on HE

## Kinds whose parts aren't drawn as plain boxes (the model is all their own).
const OWN_KINDS := ["wire", "tank_trap", "mines", "concrete_wall", "hesco", "barricade", "ammo_cache", "camo_net"]


## Builds the model of a work into `model`. Returns the nodes to leave out of
## the static merge (meshes shared between every copy). Sandbags go into
## `bags` (see SandbagWalls.lay).
static func build(st: Variant, model: Node3D, rng: RandomNumberGenerator, bags: Array) -> Array:
	var rebel: bool = st.team == 1
	var length: float = st.size.x
	match String(st.skind):
		"wire":
			return _wire(model, length, rebel, rng)
		"tank_trap":
			_hedgehog(model, rebel, rng)
		"mines":
			_minefield(model, rebel, rng)
		"concrete_wall":
			_twalls(model, length, rng)
		"hesco":
			_hesco(model, length, rng)
		"barricade":
			_barricade(model, length, rng, bags)
		"ammo_cache":
			_ammo_cache(model, rebel, rng, bags)
		"camo_net":
			return _camo_net(model, rebel, rng)
		"mortar_pit":
			_mortar(model, rebel, rng)
		"at_post":
			_at_weapon(model, rebel, rng)
	return []


# --- helpers ---------------------------------------------------------------------------

## One part: `mesh` at `p`, turned by `rot`, in `kind`'s material (tinted by `col`
## when it is a Color). The dock and the trench fittings build with it too.
static func _mk(root: Node3D, mesh: Mesh, kind: String, p: Vector3, rot := Vector3.ZERO, col: Variant = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = p
	mi.rotation = rot
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	Mats.apply(mi, kind, Mats.tint_for(kind, col) if col is Color else Color(1, 1, 1))
	return mi


static func _xf(root: Node3D, mesh: Mesh, kind: String, xf: Transform3D, col: Variant = null, shadow := true) -> MeshInstance3D:
	var mi := _mk(root, mesh, kind, Vector3.ZERO, Vector3.ZERO, col, shadow)
	mi.transform = xf
	return mi


## A rod (a pole, a picket, a leg, a rope) from a to b.
static func _rod(root: Node3D, a: Vector3, b: Vector3, r: float, kind: String, col: Variant = null, segs := 6, shadow := true) -> MeshInstance3D:
	var y := b - a
	var ln := y.length()
	y /= ln
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return _xf(root, Res.cyl(r, r, 1.0, segs), kind, Transform3D(Basis(x, y * ln, z), (a + b) * 0.5), col, shadow)


## A length of rolled steel along `ax`, centred on `c`, cut to `section`
## ((z, y) pairs, z running against `side`, y along ax x side).
static func _section_beam(root: Node3D, c: Vector3, ax: Vector3, side: Vector3, section: PackedVector2Array, length: float, kind: String, col: Variant = null) -> MeshInstance3D:
	var up := ax.cross(side).normalized()
	return _xf(root, BevelMesh.profile(section, length, 0.003), kind, Transform3D(Basis(ax, up, ax.cross(up)), c), col)


## A box along `ax` (its length), turned so its local x lies along `side`.
static func _beam(root: Node3D, c: Vector3, ax: Vector3, side: Vector3, s: Vector3, kind: String, col: Variant = null) -> MeshInstance3D:
	var up := ax.cross(side).normalized()
	return _xf(root, Res.box(s), kind, Transform3D(Basis(side, up, ax), c), col)


static func _commit(v: PackedVector3Array, n: PackedVector3Array, uv := PackedVector2Array()) -> ArrayMesh:
	var arrays := MeshArrays.surface(v, n)
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
	return MeshArrays.kept_mesh(arrays)


## A T-wall's section, as (z, y): foot 0.86 m wide and 0.3 m deep, haunches
## up to 0.5 m, the stem 0.3 m thick at the haunch and 0.22 m at the top, 2.65 m
## high.
static var T_WALL_SECTION := PackedVector2Array([Vector2(-0.43, 0.0), Vector2(0.43, 0.0), Vector2(0.43, 0.3), Vector2(0.33, 0.3),
	Vector2(0.15, 0.5), Vector2(0.11, 2.6), Vector2(0.085, 2.65), Vector2(-0.085, 2.65), Vector2(-0.11, 2.6),
	Vector2(-0.15, 0.5), Vector2(-0.33, 0.3), Vector2(-0.43, 0.3)])

## A hedgehog's beams in section, as (z, y) round the beam's axis: a 120 mm
## steel angle, and the Rebels' old flat-bottomed rail.
static var ANGLE_SECTION := PackedVector2Array([Vector2(0.007, -0.007), Vector2(0.007, 0.12), Vector2(-0.007, 0.12),
	Vector2(-0.007, 0.007), Vector2(-0.12, 0.007), Vector2(-0.12, -0.007)])
static var RAIL_SECTION := PackedVector2Array([Vector2(-0.07, -0.072), Vector2(0.07, -0.072), Vector2(0.07, -0.062),
	Vector2(0.012, -0.048), Vector2(0.009, 0.035), Vector2(0.035, 0.046), Vector2(0.035, 0.082), Vector2(0.028, 0.088),
	Vector2(-0.028, 0.088), Vector2(-0.035, 0.082), Vector2(-0.035, 0.046), Vector2(-0.009, 0.035), Vector2(-0.012, -0.048),
	Vector2(-0.07, -0.062)])

static var _meshes := {}


## A wire along `pts` (see BuildingWire.strand: the same wire as on walls).
static func _wire_tube(v: PackedVector3Array, n: PackedVector3Array, pts: PackedVector3Array, r: float) -> void:
	BuildingWire.strand(v, n, pts, r)


## Barbs every `every` metres along the wire (see BuildingWire.barbs).
static func _barbs(v: PackedVector3Array, n: PackedVector3Array, pts: PackedVector3Array, every: float, size: float, rng: RandomNumberGenerator) -> void:
	BuildingWire.barbs(v, n, pts, every, size, rng)


# --- the ground round a work -----------------------------------------------------------

## The earth trodden bare and spilled round the foot of a work, `hx` by `hz`
## (half extents), a low lens of it so the work sits in the ground, not on it.
static func apron(model: Node3D, hx: float, hz: float) -> void:
	var a := _mk(model, Res.dome(1.0, 14), "earth", Vector3(0, -0.03, 0), Vector3.ZERO, Color(0.29, 0.23, 0.16), false)
	a.scale = Vector3(hx, 0.1, hz)


## A floor dug out and trodden flat, `r` across from the middle.
static func pit_floor(model: Node3D, r: float) -> void:
	_mk(model, Res.cyl(r, r + 0.1, 0.03, 16), "earth", Vector3(0, 0.0, 0), Vector3.ZERO, Color(0.2, 0.16, 0.11), false)


## Earth banked against the outside of the walls of a square position
## `half` from its middle, `h` high (up to the slits) and running out `depth`
## from the wall, rounded over and dying away at the corners. `all_sides`:
## round the back too, either side of the door.
static func berms(model: Node3D, half: float, h: float, depth: float, all_sides: bool, structure: Variant = null) -> void:
	var terrain_world: Variant = null
	if structure != null and structure.world != null and not structure.world.terrain.landform.heights.is_empty():
		terrain_world = structure.world
	var foundation := Transform3D(Basis(Vector3.UP, structure.yaw), structure.position) if structure != null else Transform3D.IDENTITY
	var bank := _mk(model, _bank_mesh(half, h, depth, all_sides, terrain_world, foundation), "bank", Vector3.ZERO, Vector3.ZERO, Color(0.29, 0.27, 0.17))
	bank.material_override = TrenchNet.bank_material(structure != null and structure.world != null)


## Furnish only ground that remains outside the combined excavation.
static func trench_backed(st: Variant, local_point: Vector3, half_span := 0.0) -> bool:
	if st.world == null:
		return true
	var basis := Basis(Vector3.UP, st.yaw)
	for offset: Variant in [-half_span, 0.0, half_span]:
		var point: Vector3 = st.position + basis * (local_point + Vector3.RIGHT * offset)
		# Clear the whole joining footprint when digging starts, including its shallow ramps.
		for other: Variant in st.world._trenches_at(point):
			if other != st and not other.gone and other.trench_depth() > 0.15 and TrenchNet.inside(other, point):
				return false
	return true


## Boards hold loose soil behind the posts; gaps leave intact clay cuts exposed.
static func trench_shoring(st: Variant, parent: Node3D, rng: RandomNumberGenerator) -> void:
	var count := maxi(1, floori(st.size.x / 1.8))
	var basis := Basis(Vector3.UP, st.yaw)
	for side: float in [-1.0, 1.0]:
		for i in count:
			var x: float = -st.size.x * 0.5 + 0.7 + i * 1.8
			if TrenchNet.has_recess(st) and side == -st._enemy_side() and absf(x) < 0.85:
				continue
			if not trench_backed(st, Vector3(x, 0, side * (TrenchNet.HALF_W + 0.25))):
				continue
			var point: Vector3 = st.position + basis * Vector3(x, 0, side * TrenchNet.HALF_W)
			var edge := _shoring_edge(point, basis.x)
			var grade: float = st.world.terrain.landform.height(point) - st.position.y if st.world else 0.0
			var height := rng.randf_range(0.97, 1.15)
			_mk(parent, Res.box(Vector3(0.1, height, 0.12)), "wood", Vector3(x, grade - 1.18 + height * 0.5, side * edge), Vector3(0, 0, rng.randf_range(-0.035, 0.035)), Color(0.36, 0.31, 0.24), false)
			if i == count - 1 or (i + st.eid + int(side)) % 3 == 0:
				continue
			var middle := x + 0.9
			if TrenchNet.has_recess(st) and side == -st._enemy_side() and absf(middle) < 1.55:
				continue
			if not trench_backed(st, Vector3(middle, 0, side * (TrenchNet.HALF_W + 0.25)), 0.9):
				continue
			var end: Vector3 = st.position + basis * Vector3(x + 1.8, 0, side * TrenchNet.HALF_W)
			var end_edge := _shoring_edge(end, basis.x)
			var end_grade: float = st.world.terrain.landform.height(end) - st.position.y if st.world else 0.0
			for row in 4:
				var y := -0.94 + row * 0.185 + (grade + end_grade) * 0.5
				var tilt := atan2(end_grade - grade, 1.8) + rng.randf_range(-0.012, 0.012)
				var yaw := -atan2(side * (end_edge - edge), 1.8)
				_mk(parent, Res.box(Vector3(1.89, rng.randf_range(0.15, 0.175), 0.055)), "fence_rail", Vector3(middle, y, side * ((edge + end_edge) * 0.5 + 0.075)), Vector3(0, yaw, tilt), Color(0.30, 0.27, 0.22), false)


## A straight panel must clear the closest clod anywhere between its posts.
static func _shoring_edge(point: Vector3, along: Vector3) -> float:
	var erosion := 0.11
	for sample in 9:
		erosion = minf(erosion, TrenchNet.edge_erosion(point + along * (sample * 0.45 - 1.8)))
	return TrenchNet.HALF_W + erosion - 0.21


## Soil dumped over roof logs settles into an uneven cap rather than a perfect dome.
static func roof_soil_height(p: Vector2, variant: int) -> float:
	var radius := pow(pow(absf(p.x) / 2.95, 4.0) + pow(absf(p.y) / 3.10, 4.0), 0.25)
	var edge := 1.0 - smoothstep(0.68, 1.0, radius)
	var phase := variant * 2.3
	var clods := 0.07 * sin(p.x * 2.7 + sin(p.y * 1.9 + phase)) + 0.035 * sin(p.y * 5.4 - p.x * 3.1)
	return -0.14 + edge * (0.58 + clods + 0.08 * sin(p.x * 0.8 + phase))


static func roof_soil(variant: int) -> ArrayMesh:
	var key := "roof_soil%d" % variant
	if _meshes.has(key):
		return _meshes[key]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for z in 20:
		for x in 20:
			var points := []
			var directions := []
			for offset: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var p: Vector2 = (Vector2(x, z) + offset) * Vector2(0.30, 0.315) - Vector2(3.0, 3.15)
				points.append(Vector3(p.x, roof_soil_height(p, variant), p.y))
				var dx := (roof_soil_height(p + Vector2(0.04, 0), variant) - roof_soil_height(p - Vector2(0.04, 0), variant)) / 0.08
				var dz := (roof_soil_height(p + Vector2(0, 0.04), variant) - roof_soil_height(p - Vector2(0, 0.04), variant)) / 0.08
				directions.append(Vector3(-dx, 1, -dz).normalized())
			if (points[0] as Vector3).y <= -0.139 and (points[1] as Vector3).y <= -0.139 and (points[2] as Vector3).y <= -0.139 and (points[3] as Vector3).y <= -0.139:
				continue
			for triangle: Variant in [[0, 1, 2], [0, 2, 3]]:
				Res.tri(vertices, normals, points[triangle[0]], points[triangle[1]], points[triangle[2]], directions[triangle[0]], directions[triangle[1]], directions[triangle[2]])
	var mesh := _commit(vertices, normals)
	_meshes[key] = mesh
	return mesh


## One continuous bank avoids four overlapping soil skirts at the corners.
static func _bank_point(angle: float, t: float, half: float, h: float, depth: float, all_sides: bool) -> Vector3:
	var direction := Vector2(sin(angle), cos(angle))
	var inner := direction * (half / maxf(absf(direction.x), absf(direction.y)))
	var door := 1.0
	if direction.y > 0.0:
		door = smoothstep(0.85, 1.45, absf(inner.x)) if all_sides else 1.0 - smoothstep(0.6, 0.8, direction.y)
	var reach := depth * (0.9 + 0.1 * sin(angle * 5.0 + 0.7) + 0.06 * sin(angle * 13.0))
	var point := inner + direction * t * reach
	var y := h * pow(1.0 - t, 1.3)
	y += sin(t * PI) * (0.13 * sin(point.x * 2.3 + point.y) + 0.06 * sin(point.y * 5.1))
	return Vector3(point.x, maxf(0.0, y * door) - 0.025, point.y)


## Foundations follow immutable geology, so trench spawn order cannot change their shape.
## The shared cut mask removes bank material wherever a new passage is excavated.
static func _bank_ground_point(angle: float, t: float, half: float, h: float, depth: float, all_sides: bool, world: Variant, foundation: Transform3D) -> Vector3:
	var point := _bank_point(angle, t, half, h, depth, all_sides)
	if world != null:
		var ground: float = world.terrain.landform.height(foundation * point) - foundation.origin.y
		point.y += ground * smoothstep(0.0, 1.0, t)
	return point


static func _bank_mesh(half: float, h: float, depth: float, all_sides: bool, world: Variant = null, foundation := Transform3D.IDENTITY) -> ArrayMesh:
	var key := "bank%.2f,%.2f,%.2f,%s" % [half, h, depth, all_sides]
	if world == null and _meshes.has(key):
		return _meshes[key]
	var points := []
	var normals := []
	for ring in 9:
		var row := []
		var directions2 := []
		var t := ring / 8.0
		for i in 65:
			var angle := (i % 64) * TAU / 64.0
			var point := _bank_ground_point(angle, t, half, h, depth, all_sides, world, foundation)
			var along := _bank_ground_point(angle + 0.01, t, half, h, depth, all_sides, world, foundation) - _bank_ground_point(angle - 0.01, t, half, h, depth, all_sides, world, foundation)
			var across := _bank_ground_point(angle, minf(t + 0.01, 1.0), half, h, depth, all_sides, world, foundation) - _bank_ground_point(angle, maxf(t - 0.01, 0.0), half, h, depth, all_sides, world, foundation)
			row.append(point)
			directions2.append(across.cross(along).normalized())
		points.append(row)
		normals.append(directions2)
	var vertices := PackedVector3Array()
	var directions := PackedVector3Array()
	for ring in 8:
		for i in 64:
			if _bank_point(i * TAU / 64.0, ring / 8.0, half, h, depth, all_sides).y <= -0.024 and _bank_point((i + 1) * TAU / 64.0, ring / 8.0, half, h, depth, all_sides).y <= -0.024:
				continue
			Res.tri(vertices, directions, points[ring][i], points[ring][i + 1], points[ring + 1][i + 1], normals[ring][i], normals[ring][i + 1], normals[ring + 1][i + 1])
			Res.tri(vertices, directions, points[ring][i], points[ring + 1][i + 1], points[ring + 1][i], normals[ring][i], normals[ring + 1][i + 1], normals[ring + 1][i])
	var mesh := _commit(vertices, directions)
	if world == null:
		_meshes[key] = mesh
	return mesh


# --- the watchtower --------------------------------------------------------------------

## The watchtower's timberwork round its legs and platform: X braces on every
## face and a girt halfway up, a ladder up the back, a single-pitch tin roof on
## four posts, a row of sandbags along the front rail and a searchlight on the
## corner.
static func tower(model: Node3D, rng: RandomNumberGenerator, bags: Array) -> void:
	var wc := Color(0.46, 0.34, 0.21)
	var l := 1.2
	for face in 4:
		var b := Basis(Vector3.UP, face * PI * 0.5)
		var a0 := b * Vector3(-l, 0.35, l)
		var a1 := b * Vector3(l, 3.85, l)
		var c0 := b * Vector3(l, 0.35, l)
		var c1 := b * Vector3(-l, 3.85, l)
		_rod(model, a0, a1, 0.045, "wood", wc, 6)
		_rod(model, c0, c1, 0.045, "wood", wc, 6)
		_rod(model, b * Vector3(-l, 2.1, l + 0.06), b * Vector3(l, 2.1, l + 0.06), 0.05, "wood", wc.darkened(0.08), 6)
	# the ladder up the back
	for sx: float in [-0.24, 0.24]:
		_rod(model, Vector3(sx, 0.0, 1.95), Vector3(sx, 4.2, 1.42), 0.035, "wood", wc, 5)
		_rod(model, Vector3(sx, 4.2, 1.42), Vector3(sx, 5.25, 1.42), 0.035, "wood", wc, 5)
	for i in 13:
		var t := (i + 0.6) / 13.6
		var p := Vector3(0, t * 4.2, lerpf(1.95, 1.42, t))
		_rod(model, p + Vector3(-0.24, 0, 0), p + Vector3(0.24, 0, 0), 0.02, "wood", wc.lightened(0.05), 4, false)
	# the roof: corrugated tin on four posts, falling to the back
	for x: float in [-1.3, 1.3]:
		for z: float in [-1.3, 1.3]:
			_rod(model, Vector3(x, 5.0, z), Vector3(x, 6.72 - z * 0.09, z), 0.05, "wood", wc, 5)
	BuildingRoofs.mono(BuildingKit.nodes(model).at_point(Vector3(0, 6.76, 0)), 3.7, 3.75, 0.09, "roof_sheet", Color(0.46, 0.45, 0.42), Color(0.46, 0.34, 0.21), 3)
	bags.append({"p": Vector3(0, 5.27, -1.45), "s": Vector3(3.0, 0.19, 0.38), "r": 0.0})
	# a searchlight on the front corner, on its yoke
	var sl := Vector3(1.2, 5.52, -1.38)
	_mk(model, Res.cyl(0.04, 0.05, 0.18, 6), "metal_dark", sl + Vector3(0, -0.1, 0))
	_mk(model, Res.cyl(0.15, 0.13, 0.32, 12), "paint", sl + Vector3(0, 0.08, 0), Vector3(PI * 0.5 - 0.15, rng.randf_range(-0.4, 0.4), 0), OD_DARK)
	_mk(model, Res.cyl(0.13, 0.13, 0.01, 12), "glass", sl + Vector3(0, 0.1, -0.17), Vector3(PI * 0.5 - 0.15, 0, 0), null, false)


# --- barbed wire -----------------------------------------------------------------------

## Triple-strand concertina, `L` metres of it: two coils on the ground side by
## side and one on top in the groove between them, each a stretched-out coil of
## barbed tape, every loop a little kinked and squashed where it was clipped to
## its neighbour; a barbed strand strained along the top of each row of
## pickets. One mesh per length and pattern, shared by every stretch of wire.
static func _concertina(length: float, v: int) -> ArrayMesh:
	var key := "concertina%.2f/%d" % [length, v]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421 + v * 977
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var r := 0.31
	var coils := [Vector3(0, r * 0.95, -0.29), Vector3(0, r * 0.95, 0.29), Vector3(0, r * 0.95 + 0.5, 0.0)]
	for ci in coils.size():
		var c: Vector3 = coils[ci]
		var loops := int(length / 0.24) + (ci % 2)
		var steps := loops * 18
		var ph := rng.randf() * TAU
		var pts := PackedVector3Array()
		var kink := rng.randf() * TAU
		for i in steps + 1:
			var t := float(i) / steps
			var a := ph + t * loops * TAU
			var x := -length * 0.5 + 0.06 + t * (length - 0.12)
			var rr := r * (1.0 + 0.08 * sin(a * 3.0 + kink) + 0.04 * sin(t * 37.0 + ci))
			# the loops lean along the run as it's pulled out, and the coil sags
			# a little between the points where it's pegged down
			var sag := 0.035 * sin(t * PI * 2.0 * maxf(1.0, length / 2.5)) if ci == 2 else 0.0
			# concertina's loops are clipped to their neighbours at four points
			# round the coil, so pulled out they lean alternately one way and the
			# other and cross: from the side, a chain of diamonds, not a spring
			var lean := 0.09 * sin(a - ph) * (1.0 if int(floor((a - ph) / TAU)) % 2 == 0 else -1.0)
			pts.append(Vector3(x + lean, c.y + rr * sin(a) * 0.92 - sag, c.z + rr * cos(a)))
		# razor tape: a 2.5 mm core wire with steel tape crimped round it, the
		# tape punched into blades in clusters every few centimetres
		_wire_tube(vv, nn, pts, 0.0068)
		_barbs(vv, nn, pts, 0.045, 0.022, rng)
	# the strained strands along the picket rows
	for sz: float in [-0.62, 0.62]:
		var pts2 := PackedVector3Array()
		for i in 33:
			var t := float(i) / 32.0
			pts2.append(Vector3(-length * 0.5 + 0.1 + t * (length - 0.2), 1.02 - 0.03 * sin(t * PI * 2.0), sz))
		BuildingWire.barbed_wire(vv, nn, pts2, 0.11, rng)
	var m := _commit(vv, nn)
	_meshes[key] = m
	return m


static func _wire(model: Node3D, length: float, rebel: bool, rng: RandomNumberGenerator) -> Array:
	var coil := MeshInstance3D.new()
	coil.mesh = _concertina(length, rng.randi() % 3)
	model.add_child(coil)
	# the Coalition's dull issue wire; the Rebels' has been out in the rain for years
	Mats.apply(coil, "wire_rust" if rebel else "wire_military")
	coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# (strands a few millimetres thick: past a hundred and fifty metres the
	# whole coil is under a pixel, and simplified it would only tangle; the
	# pickets' distant mesh carries on beyond)
	coil.visibility_range_end = 150.0
	coil.visibility_range_end_margin = 20.0
	coil.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# pickets along both rows, staggered: steel U-pickets (or cut stakes),
	# driven in at a slight lean, the strand wired to their tops
	for row in 2:
		var sz := -0.62 if row == 0 else 0.62
		var n := maxi(2, int(round(length / 2.4)) + 1)
		for i in n:
			var x := -length * 0.5 + 0.15 + (length - 0.3) * float(i) / (n - 1) + (0.35 if row == 1 and i < n - 1 else 0.0)
			var lean := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.06, 0.06) + (-0.05 if row == 0 else 0.05))
			var top := Vector3(x, 1.08, sz) + lean
			if rebel:
				_rod(model, Vector3(x, -0.1, sz), top, 0.035, "wood_dark", null, 6)
			else:
				var ax := (top - Vector3(x, -0.1, sz)).normalized()
				var c := (top + Vector3(x, -0.1, sz)) * 0.5
				_beam(model, c, ax, Vector3(1, 0, 0), Vector3(0.05, 0.012, 1.2), "paint", OD_DARK)
				_beam(model, c + Vector3(0, 0, 0.02), ax, Vector3(0, 0, 1), Vector3(0.04, 0.012, 1.2), "paint", OD_DARK)
	# the ground trampled bare along the line
	var scuff := _mk(model, Res.dome(1.0, 12), "earth", Vector3(0, -0.01, 0), Vector3.ZERO, Color(0.27, 0.22, 0.15), false)
	scuff.scale = Vector3(length * 0.5 + 0.3, 0.05, 0.8)
	return [coil]


# --- tank traps ------------------------------------------------------------------------

## A Czech hedgehog: three 2.2 m beams at right angles to each other through
## one point, standing on three of their ends (each beam 54.7 degrees off the
## vertical), so a tank that climbs it is lifted onto its belly. Steel angle
## gusseted and bolted at the crossing for the Coalition; lengths of old rail
## welded together, rusted brown, for the Rebels.
static func _hedgehog(model: Node3D, rebel: bool, rng: RandomNumberGenerator) -> void:
	var length := 2.2
	var th := acos(1.0 / sqrt(3.0))
	var c := Vector3(0, length * 0.5 * cos(th) - 0.04, 0)
	var phi0 := rng.randf() * TAU
	var col: Color = Color(0.36, 0.23, 0.14) if rebel else Color(0.3, 0.29, 0.26)
	var kind := "rust_steel" if rebel else "steel"
	var axes: Array[Vector3] = []
	for k in 3:
		var phi := phi0 + k * TAU / 3.0
		axes.append(Vector3(sin(th) * cos(phi), cos(th), sin(th) * sin(phi)))
	for k in 3:
		var ax: Vector3 = axes[k]
		# the beam's own frame: one flange (or the rail's foot) square to the
		# next beam round, so the three nest together at the crossing
		var side: Vector3 = axes[(k + 1) % 3]
		# rolled steel cut to length: a rail's head, web and flared foot, or an
		# angle's two flanges with the corner on the axis, its edges eased
		_section_beam(model, c, ax, side, RAIL_SECTION if rebel else ANGLE_SECTION, length, kind, col)
		# the end that bears on the ground has bitten into it
		var foot := c - ax * length * 0.5
		var mound := _mk(model, Res.dome(0.2, 8), "earth", Vector3(foot.x, -0.02, foot.z), Vector3.ZERO, Color(0.24, 0.19, 0.13), false)
		mound.scale = Vector3(1.0, 0.35, 1.0)
	# gussets where the beams cross, bolted through
	for k in 3:
		var nrm: Vector3 = axes[k]
		var a: Vector3 = axes[(k + 1) % 3]
		var pc := c - nrm * 0.075 + (a + axes[(k + 2) % 3]) * 0.07
		if rebel:
			# (welded: a fat bead of weld and spatter, no plates)
			_xf(model, Res.box(Vector3(0.09, 0.09, 0.03)), kind, Transform3D(Basis(a, nrm.cross(a), nrm), pc), col.darkened(0.2))
			continue
		_xf(model, Res.box(Vector3(0.26, 0.26, 0.012)), kind, Transform3D(Basis(a, nrm.cross(a), nrm), pc), col)
		for bx: float in [-0.08, 0.08]:
			for by: float in [-0.08, 0.08]:
				var bp: Vector3 = pc + a * bx + nrm.cross(a) * by - nrm * 0.012
				_xf(model, Res.cyl(0.017, 0.017, 0.025, 6), kind, Transform3D(Basis(a, nrm, a.cross(nrm)), bp), col.darkened(0.25))


# --- minefields ------------------------------------------------------------------------

## The mines, dug in: each under a ring of loosened earth, its top flush with
## the ground or just proud of it - anti-tank mines (an M15 or a TM-62) and
## the small anti-personnel ones (an M14 or a PMN). Round the field a cordon:
## pickets (the Rebels' are cut stakes), tape or rope between them, and the red
## triangles hung point-down on it.
static func _minefield(model: Node3D, rebel: bool, rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector3] = []
	for tries in 60:
		if spots.size() >= 7:
			break
		var p := Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
		var ok := true
		for q in spots:
			if p.distance_to(q) < 0.75:
				ok = false
				break
		if ok:
			spots.append(p)
	for i in spots.size():
		var p: Vector3 = spots[i]
		var at := i % 2 == 0
		var r := 0.17 if at else 0.065
		var dirt := _mk(model, Res.dome(r * 2.2, 10), "earth", p + Vector3(0, -0.015, 0), Vector3(0, rng.randf() * TAU, 0), Color(0.22, 0.17, 0.11), false)
		dirt.scale = Vector3(1.0 + rng.randf_range(0.0, 0.25), 0.12, 1.0)
		if at:
			var body := OD if not rebel else Color(0.38, 0.4, 0.27)
			_mk(model, Res.cyl(r, r, 0.07, 14), "paint", p + Vector3(0, 0.01, 0), Vector3.ZERO, body, false)
			_mk(model, Res.cyl(r * 0.92, r, 0.012, 14), "paint", p + Vector3(0, 0.05, 0), Vector3.ZERO, body.darkened(0.12), false)
			# the fuze in the middle (a pressure ring on the M15)
			_mk(model, Res.cyl(0.045, 0.05, 0.035, 10), "paint", p + Vector3(0, 0.068, 0), Vector3.ZERO, Color(0.42, 0.42, 0.4) if rebel else OD_DARK, false)
		else:
			_mk(model, Res.cyl(r, r * 1.05, 0.05, 10), "paint", p + Vector3(0, 0.005, 0), Vector3.ZERO, Color(0.16, 0.17, 0.13) if rebel else OD, false)
			_mk(model, Res.cyl(r * 0.7, r * 0.8, 0.012, 10), "rubber", p + Vector3(0, 0.034, 0), Vector3.ZERO, null, false)
	# the cordon round the field
	var h := 1.42
	var corners := [Vector3(-h, 0, -h), Vector3(h, 0, -h), Vector3(h, 0, h), Vector3(-h, 0, h)]
	var tops: Array[Vector3] = []
	for c: Variant in corners:
		var top: Vector3 = c + Vector3(rng.randf_range(-0.04, 0.04), 0.82, rng.randf_range(-0.04, 0.04))
		tops.append(top)
		if rebel:
			_rod(model, c + Vector3(0, -0.1, 0), top + Vector3(0, 0.05, 0), 0.028, "wood_dark", null, 5)
		else:
			_beam(model, (c + top) * 0.5, (top - c).normalized(), Vector3(1, 0, 0), Vector3(0.045, 0.012, 0.95), "paint", OD_DARK)
	var tape := Color(0.62, 0.58, 0.46) if rebel else Color(0.85, 0.84, 0.8)
	for i in 4:
		var a: Vector3 = tops[i] + Vector3(0, -0.04, 0)
		var b: Vector3 = tops[(i + 1) % 4] + Vector3(0, -0.04, 0)
		var mid := (a + b) * 0.5 + Vector3(0, -0.06, 0)
		_rod(model, a, mid, 0.008, "paint", tape, 4, false)
		_rod(model, mid, b, 0.008, "paint", tape, 4, false)
		# a triangle on every side, hung point down from the tape
		var sm := mid + (b - a).normalized() * rng.randf_range(-0.3, 0.3)
		var out := (sm - Vector3(0, sm.y, 0)).normalized()
		_xf(model, _sign_mesh(), "paint", Transform3D(Basis.looking_at(out, Vector3.UP), sm + Vector3(0, -0.13, 0)), Color(0.72, 0.1, 0.07))


## A red triangle sign, point down, 28 cm across: a thin plate.
static func _sign_mesh() -> ArrayMesh:
	if _meshes.has("sign"):
		return _meshes.sign
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var s := 0.14
	var t := 0.006
	var pts := [Vector3(-s, s * 0.6, 0), Vector3(s, s * 0.6, 0), Vector3(0, -s * 1.1, 0)]
	for side: float in [-1.0, 1.0]:
		var nz := Vector3(0, 0, side)
		Res.tri(v, n, pts[0] + nz * t, pts[1] + nz * t, pts[2] + nz * t, nz, nz, nz)
	for i in 3:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 3]
		var e := (b - a).cross(Vector3(0, 0, 1)).normalized()
		if e.dot(a + b) < 0.0:
			e = -e
		Res.tri(v, n, a + Vector3(0, 0, -t), b + Vector3(0, 0, -t), b + Vector3(0, 0, t), e, e, e)
		Res.tri(v, n, a + Vector3(0, 0, -t), b + Vector3(0, 0, t), a + Vector3(0, 0, t), e, e, e)
	var m := _commit(v, n)
	_meshes["sign"] = m
	return m


# --- T-walls ---------------------------------------------------------------------------

## Precast T-walls (a "Bremer" wall, cut down): each slab a tall stem on a wide
## foot with a haunch either side where they meet, lifting loops cast into the
## top, set side by side with a hand's-width of daylight between them and
## never quite square.
static func _twalls(model: Node3D, length: float, rng: RandomNumberGenerator) -> void:
	var n := maxi(1, int(round(length / 1.35)))
	var w := length / n
	for i in n:
		var holder := Node3D.new()
		holder.position = Vector3(-length * 0.5 + (i + 0.5) * w, 0, rng.randf_range(-0.015, 0.015))
		holder.rotation = Vector3(rng.randf_range(-0.006, 0.006), rng.randf_range(-0.012, 0.012), 0)
		model.add_child(holder)
		var ww := w - 0.04
		var tone := Color(0.46, 0.45, 0.42) * rng.randf_range(0.92, 1.04)
		tone.a = 1.0
		# the slab in one casting, cut to its section: the wide foot, the
		# haunches sloping up into the stem, the stem tapering as it rises to a
		# chamfered top, every arris broken as a precast mould leaves it
		_mk(holder, BevelMesh.profile(T_WALL_SECTION, ww, 0.02), "precast", Vector3.ZERO, Vector3.ZERO, tone)
		# a forklift slot through the foot each side of the stem
		for fz: float in [-0.3, 0.3]:
			_mk(holder, Res.box(Vector3(ww + 0.004, 0.07, 0.12)), "paint", Vector3(0, 0.05, fz), Vector3.ZERO, Color(0.06, 0.06, 0.055), false)
		for lx: Variant in [-ww * 0.28, ww * 0.28]:
			_mk(holder, Res.torus(0.022, 0.06), "steel", Vector3(lx, 2.64, 0), Vector3(PI * 0.5, 0, 0), RUST, false)
		# a painted serial on a few of them
		if rng.randf() < 0.45:
			_mk(holder, Res.box(Vector3(0.34, 0.12, 0.004)), "paint", Vector3(rng.randf_range(-0.2, 0.2), 1.95, 0.125), Vector3.ZERO, Color(0.12, 0.12, 0.12), false)


# --- HESCO ------------------------------------------------------------------------------

## A run of HESCO cells, `L` metres: each a cage of welded mesh lined with
## geotextile, filled with earth till its sides bulge between the corners;
## spiral coil joints pin each cell to the next. Earth heaped along the foot,
## the odd weed growing out of the fill.
static func _hesco(model: Node3D, length: float, rng: RandomNumberGenerator, h := 1.37, skip := -1) -> void:
	var cw := 1.1
	var n := maxi(1, int(round(length / cw)))
	var d := 1.06
	var cell := _bulge_box(Vector3(cw - 0.03, h, d), 0.055, false)
	for i in n:
		var x := -length * 0.5 + (i + 0.5) * cw
		if i == skip:
			continue  # (a cell left out: a way in)
		var tint := Color(0.53, 0.48, 0.36) * rng.randf_range(0.9, 1.06)
		tint.a = 1.0
		_mk(model, cell, "hesco_cell", Vector3(x, 0, rng.randf_range(-0.012, 0.012)), Vector3(0, rng.randf_range(-0.01, 0.01), 0), tint)
		# the earth it's filled with, settled a little below the rim
		_mk(model, Res.box(Vector3(cw - 0.035, 0.06, d - 0.005)), "earth", Vector3(x, h - 0.06, 0), Vector3.ZERO, Color(0.3, 0.24, 0.16), false)
		if rng.randf() < 0.35:
			var wd := Res.mi(model, Res.sphere(0.12, 6), Mats.foliage(), Vector3(x + rng.randf_range(-0.3, 0.3), h + 0.02, rng.randf_range(-0.3, 0.3)))
			wd.scale = Vector3(1.0, 0.7, 1.0)
			Mats.set_inst(wd, &"tint", Color(0.3, 0.33, 0.16))
		# the top edges of the cage
		for sz: Variant in [-d * 0.5, d * 0.5]:
			_rod(model, Vector3(x - cw * 0.5 + 0.02, h + 0.005, sz), Vector3(x + cw * 0.5 - 0.02, h + 0.005, sz), 0.009, "wire", null, 4, false)
	# coil joints at every corner where the cells meet, and at the ends
	for i in n + 1:
		var x := -length * 0.5 + i * cw
		for sz: Variant in [-d * 0.5, d * 0.5]:
			_rod(model, Vector3(x, 0.0, sz), Vector3(x, h + 0.02, sz), 0.016, "wire", Color(0.34, 0.34, 0.32), 5, false)
	var apron_v := _mk(model, Res.dome(1.0, 14), "earth", Vector3(0, -0.02, 0), Vector3.ZERO, Color(0.3, 0.24, 0.16), false)
	apron_v.scale = Vector3(length * 0.5 + 0.25, 0.12, d * 0.5 + 0.3)


## The FOB's command post, `model` at its middle: a square of HESCO cells four
## to a side, two metres high (the tall kind), one left out at the back for
## the way in behind a baffle of bags; over the middle a roof of sheets on
## bearers under a burst layer of bags (the structure lays the `bags`).
static func command_post(model: Node3D, rng: RandomNumberGenerator, bags: Array) -> void:
	var h := 2.0
	for side in 4:
		var wall := Node3D.new()
		wall.rotation.y = side * PI * 0.5
		model.add_child(wall)
		wall.position = Basis(Vector3.UP, side * PI * 0.5) * Vector3(0, 0, -1.65)
		if side % 2 == 0:
			# (the back wall's second cell from its left, x = 0.55 in the model, is the way in)
			_hesco(wall, 4.4, rng, h, 1 if side == 2 else -1)
		else:
			_hesco(wall, 2.2, rng, h)
	# the roof: bearers across the walls' tops, sheets over them, bags on those
	for i in 4:
		_mk(model, Res.box(Vector3(0.1, 0.1, 3.4)), "wood", Vector3(-1.2 + i * 0.8, h + 0.05, 0), Vector3.ZERO, Color(0.42, 0.33, 0.22))
	_mk(model, Res.box(Vector3(3.5, 0.03, 3.5)), "corrugated", Vector3(0, h + 0.115, 0), Vector3.ZERO, Color(0.42, 0.42, 0.4))
	for r in 6:
		bags.append({"p": Vector3(rng.randf_range(-0.05, 0.05), h + 0.25, -1.4 + r * 0.56), "s": Vector3(3.2, 0.22, 0.46), "r": rng.randf_range(-0.02, 0.02)})
	# the baffle of bags outside the way in, so nothing fired at it goes straight through
	bags.append({"p": Vector3(0.55, 0.3, 2.75), "s": Vector3(1.9, 0.6, 0.45), "r": 0.0})
	bags.append({"p": Vector3(0.55, 0.84, 2.75), "s": Vector3(1.7, 0.48, 0.45), "r": 0.0})
	# and the dark of the doorway past it
	_mk(model, Res.box(Vector3(1.0, 1.9, 0.05)), "plain_dark", Vector3(0.55, 0.95, 1.12), Vector3.ZERO, Color(0.04, 0.04, 0.04), false)


## A box `s` (base on y = 0) whose four sides bulge out by `b` in the middle,
## like a sack or a mesh cage filled with earth. Smooth normals.
static func _bulge_box(s: Vector3, b: float, lid := true) -> ArrayMesh:
	var key := "bulge%.3f,%.3f,%.3f,%.3f,%s" % [s.x, s.y, s.z, b, str(lid)]
	if _meshes.has(key):
		return _meshes[key]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var h := Vector3(s.x * 0.5, s.y * 0.5, s.z * 0.5)
	var seg := 8
	# the four sides: (normal axis, sign); u runs along the side, w up it
	for face in 4:
		var nx := Vector3(1, 0, 0) if face < 2 else Vector3(0, 0, 1)
		var sg := 1.0 if face % 2 == 0 else -1.0
		var nrm := nx * sg
		var ta := Vector3(0, 0, 1) if face < 2 else Vector3(1, 0, 0)
		var half_u: float = h.z if face < 2 else h.x
		var half_n: float = h.x if face < 2 else h.z
		var grid: Array = []
		for j in seg + 1:
			var row: Array = []
			var w := -1.0 + 2.0 * j / seg
			for i in seg + 1:
				var u := -1.0 + 2.0 * i / seg
				var bul := b * (1.0 - u * u) * (1.0 - w * w * 0.6)
				var p := nrm * (half_n + bul) + ta * u * half_u + Vector3(0, h.y + w * h.y, 0)
				var du := -2.0 * b * u * (1.0 - w * w * 0.6) / half_u
				var dw := -2.0 * b * (1.0 - u * u) * w * 0.6 / h.y
				var pn := (nrm - ta * du - Vector3(0, dw, 0)).normalized()
				row.append([p, pn])
			grid.append(row)
		for j in seg:
			for i in seg:
				var a: Array = grid[j][i]
				var bb: Array = grid[j][i + 1]
				var c: Array = grid[j + 1][i + 1]
				var dd: Array = grid[j + 1][i]
				Res.tri(v, n, a[0], bb[0], c[0], a[1], bb[1], c[1])
				Res.tri(v, n, a[0], c[0], dd[0], a[1], c[1], dd[1])
	# the top (the bulged sides' rim, a flat lid inside it) and the bottom
	for top: Variant in [true, false]:
		if top and not lid:
			continue
		var y: float = s.y if top else 0.0
		var nn := Vector3.UP if top else Vector3.DOWN
		var q := [Vector3(-h.x, y, -h.z), Vector3(h.x, y, -h.z), Vector3(h.x, y, h.z), Vector3(-h.x, y, h.z)]
		Res.tri(v, n, q[0], q[1], q[2], nn, nn, nn)
		Res.tri(v, n, q[0], q[2], q[3], nn, nn, nn)
	var m := _commit(v, n)
	_meshes[key] = m
	return m


# --- barricades ------------------------------------------------------------------------

## A barricade thrown up from whatever was to hand, chest high: oil drums filled
## with earth, stacks of tyres, a sheet of roofing propped against a heap of
## rubble, broken concrete, pallets, and sacks along the back and over the top.
static func _barricade(model: Node3D, length: float, rng: RandomNumberGenerator, bags: Array) -> void:
	var x := -length * 0.5 + 0.05
	var last := -1
	while x < length * 0.5 - 0.35:
		# drums most often, then tyres; never the same thing twice running
		var r := rng.randf()
		var k := 0 if r < 0.32 else (1 if r < 0.57 else (2 if r < 0.72 else (3 if r < 0.86 else 4)))
		if k == last:
			k = (k + 1 + rng.randi() % 4) % 5
		last = k
		var room := length * 0.5 - x
		var holder := Node3D.new()
		holder.position = Vector3(0, 0, rng.randf_range(-0.12, 0.1))
		model.add_child(holder)
		var x0 := x
		var nb := bags.size()
		match k:
			0:
				x = _bar_drums(holder, x, room, rng, bags)
			1:
				x = _bar_tyres(holder, x, room, rng, bags)
			2:
				x = _bar_sheet(holder, x, room, rng)
			3:
				x = _bar_block(holder, x, room, rng)
			_:
				x = _bar_pallets(holder, x, room, rng, bags)
		# each piece dragged in a little askew
		var mx := (x0 + x) * 0.5
		holder.position += Vector3(mx, 0, 0)
		holder.rotation.y = rng.randf_range(-0.16, 0.16)
		for c in holder.get_children():
			(c as Node3D).position.x -= mx
		var hxf := Transform3D(Basis(Vector3.UP, holder.rotation.y), holder.position)
		for bi in range(nb, bags.size()):
			var e: Dictionary = bags[bi]
			e.p = hxf * ((e.p as Vector3) - Vector3(mx, 0, 0))
			e.r = float(e.r) + holder.rotation.y
	# sacks along the back, holding it all up
	bags.append({"p": Vector3(0, 0.3, 0.3), "s": Vector3(length - 0.2, 0.6, 0.4), "r": 0.0})
	# rubble kicked about at its foot
	for i in 7:
		var p := Vector3(rng.randf_range(-length * 0.5, length * 0.5), 0.05, rng.randf_range(-0.75, -0.45))
		_mk(model, Res.box(Vector3(rng.randf_range(0.12, 0.3), rng.randf_range(0.06, 0.14), rng.randf_range(0.1, 0.25))), "rubble" if i % 2 == 0 else "brick", p,
			Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), null, false)
	var apron_v := _mk(model, Res.dome(1.0, 12), "earth", Vector3(0, -0.02, 0), Vector3.ZERO, Color(0.3, 0.25, 0.18), false)
	apron_v.scale = Vector3(length * 0.5 + 0.2, 0.1, 0.75)


## Two oil drums side by side, a sandbag on each, sometimes a third lying across them.
static func _bar_drums(model: Node3D, x: float, room: float, rng: RandomNumberGenerator, bags: Array) -> float:
	var cols := [Color(0.24, 0.32, 0.42), Color(0.5, 0.17, 0.12), Color(0.3, 0.33, 0.2), Color(0.58, 0.45, 0.14), Color(0.42, 0.42, 0.4)]
	var n := 2 if room > 1.3 else 1
	for i in n:
		var p := Vector3(x + 0.31 + i * 0.6, 0, rng.randf_range(-0.22, -0.08))
		_drum(model, p, cols[rng.randi() % cols.size()], rng, false)
	if n == 2 and rng.randf() < 0.45:
		# a third laid across the two
		_drum(model, Vector3(x + 0.61, 0.88, -0.15), cols[rng.randi() % cols.size()], rng, true)
	else:
		for i in n:
			bags.append({"p": Vector3(x + 0.31 + i * 0.6, 0.98, -0.12), "s": Vector3(0.5, 0.19, 0.4), "r": rng.randf_range(-0.3, 0.3)})
	return x + n * 0.6 + 0.05


## A drum standing or lying across the others (BuildingFittings.drum).
static func _drum(model: Node3D, p: Vector3, col: Color, rng: RandomNumberGenerator, lying: bool) -> void:
	var yaw := rng.randf() * TAU
	if lying:
		yaw = rng.randf_range(-0.2, 0.2)
	BuildingFittings.drum(BuildingKit.nodes(model), p, Res.vary(col, 0.1, rng), lying, yaw)


static func _bar_tyres(model: Node3D, x: float, room: float, rng: RandomNumberGenerator, bags: Array) -> float:
	var n := 2 if room > 1.6 else 1
	for i in n:
		var p := Vector3(x + 0.4 + i * 0.76, 0, rng.randf_range(-0.2, 0.0))
		var k := rng.randi_range(3, 5)
		for j in k:
			var q := p + Vector3(rng.randf_range(-0.06, 0.06), 0.105 + j * 0.205, rng.randf_range(-0.06, 0.06))
			_mk(model, Res.torus(0.18, 0.39), "rubber", q, Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)), null)
		# filled with earth, a sack or two on the short stacks
		_mk(model, Res.cyl(0.2, 0.2, k * 0.2, 8), "earth", p + Vector3(0, k * 0.1, 0), Vector3.ZERO, Color(0.28, 0.22, 0.15), false)
		if k < 5:
			bags.append({"p": p + Vector3(0, k * 0.205 + 0.1 + (0.19 if k == 3 else 0.0) * 0.5, 0), "s": Vector3(0.55, 0.19 * (2 if k == 3 else 1), 0.42), "r": rng.randf_range(-0.4, 0.4)})
	return x + n * 0.76 + 0.06


## A sheet of rusty roofing propped against a heap of rubble.
static func _bar_sheet(model: Node3D, x: float, room: float, rng: RandomNumberGenerator) -> float:
	var w := minf(1.5, room - 0.1)
	if w < 0.7:
		return x + 0.4
	var heap := _mk(model, Res.dome(1.0, 10), "rubble", Vector3(x + w * 0.5, 0, 0.05), Vector3.ZERO, null)
	heap.scale = Vector3(w * 0.5, 1.0, 0.45)
	_mk(model, Res.box(Vector3(w, 1.2, 0.025)), "corrugated", Vector3(x + w * 0.5, 0.58, -0.3), Vector3(0.2, rng.randf_range(-0.05, 0.05), rng.randf_range(-0.04, 0.04)), RUST.lightened(0.15))
	return x + w + 0.05


## A lump of broken concrete (a slab off a building), bricks on it.
static func _bar_block(model: Node3D, x: float, room: float, rng: RandomNumberGenerator) -> float:
	var w := minf(1.0, room - 0.05)
	var rot := Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.1, 0.1))
	var c := Vector3(x + w * 0.5, 0.36, -0.05)
	_mk(model, Res.box(Vector3(w, 0.75, 0.75)), "precast", c, rot, Color(0.46, 0.45, 0.42))
	# the reinforcing bars it was torn off, bent and rusted
	var b := Basis.from_euler(rot)
	for i in 3:
		var a := c + b * Vector3(-w * 0.5 + 0.15 + i * 0.22, 0.3, rng.randf_range(-0.25, 0.25))
		_rod(model, a, a + b * Vector3(rng.randf_range(-0.15, 0.15), 0.35, rng.randf_range(-0.2, 0.2)), 0.01, "rust_steel", null, 4, false)
	for i in 3:
		_mk(model, Res.box(Vector3(0.24, 0.07, 0.12)), "brick", Vector3(x + w * 0.5 + rng.randf_range(-0.3, 0.3), 0.78 + i * 0.07, rng.randf_range(-0.2, 0.15)), Vector3(0, rng.randf() * TAU, 0))
	return x + w + 0.05


static func _bar_pallets(model: Node3D, x: float, room: float, rng: RandomNumberGenerator, bags: Array) -> float:
	var w := minf(1.2, room - 0.05)
	var n := rng.randi_range(4, 6)
	if n < 6:
		bags.append({"p": Vector3(x + w * 0.5, n * 0.13 + 0.095, -0.1), "s": Vector3(w * 0.9, 0.19, 0.42), "r": rng.randf_range(-0.15, 0.15)})
	var kit := BuildingKit.nodes(model)
	for i in n:
		var p := Vector3(x + w * 0.5 + rng.randf_range(-0.05, 0.05), i * 0.13, -0.1)
		BuildingFittings.pallet(kit, p, Vector2(w, 0.9), Color(0.52, 0.42, 0.3), rng.randf_range(-0.08, 0.08))
	return x + w + 0.05


# --- ammunition cache --------------------------------------------------------------------

## Stores stacked on pallets, half under a tarp: for the Coalition, olive cans
## of small-arms rounds strapped in blocks and long crates of rockets and
## mortar bombs; for the Rebels, wooden crates painted green with rope
## handles, zinc cases, an open crate of RPG rounds, a blue plastic sheet. Low
## sandbags in front and a red flag on a stake (an ammunition point).
static func _ammo_cache(model: Node3D, rebel: bool, rng: RandomNumberGenerator, bags: Array) -> void:
	for px: float in [-0.68, 0.68]:
		_pallet(model, Vector3(px, 0, 0.15), rng)
	if rebel:
		var crate := Color(0.3, 0.36, 0.22)
		for i in 3:
			for j in 2:
				var cp := Vector3(-0.68 + rng.randf_range(-0.03, 0.03), 0.13 + 0.17 + i * 0.34, -0.1 + j * 0.5)
				_crate(model, cp, Vector3(1.0, 0.32, 0.45), crate, rng)
		for i in 2:
			_crate(model, Vector3(0.68, 0.13 + 0.17 + i * 0.34, -0.1), Vector3(1.05, 0.32, 0.45), crate.darkened(0.08), rng)
		# zinc cases of rounds, and an open crate of RPG rounds
		for i in 4:
			_mk(model, Res.box(Vector3(0.36, 0.14, 0.22)), "steel", Vector3(0.45 + (i % 2) * 0.4, 0.2, 0.42 + (i / 2) * 0.25), Vector3(0, rng.randf_range(-0.1, 0.1), 0), Color(0.6, 0.6, 0.58))
		_mk(model, Res.box(Vector3(1.0, 0.04, 0.45)), "wood_dark", Vector3(0.68, 0.8, -0.1), Vector3(0, 0.05, 0), crate.darkened(0.2))
		for i in 3:
			_rpg_round(model, Vector3(0.38 + i * 0.25, 0.86, -0.1), rng)
		# a blue tarp over the back of it
		_tarp(model, Vector3(-0.4, 0, 0.15), Color(0.18, 0.3, 0.5))
	else:
		# cans of 5.56 and 7.62, strapped in a block on the pallet
		for ix in 3:
			for iz in 5:
				for iy in 4:
					var cp := Vector3(-0.68 + (ix - 1) * 0.33, 0.13 + 0.095 + iy * 0.19, 0.15 + (iz - 2) * 0.165)
					_mk(model, Res.box(Vector3(0.3, 0.18, 0.15)), "paint", cp, Vector3.ZERO, OD.darkened(rng.randf_range(0.0, 0.14)))
		for sx: float in [-0.3, 0.3]:
			_mk(model, Res.box(Vector3(0.035, 0.012, 0.86)), "canvas", Vector3(-0.68 + sx, 0.9, 0.15), Vector3.ZERO, Color(0.66, 0.6, 0.42), false)
			for sz: float in [-0.43, 0.43]:
				_mk(model, Res.box(Vector3(0.035, 0.77, 0.012)), "canvas", Vector3(-0.68 + sx, 0.51, 0.15 + sz), Vector3.ZERO, Color(0.66, 0.6, 0.42), false)
		# long crates: rockets and mortar bombs, stencilled
		for i in 3:
			for j in 2:
				var cp := Vector3(0.68, 0.13 + 0.12 + i * 0.25, -0.12 + j * 0.42)
				_mk(model, Res.box(Vector3(1.1, 0.23, 0.38)), "paint", cp, Vector3(0, rng.randf_range(-0.04, 0.04), 0), OD_DARK.lightened(rng.randf_range(0.0, 0.1)))
				_mk(model, Res.box(Vector3(0.12, 0.234, 0.384)), "paint", cp + Vector3(0.3, 0, 0), Vector3.ZERO, ROUND_BAND.darkened(0.25), false)
		_tarp(model, Vector3(0.5, 0, 0.15), Color(0.35, 0.37, 0.25))
	# low sacks along the front, and the red flag
	bags.append({"p": Vector3(0, 0.2, -0.95), "s": Vector3(2.6, 0.4, 0.42), "r": 0.0})
	_rod(model, Vector3(1.45, -0.1, -0.9), Vector3(1.45, 1.55, -0.9), 0.016, "wood", null, 5)
	_mk(model, Res.box(Vector3(0.36, 0.26, 0.01)), "paint", Vector3(1.64, 1.38, -0.9), Vector3(0, 0, -0.08), Color(0.7, 0.1, 0.07))


static func _pallet(model: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	BuildingFittings.pallet(BuildingKit.nodes(model), p, Vector2(1.15, 1.0), Res.vary(Color(0.55, 0.45, 0.32), 0.08, rng))


static func _crate(model: Node3D, c: Vector3, s: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var yaw := rng.randf_range(-0.05, 0.05)
	BuildingFittings.crate(BuildingKit.nodes(model), c - Vector3(0, s.y * 0.5, 0), s, Res.vary(col, 0.06, rng), yaw, "wood_painted")


## A PG-7 round lying in its crate: the cone of the warhead, the motor, the fins.
static func _rpg_round(model: Node3D, p: Vector3, rng: RandomNumberGenerator) -> void:
	var r := Vector3(PI * 0.5, rng.randf_range(-0.1, 0.1), 0)
	var b := Basis.from_euler(r)
	_mk(model, Res.cyl(0.02, 0.042, 0.2, 10), "paint", p + b * Vector3(0, 0.22, 0), r, Color(0.3, 0.35, 0.22), false)
	_mk(model, Res.cyl(0.042, 0.042, 0.1, 10), "paint", p + b * Vector3(0, 0.07, 0), r, Color(0.3, 0.35, 0.22), false)
	_mk(model, Res.cyl(0.022, 0.022, 0.28, 8), "paint", p + b * Vector3(0, -0.12, 0), r, Color(0.2, 0.22, 0.2), false)


## A fly sheet pitched over the stacks at `p`: a ridge on two poles, the
## sides pegged out low front and back, the stores in its shade.
static func _tarp(model: Node3D, p: Vector3, col: Color) -> void:
	var ridge := 1.62
	var eave := 1.0
	var half := 0.78
	for sx: float in [-0.72, 0.72]:
		_rod(model, p + Vector3(sx, -0.1, 0), p + Vector3(sx, ridge + 0.1, 0), 0.022, "wood", null, 5)
		for sz: float in [-1.0, 1.0]:
			BuildingWire.guy(BuildingKit.nodes(model), p + Vector3(sx, eave, sz * half), p + Vector3(sx * 1.2, 0.0, sz * (half + 0.55)), true, "peg")
	var ang := atan2(ridge - eave, half)
	var ln := Vector2(half, ridge - eave).length() + 0.04
	for sz: float in [-1.0, 1.0]:
		_mk(model, Res.box(Vector3(1.5, 0.02, ln)), "canvas", p + Vector3(0, (ridge + eave) * 0.5, sz * half * 0.5), Vector3(sz * ang, 0, 0), col.darkened(0.06 if sz > 0.0 else 0.0))


# --- camouflage net --------------------------------------------------------------------

## A camouflage net pitched over a centre pole and four corner poles and draped
## down the sides nearly to the ground, so what's under it has no shape and
## throws no shadow of its own; guy ropes out to pegs. Woodland green and brown
## for the Coalition, the Rebels' a faded desert pattern on cut poles.
static func _camo_net(model: Node3D, rebel: bool, rng: RandomNumberGenerator) -> Array:
	var net := MeshInstance3D.new()
	net.mesh = net_mesh(rng.randi() % 2)
	net.material_override = Mats.netting_tent()
	Camo.dress_net(net, 1 if rebel else 0)
	model.add_child(net)
	var pk := "wood_dark" if rebel else "steel"
	var pc: Variant = (null as Variant) if rebel else Color(0.45, 0.46, 0.42)
	_rod(model, Vector3(0, 0, 0), Vector3(0, 2.55, 0), 0.03, pk, pc, 6)
	# a spreader at the top so the pole doesn't punch through
	_mk(model, Res.cyl(0.16, 0.16, 0.02, 8), "metal_dark", Vector3(0, 2.56, 0), Vector3.ZERO, null, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var base := Vector3(sx * 2.5, 0, sz * 2.5)
			_rod(model, base, base + Vector3(0, 1.78, 0), 0.025, pk, pc, 5)
			# guyed out to a peg
			BuildingWire.guy(BuildingKit.nodes(model), base + Vector3(0, 1.85, 0), Vector3(sx * 3.5, 0.0, sz * 3.5), true, "picket")
	return [net]


## The net's shape: a square 2S across (7.2 m), `top` high in the middle
## over the centre pole, held at `eave` by corner poles `pole` out, sagging
## between them and draped down to `hem` (knee height) at its edges. UV runs
## 0..1 corner to corner (the netting shader frays its edge).
static func net_mesh(v: int, net_size := 3.6, pole := 2.5, top := 2.6, eave := 1.8, hem := 0.35) -> ArrayMesh:
	var key := "net%d|%s|%s|%s|%s|%s" % [v, net_size, pole, top, eave, hem]
	if _meshes.has(key):
		return _meshes[key]
	var num := int(clampf(net_size * 5.5, 20.0, 32.0))
	var pos: Array = []
	for j in num + 1:
		var row: Array = []
		for i in num + 1:
			var x := (float(i) / num * 2.0 - 1.0) * net_size
			var z := (float(j) / num * 2.0 - 1.0) * net_size
			var d := maxf(absf(x), absf(z))
			# how far along a side from its corner pole (0 at a corner, 1 mid-side)
			var mid := 1.0 - minf(absf(x), absf(z)) / maxf(d, 0.01)
			var y := 0.0
			if d < pole:
				var f := d / pole
				y = lerpf(top, eave, pow(f, 0.8)) - 0.32 * f * mid
			else:
				var g := (d - pole) / (net_size - pole)
				y = lerpf(eave - 0.32 * mid, hem + 0.25 * mid, pow(g, 0.7))
			y += 0.08 * sin(x * 2.1 + v * 1.7) * sin(z * 1.7 - v) + 0.04 * sin(x * 5.3 + z * 4.1 + v)
			row.append(Vector3(x, y, z))
		pos.append(row)
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	var uu := PackedVector2Array()
	var nrm: Array = []
	for j in num + 1:
		var row2: Array = []
		for i in num + 1:
			var du: Vector3 = pos[j][mini(i + 1, num)] - pos[j][maxi(i - 1, 0)]
			var dv: Vector3 = pos[mini(j + 1, num)][i] - pos[maxi(j - 1, 0)][i]
			var q := dv.cross(du).normalized()
			row2.append(q if q.y >= 0.0 else -q)
		nrm.append(row2)
	for j in num:
		for i in num:
			var q := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			for tri: Variant in [[0, 1, 2], [0, 2, 3]]:
				var k0: Array = q[tri[0]]
				var k1: Array = q[tri[1]]
				var k2: Array = q[tri[2]]
				var a: Vector3 = pos[k0[1]][k0[0]]
				var b: Vector3 = pos[k1[1]][k1[0]]
				var c: Vector3 = pos[k2[1]][k2[0]]
				var na: Vector3 = nrm[k0[1]][k0[0]]
				var order: Array = [k0, k2, k1] if (b - a).cross(c - a).dot(na) > 0.0 else [k0, k1, k2]
				for k: Variant in order:
					vv.append(pos[k[1]][k[0]])
					nn.append(nrm[k[1]][k[0]])
					uu.append(Vector2(float(k[0]) / num, float(k[1]) / num))
	var m := _commit(vv, nn, uu)
	_meshes[key] = m
	return m


# --- crew weapons ----------------------------------------------------------------------

# The crew rig and the mesh use the same local axis, even when the pit turns.
const MORTAR_SOCKET := Vector3(0, 0.12, 0.25)
const MORTAR_AXIS := Vector3(0, sin(deg_to_rad(62.0)), -cos(deg_to_rad(62.0)))
const MORTAR_PALM_R := MORTAR_SOCKET + MORTAR_AXIS * 0.86 + Vector3(0.045, 0, 0.026)
const MORTAR_PALM_L := MORTAR_SOCKET + MORTAR_AXIS * 0.65 + Vector3(-0.045, 0, 0.026)


## The mortar in its pit: an 81 mm M252 for the Coalition, an 82 mm 2B14 for
## the Rebels - the round baseplate dug in, the tube laid at about sixty
## degrees, the bipod with its elevating and traversing gear and the sight on
## the left, and bombs laid out ready on their crates beside the gunner.
static func _mortar(model: Node3D, rebel: bool, rng: RandomNumberGenerator) -> void:
	var tube_col := OD_DARK if not rebel else Color(0.24, 0.27, 0.2)
	var base := Vector3(0, 0.05, 0.25)
	_mk(model, Res.cyl(0.27, 0.31, 0.06, 16), "paint", base, Vector3.ZERO, tube_col.darkened(0.1))
	for i in 6:
		var a := TAU * i / 6.0
		_mk(model, Res.box(Vector3(0.03, 0.05, 0.25)), "paint", base + Vector3(sin(a) * 0.13, 0.04, cos(a) * 0.13), Vector3(0, a, 0), tube_col.darkened(0.15))
	# the tube, from the ball at its base up and out over the front of the pit
	var dir := MORTAR_AXIS
	var b0 := MORTAR_SOCKET
	var b1 := b0 + dir * 1.27
	_mk(model, Res.sphere(0.065, 8), "gunmetal_w", b0)
	_rod(model, b0, b1, 0.05, "paint", tube_col, 12)
	_rod(model, b1 - dir * 0.05, b1 + dir * 0.03, 0.062, "paint", tube_col.darkened(0.1), 12)
	# the bipod: a collar on the tube, two legs splayed to the ground, the
	# elevating screw between them and the traversing gear across the top
	var collar := b0 + dir * 0.82
	_rod(model, collar - dir * 0.05, collar + dir * 0.05, 0.068, "gunmetal_w", null, 10)
	var yoke := collar + Vector3(0, -0.1, -0.12)
	_rod(model, collar, yoke, 0.03, "gunmetal_w", null, 6)
	_rod(model, yoke + Vector3(-0.17, 0, 0), yoke + Vector3(0.17, 0, 0), 0.025, "gunmetal_w", null, 6)
	var feet := [Vector3(-0.36, 0.0, -0.62), Vector3(0.36, 0.0, -0.62)]
	for f: Variant in feet:
		_rod(model, yoke + Vector3(signf(f.x) * 0.15, 0, 0), f, 0.022, "paint", tube_col, 6)
		_mk(model, Res.cyl(0.04, 0.05, 0.03, 8), "gunmetal_w", f + Vector3(0, 0.015, 0))
	var mid: Vector3 = (feet[0] + feet[1]) * 0.5 + Vector3(0, 0.32, 0.02)
	_rod(model, feet[0] + Vector3(0, 0.3, 0), feet[1] + Vector3(0, 0.3, 0), 0.012, "gunmetal_w", null, 5)
	_rod(model, yoke, mid, 0.026, "gunmetal_w", null, 6)
	# the handwheels and the sight on the left
	_mk(model, Res.torus(0.04, 0.06), "gunmetal_w", yoke + Vector3(0.24, 0, 0), Vector3(0, 0, PI * 0.5), null, false)
	_mk(model, Res.torus(0.035, 0.05), "gunmetal_w", mid + Vector3(0, -0.12, 0.05), Vector3(PI * 0.5, 0, 0), null, false)
	var sight := yoke + Vector3(-0.24, 0.1, 0.04)
	_mk(model, Res.box(Vector3(0.08, 0.1, 0.12)), "paint", sight, Vector3.ZERO, Color(0.2, 0.22, 0.18))
	_mk(model, Res.cyl(0.022, 0.022, 0.12, 8), "gunmetal_w", sight + Vector3(0, 0.1, 0.02), Vector3(-0.4, 0, 0))
	# bombs laid out on their crates beside him, and more in the open crate
	var crate_c := Color(0.4, 0.31, 0.2) if rebel else OD
	for i in 2:
		var cp := Vector3(0.95, 0.15 + i * 0.28, 0.75 + rng.randf_range(-0.03, 0.03))
		_mk(model, Res.box(Vector3(0.75, 0.27, 0.35)), "wood_painted" if rebel else "paint", cp, Vector3(0, 0.15 + rng.randf_range(-0.05, 0.05), 0), crate_c.darkened(i * 0.08))
	for i in 4:
		_bomb(model, Vector3(0.68 + i * 0.13, 0.62, 0.7 + (i % 2) * 0.04), Vector3(PI * 0.5, 0.15, 0) + Vector3(0, 0, 0), rebel)
	for i in 3:
		_bomb(model, Vector3(-0.85 + i * 0.12, 0.07, 0.95), Vector3(0, 0, rng.randf_range(-0.05, 0.05)), rebel)
	# the gunner's floor dug down a little, his kit in the corner
	_mk(model, Res.box(Vector3(0.5, 0.3, 0.3)), "canvas", Vector3(-1.0, 0.15, 0.4), Vector3(0, 0.4, 0), Color(0.32, 0.33, 0.24))


## A mortar bomb standing on its tail fins (rot turns it).
static func _bomb(model: Node3D, p: Vector3, rot: Vector3, rebel: bool) -> void:
	var holder := Node3D.new()
	holder.position = p
	holder.rotation = rot
	model.add_child(holder)
	var body := ROUND_OD if not rebel else Color(0.36, 0.38, 0.3)
	var s := _mk(holder, Res.sphere(0.045, 10), "paint", Vector3(0, 0.17, 0), Vector3.ZERO, body)
	s.scale = Vector3(1.0, 2.4, 1.0)
	_mk(holder, Res.cyl(0.046, 0.046, 0.02, 10), "paint", Vector3(0, 0.21, 0), Vector3.ZERO, ROUND_BAND, false)
	_mk(holder, Res.cyl(0.012, 0.016, 0.06, 6), "gunmetal_w", Vector3(0, 0.3, 0), Vector3.ZERO, null, false)
	_mk(holder, Res.cyl(0.016, 0.016, 0.12, 6), "paint", Vector3(0, 0.0, 0), Vector3.ZERO, body.darkened(0.2), false)
	for a in 4:
		_mk(holder, Res.box(Vector3(0.003, 0.06, 0.07)), "paint", Vector3(0, -0.04, 0), Vector3(0, a * PI * 0.25, 0), body.darkened(0.25), false)


## The anti-tank weapon: a Javelin (the launch tube on the parapet, the command
## launch unit clamped to it, spare rounds in their tubes behind) for the
## Coalition; an SPG-9 recoilless rifle on its tripod, the venturi flaring at
## the back, rounds in an open crate, for the Rebels.
static func _at_weapon(model: Node3D, rebel: bool, rng: RandomNumberGenerator) -> void:
	if rebel:
		var g := Node3D.new()
		g.position = Vector3(0, 0.82, -0.55)
		g.rotation.y = rng.randf_range(-0.12, 0.12)
		model.add_child(g)
		var tc := Color(0.27, 0.3, 0.21)
		# the barrel: 2.1 m, the muzzle, the breech and its venturi
		_mk(g, Res.cyl(0.055, 0.055, 1.6, 12), "paint", Vector3(0, 0.12, -0.35), Vector3(PI * 0.5, 0, 0), tc)
		_mk(g, Res.cyl(0.062, 0.062, 0.1, 12), "paint", Vector3(0, 0.12, -1.15), Vector3(PI * 0.5, 0, 0), tc.darkened(0.1))
		_mk(g, Res.cyl(0.09, 0.09, 0.3, 12), "paint", Vector3(0, 0.12, 0.55), Vector3(PI * 0.5, 0, 0), tc.darkened(0.05))
		_mk(g, Res.cyl(0.07, 0.12, 0.2, 12), "gunmetal_w", Vector3(0, 0.12, 0.8), Vector3(PI * 0.5, 0, 0))
		# the sight and the firing grip
		_mk(g, Res.box(Vector3(0.07, 0.12, 0.16)), "paint", Vector3(-0.12, 0.2, 0.2), Vector3.ZERO, Color(0.18, 0.2, 0.16))
		_mk(g, Res.cyl(0.025, 0.025, 0.14, 8), "gunmetal_w", Vector3(-0.12, 0.27, 0.3), Vector3(PI * 0.5, 0, 0))
		_mk(g, Res.box(Vector3(0.04, 0.12, 0.05)), "gunmetal_w", Vector3(0.03, 0.03, 0.3), Vector3(0.3, 0, 0))
		# the tripod (its little wheels folded up)
		_rod(g, Vector3(0, 0.05, 0.1), Vector3(0, -0.82, -0.75), 0.022, "paint", tc.darkened(0.1))
		for sx: float in [-1.0, 1.0]:
			_rod(g, Vector3(sx * 0.03, 0.05, 0.12), Vector3(sx * 0.5, -0.82, 0.55), 0.022, "paint", tc.darkened(0.1))
			_mk(g, Res.cyl(0.08, 0.08, 0.04, 10), "rubber", Vector3(sx * 0.33, -0.48, 0.38), Vector3(0, 0, PI * 0.5), null, false)
		# PG-9 rounds in their crate
		_mk(model, Res.box(Vector3(1.05, 0.25, 0.4)), "wood_painted", Vector3(0.9, 0.13, 0.6), Vector3(0, 0.3, 0), Color(0.33, 0.37, 0.24))
		for i in 2:
			_rpg_round(model, Vector3(0.75 + i * 0.22, 0.29, 0.6) + Vector3(0, 0, 0.05 * i), rng)
		return
	# the Javelin on the parapet, pointing out
	var lg := Node3D.new()
	lg.position = Vector3(0, 0.97, -1.1)
	lg.rotation = Vector3(0.03, rng.randf_range(-0.1, 0.1), 0)
	model.add_child(lg)
	var tube := Color(0.3, 0.32, 0.23)
	_mk(lg, Res.cyl(0.07, 0.07, 1.2, 12), "paint", Vector3(0, 0.0, 0), Vector3(PI * 0.5, 0, 0), tube)
	for z: float in [-0.58, 0.58]:
		_mk(lg, Res.cyl(0.088, 0.088, 0.09, 12), "rubber", Vector3(0, 0, z), Vector3(PI * 0.5, 0, 0), null)
	_mk(lg, Res.box(Vector3(0.02, 0.06, 0.32)), "paint", Vector3(0, -0.075, 0.1), Vector3.ZERO, tube.darkened(0.2))
	# the CLU: a box of electronics with its sight and handles, clamped on the left
	_mk(lg, Res.box(Vector3(0.26, 0.24, 0.3)), "paint", Vector3(-0.16, 0.05, 0.2), Vector3.ZERO, Color(0.36, 0.36, 0.3))
	_mk(lg, Res.cyl(0.05, 0.05, 0.12, 10), "gunmetal_w", Vector3(-0.16, 0.08, 0.4), Vector3(PI * 0.5, 0, 0))
	_mk(lg, Res.box(Vector3(0.18, 0.1, 0.05)), "gunmetal_w", Vector3(-0.16, 0.2, 0.04))
	for sx: float in [-0.28, -0.04]:
		_mk(lg, Res.box(Vector3(0.03, 0.12, 0.04)), "gunmetal_w", Vector3(sx, -0.02, 0.28), Vector3(0.3, 0, 0))
	# spare rounds in their tubes, laid on the floor behind the parapet
	for i in 2:
		_mk(model, Res.cyl(0.07, 0.07, 1.2, 12), "paint", Vector3(1.0 + i * 0.17, 0.08, 0.35), Vector3(PI * 0.5, 0.2, 0), tube.darkened(0.05))
	_mk(model, Res.box(Vector3(0.5, 0.25, 0.3)), "paint", Vector3(-1.0, 0.13, 0.5), Vector3(0, 0.3, 0), OD)


## A militia's tunnel entrance (in `root`, standing on the ground): the shaft
## going down black, shored round its mouth with timber frames and boards, a
## ladder down into it; a ring of sandbags round the mouth (a gap where men go
## in); a sheet of corrugated iron propped over it on poles against the eyes
## overhead; the spoil heaped behind; a hurricane lamp hung on a frame post.
## Returns where its flag should hang.
static func tunnel_mouth(root: Node3D, rng: RandomNumberGenerator) -> Vector3:
	var k := BuildingKit.nodes(root, rng)
	var wood := Color(0.42, 0.31, 0.2)
	var earth := Color(0.33, 0.26, 0.18)
	# the hole, its sides falling away into the dark
	k.cyl(0.95, 0.95, 0.02, Vector3(0, 0.015, 0), "plain_dark", Color(0.02, 0.02, 0.02), Vector3.ZERO, 16, false)
	k.cyl(0.95, 0.85, 1.2, Vector3(0, -0.6, 0), "earth", earth.darkened(0.5), Vector3.ZERO, 16, false)
	# the shoring round its mouth: four frames, boards between
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var p := Vector3(cos(a), 0, sin(a)) * 0.9
		k.box(Vector3(0.14, 0.7, 0.14), p + Vector3(0, 0.2, 0), "wood_dark", wood.darkened(rng.randf_range(0.0, 0.15)))
	for side in 4:
		var a := TAU * side / 4.0
		var face := k.at_point(Vector3(cos(a), 0, sin(a)) * 0.86, Vector3(0, -a + PI * 0.5, 0))
		for b in 2:
			face.box(Vector3(1.3, 0.16, 0.05), Vector3(rng.randf_range(-0.04, 0.04), 0.1 + b * 0.18, 0), "wood", wood.lightened(rng.randf_range(-0.05, 0.1)), Vector3(0, 0, rng.randf_range(-0.04, 0.04)), false)
	# the ladder down
	for sx: float in [-0.2, 0.2]:
		k.rod(Vector3(sx, -1.2, -0.6), Vector3(sx, 0.9, -0.82), 0.03, "wood", wood.lightened(0.1), 6, false)
	for i in 6:
		var y := -1.0 + i * 0.32
		var z := lerpf(-0.6, -0.82, (y + 1.2) / 2.1)
		k.rod(Vector3(-0.2, y, z), Vector3(0.2, y, z), 0.02, "wood", wood.lightened(0.1), 4, false)
	# sandbags round the mouth, a gap at the ladder
	var ring := 14
	for i in ring:
		var a := TAU * (i + 0.5) / ring
		if absf(angle_difference(a, -PI * 0.5)) < 0.5:
			continue
		var p := Vector3(cos(a), 0, sin(a)) * 1.45
		for c in 2:
			k.part(Res.sphere(0.5, 8), "sandbag", Transform3D(Basis(Vector3.UP, -a + PI * 0.5) * Basis.from_scale(Vector3(0.62, 0.16, 0.34)), p + Vector3(0, 0.08 + c * 0.15, 0)), Color(0.5, 0.45, 0.32).darkened(rng.randf_range(0.0, 0.15)), c == 1)
	# the sheet propped over its back half on two poles, its far edge down on
	# the spoil: the mouth open under it at the front
	var sheet := Basis(Vector3.RIGHT, 0.36)
	for sx: float in [-0.95, 0.95]:
		k.rod(Vector3(sx, 0, 0.0), Vector3(sx, 1.25, 0.0), 0.035, "wood_dark", wood.darkened(0.1), 6)
	k.part(Res.box(Vector3(2.2, 0.03, 2.3)), "corrugated", Transform3D(sheet, Vector3(0, 0.84, 1.05)), Color(0.42, 0.3, 0.2))
	# the spoil heaped behind
	for i in 3:
		k.part(Res.sphere(0.5, 8), "earth", Transform3D(Basis.from_scale(Vector3(rng.randf_range(1.2, 1.8), rng.randf_range(0.5, 0.8), rng.randf_range(0.8, 1.2))), Vector3(-0.8 + i * 0.8, 0.12, 1.75 + rng.randf_range(-0.15, 0.15))), earth.darkened(rng.randf_range(0.0, 0.12)))
	# a hurricane lamp hung on the front post
	var post := Vector3(cos(PI * 1.25), 0, sin(PI * 1.25)) * 0.9 + Vector3(0, 0.55, 0)
	k.cyl(0.05, 0.06, 0.16, post + Vector3(-0.08, 0.0, 0), "metal_dark", Color(0.3, 0.25, 0.15), Vector3.ZERO, 8, false)
	k.cyl(0.035, 0.035, 0.08, post + Vector3(-0.08, 0.02, 0), "glass", Color(0.9, 0.75, 0.4), Vector3.ZERO, 8, false)
	return Vector3(0.95, 1.5, 0.0)


# --- a structure kind's works, built through StructureModels -----------------------

static func trench(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	# the hole itself is drawn by the TrenchNet; here: the dig site while it's
	# being dug, and a little kit along the lip once it's done
	var site := Node3D.new()
	site.name = "Site"
	st.model.add_child(site)
	for sz: float in [-0.75, 0.75]:
		var tape := Res.mi(site, Res.box(Vector3(st.size.x, 0.03, 0.05)), Res.mat(Color(0.85, 0.82, 0.7)), Vector3(0, 0.3, sz), Vector3.ZERO, false)
		tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for x: float in [-st.size.x * 0.5, 0.0, st.size.x * 0.5]:
			Res.mi(site, Res.box(Vector3(0.05, 0.4, 0.05)), Res.mat(Structure.C_WOOD), Vector3(x, 0.2, sz), Vector3.ZERO, false)
	var scrape := Res.mi(site, Res.box(Vector3(st.size.x, 0.04, 1.4)), Res.mat(Color(0.16, 0.12, 0.08)), Vector3(0, 0.02, 0), Vector3.ZERO, false)
	scrape.name = "Scrape"
	for i in 3:
		var pile := Res.mi(site, Res.sphere(0.55, 8), Res.mat(Res.vary(Color(0.24, 0.19, 0.13), 0.05, rng)), Vector3((i - 1) * st.size.x * 0.33, 0.0, 1.35 * (1.0 if i % 2 == 0 else -1.0)), Vector3.ZERO, false)
		pile.scale = Vector3(1.4, 0.55, 0.9)
		pile.name = "Pile%d" % i
	var damage := Node3D.new()
	damage.name = "Damage"
	st.model.add_child(damage)
	for i in 5:
		var x := rng.randf_range(-st.size.x * 0.35, st.size.x * 0.35)
		var z := rng.randf_range(-0.35, 0.35)
		Res.mi(damage, Res.box(Vector3(0.12, 0.08, rng.randf_range(0.4, 0.9))), Res.mat(Structure.C_WOOD.darkened(0.3)), Vector3(x, 0.18, z), Vector3(0.15, rng.randf() * TAU, 0.2), false)
	st._make_trench_furnishings()


## A bunker's model (_build_model).
static func bunker(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var bags := job.bags
	if st.team == 1:
		# a log-and-earth dugout: earth banked against the walls up to the
		# firing slits, a roof of logs under a mound of earth and bags,
		# log posts at the corners and a lintel log over every slit
		for i in 9:
			var lgg := Res.mi(st.model, Res.cyl(0.15, 0.16, 6.3, 7), Res.mat(Structure.C_WOOD.darkened(0.25)), Vector3(-2.8 + i * 0.7, 2.5, 0), Vector3(PI / 2, 0, 0))
			lgg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var soil_variant := posmod(st.eid, 4)
		var mound := st._mk(WorksModels.roof_soil(soil_variant), "bank", Vector3(0, 2.6, 0), Vector3.ZERO, Color(0.29, 0.27, 0.17))
		mound.material_override = TrenchNet.bank_material()
		for x: float in [-2.85, 2.85]:
			for z: float in [-2.85, 2.85]:
				Res.mi(st.model, Res.cyl(0.16, 0.18, 2.5, 7), Res.mat(Structure.C_WOOD.darkened(0.3)), Vector3(x, 1.25, z))
		Res.mi(st.model, Res.cyl(0.13, 0.13, 3.0, 7), Res.mat(Structure.C_WOOD.darkened(0.3)), Vector3(0, 1.72, -2.86), Vector3(0, 0, PI / 2))
		for sx: float in [-1.0, 1.0]:
			Res.mi(st.model, Res.cyl(0.13, 0.13, 2.2, 7), Res.mat(Structure.C_WOOD.darkened(0.3)), Vector3(sx * 2.86, 1.72, 0), Vector3(PI / 2, 0, 0))
		WorksModels.berms(st.model, 2.8, 1.0, 2.0, true, st)
		for i in 6:
			var x := -2.0 + i * 0.8
			var y := 2.6 + WorksModels.roof_soil_height(Vector2(x, -2.2), soil_variant) + 0.08
			bags.append({"p": Vector3(x, y, -2.2), "s": Vector3(0.75, 0.2, 0.45), "r": rng.randf_range(-0.09, 0.09)})
	else:
		# reinforced concrete, cast in place (BuildingPillbox): the walls
		# drawn from their parts as one pour with chamfered corners; the
		# roof slab over them, its observation cupola, hatch and vent; a
		# splayed embrasure at every slit; earth banked up to the slits,
		# the steel doors open at the back, a whip aerial; the grime of a
		# season and the bullet strikes round the slits
		var bk := st._kit(rng)
		if st.team == 0:
			bk.paint = st.team  # (the Coalition's painted over in its camouflage)
		var wc := BuildingPillbox.CONCRETE
		BuildingPillbox.walls(bk, st.parts, wc)
		BuildingPillbox.roof(bk, BuildingPillbox.WEATHERED, rng)
		BuildingPillbox.embrasure(bk.on_face(Vector3(0, 0, -BuildingPillbox.HALF), Vector3.FORWARD), 2.6, wc)
		for sx: float in [-1.0, 1.0]:
			BuildingPillbox.embrasure(bk.on_face(Vector3(sx * BuildingPillbox.HALF, 0, 0), Vector3(sx, 0, 0)), 1.8, wc)
		WorksModels.berms(st.model, 2.8, 0.95, 2.0, false, st)
		var rear := bk.on_face(Vector3(0, 0, BuildingPillbox.HALF), Vector3.BACK)
		BuildingPillbox.door(rear, 2.0, 1.9)
		BuildingPillbox.step_irons(rear, 2.2)
		BuildingFittings.whip(bk, Vector3(-1.2, BuildingPillbox.SLAB_TOP, 1.2), 2.4)
		BuildingPillbox.weather(bk, st.parts, wc, rng)
	st._box(Vector3(0, 0.02, 0), Vector3(4.4, 0.04, 4.4), Color(0.3, 0.29, 0.27), 0.0, false)


## A run of sandbags: the bags laid by Structure, on an apron of trodden earth.
static func sandbags(job: StructureModelJob) -> void:
	apron(job.st.model, job.st.size.x * 0.5 + 0.25, 0.75)


## The works build() makes whole (walls, HESCO, barricades, caches, nets, wire,
## mines, tank traps): what it keeps out of the merge goes into job.keep.
static func works(job: StructureModelJob) -> void:
	job.keep = build(job.st, job.st.model, job.rng, job.bags)


## A machine-gun nest: the gun on its mount in a ring of bags, on an apron of
## its own, or dug into a trench, which then clears its own parapet and kit
## from the bay.
static func mg_nest(job: StructureModelJob) -> void:
	var st := job.st
	st._mg_model(job.rng, job.bags)
	if st.variant != 1:
		apron(st.model, st.foot.x + 0.3, st.foot.y + 0.3)
	elif st.world != null:
		for other: Variant in st.world.structures_near(st.position, 8.0):
			if other.skind == StructureKind.TRENCH and not other.gone and other.model != null:
				other.refresh_trench_furnishings()


## A mortar pit: the floor dug out and trodden flat inside the ring of bags.
static func mortar_pit(job: StructureModelJob) -> void:
	pit_floor(job.st.model, 1.7)
	apron(job.st.model, 2.8, 2.8)
	build(job.st, job.st.model, job.rng, job.bags)


## An anti-tank post on its apron.
static func at_post(job: StructureModelJob) -> void:
	apron(job.st.model, job.st.foot.x + 0.3, job.st.foot.y + 0.3)
	build(job.st, job.st.model, job.rng, job.bags)


## A watchtower: its timbers from the parts, then the rest of it.
static func watchtower(job: StructureModelJob) -> void:
	var st := job.st
	for p: Variant in st.parts:
		st._box(p.p, p.s, Structure.C_WOOD if p.s.y > 1.0 else Structure.C_WOOD.lightened(0.05), p.r)
	tower(st.model, job.rng, job.bags)


## A tunnel: a dug shaft, shored, sandbagged, a sheet propped over it, and
## the side's flag hung from it.
static func tunnel(job: StructureModelJob) -> void:
	var hang := tunnel_mouth(job.st.model, job.rng)
	job.st._flag = job.st._box(hang, Vector3(0.5, 0.3, 0.03), job.flag_color)
