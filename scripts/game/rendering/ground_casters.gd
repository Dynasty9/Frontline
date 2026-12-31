class_name GroundCasters
extends Node3D
## Has the ground near the camera cast its shadow from fewer triangles.
##
## Close by, the ground is drawn on a half-metre grid so that shell holes show
## (Atmosphere._ground_lod), and the sun drew every one of those triangles
## again into each of its shadow maps, though most of the ground is smooth and
## a few large triangles have the same shape. So each near chunk casts through
## a shadows-only mesh of its own: blocks of four metres or so, each on the
## coarsest of the ground's grids that lies within CLOSE of the real surface.
## A block that none of them fits (a crater, a cutting, a crag) keeps the
## very grid the eye sees. That matters: ground cast from a coarse grid all
## over once floated over the shell holes and filled them with shadow.
##
## Until a chunk's caster is made (on a worker), and from the moment its
## ground is dug until it is made again, the chunk casts for itself.

const CLOSE := 0.02  # m: a caster further above the ground than this would shade it
const BLOCK := 8  # cells of the finest grid along a block, which the coarsest crosses in one
const STEPS: Array[int] = [8, 4, 2]  # the coarser grids' cells, in cells of the finest
const LOOK_EVERY := 0.1  # s
const SETTLE := 1.0  # s without a new shell hole before a chunk's caster is made again

var atmo: Atmosphere
var _casters := {}  # a chunk's index -> its Caster
var _states := 0  # the last number a Caster's state was given
var _job: Job
var _job_id := 0
var _look := 0.0
var _held := false  # (measuring what the ground's shadow costs: hold)


## One near chunk's caster.
class Caster:
	var node: MeshInstance3D  # null until it's made
	var meshes: Array[ArrayMesh] = []  # for the chunk drawn on the finest grid, and on the next
	var wait := 0.0
	var state := 0  # another number each time its ground changes


## A chunk's ground as the finest grid draws it, and the casters' triangles
## worked out from it on a worker.
class Job:
	var chunk := 0
	var state := 0  # its Caster's when the heights were read
	var side := 0.0  # m
	var cells := 0  # of the finest grid, along a side
	var corner := Vector2.ZERO  # the chunk's first corner, in height samples
	var first := Vector2i.ZERO  # the sample `rows` begin at
	var rows: Array[PackedFloat32Array] = []
	var made: Array[Array] = []

	func run() -> void:
		var heights := GroundCasters.grid_heights(rows, corner - Vector2(first), side * TerrainMap.DRES / cells, cells)
		var steps := GroundCasters.block_steps(heights, cells)
		for finest: int in [1, 2]:
			made.append(GroundCasters.arrays(steps, cells, side, finest))


func _init(a: Atmosphere) -> void:
	atmo = a
	name = "GroundCasters"


func _ready() -> void:
	atmo._deform_tiles.changed.connect(_ground_changed)


func _exit_tree() -> void:
	if _job != null:
		ViewJobs.finish(_job_id)
		_job = null


func _process(dt: float) -> void:
	for c: Caster in _casters.values():
		c.wait -= dt
	_look -= dt
	if _held or _look > 0.0:
		return
	_look = LOOK_EVERY
	_take()
	_update()


## For measuring only (PerfRun): the casters out of sight, and back in place
## of what the chunks cast themselves.
func hold(on: bool) -> void:
	_held = on
	visible = not on
	for i: int in _casters:
		if not on and (_casters[i] as Caster).node != null:
			atmo._ground_chunks[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Casters for the chunks on the two finest grids, and none for the rest.
func _update() -> void:
	if atmo._ground_chunks.is_empty() or not atmo.sun.shadow_enabled:
		return
	for i: int in _casters.keys():
		if atmo._chunk_level[i] > 1:
			_drop(i)
	var n := atmo.GROUND_CHUNKS
	var side := atmo.GROUND_HALF * 2.0 / n
	var reach := atmo.ground_lod_ranges.y
	var low := ((Vector2(atmo._lod_eye.x, atmo._lod_eye.z) - Vector2(reach, reach) + Vector2.ONE * atmo.GROUND_HALF) / side).floor()
	var high := ((Vector2(atmo._lod_eye.x, atmo._lod_eye.z) + Vector2(reach, reach) + Vector2.ONE * atmo.GROUND_HALF) / side).floor()
	var next := -1
	for x in range(clampi(int(low.x), 0, n - 1), clampi(int(high.x), 0, n - 1) + 1):
		for z in range(clampi(int(low.y), 0, n - 1), clampi(int(high.y), 0, n - 1) + 1):
			var i := x * n + z
			var level := atmo._chunk_level[i]
			if level > 1:
				continue
			var c: Caster = _casters.get(i)
			if c == null:
				c = Caster.new()
				_states += 1
				c.state = _states
				_casters[i] = c
			if c.node != null:
				if c.node.mesh != c.meshes[level]:
					c.node.mesh = c.meshes[level]
			elif c.wait <= 0.0 and _inside(atmo._ground_chunks[i], side) and (next < 0 or level < atmo._chunk_level[next]):
				next = i
	if next >= 0 and _job == null:
		_job = _job_for(next, side)
		_job_id = ViewJobs.add(_job.run, "Ground: shadow casters")


## Whether a chunk is all on the map (past its edge the shader draws the
## country beyond, which the heights here know nothing of).
static func _inside(chunk: MeshInstance3D, side: float) -> bool:
	return maxf(absf(chunk.position.x), absf(chunk.position.z)) + side * 0.5 < MapDims.HALF - 1.0


func _job_for(i: int, side: float) -> Job:
	var tm: TerrainMap = atmo.world.terrain
	var job := Job.new()
	job.chunk = i
	job.state = (_casters[i] as Caster).state
	job.side = side
	job.cells = atmo._coarse_cells * BLOCK
	var at := atmo._ground_chunks[i].position
	job.corner = (Vector2(at.x, at.z) - Vector2.ONE * side * 0.5 + Vector2.ONE * TerrainMap.H) * TerrainMap.DRES - Vector2.ONE * 0.5
	job.first = Vector2i(job.corner.floor())
	# (only these rows: a worker holding on to the map's heights would have
	# the next shell hole copy all of them)
	var span := ceili(side * TerrainMap.DRES) + 3
	for z in span:
		var from := (job.first.y + z) * TerrainMap.DN + job.first.x
		job.rows.append(tm.dh.slice(from, from + span))
	return job


## Puts a caster the worker has made in place, if its ground is still as it was.
func _take() -> void:
	if _job == null or not ViewJobs.is_done(_job_id):
		return
	ViewJobs.finish(_job_id)
	var job := _job
	_job = null
	var c: Caster = _casters.get(job.chunk)
	if c == null or c.state != job.state or c.node != null:
		return
	for surface: Array in job.made:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
		c.meshes.append(mesh)
	var chunk := atmo._ground_chunks[job.chunk]
	c.node = MeshInstance3D.new()
	c.node.mesh = c.meshes[clampi(atmo._chunk_level[job.chunk], 0, 1)]
	c.node.material_override = chunk.material_override
	c.node.layers = chunk.layers
	c.node.custom_aabb = chunk.custom_aabb
	c.node.position = chunk.position
	c.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	c.node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED  # (what it stands in for is there already)
	c.node.set_meta(&"shadow_proxy", true)
	add_child(c.node)
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The chunk casts for itself again, and its caster goes.
func _drop(i: int) -> void:
	_clear(i, _casters[i])
	_casters.erase(i)


func _clear(i: int, c: Caster) -> void:
	if c.node == null:
		return
	atmo._ground_chunks[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	c.node.hide()
	c.node.queue_free()
	c.node = null
	c.meshes.clear()


## Ground dug or laid within `rect` (in height samples).
func _ground_changed(rect: Rect2i) -> void:
	var side := atmo.GROUND_HALF * 2.0 / atmo.GROUND_CHUNKS
	var from := Vector2(rect.position - Vector2i.ONE) / TerrainMap.DRES - Vector2.ONE * TerrainMap.H
	var to := Vector2(rect.end + Vector2i.ONE) / TerrainMap.DRES - Vector2.ONE * TerrainMap.H
	for i: int in _casters:
		var at := atmo._ground_chunks[i].position
		if at.x + side * 0.5 < from.x or at.x - side * 0.5 > to.x or at.z + side * 0.5 < from.y or at.z - side * 0.5 > to.y:
			continue
		var c: Caster = _casters[i]
		_states += 1
		c.state = _states
		c.wait = SETTLE
		_clear(i, c)


## The heights of a grid of cells + 1 corners a side, bilinear between the
## samples in `rows` as the shader reads them. `corner` is the first one's
## place and `spacing` the next one's distance, both in samples.
static func grid_heights(rows: Array[PackedFloat32Array], corner: Vector2, spacing: float, cells: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize((cells + 1) * (cells + 1))
	var k := 0
	for z in cells + 1:
		var fz := corner.y + z * spacing
		var z0 := int(fz)
		var tz := fz - z0
		var near := rows[z0]
		var far := rows[z0 + 1]
		for x in cells + 1:
			var fx := corner.x + x * spacing
			var x0 := int(fx)
			var tx := fx - x0
			out[k] = lerpf(lerpf(near[x0], near[x0 + 1], tx), lerpf(far[x0], far[x0 + 1], tx), tz)
			k += 1
	return out


## The cells each block of a chunk can cast from, by rows: the most of STEPS
## that keeps within CLOSE of `heights`, else 1.
static func block_steps(heights: PackedFloat32Array, cells: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for z in range(0, cells, BLOCK):
		for x in range(0, cells, BLOCK):
			var fit := 1
			for step: int in STEPS:
				if _fits(heights, cells + 1, z * (cells + 1) + x, step):
					fit = step
					break
			out.append(fit)
	return out


## Whether a block (its first corner at `at`) drawn in cells of `step` stays
## within CLOSE of the heights at all its corners.
static func _fits(heights: PackedFloat32Array, wide: int, at: int, step: int) -> bool:
	var share := 1.0 / step
	for cz in range(0, BLOCK, step):
		for cx in range(0, BLOCK, step):
			var o := at + cz * wide + cx
			var a := heights[o]
			var b := heights[o + step]
			var c := heights[o + step * wide]
			var d := heights[o + step * wide + step]
			for z in step + 1:
				for x in step + 1:
					# (a cell's two triangles meet on the line from b to c)
					var h := a + (b - a) * x * share + (c - a) * z * share if x + z <= step \
						else d + (c - d) * (step - x) * share + (b - d) * (step - z) * share
					if absf(h - heights[o + z * wide + x]) > CLOSE:
						return false
	return true


## The casters' surface: every block in cells of its own step, or of `finest`
## where that is coarser (the chunk is drawn no finer than that). A corner
## carries what Atmosphere._grid_mesh gives it, its place on its grid and the
## grid's level and spacing, so far off it slides as the ground does.
static func arrays(steps: PackedInt32Array, cells: int, side: float, finest: int) -> Array:
	var spacing := side / cells
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var block := 0
	for bz in range(0, cells, BLOCK):
		for bx in range(0, cells, BLOCK):
			var step := maxi(steps[block], finest)
			block += 1
			var level := 0
			while (1 << level) < step:
				level += 1
			var across := BLOCK >> level
			var first := v.size()
			for z in across + 1:
				for x in across + 1:
					var gx := bx + x * step
					var gz := bz + z * step
					v.append(Vector3(gx * spacing - side * 0.5, 0.0, gz * spacing - side * 0.5))
					uv.append(Vector2(gx >> level, gz >> level))
					uv2.append(Vector2(level, spacing * step))
			for z in across:
				for x in across:
					var a := first + z * (across + 1) + x
					var c := a + across + 1
					idx.append_array(PackedInt32Array([a, a + 1, c, a + 1, c + 1, c]))
	var normals := PackedVector3Array()
	normals.resize(v.size())
	normals.fill(Vector3.UP)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_INDEX] = idx
	return out
