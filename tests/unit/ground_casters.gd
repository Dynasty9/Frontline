extends UnitTest
## What the ground near the camera casts its shadow from (GroundCasters): few
## triangles where it's smooth, and never far off the real surface. Cast from
## a coarse grid all over, the ground once floated over the shell holes and
## filled them with shadow.

const CELLS := 120
const SIDE := 61.2
const WIDE := CELLS + 1


## A chunk's heights: `shape` of each corner's place in metres.
func _ground(shape: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for z in WIDE:
		for x in WIDE:
			var h: float = shape.call(x * SIDE / CELLS, z * SIDE / CELLS)
			out.append(h)
	return out


func _triangles(steps: PackedInt32Array, finest := 1) -> int:
	return (GroundCasters.arrays(steps, CELLS, SIDE, finest)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3


## How far a caster lies from the ground at worst, over every corner of the
## finest grid, and how often each corner's square is covered.
func _furthest(heights: PackedFloat32Array, steps: PackedInt32Array) -> float:
	var a := GroundCasters.arrays(steps, CELLS, SIDE, 1)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var cell := SIDE / CELLS
	var worst := 0.0
	var area := 0.0
	for t in range(0, idx.size(), 3):
		var spots: Array[Vector2] = []
		var tall: Array[float] = []
		for k in 3:
			var at := Vector2(v[idx[t + k]].x + SIDE * 0.5, v[idx[t + k]].z + SIDE * 0.5) / cell
			spots.append(at)
			tall.append(heights[roundi(at.y) * WIDE + roundi(at.x)])
		var whole := (spots[1] - spots[0]).cross(spots[2] - spots[0])
		check(whole > 0.0, "a triangle faces down")
		area += whole * 0.5
		var box := Rect2(spots[0], Vector2.ZERO).expand(spots[1]).expand(spots[2])
		for z in range(roundi(box.position.y), roundi(box.end.y) + 1):
			for x in range(roundi(box.position.x), roundi(box.end.x) + 1):
				var p := Vector2(x, z)
				var one := (p - spots[0]).cross(spots[2] - spots[0]) / whole
				var two := (spots[1] - spots[0]).cross(p - spots[0]) / whole
				if one < -0.001 or two < -0.001 or one + two > 1.001:
					continue
				var h := tall[0] + (tall[1] - tall[0]) * one + (tall[2] - tall[0]) * two
				worst = maxf(worst, absf(h - heights[z * WIDE + x]))
	near(area, float(CELLS * CELLS), 0.5, "the caster covers the chunk once")
	return worst


func test_level_ground_and_even_slopes_cast_from_a_few_large_triangles() -> void:
	for shape: Callable in [func(_x: float, _z: float) -> float: return 3.0, func(x: float, z: float) -> float: return x * 0.3 - z * 0.1]:
		var steps := GroundCasters.block_steps(_ground(shape), CELLS)
		eq(_triangles(steps), 15 * 15 * 2, "two triangles a block")


func test_a_shell_hole_keeps_the_grid_the_eye_sees() -> void:
	var hole := Vector2(30.0, 22.0)
	var heights := _ground(func(x: float, z: float) -> float: return -1.1 * maxf(0.0, 1.0 - Vector2(x, z).distance_squared_to(hole) / 4.0))
	var steps := GroundCasters.block_steps(heights, CELLS)
	var block := int(hole.y / SIDE * 15.0) * 15 + int(hole.x / SIDE * 15.0)
	eq(steps[block], 1, "the hole's own block is on the finest grid")
	check(_furthest(heights, steps) <= GroundCasters.CLOSE + 0.0001, "the caster keeps to the hole's shape")
	check(_triangles(steps) < CELLS * CELLS * 2 / 10, "and the ground round it is cast from a few triangles: %d" % _triangles(steps))


func test_rolling_ground_stays_within_reach_of_its_caster() -> void:
	var heights := _ground(func(x: float, z: float) -> float: return 2.5 * sin(x * 0.16) * cos(z * 0.11) + 0.3 * sin(x * 0.9 + z))
	var steps := GroundCasters.block_steps(heights, CELLS)
	check(_furthest(heights, steps) <= GroundCasters.CLOSE + 0.0001, "no corner further off than CLOSE")


func test_a_corner_carries_its_place_on_its_own_grid() -> void:
	# (what the shader slides it by, as the chunk's own mesh: Atmosphere._grid_mesh)
	var atmo := Atmosphere.new()
	for level in 4:
		var steps := PackedInt32Array()
		steps.resize(15 * 15)
		steps.fill(1 << level)
		var cast := GroundCasters.arrays(steps, CELLS, SIDE, 1)
		var grid := atmo._grid_mesh(SIDE, SIDE / (CELLS >> level), -1.0, -1.0, level).surface_get_arrays(0)
		var want := {}
		var v: PackedVector3Array = grid[Mesh.ARRAY_VERTEX]
		for i in v.size():
			want[Vector2i((Vector2(v[i].x, v[i].z) * 1000.0).round())] = Vector4((grid[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i].x, (grid[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i].y, (grid[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].x, (grid[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i].y)
		v = cast[Mesh.ARRAY_VERTEX]
		var wrong := 0
		for i in v.size():
			var uv: Vector2 = (cast[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i]
			var uv2: Vector2 = (cast[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[i]
			var other: Vector4 = want.get(Vector2i((Vector2(v[i].x, v[i].z) * 1000.0).round()), Vector4.INF)
			if not other.is_equal_approx(Vector4(uv.x, uv.y, uv2.x, uv2.y)):
				wrong += 1
		eq(wrong, 0, "corners on grid %d that differ from the chunk's own" % level)
	atmo.free()


func test_the_grid_reads_the_heights_between_the_samples() -> void:
	var rows: Array[PackedFloat32Array] = []
	for z in 130:
		var row := PackedFloat32Array()
		for x in 130:
			row.append(x * 0.5 + z * 0.25)
		rows.append(row)
	var heights := GroundCasters.grid_heights(rows, Vector2(0.25, 0.75), 1.02, CELLS)
	near(heights[0], 0.25 * 0.5 + 0.75 * 0.25, 0.0001, "the first corner")
	near(heights[7 * WIDE + 5], (0.25 + 5 * 1.02) * 0.5 + (0.75 + 7 * 1.02) * 0.25, 0.0001, "one further in")


class Field extends World:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


## The ground's chunks and nothing else of the atmosphere.
class Bare extends Atmosphere:
	func _ready() -> void:
		pass

	func _process(_dt: float) -> void:
		pass

	func _exit_tree() -> void:
		pass


func _bare_ground(field: Field) -> Bare:
	field.terrain = TerrainMap.new(field)
	var atmo := Bare.new()
	atmo.world = field
	atmo._deform_tiles = TerrainTexture.new(Image.create(TerrainTexture.TILE, TerrainTexture.TILE, false, Image.FORMAT_RH))
	atmo.sun = DirectionalLight3D.new()
	atmo.sun.shadow_enabled = true
	atmo.add_child(atmo.sun)
	var n := atmo.GROUND_CHUNKS
	var side := atmo.GROUND_HALF * 2.0 / n
	atmo._coarse_cells = 15
	for i in n * n:
		var chunk := MeshInstance3D.new()
		chunk.position = Vector3((i / n + 0.5) * side - atmo.GROUND_HALF, 0.0, (i % n + 0.5) * side - atmo.GROUND_HALF)
		atmo.add_child(chunk)
		atmo._ground_chunks.append(chunk)
		atmo._chunk_level.append(3)
	atmo._lod_eye = Vector3.ZERO
	return atmo


## The casters' next looks, until the chunk at `i` has one (or a while is up).
func _look_until_cast(casters: GroundCasters, i: int) -> bool:
	for _turn in 200:
		casters._process(0.2)
		if (casters._casters[i] as GroundCasters.Caster).node != null:
			return true
		OS.delay_msec(10)
	return false


func test_a_chunk_casts_for_itself_from_a_new_shell_hole_until_its_caster_is_made_again() -> void:
	var field := Field.new()
	add_child(field)
	var atmo := _bare_ground(field)
	field.add_child(atmo)
	var casters := GroundCasters.new(atmo)
	atmo.add_child(casters)
	casters.set_process(false)
	var i := atmo.GROUND_CHUNKS * (atmo.GROUND_CHUNKS / 2) + atmo.GROUND_CHUNKS / 2
	var chunk := atmo._ground_chunks[i]
	atmo._chunk_level[i] = 0
	check(_look_until_cast(casters, i), "a near chunk gets a caster")
	eq(chunk.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "and casts nothing itself")
	var c: GroundCasters.Caster = casters._casters[i]
	eq(c.node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the caster is seen only by the sun")
	var level := (c.meshes[0].surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
	# a shell lands on it
	field.terrain._stamp_crater(chunk.position, 2.0)
	var hit := Vector2i(((Vector2(chunk.position.x, chunk.position.z) + Vector2.ONE * TerrainMap.H) * TerrainMap.DRES).round())
	atmo._deform_tiles.changed.emit(Rect2i(hit - Vector2i.ONE * 8, Vector2i.ONE * 16))
	eq(chunk.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "dug, it casts for itself at once")
	check(c.node == null, "and its caster is gone")
	check(_look_until_cast(casters, i), "until it has a new one")
	eq(chunk.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "which casts for it again")
	check((c.meshes[0].surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > level, "with the hole in it")
	# the camera moves away
	atmo._chunk_level[i] = 2
	casters._process(0.2)
	check(casters._casters.is_empty() and chunk.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "far off, the chunk casts for itself")
	field.free()
