class_name GroundClutter
extends RefCounted
## The litter of a fought-over countryside, small enough to step over and too
## small to hide behind: chips of brick and plaster and broken slates at the
## foot of every house (heaped where a house has fallen in), stones fallen out
## of the field walls, split boards and scrap round the military's buildings
## and the wrecks, and clods and pebbles over bare and churned soil. Seen from
## a commander's height it is what tells a lived-in, shelled landscape from a
## lawn.
##
## Pure set dressing: placed on each client from what it already has (the
## structures, the roads, the ground), deterministic from the map's seed, and
## never touching movement, cover or sight. It rides on Grass's chunks: place()
## runs on Grass's worker with the chunk's plants, add_nodes() makes one
## MultiMesh per shape on the main thread, and the chunk's lifetime and its
## Grass setting (off: none) are the grass's.
##
## (The ground's own marks, the wheel tracks round the fields and the water in
## the hollows, are the ground shader's: Atmosphere.GROUND_SHADER.)

## What a structure sheds round its foot: which debris, how many clumps a metre
## of wall, and how far out it falls.
enum { MASONRY, RUIN, FIELDSTONE, MILITARY, SCRAP }
const SOURCES := {
	"floor": MASONRY, "house_wall": MASONRY, "tall_wall": MASONRY, "concrete_wall": MASONRY, "church": MASONRY,
	"rubble": RUIN, "low_wall": FIELDSTONE,
	"fob": MILITARY, "barracks": MILITARY, "factory": MILITARY, "depot": MILITARY, "research": MILITARY,
	"medic_tent": MILITARY, "bunker": MILITARY, "ammo_cache": MILITARY, "watchtower": MILITARY,
	"wreck": SCRAP,
}
const RATE := [0.4, 0.9, 0.8, 0.2, 0.7]  # clumps a metre of footprint edge
const FALL := [1.6, 2.6, 0.9, 2.0, 2.2]  # metres out from the foot

## Pieces as the shader draws them (linear colours).
const BRICK := [Color(0.13, 0.045, 0.027), Color(0.16, 0.068, 0.04), Color(0.1, 0.04, 0.027)]
const PLASTER := [Color(0.25, 0.225, 0.185), Color(0.21, 0.2, 0.175), Color(0.28, 0.26, 0.22)]
const CONCRETE := [Color(0.16, 0.16, 0.15), Color(0.2, 0.19, 0.175)]
const SLATE := [Color(0.06, 0.06, 0.065), Color(0.17, 0.07, 0.045)]  # (slate, clay tile)
const STONE := [Color(0.11, 0.105, 0.095), Color(0.16, 0.15, 0.13), Color(0.085, 0.08, 0.075), Color(0.18, 0.168, 0.145)]
const TIMBER := [Color(0.09, 0.07, 0.05), Color(0.12, 0.1, 0.078)]
const RUST := [Color(0.08, 0.035, 0.018), Color(0.032, 0.031, 0.03), Color(0.06, 0.045, 0.032)]
const SOIL := [Color(0.12, 0.096, 0.068), Color(0.155, 0.124, 0.088), Color(0.06, 0.047, 0.033)]  # (dried pale on top, or still dark and wet)

const LUMP := 0  # (the meshes: an irregular stone or clod)
const BLOCK := 1  # (a box broken off square: brick, slab, board, sheet)
const ROAD_CUT := 0.36  # biome road nearness past which it's carriageway (3 m in from ROAD_REACH)

var meshes: Array[ArrayMesh] = []
var material: ShaderMaterial


func setup() -> void:
	meshes = [_lump(), _block()]
	material = ShaderMaterial.new()
	material.shader = CloudShadow.make(MapDims.shader(SHADER))


## What sheds debris round a chunk (main thread, from the world's index): the
## footprint of each structure whose middle is in it, as [middle, half size,
## yaw, SOURCES kind, a number of its own], and every footprint nearby, which
## nothing may land inside.
static func sources_near(world: Variant, cell: Vector2i) -> Array:
	var origin := Vector3(cell.x * Grass.CHUNK, 0, cell.y * Grass.CHUNK)
	var out := []
	for st: Variant in world.structures_near(origin + Vector3(16, 0, 16), 40.0):
		var source := _source(st)
		if not source.is_empty():
			out.append(source)
	return out


## A structure as a source of debris: [middle, half size, yaw, kind, tone]
## (tone: a number of its own, 0..1, for what it's built of), or [] if it sheds none.
static func _source(st: Variant) -> Array:
	if st.gone or not SOURCES.has(st.skind):
		return []
	var kind: int = SOURCES[st.skind]
	if st.skind == StructureKind.LOW_WALL and st.variant % 3 == 1:
		return []  # a hedge: it drops leaves, not stones
	if st.skind == StructureKind.FLOOR and st.variant == 1:
		kind = RUIN  # a house that's fallen in
	var foot: Vector2 = st.foot
	if st.skind == StructureKind.RUBBLE:
		foot *= 0.6
	var p: Vector3 = st.position
	var tone := float(absi(hash(Vector2i(roundi(p.x * 4.0), roundi(p.z * 4.0)))) & 1023) / 1024.0
	return [Vector2(p.x, p.z), foot, float(st.yaw), kind, tone]


## Every source's apron, for the ground (main thread): a house's walls lie on
## its floor's edge, so the floor stands for them.
static func aprons(world: Variant) -> Array:
	var out := []
	for st: Variant in world.structures:
		if st.skind == StructureKind.HOUSE_WALL:
			continue
		var source := _source(st)
		if not source.is_empty():
			out.append(source)
	return out


## What each kind spreads over the ground round its foot (the ground shader
## draws it: Atmosphere.GROUND_SHADER's debris): how thick at the foot, and how
## many metres out. Plaster dust and grit under a house's eaves; a fallen
## house's spill of broken brick; the stones at a field wall's foot; the
## trampled, dug-over earth round a post; the wreckage round a burnt-out car.
const APRON := [[0.4, 1.3], [1.0, 3.4], [0.55, 0.8], [0.7, 3.2], [0.8, 2.8]]


## Paints the aprons into the wear map (RGBA, a texel a metre: green how much
## debris, blue what it is: 0 brick, 85 plaster and concrete, 170 stone, 255
## earth). On Grass's worker (BlockedJob): typed, shifts, no whole-number division.
static func paint(sources: Array, wear: PackedByteArray) -> void:
	var n := MapDims.N
	var h := n >> 1
	for s: Array in sources:
		var c: Vector2 = s[0]
		var half: Vector2 = s[1]
		var yaw: float = s[2]
		var kind: int = s[3]
		var tone: float = s[4]
		var apron: Array = APRON[kind]
		var strength: float = apron[0]
		var reach: float = apron[1]
		var what := 255
		if kind == MASONRY or kind == RUIN:
			var walls := int(tone * 3.0)
			what = 85 if walls == 0 else (0 if walls == 1 else 170)
		elif kind == FIELDSTONE:
			what = 170
		var r := half.length() + reach
		var a0 := Vector2(cos(yaw), -sin(yaw))
		var a1 := Vector2(sin(yaw), cos(yaw))
		for z in range(maxi(0, floori(c.y - r) + h), mini(n, floori(c.y + r) + h + 1)):
			for x in range(maxi(0, floori(c.x - r) + h), mini(n, floori(c.x + r) + h + 1)):
				var d := Vector2(float(x - h) + 0.5 - c.x, float(z - h) + 0.5 - c.y)
				var beyond := Vector2(maxf(absf(d.dot(a0)) - half.x, 0.0), maxf(absf(d.dot(a1)) - half.y, 0.0)).length()
				if beyond >= reach:
					continue
				var v := int(strength * pow(1.0 - beyond / reach, 1.5) * 255.0)
				var at := (z * n + x) << 2
				if v > wear[at + 1]:
					wear[at + 1] = v
					wear[at + 2] = what


## The chunk's debris, on Grass's worker (from the job's own copies only).
static func place(job: Grass.ChunkJob) -> void:
	var cell := job.cell
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + job.seed + 40213
	var xf := [[], []]
	var cd := [[], []]
	var thin := 0.5 if job.level == 1 else 1.0
	for s: Array in job.clutter:
		var c: Vector2 = s[0]
		if floori(c.x / Grass.CHUNK) != cell.x or floori(c.y / Grass.CHUNK) != cell.y:
			continue  # (the chunk its middle is in places it)
		var half: Vector2 = s[1]
		var yaw: float = s[2]
		var kind: int = s[3]
		var tone: float = s[4]
		var b := Basis(Vector3.UP, yaw)
		var edge := 4.0 * (half.x + half.y)
		var rate: float = RATE[kind]
		var clumps := int(edge * rate * thin + rng.randf())
		for k in clumps:
			# a place along the foot, all the way round; what falls off a wall
			# lands mostly close in under it, a little flung further
			var t := rng.randf() * edge
			var local := Vector3.ZERO
			var out := Vector3.ZERO
			if t < 2.0 * half.x:
				local = Vector3(t - half.x, 0, half.y)
				out = Vector3(0, 0, 1)
			elif t < 2.0 * (half.x + half.y):
				local = Vector3(half.x, 0, t - 2.0 * half.x - half.y)
				out = Vector3(1, 0, 0)
			elif t < 2.0 * (2.0 * half.x + half.y):
				local = Vector3(t - 2.0 * half.x - 2.0 * half.y - half.x, 0, -half.y)
				out = Vector3(0, 0, -1)
			else:
				local = Vector3(-half.x, 0, t - 4.0 * half.x - 2.0 * half.y - half.y)
				out = Vector3(-1, 0, 0)
			var reach: float = FALL[kind]
			var centre := Vector3(c.x, 0, c.y) + b * (local + out * (0.12 + reach * rng.randf() * rng.randf()))
			var pieces := rng.randi_range(2, 6) if kind != FIELDSTONE else rng.randi_range(2, 5)
			var spread := 0.35 + 0.3 * rng.randf()
			for i in pieces:
				var q := centre + Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
				_piece(job, rng, xf, cd, q, kind, tone)
	# Clods, pebbles and the odd stone over bare and churned soil, thicker
	# where it's barest. Not sown evenly: they lie in drifts and nests where a
	# plough or a boot turned them up or the rain washed them together, bare
	# ground between, and mostly grit, with now and then a stone the size of
	# a fist.
	var origin := Vector3(cell.x * Grass.CHUNK, 0, cell.y * Grass.CHUNK)
	for i in int(400.0 * thin):
		var c := origin + Vector3(rng.randf() * Grass.CHUNK, 0, rng.randf() * Grass.CHUNK)
		var drift := job.noise.get_noise_2d(c.x * 2.3, c.z * 2.3)
		var n := int(rng.randf_range(1.0, 8.0) * clampf(0.6 + drift * 1.5, 0.25, 1.8))
		var spread := rng.randf_range(0.15, 1.1)
		var stony := rng.randf()
		for k in n:
			# (the draws first, so a piece that can't lie here leaves the rest as they were)
			var p := c + Vector3((rng.randf() - rng.randf()) * spread, 0, (rng.randf() - rng.randf()) * spread)
			var roll := rng.randf()
			var stone := rng.randf() < stony * 0.7
			var r := rng.randf()
			var tone := rng.randf()
			var yaw := rng.randf() * TAU
			var tilt := rng.randf_range(-0.35, 0.35)
			var squash := rng.randf_range(0.4, 0.75)
			var long := rng.randf_range(0.65, 1.35)
			if absf(p.x) > job.half - 1.0 or absf(p.z) > job.half - 1.0 or job.is_blocked(p):
				continue
			var bare := 1.0 - job.amount(p) * job.amount(p)
			if roll > bare * 0.85 + job.debris(p) * 0.4 or job.road_near(p) > 0.05:
				continue
			var col := _pick(STONE if stone else SOIL, tone)
			var size := 0.05 + (0.3 if stone else 0.22) * r * r
			_add(xf, cd, LUMP, p, yaw, tilt, Vector3(size, size * squash, size * long), _vary(col, rng), rng)
	job.clutter_xf = xf
	job.clutter_cd = cd


## One piece of the kind's debris at q, if q is somewhere it can lie: not
## inside a building or a wall, not out on a road's carriageway, not in water.
static func _piece(job: Grass.ChunkJob, rng: RandomNumberGenerator, xf: Array, cd: Array, q: Vector3, kind: int, tone: float) -> void:
	# (the draws first, so a piece that can't lie here leaves the next ones as they were)
	var roll := rng.randf()
	var yaw := rng.randf() * TAU
	var tilt := rng.randf_range(-0.45, 0.45)
	var a := rng.randf()
	var bsize := rng.randf()
	if absf(q.x) > job.half - 1.0 or absf(q.z) > job.half - 1.0 or job.road_near(q) > ROAD_CUT:
		return
	if _in_footprint(job.clutter, q):
		return
	var size := Vector3.ONE
	var col := Color()
	var mesh := BLOCK
	match kind:
		MASONRY, RUIN:
			# a house's walls are brick or stone under their render; the roof's
			# slates come down too
			var walls := int(tone * 3.0)
			if roll < 0.4:
				col = _pick(BRICK, tone * 7.0) if walls != 2 else _pick(STONE, tone * 7.0)
				size = Vector3(0.22, 0.07, 0.11) * lerpf(0.6, 1.0, bsize)
				if walls == 2:
					mesh = LUMP
					size = Vector3(0.2, 0.13, 0.17) * lerpf(0.7, 1.6, bsize)
			elif roll < 0.7:
				col = _pick(PLASTER, tone * 5.0) if walls == 0 else _pick(CONCRETE, tone * 5.0)
				size = Vector3(lerpf(0.12, 0.4, bsize), 0.035, lerpf(0.1, 0.3, a))
			elif roll < 0.78:
				col = _pick(SLATE, tone * 11.0)
				size = Vector3(0.24, 0.015, 0.16) * lerpf(0.5, 1.0, bsize)
			elif roll < 0.88 or (kind == RUIN and roll < 0.93):
				col = _pick(TIMBER, tone * 13.0)
				size = Vector3(lerpf(0.5, 1.6, bsize), 0.03, 0.12)
				if kind == RUIN and roll > 0.93:
					size = Vector3(lerpf(1.2, 2.4, bsize), 0.12, 0.14)  # a beam
			else:
				# a lump of wall, its bricks still mortared together
				col = _pick(BRICK, tone * 7.0) if walls == 1 else (_pick(PLASTER, tone * 5.0) if walls == 0 else _pick(STONE, tone * 3.0))
				size = Vector3(lerpf(0.3, 0.7, bsize), lerpf(0.15, 0.3, a), lerpf(0.25, 0.5, a))
		FIELDSTONE:
			col = _pick(STONE, tone + roll)
			mesh = LUMP
			size = Vector3(0.36, 0.22, 0.3) * lerpf(0.6, 1.5, bsize)
		MILITARY:
			if roll < 0.45:
				col = _pick(TIMBER, tone * 13.0)
				size = Vector3(lerpf(0.4, 1.3, bsize), 0.025, 0.1)  # broken pallet and crate boards
			elif roll < 0.7:
				col = RUST[1]
				size = Vector3(0.09, 0.02, 0.12)  # a dropped ammunition box lid, a ration tin
			else:
				col = SOIL[1]
				mesh = LUMP
				size = Vector3(0.18, 0.08, 0.16) * lerpf(0.7, 1.5, bsize)  # spoil the diggers threw out
		SCRAP:
			if roll < 0.55:
				col = _pick(RUST, roll * 6.0)
				size = Vector3(lerpf(0.15, 0.6, bsize), 0.012, lerpf(0.1, 0.35, a))  # torn panel
			elif roll < 0.8:
				col = Color(0.1, 0.11, 0.12) if roll < 0.7 else RUST[0]
				size = Vector3(0.08, 0.05, 0.1) * lerpf(0.7, 1.6, bsize)  # glass, bolts and lumps of the engine bay
			else:
				col = SOIL[0]
				mesh = LUMP
				size = Vector3(0.16, 0.07, 0.14)
	if mesh == BLOCK and size.y < 0.05:
		tilt *= 0.35  # (flat stuff lies flat)
	_add(xf, cd, mesh, q, yaw, tilt, size, _vary(col, rng), rng)


static func _add(xf: Array, cd: Array, mesh: int, q: Vector3, yaw: float, tilt: float, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(size)
	# (bedded into the soil a little, not balanced on it; y is above the ground,
	# which the shader adds: GroundClutter.SHADER)
	q.y = size.y * (0.5 - rng.randf_range(0.1, 0.3)) if mesh == BLOCK else size.y * 0.2
	xf[mesh].append(Transform3D(basis, q))
	cd[mesh].append(col)


## One of a palette, by the fraction of f.
static func _pick(palette: Array, f: float) -> Color:
	var i := mini(int((f - floorf(f)) * palette.size()), palette.size() - 1)
	return palette[i]


static func _vary(col: Color, rng: RandomNumberGenerator) -> Color:
	var k := rng.randf_range(0.8, 1.15)
	return Color(col.r * k, col.g * k, col.b * k, rng.randf())


static func _in_footprint(sources: Array, q: Vector3) -> bool:
	for s: Array in sources:
		var c: Vector2 = s[0]
		var half: Vector2 = s[1]
		var d := Vector2(q.x - c.x, q.z - c.y)
		if d.length_squared() > half.length_squared() + 0.5:
			continue
		var yaw: float = s[2]
		# (Defs.point_in_obb)
		if absf(d.dot(Vector2(cos(yaw), -sin(yaw)))) <= half.x + 0.05 and absf(d.dot(Vector2(sin(yaw), cos(yaw)))) <= half.y + 0.05:
			return true
	return false


## The chunk's meshes (main thread). They cast no shadows: at a hand's height
## a shadow is a few pixels the contact shading already gives them.
func add_nodes(grass: Grass, job: Grass.ChunkJob, nodes: Array) -> void:
	material.set_shader_parameter("deform_tex", grass.mat.get_shader_parameter("deform_tex"))
	material.set_shader_parameter("trench_mask", grass.mat.get_shader_parameter("trench_mask"))
	for i in job.clutter_xf.size():
		var xf: Array = job.clutter_xf[i]
		if xf.is_empty():
			continue
		var node := grass._mm(meshes[i], material, xf, job.clutter_cd[i], 90.0, &"Clutter")
		node.extra_cull_margin = 0.5
		nodes.append(node)


## An irregular stone a unit across, flatter than it is wide (an icosahedron
## pushed in and out; its normals smooth, so it reads as weathered).
static func _lump() -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var corners: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 91317
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in corners:
		var p := v.normalized() * rng.randf_range(0.38, 0.55)
		if p.y < 0.0:
			p.y *= 0.5  # (a flat bed)
		st.add_vertex(p)
	for i: Variant in faces:
		st.add_index(i)
	st.generate_normals()
	return MeshArrays.commit(st)


## A unit box with its corners knocked off unevenly.
static func _block() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 44021
	var c: Array[Vector3] = []
	for i in 8:
		var p := Vector3(0.5 if i & 1 else -0.5, 0.5 if i & 2 else -0.5, 0.5 if i & 4 else -0.5)
		c.append(p * rng.randf_range(0.86, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for quad: Array in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		var a: Vector3 = c[quad[0]]
		var b: Vector3 = c[quad[1]]
		var d: Vector3 = c[quad[2]]
		var e: Vector3 = c[quad[3]]
		var n := (d - a).cross(b - a).normalized()
		if n.dot((a + b + d + e) * 0.25) < 0.0:
			n = -n
			var swap := b
			b = e
			e = swap
		for p: Vector3 in [a, d, b, a, e, d]:
			st.set_normal(n)
			st.add_vertex(p)
	return MeshArrays.commit(st)


const SHADER := """
shader_type spatial;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
#endif
global uniform float rain_wet;  // (Atmosphere._wet_tick)
// (Waterside's stones and drift: the water's level, by which they're wet; none for the rest)
uniform float water_level = -1000.0;
global uniform float snow_cover;
// TERRAIN_TEXTURE_HELPER
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 tint;
varying float grit;
varying float low;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 at = (o.xz + __MAP_HALF__) / __MAP_SIZE__;
	float here = terrain_height(deform_tex, at);
	// gone where a shell has dug the ground out from under it, or a trench has
	// (a river's bed is dug out of the ground too, and its stones lie in it)
	bool dug = water_level < -900.0 && here - terrain_geology(deform_tex, at) < -0.12;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	dug = dug || texture(trench_mask, at).r > 0.5;
#endif
	// (no two alike: each piece's corners pushed in or out by its own hash,
	// the faces left flat, so a pebble is knobbly and a brick knocked about)
	float knock = fract(sin(dot(VERTEX * 7.1 + INSTANCE_CUSTOM.a * 31.0, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	VERTEX *= 0.8 + 0.4 * knock;
	if (dug) {
		VERTEX *= 0.0;
	}
	low = VERTEX.y + 0.5;
	// on the ground as it is now (the transform's y is its height above it)
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, here, 0.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = INSTANCE_CUSTOM.rgb;
	grit = INSTANCE_CUSTOM.a;
}

float clutter_noise(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	// chipped and dirty: grains a couple of centimetres across, darker toward
	// the soil it lies in
	float speck = clutter_noise(wpos * 48.0 + grit * 17.0);
	vec3 col = tint * (0.82 + 0.3 * speck) * mix(0.7, 1.0, smoothstep(0.0, 0.7, low));
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));  // (faceted: broken, not polished)
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// (the top dried and dusted paler than the sides, which keeps a clod
	// apart from the soil it lies on)
	col *= 0.85 + 0.35 * smoothstep(0.3, 0.9, up.y);
	col *= 1.0 - rain_wet * 0.35;
	float lapped = 0.0;
	if (water_level > -900.0) {
		// by the water a stone is wet and dark to a hand's breadth above it,
		// and slimed green below
		float over = wpos.y - water_level;
		lapped = 1.0 - smoothstep(0.02, 0.14, over);
		col *= mix(1.0, 0.5, lapped * (1.0 - rain_wet * 0.5));
		col = mix(col, vec3(0.028, 0.042, 0.02), smoothstep(0.0, -0.3, over) * 0.55);
	}
	if (snow_cover > 0.0) {
		col = mix(col, vec3(0.78, 0.8, 0.85), snow_cover * smoothstep(0.35, 0.8, up.y));
	}
	if (OUTPUT_IS_SRGB) {
		col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col));
	}
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.9, 0.5, rain_wet), 0.28, lapped);
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.6, low));
	AO_LIGHT_AFFECT = 0.4;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""
