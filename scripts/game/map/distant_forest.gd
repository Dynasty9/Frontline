class_name DistantForest
extends Node3D
## Only scenery beyond the playable boundary: two triangles per distant tree.

const CELL := 256.0
const SPACING := 5.0
var tree_count := 0
var coverage: Image
var material: ShaderMaterial
static var _atlas: Texture2DArray

static func atlas_texture() -> Texture2DArray:
	if _atlas == null:
		var images: Array[Image] = []
		if _atlas_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_atlas_task)
			_atlas_task = -1
			images = _atlas_slot[0]
		else:
			images = _atlas_images()
		_atlas = Texture2DArray.new()
		var error := _atlas.create_from_images(images)
		assert(error == OK, "Distant tree atlas layers must share size and mipmaps")
	return _atlas


## The atlas's layers: the impostor sheet cut into tiles, their edges bled
## and mipmapped (a fifth of a second, or more, of the frame the woods came
## in, the first battle): the menu has them made on a worker (warm_atlas).
static var _atlas_task := -1
static var _atlas_slot: Array = [[] as Array[Image]]


static func _atlas_images() -> Array[Image]:
	return _atlas_images_of(_atlas_source())


## The impostor sheet, read back (on the main thread).
static func _atlas_source() -> Image:
	return (load("res://assets/foliage/fir_impostor.png") as Texture2D).get_image()


## (the menu, a frame at a time) True once the atlas is made.
static func warm_atlas() -> bool:
	if _atlas != null:
		return true
	if OS.has_feature("nothreads"):
		atlas_texture()
		return true
	if _atlas_task < 0:
		# (read back here, on the main thread; the cutting goes to the worker)
		var source := _atlas_source()
		var slot := _atlas_slot
		_atlas_task = WorkerThreadPool.add_task(func() -> void: slot[0] = DistantForest._atlas_images_of(source), false, "Distant tree atlas")
		return false
	if not WorkerThreadPool.is_task_completed(_atlas_task):
		return false
	atlas_texture()
	return true


static func _atlas_images_of(source: Image) -> Array[Image]:
	if source.is_compressed():
		source.decompress()
	var images: Array[Image] = []
	for row in 5:
		for column in 4:
			var tile := source.get_region(Rect2i(column * 256, row * 256, 256, 256))
			tile.fix_alpha_edges()
			tile.generate_mipmaps()
			images.append(tile)
	return images


## `lowland`: the farmland round a map with no mountains, where the woods stand
## back from the boundary behind a ragged edge rather than one straight line.
static func coverage_image(seed_value: int, reach: float, lowland := false) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	# Broad, ragged stands: seen edge-on from across the valley, small round patches
	# foreshorten into thin parallel stripes.
	noise.frequency = 0.003
	noise.domain_warp_enabled = true
	noise.domain_warp_amplitude = 180.0
	noise.domain_warp_frequency = 0.004
	var clearing := FastNoiseLite.new()
	clearing.seed = seed_value + 3
	clearing.frequency = 0.0045
	var img := Image.create(256, 256, false, Image.FORMAT_R8)
	for z in 256:
		for x in 256:
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) / 256.0 * reach * 2.0 - Vector2.ONE * reach
			var edge := maxf(absf(p.x), absf(p.y)) - MapDims.HALF
			var density := smoothstep(-0.06, 0.18, noise.get_noise_2d(p.x, p.y))
			var start := 48.0
			if lowland:
				# (fields first: the woods begin anywhere from a stone's throw to half a
				# kilometre out, so their near edge wanders like a real wood's)
				start += 420.0 * clampf(clearing.get_noise_2d(p.x, p.y) * 0.8 + 0.5, 0.0, 1.0)
			density *= smoothstep(start, start + 32.0, edge) * (1.0 - smoothstep(1300.0, 1370.0, edge))
			img.set_pixel(x, z, Color(density, 0, 0))
	return img

## Where every tree beyond the map stands, worked out apart from the nodes
## that draw them: a million places tried for a few tens of thousands of
## trees, most of a second of nothing but arithmetic on the seed. So a battle
## that is loading does it on a worker (plant_later) while the main thread
## builds what only it can, and setup() takes the result.
class Planting:
	var seed_value := 0
	var reach := 0.0
	var lowland := false
	var amount := 1.0  # how much of the country is wooded, against the valley's (Biomes.DISTANT_WOODS)
	var coverage: Image
	## The cells trees stand in run from `base` along each axis, `width` of them
	## a side; `counts` is how many trees each holds, row by row, and `buffer`
	## every tree's sixteen numbers (a MultiMesh's own layout: its place, then
	## the four the shader tells trees apart by), a cell's trees together, the
	## cells in order.
	var base := 0
	var width := 0
	var counts := PackedInt32Array()
	var buffer := PackedFloat32Array()
	var task := -1

	func plant() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		coverage = DistantForest.coverage_image(seed_value, reach, lowland)
		var fields := DistantForest._field_pattern(seed_value) if lowland else {}
		base = floori(-reach / DistantForest.CELL)
		width = floori(reach / DistantForest.CELL) - base + 1
		counts.resize(width * width)
		counts.fill(0)
		# every tree in the order it was found, and the cell it fell in
		var found := PackedFloat32Array()
		var cell_of := PackedInt32Array()
		var n := ceili(reach * 2.0 / DistantForest.SPACING)
		for z in n:
			for x in n:
				# (as single-precision vectors, the sums the trees have always been
				# placed by: a tree on the very edge of a stand stays where it was)
				var p := Vector3(-reach + (x + rng.randf()) * DistantForest.SPACING, 0, -reach + (z + rng.randf()) * DistantForest.SPACING)
				var edge := maxf(absf(p.x), absf(p.z)) - MapDims.HALF
				var uv := (Vector2(p.x, p.z) + Vector2.ONE * reach) / (reach * 2.0)
				var density := coverage.get_pixel(clampi(int(uv.x * 256.0), 0, 255), clampi(int(uv.y * 256.0), 0, 255)).r
				if lowland:
					density = maxf(density, DistantForest._hedge(fields, Vector2(p.x, p.z), edge))
				if edge < 48.0 or edge > 1370.0 or rng.randf() >= density * amount:
					continue
				var px := p.x
				var pz := p.z
				var cx := floori(px / DistantForest.CELL)
				var cz := floori(pz / DistantForest.CELL)
				var cell := (cz - base) * width + (cx - base)
				counts[cell] += 1
				cell_of.append(cell)
				found.append(px - float(cx) * DistantForest.CELL)
				found.append(pz - float(cz) * DistantForest.CELL)
				found.append(rng.randf_range(0.7, 1.25))
				found.append(rng.randf())
				found.append(rng.randf())
				found.append(rng.randf())
		# (gathered by cell, each cell's trees still in the order they were found)
		var next := PackedInt32Array()
		next.resize(counts.size())
		var at := 0
		for i in counts.size():
			next[i] = at
			at += counts[i]
		buffer.resize(at * 16)
		buffer.fill(0.0)
		for i in cell_of.size():
			var o := next[cell_of[i]] * 16
			next[cell_of[i]] += 1
			var f := i * 6
			buffer[o] = 1.0
			buffer[o + 3] = found[f]
			buffer[o + 5] = 1.0
			buffer[o + 10] = 1.0
			buffer[o + 11] = found[f + 1]
			buffer[o + 12] = found[f + 2]
			buffer[o + 13] = found[f + 3]
			buffer[o + 14] = found[f + 4]
			buffer[o + 15] = found[f + 5]

	func done() -> bool:
		return task < 0 or WorkerThreadPool.is_task_completed(task)

	func finish() -> void:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1


## The planting for that map (its seed, and whether it has mountains), begun
## on a worker: hand it to setup() once it's done().
static func plant_later(map_seed: int, lowland: bool, amount := 1.0) -> Planting:
	var planting := _planting(map_seed, lowland, amount)
	if OS.has_feature("web"):
		planting.plant()  # (no threads in a browser)
	else:
		planting.task = WorkerThreadPool.add_task(planting.plant, false, "Planting the far woods")
	return planting


static func _planting(map_seed: int, lowland: bool, amount := 1.0) -> Planting:
	var planting := Planting.new()
	planting.amount = amount
	planting.seed_value = map_seed * 7919
	planting.reach = MapDims.HALF + 1400.0
	planting.lowland = lowland
	return planting


func setup(atmo: Atmosphere, planted: Planting = null) -> void:
	material = ShaderMaterial.new()
	material.shader = CloudShadow.make(MapDims.shader(SHADER.replace("// BACKDROP_HEIGHT", Atmosphere.BACKDROP_HEIGHT)), CloudShadow.OWN_LIGHT)
	material.set_shader_parameter("backdrop_tex", atmo.backdrop_tex)
	if atmo.water_view:
		material.set_shader_parameter("river_tips", atmo.water_view.river_tips)
	material.set_shader_parameter("sea_x", atmo.ground_mat.get_shader_parameter("sea_x"))
	material.set_shader_parameter("scenery_coast_phase", atmo.ground_mat.get_shader_parameter("scenery_coast_phase"))
	material.set_shader_parameter("snow_line", atmo.snow_line())
	material.set_shader_parameter("atlas", atlas_texture())
	var air: Variant = atmo.ground_mat.get_shader_parameter("terrain_air")
	set_air(atmo.ground_mat.get_shader_parameter("air_color"), float(air) if air != null else 0.0)
	if planted == null:
		planted = _planting(int(atmo.world.settings.get("seed", 1)), atmo.snow_line() >= 9999.0, Biomes.distant_woods(atmo.world.settings))
		planted.plant()
	planted.finish()
	coverage = planted.coverage
	atmo.ground_mat.set_shader_parameter("forest_cover", ImageTexture.create_from_image(coverage))
	var quad := QuadMesh.new()
	quad.size = Vector2(16, 16)
	var at := 0
	for cell in planted.counts.size():
		var count := planted.counts[cell]
		if count == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = count
		mm.buffer = planted.buffer.slice(at * 16, (at + count) * 16)
		at += count
		mm.custom_aabb = AABB(Vector3(-16, -5, -16), Vector3(CELL + 32, 470, CELL + 32))
		var mesh := MultiMeshInstance3D.new()
		mesh.multimesh = mm
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var row := floori(float(cell) / float(planted.width))
		mesh.position = Vector3((cell - row * planted.width + planted.base) * CELL, 0, (row + planted.base) * CELL)
		add_child(mesh)
		tree_count += count
	apply_settings()

## The lowland's field boundaries: a grid of fields turned to the seed's own
## angle, each side a little longer or shorter, so the hedgerows between them
## read from across the plain as broken tree lines receding toward the hills.
static func _field_pattern(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 61
	var gaps := FastNoiseLite.new()
	gaps.seed = seed_value + 67
	gaps.frequency = 0.012
	return {"turn": rng.randf() * TAU, "size": Vector2(rng.randf_range(120.0, 170.0), rng.randf_range(90.0, 140.0)), "gaps": gaps}


## How likely a tree stands at `p` along a hedgerow (0 off one, or in a gap).
static func _hedge(fields: Dictionary, p: Vector2, edge: float) -> float:
	if edge > 900.0:
		return 0.0  # (past this the hedges are a haze on the land, not trees)
	var size: Vector2 = fields.size
	var q := p.rotated(float(fields.turn))
	var dx := absf(fposmod(q.x, size.x) - size.x * 0.5)
	var dz := absf(fposmod(q.y, size.y) - size.y * 0.5)
	var off := minf(size.x * 0.5 - dx, size.y * 0.5 - dz)
	if off > 3.5:
		return 0.0
	var gap := (fields.gaps as FastNoiseLite).get_noise_2d(p.x, p.y)
	return smoothstep(-0.15, 0.1, gap) * 0.7 * smoothstep(48.0, 110.0, edge) * (1.0 - smoothstep(600.0, 900.0, edge))


## The ground's distance haze, so far stands fade with the slopes they grow on.
func set_air(color: Variant, density: float) -> void:
	if material:
		if color != null:
			material.set_shader_parameter("air_color", color)
		material.set_shader_parameter("terrain_air", density)


func apply_settings() -> void:
	visible = int(Settings.get_v("lod")) >= 1
	var shadows := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if int(Settings.get_v("shadows")) >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for chunk: MultiMeshInstance3D in get_children():
		chunk.cast_shadow = shadows

func set_lighting(bake: Texture2D, toward_sun: Vector3) -> void:
	if material:
		material.set_shader_parameter("scenery_bake", bake)
		material.set_shader_parameter("sun_direction", toward_sun)

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2DArray atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D backdrop_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D scenery_bake : hint_default_white, filter_linear, repeat_disable;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sea_x = 1000000000.0;
uniform float snow_line = 100.0;
uniform float terrain_air = 0.0;
uniform float air_max = 0.48;  // (the most of it there can be: Atmosphere.RAIN_VEIL_MAX)
uniform float air_inside = 0.0;  // (1: the map's own far ground too, past 500 m: the rain after dark)
uniform vec3 air_color : source_color = vec3(0.5, 0.6, 0.7);
global uniform float snow_cover;  // (Atmosphere._snow_tick)
varying float shade;
varying float haze;
varying vec3 frames;
varying vec2 lighting;
varying float flip;
varying float tone;
// CLOUD_SHADOW
#ifdef CLOUD_ON
varying float cloud_v;  // the sunlight the clouds let through at the tree
#endif
// BACKDROP_HEIGHT
void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float h = backdrop(center.xz);
	float slope = length(vec2(backdrop(center.xz + vec2(16,0)) - backdrop(center.xz - vec2(16,0)), backdrop(center.xz + vec2(0,16)) - backdrop(center.xz - vec2(0,16)))) / 32.0;
	float size = INSTANCE_CUSTOM.r;
	// Bare cliff faces and the alpine treeline stay open.
	float habitat = forest_habitat(center.xz, h, slope);
	if (habitat < INSTANCE_CUSTOM.b) { size = 0.0; }
	size *= mix(0.65, 1.0, habitat);
	center.y = h;
	lighting = textureLod(scenery_bake, (center.xz + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0), 0.0).rb;
#ifdef CLOUD_ON
	cloud_v = cloud_sun(center);
#endif
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	// The image is captured around the physical crown centre at every elevation.
	// (one bake of a handful of firs, made a whole forest: each tree drawn
	// mirrored or not, a little taller or squatter, a shade of green its own)
	float draw2 = fract(INSTANCE_CUSTOM.g * 7.13 + INSTANCE_CUSTOM.a * 3.71);
	flip = step(0.5, draw2);
	float stretch = 0.86 + 0.3 * fract(draw2 * 5.3);
	tone = fract(draw2 * 11.7);
	center.y += 7.2 * size * stretch;
	vec3 point = center + right * VERTEX.x * size + up * VERTEX.y * size * stretch;
	vec3 toward_camera = normalize(INV_VIEW_MATRIX[3].xyz - center);
	float elevation = clamp(atan(toward_camera.y, length(toward_camera.xz)) / (PI * 0.125), 0.0, 4.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = point;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float tile = floor(INSTANCE_CUSTOM.g * 3.99);
	frames = vec3(floor(elevation) * 4.0 + tile, min(floor(elevation) + 1.0, 4.0) * 4.0 + tile, fract(elevation));
	shade = 0.65 + INSTANCE_CUSTOM.a * 0.30;
	// The same thin air the ground beneath fades into (Atmosphere's ground shader),
	// or every distant stand reads as a dark stipple on pale, hazed slopes.
	float optical_depth = max(0.0, distance(CAMERA_POSITION_WORLD, center) - 500.0) * terrain_air;
	haze = min(air_max, 1.0 - exp(-optical_depth * exp(-max(center.y, 0.0) / 520.0)));
	haze *= max(smoothstep(__MAP_HALF__, __MAP_HALF__ + 200.0, max(abs(center.x), abs(center.z))), air_inside);
}
void fragment() {
	vec2 uv = vec2(mix(UV.x, 1.0 - UV.x, flip), UV.y);
	vec4 low = texture(atlas, vec3(uv, frames.x));
	vec4 high = texture(atlas, vec3(uv, frames.y));
	if (OUTPUT_IS_SRGB) {
		low.rgb = mix(low.rgb / 12.92, pow((low.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), low.rgb));
		high.rgb = mix(high.rgb / 12.92, pow((high.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), high.rgb));
	}
	float alpha = mix(low.a, high.a, frames.z);
	vec4 leaf = vec4(mix(low.rgb * low.a, high.rgb * high.a, frames.z) / max(alpha, 0.001), alpha);
	// in snow the far woods are dark firs frosted white on their upper boughs
	if (snow_cover > 0.0) {
		float lit = dot(leaf.rgb, vec3(0.2126, 0.7152, 0.0722));
		float snowed = snow_cover * smoothstep(0.02, 0.09, lit + (0.6 - UV.y) * 0.05) * mix(0.35, 0.75, smoothstep(0.7, 0.2, UV.y));
		leaf.rgb = mix(leaf.rgb, vec3(0.75, 0.78, 0.84) / (shade * 0.65), snowed * 0.7);
	}
	leaf.rgb *= mix(vec3(0.9, 0.98, 1.04), vec3(1.1, 1.04, 0.84), tone);
	ALBEDO = leaf.rgb * shade * 0.65 * (1.0 - haze);
	EMISSION = air_color * haze * 0.65;
	if (OUTPUT_IS_SRGB) {
		ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
	}
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.26;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = lighting.r;
	// CLOUD_FRAGMENT cloud_v
}
void light() {
	float shadow = 1.0;
	if (LIGHT_IS_DIRECTIONAL && dot(LIGHT, normalize((VIEW_MATRIX * vec4(sun_direction, 0.0)).xyz)) > 0.95) {
		shadow = lighting.g;
	}
#ifdef CLOUD_ON
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		shadow *= cloud_v;
	}
#endif
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI * shadow;
}
"""
