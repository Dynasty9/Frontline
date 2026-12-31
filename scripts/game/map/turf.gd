class_name Turf
extends Node3D
## What grows between the tufts right in front of a man's eyes: short turf,
## clover and last year's dead stems lying in it. The meadow's clumps (Grass)
## stand a metre apart, made to be seen from a commander's height; from a
## soldier's own eyes the ground between them was a smooth green carpet.
##
## It's grown only round an eye near the ground, and only as far as single
## blades can be told apart: REACH metres. In small cells, worked out on the
## worker from the same maps as the meadow (Grass.ChunkJob's), so it's thick
## where the grass is, thin in the shade and on dry crests, and nowhere on
## roads, floors and bare earth. It's drawn with the grass's own shader, so it
## burns, is buried, trodden and lit as the grass is.

const CELL := 4.0
const REACH := 12.0  # the last of it (m): each tuft shrinks away over the last few metres before
const NEAR := 7.0  # and of half the tufts (the shader's NEARER short of it)
const EYE_MOST := 5.0  # and none for an eye higher over the ground than this (m)
const EYE_GONE := 8.0  # (let go again only well above it, or a hover would flicker it)
const THICK := 28.0  # tufts a square metre, in a good meadow
const BATCH := 6  # cells a job places
const FINISH := 3  # and cells made into meshes a frame

var grass: Grass
var mat: ShaderMaterial
var meshes: Array[ArrayMesh] = []
var _built: Dictionary[Vector2i, Array] = {}
var _again: Dictionary[Vector2i, bool] = {}  # cells whose ground changed: the old turf stands till the new is made
var _queue: Array[Vector2i] = []
var _center := Vector2i(999999, 999999)
var _running: Array[TurfJob] = []
var _placed: Array[TurfJob] = []
var _task := -1
var _on := false


func setup(under: Grass, code: String, light: int) -> void:
	grass = under
	name = "Turf"
	meshes = [blades(), herbs()]
	mat = ShaderMaterial.new()
	mat.shader = CloudShadow.make(MapDims.shader("#define TURF\n" + code), light)
	for k: String in ["scar", "base_col", "mid_col", "tip_col", "dry_col", "deform_tex", "drift_tex", "trench_mask"]:
		var v: Variant = under.mat.get_shader_parameter(k)
		if v != null:
			mat.set_shader_parameter(k, v)
	mat.set_shader_parameter("grass_reach", REACH)
	mat.set_shader_parameter("wind", 0.012)  # (a few centimetres tall: it only trembles)
	mat.set_shader_parameter("head_col", Color(0.42, 0.35, 0.21))  # (dead stems)


func _exit_tree() -> void:
	if _task >= 0:
		ViewJobs.finish(_task)
		_task = -1


## All of it gone, to grow again (the ground's been worked out afresh).
func clear() -> void:
	for key: Vector2i in _built:
		_free(_built[key])
	_built.clear()
	_again.clear()
	_queue.clear()
	_placed.clear()
	_center = Vector2i(999999, 999999)


## The ground changed in these chunks of the meadow's (a building, a road).
func regrow(chunks: Dictionary) -> void:
	for key: Vector2i in _built:
		if Vector2i((Vector2(key) * CELL / Grass.CHUNK).floor()) in chunks:
			_again[key] = true
	_center = Vector2i(999999, 999999)


static func _free(nodes: Array) -> void:
	for node: Node in nodes:
		node.queue_free()


## `eye`: the camera, `ground`: the ground's height under it.
func follow(eye: Vector3, ground: float) -> void:
	var high := eye.y - ground
	var on := high < (EYE_GONE if _on else EYE_MOST)
	if on != _on:
		_on = on
		if not on:
			clear()
	if _task >= 0 and ViewJobs.is_done(_task):
		ViewJobs.finish(_task)
		_task = -1
		_placed.append_array(_running)
		_running.clear()
	if not _on:
		_placed.clear()
		return
	_stream(eye)
	for i in FINISH:
		if _placed.is_empty():
			break
		_finish(_placed.pop_front())
	if _task < 0 and not _queue.is_empty():
		_dispatch()


## The cells round the eye: those out of reach let go, those come into it queued.
func _stream(eye: Vector3) -> void:
	var center := Vector2i(floori(eye.x / CELL), floori(eye.z / CELL))
	if center == _center:
		return
	_center = center
	for key: Vector2i in _built.keys():
		if not wanted(key, center, 1):
			_free(_built[key])
			_built.erase(key)
			_again.erase(key)
		else:
			for node: MultiMeshInstance3D in _built[key]:
				_thin(node, key)
	_queue.clear()
	var r := ceili(REACH / CELL)
	for x in range(center.x - r, center.x + r + 1):
		for z in range(center.y - r, center.y + r + 1):
			var key := Vector2i(x, z)
			if wanted(key, center, 0) and (not _built.has(key) or _again.has(key)) and not _out(key):
				_queue.append(key)
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - center).length_squared() < (b - center).length_squared())


func _out(key: Vector2i) -> bool:
	for job in _running:
		if job.cell == key:
			return true
	for job in _placed:
		if job.cell == key:
			return true
	return false


## Whether any of `cell` can be in reach of an eye somewhere in `center`, or
## within `spare` cells of that. (`reach`: metres.)
static func wanted(cell: Vector2i, center: Vector2i, spare: int, reach := REACH) -> bool:
	var gap := Vector2(maxi(absi(cell.x - center.x) - 1 - spare, 0), maxi(absi(cell.y - center.y) - 1 - spare, 0)) * CELL
	return gap.length() < reach


func _dispatch() -> void:
	while _running.size() < BATCH and not _queue.is_empty():
		var job := TurfJob.new()
		grass.ground_for(job, _queue.pop_front())
		_running.append(job)
	if OS.has_feature("nothreads"):
		_grow(_running)
		_placed.append_array(_running)
		_running.clear()
	else:
		_task = ViewJobs.add(_grow.bind(_running.duplicate()), "Turf: cells")


static func _grow(jobs: Array[TurfJob]) -> void:
	for job in jobs:
		job.run()


func _finish(job: TurfJob) -> void:
	if job.generation != grass._generation:
		_center = Vector2i(999999, 999999)  # (grown on the old ground: asked for again)
		return
	if (_built.has(job.cell) and not _again.has(job.cell)) or not wanted(job.cell, _center, 1):
		return
	if _again.erase(job.cell):
		_free(_built[job.cell])
	var nodes: Array = []
	for i in meshes.size():
		if not job.turf[i].is_empty():
			var node := _patch(meshes[i], job, i)
			add_child(node)
			nodes.append(node)
	_built[job.cell] = nodes


## A cell's tufts of one kind. (Not by Grass._mm: that goes over every tuft on
## the main thread for its bounds, too much for cells a man walks into all the
## time; a cell this small is as high as its corners, give or take.)
func _patch(mesh: Mesh, job: TurfJob, kind: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = job.turf[kind].size() / 16
	mm.buffer = job.turf[kind]
	var low := INF
	var high := -INF
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE, Vector2(0.5, 0.5)]:
		var y := grass.atmo.world.terrain.deform_at(Vector3(job.cell.x + corner.x, 0.0, job.cell.y + corner.y) * CELL)
		low = minf(low, y)
		high = maxf(high, y)
	# (and room under it for a shell hole dug since)
	mm.custom_aabb = AABB(Vector3(job.cell.x * CELL - 0.5, low - 3.0, job.cell.y * CELL - 0.5), Vector3(CELL + 1.0, high - low + 5.0, CELL + 1.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.set_meta(&"far_ones", job.far_ones[kind])
	_thin(node, job.cell)
	return node


## Leaves out the tufts that only show NEAR, in a cell with none of it that close.
func _thin(node: MultiMeshInstance3D, cell: Vector2i) -> void:
	node.multimesh.visible_instance_count = -1 if wanted(cell, _center, 0, NEAR) else int(node.get_meta(&"far_ones"))


## One cell's turf, placed on the worker.
class TurfJob extends Grass.ChunkJob:
	var turf: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]  # (each kind's, as a MultiMesh takes it)
	var far_ones: Array[int] = [0, 0]  # how many of them, the first, show further than NEAR

	func run() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(cell) + seed + 5501
		# (each kind's: those that show to REACH, then those only NEAR)
		var tufts: Array[Array] = [[], [], [], []]
		var tones: Array[Array] = [[], [], [], []]
		var origin := Vector3(cell.x * CELL, 0.0, cell.y * CELL)
		var middle := origin + Vector3(CELL * 0.5, 0.0, CELL * 0.5)
		var m := moisture(middle)
		if hollow(middle) > 0.6:
			return
		var short := town.has_area() and town.grow(12.0).has_point(Vector2(middle.x, middle.z))
		for i in int(CELL * CELL * THICK):
			# (all the dice first: a tuft that doesn't grow leaves the others where they were)
			var p := origin + Vector3(rng.randf() * CELL, 0.0, rng.randf() * CELL)
			var keep := rng.randf()
			var size := rng.randf_range(0.75, 1.3)
			var tall := rng.randf_range(0.7, 1.4)
			var yaw := rng.randf() * TAU
			var tone := rng.randf()
			var kind := rng.randf()
			if absf(p.x) > half - 1.0 or absf(p.z) > half - 1.0 or is_blocked(p):
				continue
			var g := amount(p)
			var scoured := Grass.wash_at(wash, p) if not wash.is_empty() else 0.0
			var shade := Grass.canopy_in(canopy, p)
			# (closer to all or nothing than the tall grass: turf covers the ground or it isn't there)
			var lush := smoothstep(0.08, 0.6, g * lerpf(dry_thick, 1.15, m)) * lerpf(1.0, 0.3, shade) * (1.0 - scoured * 0.8)
			if keep > lush or on_rut(p) or debris(p) > 0.45 or boggy(p) > 0.55:
				continue
			# clover and the like grow in patches
			var patch := noise.get_noise_2d(p.x * 6.0 + 90.0, p.z * 6.0 - 40.0)
			var which := 1 if kind < 0.08 + 0.55 * smoothstep(0.05, 0.4, patch) * m else 0
			var up := size * tall * lerpf(0.75, 1.15, m) * (0.7 if short else 1.0) * (1.0 - scoured * 0.5)
			var close := i % 2
			tufts[which * 2 + close].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, up, size)), p))
			tones[which * 2 + close].append(Color(g, tone, m, scoured + close * 2.0))
		for kind in 2:
			far_ones[kind] = tufts[kind * 2].size()
			turf[kind] = Grass.instance_buffer(tufts[kind * 2] + tufts[kind * 2 + 1], tones[kind * 2] + tones[kind * 2 + 1])


## A tuft of turf: fine blades a finger to a hand tall, of all heights, and a
## dead stem or two lying among them (UV.x 1: the shader's `head_col`).
static func blades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6151
	for i in 22:
		var a := rng.randf() * TAU
		var foot := Vector3(cos(a), 0.0, sin(a)) * sqrt(rng.randf()) * 0.19
		var way := a + rng.randf_range(-0.9, 0.9)
		var yaw := rng.randf() * TAU
		var side := Vector3(cos(yaw), 0.0, sin(yaw)) * rng.randf_range(0.0026, 0.0044)
		if i < 5:
			# (the tall few bend over; the rest are too short to show it)
			var high := rng.randf_range(0.09, 0.17)
			var lean := Vector3(cos(way), 0.0, sin(way)) * high * rng.randf_range(0.2, 0.75)
			_leaf(st, side, [foot, foot + lean * 0.35 + Vector3.UP * high * 0.62, foot + lean + Vector3.UP * high], 0.5)
		else:
			var high := rng.randf_range(0.035, 0.1)
			_leaf(st, side, [foot, foot + Vector3(cos(way) * rng.randf_range(0.2, 0.9), 1.0, sin(way) * rng.randf_range(0.2, 0.9)) * high], 0.5)
	for i in 2:
		var a := rng.randf() * TAU
		var foot := Vector3(rng.randf_range(-0.1, 0.1), 0.006, rng.randf_range(-0.1, 0.1))
		_leaf(st, Vector3(-sin(a), 0.0, cos(a)) * 0.002, [foot, foot + Vector3(cos(a), 0.05, sin(a)) * rng.randf_range(0.07, 0.15)], 1.0)
	st.index()
	return st.commit()


## A patch of clover: leaves of three on short stalks, held level to the sky.
static func herbs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7307
	for i in 9:
		var a := rng.randf() * TAU
		var at := Vector3(cos(a), 0.0, sin(a)) * sqrt(rng.randf()) * 0.13 + Vector3.UP * rng.randf_range(0.02, 0.065)
		var tilt := Basis(Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.0, 0.5))
		var turn := rng.randf() * TAU
		var size := rng.randf_range(0.009, 0.017)
		for leaf in 3:
			var way := tilt * Vector3(cos(turn + leaf * TAU / 3.0), 0.12, sin(turn + leaf * TAU / 3.0)) * size
			var side := tilt * Vector3(-sin(turn + leaf * TAU / 3.0), 0.0, cos(turn + leaf * TAU / 3.0)) * size * 0.55
			# (a rounded leaf: narrow at the stalk, broad past the middle, blunt)
			for corner: Array in [[at, 0.25], [at + way * 0.75 + side, 0.45], [at + way * 0.75 - side, 0.45],
				[at + way * 0.75 - side, 0.45], [at + way * 0.75 + side, 0.45], [at + way * 1.2, 0.55]]:
				_corner(st, corner[0], 0.5, corner[1])
	st.index()
	return st.commit()


## A blade along `spine`, `side` to either side of it at its foot. (Blunt at the
## tip, a quarter as broad: a point is always finer than a pixel somewhere, and
## showed as a row of dots.)
static func _leaf(st: SurfaceTool, side: Vector3, spine: Array[Vector3], kind: float) -> void:
	for i in spine.size() - 1:
		var up := float(i) / (spine.size() - 1)
		var next := float(i + 1) / (spine.size() - 1)
		var low := side * lerpf(1.0, 0.25, up * up)
		var high := side * lerpf(1.0, 0.25, next * next)
		for corner: Array in [[spine[i], -low, up], [spine[i], low, up], [spine[i + 1], -high, next],
			[spine[i], low, up], [spine[i + 1], high, next], [spine[i + 1], -high, next]]:
			_corner(st, corner[0], kind, corner[2], corner[1])


static func _corner(st: SurfaceTool, at: Vector3, kind: float, up: float, out := Vector3.ZERO) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(kind, up))
	st.set_uv2(Vector2(out.x, out.z))  # (how far it stands out from the blade's middle: the shader broadens it further off)
	st.add_vertex(at + out)
