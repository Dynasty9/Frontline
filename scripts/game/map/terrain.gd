class_name TerrainMap
extends RefCounted
## What the ground itself does for you, cell by cell (1 m, over the whole map):
## roads (fast, exposed), mud (slow, exposed), woods (concealment, light
## cover), craters (dug-in light cover, slow for vehicles), rubble, and the rip
## rap armouring the banks (RipRap: rough going, light cover). On top
## of that, a cover map: every cell next to something solid knows how good the
## cover is (heavy / light) and which way it protects. Built on every peer from
## the same data (map seed, roads, structures, explosions) and patched as
## things are built, destroyed or blown into craters.

static var N := 1024
static var H := 512.0

# (RIPRAP, FORD and BOG are never a cell's base kind, which stays what it was
# under the stones or the peat: kind_at reads them from their own layers, like
# trenches and craters)
enum {GROUND, ROAD, WOODS, MUD, CRATER, RUBBLE, TRENCH, WATER, SHALLOW, RIPRAP, FORD, BOG}
const KIND_NAMES := ["Open ground", "Road", "Woods", "Mud", "Crater", "Rubble", "Trench", "Deep water", "Shallows", "Rip rap", "Stone ford", "Bog"]
## A bog layer value from which the peat is soft going (WaterMap.paint_bogs:
## below it, the firm, soggy fringe the view draws round a bog).
const BOG_SOFT := 96

# cover levels as stored (+1 so they fit a byte): 0 exposed, 1 none, 2 light, 3 heavy
const EXPOSED := -1
const NONE := 0
const LIGHT := 1
const HEAVY := 2
const OMNI := 8  # direction index meaning "protects from every side"

const HEAVY_KINDS := ["tall_wall", "house_wall", "concrete_wall", "sandbags", "hesco", "barricade", "mg_nest", "hmg_nest", "mortar_pit",
	"at_post", "bunker", "wreck", "fob", "barracks", "factory", "research", "depot", "medic_tent"]

var world: Variant
var base := PackedByteArray()  # GROUND / ROAD / MUD / WOODS
var crater := PackedByteArray()  # >0 inside a crater
var rubble := PackedByteArray()
var woods := PackedByteArray()  # number of trees within reach
var cov := PackedByteArray()  # cover level + 1
var cdir := PackedByteArray()  # direction the cover faces (0..7) or OMNI
var solid := PackedByteArray()  # inside a wall or building (nowhere to stand)
var trench := PackedByteArray()  # inside a dug trench
var netted := PackedByteArray()  # under a camouflage net
var riprap := PackedByteArray()  # stone armouring a bank (RipRap.paint, from the water's shapes on every peer)
var ford := PackedByteArray()  # >0 a ford's bed paved with stone by engineers (StoneFord.mark, every peer)
var bog := PackedByteArray()  # how deep into a fen's bog (WaterMap.paint_bogs, every peer): BOG_SOFT and up is bog
var biome_img: Image
var _dirs: Array[Vector2] = []
var version := 0  # bumps whenever cover / kinds change (UI caches)
## Ground height (m) at 4 samples per metre: shell holes and their thrown-up
## rims. The same craters are stamped on the server and every client, so the
## men lie in the same holes everywhere. Clients draw it (the ground mesh is
## displaced by it) and the physics ground follows it.
const DRES := 2  # 50 cm, like the ground mesh (a 512 m map at 25 cm would be 16 MB per upload)
static var DN := 1024 * DRES
var dh := PackedFloat32Array()
var high: HighGround = null  # (null: no line has asked yet, see high_ground)
var deform_dirty: Array[Rect2i] = []  # keep distant blasts separate instead of dirtying the ground between them
var deform_img: Image  # (view only) the same heights as a texture
var landform: Landform
var slopes := PackedFloat32Array()
var vehicle_slopes := PackedFloat32Array()
var landform_progress := 0.0
## Moved on by whatever can change how high the ground is under a man who stays
## where he is in a battle: a shell hole, a bridge's deck laid or fallen
## (refresh_cells, as WaterMap.set_deck ends), trench works put down. While it
## stands, the height a soldier found under him still holds (Soldier._ground).
var heights_rev := 0


func _init(w: Variant) -> void:
	world = w
	landform = Landform.new(N)
	for a: Variant in [base, crater, rubble, woods, cdir, solid, trench, netted, riprap, ford, bog]:
		a.resize(N * N)
	cov.resize(N * N)
	cov.fill(1)
	_dirty.resize(N * N)
	_dirty.fill(0)
	cdir.fill(255)
	for i in 8:
		var ang := TAU * i / 8.0
		_dirs.append(Vector2(cos(ang), sin(ang)))
	dh.resize(DN * DN)
	if w.has_view:
		# Half floats terrace elevated slopes; keep the same precision as ground contact.
		deform_img = Image.create(DN, DN, false, Image.FORMAT_RGF)  # surface height and undisturbed geology
	_make_biome()


## `crags`: bare rock may take its metre-scale relief (skirmish maps only).
func install_landform(samples: PackedFloat32Array, crags := true) -> void:
	landform_progress = 0.0
	landform.heights = samples
	landform.drainage.clear()
	landform.peak = 0.0
	for h in samples:
		landform.peak = maxf(landform.peak, h)
	heights_rev += 1
	high = null
	if samples.is_empty():
		landform_progress = 1.0
		return
	landform.prepare_crags(crags and String(world.settings.get("mission", "")) == "")
	if native_landform():
		_install_native()
		return
	var job := LandformRows.new(self)
	_bands(job, "slope_band", job.bands(N))
	slopes = job.slopes
	landform_progress = 0.2
	# Only the host routes vehicles; clients still need heights and slopes for the view.
	if world.srv:
		# A conservative eight-metre envelope stays safe when a hull turns across a slope.
		_bands(job, "across_band", job.bands(N))
		_bands(job, "down_band", job.bands(N))
		vehicle_slopes = job.vehicle
		_every_cell_changed()
	job.image = deform_img != null
	if job.image:
		job.pixels.resize(DN * DN * 2)
		job.pixels[0] = 0.0
	_bands(job, "deform_band", job.bands(DN))
	dh = job.dh_out
	if deform_img:
		deform_img.set_data(DN, DN, false, Image.FORMAT_RGF, job.pixels.to_byte_array())
		deform_dirty.append(Rect2i(0, 0, DN, DN))
	landform_progress = 1.0
	version += 1


## (the host) Every cell's slope is new: every cell to _nav_refresh, written
## out (four million calls on a big map).
func _every_cell_changed() -> void:
	if _nav_hold:
		for i in N * N:
			if _nav_held[i] == 0:
				_nav_held[i] = 1
				_nav_list.append(i)
	elif world.nav:
		for i in N * N:
			world.nav.terrain_changed(i)


## Whether install_landform runs its passes in the native extension: when it's
## loaded, and only on the main thread (its bindings belong to that thread; a
## client laying its ground out on a worker does them first, see
## ClientLoad._lay_ground).
static func native_landform() -> bool:
	return ClassDB.class_exists("LandformRowsNative") and not OS.has_environment("FL_GD_LANDFORM") and OS.get_thread_caller_id() == OS.get_main_thread_id()


## install_landform's passes in the native extension (LandformRowsNative, on
## Windows and Linux): the same sums to the bit, threaded in there, and on a
## client too, whose ground is laid out on a single worker. A 1 km map's
## million slopes and four million heights took seconds of every load.
func _install_native() -> void:
	var rows: RefCounted = ClassDB.instantiate("LandformRowsNative")
	var lf := landform
	slopes = rows.call("slopes", lf.heights, lf.n, lf.half, Landform.STEP, N, H)
	landform_progress = 0.2
	if world.srv:
		vehicle_slopes = rows.call("envelope", slopes, N)
		_every_cell_changed()
	var out: Array = rows.call("deform", lf.heights, lf.rocky, Landform._crags, lf.n, lf.half, Landform.STEP,
		Landform.CRAG_CELLS, Landform.CRAG_METRES, DN, float(DRES), H, dh, deform_img != null)
	dh = out[0]
	if deform_img:
		var pixels: PackedFloat32Array = out[1]
		deform_img.set_data(DN, DN, false, Image.FORMAT_RGF, pixels.to_byte_array())
		deform_dirty.append(Rect2i(0, 0, DN, DN))
	landform_progress = 1.0
	version += 1


## Bands of a job's rows: shared out over the worker threads from the main
## thread, in turn on any other (a client lays its ground out on a worker).
func _bands(job: LandformRows, method: String, count: int) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id() and not OS.has_feature("nothreads"):
		var task := WorkerThreadPool.add_group_task(Callable(job, method), count, -1, true, "Landform")
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		for b in count:
			job.call(method, b)


## The landform's samples, a band of rows at a time: the slope of every cell
## (Landform.slope), the vehicles' eight-metre envelope of it, and the ground's
## height at every half metre (Landform.height) added to the deformation. A
## million slopes and four million heights, a method call each, were five
## seconds of laying out a map, and of joining one. The sums are Landform's,
## written out (the same float32 roundings, so the same ground to the bit);
## typed throughout and without whole-number division, for the worker threads
## (see AGENTS.md). Each band writes only its own rows of arrays of its own.
class LandformRows:
	const BAND := 16
	var n: int
	var half: float
	var heights: PackedFloat32Array
	var rocky: PackedFloat32Array
	var crags: PackedFloat32Array
	var side: int
	var off: float
	var dside: int
	var dres: float
	var dh_in: PackedFloat32Array
	var slopes := PackedFloat32Array()
	var across := PackedFloat32Array()
	var vehicle := PackedFloat32Array()
	var dh_out := PackedFloat32Array()
	var image := false
	var pixels := PackedFloat32Array()  # the deform image's: the height and the geology, by turns

	func _init(t: TerrainMap) -> void:
		n = t.landform.n
		half = t.landform.half
		heights = t.landform.heights
		rocky = t.landform.rocky
		crags = Landform._crags
		side = TerrainMap.N
		off = TerrainMap.H
		dside = TerrainMap.DN
		dres = float(TerrainMap.DRES)
		dh_in = t.dh
		for a: PackedFloat32Array in [slopes, across, vehicle]:
			a.resize(side * side)
			a[0] = 0.0  # (its own buffer before the workers write to it)
		dh_out.resize(dside * dside)
		dh_out[0] = 0.0

	func bands(rows: int) -> int:
		return (rows + BAND - 1) >> 4

	## Landform.slope: Landform.smooth_height two metres either side, across and
	## down (written out four times: a method call a sample doesn't share out
	## over the threads).
	func slope_band(b: int) -> void:
		var top := n - 1.0
		var last := n - 2
		for z in range(b * BAND, mini(side, (b + 1) * BAND)):
			var pz := z + 0.5 - off
			for x in side:
				var px := x + 0.5 - off
				var fx := clampf((px + 2.0 + half) / Landform.STEP, 0.0, top)
				var fz := clampf((pz + half) / Landform.STEP, 0.0, top)
				var cx := mini(int(fx), last)
				var cz := mini(int(fz), last)
				var i := cz * n + cx
				var east := lerpf(lerpf(heights[i], heights[i + 1], fx - cx), lerpf(heights[i + n], heights[i + n + 1], fx - cx), fz - cz)
				fx = clampf((px - 2.0 + half) / Landform.STEP, 0.0, top)
				cx = mini(int(fx), last)
				i = cz * n + cx
				var west := lerpf(lerpf(heights[i], heights[i + 1], fx - cx), lerpf(heights[i + n], heights[i + n + 1], fx - cx), fz - cz)
				fx = clampf((px + half) / Landform.STEP, 0.0, top)
				fz = clampf((pz + 2.0 + half) / Landform.STEP, 0.0, top)
				cx = mini(int(fx), last)
				cz = mini(int(fz), last)
				i = cz * n + cx
				var south := lerpf(lerpf(heights[i], heights[i + 1], fx - cx), lerpf(heights[i + n], heights[i + n + 1], fx - cx), fz - cz)
				fz = clampf((pz - 2.0 + half) / Landform.STEP, 0.0, top)
				cz = mini(int(fz), last)
				i = cz * n + cx
				var north := lerpf(lerpf(heights[i], heights[i + 1], fx - cx), lerpf(heights[i + n], heights[i + n + 1], fx - cx), fz - cz)
				slopes[z * side + x] = Vector2(east - west, south - north).length() * 0.25

	func across_band(b: int) -> void:
		for z in range(b * BAND, mini(side, (b + 1) * BAND)):
			var row := z * side
			for x in side:
				var steep := 0.0
				for xx in range(maxi(0, x - 4), mini(side, x + 5)):
					steep = maxf(steep, slopes[row + xx])
				across[row + x] = steep

	func down_band(b: int) -> void:
		for z in range(b * BAND, mini(side, (b + 1) * BAND)):
			for x in side:
				var steep := 0.0
				for zz in range(maxi(0, z - 4), mini(side, z + 5)):
					steep = maxf(steep, across[zz * side + x])
				vehicle[z * side + x] = steep

	func deform_band(b: int) -> void:
		var empty := heights.is_empty()
		var rocks := not rocky.is_empty()
		var mask := Landform.CRAG_CELLS - 1
		for z in range(b * BAND, mini(dside, (b + 1) * BAND)):
			var pz := (z + 0.5) / dres - off
			for x in dside:
				var px := (x + 0.5) / dres - off
				# (Landform.height)
				var h := 0.0
				if not empty:
					var fx := clampf((px + half) / Landform.STEP, 0.0, n - 1.0)
					var fz := clampf((pz + half) / Landform.STEP, 0.0, n - 1.0)
					var cx := mini(int(fx), n - 2)
					var cz := mini(int(fz), n - 2)
					var i := cz * n + cx
					var tx := fx - cx
					var tz := fz - cz
					h = lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + n], heights[i + n + 1], tx), tz)
					if rocks:
						var r := lerpf(lerpf(rocky[i], rocky[i + 1], tx), lerpf(rocky[i + n], rocky[i + n + 1], tx), tz)
						if r > 0.0:
							# (Landform._crag_at)
							var u := px * 2.0
							var v := pz * 2.0
							var x0 := floori(u)
							var z0 := floori(v)
							var ux := u - x0
							var vz := v - z0
							var xa := x0 & mask
							var xb := (x0 + 1) & mask
							var za := (z0 & mask) * Landform.CRAG_CELLS
							var zb := ((z0 + 1) & mask) * Landform.CRAG_CELLS
							h = h + r * Landform.CRAG_METRES * lerpf(lerpf(crags[za + xa], crags[za + xb], ux), lerpf(crags[zb + xa], crags[zb + xb], ux), vz)
				var d := z * dside + x
				dh_out[d] = dh_in[d] + h
				if image:
					pixels[d + d] = dh_out[d]
					pixels[d + d + 1] = h


func slope_at(p: Vector3) -> float:
	return slopes[idx_of(p)] if not slopes.is_empty() else 0.0


## Server sight and ballistics use the same ground even without a renderer.
## Where the line goes into the ground, as a ray's answer, else {}. The line is
## walked a metre at a time, and on hilly ground every look and every round asks
## it, so natively (HighGround.line_hits; it asks World.ground_y in a trench).
func ray_ground(a: Vector3, b: Vector3) -> Dictionary:
	if landform.heights.is_empty() or minf(a.y, b.y) > landform.peak + 0.6:
		return {}
	var ground := high if high else high_ground()
	var hit := ground.line_hits(a, b, dh, DN, DRES, trench, N, H, world)
	if hit.is_empty():
		return {}
	return {"position": hit[0], "normal": hit[1], "collider": null, "shape": -1}


## How high the ground gets in each 8 m square, for lines passing over it.
## Made for the first line asked, on the main thread: a client lays its ground
## out on a worker, where nothing native can be made. Whatever raises the
## ground or digs a trench must say so (HighGround.forget).
func high_ground() -> HighGround:
	if high == null:
		high = HighGround.new()
	return high


## The last seed's biome and the mud it lays (a test loads battle after battle,
## mostly on one seed): the noise takes a good part of a second to make, and
## it comes out the same every time for the same seed. Nothing writes to the
## image; the mud is copied in and out.
static var _biome_seed := -1
static var _biome_dry := false  # (made for a desert: no mud)
static var _biome_last: Image = null
static var _mud_last := PackedByteArray()


## Same noise the ground shader paints with, so mud is where the mud looks like it is.
func _make_biome() -> void:
	var s := int(world.settings.get("seed", 1)) % 100000
	var dry := Biomes.dry(Biomes.of(world.settings))
	# (the same seed on another size of map is other ground)
	if not (s == _biome_seed and dry == _biome_dry and _biome_last != null and _mud_last.size() == base.size()):
		var made := _biome_for(s, N, MapDims.BIOME, dry)
		_biome_seed = s
		_biome_dry = dry
		_biome_last = made.image
		_mud_last = made.mud
	biome_img = _biome_last
	base = _mud_last.duplicate()


## The biome noise of a seed on a map `n` cells across, and the mud it lays:
## the same every time for the same seed. Static and on its own values, so it
## can be made on a worker (biome_later).
class Biome:
	var image: Image
	var mud := PackedByteArray()


## (`dry`: a desert, where no mud lies)
static func _biome_for(s: int, n: int, size: int, dry := false) -> Biome:
	var made := Biome.new()
	var noise := FastNoiseLite.new()
	noise.seed = s
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 4
	made.image = noise.get_seamless_image(size, size, false, false, 0.1, true)
	made.mud.resize(n * n)
	if dry:
		return made
	var bo := (size >> 1) - (n >> 1)
	if made.image.get_format() == Image.FORMAT_L8:
		# (the noise's bytes read as they lie, a row at a time, not a million
		# pixels asked for one by one: a grey above 0.725 is a byte of 185 or more)
		var grey := made.image.get_data()
		var across := made.image.get_width()
		for z in n:
			var row := (z + bo) * across + bo
			var at := z * n
			for x in n:
				if grey[row + x] >= 185:
					made.mud[at + x] = MUD
	else:
		for z in n:
			for x in n:
				if made.image.get_pixel(x + bo, z + bo).r > 0.725:
					made.mud[z * n + x] = MUD
	return made


static var _biome_job := -1
static var _biome_made: Array[Biome] = [null]  # (the worker's slot)
static var _biome_job_seed := -1
static var _biome_job_dry := false


## (main.gd, as a battle's loading screen comes up) Starts making the
## battle's biome noise on a worker: most of a second of the frame that sets
## the world up, otherwise, the loading screen frozen for it. True while it's
## being made; call it each frame until false, and _make_biome finds it made.
## (The map's size as World._ready takes it; a battle on an arena or a
## mission's own map makes its own as before.)
static func biome_later(settings: Dictionary) -> bool:
	if _biome_job >= 0:
		if not WorkerThreadPool.is_task_completed(_biome_job):
			return true
		WorkerThreadPool.wait_for_task_completion(_biome_job)
		_biome_job = -1
		var made := _biome_made[0]
		_biome_made[0] = null
		if made != null:
			_biome_seed = _biome_job_seed
			_biome_dry = _biome_job_dry
			_biome_last = made.image
			_mud_last = made.mud
		return false
	if OS.has_feature("nothreads") or String(settings.get("mission", "")) != "" or String(settings.get("scenario", "")) != "":
		return false
	var n := int(settings.get("map_size", 1024))
	if not n in MapDims.SIZES:
		return false
	var s := int(settings.get("seed", 1)) % 100000
	var dry := Biomes.dry(Biomes.of(settings))
	if s == _biome_seed and dry == _biome_dry and _biome_last != null and _mud_last.size() == n * n:
		return false
	_biome_job_seed = s
	_biome_job_dry = dry
	var slot := _biome_made
	slot[0] = null
	_biome_job = WorkerThreadPool.add_task(func() -> void: slot[0] = TerrainMap._biome_for(s, n, n, dry), false, "The battle's biome noise")
	return true


func idx_of(p: Vector3) -> int:
	return clampi(floori(p.z + H), 0, N - 1) * N + clampi(floori(p.x + H), 0, N - 1)


func center(idx: int) -> Vector3:
	return Vector3(idx % N - H + 0.5, 0.0, idx / N - H + 0.5)


# --- queries -------------------------------------------------------------------------

func kind_at(p: Vector3) -> int:
	var i := idx_of(p)
	if ford[i] > 0:
		return FORD
	if base[i] >= WATER:
		return base[i]
	if trench[i] > 0:
		return TRENCH
	if crater[i] > 0:
		return CRATER
	if rubble[i] > 0:
		return RUBBLE
	if riprap[i] > 0 and base[i] != ROAD:
		return RIPRAP
	if bog[i] >= BOG_SOFT and base[i] != ROAD:
		return BOG
	if woods[i] > 0 and base[i] != ROAD:
		return WOODS
	return base[i]


## Cover level at a spot, ignoring direction.
func cover_at(p: Vector3) -> int:
	return cov[idx_of(p)] - 1


## Cover level at `p` against a threat at `from` (directional cover only counts
## when the threat is on the far side of it).
func cover_vs(p: Vector3, from: Vector3) -> int:
	var i := idx_of(p)
	var lvl: int = cov[i] - 1
	if lvl <= NONE:
		return lvl
	var d: int = cdir[i]
	if d == OMNI or d == 255:
		return lvl
	var to := Vector2(from.x - p.x, from.z - p.z)
	if to.length_squared() < 0.01:
		return lvl
	return lvl if _dirs[d].dot(to.normalized()) > 0.25 else _base_cover(i)


func _base_cover(i: int) -> int:
	return ground_cover(crater[i], rubble[i], woods[i], base[i], riprap[i])


## The cover the ground itself gives: a crater, rubble, the boulders of a
## bank's rip rap or trees (not on a road) are light cover; a road or mud
## leaves you exposed.
static func ground_cover(cr: int, ru: int, wo: int, ba: int, rr := 0) -> int:
	if cr > 0 or ru > 0 or ((wo > 0 or rr > 0) and ba != ROAD):
		return LIGHT
	if ba == ROAD or ba == MUD:
		return EXPOSED
	return NONE


func speed_mul(p: Vector3, vehicle: bool, tracked := true) -> float:
	return _surface_speed(p, vehicle, tracked) / (1.0 + slope_at(p) * (2.4 if vehicle else 1.3))


func _surface_speed(p: Vector3, vehicle: bool, tracked: bool) -> float:
	match kind_at(p):
		TRENCH:
			# tracks claw across a trench; wheels drop in and stick
			return (0.42 if tracked else 0.12) if vehicle else (0.55 if world.trench_depth(p) < 0.75 else 0.95)
		ROAD:
			return 1.35 if vehicle else 1.12
		MUD:
			return 0.6 if vehicle else 0.82
		WOODS:
			return 0.65 if vehicle else 0.9
		BOG:
			# peat that quakes underfoot: a man wades through the reeds and
			# tussocks; tracks churn and sink to the hull, wheels to the axles
			return (0.32 if tracked else 0.18) if vehicle else 0.66
		CRATER:
			return 0.65 if vehicle else 0.85
		RUBBLE:
			return 0.8 if vehicle else 0.85
		RIPRAP:
			# boulders the size of a man's chest, loose underfoot and sloping
			# to the water: picked over on foot, crawled over by tracks, and a
			# wheel spins and slides on them
			return (0.5 if tracked else 0.35) if vehicle else 0.68
		SHALLOW:
			return 0.45 if vehicle else 0.5  # wading: slow going for men and machines
		FORD:
			# broken stone standing a hand's breadth out of the water, graded
			# firm: a wheel finds its grip, a man picks his way from block to block
			return (0.85 if tracked else 0.8) if vehicle else 0.66
	return 1.0


## Chance-to-hit multiplier from the ground the target stands on (physical cover
## like walls is handled by line of fire; this covers what bullets can't see:
## dips, undergrowth, rubble heaps, and being caught out on a road or in mud).
## `prone`: the man is lying down (among a bank's rip rap, only he is hidden).
func hit_mul(target: Vector3, shooter: Vector3, prone := false) -> float:
	var k := kind_at(target)
	match k:
		RIPRAP:
			# lying among the boulders a man shows between them; standing,
			# they come up to his knees and hide nothing
			return 0.7 if prone else 0.95
		CRATER:
			return 0.6
		WOODS:
			return 0.75
		BOG:
			# among the reeds and tussocks a man is hard to pick out, and
			# lying in them he's gone; but it's no cover
			return 0.65 if prone else 0.82
		RUBBLE:
			return 0.85
		ROAD:
			return 1.12 if cover_vs(target, shooter) <= NONE else 1.0
		MUD:
			return 1.15 if cover_vs(target, shooter) <= NONE else 1.0
		SHALLOW, FORD:
			return 1.2  # out in the open, floundering
	return 1.0


func blast_mul(p: Vector3) -> float:
	return 0.6 if crater[idx_of(p)] > 0 else 1.0


## Woods hide you: spotting range against someone in them is shorter.
func in_trench(p: Vector3) -> bool:
	return trench[idx_of(p)] > 0 and world.in_trench(p)


func concealment(p: Vector3) -> float:
	var i := idx_of(p)
	var c := 0.5 if netted[i] > 0 else 1.0
	if trench[i] > 0:
		return 0.7 * c
	if base[i] >= WATER:
		return c
	if crater[i] > 0:
		return 0.85 * c
	if rubble[i] == 0 and woods[i] > 0 and base[i] != ROAD:
		return 0.6 * c
	if bog[i] >= BOG_SOFT and base[i] != ROAD:
		return 0.7 * c  # (reed beds taller than a man)
	return c


## concealment() of every man's ground at once, for the perception's contact
## list: `values` holds x, z and a factor for each contact, `meta` its id,
## side and kind (0 a man). Each man's factor is multiplied by his ground's.
## (Every man every tick, so natively: GroundView does the sums of concealment().)
func conceal_contacts(meta: PackedInt32Array, values: PackedFloat64Array) -> PackedFloat64Array:
	return world.ground_view.conceal_contacts(N, H, netted, trench, base, crater, rubble, woods, meta, values)


## Under a camouflage net: whatever's there is seen at half the range.
func net_cover(p: Vector3) -> float:
	return 0.5 if netted[idx_of(p)] > 0 else 1.0


func nav_weight(idx: int, vehicle: bool) -> float:
	var slope := slopes[idx] if not slopes.is_empty() else 0.0
	return _surface_weight(idx, vehicle) * (1.0 + slope * (3.0 if vehicle else 1.5))


func _surface_weight(idx: int, vehicle: bool) -> float:
	if trench[idx] > 0:
		return 7.0 if vehicle else 0.7  # infantry move along the trenches: covered all the way
	if crater[idx] > 0:
		return 2.8 if vehicle else 1.2
	if rubble[idx] > 0:
		return 2.2 if vehicle else 1.2
	if ford[idx] > 0:
		return 1.15 if vehicle else 1.6  # (a way across now, and a good one)
	if riprap[idx] > 0 and base[idx] != ROAD:
		return 3.2 if vehicle else 1.45  # (round by the bank's top if there's a way)
	if bog[idx] >= BOG_SOFT and base[idx] != ROAD:
		return 6.0 if vehicle else 1.6  # (a driver keeps to the causeways; a man goes round if it's not far)
	match base[idx]:
		ROAD:
			return 0.6 if vehicle else 0.85
		MUD:
			return 2.8 if vehicle else 1.25
		SHALLOW:
			return 4.0 if vehicle else 2.4  # a ford is a way across, not a way to go
	if woods[idx] > 0:
		return 2.6 if vehicle else 1.05
	# wheels and tracks keep to the roads where they can: cross-country is slow and rough
	return 1.45 if vehicle else 1.0


# --- building the map ------------------------------------------------------------------

## Lays roads over the ground, every cell within `half_w` of a line. In a battle
## a lorry's new road mostly runs along roads that are there already, each
## stretch over the end of the last: nine cells in ten of a long one were road,
## and working out their routes afresh, to the answer they had, was most of a
## 125 ms tick when a town fell. Nav hears of everything else that changes a
## cell as it happens, so only ground that becomes road is news to it.
func paint_roads(polys: Array, half_w := 2.2) -> void:
	var routed: bool = world.nav and world.nav.hnav_i and world.nav.hnav_i.built
	# (a cell that's road already is passed over while the ground is fresh: see _fresh)
	var keep: bool = _fresh and not routed
	# Once the battle is on, a road is laid a few stretches a tick (tick): a
	# side's whole network at once held up the battle for as long as it took.
	# While it loads, all at once: how many ticks that takes hangs on the
	# computer, and a seed's battle must not.
	if routed and world.loaded and world.time > 0.0:
		for poly: PackedVector3Array in polys:
			for k in range(poly.size() - 1):
				_laying.append([poly[k], poly[k + 1], half_w])
		_lay_step = maxi(LAY_STRETCHES, ceili(float(_laying.size()) / LAY_TICKS))
		return
	for poly: Variant in polys:
		var pts: PackedVector3Array = poly
		for k in range(pts.size() - 1):
			_paint_stretch(pts[k], pts[k + 1], half_w, routed, keep)
	version += 1


## Stretches of road still to be laid in the battle ([from, to, half its
## width]), in order, and how many go down a tick: LAY_STRETCHES, or more for
## a long network, so that it's all down within LAY_TICKS. Counted, not timed:
## a seed's battle has the same ground on the same tick whatever the computer.
var _laying: Array[Array] = []
var _lay_step := 0
const LAY_STRETCHES := 16
const LAY_TICKS := 15


func _lay_roads(n: int) -> void:
	var end := mini(n, _laying.size())
	for i in end:
		var s := _laying[i]
		_paint_stretch(s[0], s[1], s[2], true, false)
	_laying = _laying.slice(end)
	if _laying.is_empty():
		version += 1


## A straight stretch of road. `routed`: the route graphs are built, and hear
## only of ground that becomes road. `keep`: road already is passed over.
func _paint_stretch(a: Vector3, b: Vector3, half_w: float, routed: bool, keep: bool) -> void:
	var x0 := floori(minf(a.x, b.x) - half_w - 1.0 + H)
	var x1 := floori(maxf(a.x, b.x) + half_w + 1.0 + H)
	var z0 := floori(minf(a.z, b.z) - half_w - 1.0 + H)
	var z1 := floori(maxf(a.z, b.z) + half_w + 1.0 + H)
	# (Defs.dist_point_segment, worked through here for every cell)
	var sa := Vector3(a.x, 0, a.z)
	var ab := Vector3(b.x, 0, b.z) - sa
	var l2 := ab.length_squared()
	var dot := l2 >= 0.0001
	for z in range(maxi(0, z0), mini(N - 1, z1) + 1):
		var row := z * N
		var lo := x0
		var hi := x1
		# Only the part of a diagonal road crossing this row can paint it.
		if absf(ab.z) > 0.0001:
			var ta := clampf((z - H + 0.5 - half_w - a.z) / ab.z, 0.0, 1.0)
			var tb := clampf((z - H + 0.5 + half_w - a.z) / ab.z, 0.0, 1.0)
			var xa := a.x + ab.x * ta
			var xb := a.x + ab.x * tb
			# (a cell's middle is half a metre in, with a centimetre to spare)
			lo = maxi(lo, ceili(minf(xa, xb) - half_w + H - 0.51))
			hi = mini(hi, floori(maxf(xa, xb) + half_w + H - 0.49))
		for x in range(maxi(0, lo), mini(N - 1, hi) + 1):
			var was: int = base[row + x]
			if was >= WATER or (keep and was == ROAD):
				continue
			# (a lorry's road lies mostly along the roads there already:
			# bare road whose cover says so would be given it again)
			if routed and was == ROAD and cov[row + x] == EXPOSED + 1 and cdir[row + x] == 255 and crater[row + x] == 0 and rubble[row + x] == 0:
				continue
			var c := Vector3(x - H + 0.5, 0, z - H + 0.5)
			var d := c.distance_to(sa + ab * clampf((c - sa).dot(ab) / l2, 0.0, 1.0)) if dot else c.distance_to(sa)
			if d <= half_w:
				if routed and was == ROAD:
					_refresh_cover(row + x)
					continue
				base[row + x] = ROAD
				_refresh_cell(row + x)


## Sets the ground kind over a rectangle (sidewalks and squares are road).
func paint_box(c: Vector3, half: Vector2, yaw: float, kind: int) -> void:
	var r := half.length() + 1.0
	# (Defs.point_in_obb, worked through here for every cell)
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var cc := Vector2(c.x, c.z)
	for z in range(maxi(0, floori(c.z - r + H)), mini(N - 1, floori(c.z + r + H)) + 1):
		for x in range(maxi(0, floori(c.x - r + H)), mini(N - 1, floori(c.x + r + H)) + 1):
			var d := Vector2(x - H + 0.5, z - H + 0.5) - cc
			if absf(d.dot(ax)) <= half.x and absf(d.dot(az)) <= half.y:
				base[z * N + x] = kind
				_refresh_cell(z * N + x)
	version += 1


var _dirty := PackedByteArray()  # 1: the cell is in the queue
var _queue := PackedInt32Array()
## Until the first cover recompute (tick), every cell's cover and routes are
## just as its ground last left them: whatever changes a cell's ground works
## them out again there and then (_refresh_cell), and nothing else has set
## them. Working out a cell that's road already, as road again, changes
## nothing then, so paint_roads passes over it - the map's roads are painted
## three times while a battle's laid out, each stretch over the one before.
## (After a recompute it would: a road cell with nothing round it is "no
## cover" there, "exposed" from _refresh_cell.)
var _fresh := true


## A structure appeared, finished building, or was destroyed: queue the cells
## around it for a cover recompute (a few thousand cells per frame).
func structure_changed(st: Variant, added := true) -> void:
	if _foot != null:
		_foot.clear()
	if st.skind == StructureKind.TREE:
		_tree_woods(st.position, 1 if added else -1)
		return
	if st.skind == StructureKind.TRENCH:
		heights_rev += 1
		if world.atmo and world.atmo.trench_net:
			world.atmo.trench_net.mark_dirty()
	if st.skind == StructureKind.CAMO_NET:
		_nets_changed(st, added)
		return
	if st.skind in [StructureKind.FLOOR, StructureKind.WIRE, StructureKind.MINES, StructureKind.TANK_TRAP, StructureKind.TUNNEL, StructureKind.HELIPAD]:
		return  # these never contribute cover, rubble or trench occupancy
	# Long walls affect a strip of ground, not the large square around their
	# circumscribed circle. Include every cover part and the footprint so thrown
	# works, rubble and trench ends keep their existing cover behaviour.
	var center_v := Vector2(st.position.x, st.position.z)
	var extent := _rotated_extent(st.foot, st.yaw)
	var bounds := Rect2(center_v - extent, extent * 2.0)
	var basis := Basis(Vector3.UP, st.yaw)
	for part: Variant in st.parts:
		if not part.cover:
			continue
		var pos: Vector3 = st.position + basis * part.p
		var half := _rotated_extent(Vector2(part.s.x, part.s.z) * 0.5, st.yaw + part.r)
		bounds = bounds.merge(Rect2(Vector2(pos.x, pos.z) - half, half * 2.0))
	bounds = bounds.grow(2.1)
	var x0 := maxi(0, floori(bounds.position.x + H))
	var x1 := mini(N - 1, floori(bounds.end.x + H))
	var z0 := maxi(0, floori(bounds.position.y + H))
	var z1 := mini(N - 1, floori(bounds.end.y + H))
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var i := z * N + x
			if _dirty[i] == 0:
				_dirty[i] = 1
				_queue.append(i)


func _rotated_extent(half: Vector2, yaw: float) -> Vector2:
	var c := absf(cos(yaw))
	var s := absf(sin(yaw))
	return Vector2(c * half.x + s * half.y, s * half.x + c * half.y)


func _tree_woods(p: Vector3, delta: int) -> void:
	if world:
		world.ground_written()
	var c := idx_of(p)
	var cx := c % N
	var cz := c / N
	for z in range(maxi(0, cz - 4), mini(N, cz + 5)):
		for x in range(maxi(0, cx - 4), mini(N, cx + 5)):
			var i := z * N + x
			var d := Vector3(x - H + 0.5, 0.0, z - H + 0.5) - p  # (centre(i) - p)
			if Vector3(d.x, 0.0, d.z).length() < 3.8:
				woods[i] = clampi(int(woods[i]) + delta, 0, 255)
				# (_refresh_cell, written out: a wood is two thousand trees, each
				# shading forty-odd cells)
				if cov[i] - 1 <= LIGHT and (cdir[i] == 255 or cdir[i] == OMNI):
					var b := ground_cover(crater[i], rubble[i], woods[i], base[i], riprap[i])
					cov[i] = b + 1
					cdir[i] = OMNI if b == LIGHT else 255
				if _nav_hold:
					if _nav_held[i] == 0:
						_nav_held[i] = 1
						_nav_list.append(i)
				elif world.nav:
					world.nav.terrain_changed(i)
	version += 1


## A net went up, came down or was finished: the ground under every net round
## it is worked out again from the nets that stand there now.
func _nets_changed(st: Variant, added: bool) -> void:
	var r: float = st.radius + 0.5
	var nets: Array = []
	for o: Variant in world.structures_near(st.position, r + 8.0):
		if o.skind == StructureKind.CAMO_NET and o.built and not o.gone and (o != st or added):
			nets.append(o)
	if added and st.built and not st in nets:
		nets.append(st)
	for z in range(maxi(0, floori(st.position.z - r + H)), mini(N - 1, floori(st.position.z + r + H)) + 1):
		for x in range(maxi(0, floori(st.position.x - r + H)), mini(N - 1, floori(st.position.x + r + H)) + 1):
			var c := Vector2(x - H + 0.5, z - H + 0.5)
			var on := 0
			for o: Variant in nets:
				if Defs.point_in_obb(c, Vector2(o.position.x, o.position.z), o.foot - Vector2(0.3, 0.3), o.yaw):
					on = 1
					break
			netted[z * N + x] = on


## Processes queued cells; call every frame / tick. Each cell's cover is
## worked out from the structures within reach (_lay_out, CoverJob) and then
## written, and the routes told of it, cell by cell in the queue's order. A
## big batch (a new map's: tens of thousands of cells) is worked out on the
## worker threads, a slice of the queue each; nothing a cell's working-out
## reads is written until they're all done.
func tick(budget := 2500) -> void:
	if not _laying.is_empty():
		_lay_roads(_lay_step)
	if _queue.is_empty():
		return
	var end := mini(_qhead + budget, _queue.size())
	_fresh = false
	var cells := _queue.slice(_qhead, end)
	var lay := _lay_out(cells)
	var jobs: Array = []
	var per := cells.size() if cells.size() < THREAD_CELLS else JOB_CELLS
	for s in range(0, cells.size(), per):
		var job := CoverJob.new()
		job.lay = lay
		job.cells = cells.slice(s, mini(s + per, cells.size()))
		job.first = s
		job.crater = crater
		job.woods = woods
		job.base = base
		job.riprap = riprap
		jobs.append(job)
	if jobs.size() == 1:
		(jobs[0] as CoverJob).run()
	else:
		var task := WorkerThreadPool.add_group_task(func(j: int) -> void: (jobs[j] as CoverJob).run(), jobs.size(), -1, true, "Cover")
		World.wait_group(task)
	# Of what's written here the routes weigh only a cell's rubble and trench
	# (nav_weight), and whatever else changes a cell tells them itself, so only
	# a cell whose rubble or trench came out otherwise is news to them. Nearly
	# all of the cells round a wall come out as they went in: telling them of
	# each was most of a second of a host's loading, and four fifths of a 35 ms
	# tick when a strike brought part of a town down. A cell never weighed (a
	# scenario's) is told as before.
	var nav: Variant = world.nav
	var tell_all: bool = not _nav_weighed or _nav_hold or nav == null or nav.hnav_i == null
	world.ground_written()
	for job: CoverJob in jobs:
		var out := job.out
		var jc := job.cells
		for q in jc.size():
			var i := jc[q]
			_dirty[i] = 0
			var same := not tell_all and rubble[i] == out[q * 5] and trench[i] == out[q * 5 + 1]
			if high and trench[i] != out[q * 5 + 1]:
				high.forget(i % N, i / N, i % N, i / N)
			rubble[i] = out[q * 5]
			trench[i] = out[q * 5 + 1]
			solid[i] = out[q * 5 + 2]
			cov[i] = out[q * 5 + 3]
			cdir[i] = out[q * 5 + 4]
			if not same:
				_nav_refresh(i)
	_qhead = end
	if _qhead >= _queue.size():
		_queue.clear()
		_qhead = 0
	version += 1


var _qhead := 0  # next queued cell (the queue is consumed in place, not copied)
const THREAD_CELLS := 8192  # a batch this big is shared out over the worker threads,
const JOB_CELLS := 2048  # this many cells a task

# what a structure offers in cover (see _lay_out)
enum {C_NONE, C_PARTS, C_TRENCH, C_BUNKER}
const NO_COVER := ["floor", "wire", "mines", "tank_trap", "tunnel", "helipad", "tree", "camo_net"]
# World's buckets of structures (16 m squares) are each cut into 2 m squares
# that list (in the bucket's order) the structures that can reach a cell in
# them: a town's bucket holds a hundred walls and more, a cell is near a few.
const SUB := 2.0
const SUB_PAD := 2.0  # (a cell looks into the buckets within 1.6 m of it)
const SUB_N := 10  # (World.SCELL + 2 SUB_PAD) / SUB
const SUB_LEN := SUB_N * SUB_N + 1


## What's near a batch of cells, as plain arrays (a job touches no structure):
## World's buckets the cells look into, and every structure standing in them
## once, as a slot, with what it offers in cover.
class CoverLay:
	extends RefCounted
	var sc := 16.0  # World.SCELL: a bucket's size
	var bx0 := 0  # the first bucket column (and row) on the map
	var nb := 0  # buckets across
	var bucket := PackedInt32Array()  # (bx - bx0) * nb + (bz - bx0) -> the bucket's number, -1 none
	var starts := PackedInt32Array()  # per bucket, per 2 m square (SUB_LEN each): where its list starts in idx
	var idx := PackedInt32Array()  # the lists: slots
	var slots := 0
	var pos := PackedVector3Array()  # per slot: the structure's position
	var rad := PackedFloat64Array()  # its radius
	var kind := PackedByteArray()  # C_*
	var rub := PackedByteArray()  # rubble
	var dug := PackedByteArray()  # a finished trench
	var p0 := PackedInt32Array()  # its cover parts (in wc and pf), from
	var p1 := PackedInt32Array()  # to
	var wc := PackedVector3Array()  # per cover part: its centre (world)
	var pf := PackedFloat64Array()  # and its turn (cos, sin), half size (x, z), level
	var obb := PackedVector2Array()  # per slot: centre, half size (rubble), half size (bunker), axes (2)
	var seg := PackedVector3Array()  # per slot: a trench's ends
	var centers := PackedVector3Array()  # the batch's cells' centres (TerrainMap.center), in its order


## One slice of a batch: each cell's rubble, trench, solid, cover level + 1 and
## cover direction, five bytes a cell in `out` (see TerrainMap.tick).
class CoverJob:
	extends RefCounted
	var lay: CoverLay
	var cells := PackedInt32Array()
	var first := 0  # where its cells start in the batch
	var crater := PackedByteArray()
	var woods := PackedByteArray()
	var base := PackedByteArray()
	var riprap := PackedByteArray()
	var out := PackedByteArray()

	func run() -> void:
		var sc := lay.sc
		var bx0 := lay.bx0
		var nb := lay.nb
		var bucket := lay.bucket
		var starts := lay.starts
		var idx := lay.idx
		var pos := lay.pos
		var rad := lay.rad
		var kind := lay.kind
		var rub_of := lay.rub
		var dug := lay.dug
		var p0 := lay.p0
		var p1 := lay.p1
		var wc := lay.wc
		var pf := lay.pf
		var obb := lay.obb
		var seg := lay.seg
		var centers := lay.centers  # (worked out on the main thread: no whole-number / or % here, see HNav.build_all)
		var met := PackedInt32Array()  # per slot: the last cell (q) that met it
		met.resize(lay.slots)
		met.fill(-1)
		out.resize(cells.size() * 5)
		for q in cells.size():
			var i := cells[q]
			var c := centers[first + q]
			var best := NONE
			var bdir := 255
			var rub := 0
			var tr_v := 0
			var hit := false  # the cell is inside a wall or building
			# the structures within 1.6 m (World.structures_near: its buckets, in
			# its order, each structure once)
			for bx in range(floori((c.x - 1.6) / sc), floori((c.x + 1.6) / sc) + 1):
				for bz in range(floori((c.z - 1.6) / sc), floori((c.z + 1.6) / sc) + 1):
					var b := bucket[(bx - bx0) * nb + (bz - bx0)]
					if b < 0:
						continue
					var sub := b * SUB_LEN + floori((c.z - (bz * sc - SUB_PAD)) / SUB) * SUB_N + floori((c.x - (bx * sc - SUB_PAD)) / SUB)
					for j in range(starts[sub], starts[sub + 1]):
						var s := idx[j]
						if met[s] == q:
							continue
						met[s] = q
						var dv: Vector3 = pos[s] - c
						if not (Vector3(dv.x, 0.0, dv.z).length() <= 1.6 + rad[s]):
							continue
						var in_trench := false
						if dug[s] > 0:
							in_trench = TrenchNet.sd_seg(seg[s * 4], seg[s * 4 + 1], c) < -0.0  # (TrenchNet.inside)
							if seg[s * 4 + 2] != seg[s * 4 + 3]:
								in_trench = in_trench or TrenchNet.sd_seg(seg[s * 4 + 2], seg[s * 4 + 3], c) < 0.0
							if in_trench:
								tr_v = maxi(tr_v, dug[s])
						if rub_of[s] == 1:
							# (Defs.point_in_obb)
							var d := Vector2(c.x, c.z) - obb[s * 5]
							if absf(d.dot(obb[s * 5 + 3])) <= obb[s * 5 + 1].x and absf(d.dot(obb[s * 5 + 4])) <= obb[s * 5 + 1].y:
								rub = 1
						var k := kind[s]
						if k == C_NONE or (k != C_TRENCH and p0[s] == p1[s]):
							continue
						if k == C_TRENCH:
							# dug in: heavy cover from every side down in the trench
							if in_trench and int(dug[s]) > best:
								best = int(dug[s])
								bdir = OMNI
							continue
						if k == C_BUNKER:
							var d := Vector2(c.x, c.z) - obb[s * 5]
							if absf(d.dot(obb[s * 5 + 3])) <= obb[s * 5 + 2].x and absf(d.dot(obb[s * 5 + 4])) <= obb[s * 5 + 2].y:
								# under a roof: heavy cover from every side inside the footprint
								if HEAVY > best:
									best = HEAVY
									bdir = OMNI
								continue
						# the best of its parts (the first, of those as good)
						var not_rubble := rub_of[s] == 0
						var lvl_s := 0
						var dir_s := 0
						for p in range(p0[s], p1[s]):
							# cell position in the part's local frame
							var d := c - wc[p]
							var cs := pf[p * 5]
							var sn := pf[p * 5 + 1]
							var hx := pf[p * 5 + 2]
							var hz := pf[p * 5 + 3]
							var lx := d.x * cs - d.z * sn
							var lz := d.x * sn + d.z * cs
							var qx := clampf(lx, -hx, hx)
							var qz := clampf(lz, -hz, hz)
							var gap := Vector2(lx - qx, lz - qz).length()
							var inside := gap < 0.001
							if inside and not_rubble:
								hit = true
							if inside or gap > 1.35:
								continue
							var lvl := int(pf[p * 5 + 4])
							if lvl > lvl_s:
								# direction from the cell towards the cover (world space)
								var lv := Vector2(qx - lx, qz - lz)
								var wx := lv.x * cs + lv.y * sn
								var wz := -lv.x * sn + lv.y * cs
								lvl_s = lvl
								dir_s = posmod(int(round(atan2(wz, wx) / (TAU / 8.0))), 8)
						if lvl_s > best:
							best = lvl_s
							bdir = dir_s
			# what the ground itself gives (TerrainMap.ground_cover, with the rubble just found)
			var ba := base[i]
			var bc := NONE
			if crater[i] > 0 or rub > 0 or ((woods[i] > 0 or riprap[i] > 0) and ba != ROAD):
				bc = LIGHT
			elif ba == ROAD or ba == MUD:
				bc = EXPOSED
			if bc > best or (bc == best and best == LIGHT):
				best = bc
				bdir = OMNI if bc == LIGHT else 255
			out[q * 5] = rub
			out[q * 5 + 1] = tr_v
			out[q * 5 + 2] = 1 if hit else 0
			out[q * 5 + 3] = best + 1
			out[q * 5 + 4] = bdir


## What's near `cells` (see CoverLay): the buckets of World's they look into,
## laid out, and what each structure in those offers in cover.
func _lay_out(cells: PackedInt32Array) -> CoverLay:
	var lay := CoverLay.new()
	var sc: float = World.SCELL
	lay.sc = sc
	lay.bx0 = floori((-H - 1.6) / sc)
	lay.nb = floori((H + 1.6) / sc) - lay.bx0 + 1
	var nb := lay.nb
	var bx0 := lay.bx0
	var want := PackedByteArray()
	want.resize(nb * nb)
	want.fill(0)
	# (and where the cells are: a structure that can reach none of them is left out)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in cells:
		var c := center(i)
		lay.centers.append(c)
		lo = Vector2(minf(lo.x, c.x), minf(lo.y, c.z))
		hi = Vector2(maxf(hi.x, c.x), maxf(hi.y, c.z))
		for bx in range(floori((c.x - 1.6) / sc), floori((c.x + 1.6) / sc) + 1):
			for bz in range(floori((c.z - 1.6) / sc), floori((c.z + 1.6) / sc) + 1):
				want[(bx - bx0) * nb + (bz - bx0)] = 1
	lay.bucket.resize(nb * nb)
	lay.bucket.fill(-1)
	var slot_of := {}  # eid -> slot
	var buckets: Dictionary = world._shash
	var nbu := 0
	# (only the buckets round the cells are gone through, in the order they lie in
	# the map: most batches are the ground round one wall, and the map has
	# seventeen thousand of them)
	var z0b := floori((lo.y - 1.6) / sc)
	var z1b := floori((hi.y + 1.6) / sc)
	for bx in range(floori((lo.x - 1.6) / sc), floori((hi.x + 1.6) / sc) + 1):
		for bz in range(z0b, z1b + 1):
			var w := (bx - bx0) * nb + (bz - bx0)
			if want[w] == 0:
				continue
			var a: Variant = buckets.get(Vector2i(bx, bz))
			if a == null:
				continue
			var list := PackedInt32Array()  # its structures standing, as slots, in its order
			for st: Variant in a:
				if not is_instance_valid(st) or st.gone:
					continue
				var reach: float = st.radius + 1.7
				var sp: Vector3 = st.position
				if sp.x + reach < lo.x or sp.x - reach > hi.x or sp.z + reach < lo.y or sp.z - reach > hi.y:
					continue
				var s: int = slot_of.get(st.eid, -1)
				if s < 0:
					if st.skind != StructureKind.TRENCH and st.skind != StructureKind.RUBBLE and (not st.built or st.skind in NO_COVER):
						continue  # (a floor, a wire, a tree, a wall not up yet: nothing to a cell)
					s = lay.slots
					slot_of[st.eid] = s
					_add_slot(lay, st)
				list.append(s)
			if list.is_empty():
				continue
			lay.bucket[w] = nbu
			nbu += 1
			# the 2 m squares each structure can reach a cell in (1.6 m past its
			# radius), of those the batch has cells in
			var ox: float = bx * sc - SUB_PAD
			var oz: float = bz * sc - SUB_PAD
			var from_x := maxi(0, floori((lo.x - ox) / SUB))
			var to_x := mini(SUB_N - 1, floori((hi.x - ox) / SUB))
			var from_z := maxi(0, floori((lo.y - oz) / SUB))
			var to_z := mini(SUB_N - 1, floori((hi.y - oz) / SUB))
			var counts := PackedInt32Array()
			counts.resize(SUB_LEN)
			counts.fill(0)
			var spans := PackedInt32Array()
			for s in list:
				var r: float = 1.6 + lay.rad[s] + 0.05
				var p := lay.pos[s]
				var x0 := maxi(from_x, floori((p.x - r - ox) / SUB))
				var x1 := mini(to_x, floori((p.x + r - ox) / SUB))
				var z0 := maxi(from_z, floori((p.z - r - oz) / SUB))
				var z1 := mini(to_z, floori((p.z + r - oz) / SUB))
				spans.append(x0)
				spans.append(x1)
				spans.append(z0)
				spans.append(z1)
				for z in range(z0, z1 + 1):
					for x in range(x0, x1 + 1):
						counts[z * SUB_N + x + 1] += 1
			# (from how many each square lists to where its list starts)
			var at := lay.idx.size()
			for t in SUB_LEN:
				at += counts[t]
				counts[t] = at
			lay.idx.resize(at)
			lay.starts.append_array(counts)
			for k in list.size():
				for z in range(spans[k * 4 + 2], spans[k * 4 + 3] + 1):
					for x in range(spans[k * 4], spans[k * 4 + 1] + 1):
						var t := z * SUB_N + x
						lay.idx[counts[t]] = list[k]
						counts[t] += 1
	return lay


## A structure's slot in a CoverLay: where it is, and what it offers the
## cells round it in cover - its cover parts (high enough to hide behind) with
## each one's centre, turn, half size and level, a rubble heap's or a
## bunker's footprint, a trench's ends.
func _add_slot(lay: CoverLay, st: Variant) -> void:
	lay.slots += 1
	lay.pos.append(st.position)
	lay.rad.append(st.radius)
	var k := C_PARTS
	if st.skind == StructureKind.TRENCH:
		k = C_TRENCH
	elif not st.built or st.skind in NO_COVER:
		k = C_NONE
	elif st.skind == StructureKind.BUNKER:
		k = C_BUNKER
	var rubble_st: bool = st.skind == StructureKind.RUBBLE
	lay.kind.append(k)
	lay.rub.append(1 if rubble_st else 0)
	lay.dug.append((HEAVY if st.trench_depth() >= 0.9 else LIGHT if st.trench_depth() >= 0.3 else 0) if st.skind == StructureKind.TRENCH else 0)
	lay.p0.append(lay.wc.size())
	if k != C_NONE:
		var b := Basis(Vector3.UP, st.yaw)
		var heavy: bool = st.skind in HEAVY_KINDS
		for part: Variant in st.parts:
			if not part.cover:
				continue
			var top: float = part.p.y + part.s.y * 0.5
			if top < 0.55:
				continue  # (too low to hide behind)
			var yaw: float = st.yaw + part.r
			var hx: float = part.s.x * 0.5
			var hz: float = part.s.z * 0.5
			lay.wc.append(st.position + b * part.p)
			lay.pf.append(cos(yaw))
			lay.pf.append(sin(yaw))
			lay.pf.append(hx)
			lay.pf.append(hz)
			lay.pf.append(LIGHT if rubble_st else (HEAVY if (top >= 1.35 or heavy) else LIGHT))
	lay.p1.append(lay.wc.size())
	# (Defs.point_in_obb's footprint and axes, TrenchNet.inside's ends)
	lay.obb.append(Vector2(st.position.x, st.position.z))
	lay.obb.append(st.foot + Vector2(0.4, 0.4))
	lay.obb.append(st.foot)
	lay.obb.append(Vector2(cos(st.yaw), -sin(st.yaw)))
	lay.obb.append(Vector2(sin(st.yaw), cos(st.yaw)))
	if st.skind == StructureKind.TRENCH:
		var sg := TrenchNet.seg_of(st)
		lay.seg.append(sg[0])
		lay.seg.append(sg[1])
		var recess := TrenchNet.recess_of(st)
		lay.seg.append(recess[0] if not recess.is_empty() else Vector3.ZERO)
		lay.seg.append(recess[1] if not recess.is_empty() else Vector3.ZERO)
	else:
		for i in 4:
			lay.seg.append(Vector3.ZERO)


func _refresh_cell(i: int) -> void:
	_refresh_cover(i)
	_nav_refresh(i)


## The cover the ground gives in a cell, unless something standing there gives more.
func _refresh_cover(i: int) -> void:
	var lvl: int = cov[i] - 1
	var d: int = cdir[i]
	if lvl <= LIGHT and (d == 255 or d == OMNI):
		var b := _base_cover(i)
		cov[i] = b + 1
		cdir[i] = OMNI if b == LIGHT else 255


## _refresh_cell for each of `cells`, in turn (the same, without two calls a cell).
func refresh_cells(cells: PackedInt32Array) -> void:
	var nav: Variant = world.nav
	if world:
		world.ground_written()
	heights_rev += 1
	for i in cells:
		var lvl: int = cov[i] - 1
		var d: int = cdir[i]
		if lvl <= LIGHT and (d == 255 or d == OMNI):
			var b := ground_cover(crater[i], rubble[i], woods[i], base[i], riprap[i])
			cov[i] = b + 1
			cdir[i] = OMNI if b == LIGHT else 255
		if _nav_hold:
			if _nav_held[i] == 0:
				_nav_held[i] = 1
				_nav_list.append(i)
		elif nav:
			nav.terrain_changed(i)


func _nav_refresh(i: int) -> void:
	if world:
		world.ground_written()
	if _nav_hold:
		if _nav_held[i] == 0:
			_nav_held[i] = 1
			_nav_list.append(i)
		return
	if world.nav:
		world.nav.terrain_changed(i)


## While the map is laid out nothing asks the way, and how Nav weighs a cell
## hangs only on what the cell is when it's told (nothing of what it was
## before): so until release_nav, the cells that change are only noted, and
## then told to it once each - not each time (a road painted over three
## times, every tree of a wood, the whole sea). Only before Nav.finalize: once
## the hierarchical graphs are built, the order cells come in matters to them.
var _nav_hold := false
var _nav_weighed := false  # release_nav has had the routes weigh every cell (see tick)
var _nav_held := PackedByteArray()
var _nav_list := PackedInt32Array()


func hold_nav() -> void:
	_nav_hold = true
	_nav_held.resize(N * N)
	_nav_held.fill(0)
	_nav_list = PackedInt32Array()


func release_nav() -> void:
	if not _nav_hold:
		return
	_nav_hold = false
	var cells := _nav_list
	_nav_list = PackedInt32Array()
	_nav_held = PackedByteArray()
	if world.nav:
		if cells.size() == N * N:
			world.nav.recompute_all()  # (every cell: the whole grid in one pass)
			_nav_weighed = true
		else:
			for i in cells:
				world.nav.terrain_changed(i)


# --- craters (destructible ground) ---------------------------------------------------------

## Explosions dig craters: light cover for infantry, rough going for vehicles.
func add_crater(p: Vector3, size: float) -> void:
	if base[idx_of(p)] >= WATER:
		return  # a fountain of water, not a hole
	if p.y > landform.height(p) + 1.6:
		return
	if size >= 0.55:
		_stamp_crater(p, size)
	if size < 0.9:
		return
	var r := 0.7 + 0.75 * size
	var c := idx_of(p)
	var cx := c % N
	var cz := c / N
	var ri := int(ceil(r))
	for z in range(maxi(0, cz - ri), mini(N, cz + ri + 1)):
		for x in range(maxi(0, cx - ri), mini(N, cx + ri + 1)):
			var i := z * N + x
			if Defs.flat(center(i) - p).length() <= r:
				crater[i] = 1
				_refresh_cell(i)
	version += 1


## Lends the soldiers' native walking step the ground's heights and the bridges'
## decks, beside the cells World.bind_ground gave it, till it lets go of them
## all: at the end of the soldiers' tick, or before a shell hole is written.
func lend_heights() -> void:
	var water: WaterMap = world.water
	(world.ground_view as GroundView).hold_heights(dh, DN, DRES, water.deck if water else PackedByteArray())


## Total ground height at p, bilinear between samples, including geology and craters.
func deform_at(p: Vector3) -> float:
	var fx := (p.x + H) * DRES - 0.5
	var fz := (p.z + H) * DRES - 0.5
	var x0 := clampi(floori(fx), 0, DN - 2)
	var z0 := clampi(floori(fz), 0, DN - 2)
	var tx := clampf(fx - x0, 0.0, 1.0)
	var tz := clampf(fz - z0, 0.0, 1.0)
	var i := z0 * DN + x0
	var a := lerpf(dh[i], dh[i + 1], tx)
	var b := lerpf(dh[i + DN], dh[i + DN + 1], tx)
	return lerpf(a, b, tz)


## A shell hole: a bowl blown out of the ground (deeper for bigger rounds),
## its rim thrown up around it, irregular. A second hit in the same place
## digs it deeper. Deterministic from the position, so every machine digs
## the same hole.
func _stamp_crater(p: Vector3, size: float) -> void:
	var rad := 0.6 + 0.8 * size
	var depth := minf(0.14 + 0.3 * size, 1.15)
	var rim_h := 0.06 + 0.06 * size
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(int(round(p.x * 8.0)), int(round(p.z * 8.0))))
	var ph1 := rng.randf() * TAU
	var ph2 := rng.randf() * TAU
	var k1 := float(rng.randi_range(3, 5))
	var amp := rng.randf_range(0.06, 0.13)
	var ext := rad * 1.9
	var cx := (p.x + H) * DRES
	var cz := (p.z + H) * DRES
	var x0 := maxi(0, floori(cx - ext * DRES))
	var x1 := mini(DN - 1, ceili(cx + ext * DRES))
	var z0 := maxi(0, floori(cz - ext * DRES))
	var z1 := mini(DN - 1, ceili(cz + ext * DRES))
	if x1 < x0 or z1 < z0:
		return  # off the edge of the map
	if world:
		world.ground_written()
	heights_rev += 1
	for z in range(z0, z1 + 1):
		var wz := (z + 0.5) / DRES - H
		for x in range(x0, x1 + 1):
			var wx := (x + 0.5) / DRES - H
			var dx := wx - p.x
			var dz := wz - p.z
			var r := sqrt(dx * dx + dz * dz)
			if r > ext:
				continue
			var ang := atan2(dz, dx)
			var rr := r / (rad * (1.0 + amp * sin(ang * k1 + ph1) + amp * 0.5 * sin(ang * (k1 + 2.0) + ph2)))
			var i := z * DN + x
			if ford[(z / DRES) * N + x / DRES] > 0:
				continue  # (a stone ford: nothing digs the stone out of the river)
			var ground := landform.height(Vector3(wx, 0, wz))
			var cur := dh[i] - ground
			var nh := cur
			if rr < 1.0:
				var bowl := -depth * pow(1.0 - rr * rr, 1.25)
				# fresh hole: at least this deep; an old one gets deeper still
				nh = minf(cur + bowl * 0.35, bowl + cur * 0.25)
			nh += rim_h * exp(-pow((rr - 1.02) / 0.3, 2.0)) * (1.0 + 0.35 * sin(ang * 7.0 + ph2))
			dh[i] = ground + clampf(nh, -1.4, 0.55)
			if deform_img:
				deform_img.set_pixel(x, z, Color(dh[i], ground, 0))
	if high:
		high.forget(x0 / DRES, z0 / DRES, x1 / DRES, z1 / DRES)
	var rect := Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1)
	if deform_img:
		deform_dirty.append(rect)


const FORD_EDGE := 0.8  # how far in from its up- and downstream edges a stone ford's bed starts to fall away (m)


## A stone ford's bed, built up out of the river: level at `top` across the
## stream and falling away to the bottom at its two edges, `half` the size of
## it either way. Only ever raised, and the same however often it's asked, so
## it doesn't matter to a peer which came first, the stone or a shell hole.
func raise_ford(c: Vector3, yaw: float, half: Vector2, top: float) -> void:
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var ext := half.length()
	var x0 := maxi(0, floori((c.x - ext + H) * DRES))
	var x1 := mini(DN - 1, ceili((c.x + ext + H) * DRES))
	var z0 := maxi(0, floori((c.z - ext + H) * DRES))
	var z1 := mini(DN - 1, ceili((c.z + ext + H) * DRES))
	if x1 < x0 or z1 < z0:
		return
	if world:
		world.ground_written()
	heights_rev += 1
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var wp := Vector3((x + 0.5) / DRES - H, 0.0, (z + 0.5) / DRES - H)
			var d := Vector2(wp.x - c.x, wp.z - c.z)
			var side := absf(d.dot(ax))
			if side > half.x or absf(d.dot(az)) > half.y:
				continue
			var i := z * DN + x
			var up := top - maxf(0.0, side - (half.x - FORD_EDGE)) * 0.8 / FORD_EDGE
			if up > dh[i]:
				dh[i] = up
				if deform_img:
					deform_img.set_pixel(x, z, Color(up, landform.height(wp), 0))
	if high:
		high.forget(x0 / DRES, z0 / DRES, x1 / DRES, z1 / DRES)
	if deform_img:
		deform_dirty.append(Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1))


# --- cover snapping (Company of Heroes style) ---------------------------------------------

## The best spot within `r` of `p` to fight from against a threat at `from`:
## heavy cover beats light beats open ground beats being caught in the open,
## then the closer the better. `taken` keeps squad mates from stacking up.
func best_cover_near(p: Vector3, r: float, from: Vector3, taken: Array) -> Vector3:
	return best_spot_near(p, r, from, taken)[0]


## The same as [pos, cover level, fighting position or {}]: a fighting
## position on a wall, the sandbags or a car (see Cover) beats the bare cells
## beside it, since that's exactly where a man would kneel or stand to fire.
func best_spot_near(p: Vector3, r: float, from: Vector3, taken: Array, group_center := Vector3.INF, group_radius := 0.0, search: Dictionary = {}) -> Array:
	var best := p if group_center == Vector3.INF else group_center
	var bs := -1e9
	if search.has("native_ground"):
		var result: PackedFloat64Array = search.native_ground.best(p)
		if result[0] >= 0.0:
			best = search.ground[int(result[0])][0]
			bs = result[1]
	elif search.has("ground"):
		for candidate: Array in search.ground:
			var q: Vector3 = candidate[0]
			var d := Defs.flat(q - p).length()
			var sc: float = candidate[1] - d * 0.6 + candidate[2]
			for occupied in occupied_count(q, 1.4, taken, search):
				sc -= 100.0
			if sc > bs:
				bs = sc
				best = q
	else:
		var c := idx_of(p if group_center == Vector3.INF else group_center)
		var cx := c % N
		var cz := c / N
		var ri := int(ceil(r if group_center == Vector3.INF else group_radius))
		for z in range(maxi(0, cz - ri), mini(N, cz + ri + 1)):
			for x in range(maxi(0, cx - ri), mini(N, cx + ri + 1)):
				var i := z * N + x
				if solid[i] > 0:
					continue
				var q := center(i)
				var d := Defs.flat(q - p).length()
				if (group_center == Vector3.INF and d > r) or (group_center != Vector3.INF and not group_spot_cached(q, group_center, group_radius, Vector3.ZERO, search)):
					continue
				var sc := cover_vs(q, from) * 3.0 - d * 0.6 + (2.5 if trench[i] > 0 else 0.0)
				for occupied in occupied_count(q, 1.4, taken, search):
					sc -= 100.0 if group_center != Vector3.INF else 5.0
				if sc > bs:
					bs = sc
					best = q
	var an := Cover.best_near(world, p, r + 0.8 if group_center == Vector3.INF else group_radius * 2.0, from, taken, group_center, group_radius, search)
	if not an.is_empty() and float(an[1]) + 0.5 >= bs:
		return [an[0], Cover.level_of(int(an[2].mat)), an[2]]
	return [best, cover_vs(best, from), {}]



const ASK_EACH := 2  # (Nav.places_round: this cell's own checks have to say)


## All men in one order consider the same ground against the same threat.
func _formation_ground(c: Vector3, radius: float, from: Vector3, search: Dictionary) -> Array:
	var candidates := []
	var points := PackedVector3Array()
	var scores := PackedFloat64Array()
	var cell := idx_of(c)
	var cx := cell % N
	var cz := cell / N
	var ri := ceili(radius)
	var nav: Variant = foot_nav()
	# (the host asks the way to every cell in one call; a player's own copy,
	# with no routes to ask, goes through them below)
	var routes := nav as Nav
	var asked := routes.places_round(c, radius) if routes != null else PackedByteArray()
	var from_trench: bool = routes != null and routes.terrain != null and trench[cell] > 0
	var k := -1
	var indoors := search.has("house")
	for z in range(maxi(0, cz - ri), mini(N, cz + ri + 1)):
		for x in range(maxi(0, cx - ri), mini(N, cx + ri + 1)):
			k += 1
			var known: int = asked[k] if not asked.is_empty() else ASK_EACH
			if known == 0:
				continue
			var i := z * N + x
			if solid[i] > 0:
				continue
			var q := center(i)
			# (along a trench he keeps to it, which is weighed cell by cell)
			if known == ASK_EACH or (from_trench and trench[i] > 0):
				# (group_spot, asked of a hundred cells in a row: the circle, then the way there)
				var off := q - c
				off.y = 0.0
				if off.length_squared() > radius * radius or not nav.walkable(q) or not nav._line_free(c, q, false):
					continue
			if indoors and not _in_house(q, search):
				continue
			# (most ground has no cover, whichever way the threat is: cover_vs)
			var level: int = cov[i] - 1
			if level > NONE:
				level = cover_vs(q, from)
			var cover := level * 3.0
			var dug := 2.5 if trench[i] > 0 else 0.0
			candidates.append([q, cover, dug])
			points.append(q)
			scores.append(cover)
			scores.append(dug)
	if ClassDB.class_exists("FormationGround"):
		var scorer: Object = ClassDB.instantiate("FormationGround")
		if scorer.prepare(points, scores):
			search.native_ground = scorer
	return candidates


## One formation shares geometry checks and only counts newly assigned neighbours.
func group_spot_cached(p: Vector3, c: Vector3, radius: float, normal: Vector3, search: Dictionary) -> bool:
	var key := [p, normal]
	if not search.has(key):
		search[key] = group_place(p, c, radius, normal, search)
	return search[key]


## Whether a man of a squad forming up round c may be put at p, not remembered:
## for those who ask about a place once.
func group_place(p: Vector3, c: Vector3, radius: float, normal: Vector3, search: Dictionary) -> bool:
	# (a place at a window is judged from the side it's taken from)
	return group_spot(p, c, radius, normal) and (not search.has("house") or _in_house(p - normal * 0.8, search))


## Within the walls of the house the squad has been put in.
func _in_house(p: Vector3, search: Dictionary) -> bool:
	var home: Structure = search.house
	var l: Vector3 = Basis(Vector3.UP, -home.yaw) * (p - home.position)
	return absf(l.x) < home.size.x * 0.5 and absf(l.z) < home.size.z * 0.5


func occupied_count(p: Vector3, radius: float, taken: Array, search: Dictionary) -> int:
	var key := [p, radius]
	var state: Vector2i = search.get(key, Vector2i.ZERO)
	for i in range(state.x, taken.size()):
		if Defs.flat((taken[i] as Vector3) - p).length() < radius:
			state.y += 1
	state.x = taken.size()
	search[key] = state
	return state.y


## A squad shares open ground; better cover across a wall must not split it.
func group_spot(p: Vector3, c: Vector3, radius: float, normal := Vector3.ZERO) -> bool:
	# Wall anchors sit inside padded nav cells; approach from their outward side.
	var approach := p - normal * 0.8
	var nav: Variant = foot_nav()
	return Defs.flat(p - c).length_squared() <= radius * radius and nav.walkable(approach) and nav._line_free(c, approach, false)


## Where a man can stand and step: the host's routes, or on a player's own copy
## of the battle, which has none, the same ground worked out round the cursor
## from what it does have (FootGrid). An order's preview is drawn there, and
## must place the squad as the host will.
var _foot: FootGrid
func foot_nav() -> Variant:
	if world.nav != null:
		return world.nav
	if _foot == null:
		_foot = FootGrid.new(self)
	return _foot


## Compact circular slots, shared by orders and their preview. Defence has a
## little more room to occupy cover, but never stretches into a squad-wide line.
func slots(c: Vector3, face: Vector3, n: int, wide := false) -> Array:
	if face.length() < 0.1:
		face = Vector3.FORWARD
	var nav: Variant = foot_nav()
	c = nav.nearest_walkable(c)
	if nav.kind_at(c) != Nav.FREE:
		# A click on a vaultable wall belongs beside it, on the sheltered side.
		var best := INF
		var clicked := c
		for z in range(-3, 4):
			for x in range(-3, 4):
				var q := clicked + Vector3(x, 0, z)
				var score := q.distance_squared_to(clicked) + face.dot(q - clicked) * 0.1
				if nav.kind_at(q) == Nav.FREE and score < best:
					best = score
					c = q
	var side := face.cross(Vector3.UP).normalized()
	var threat := c + face * 40.0
	var taken := []
	var out := []
	var radius := 6.5 if wide else 5.5
	var search := {}
	# men put in the church hold it from inside: their places are within its
	# walls, at its windows and doors, not out through them among the graves
	# (a house is smaller than a squad's spread: holding it takes its yard too)
	var home: Structure = SoldierBrain.house_at(world, c) if world is World else null
	if home != null and home.variant == 3:
		search.house = home
	if n > 0:
		search.ground = _formation_ground(c, radius, threat, search)
	for i in n:
		var angle := i * 2.399963
		var spread := minf(4.5 if wide else 3.5, sqrt(float(i)) * 1.5)
		var p := c + (side * cos(angle) + face * sin(angle)) * spread
		var sp := best_spot_near(p, 3.4 if wide else 2.6, threat, taken, c, radius, search)
		taken.append(sp[0])
		if search.has("native_ground"):
			search.native_ground.add_taken(sp[0])
		out.append(sp)
	return out


func describe(p: Vector3, from := Vector3.INF) -> String:
	var k := kind_at(p)
	var lvl := cover_at(p) if from == Vector3.INF else cover_vs(p, from)
	var cs: String = ["Exposed", "No cover", "Light cover", "Heavy cover"][lvl + 1]
	return "%s  -  %s" % [cs, KIND_NAMES[k]]
