class_name Waterside
extends RefCounted
## What lies and floats along the water, and makes its edge a place rather
## than a line: cobbles washed into bars along a river's bank and out into its
## shallows, a mossy boulder here and there with its foot in the stream; on a
## beach the wrack the last high water left (a wandering dark line of weed
## with shells and driftwood in it), an older line up under the grass from the
## last storm, and shingle in drifts on the wet sand; on a pond, rafts of lily
## pads with a flower or two among them.
##
## Set dressing, as GroundClutter's: placed on each client from the water's
## mask, deterministic from the map's seed, never touching movement, cover or
## sight, and riding on Grass's chunks (place() on its worker, add_nodes() on
## the main thread; Grass off: none). The stones are GroundClutter's pieces
## under a material of their own, which lets them lie in a river's bed and
## darkens them where the water laps; the boulders are Grass's scanned stones.
## (The reeds are Grass's: ChunkJob.run.)

const WEED := [Color(0.03, 0.026, 0.016), Color(0.045, 0.036, 0.018), Color(0.02, 0.027, 0.014), Color(0.06, 0.04, 0.02)]  # (linear) bladderwrack and kelp, black as it dries
const DRY_WEED := [Color(0.1, 0.085, 0.055), Color(0.075, 0.06, 0.04)]
const SHELL := [Color(0.42, 0.39, 0.33), Color(0.3, 0.27, 0.23), Color(0.5, 0.47, 0.42)]
const DRIFTWOOD := [Color(0.13, 0.12, 0.105), Color(0.17, 0.155, 0.135), Color(0.1, 0.09, 0.075)]  # bleached grey by salt and sun
const COBBLE := [Color(0.2, 0.19, 0.17), Color(0.27, 0.255, 0.225), Color(0.13, 0.125, 0.115), Color(0.31, 0.29, 0.25), Color(0.19, 0.165, 0.135), Color(0.24, 0.23, 0.22)]  # river-washed stone, pale when it's dry
const SNAG := [Color(0.06, 0.047, 0.034), Color(0.085, 0.07, 0.052), Color(0.045, 0.036, 0.027), Color(0.13, 0.115, 0.095)]  # a waterlogged trunk, or one the sun has greyed
const PAD := [Color(0.05, 0.1, 0.03), Color(0.07, 0.13, 0.035), Color(0.04, 0.085, 0.03), Color(0.09, 0.12, 0.035)]
const PAD_YOUNG := Color(0.13, 0.06, 0.035)  # (a new leaf comes up bronze)
const PETAL := [Color(0.82, 0.8, 0.74), Color(0.8, 0.52, 0.56), Color(0.85, 0.78, 0.5)]

## How high the sand stands above the sea where the mask's shore reads 0 (the
## top of the beach: WaterMap.Raster._beds), and at the waterline.
const BEACH_TOP := 0.45
const BEACH_LIP := 0.07
const LOG := 2  # (shore_xf's third mesh: after GroundClutter.LUMP and BLOCK)
const TANGLE := 3  # (and its fourth: a tangle of weed)
const WRACK := 0.31  # how high above the sea the last tide left its line (m): just past the surf's reach (WaterView.SURGE)
const STORM := 0.39  # and the last storm its own

## The tide never leaves a ruled line: how far above (or below) WRACK it lies
## at z along the shore (m). The ground shader draws the line's stain by the
## same rule (WRACK_GLSL: a test holds the two together).
static func wrack_wander(z: float) -> float:
	return 0.022 * sin(z * 0.21 + 1.3) + 0.012 * sin(z * 0.57 + 4.1) + 0.006 * sin(z * 1.7 + 0.4)


const WRACK_GLSL := """
const float WRACK_TIDE = 0.310;
const float WRACK_STORM = 0.390;
float wrack_wander(float z) {
	return 0.022 * sin(z * 0.21 + 1.3) + 0.012 * sin(z * 0.57 + 4.1) + 0.006 * sin(z * 1.7 + 0.4);
}
"""

var material: ShaderMaterial
var lily_mat: ShaderMaterial
var lily_meshes: Array[ArrayMesh] = []
var log_mesh: ArrayMesh
var tangle_mesh: ArrayMesh


func setup() -> void:
	material = ShaderMaterial.new()
	material.shader = CloudShadow.make(MapDims.shader(GroundClutter.SHADER))
	material.set_shader_parameter("water_level", WaterMap.LEVEL)
	lily_mat = ShaderMaterial.new()
	lily_mat.shader = CloudShadow.make(LILY_SHADER)
	lily_meshes = [_pad(), _flower()]
	log_mesh = _log()
	tangle_mesh = _tangle()


## The chunk's share of it, on Grass's worker (from the job's own copies only;
## typed values and no whole-number division: see AGENTS.md on worker threads).
static func place(job: Grass.ChunkJob) -> void:
	var n := MapDims.N
	if job.water.size() != n * n * 4:
		return
	var origin := Vector3(job.cell.x * Grass.CHUNK, 0, job.cell.y * Grass.CHUNK)
	# (most chunks have no shore in them: a look over a lattice first)
	var fresh := false
	var salt := false
	var step := Grass.CHUNK / 8.0
	for z in 9:
		for x in 9:
			var q := origin + Vector3(x * step, 0, z * step)
			if job.mask(q, 1) > 1.0:
				if job.mask(q, 2) > 127.0:
					salt = true
				else:
					fresh = true
	if not fresh and not salt:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(job.cell) + job.seed + 60931
	var thin := 0.5 if job.level == 1 else 1.0
	if fresh:
		_bank(job, rng, origin, thin)
		_lilies(job, rng, origin, thin)
	if salt:
		_beach(job, rng, origin, thin)


## A river's or a pond's edge: cobbles in bars, thick along one stretch and
## none the next (and where the stones lie the reeds don't, by the same
## noise turned over), the odd one a hand's breadth across; boulders in twos
## and threes where the bank is stony.
static func _bank(job: Grass.ChunkJob, rng: RandomNumberGenerator, origin: Vector3, thin: float) -> void:
	for i in int(1400.0 * thin):
		var c := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		var roll := rng.randf()
		var shore := job.mask(c, 1)
		if shore < 150.0 or job.mask(c, 2) > 127.0:
			continue
		var wet := job.mask(c, 3) > 127.0
		# how near the waterline: 1 on it, 0 two strides up the bank or knee deep
		var near := 1.0 - job.mask(c, 0) / 45.0 if wet else (shore - 150.0) / 105.0
		if near <= 0.0:
			continue
		var bar := -job.noise.get_noise_2d(c.x * 0.6 + 310.0, c.z * 0.6 - 120.0) + 0.5 * job.noise.get_noise_2d(c.x * 3.1 + 55.0, c.z * 3.1 - 19.0)
		if roll > (0.05 + 0.9 * smoothstep(0.0, 0.35, bar)) * near:
			continue
		# (a nest of them, washed together: a few fist-sized among the pebbles)
		var spread := rng.randf_range(0.2, 0.7)
		for k in rng.randi_range(3, 11):
			var p := c + Vector3((rng.randf() - rng.randf()) * spread, 0, (rng.randf() - rng.randf()) * spread)
			var r := rng.randf()
			var tone := rng.randf()
			var yaw := rng.randf() * TAU
			var tilt := rng.randf_range(-0.3, 0.3)
			var squash := rng.randf_range(0.45, 0.8)
			var long := rng.randf_range(0.7, 1.45)
			if job.mask(p, 1) < 150.0 or job.mask(p, 0) > 45.0 or absf(p.x) > job.half - 1.0 or absf(p.z) > job.half - 1.0:
				continue
			var size := 0.05 + 0.17 * r * r
			if r > 0.93:
				size = 0.24 + 0.3 * (r - 0.93) / 0.07
			GroundClutter._add(job.shore_xf, job.shore_cd, GroundClutter.LUMP, p, yaw, tilt, Vector3(size, size * squash, size * long),
				GroundClutter._vary(GroundClutter._pick(COBBLE, tone), rng), rng)
	for i in int(5.0 * thin + 0.5):
		var c := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		var stones := rng.randi_range(1, 3)
		var stony := -job.noise.get_noise_2d(c.x * 0.6 + 310.0, c.z * 0.6 - 120.0)
		for k in stones:
			var p := c + Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3))
			var s := rng.randf_range(0.35, 0.8) * (1.0 if k == 0 else 0.6)
			var flat := rng.randf_range(0.55, 0.8)
			var yaw := rng.randf() * TAU
			if stony < 0.05 or absf(p.x) > job.half - 1.0 or absf(p.z) > job.half - 1.0 or job.mask(p, 2) > 127.0:
				continue
			# (on the bank's last stride or out to shin deep, never mid-stream)
			var wet := job.mask(p, 3) > 127.0
			if (wet and job.mask(p, 0) > 30.0) or (not wet and job.mask(p, 1) < 215.0):
				continue
			job.stone_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * flat, s)), Vector3(p.x, s * 0.08, p.z)))
			job.stone_cd.append(Color(yaw / TAU, (flat - 0.55) * 4.0, 0, 0))
	# a snag: a trunk or a bough the last flood left along the water's edge,
	# half in and half out, lying the way the bank runs
	for i in int(3.0 * thin + 0.5):
		var c := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		var roll := rng.randf()
		var length := rng.randf_range(1.4, 3.4)
		var girth := rng.randf_range(0.13, 0.3)
		var skew := rng.randf_range(-0.4, 0.4)
		var tone := rng.randf()
		if roll > 0.45 or job.mask(c, 2) > 127.0 or absf(c.x) > job.half - 3.0 or absf(c.z) > job.half - 3.0:
			continue
		var wet := job.mask(c, 3) > 127.0
		if (wet and job.mask(c, 0) > 22.0) or (not wet and job.mask(c, 1) < 238.0):
			continue
		# (which way the bank falls to the water here: up the shore's ramp, down the depth's)
		var fall := Vector2(_edge(job, c + Vector3(1.5, 0, 0)) - _edge(job, c - Vector3(1.5, 0, 0)), _edge(job, c + Vector3(0, 0, 1.5)) - _edge(job, c - Vector3(0, 0, 1.5)))
		if fall.length() < 1.0:
			continue
		var along := Vector2(-fall.y, fall.x).normalized()
		GroundClutter._add(job.shore_xf, job.shore_cd, LOG, c, atan2(-along.y, along.x) + skew, 0.0, Vector3(length, girth, girth),
			GroundClutter._vary(GroundClutter._pick(SNAG, tone), rng), rng)


## How far up out of the water p is, by the mask: rising up the bank, falling
## with the depth (only its slope matters: which way the bank runs).
static func _edge(job: Grass.ChunkJob, p: Vector3) -> float:
	return job.mask(p, 1) - 255.0 - job.mask(p, 0) * 2.0


## A pond's lilies: rafts of pads over the water a stride or so deep, clear
## of the bank's reeds and of the deep middle, a flower among every dozen.
static func _lilies(job: Grass.ChunkJob, rng: RandomNumberGenerator, origin: Vector3, thin: float) -> void:
	var mid := origin + Vector3(Grass.CHUNK * 0.5, 0, Grass.CHUNK * 0.5)
	for pond: Vector3 in job.ponds:
		var reach := pond.y * 1.35
		if absf(mid.x - pond.x) > reach + Grass.CHUNK * 0.5 or absf(mid.z - pond.z) > reach + Grass.CHUNK * 0.5:
			continue
		for i in int(5200.0 * thin):
			var p := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
			var roll := rng.randf()
			var size := rng.randf_range(0.1, 0.24) * (1.0 + 0.5 * rng.randf() * rng.randf())
			var yaw := rng.randf() * TAU
			var tone := rng.randf()
			var young := rng.randf()
			var bloom := rng.randf()
			var d := Vector2(p.x - pond.x, p.z - pond.z).length()
			if d > reach or job.mask(p, 3) < 200.0:
				continue
			var depth := job.mask(p, 0)  # (255: three metres)
			if depth < 22.0 or depth > 112.0:
				continue
			var raft := job.noise.get_noise_2d(p.x * 1.3 + pond.x, p.z * 1.3 - pond.z) + 0.4 * job.noise.get_noise_2d(p.x * 5.0, p.z * 5.0)
			if roll > smoothstep(0.12, 0.38, raft) * 0.85:
				continue
			var col: Color = GroundClutter._pick(PAD, tone)
			if young > 0.86:
				col = col.lerp(PAD_YOUNG, 0.7)
				size *= 0.7
			col.a = tone
			var at := Vector3(p.x, WaterMap.LEVEL + 0.012 + 0.006 * tone, p.z)
			job.lily_xf[0].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(size, 1.0, size)), at))
			job.lily_cd[0].append(col)
			if bloom > 0.92 and young <= 0.86:
				var petal: Color = GroundClutter._pick(PETAL, bloom * 37.0)
				petal.a = tone
				var fs := size * rng.randf_range(0.4, 0.55)
				job.lily_xf[1].append(Transform3D(Basis(Vector3.UP, yaw * 3.0).scaled(Vector3(fs, fs, fs)), at + Vector3(size * 0.5 * cos(yaw), 0.01, size * 0.5 * sin(yaw))))
				job.lily_cd[1].append(petal)


## A beach: the tide's line of wrack, the storm's line above it, shingle in
## drifts on the wet sand and a few stones awash.
static func _beach(job: Grass.ChunkJob, rng: RandomNumberGenerator, origin: Vector3, thin: float) -> void:
	for i in int(7000.0 * thin):
		var p := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		var roll := rng.randf()
		var what := rng.randf()
		var r := rng.randf()
		var tone := rng.randf()
		var yaw := rng.randf() * TAU
		var tilt := rng.randf_range(-0.25, 0.25)
		var squash := rng.randf_range(0.4, 0.75)
		var long := rng.randf_range(0.7, 1.5)
		var shore := job.mask(p, 1)
		if shore < 8.0 or job.mask(p, 2) < 127.0 or absf(p.x) > job.half - 1.0 or absf(p.z) > job.half - 1.0:
			continue
		if job.mask(p, 3) > 127.0:
			# awash: a stone or two in the first of the water
			if job.mask(p, 0) < 30.0 and roll < 0.008:
				var sa := 0.06 + 0.16 * r * r
				GroundClutter._add(job.shore_xf, job.shore_cd, GroundClutter.LUMP, p, yaw, tilt, Vector3(sa, sa * squash, sa * long),
					GroundClutter._vary(GroundClutter._pick(COBBLE, tone), rng), rng)
			continue
		# how high the sand stands here above the sea (m)
		var above := lerpf(BEACH_TOP, BEACH_LIP, shore / 255.0)
		# (it lies thick along one stretch of the line, thin the next)
		var wander := wrack_wander(p.z)
		var thick := smoothstep(-0.25, 0.3, job.noise.get_noise_2d(p.x * 0.35 - 200.0, p.z * 0.35 + 70.0))
		var off := absf(above - WRACK - wander)
		var storm_off := absf(above - STORM - wander * 0.6)
		if off < 0.024 and roll < (1.0 - off / 0.024) * (0.5 + 0.5 * thick):
			if what < 0.66:
				# (a tangle of straps a hand or two across, the odd heap of it a pace)
				var sw := 0.18 + 0.36 * r * r + (0.4 if r > 0.93 else 0.0)
				GroundClutter._add(job.shore_xf, job.shore_cd, TANGLE, p, yaw, 0.0, Vector3(sw, 0.1 + 0.12 * r, sw * long),
					GroundClutter._vary(GroundClutter._pick(WEED, tone), rng), rng)
			elif what < 0.975:
				var ss := 0.035 + 0.06 * r
				GroundClutter._add(job.shore_xf, job.shore_cd, GroundClutter.LUMP, p, yaw, tilt, Vector3(ss, ss * squash, ss * long),
					GroundClutter._vary(GroundClutter._pick(SHELL if what < 0.82 else COBBLE, tone), rng), rng)
			else:
				_driftwood(job, rng, p, yaw, r, tone)
		elif storm_off < 0.012 and roll < (1.0 - storm_off / 0.012) * 0.22 * thick:
			if what < 0.7:
				var sd := 0.16 + 0.36 * r * r
				GroundClutter._add(job.shore_xf, job.shore_cd, TANGLE, p, yaw, 0.0, Vector3(sd, 0.06 + 0.06 * r, sd * long),
					GroundClutter._vary(GroundClutter._pick(DRY_WEED, tone), rng), rng)
			else:
				_driftwood(job, rng, p, yaw, r, tone)
		elif above < WRACK + wander - 0.045:
			# shingle on the wet sand, in the cusps the swash scallops out
			var drift := job.noise.get_noise_2d(p.x * 1.1 + 40.0, p.z * 1.1 - 610.0) + 0.5 * job.noise.get_noise_2d(p.x * 4.5, p.z * 4.5)
			if roll < smoothstep(0.25, 0.6, drift) * 0.12:
				for k in rng.randi_range(3, 9):
					var q := p + Vector3((rng.randf() - rng.randf()) * 0.6, 0, (rng.randf() - rng.randf()) * 0.6)
					var u := rng.randf()
					var sp := 0.035 + 0.1 * u * u
					var col: Color = GroundClutter._pick(COBBLE if rng.randf() < 0.8 else SHELL, rng.randf())
					if job.mask(q, 3) > 127.0 or job.mask(q, 1) < 100.0:
						continue
					# (wet from the last wave: dark, as the sand under them is)
					GroundClutter._add(job.shore_xf, job.shore_cd, GroundClutter.LUMP, q, rng.randf() * TAU, tilt, Vector3(sp, sp * squash, sp * long),
						GroundClutter._vary(col * 0.6, rng), rng)


## A length of driftwood: a spar or a branch stripped and bleached, lying
## more or less along the line the water left it on.
static func _driftwood(job: Grass.ChunkJob, rng: RandomNumberGenerator, p: Vector3, yaw: float, r: float, tone: float) -> void:
	var along := PI * 0.5 + (yaw / TAU - 0.5) * 1.1
	var thick := 0.05 + 0.07 * r
	GroundClutter._add(job.shore_xf, job.shore_cd, LOG, p, along, 0.04, Vector3(0.5 + 1.5 * r * r, thick, thick * 1.2),
		GroundClutter._vary(GroundClutter._pick(DRIFTWOOD, tone), rng), rng)


## The chunk's meshes (main thread). Nothing here casts a shadow: at a hand's
## height the contact shading gives them one already.
func add_nodes(grass: Grass, job: Grass.ChunkJob, nodes: Array) -> void:
	material.set_shader_parameter("deform_tex", grass.mat.get_shader_parameter("deform_tex"))
	material.set_shader_parameter("trench_mask", grass.mat.get_shader_parameter("trench_mask"))
	for i in job.shore_xf.size():
		var xf: Array = job.shore_xf[i]
		if xf.is_empty():
			continue
		var mesh: ArrayMesh = log_mesh if i == LOG else (tangle_mesh if i == TANGLE else grass.clutter.meshes[i])
		var node := grass._mm(mesh, material, xf, job.shore_cd[i], 150.0 if i == LOG else 120.0)
		node.extra_cull_margin = 0.5
		nodes.append(node)
	for i in job.lily_xf.size():
		var xf: Array = job.lily_xf[i]
		if not xf.is_empty():
			nodes.append(grass._mm(lily_meshes[i], lily_mat, xf, job.lily_cd[i], 170.0))


## A trunk a unit long along x and a unit through: not turned on a lathe (it
## tapers, bulges and is a little bent), its ends broken off, with the stub
## of a bough or two.
static func _log() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 30517
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(st, rng, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 0.5, 0.36)
	_limb(st, rng, Vector3(-0.12, 0.1, 0.1), Vector3(0.02, 0.5, 0.55), 0.2, 0.12)
	_limb(st, rng, Vector3(0.22, 0.05, -0.1), Vector3(0.36, 0.4, -0.42), 0.16, 0.1)
	st.generate_normals()
	return Mats.commit(st)


## A tangle of wrack a unit across, as the tide drops it: straps of weed
## thrown out from a heap every way, lying over one another on the sand, some
## forked, none straight.
static func _tangle() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 48211
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# (thrown down any way: three or four long straps one side, short ones the other, never a star)
	var lie := rng.randf() * TAU
	for frond in 9:
		var long := frond < 4
		var a := lie + (rng.randf_range(-0.9, 0.9) if long else rng.randf_range(1.2, TAU - 1.2))
		_strap(st, rng, Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.1), a, rng.randf_range(0.34, 0.55) if long else rng.randf_range(0.12, 0.3),
			rng.randf_range(0.06, 0.11), frond % 3 == 0)
	st.generate_normals()
	return Mats.commit(st)


## One strap of weed from p along heading a: a ribbon that wanders, humps
## where it lies over another and comes down to a point (and may fork).
static func _strap(st: SurfaceTool, rng: RandomNumberGenerator, p: Vector3, a: float, length: float, width: float, fork: bool) -> void:
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var steps := 4
	for i in steps + 1:
		var t := float(i) / steps
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * width * 0.5 * (1.0 - 0.8 * t * t)
		# (its foot in the heap, its end flat on the sand, a hump between)
		var lift := Vector3(0, (0.35 if i == 0 else rng.randf_range(0.05, 0.45) * (1.0 - t)) - 0.04, 0)
		# (never dead flat across: one edge curls up)
		left.append(p + side + lift + Vector3(0, rng.randf_range(0.0, 0.1), 0))
		right.append(p - side + lift)
		if fork and i == 2:
			_strap(st, rng, p, a + (0.7 if rng.randf() < 0.5 else -0.7), length * 0.5, width * 0.8, false)
		a += rng.randf_range(-0.55, 0.55)
		p += Vector3(cos(a), 0, sin(a)) * length / steps
	for i in steps:
		for tri: Array in [[left[i], right[i], left[i + 1]], [left[i + 1], right[i], right[i + 1]]]:
			var t0: Vector3 = tri[0]
			var t1: Vector3 = tri[1]
			var t2: Vector3 = tri[2]
			# (seen from above, whichever way the ribbon turned)
			if (t1 - t0).cross(t2 - t0).y > 0.0:
				var swap := t1
				t1 = t2
				t2 = swap
			st.add_vertex(t0)
			st.add_vertex(t1)
			st.add_vertex(t2)


## A length of wood from a to b (radius r0 to r1), seven-sided, in four rings.
static func _limb(st: SurfaceTool, rng: RandomNumberGenerator, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	var axis := (b - a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var rings: Array = []
	for ring in 4:
		var t := ring / 3.0
		var centre := a.lerp(b, t) + (u * rng.randf_range(-0.05, 0.05) + v * rng.randf_range(-0.05, 0.05)) * r0
		var radius := lerpf(r0, r1, t) * rng.randf_range(0.85, 1.1)
		var points: Array[Vector3] = []
		for k in 7:
			var ang := TAU * k / 7.0
			points.append(centre + (u * cos(ang) + v * sin(ang)) * radius * rng.randf_range(0.9, 1.08))
		rings.append(points)
	for ring in 3:
		for k in 7:
			var k1 := (k + 1) % 7
			var p00: Vector3 = rings[ring][k]
			var p01: Vector3 = rings[ring][k1]
			var p10: Vector3 = rings[ring + 1][k]
			var p11: Vector3 = rings[ring + 1][k1]
			for p: Vector3 in [p00, p10, p01, p01, p10, p11]:
				st.add_vertex(p)
	# (the broken ends)
	for cap: Array in [[rings[0], a, false], [rings[3], b, true]]:
		var ring_points: Array = cap[0]
		for k in 7:
			var k1 := (k + 1) % 7
			var tri: Array = [cap[1], ring_points[k1], ring_points[k]] if cap[2] else [cap[1], ring_points[k], ring_points[k1]]
			for p: Vector3 in tri:
				st.add_vertex(p)


## A lily pad a unit across: a disc with the notch its stalk leaves, lying
## flat (UV: where on the pad, from its middle).
static func _pad() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77102
	var rim: Array[Vector3] = []
	var steps := 11
	for i in steps + 1:
		# (all the way round but for a wedge a sixth of a turn wide)
		var a := 0.26 + (TAU - 0.52) * float(i) / steps
		rim.append(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.93, 1.0))
	for i in steps:
		for v: Vector3 in [Vector3.ZERO, rim[i + 1], rim[i]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)
	return Mats.commit(st)


## A water lily's flower a unit across: two whorls of pointed petals cupped
## round its middle (UV.y: 0 at the heart, 1 at a petal's tip; UV.x 5, which
## no pad's is, tells the shader it's a flower).
static func _flower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for whorl in 2:
		var petals := 8 if whorl == 0 else 6
		var reach := 0.5 if whorl == 0 else 0.3
		var lift := 0.16 if whorl == 0 else 0.34
		for i in petals:
			var a := TAU * (float(i) + 0.5 * whorl) / petals
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-out.z, 0, out.x) * 0.13
			var foot := out * 0.06
			var belly := out * reach * 0.55 + Vector3(0, lift * 0.5, 0)
			var tip := out * reach + Vector3(0, lift, 0)
			var points := [foot, belly - side, belly + side, tip]
			var up := [0.0, 0.5, 0.5, 1.0]
			for index: int in [0, 2, 1, 1, 2, 3]:
				st.set_normal((Vector3.UP + out * 0.5).normalized())
				st.set_uv(Vector2(5.0, up[index]))
				st.add_vertex(points[index])
	return Mats.commit(st)


const LILY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
global uniform float water_time;
global uniform float rain_wet;
global uniform float snow_cover;
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 tint;
varying float rnd;
varying vec2 at;
varying float up;
varying float flower;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tint = INSTANCE_CUSTOM.rgb;
	rnd = INSTANCE_CUSTOM.a;
	at = UV;
	up = UV.y;
	flower = step(2.0, UV.x);
	// afloat: each rocks a little on what ripples a pond has, in its own time
	float t = water_time * (0.9 + rnd * 0.6) + o.x * 1.7 + o.z * 2.3;
	VERTEX.y += (sin(t) * VERTEX.x + cos(t * 0.8) * VERTEX.z) * 0.018;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = tint;
	float gloss = 0.0;
	if (flower < 0.5) {
		// a pad: paler veins fanning from where the stalk joins, the rim
		// browning, the whole leaf waxy enough to throw the sun back
		float r = length(at);
		float vein = smoothstep(0.86, 1.0, abs(sin(atan(at.y, at.x) * 6.5 + rnd * 6.0))) * smoothstep(0.08, 0.5, r) * (1.0 - smoothstep(0.7, 1.0, r));
		col *= 0.85 + 0.3 * rnd;
		col = mix(col, col * 1.7 + vec3(0.01, 0.014, 0.0), vein * 0.5);
		col = mix(col, vec3(0.075, 0.055, 0.03), smoothstep(0.86, 1.0, r) * (0.3 + 0.5 * rnd));
		gloss = 1.0;
	} else {
		// a flower: its petals paling to the tip, yellow at the heart
		col = mix(vec3(0.75, 0.55, 0.08), col, smoothstep(0.05, 0.45, up));
		col *= 0.8 + 0.25 * up;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	col *= 1.0 - rain_wet * 0.2;
	if (snow_cover > 0.0) {
		col = mix(col, vec3(0.78, 0.8, 0.85), snow_cover * 0.8);
	}
	if (OUTPUT_IS_SRGB) {
		col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col));
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.8, mix(0.32, 0.2, rain_wet), gloss);
	SPECULAR = mix(0.3, 0.6, gloss);
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""
