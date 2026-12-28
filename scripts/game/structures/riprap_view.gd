class_name RipRapView
extends Node3D
## (view) The banks' rip rap (RipRap): angular quarry stone tipped down the
## bank from above the flood line to a couple of metres out under the water,
## the biggest blocks at the toe where the current works hardest, grey and
## ochre, darker and weed-stained where the water laps them. Twenty thousand
## stones on a battle's map in a few dozen draw calls: a MultiMesh for each of
## three scanned shapes in each 64 m square, each stone its own size,
## turn and shade.
##
## Laid out once the water and the ground are (Atmosphere.build_water), the
## same on every peer from the same patches. Each stone sits on the ground as
## it is now (the shader reads the ground's heights, so a shell hole in the
## bank takes its stones down with it).

const CHUNK := 64.0
const STEP := 0.4  # (m between stones: they lie touching, a layer two deep in places)
const VIS := 460.0  # past this the bank's own colour carries it
## How high a bridge deck's underside lies at most (its top is WaterMap.deck_y,
## a slab half a metre and more thick under it): under a deck stones are laid
## only where they fit beneath this.
const UNDER_DECK := -0.6

## Stone as the shader draws it (linear): grey granite, ochre and buff
## limestone, a dark basalt, and now and then broken concrete off a site.
const PALETTE: Array[Color] = [Color(0.11, 0.11, 0.105), Color(0.14, 0.11, 0.07), Color(0.17, 0.15, 0.115), Color(0.065, 0.065, 0.062),
	Color(0.13, 0.125, 0.115), Color(0.155, 0.125, 0.085), Color(0.095, 0.09, 0.08)]
const CONCRETE := Color(0.19, 0.19, 0.18)

var material: ShaderMaterial
var stones := 0  # how many were laid


## A laying under way on a worker (build, with `later`): where each stone
## goes, worked out from the banks and the ground as they were when it began.
class Laying extends RefCounted:
	var rr: RipRap
	var tm: TerrainMap
	var water: WaterMap
	var base: PackedByteArray
	var solid: PackedByteArray
	var chunks := {}
	var task := -1

	func run() -> void:
		chunks = RipRapView.lay(rr, tm, water, base, solid)


var _laying: Laying
var _tm: TerrainMap
var _world: World
var _unlisted: Array = []  # squares not yet listed with the sun's reach: [their meshes, the box round them]


## Lays the stones of `rr` on `world`'s banks (again, if they were laid before).
## With `later` (a battle still loading) where they go is worked out on a
## worker and they're raised when that's done (warming says while it isn't):
## four tenths of a second of the loading screen it was, in one frame.
func build(world: Variant, rr: RipRap, deform_tex: Texture2DArray, later := false) -> void:
	_drop_laying()
	for c in get_children():
		c.queue_free()
	_unlisted.clear()
	stones = 0
	if rr == null or rr.is_empty():
		return
	if material == null:
		material = ShaderMaterial.new()
		material.shader = CloudShadow.make(MapDims.shader(SHADER))
		material.set_shader_parameter("stone_color", Pictures.of("res://assets/scans/stones_color.jpg"))
		material.set_shader_parameter("stone_surface", Pictures.of("res://assets/scans/stones_surface.png"))
	material.set_shader_parameter("deform_tex", deform_tex)
	material.set_shader_parameter("water_level", WaterMap.LEVEL)
	_tm = world.terrain
	_world = world
	if not later:
		_raise(lay(rr, _tm, world.water, _tm.base, _tm.solid))
		return
	# (the ground's kinds and what stands on it as they are now: the worker's
	# own, whatever is built on the ground meanwhile)
	_laying = Laying.new()
	_laying.rr = rr
	_laying.tm = _tm
	_laying.water = world.water
	_laying.base = _tm.base.duplicate()
	_laying.solid = _tm.solid.duplicate()
	_laying.task = ViewJobs.add(_laying.run, "Laying the rip rap")
	set_process(true)


## True while the stones are still being laid out on a worker.
func warming() -> bool:
	return _laying != null


func _ready() -> void:
	set_process(_laying != null or not _unlisted.is_empty())


func _process(_dt: float) -> void:
	if _laying == null:
		# (the banks may be laid before there's a camera to list them with)
		if _world.cam != null:
			for square: Array in _unlisted:
				_world.cam.sun_reach.watch(square[0], square[1])
			_unlisted.clear()
			set_process(false)
	elif ViewJobs.is_done(_laying.task):
		var chunks := _laying.chunks
		_drop_laying()
		_raise(chunks)


## A laying under way is waited out and let go (its stones aren't raised).
func _drop_laying() -> void:
	if _laying != null:
		ViewJobs.finish(_laying.task)
		_laying = null


func _exit_tree() -> void:
	_drop_laying()


## Where every stone of `rr` goes, by 64 m square: Vector2i -> [the stones'
## transforms for each shape, their colours for each shape]. `base` and
## `solid` are the ground's kinds and what stands on it (TerrainMap's). It
## touches nothing but what it's given and what it makes, so a worker may run
## it (Laying), one at a time.
static func lay(rr: RipRap, tm: TerrainMap, water: WaterMap, base: PackedByteArray, solid: PackedByteArray) -> Dictionary:
	var chunks := {}
	var seen := {}  # (the grid points already looked at: the patches overlap)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x5eed
	for pi in rr.centres.size():
		var c := rr.centres[pi]
		var r := rr.radii[pi]
		var heavy := 1.25 if rr.kinds[pi] == RipRap.HARBOUR else 1.0
		var gz0 := floori((c.z - r) / STEP)
		var gx0 := floori((c.x - r) / STEP)
		for gz in range(gz0, ceili((c.z + r) / STEP) + 1):
			for gx in range(gx0, ceili((c.x + r) / STEP) + 1):
				var key := Vector2i(gx, gz)
				if seen.has(key):
					continue
				# (the stone's own place in its square of the grid: from the
				# square, so it's the same whichever patch finds it first)
				var x := (gx + 0.15 + 0.7 * _hash01(gx, gz, 1)) * STEP
				var z := (gz + 0.15 + 0.7 * _hash01(gx, gz, 2)) * STEP
				if Vector2(x - c.x, z - c.z).length_squared() >= r * r:
					continue
				seen[key] = true
				var t := rr.at(x, z, pi)
				if t == INF:
					continue
				var p := Vector3(x, 0.0, z)
				if not Defs.in_map(p, 1.0):
					continue
				# Under a bridge the armour carries on: the abutment's slope is
				# stoned right under the deck, where the river squeezed past it
				# scours hardest. Here, as much as fits beneath the slab.
				var room := INF
				var under := water._in_bridge(x, z, 0.15)
				if under:
					room = UNDER_DECK - tm.deform_at(p)
					if room < 0.2:
						continue
				var i := tm.idx_of(p)
				if (base[i] == TerrainMap.ROAD and not under) or solid[i] > 0:
					continue
				_stone(chunks, rng, p, t, heavy, SHAPES, room)
	return chunks


## How many shapes of stone there are (see _raise).
const SHAPES := 3


static func stone(shape: int) -> ArrayMesh:
	return Res.alpine_stone([0, 2, 3][shape])


## The stones lay worked out, raised: a MultiMesh for each shape in each square.
func _raise(chunks: Dictionary) -> void:
	var meshes: Array[ArrayMesh] = [stone(0), stone(1), stone(2)]
	for ck: Vector2i in chunks:
		var parts: Array = chunks[ck]
		var square: Array[GeometryInstance3D] = []
		var bounds := AABB()
		for m in meshes.size():
			var xf: Array = parts[0][m]
			if xf.is_empty():
				continue
			var laid := _mm(meshes[m], xf, parts[1][m], _tm)
			add_child(laid)
			var box := laid.multimesh.custom_aabb
			bounds = box if square.is_empty() else bounds.merge(box)
			square.append(laid)
			stones += xf.size()
		_unlisted.append([square, bounds])
	set_process(true)
	if OS.has_environment("FL_DEBUG_WATER"):
		print("RIPRAP view: %d stones in %d squares" % [stones, chunks.size()])


## One stone at `p`, `t` metres in from the waterline: the big ones at the
## toe, in and under the water, smaller up the bank where they were tipped
## and rolled down; some lie a second layer over the gaps.
## (`room`: how far above the ground it may reach: under a bridge's deck.)
static func _stone(chunks: Dictionary, rng: RandomNumberGenerator, p: Vector3, t: float, heavy: float, kinds: int, room := INF) -> void:
	var toe := smoothstep(-2.5, 0.8, t)
	# (a stone's top stands some two thirds of its size above the ground)
	var s := minf(lerpf(0.45, 0.85, toe) * rng.randf_range(0.75, 1.25) * heavy, room / 0.7)
	var size := Vector3(s * rng.randf_range(0.85, 1.25), s * rng.randf_range(0.55, 0.8), s * rng.randf_range(0.75, 1.05)) * 0.5
	var orient := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.FORWARD, rng.randf_range(-0.3, 0.3))
	# (bedded in: a third of it under the stones and the silt round it; the
	# odd one sits up on the others)
	var lift := size.y * (0.35 if rng.randf() < 0.8 else 0.85)
	var col: Color = CONCRETE if rng.randf() < 0.06 else PALETTE[rng.randi() % PALETTE.size()]
	var k := rng.randf_range(0.8, 1.18)
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not chunks.has(key):
		var xs: Array = []
		var cs: Array = []
		for m in kinds:
			xs.append([])
			cs.append([])
		chunks[key] = [xs, cs]
	var m := rng.randi() % kinds
	chunks[key][0][m].append(Transform3D(orient * Basis.from_scale(size), Vector3(p.x, lift, p.z)))
	chunks[key][1][m].append(Color(col.r * k, col.g * k, col.b * k, rng.randf()))


static func _hash01(x: int, z: int, k: int) -> float:
	return float(hash(Vector3i(x, z, k)) & 0xffff) / 65535.0


func _mm(mesh: Mesh, xf: Array, cd: Array, tm: TerrainMap) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = xf.size()
	var low := INF
	var high := -INF
	var bounds := AABB((xf[0] as Transform3D).origin, Vector3.ZERO)
	var widest := 0.0
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		bounds = bounds.expand((xf[i] as Transform3D).origin)
		var size := (xf[i] as Transform3D).basis.get_scale()
		widest = maxf(widest, maxf(size.x, size.z))
		mm.set_instance_custom_data(i, cd[i])
		var y: float = tm.deform_at(xf[i].origin)
		low = minf(low, y)
		high = maxf(high, y)
	# (worked out here: asked of the renderer, the frame waits for the answer.
	# A corner lies up to 1.1 from its stone's middle)
	bounds = bounds.grow(widest * 1.3)
	# (the transforms hold the height above the ground, which the shader adds)
	bounds.position.y += low - 2.0
	bounds.size.y += high - low + 4.0
	mm.custom_aabb = bounds
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	# (the scanned stone's mesh is two metres across and each is laid at a
	# fraction of that, but the renderer reckons how far off a lighter version
	# is in the mesh's own metres and knows nothing of a copy's scale: told the
	# biggest stone's size, the square steps down, in the picture and in the
	# sun's shadow, at the distance a stone that size should; SandbagWalls)
	mi.lod_bias = widest if widest > 0.0 else 1.0
	mi.visibility_range_end = VIS
	mi.visibility_range_end_margin = 30.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return mi


const SHADER := """
shader_type spatial;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stone_surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float water_level = -0.45;
global uniform float rain_wet;  // (Atmosphere._wet_tick)
global uniform float snow_cover;
// TERRAIN_TEXTURE_HELPER
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 tint;
varying float grit;
varying float low;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float here = terrain_height(deform_tex, (o.xz + __MAP_HALF__) / __MAP_SIZE__);
	low = VERTEX.y;
	// on the ground as it is now (the transform's y is its height above it)
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, here, 0.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = INSTANCE_CUSTOM.rgb;
	grit = INSTANCE_CUSTOM.a;
}

float rr_noise(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	// the stone's own skin, brought to its colour (the pictures' middling one,
	// paler by the light their tops catch, is the vec3 it is divided by); a blotch or two of lichen on the dry tops
	float blot = rr_noise(wpos * 3.1 + grit * 7.0);
	vec3 col = tint * texture(stone_color, UV).rgb / vec3(0.339, 0.313, 0.269);
	vec4 skin = texture(stone_surface, UV);
	vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
	vec2 tx = dFdx(vec2(UV.x, -UV.y)); vec2 ty = dFdy(vec2(UV.x, -UV.y));
	vec3 px = cross(dy, NORMAL); vec3 py = cross(NORMAL, dx);
	vec3 t = px * tx.x + py * ty.x;
	vec3 b = px * tx.y + py * ty.y;
	float len = max(dot(t, t), dot(b, b));
	if (len > 0.0) {
		// (turned over where the screen's y runs down: the sign puts it right)
		float side = sign(dot(dx, px)) / sqrt(len);
		vec3 n = skin.rgb * 2.0 - 1.0;
		NORMAL = normalize(mat3(t * side, b * side, NORMAL) * n);
	}
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	col *= 0.82 + 0.3 * smoothstep(0.2, 0.9, up.y);
	// the gaps between: the shade of the stones round it and the silt in them
	col *= mix(0.55, 1.0, smoothstep(-0.25, 0.35, low));
	float above = wpos.y - water_level;
	// up out of the water's reach: pale and dry, a little lichen
	col = mix(col, col * vec3(1.05, 1.08, 0.86) + vec3(0.02, 0.022, 0.012), step(0.86, blot) * smoothstep(0.8, 1.4, above) * smoothstep(0.4, 0.9, up.y));
	// the band the water rises and falls over: dark with wet, green-brown
	// with weed and a skin of silt, and darker still below the surface
	float wet = 1.0 - smoothstep(0.08, 0.55, above);
	col = mix(col, col * 0.52 * vec3(0.92, 1.0, 0.78) + vec3(0.012, 0.016, 0.006), wet);
	float weed = smoothstep(0.22, 0.02, above) * smoothstep(-0.45, -0.05, above) * (0.45 + 0.55 * blot);
	col = mix(col, vec3(0.045, 0.055, 0.022), weed * 0.6);
	col *= 1.0 - rain_wet * 0.3;
	if (snow_cover > 0.0) {
		col = mix(col, vec3(0.78, 0.8, 0.85), snow_cover * smoothstep(0.45, 0.85, up.y) * step(0.3, above));
	}
	if (OUTPUT_IS_SRGB) {
		col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col));
	}
	ALBEDO = col;
	// (wet stone is still rough: any smoother and a flat face turned to the
	// sun mirrors it, one white scrap among grey stones)
	ROUGHNESS = mix(max(skin.a, 0.75), 0.6, max(wet, rain_wet * 0.6));
	AO = mix(0.55, 1.0, smoothstep(-0.2, 0.3, low));
	AO_LIGHT_AFFECT = 0.4;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""
