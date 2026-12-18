## The country beyond the map: surveyed Alpine ridge groups composed round the
## battle, or lowland swells, hills and a ridge round a level field, baked once
## into a heights + drainage image the ground's shader and the far woods read
## (Atmosphere._make_noise makes it on a worker).
class_name BackdropCountry
extends RefCounted


## Surveyed ridge groups are composed around the battle with gaps between their massifs.
static func backdrop_image(seed_value: int) -> Image:
	var Forms: Resource = preload("res://assets/terrain/surveyed_alps.res")
	var names := ["mont_blanc", "matterhorn", "jungfrau"]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1907
	var massifs: Array[Dictionary] = []
	var count := rng.randi_range(5, 7)
	var phase := rng.randf() * TAU
	for i in count:
		var angle := phase + float(i) * TAU / count + rng.randf_range(-0.15, 0.15)
		var radius := rng.randf_range(700.0, 1100.0)
		var direction := Vector2(cos(angle), sin(angle))
		var reach := (MapDims.HALF + rng.randf_range(650.0, 1050.0)) / maxf(absf(direction.x), absf(direction.y))
		massifs.append({"center": direction * reach, "radius": radius, "angle": rng.randf() * TAU,
			"height": rng.randf_range(240.0, 370.0), "data": Forms.get_meta(names[rng.randi_range(0, 2)])})
	# Lower overlapping ranges close the horizon without joining the main peaks into a wall.
	for i in 10:
		var angle := phase + (float(i) + 0.5) * TAU / 10.0
		var direction := Vector2(cos(angle), sin(angle))
		var reach := (MapDims.HALF + 1450.0) / maxf(absf(direction.x), absf(direction.y))
		massifs.append({"center": direction * reach, "radius": rng.randf_range(600.0, 950.0), "angle": rng.randf() * TAU,
			"height": rng.randf_range(100.0, 190.0), "data": Forms.get_meta(names[rng.randi_range(0, 2)])})
	var noise := FastNoiseLite.new()
	noise.seed = seed_value + 1907
	noise.frequency = 0.025
	var values := PackedFloat32Array()
	values.resize(512 * 512)
	var span := MapDims.SIZE + 3600.0
	var origin := Vector2.ONE * (MapDims.HALF + 1800.0)
	# Touch only each stamp's footprint, rather than testing every mountain at every pixel.
	for massif: Dictionary in massifs:
		var center: Vector2 = massif.center
		var radius: float = massif.radius
		var angle: float = massif.angle
		var amplitude: float = massif.height
		var data: PackedFloat32Array = massif.data
		var lo := Vector2i(((center - Vector2.ONE * radius + origin) / span * 512.0).floor()).clamp(Vector2i.ZERO, Vector2i(511, 511))
		var hi := Vector2i(((center + Vector2.ONE * radius + origin) / span * 512.0).ceil()).clamp(Vector2i.ZERO, Vector2i(511, 511))
		for z in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var p := (Vector2(x, z) + Vector2.ONE * 0.5) / 512.0 * span - origin
				var q := ((p - center) / radius).rotated(angle)
				if q.length_squared() >= 1.0:
					continue
				var uv := (q * 0.5 + Vector2.ONE * 0.5) * 511.0
				var sx := int(uv.x)
				var sz := int(uv.y)
				var h := lerpf(lerpf(data[sz * 512 + sx], data[sz * 512 + sx + 1], uv.x - sx),
					lerpf(data[(sz + 1) * 512 + sx], data[(sz + 1) * 512 + sx + 1], uv.x - sx), uv.y - sz) * amplitude
				values[z * 512 + x] += h * h * h * h
	for z in 512:
		for x in 512:
			var h := clampf((pow(values[z * 512 + x], 0.25) + (noise.get_noise_2d(x, z) * 0.5 + 0.5) * 18.0) / 440.0, 0.0, 1.0)
			# Invert the shader's elevation curve to preserve the surveyed ridge profiles.
			var curved := pow(h, 1.0 / 2.2)
			values[z * 512 + x] = 0.18 + 0.70 * (0.5 - sin(asin(1.0 - 2.0 * curved) / 3.0))
	var img := Image.create_from_data(512, 512, false, Image.FORMAT_RF, values.to_byte_array())
	var catchment: Image = img.duplicate()
	catchment.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var elevations := catchment.get_data().to_float32_array()
	for i in elevations.size():
		elevations[i] = pow(smoothstep(0.18, 0.88, elevations[i]), 2.2) * 440.0
	return _with_drainage(values, elevations)


## Lowland country round a level field (see backdrop() in BACKDROP_HEIGHT): low
## swells past the boundary, a belt of hills behind them, a ridge against the sky,
## each layer taller and broader than the one in front, as a lowland horizon is
## built. The heights (metres / LOWLAND_SPAN) are baked here once, so the ground's
## shader reads one texel for them as it does for the mountains.
## `rise_scale`: how tall the hills and the ridge stand (a fen's horizon is lower).
static func lowland_image(seed_value: int, rise_scale := 1.0) -> Image:
	var layers: Array[FastNoiseLite] = []
	for i in 4:
		var noise := FastNoiseLite.new()
		noise.seed = seed_value + 2311 + i * 97
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
		noise.frequency = [1.0 / 260.0, 1.0 / 620.0, 1.0 / 900.0, 1.0 / 1500.0][i]
		layers.append(noise)
	# A second octave on the ridge so its crest line breaks into tops and saddles.
	layers[2].fractal_type = FastNoiseLite.FRACTAL_FBM
	layers[2].fractal_octaves = 3
	var span := MapDims.SIZE + 3600.0
	var elevations := PackedFloat32Array()
	elevations.resize(256 * 256)
	for z in 256:
		for x in 256:
			var p := (Vector2(x, z) + Vector2.ONE * 0.5) / 256.0 * span - Vector2.ONE * (MapDims.HALF + 1800.0)
			var edge := maxf(absf(p.x), absf(p.y)) - MapDims.HALF
			if edge <= 0.0:
				continue
			var rise := smoothstep(-0.4, 0.5, layers[3].get_noise_2d(p.x, p.y))
			var swell := (layers[0].get_noise_2d(p.x, p.y) * 0.5 + 0.5) * 9.0 * smoothstep(20.0, 260.0, edge)
			var hills := smoothstep(-0.4, 0.75, layers[1].get_noise_2d(p.x, p.y)) * 48.0 * lerpf(0.7, 1.3, rise) * smoothstep(120.0, 650.0, edge)
			var crest := 1.0 - absf(layers[2].get_noise_2d(p.x, p.y))
			var ridge := crest * crest * lerpf(50.0, 115.0, rise) * smoothstep(550.0, 1150.0, edge)
			elevations[z * 256 + x] = swell + (hills + ridge) * rise_scale
	var fine := Image.create_from_data(256, 256, false, Image.FORMAT_RF, elevations.to_byte_array())
	fine.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	var values := fine.get_data().to_float32_array()
	for i in values.size():
		values[i] /= LOWLAND_SPAN
	return _with_drainage(values, elevations)


## How tall the lowland's heights can run (m): its texels hold height / this.
const LOWLAND_SPAN := 200.0


## The scenery's map: heights (0..1) in red, and in green how much water drains
## through each place (from `elevations`, 256 x 256 metres), so the woods can climb its gullies.
static func _with_drainage(values: PackedFloat32Array, elevations: PackedFloat32Array) -> Image:
	var drainage := Landform.bake_drainage(elevations, 256, 4.0)
	var catchment := Image.create_from_data(256, 256, false, Image.FORMAT_RF, drainage.to_byte_array())
	catchment.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	drainage = catchment.get_data().to_float32_array()
	var packed := PackedFloat32Array()
	packed.resize(values.size() * 2)
	for i in values.size():
		packed[i * 2] = values[i]
		packed[i * 2 + 1] = drainage[i]
	var img := Image.create_from_data(512, 512, false, Image.FORMAT_RGF, packed.to_byte_array())
	img.generate_mipmaps()
	return img
