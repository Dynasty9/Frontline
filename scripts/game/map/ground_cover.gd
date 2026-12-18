## What grows where: the biome, how much grass a place carries and how damp a
## meadow is, as the ground shader works them out (Atmosphere.biome_at,
## grass_amount, meadow_moisture ask them of the live images).
##
## These lookups are static and take what they read, so that Grass can place a
## chunk's plants on a worker thread from its own copies (Grass.ChunkJob) while
## the main thread asks the same of the live ones. Lines two threads run at once
## keep to typed values and never divide whole numbers (AGENTS.md, Worker threads).
class_name GroundCover
extends RefCounted


static func biome_of(img: Image, p: Vector3) -> float:
	return img.get_pixel(posmod(floori(p.x + MapDims.BIOME * 0.5), img.get_width()), posmod(floori(p.z + MapDims.BIOME * 0.5), img.get_height())).r


static func grass_amount_of(landform: Landform, slopes: PackedFloat32Array, biome: Image, p: Vector3) -> float:
	var habitat := 1.0
	if landform.peak > 1.0:
		var height := landform.height(p)
		var peak := landform.peak
		habitat *= 1.0 - smoothstep(peak * 0.36, peak * 0.52, height)
		# (TerrainMap.slope_at)
		var slope := 0.0
		if not slopes.is_empty():
			slope = slopes[clampi(floori(p.z + TerrainMap.H), 0, TerrainMap.N - 1) * TerrainMap.N + clampi(floori(p.x + TerrainMap.H), 0, TerrainMap.N - 1)]
		habitat *= 1.0 - smoothstep(0.25, 0.5, slope)
	return (1.0 - smoothstep(0.62, 0.74, biome_of(biome, p))) * habitat


## The ground shader's meadow_moisture() on the CPU, for the grass clumps: 0 a
## dry crest, 1 a damp hollow or river bank. Before the surface is baked, 0.5.
static func moisture_of(surface: Image, detail: Image, landform: Landform, toward: Vector3, p: Vector3) -> float:
	if surface == null or detail == null:
		return 0.5
	var size := surface.get_width()
	var s := _bilinear(surface, (p.x + MapDims.HALF) / MapDims.SIZE * size - 0.5, (p.z + MapDims.HALF) / MapDims.SIZE * size - 0.5, false)
	var hollow := clampf((s.g - 0.5) * 5.0, -1.0, 1.0)
	var damp := smoothstep(0.04, 0.5, s.a)
	var gx := (landform.height(p + Vector3.RIGHT) - landform.height(p - Vector3.RIGHT)) * 0.5
	var gz := (landform.height(p + Vector3.BACK) - landform.height(p - Vector3.BACK)) * 0.5
	var normal := Vector3(-gx, 1.0, -gz).normalized()
	var toward_sun := Vector2(toward.x, toward.z)
	var sunward := Vector2(normal.x, normal.z).dot(toward_sun / maxf(toward_sun.length(), 0.001))
	var warp := Vector2(detail_of(detail, p.x / 5000.0, p.z / 5000.0), detail_of(detail, p.x / 5000.0 + 0.43, p.z / 5000.0 + 0.43))
	var q := Vector2(p.x, p.z) + (warp - Vector2(0.5, 0.5)) * 260.0
	var soil := detail_of(detail, q.x / 1900.0 + 0.27, q.y / 1900.0 + 0.27) * 0.65 + detail_of(detail, q.x / 560.0 + 0.61, q.y / 560.0 + 0.61) * 0.35
	var thin := smoothstep(10.0, 55.0, landform.height(p)) * 0.35
	return clampf(0.62 + hollow * 0.32 + damp * 0.42 - sunward * 1.5 - Vector2(gx, gz).length() * 0.2 + (soil - 0.5) * 1.3 - thin, 0.0, 1.0)


## The shader's repeating detail noise at a UV, filtered as a texture is.
static func detail_of(img: Image, u: float, v: float) -> float:
	var w := img.get_width()
	return _bilinear(img, u * w - 0.5, v * w - 0.5, true).r


static func _bilinear(img: Image, x: float, y: float, wrapped: bool) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := floori(x)
	var y0 := floori(y)
	var fx := x - x0
	var fy := y - y0
	var x1 := x0 + 1
	var y1 := y0 + 1
	if wrapped:
		x0 = posmod(x0, w)
		x1 = posmod(x1, w)
		y0 = posmod(y0, h)
		y1 = posmod(y1, h)
	else:
		x0 = clampi(x0, 0, w - 1)
		x1 = clampi(x1, 0, w - 1)
		y0 = clampi(y0, 0, h - 1)
		y1 = clampi(y1, 0, h - 1)
	return img.get_pixel(x0, y0).lerp(img.get_pixel(x1, y0), fx).lerp(img.get_pixel(x0, y1).lerp(img.get_pixel(x1, y1), fx), fy)
