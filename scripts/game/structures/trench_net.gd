class_name TrenchNet
extends Node3D
## Draws every excavated trench segment as one network dug into the ground.
##
## Segments are rasterised as capsules into a 4 px/m mask over the map. The
## ground, road and grass shaders cut a hole wherever the mask is set; this
## node fills the hole: revetted walls (marching squares on the mask, so
## junctions, bends and zig-zags join up by themselves), a muddy floor with
## duckboards, and the spoil heaped along the lips as a parapet.

const RES := 4  # mask texels per metre
static var N := MapDims.SIZE * RES
const HALF_W := 0.72  # half the trench width (m)
const FLOOR_Y := -1.2
## Shovelled earth slumps round, never to an edge: how far up the heap is, part
## of the way in from the lip to its crest, and from the crest out to its toe,
## where the last of it runs out nearly flat over the ground.
const SPOIL_INNER: Array[Vector2] = [Vector2(0.5, 0.76)]
const SPOIL_OUTER: Array[Vector2] = [Vector2(0.4, 0.68), Vector2(0.72, 0.2)]
const SPOIL_ACROSS: Array[float] = [0.0, 0.25, 0.5, 0.7, 0.86, 1.0]  # what the shader reads of where on the heap it is
const TILE := 16  # (16: _raster_into shifts by 4)

var world: World
var mask := PackedByteArray()
var img: Image
var tex: ImageTexture
var wall_mat: ShaderMaterial
var berm_mat: ShaderMaterial
var floor_mat: ShaderMaterial
var board_mat: ShaderMaterial
var casters: GroundCasters  # what the ground round the camera casts its shadow from
var _drawn := {}  # what's on screen: a system's key (see Raster) -> its System
var _dirty := true
var _cool := 0.0
var _sig := ""
var _depth_shapes := {}
var _depth_cache := {}  # shared mesh corners sample excavation once per rebuild
var _depth_cells: Dictionary[Vector2i, Array] = {}  # World._trench_hash's squares, as _prepare_depths found them: the eids in _depth_shapes
var _seg_keys := {}  # what was cut last time, so only the changed ground is redone


func _init(w: World) -> void:
	world = w
	name = "TrenchNet"


func _ready() -> void:
	mask.resize(int(N * N))
	img = Image.create_from_data(int(N), int(N), false, Image.FORMAT_R8, mask)
	tex = ImageTexture.create_from_image(img)
	bank_material(true).set_shader_parameter("trench_mask", tex)
	bank_material(true).set_shader_parameter("map_half", MapDims.HALF)
	wall_mat = _mat(WALL_SHADER)
	berm_mat = _mat(BERM_SHADER)
	floor_mat = _mat(FLOOR_SHADER)
	board_mat = _mat(BOARD_SHADER)
	board_mat.set_shader_parameter("wood_color", load("res://assets/town/weathered_planks_color.jpg"))
	board_mat.set_shader_parameter("wood_surface", load("res://assets/town/weathered_planks_surface.png"))
	for material: ShaderMaterial in [wall_mat, berm_mat, floor_mat]:
		_bind_earth(material)
	set_fresh(0.0)
	for m: ShaderMaterial in [berm_mat, bank_material(false), bank_material(true)]:
		m.set_shader_parameter("sand", float(Biomes.SAND.get(Biomes.of(world.settings), 0.0)))
	# (this net is made as soon as the ground's chunks are; a browser has no
	# worker to make the casters on)
	var atmo := get_parent() as Atmosphere
	if atmo and world.terrain and world.terrain.deform_img and not OS.has_feature("web") and not OS.has_feature("nothreads"):
		casters = GroundCasters.new(atmo)
		add_child(casters)


func _mat(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CloudShadow.make(code, CloudShadow.PROBES)
	m.set_shader_parameter("trench_mask", null)
	return m


static var _bank_material: ShaderMaterial
static var _cut_bank_material: ShaderMaterial


static func _bind_earth(material: ShaderMaterial) -> void:
	var layers := Atmosphere.terrain_materials()
	material.set_shader_parameter("earth_colors", layers[0])
	material.set_shader_parameter("earth_surfaces", layers[1])


static func bank_material(cut_trenches := false) -> ShaderMaterial:
	if _bank_material == null:
		_bank_material = ShaderMaterial.new()
		_bank_material.shader = CloudShadow.make(BERM_SHADER)
		_bank_material.set_shader_parameter("bank_surface", 1.0)
		_bind_earth(_bank_material)
	if cut_trenches:
		if _cut_bank_material == null:
			_cut_bank_material = _bank_material.duplicate()
			_cut_bank_material.set_shader_parameter("cut_trench", true)
		return _cut_bank_material
	return _bank_material


## The earth of every bank as it was thrown up this season, bare and dark (1),
## or grassed over since (0, as a battle begins: the banks' own material
## outlives one).
func set_fresh(amount: float) -> void:
	for m: ShaderMaterial in [berm_mat, bank_material(false), bank_material(true)]:
		m.set_shader_parameter("fresh", amount)
	for m: ShaderMaterial in [berm_mat, wall_mat, floor_mat, bank_material(false), bank_material(true)]:
		m.set_shader_parameter("black_earth", amount)


func _mi(m: Material, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.mesh = mesh
	mi.visible = false
	add_child(mi)
	return mi


func mark_dirty() -> void:
	_dirty = true


func _process(dt: float) -> void:
	if _raster == null and _making == null and _to_make.is_empty() and not _dirty:
		return
	var t0 := Time.get_ticks_usec()
	_step(dt)
	world.vp("trenches", t0)


func _step(dt: float) -> void:
	if _making != null:
		if not ViewJobs.is_done(_making_task):
			return
		_made_now()
		if _to_make.is_empty():
			_show()
		return
	if not _to_make.is_empty():
		_making = _to_make.pop_back()
		if OS.has_feature("nothreads"):
			_made_arrays = _arrays_of(_making)
			_made_now()
			if _to_make.is_empty():
				_show()
			return
		var sys := _making
		_making_task = ViewJobs.add(func() -> void: _made_arrays = _arrays_of(sys), "Trench system meshes")
		return
	if _raster != null:
		if not ViewJobs.is_done(_raster_task):
			return
		ViewJobs.finish(_raster_task)
		var done := _raster
		_raster = null
		_rebuilt(done, not world.loaded)
		return
	_cool -= dt
	if _dirty and _cool <= 0.0:
		_dirty = false
		_cool = 0.4
		_rebuild_later()


func _exit_tree() -> void:
	if _making != null:
		ViewJobs.finish(_making_task)
		_making = null
	if _raster != null:
		ViewJobs.finish(_raster_task)  # (nothing left running on a worker)
		_raster = null


## The mask drawn afresh for the network's segments: thousands of texels a
## metre of trench, a script loop over each, so on a worker (Raster) as the
## battle goes, not in a frame of its own (the old trenches a battle starts
## with were half a second of the loading screen; a trench dug, a hitch).
## The mask in use stays as it was until the new one is done.
##
## Trenches lie about the map in systems of their own, a line here and a few
## bays there, and one is never drawn any differently for what's dug in
## another. So the raster sorts the segments into systems, and only a system
## that has changed has its meshes made again.
class Raster:
	var segs: Array
	var mask := PackedByteArray()
	var systems: Array[System] = []

	func _init(segments_v: Array) -> void:
		segs = segments_v

	func run() -> void:
		mask.resize(int(TrenchNet.N * TrenchNet.N))
		var tiles := {}
		var firsts: Array[Vector2i] = []  # a tile of each segment's
		for s: Array in segs:
			firsts.append(TrenchNet._raster_into(mask, s[0], s[1], tiles))
		var of := {}  # tile -> which system it's in
		for i in segs.size():
			if not of.has(firsts[i]):
				systems.append(System.new())
				_flood(firsts[i], systems.size() - 1, tiles, of)
			var sys := systems[int(of[firsts[i]])]
			sys.segs.append(segs[i])
			sys.key += str(segs[i]) + "|"
		for t: Vector2i in tiles:
			systems[int(of[t])].tiles.append(t)

	## Every tile joined to `from`, corner to corner or closer, put in `system`.
	## (Two systems are a clear tile, four metres, apart: further than the
	## spoil of one looks for the cut of another, see _berm_strip.)
	func _flood(from: Vector2i, system: int, tiles: Dictionary, of: Dictionary) -> void:
		var todo: Array[Vector2i] = [from]
		of[from] = system
		while not todo.is_empty():
			var t: Vector2i = todo.pop_back()
			for z in range(-1, 2):
				for x in range(-1, 2):
					var next := Vector2i(t.x + x, t.y + z)
					if tiles.has(next) and not of.has(next):
						of[next] = system
						todo.append(next)


## Trenches that join or lie close by one another, drawn together.
class System:
	var key := ""  # its segments and how deep they are: the same key, the same meshes
	var segs: Array = []
	var tiles: Array[Vector2i] = []
	var nodes: Array[GeometryInstance3D] = []


var _raster: Raster = null
var _raster_task := -1
## The systems that make up the network now, and those of them still to have
## their meshes made: one a frame, and the new mask shown with all of them.
var _systems: Array[System] = []
var _to_make: Array[System] = []
## The system whose meshes are being worked out on a view thread (_arrays_of),
## and what came of it: a long line of trench was ~10 ms a section in a frame.
var _making: System = null
var _making_task := -1
var _made_arrays := {}


func _rebuild_later() -> void:
	var segs := segments()
	if not _changed(segs):
		return
	if OS.has_feature("nothreads"):
		rebuild()
		return
	_raster = Raster.new(segs)
	_raster_task = ViewJobs.add(_raster.run, "Trench mask")


const JOG := 2.8  # how far each traverse steps the line sideways
const CORNER := 0.18
const BUILD_GRID := 1.0  # everything you build snaps to whole metres...
const BUILD_ANGLE := PI * 0.25  # ...and to 45 degree headings


static func snap_dir(v: Vector3) -> Vector3:
	var ang := atan2(v.z, v.x)
	ang = round(ang / BUILD_ANGLE) * BUILD_ANGLE
	return Vector3(cos(ang), 0, sin(ang))


static func snap_pos(p: Vector3) -> Vector3:
	return Vector3(snappedf(p.x, BUILD_GRID), 0.0, snappedf(p.z, BUILD_GRID))


static func snap_yaw(y: float) -> float:
	return round(y / BUILD_ANGLE) * BUILD_ANGLE


## Where a building of this kind goes near p: square to the grid, its walls on
## whole-metre lines (linear works like trenches and wire keep their centre line
## on the grid instead, so lines of them meet up).
static func snap_foot(p: Vector3, kind: String, yaw: float) -> Vector3:
	p = snap_pos(p)
	if not Defs.BUILDINGS.has(kind):
		return p
	var s: Vector2 = Defs.BUILDINGS[kind].size
	if minf(s.x, s.y) < 2.0 or kind == "trench":
		return p
	var q := fposmod(yaw, PI)
	var r := fposmod(q, PI * 0.5)
	if r > 0.01 and r < PI * 0.5 - 0.01:
		return p  # on a diagonal: the centre on the grid is the best we can do
	var ex := s.x
	var ez := s.y
	if absf(q - PI * 0.5) < 0.01:
		ex = s.y
		ez = s.x
	p.x = round(p.x - ex * 0.5) + ex * 0.5
	p.z = round(p.z - ez * 0.5) + ez * 0.5
	return p


## Segment placements [pos, yaw, length] for a trench dug from a to b, on the
## build grid. Fire trenches are crenellated: bays along the line, joined by
## short traverses that step it back and forth, so neither a shell nor a gunner
## at one end can sweep more than one bay. `zig` false: one straight trench.
static func layout(a: Vector3, b: Vector3, zig := true, seg_len := 6.0, max_n := 24) -> Array:
	var out := []
	var to := Defs.flat(b - a)
	if to.length() < 1.0:
		return out
	var dir := snap_dir(to)
	a = snap_pos(a)
	var nb := clampi(int(round(to.dot(dir) / seg_len)), 1, max_n)
	var side := dir.cross(Vector3.UP)
	var yaw_b := atan2(-dir.z, dir.x)
	var yaw_j := atan2(-side.z, side.x)
	for i in nb:
		if out.size() >= max_n:
			break
		var off := JOG if zig and i % 2 == 1 else 0.0
		out.append([a + dir * seg_len * (i + 0.5) + side * off, yaw_b, seg_len])
		if zig and i < nb - 1 and out.size() < max_n:
			var off2 := JOG if (i + 1) % 2 == 1 else 0.0
			out.append([a + dir * seg_len * (i + 1) + side * (off + off2) * 0.5, yaw_j, JOG])
	return out


## Signed distance from p to the dug footprint of the segment a-b: a box the
## trench's width, square-ended (run on a little so corners and junctions fill).
static func sd_seg(a: Vector3, b: Vector3, p: Vector3) -> float:
	var d := b - a
	d.y = 0.0
	var l := d.length()
	if l < 0.001:
		return Defs.flat(p - a).length() - HALF_W
	d /= l
	var rel := p - (a + b) * 0.5
	rel.y = 0.0
	var u := absf(rel.dot(d)) - (l * 0.5 + HALF_W - CORNER)
	var v := absf(rel.dot(Vector3(-d.z, 0, d.x))) - (HALF_W - CORNER)
	return Vector2(maxf(u, 0.0), maxf(v, 0.0)).length() + minf(maxf(u, v), 0.0) - CORNER


## How far the dug ground reaches to either side of a section's centre line:
## half the trench's width, and with a rear recess (recess_of), as far back as
## that goes.
const REACH_PLAIN := HALF_W
const REACH_RECESS := 1.25 + HALF_W


## Whether p is in the ground dug for `st`, `margin` in from its edge. Asked
## for every man near a trench several times a tick, of every section in his
## square of the map, and he's metres off nearly all of them: so whether he's
## in the box round the whole section comes first (a hair wider than it is, so
## it never settles a close call), and only then is his place measured.
static func inside(st: Structure, p: Vector3, margin := 0.0) -> bool:
	var at := st.position
	var dx := p.x - at.x
	var dz := p.z - at.z
	var ca := cos(st.yaw)
	var sa := sin(st.yaw)
	var long := st.size.x
	var slack := 0.01 - margin
	if absf(dx * ca - dz * sa) > long * 0.5 + HALF_W + slack:
		return false
	if absf(dx * sa + dz * ca) > (REACH_RECESS if long >= RECESS_MIN else REACH_PLAIN) + slack:
		return false
	var sg := seg_of(st)
	if sd_seg(sg[0], sg[1], p) < -margin:
		return true
	if not has_recess(st):
		return false
	var recess := recess_of(st)
	return sd_seg(recess[0], recess[1], p) < -margin


## Exposed ends slope up to the surface; a connected end stays level through the junction.
static func depth_at(st: Structure, p: Vector3, w: World, margin := 0.05) -> float:
	if not inside(st, p, margin):
		return 0.0
	var depth: float = st.trench_depth()
	var axis := Basis(Vector3.UP, st.yaw) * Vector3.RIGHT
	var along: float = Defs.flat(p - st.position).dot(axis)
	var half: float = st.size.x * 0.5
	if absf(along) > half - 0.6:
		var end: Vector3 = st.position + axis * half * signf(along)
		var joined_depth := -1.0
		for other: Variant in w._trenches_at(end):
			if other != st and not other.gone and other.trench_depth() > 0.0 and inside(other, end, -0.1):
				joined_depth = maxf(joined_depth, other.trench_depth())
		if joined_depth >= 0.0:
			return lerpf(joined_depth, depth, clampf((half + 0.6 - absf(along)) / 1.2, 0.0, 1.0))
		depth *= clampf((half + 0.5 - absf(along)) / 1.1, 0.0, 1.0)
	return depth


## Excavated trench segments as [a, b, depth] centre lines.
func segments() -> Array:
	var out := []
	for st in world.structures:
		if st.gone or st.skind != StructureKind.TRENCH or st.trench_depth() <= 0.0:
			continue
		var seg := seg_of(st)
		seg.append(st.trench_depth())
		out.append(seg)
		var recess := recess_of(st)
		if not recess.is_empty():
			recess.append(st.trench_depth())
			out.append(recess)
	return out


const RECESS_MIN := 5.0  # the shortest bay (m) with a recess


## Long bays have a rear recess, leaving the through route clear for passing.
static func has_recess(st: Variant) -> bool:
	return st.size.x >= RECESS_MIN and st.eid % 3 == 0


## What a rear recess holds: a dugout's entrance (the stairs down to a shelter
## dug deep under the back wall), a roofed funk hole or a supply shelf.
const RECESS_DUGOUT := 0
const RECESS_FUNK_HOLE := 1
const RECESS_SHELF := 2
const DUGOUT_ROOM := 9  # a section's dugout held a section, packed in


static func recess_kind(st: Variant) -> int:
	return posmod(floori(st.eid / 3.0), 3)


## A finished section with a dugout under its back wall, its entrance still
## open (bombardment that brings the section in buries the stairs too).
static func has_dugout(st: Variant) -> bool:
	return st.skind == StructureKind.TRENCH and not st.gone and st.built and has_recess(st) and recess_kind(st) == RECESS_DUGOUT and st.trench_depth() >= 0.85


## How many more the dugout takes: men freed or no longer below don't count.
static func dugout_room(st: Variant) -> int:
	var n := 0
	for s: Variant in st.inside:
		if is_instance_valid(s) and not s.gone and s.hidden_reason == "dugout":
			n += 1
	return DUGOUT_ROOM - n


## Where men go down: the floor of the recess, in front of the door.
static func dugout_door(st: Variant) -> Vector3:
	var rear: Vector3 = Basis(Vector3.UP, st.yaw) * Vector3(0, 0, -st._enemy_side())
	return st.position + rear * 1.25


static func recess_of(st: Variant) -> Array:
	if not has_recess(st):
		return []
	var rear: Vector3 = Basis(Vector3.UP, st.yaw) * Vector3(0, 0, -st._enemy_side())
	return [st.position + rear * 0.35, st.position + rear * 1.25]


static func seg_of(st: Variant) -> Array:
	var d := Basis(Vector3.UP, st.yaw) * Vector3(st.size.x * 0.5, 0, 0)
	return [st.position - d, st.position + d]


## The ground (in metres) touched by trench segments added or filled in
## since the last rebuild; empty the first time (everything is redone).
func _changed_area(segs: Array) -> Rect2:
	var keys := {}
	for s: Variant in segs:
		keys[str(s)] = s
	var first := _seg_keys.is_empty()
	var area := Rect2()
	var any := false
	for pair: Variant in [[keys, _seg_keys], [_seg_keys, keys]]:
		for k: Variant in pair[0]:
			if pair[1].has(k):
				continue
			var s: Array = pair[0][k]
			var r := Rect2(Vector2(s[0].x, s[0].z), Vector2.ZERO).expand(Vector2(s[1].x, s[1].z)).grow(3.0)
			area = r if not any else area.merge(r)
			any = true
	_seg_keys = keys
	return Rect2() if first else area


## The network drawn afresh at once, if it has changed.
func rebuild() -> void:
	var segs := segments()
	if not _to_make.is_empty() or _making != null:
		_make_rest()
	if not _changed(segs):
		return
	if _raster != null:
		ViewJobs.finish(_raster_task)
		_raster = null
	var raster := Raster.new(segs)
	raster.run()
	_rebuilt(raster, true)


## Whether the network's segments differ from those last drawn (and noted so).
func _changed(segs: Array) -> bool:
	var sig := str(segs.size())
	for s: Variant in segs:
		sig += "|" + str(s)
	if sig == _sig:
		return false
	_sig = sig
	return true


## The new mask worked out: the systems that changed have their meshes made,
## at once (`now`) or one a frame, and then it's all shown.
func _rebuilt(done: Raster, now: bool) -> void:
	mask = done.mask
	_systems = done.systems
	_prepare_depths()
	for sys in _systems:
		if not _drawn.has(sys.key):
			_to_make.append(sys)
	if now or _to_make.is_empty():
		_make_rest()


func _make_rest() -> void:
	if _making != null:
		_made_now()
	while not _to_make.is_empty():
		_make(_to_make.pop_back())
	_show()


## The system being made off the main thread: waited for, and put up.
func _made_now() -> void:
	ViewJobs.finish(_making_task)
	_place(_making, _made_arrays)
	_making = null
	_made_arrays = {}


## The new mask in place: uploaded, with the meshes made for it, and those of
## the systems that are no more (or no longer as they were) taken away.
func _show() -> void:
	img = Image.create_from_data(int(N), int(N), false, Image.FORMAT_R8, mask)  # (new each time: the renderer's thread may still read the last)
	var segs := []
	var drawn := {}
	for sys in _systems:
		segs.append_array(sys.segs)
		var kept: System = _drawn.get(sys.key, sys)
		drawn[sys.key] = kept
		for mi in kept.nodes:
			mi.visible = true
	for key: String in _drawn:
		if not drawn.has(key):
			for mi in (_drawn[key] as System).nodes:
				mi.queue_free()
	_drawn = drawn
	var area := _changed_area(segs)
	if world and world.phys:
		world.phys.update_ground(mask, area)
	tex.update(img)
	if world.atmo:
		world.atmo.set_trench_mask(tex)
		if world.atmo.light_probes:
			world.atmo.light_probes.trench_changed(tex, area)


static func edge_erosion(p: Vector3) -> float:
	return 0.07 * sin(p.x * 1.17 + sin(p.z * 0.83)) + 0.04 * sin(p.z * 4.1 + p.x * 2.3)


## (a worker's, Raster) One segment drawn into `m`, and the tiles it touches
## noted. Returns the first of them.
static func _raster_into(m: PackedByteArray, a: Vector3, b: Vector3, tiles: Dictionary) -> Vector2i:
	var r := HALF_W * 2.0 + 0.5
	var n := int(N)
	var x0 := clampi(floori((minf(a.x, b.x) - r + MapDims.HALF) * RES), 0, int(N) - 1)
	var x1 := clampi(ceili((maxf(a.x, b.x) + r + MapDims.HALF) * RES), 0, int(N) - 1)
	var z0 := clampi(floori((minf(a.z, b.z) - r + MapDims.HALF) * RES), 0, int(N) - 1)
	var z1 := clampi(ceili((maxf(a.z, b.z) + r + MapDims.HALF) * RES), 0, int(N) - 1)
	for z in range(z0, z1 + 1):
		var wz := (z + 0.5) / RES - MapDims.HALF
		for x in range(x0, x1 + 1):
			var wx := (x + 0.5) / RES - MapDims.HALF
			var d := sd_seg(a, b, Vector3(wx, 0, wz)) - edge_erosion(Vector3(wx, 0, wz))
			# soft edge so the filtered mask gives a clean rim
			var v := clampi(int(-d * RES * 0.5 * 255.0 + 127.5), 0, 255)
			var i := z * n + x
			if v > m[i]:
				m[i] = v
	for tz in range(z0 >> 4, (z1 >> 4) + 1):
		for tx in range(x0 >> 4, (x1 >> 4) + 1):
			tiles[Vector2i(tx, tz)] = true
	return Vector2i(x0 >> 4, z0 >> 4)


func _inside(x: int, z: int) -> bool:
	if x < 0 or z < 0 or x >= N or z >= N:
		return false
	return mask[z * N + x] > 127


func _val(x: int, z: int) -> float:
	if x < 0 or z < 0 or x >= N or z >= N:
		return 0.0
	return float(mask[z * N + x])


static func _cross(a: float, b: float) -> float:
	if absf(b - a) < 0.001:
		return 0.5
	return clampf((127.5 - a) / (b - a), 0.0, 1.0)


func _inside_w(p: Vector3) -> bool:
	return _inside(int(floor((p.x + MapDims.HALF) * RES)), int(floor((p.z + MapDims.HALF) * RES)))


## World position of mask corner (x, z): texel centres.
func _wp(x: float, z: float) -> Vector3:
	var p := Vector3((x + 0.5) / RES - MapDims.HALF, 0.0, (z + 0.5) / RES - MapDims.HALF)
	p.y = world.terrain.landform.height(p)
	return p


## Cache immutable section geometry while rebuilding; per-vertex queries must not
## rediscover connections or allocate segment arrays thousands of times.
func _prepare_depths() -> void:
	_depth_cache.clear()
	_depth_shapes.clear()
	_depth_cells.clear()
	for st in world.structures:
		if st.gone or st.skind != StructureKind.TRENCH or st.trench_depth() <= 0.0:
			continue
		if world.has_view and st.model != null:
			st.refresh_trench_furnishings()
		var ends := seg_of(st)
		var joins := [-1.0, -1.0]
		for i in 2:
			for other: Variant in world._trenches_at(ends[i]):
				if other != st and not other.gone and other.trench_depth() > 0.0 and inside(other, ends[i], -0.1):
					joins[i] = maxf(joins[i], other.trench_depth())
		var recess := recess_of(st)
		var bounds := Rect2(Vector2(ends[0].x, ends[0].z), Vector2.ZERO).expand(Vector2(ends[1].x, ends[1].z))
		for point: Variant in recess:
			bounds = bounds.expand(Vector2(point.x, point.z))
		_depth_shapes[st.eid] = {"a": ends[0], "b": ends[1], "recess": recess, "bounds": bounds.grow(HALF_W + 0.31), "depth": st.trench_depth(), "pos": st.position,
			"axis": Basis(Vector3.UP, st.yaw) * Vector3.RIGHT, "half": st.size.x * 0.5, "joins": joins}
	# (the world's trench squares as they stand now: the meshes are worked out
	# off the main thread while the battle goes on changing the world's own)
	for cell: Vector2i in world._trench_hash:
		var ids: Array[int] = []
		for st: Variant in world._trench_hash[cell]:
			if is_instance_valid(st) and _depth_shapes.has(st.eid):
				ids.append(st.eid)
		if not ids.is_empty():
			_depth_cells[cell] = ids


func _draw_depth(p: Vector3, margin: float) -> float:
	var key := Vector3(p.x, margin, p.z)
	if _depth_cache.has(key):
		return _depth_cache[key]
	var result := 0.0
	for eid: int in _depth_cells.get(Vector2i(floori(p.x / World.SCELL), floori(p.z / World.SCELL)), []):
		var shape: Dictionary = _depth_shapes[eid]
		if not (shape.bounds as Rect2).has_point(Vector2(p.x, p.z)):
			continue
		var distance := sd_seg(shape.a, shape.b, p)
		if not shape.recess.is_empty():
			distance = minf(distance, sd_seg(shape.recess[0], shape.recess[1], p))
		if distance >= -margin:
			continue
		var depth: float = shape.depth
		var along: float = Defs.flat(p - (shape.pos as Vector3)).dot(shape.axis)
		var half: float = shape.half
		if absf(along) > half - 0.6:
			var joined: float = shape.joins[0 if along < 0.0 else 1]
			if joined >= 0.0:
				depth = lerpf(joined, depth, clampf((half + 0.6 - absf(along)) / 1.2, 0.0, 1.0))
			else:
				depth *= clampf((half + 0.5 - absf(along)) / 1.1, 0.0, 1.0)
		result = maxf(result, depth)
	_depth_cache[key] = result
	return result


## A system's floor, walls, spoil and boards, out of sight until _show.
func _make(sys: System) -> void:
	_place(sys, _arrays_of(sys))


## The meshes' arrays worked out (from the mask, the ground and the sections
## as _prepare_depths noted them, nothing that changes meanwhile: so on a view
## thread as the battle goes, see _step), by material: floor, wall, berm,
## board (and the clods on the berm, by patch: TrenchClods).
func _arrays_of(sys: System) -> Dictionary:
	var out := {}
	var fst := SurfaceTool.new()
	fst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floors := 0
	var wst := SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nw := 0
	var contour := []
	for t in sys.tiles:
		var tx: int = t.x * TILE
		var tz: int = t.y * TILE
		for z in range(tz - 1, tz + TILE):
			for x in range(tx - 1, tx + TILE):
				var v0 := _val(x, z)
				var v1 := _val(x + 1, z)
				var v2 := _val(x + 1, z + 1)
				var v3 := _val(x, z + 1)
				var idx := int(v0 > 127.5) | (int(v1 > 127.5) << 1) | (int(v2 > 127.5) << 2) | (int(v3 > 127.5) << 3)
				if idx != 0:
					var floor_corners := [_wp(x, z), _wp(x + 1, z), _wp(x + 1, z + 1), _wp(x, z + 1)]
					fst.set_normal(Vector3.UP)
					for k: int in [0, 1, 2, 0, 2, 3]:
						var p: Vector3 = floor_corners[k]
						p.y -= _draw_depth(p, -0.3)
						fst.add_vertex(p)
					floors += 1
				if idx == 0 or idx == 15:
					continue
				# crossings interpolated on each edge: smooth contours, not a staircase
				var em := [_wp(x + _cross(v0, v1), z), _wp(x + 1, z + _cross(v1, v2)), _wp(x + _cross(v3, v2), z + 1), _wp(x, z + _cross(v0, v3))]
				var corners := [_wp(x, z), _wp(x + 1, z), _wp(x + 1, z + 1), _wp(x, z + 1)]
				var inside_c := Vector3.ZERO
				var ni := 0
				for k in 4:
					if (idx >> k) & 1:
						inside_c += corners[k]
						ni += 1
				inside_c /= maxf(1, ni)
				for e: Variant in _EDGES[idx]:
					var q0: Vector3 = em[e[0]]
					var q1: Vector3 = em[e[1]]
					if q0.distance_to(q1) < 0.0005:
						continue
					_wall(wst, q0, q1, inside_c)
					contour.append([q0, q1, inside_c])
					nw += 1
	var clods := {}
	_berms(bst, contour, clods)
	# Shared corners retain the same shape and normals without duplicate vertex storage.
	if floors > 0:
		fst.index()
	if nw > 0:
		wst.index()
		bst.index()
	if floors > 0:
		out.floor = fst.commit_to_arrays()
	if nw > 0:
		out.wall = wst.commit_to_arrays()
		out.berm = bst.commit_to_arrays()
		out.clods = clods
	# Short slats follow the slope instead of bridging between segment endpoints.
	var dst := SurfaceTool.new()
	dst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var board_count := 0
	for s: Variant in sys.segs:
		if s[2] < 1.0:
			continue
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var d := Defs.flat(b - a).normalized()
		var sd := d.cross(Vector3.UP) * 0.32
		var l := Defs.flat(b - a).length()
		for i in ceili(l / 0.32):
			var p := a + d * (i * 0.32)
			var wear := sin(p.x * 19.7 + p.z * 8.3)
			var width := sd * (0.94 + 0.1 * wear)
			p += sd * (wear * 0.08)
			var q := [p + width + d * wear * 0.025, p + d * 0.28 + width, p + d * (0.28 - wear * 0.025) - width, p - width]
			for j in 4:
				q[j].y = world.terrain.landform.height(q[j]) - _draw_depth(q[j], -0.1) + minf(0.15, _draw_depth(q[j], -0.1) * 0.125)
			var uv := [Vector2(i * 0.32, 0), Vector2(i * 0.32 + 0.28, 0), Vector2(i * 0.32 + 0.28, 1), Vector2(i * 0.32, 1)]
			dst.set_color(Color((wear + 1.0) * 0.5, 1, 1))
			_board(dst, q, uv, 0.045)
			board_count += 1
		# Bearers carry the slats above drainage mud, rather than leaving them suspended.
		for side: float in [-1.0, 1.0]:
			for i in ceili(l):
				var p: Vector3 = a + d * float(i) + sd.normalized() * side * 0.2
				var span := minf(1.0, l - float(i))
				var width := sd.normalized() * 0.035
				var q := [p + width, p + d * span + width, p + d * span - width, p - width]
				for j in 4:
					q[j].y = world.terrain.landform.height(q[j]) - _draw_depth(q[j], -0.1) + minf(0.105, _draw_depth(q[j], -0.1) * 0.0875)
				dst.set_color(Color(0.2, 1, 1))
				_board(dst, q, [Vector2(0.02, 0), Vector2(0.02, span), Vector2(0.29, span), Vector2(0.29, 0)], 0.09)
	if board_count > 0:
		dst.index()
		out.board = dst.commit_to_arrays()
	return out


## A system's meshes put up (hidden till _show), from _arrays_of.
func _place(sys: System, arrays: Dictionary) -> void:
	for part: String in ["floor", "wall", "berm", "board"]:
		if not arrays.has(part):
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays[part])
		var mat: Material = {"floor": floor_mat, "wall": wall_mat, "berm": berm_mat, "board": board_mat}[part]
		var mi := _mi(mat, mesh)
		if part == "floor":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sys.nodes.append(mi)
	for clods in TrenchClods.nodes(arrays.get("clods", {}), berm_mat):
		clods.visible = false
		add_child(clods)
		sys.nodes.append(clods)


func _board(dst: SurfaceTool, q: Array, uv: Array, thickness: float) -> void:
	dst.set_normal(Vector3.UP)
	for k: int in [0, 2, 1, 0, 3, 2]:
		dst.set_uv(uv[k])
		dst.add_vertex(q[k])
	for edge in 4:
		var next := (edge + 1) % 4
		var a: Vector3 = q[edge]
		var b: Vector3 = q[next]
		dst.set_normal((b - a).cross(Vector3.UP).normalized())
		for vertex: Variant in [[a, uv[edge]], [b, uv[next]], [b - Vector3.UP * thickness, uv[next]], [a, uv[edge]], [b - Vector3.UP * thickness, uv[next]], [a - Vector3.UP * thickness, uv[edge]]]:
			dst.set_uv(vertex[1])
			dst.add_vertex(vertex[0])


## A battered cut; shared rim directions keep the layered mesh closed around corners.
func _cut_inward(p: Vector3) -> Vector3:
	var x := roundi((p.x + MapDims.HALF) * RES - 0.5)
	var z := roundi((p.z + MapDims.HALF) * RES - 0.5)
	return Vector3(_val(x + 1, z) - _val(x - 1, z), 0, _val(x, z + 1) - _val(x, z - 1)).normalized()


## Loose clods break the level cut edge, sharing the same height with the spoil.
static func rim_height(p: Vector3, depth: float) -> float:
	var clods := 0.5 + 0.32 * sin(p.x * 2.7 + p.z * 1.9) + 0.18 * sin(p.z * 7.1 - p.x * 4.3)
	return 0.02 + 0.08 * clods * clampf(depth / 1.2, 0.0, 1.0)


static func cut_relief(p: Vector3, fraction: float) -> float:
	return sin(fraction * PI) * (0.045 + 0.035 * sin(p.x * 8.3 + p.z * 6.7 + fraction * 12.0))


static func cut_normal(p: Vector3, inward: Vector3, depth: float, fraction: float) -> Vector3:
	var phase := p.x * 8.3 + p.z * 6.7 + fraction * 12.0
	var wave := sin(fraction * PI)
	var across := Vector3(-inward.z, 0, inward.x)
	var along_slope := wave * 0.035 * cos(phase) * (across.x * 8.3 + across.z * 6.7)
	var down_slope := PI * cos(fraction * PI) * (0.045 + 0.035 * sin(phase)) + wave * 0.42 * cos(phase)
	return (inward - across * along_slope + Vector3.UP * down_slope / maxf(depth, 0.15)).normalized()


func _wall(wst: SurfaceTool, p0: Vector3, p1: Vector3, inside_c: Vector3) -> void:
	var n := _inward(p0, p1, inside_c)
	var a := p0
	var b := p1
	if (b - a).cross(Vector3.UP).dot(n) > 0.0:
		a = p1
		b = p0
	var da: float = _draw_depth(a, -0.3)
	var db: float = _draw_depth(b, -0.3)
	var na := _cut_inward(a)
	var nb := _cut_inward(b)
	var bl := a + Vector3(0, -da, 0)
	var br := b + Vector3(0, -db, 0)
	wst.set_color(Color(1, n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, minf(da, db) / 1.2))
	var ha := rim_height(a, da)
	var hb := rim_height(b, db)
	var left := a + Vector3.UP * ha
	var right := b + Vector3.UP * hb
	for row in 5:
		var t0 := row * 0.2
		var t1 := (row + 1) * 0.2
		var lower_left := a + Vector3(0, lerpf(ha, -da, t1), 0) + na * cut_relief(a, t1)
		var lower_right := b + Vector3(0, lerpf(hb, -db, t1), 0) + nb * cut_relief(b, t1)
		var normals := [cut_normal(a, na, da, t0), cut_normal(b, nb, db, t0), cut_normal(a, na, da, t1), cut_normal(b, nb, db, t1)]
		for v: Variant in [[left, Vector2(0, da * t0), normals[0]], [lower_right, Vector2(1, db * t1), normals[3]], [right, Vector2(1, db * t0), normals[1]],
				[left, Vector2(0, da * t0), normals[0]], [lower_left, Vector2(0, da * t1), normals[2]], [lower_right, Vector2(1, db * t1), normals[3]]]:
			wst.set_uv(v[1])
			wst.set_normal(v[2])
			wst.add_vertex(v[0])
		left = lower_left
		right = lower_right
	if minf(da, db) >= 1.0:
		# The standing surface stays level; boots wear a rounded, irregular edge into it.
		var sa := bl + Vector3.UP * 0.3
		var sb := br + Vector3.UP * 0.3
		var ea := na * (0.4 + 0.035 * sin(a.x * 3.7 + a.z * 2.1))
		var eb := nb * (0.4 + 0.035 * sin(b.x * 3.7 + b.z * 2.1))
		var ta := sa + ea - na * 0.045
		var tb := sb + eb - nb * 0.045
		var fa := sa + ea - Vector3.UP * 0.055
		var fb := sb + eb - Vector3.UP * 0.055
		wst.set_color(Color(0, 0.5, 0.5, minf(da, db) / 1.2))
		wst.set_normal(Vector3.UP)
		for p: Variant in [sa, tb, sb, sa, ta, tb]:
			wst.set_uv(Vector2(p.x + p.z, minf(da, db) - 0.3))
			wst.add_vertex(p)
		for strip: Variant in [[ta, tb, fa, fb, (n + Vector3.UP).normalized()], [fa, fb, bl + ea, br + eb, n]]:
			wst.set_normal(strip[4])
			wst.set_color(Color(0, n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, minf(da, db) / 1.2))
			for p: Variant in [strip[0], strip[2], strip[3], strip[0], strip[3], strip[1]]:
				wst.set_uv(Vector2(p.x + p.z, (a.y + b.y) * 0.5 - p.y))
				wst.add_vertex(p)



static func _inward(p0: Vector3, p1: Vector3, inside_c: Vector3) -> Vector3:
	var d := p1 - p0
	var n := Vector3(-d.z, 0, d.x).normalized()
	if n.dot(inside_c - (p0 + p1) * 0.5) < 0.0:
		n = -n
	return n


static func _key(p: Vector3) -> Vector2i:
	return Vector2i(int(round(p.x * 200.0)), int(round(p.z * 200.0)))


## The spoil heaped outside the lips: contour pieces are chained into outlines
## so the heap is one continuous strip (smooth normals, no gaps at bends), and
## it stops short of any neighbouring trench.
func _berms(bst: SurfaceTool, contour: Array, clods: Dictionary) -> void:
	var at := {}  # endpoint key -> [segment indices]
	for i in contour.size():
		for k in 2:
			var key := _key(contour[i][k])
			if not at.has(key):
				at[key] = []
			at[key].append(i)
	var used := PackedByteArray()
	used.resize(contour.size())
	for start in contour.size():
		if used[start]:
			continue
		used[start] = 1
		var pts: Array = [contour[start][0], contour[start][1]]
		var ins: Array = [_inward(contour[start][0], contour[start][1], contour[start][2])]
		for dirn in 2:
			while true:
				var end: Vector3 = pts.back() if dirn == 0 else pts.front()
				var nxt := -1
				for j: Variant in at.get(_key(end), []):
					if not used[j]:
						nxt = j
						break
				if nxt < 0:
					break
				used[nxt] = 1
				var c: Array = contour[nxt]
				var other: Vector3 = c[1] if _key(c[0]) == _key(end) else c[0]
				var n := _inward(c[0], c[1], c[2])
				if dirn == 0:
					pts.append(other)
					ins.append(n)
				else:
					pts.push_front(other)
					ins.push_front(n)
		_berm_strip(bst, pts, ins, clods)


func _berm_strip(bst: SurfaceTool, pts: Array, ins: Array, clods: Dictionary) -> void:
	var m := pts.size()
	if m < 2:
		return
	var closed := _key(pts[0]) == _key(pts[m - 1])
	var rings: Array[Array] = [[], [], [], [], [], []]  # from the lip over the crest to the toe
	var heights: Array[Array] = [[], [], [], [], [], []]  # how thick the earth lies there
	for i in m:
		var a: Vector3 = ins[clampi(i - 1, 0, ins.size() - 1)]
		var b: Vector3 = ins[clampi(i, 0, ins.size() - 1)]
		if closed and (i == 0 or i == m - 1):
			a = ins[ins.size() - 1]
			b = ins[0]
		var o: Vector3 = -(a + b).normalized() if (a + b).length() > 0.01 else -b
		var p: Vector3 = pts[i]
		var reach := 1.55
		for k: float in [0.6, 1.0, 1.55]:
			if _inside_w(p + o * k):
				reach = maxf(0.0, k - 0.45)
				break
		var depth: float = _draw_depth(p, -0.3)
		var variation := _spoil_variation(p)
		reach *= (0.4 + 0.6 * depth / 1.2) * variation
		var h := _spoil_crest(p, reach) * depth / 1.2
		var lip := p + Vector3.UP * rim_height(p, depth)
		var crest := p + o * minf(0.65, reach * (0.36 + 0.12 * variation)) + Vector3(0, maxf(0.1 * depth / 1.2, h), 0)
		var toe := p + o * reach
		toe.y = world.terrain.landform.height(toe) - 0.025
		var section: Array[Vector3] = [lip]
		var thick: Array[float] = [lip.y - p.y]
		for knee: Vector2 in SPOIL_INNER:
			var at := lip.lerp(crest, knee.x)
			at.y = lerpf(lip.y, crest.y, knee.y)
			section.append(at)
			thick.append(lerpf(lip.y, crest.y, knee.y) - p.y)
		section.append(crest)
		thick.append(crest.y - p.y)
		for knee: Vector2 in SPOIL_OUTER:
			var at := crest.lerp(toe, knee.x)
			at.y = lerpf(toe.y, crest.y, knee.y)
			section.append(at)
			thick.append((crest.y - p.y) * knee.y)
		section.append(toe)
		thick.append(0.0)
		for r in rings.size():
			rings[r].append(section[r])
			heights[r].append(thick[r])
	TrenchClods.strew(clods, rings, SPOIL_ACROSS)
	var normals: Array[Array] = [[], [], [], [], [], []]
	for r in rings.size():
		var before: Array = rings[maxi(0, r - 1)]
		var after: Array = rings[mini(rings.size() - 1, r + 1)]
		for i in m:
			normals[r].append(_berm_normal(rings[r], i, after[i] - before[i], closed))
	for i in m - 1:
		var inward: Vector3 = ins[clampi(i, 0, ins.size() - 1)]
		var a := i
		var b := i + 1
		if ((pts[b] as Vector3) - (pts[a] as Vector3)).cross(Vector3.UP).dot(inward) > 0.0:
			a = i + 1
			b = i
		for r in rings.size() - 1:
			for corner: Vector2i in [Vector2i(r, a), Vector2i(r, b), Vector2i(r + 1, b), Vector2i(r, a), Vector2i(r + 1, b), Vector2i(r + 1, a)]:
				bst.set_normal(normals[corner.x][corner.y])
				bst.set_uv(Vector2(SPOIL_ACROSS[corner.x], heights[corner.x][corner.y] as float))
				bst.add_vertex(rings[corner.x][corner.y])


## How wide the spoil lies at a point of the cut's edge, against its full reach.
static func _spoil_variation(edge: Vector3) -> float:
	return 0.76 + 0.24 * sin(edge.x * 1.3 + sin(edge.z * 0.9))


## How high its crest stands there, beside a trench dug to its full depth.
static func _spoil_crest(edge: Vector3, reach: float) -> float:
	return (0.31 + 0.12 * sin(edge.x * 1.7 + edge.z * 0.71) + 0.03 * sin(edge.z * 5.3)) * clampf(reach / 1.2, 0.0, 1.0)


## The height of the spoil over the ground `out` metres back from the cut's
## edge at `edge`, along a finished trench with nothing dug beside it: what
## lies on the bank lies on this.
static func spoil_height(edge: Vector3, out: float) -> float:
	var variation := _spoil_variation(edge)
	var reach := 1.55 * variation
	var crest := minf(0.65, reach * (0.36 + 0.12 * variation))
	var top := maxf(0.1, _spoil_crest(edge, reach))
	if out < crest:
		return lerpf(rim_height(edge, 1.2), top, _through(SPOIL_INNER, clampf(out / crest, 0.0, 1.0)))
	return top * _through(SPOIL_OUTER, clampf((out - crest) / (reach - crest), 0.0, 1.0), 1.0, 0.0)


## The height `t` of the way along a slope that runs straight from `from` to
## each of `knees` in turn and on to `to`.
static func _through(knees: Array[Vector2], t: float, from := 0.0, to := 1.0) -> float:
	var last := Vector2(0.0, from)
	for knee: Vector2 in knees:
		if t < knee.x:
			return lerpf(last.y, knee.y, (t - last.x) / (knee.x - last.x))
		last = knee
	return lerpf(last.y, to, (t - last.x) / (1.0 - last.x))


## Light follows the actual mound and hillside, with one smooth crest at each join.
static func _berm_normal(ring: Array, i: int, across: Vector3, closed: bool) -> Vector3:
	var previous := maxi(0, i - 1)
	var next := mini(ring.size() - 1, i + 1)
	if closed and (i == 0 or i == ring.size() - 1):
		previous = ring.size() - 2
		next = 1
	var along: Vector3 = ring[next] - ring[previous]
	var normal := along.cross(across).normalized()
	if normal.length_squared() < 0.5:
		return Vector3.UP
	return normal if normal.y >= 0.0 else -normal


## Marching squares: which edge pairs to join per corner case (corners 0..3 =
## (x,z) (x+1,z) (x+1,z+1) (x,z+1); edges 0..3 = bottom, right, top, left).
const _EDGES := [
	[], [[3, 0]], [[0, 1]], [[3, 1]],
	[[1, 2]], [[3, 0], [1, 2]], [[0, 2]], [[3, 2]],
	[[2, 3]], [[2, 0]], [[0, 1], [2, 3]], [[2, 1]],
	[[1, 3]], [[1, 0]], [[0, 3]], [],
]


const WALL_SHADER := """
shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/game/structures/trench_earth.gdshaderinc"
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 cut_normal;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; cut_normal = vec3(COLOR.g * 2.0 - 1.0, 0.0, COLOR.b * 2.0 - 1.0); }
void fragment() {
	vec2 cut_uv = dot(cut_normal, cut_normal) < 0.1 ? wpos.xz : (abs(cut_normal.x) > abs(cut_normal.z) ? wpos.zy : wpos.xy);
	float depth = UV.y;
	float patches = earth_noise(wpos.xz * 0.42);
	float wet = clamp(smoothstep(0.6, 1.2, depth) * (0.12 + patches * 0.25) + rain_wet * 0.45, 0.0, 1.0);
	vec3 soil; vec4 grain;
	earth_material(cut_uv / 1.3, wpos, depth, wet, soil, grain);
	float root_path = sin(cut_uv.x * 42.0 + sin(depth * 14.0 + patches * 6.0) * 1.7);
	float roots = smoothstep(0.985, 0.998, root_path) * smoothstep(0.48, 0.7, patches) * (1.0 - smoothstep(0.05, 0.25 + patches * 0.15, depth));
	soil = mix(soil, soil * 0.3, roots * 0.65);
	vec3 face = NORMAL;
	if (black_earth > 0.0) {
		// Loose spoil has run over the lip and down the face in tongues, so no line
		// parts the bank from the cut; below it the spade's strokes show.
		float run = earth_noise(vec2(cut_uv.x * 2.3, depth * 0.8)) * 0.6 + earth_noise(vec2(cut_uv.x * 8.0, depth * 2.5)) * 0.4;
		float spill = black_earth * (1.0 - smoothstep(0.02, 0.2, depth - (run - 0.3) * 0.9));
		float crumb = earth_noise(cut_uv * 13.0) * 0.5 + earth_noise(cut_uv * 5.5) * 0.5;
		float light = max(dot(soil, vec3(0.2126, 0.7152, 0.0722)), 0.001);
		soil = mix(soil, vec3(0.07, 0.046, 0.026) * clamp(light / 0.05, 0.6, 1.5) * (0.55 + 0.9 * crumb), spill * 0.85);
		float stroke = earth_noise(vec2(cut_uv.x * 6.5, depth * 1.1 + 3.7));
		soil *= mix(1.0, 0.68 + 0.64 * stroke, black_earth * (1.0 - spill * 0.6));
		// (the lip itself worn round: it takes the sky's light as the bank does)
		float lip = black_earth * (1.0 - smoothstep(0.0, 0.16 + 0.12 * run, depth));
		face = normalize(mix(face, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, lip * 0.75));
	}
	ALBEDO = earth_output(soil);
	ROUGHNESS = mix(clamp(grain.a, 0.72, 0.98), 0.59, wet);
	NORMAL = earth_detail_normal(face, VERTEX, cut_uv / 1.3, grain.xy, mix(0.7, 1.1, black_earth));
	AO = mix(0.7, 1.0, grain.b) * mix(1.0, 0.76, depth);
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""

static var BERM_SHADER: String = preload("res://scripts/shaders/trench_net/berm_shader.gdshaderinc").code

const FLOOR_SHADER := """
shader_type spatial;
#include "res://scripts/game/structures/trench_earth.gdshaderinc"
// CLOUD_SHADOW
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float drainage = earth_noise(wpos.xz * 0.58 + vec2(4.2, 0.7));
	float grain = earth_noise(wpos.xz * 7.0);
	float puddle = smoothstep(0.7 - rain_wet * 0.16, 0.79 - rain_wet * 0.16, drainage + (grain - 0.5) * 0.08);
	float wet = clamp(0.28 + drainage * 0.45 + rain_wet * 0.3, 0.0, 1.0);
	vec3 soil; vec4 surface;
	earth_material(wpos.xz / 1.3, wpos, 0.85, wet, soil, surface);
	vec3 litter = earth_color(wpos.xz * 0.8, 4.0) * vec3(0.38,0.34,0.29);
	float debris = smoothstep(0.66, 0.81, earth_noise(wpos.xz * 1.35));
	vec3 col = mix(soil, litter, debris * 0.25);
	col = mix(col, vec3(0.018,0.015,0.01), puddle * 0.76);
	ALBEDO = earth_output(col);
	ROUGHNESS = mix(mix(clamp(surface.a, 0.72, 0.98), 0.59, wet), 0.19, puddle);
	SPECULAR = mix(0.22, 0.48, puddle);
	NORMAL = earth_detail_normal(NORMAL, VERTEX, wpos.xz, surface.xy, mix(0.6, 0.03, puddle));
	AO = mix(surface.b, 1.0, puddle);
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""

const BOARD_SHADER := """
shader_type spatial;
#include "res://scripts/game/structures/trench_earth.gdshaderinc"
uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_surface : filter_linear_mipmap_anisotropic, repeat_enable;
// CLOUD_SHADOW
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float age = COLOR.r;
	// Sample one plank across each slat, with the photographed grain along its length.
	vec2 wood_uv = vec2(fract(UV.x / 0.32) * 0.08 + 0.01 + floor(age * 9.0) * 0.11, UV.y * 0.34 + age * 0.4);
	vec3 col = texture(wood_color, wood_uv).rgb;
	if (OUTPUT_IS_SRGB) col = mix(col / 12.92, pow((col + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), col));
	vec4 surface = texture(wood_surface, wood_uv);
	float wet = clamp(0.1 + rain_wet * 0.7, 0.0, 1.0);
	col *= (0.65 + age * 0.45) * (1.0 - wet * 0.4);
	ALBEDO = earth_output(col);
	ROUGHNESS = mix(max(surface.a, 0.78), 0.57, wet);
	NORMAL = earth_detail_normal(NORMAL, VERTEX, wood_uv, surface.xy, 0.4);
	AO = 1.0;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""
