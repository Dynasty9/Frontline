class_name Vfx
extends Node3D
## Baked, relightable blast volumes, GPU debris, short flashes and pooled
## particle trails. The fluid simulation stays offline; the battlefield only
## advances its animation and the sparse pieces thrown out of it.

const CLASSES := {
	"s": {"k": 0.55, "sp": 10, "fl": 0, "ab": 0},
	"m": {"k": 1.0, "sp": 18, "fl": 7, "ab": 7},
	"l": {"k": 1.9, "sp": 28, "fl": 16, "ab": 14},
}
const MAX_RIGS := {"s": 22, "m": 16, "l": 10}
const RIG_LIFE := 2.6
## Lingering plumes: [scale, column particles, column life, haze particles, haze life, seconds of emission]
const PLUMES := {"M": [1.0, 30, 13.0, 6, 16.0, 7.0], "L": [1.7, 52, 20.0, 10, 24.0, 16.0]}
const MAX_PLUMES := {"M": 8, "L": 6}
const SMALL_KINDS := ["dust", "smoke", "fire", "spark", "dirt_spurt", "brass", "water_spurt"]

## FL_DEBUG_SMOKE_HIDE: smoke screens not drawn (their shadows still are), for measuring.
static var _hide_screens := OS.has_environment("FL_DEBUG_SMOKE_HIDE")
## The browser build's renderer (OpenGL), which can't do everything Forward+ does.
static var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"

var world: World
var noise_tex: ImageTexture
var scorch_tex: ImageTexture
var smoke_mat: ShaderMaterial
var spray_mat: ShaderMaterial  # water thrown into the air: the smoke's puff broken into drops
var screen_volume_mat: ShaderMaterial
var flare_smoke_mat: ShaderMaterial
## Smoke and dust drawn from the baked simulations (flare_smoke.gdshader): a
## billowing cloud with real light and shade through it, rather than a round
## puff with noise on its edge. flare_smoke_mat plays the fuel bake (smoke of
## every kind: a fire's, a flare's, a smoke grenade's), dust_smoke_mat the
## dust bake (what a shot, a fall or a vehicle throws up off the ground). Each
## emitter tints it with its own colour ramp and picks its frames (baked()).
var dust_smoke_mat: ShaderMaterial
var dust_haze_mat: ShaderMaterial  # a vehicle's dust (DUST_HAZE_SHADER)
var blast_flame_mat: ShaderMaterial
var jet_flame_mat: ShaderMaterial  # (a cook-off's jet of burning propellant)
var fuel_flame_mat: ShaderMaterial  # (a burning vehicle's or spilt fuel's: tips burning off into soot)
var flash_mat: ShaderMaterial
var spark_mat: ShaderMaterial
var fleck_mat: ShaderMaterial  # (burning grass lifted off a grass fire: _grass_flecks)
var tracer_mat: ShaderMaterial
var wave_mat: ShaderMaterial
var fragment_light := Color(1.0, 0.95, 0.9)
var quad: QuadMesh
var blasts: BlastFlipbooks
var _rigs := {"s": [], "m": [], "l": []}
var _small := {}  # kind -> [array, index]
var _waves: Array = []  # [mi, t, size]
var _wave_pool: Array = []
var _tread_prints: MultiMesh
var _next_print := 0
var _decals: Array = []  # [decal, t, life, initial strength]
var _burners: Array = []  # [node, target, t, life]
var _plumes := {"M": [], "L": []}  # [node, t, emit seconds, life] - smoke that hangs over a strike
var _late_clods: Array = []  # [pos, size, t] clods that land once the debris comes down
var _rig_check_t := 0.0
var _rig_clock := 0.0


func _ready() -> void:
	quad = QuadMesh.new()
	quad.size = Vector2(1, 1)
	_make_textures()
	_make_materials()
	blasts = BlastFlipbooks.new()
	blasts.vfx = self
	add_child(blasts)
	var col := GPUParticlesCollisionBox3D.new()
	col.size = Vector3((MapDims.HALF + 132.0) * 2.0, 20, (MapDims.HALF + 132.0) * 2.0)
	col.position = Vector3(0, -10.0, 0)
	add_child(col)
	for kind: Variant in SMALL_KINDS:
		_small[kind] = [[], 0]
	for i in 8:
		var w := MeshInstance3D.new()
		w.mesh = Res.sphere(1.0, 20)
		w.material_override = wave_mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.visible = false
		add_child(w)
		_wave_pool.append(w)


## Draws every effect once out of sight (under the ground, inside the view) so
## shaders and particle programs compile during loading, not mid-battle.
func prewarm(at: Vector3) -> void:
	var p := at + Vector3(0, -30.0, 0)
	blasts.prewarm(p)
	for cls: String in ["s", "m", "l"]:
		var rig := _get_rig(cls)
		rig.global_position = p
		for key: Variant in rig.get_meta("layers"):
			_fire_layer(rig.get_meta("layers")[key], 1.0, 0.0)
	for kind: Variant in SMALL_KINDS:
		puff(kind, p)
	plume(p, 1.0)
	plume(p + Vector3(20, 0, 0), 2.4)
	var b := make_burner(1.0)
	# Shader warm-up is not a battlefield heat source: it must not thaw snow.
	_burners.erase(b)
	add_child(b)
	b.global_position = p
	burn_for(b, 1.0, 1.0)
	var ss := make_smoke_screen()
	add_child(ss)
	ss.global_position = p
	set_smoke_screen(ss, 3.0)
	var cm := MeshInstance3D.new()
	cm.mesh = Res.box(Vector3(1, 1, 1))
	cm.material_overlay = char_material()
	(cm.material_overlay as ShaderMaterial).set_shader_parameter("amount", 0.5)
	(cm.material_overlay as ShaderMaterial).set_shader_parameter("glow", 0.5)
	add_child(cm)
	cm.global_position = p
	var trail := make_trail()
	add_child(trail)
	trail.global_position = p
	var flare := make_flare_trail()
	add_child(flare)
	flare.global_position = p
	_shockwave(p, 1.0)
	scorch(p, 1.0)
	# hide everything again once compiled: the prewarm smoke would otherwise
	# drift up out of the ground as stray puffs
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		for cls: String in ["s", "m", "l"]:
			for r: Variant in _rigs[cls]:
				if r.has_meta("shown"):
					continue
				for key: Variant in r.get_meta("layers"):
					(r.get_meta("layers")[key] as GeometryInstance3D).visible = false
		for kind: Variant in SMALL_KINDS:
			for e: Variant in _small[kind][0]:
				(e as GeometryInstance3D).visible = false
		for cls: Variant in _plumes:
			for e: Variant in _plumes[cls]:
				e[1] = 9999.0
				for key: String in ["col", "haze"]:
					var ps: GeometryInstance3D = (e[0] as Node3D).get_meta(key)
					set_emitting(ps, false)
					ps.visible = false
		b.queue_free()
		ss.queue_free()
		cm.queue_free()
		trail.queue_free())
	get_tree().create_timer(0.6).timeout.connect(flare.queue_free)


# --- textures & materials ------------------------------------------------------

func _make_textures() -> void:
	var made := texture_images()
	noise_tex = ImageTexture.create_from_image(made.noise)
	scorch_tex = ImageTexture.create_from_image(made.scorch)
	ember_tex = ImageTexture.create_from_image(made.ember)
	ember_mask = ImageTexture.create_from_image(made.ember_mask)
	crater_tex = ImageTexture.create_from_image(made.crater)
	crater_nrm = ImageTexture.create_from_image(made.crater_nrm)


## The effects' own textures (noise, scorch, embers, craters), painted a
## pixel at a time in script: the same every battle, a fifth of a second and
## more of the frame a battle's view was set up in. Painted once and kept;
## the menu has them painted on a worker (warm_textures). Read only.
static var _images := {}
static var _images_task := -1
static var _images_slot: Array[Dictionary] = [{}]


static func texture_images() -> Dictionary:
	if _images.is_empty():
		if _images_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_images_task)
			_images_task = -1
			_images = _images_slot[0]
		else:
			_images = _paint_images()
	return _images


## (the menu, a frame at a time) True once the textures are painted.
static func warm_textures() -> bool:
	if not _images.is_empty():
		return true
	if OS.has_feature("nothreads"):
		texture_images()
		return true
	if _images_task < 0:
		var slot := _images_slot
		_images_task = WorkerThreadPool.add_task(func() -> void: slot[0] = Vfx._paint_images(), false, "Effects textures")
		return false
	if not WorkerThreadPool.is_task_completed(_images_task):
		return false
	texture_images()
	return true


static func _paint_images() -> Dictionary:
	var out := {}
	var sz := 256
	var a := FastNoiseLite.new()
	a.noise_type = FastNoiseLite.TYPE_PERLIN
	a.frequency = 0.02
	a.fractal_type = FastNoiseLite.FRACTAL_FBM
	a.fractal_octaves = 5
	var b := FastNoiseLite.new()
	b.noise_type = FastNoiseLite.TYPE_CELLULAR
	b.frequency = 0.03
	b.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	b.fractal_type = FastNoiseLite.FRACTAL_FBM
	b.fractal_octaves = 3
	var c := FastNoiseLite.new()
	c.noise_type = FastNoiseLite.TYPE_SIMPLEX
	c.frequency = 0.05
	c.fractal_type = FastNoiseLite.FRACTAL_FBM
	c.fractal_octaves = 4
	c.seed = 7
	var ia := a.get_seamless_image(sz, sz, false, false, 0.2, true)
	var ib := b.get_seamless_image(sz, sz, false, false, 0.2, true)
	var ic := c.get_seamless_image(sz, sz, false, false, 0.2, true)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in sz:
		for x in sz:
			img.set_pixel(x, y, Color(ia.get_pixel(x, y).r, 1.0 - ib.get_pixel(x, y).r, ic.get_pixel(x, y).r))
	img.generate_mipmaps()
	out["noise"] = img
	# scorch mark: dark centre, ragged edge, soot streaks
	var ss := 128
	var simg := Image.create(ss, ss, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.06
	n.fractal_octaves = 4
	for y in ss:
		for x in ss:
			var p := Vector2(x - ss * 0.5, y - ss * 0.5) / (ss * 0.5)
			var r := p.length()
			var ang := atan2(p.y, p.x)
			var streak := 0.5 + 0.5 * sin(ang * 9.0 + n.get_noise_2d(x * 0.5, y * 0.5) * 4.0)
			var edge := 0.62 + n.get_noise_2d(x, y) * 0.35 + streak * 0.12
			var al := clampf((edge - r) / 0.25, 0.0, 1.0)
			al *= 0.75 + 0.25 * (n.get_noise_2d(x * 3.0, y * 3.0) * 0.5 + 0.5)
			var cr := clampf(1.0 - r / 0.35, 0.0, 1.0)
			var v := 0.03 + 0.05 * (1.0 - al) + n.get_noise_2d(x * 4.0, y * 4.0) * 0.015
			simg.set_pixel(x, y, Color(v + 0.012, v + 0.008, v, al * (0.9 + cr * 0.1)))
	simg.generate_mipmaps()
	out["scorch"] = simg
	_paint_embers(out)
	_paint_craters(out)
	return out


var crater_tex: ImageTexture
var crater_nrm: ImageTexture
var _craters: Array = []
var _clods: MultiMeshInstance3D
var _clod_n := 0
const MAX_CLODS := 2400


## Crater decal: churned dark soil in a bowl with a raised, broken rim. The
## normal map gives the bowl its depth from above; the albedo darkens the
## exposed earth.
static func _paint_craters(out: Dictionary) -> void:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(n, n, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.frequency = 0.08
	fn.fractal_octaves = 4
	var hgt := PackedFloat32Array()
	hgt.resize(n * n)
	for y in n:
		for x in n:
			var p := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var nz := fn.get_noise_2d(x, y)
			var r := p.length() * (1.0 + nz * 0.12)
			var bowl := -(1.0 - clampf(r / 0.72, 0.0, 1.0) ** 2) * 0.9
			var rim := exp(-pow((r - 0.8) / 0.11, 2.0)) * 0.45
			hgt[y * n + x] = bowl + rim + nz * 0.08
	for y in n:
		for x in n:
			var p2 := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r2 := p2.length()
			var hx := hgt[y * n + mini(x + 1, n - 1)] - hgt[y * n + maxi(x - 1, 0)]
			var hy := hgt[mini(y + 1, n - 1) * n + x] - hgt[maxi(y - 1, 0) * n + x]
			var nv := Vector3(-hx * 3.0, -hy * 3.0, 1.0).normalized()
			nrm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
			var nz2 := fn.get_noise_2d(x * 2.0 + 50.0, y * 2.0)
			var inner := 1.0 - smoothstep(0.55, 0.8, r2)
			var a := clampf((1.0 - smoothstep(0.82, 1.0, r2 + nz2 * 0.15)), 0.0, 1.0)
			var v := lerpf(0.2, 0.11, inner) + nz2 * 0.03
			img.set_pixel(x, y, Color(v * 1.15, v * 0.95, v * 0.72, a * (0.75 + 0.25 * inner)))
	img.generate_mipmaps()
	nrm.generate_mipmaps()
	out["crater"] = img
	out["crater_nrm"] = nrm


## A permanent crater where a shell hit open ground, with clods of earth thrown around it.
func crater(p: Vector3, size: float) -> void:
	if world and world.terrain and world.terrain.deform_img:
		# the ground mesh is dug out by the terrain heights: just the thrown clods and the scorched grass
		_late_clods.append([p, size, 0.9 + 0.35 * size])
		if world.atmo and world.atmo.grass:
			world.atmo.grass.scar(p, 0.9 + 0.95 * size, 1.0)
		return
	var d := 1.4 + 1.5 * size
	var dc := Decal.new()
	dc.texture_albedo = crater_tex
	dc.texture_normal = crater_nrm
	dc.size = Vector3(d, 1.2, d)
	dc.upper_fade = 0.3
	dc.lower_fade = 0.3
	dc.normal_fade = 0.2
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 190.0
	dc.distance_fade_length = 40.0
	dc.cull_mask = Res.GROUND_DECAL_LAYER
	add_child(dc)
	dc.global_position = Vector3(p.x, world.ground_y(p) if world else p.y, p.z)
	dc.rotation.y = randf() * TAU
	_craters.append(dc)
	if _craters.size() > 260:
		_craters.pop_front().queue_free()
	# the clods land once the thrown earth has come back down
	_late_clods.append([p, size, 0.9 + 0.35 * size])
	if world and world.atmo and world.atmo.grass:
		world.atmo.grass.scar(p, 0.9 + 0.95 * size, 1.0)


func _add_clods(p: Vector3, size: float) -> void:
	if _clods == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Res.alpine_stone(1)
		mm.instance_count = MAX_CLODS
		mm.visible_instance_count = 0
		_clods = MultiMeshInstance3D.new()
		_clods.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		_clods.material_override = m
		_clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_clods)
	var mm2 := _clods.multimesh
	var cnt := int(12 + 16 * size * Settings.fx_mult())
	for i in cnt:
		var a := randf() * TAU
		# most close to the rim, a few thrown far out
		var r := (0.7 + 0.75 * size) * (randf_range(0.7, 1.6) if randf() < 0.75 else randf_range(1.6, 4.5))
		var s := randf_range(0.07, 0.22) * (0.7 + size * 0.4) * (1.0 if r < 3.0 * size else 0.6)
		var b := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)).scaled(Vector3(0.68, 0.32, 0.46) * s)
		var slot := _clod_n % MAX_CLODS
		var cp := Vector3(p.x + cos(a) * r, 0.0, p.z + sin(a) * r)
		var gy: float = world.ground_y(cp) if world else p.y
		mm2.set_instance_transform(slot, Transform3D(b, Vector3(cp.x, gy + s * 0.045, cp.z)))
		var k := randf_range(0.7, 1.1)
		mm2.set_instance_color(slot, Color(0.21 * k, 0.16 * k, 0.115 * k))  # (wet earth, darker than the dry soil it lands on)
		_clod_n += 1
	mm2.visible_instance_count = mini(_clod_n, MAX_CLODS)


func _make_materials() -> void:
	smoke_mat = _shader_mat(SMOKE_SHADER)
	screen_volume_mat = ShaderMaterial.new()
	screen_volume_mat.shader = preload("res://scripts/shaders/smoke_screen.gdshader")
	screen_volume_mat.set_shader_parameter("noise_tex", preload("res://assets/sky/cloud_noise.res"))
	var flare_shader: Shader = load("res://scripts/shaders/flare_smoke.gdshader")
	flare_smoke_mat = _shader_mat(flare_shader.code)
	flare_smoke_mat.set_shader_parameter("positive_map", load("res://assets/vfx/fuel_positive.png"))
	flare_smoke_mat.set_shader_parameter("negative_map", load("res://assets/vfx/fuel_negative.png"))
	flare_smoke_mat.set_shader_parameter("motion_map", load("res://assets/vfx/fuel_motion.png"))
	flare_smoke_mat.set_shader_parameter("bounds_map", load("res://assets/vfx/fuel_bounds.png"))
	dust_smoke_mat = flare_smoke_mat.duplicate()
	for suffix: String in ["positive", "negative", "motion", "bounds"]:
		dust_smoke_mat.set_shader_parameter(suffix + "_map", load("res://assets/vfx/dust_%s.png" % suffix))
	dust_smoke_mat.set_shader_parameter("albedo_gain", DUST_GAIN)
	dust_haze_mat = _shader_mat(DUST_HAZE_SHADER)
	dust_haze_mat.set_shader_parameter("noise_tex", noise_tex)
	# (the browser's renderer lights it darker, near the road's own colour)
	dust_haze_mat.set_shader_parameter("body", 2.8 if gl else 1.0)
	smoke_mat.set_shader_parameter("noise_tex", noise_tex)
	spray_mat = _shader_mat(SMOKE_SHADER.replace("// __SPRAY__", SPRAY_GRAIN))
	spray_mat.set_shader_parameter("noise_tex", noise_tex)
	flash_mat = _shader_mat(FLASH_SHADER)
	spark_mat = _shader_mat(SPARK_SHADER)
	# (a dull orange glow, not a white-hot spark)
	fleck_mat = spark_mat.duplicate()
	fleck_mat.set_shader_parameter("hot", Color(1.0, 0.36, 0.08))
	fleck_mat.set_shader_parameter("intensity", 3.2)
	tracer_mat = _shader_mat(TRACER_SHADER)
	wave_mat = _shader_mat(WAVE_SHADER)
	# Refraction samples the opaque scene. Composite it before transparent water
	# so a flash above a boat cannot paint the seabed over the waves.
	wave_mat.render_priority = WaterView.SURFACE_PRIORITY - 1
	flame_mat = _shader_mat(FLAME_SHADER)
	flame_mat.set_shader_parameter("noise_tex", noise_tex)
	# (bright enough to bloom at its root, not so bright that a hedge's
	# flames burn out to white cards)
	flame_mat.set_shader_parameter("intensity", 1.7)
	blast_flame_mat = flame_mat.duplicate()
	blast_flame_mat.set_shader_parameter("intensity", 1.0)
	# A cook-off's jet is the hottest flame on the field: burning propellant
	# driven out under pressure, yellow-white in its core, dark orange at its
	# edges and rolling straight into black smoke at its top.
	jet_flame_mat = flame_mat.duplicate()
	jet_flame_mat.set_shader_parameter("intensity", 2.7)
	jet_flame_mat.set_shader_parameter("stretch", 1.8)
	jet_flame_mat.set_shader_parameter("soot_tips", 0.6)
	fuel_flame_mat = flame_mat.duplicate()
	fuel_flame_mat.set_shader_parameter("intensity", 1.5)
	fuel_flame_mat.set_shader_parameter("soot_tips", 1.0)
	# Burning grass is a thin ragged band of low flame, not tongues standing
	# up out of a heap: squat, partly see-through, and less fierce.
	grass_flame_mat = flame_mat.duplicate()
	grass_flame_mat.set_shader_parameter("stretch", 1.15)
	grass_flame_mat.set_shader_parameter("opacity", 0.78)
	grass_flame_mat.set_shader_parameter("intensity", 1.45)
	apply_lighting()


func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = Mats.code(code)
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## How much of the sun and the sky lights smoke, and how far a fire lights
## its surroundings, by mood (far more at night). At night the moon and the
## sky's faint glow light dust and smoke as they light the ground round them:
## a cloud reads a little darker than the moonlit field (as by day), never a
## black hole in it. (The night's sky colours the smoke's ambient comes from
## are far darker than the light the ground gets, hence more of both.)
const SMOKE_SUN := {"night": 1.2, "rain_night": 1.2}
const SMOKE_SKY := {"night": 1.8, "rain_night": 1.8}
const FIRE_LIGHT := {"night": 2.6, "rain_night": 2.6, "dusk": 1.5, "rain_dusk": 1.8, "dawn": 1.5, "rain": 1.5, "overcast": 1.5, "snow": 1.5}


## Copies the scene's sun / sky light into the smoke shader.
func apply_lighting() -> void:
	var at: Atmosphere = world.atmo if world else null
	if at == null or at.sun == null:
		return
	var sd := at.sun.global_transform.basis.z.normalized()
	# smoke takes the light's colour only partly: fully tinted it goes navy at
	# night and brick red at sunset
	var sc := _desat(at.sun.light_color, 0.45)
	# (the light as it is now: a mood's own, or one blending into the next while time passes)
	var mood: Dictionary = at._d if not at._d.is_empty() else at.MOODS[at.mood]
	var hz: Color = mood.horizon
	var zn: Color = mood.zenith
	var amb := _desat(hz.lerp(zn, 0.4), 0.55)
	# (and the copies of it carrying a smoke's own density, in the browser build)
	for material: Variant in [smoke_mat, spray_mat, flare_smoke_mat, dust_smoke_mat, dust_haze_mat, screen_volume_mat]:
		Mats.set_shared(material, &"sun_dir", sd)
		Mats.set_shared(material, &"sun_col", sc)
		Mats.set_shared(material, &"sun_energy", at.sun.light_energy * at.by_mood(SMOKE_SUN, 0.75))
		Mats.set_shared(material, &"amb_col", amb)
		Mats.set_shared(material, &"amb_energy", float(mood.ambient) * at.by_mood(SMOKE_SKY, 1.1))

	fragment_light = sc * at.sun.light_energy * 0.45 + amb * float(mood.ambient) * 0.7
	fire_light = at.by_mood(FIRE_LIGHT, 0.8)
	if blasts:
		blasts.apply_lighting()
	if world.fx and world.fx.gunfx:
		world.fx.gunfx.copy_lighting()


func _desat(c: Color, k: float) -> Color:
	var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return c.lerp(Color(l, l, l), k)


# --- particle helpers -------------------------------------------------------------

func _curve(pts: Array) -> CurveTexture:
	var c := Curve.new()
	for p: Variant in pts:
		c.add_point(p)
	var t := CurveTexture.new()
	t.curve = c
	return t


func _ramp(offsets: Array, colors: Array) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


func _sys(amount: int, life: float, pm: ParticleProcessMaterial, mat: Material, mesh: Mesh = null) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.92
	p.randomness = 0.3
	p.local_coords = false
	p.process_material = pm
	p.draw_pass_1 = mesh if mesh else quad
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-30, -5, -30), Vector3(60, 60, 60))
	# (OpenGL sorts by reading every particle back from the GPU, every frame:
	# a stall WebGL can't afford. There they draw in the order they were born)
	p.draw_order = GPUParticles3D.DRAW_ORDER_INDEX if gl else GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
	return p


# --- GPU or CPU particles ------------------------------------------------------------
# Every GPU particle effect brings a simulation shader of its own, and a browser
# on Windows compiles those through Direct3D at up to half a minute apiece: the
# set held the first battle for five minutes. So on OpenGL (the browser build)
# each emitter, built as GPU particles like everywhere else, becomes CPU
# particles made from the same settings before it goes into the scene. They
# don't collide (a spent case or a raindrop falls on through the ground, out of
# sight) and have no turbulence. These work on either kind.

## The emitter to put in the scene: `p` itself, or on OpenGL a CPU copy of it.
static func part(p: GPUParticles3D) -> GeometryInstance3D:
	if not gl:
		return p
	var c := CPUParticles3D.new()
	c.convert_from_particles(p)
	if p.name != &"":
		c.name = p.name  # (one the effect looks it up by; most have none until they're in the tree)
	c.transform = p.transform
	c.visible = p.visible
	c.emitting = p.emitting
	c.material_override = p.material_override
	c.cast_shadow = p.cast_shadow
	c.visibility_aabb = p.visibility_aabb
	if p.transform_align == GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY:
		c.particle_flag_align_y = true
	for m in p.get_meta_list():
		c.set_meta(m, p.get_meta(m))
	c.set_meta(&"amount", c.amount)  # (amount_ratio is done with the count: see set_ratio)
	p.free()  # (never in the scene)
	return c


static func is_emitting(p: GeometryInstance3D) -> bool:
	return bool(p.get(&"emitting"))


static func set_emitting(p: GeometryInstance3D, on: bool) -> void:
	p.set(&"emitting", on)


static func restart_particles(p: GeometryInstance3D) -> void:
	p.call(&"restart")


## The share of its particles an emitter puts out. CPU particles restart when
## their count changes, so there it moves in quarter steps, and a fire that
## flickers in strength doesn't keep snuffing out its flames.
static func set_ratio(p: GeometryInstance3D, r: float) -> void:
	if p is GPUParticles3D:
		(p as GPUParticles3D).amount_ratio = r
		return
	var c := p as CPUParticles3D
	var n := maxi(1, int(round(int(c.get_meta(&"amount", c.amount)) * maxf(0.25, snappedf(r, 0.25)))))
	if n != c.amount:
		c.amount = n


## A ParticleProcessMaterial setting of an emitter, wherever its kind keeps it.
static func pm_set(p: GeometryInstance3D, prop: StringName, value: Variant) -> void:
	if p is GPUParticles3D:
		((p as GPUParticles3D).process_material as ParticleProcessMaterial).set(prop, value)
		return
	match prop:
		&"scale_min":
			prop = &"scale_amount_min"
		&"scale_max":
			prop = &"scale_amount_max"
		&"scale_curve":
			prop = &"scale_amount_curve"
			value = (value as CurveTexture).curve
	p.set(prop, value)


static func pm_get(p: GeometryInstance3D, prop: StringName) -> Variant:
	if p is GPUParticles3D:
		return ((p as GPUParticles3D).process_material as ParticleProcessMaterial).get(prop)
	match prop:
		&"scale_min":
			prop = &"scale_amount_min"
		&"scale_max":
			prop = &"scale_amount_max"
	return p.get(prop)


## An emitter's puffs drawn from a baked simulation (dust_smoke_mat or
## flare_smoke_mat), playing frames f0 to f1 of it over their lives.
static func baked(p: GeometryInstance3D, f0: float, f1: float, density := 1.0) -> void:
	Mats.set_inst(p, &"frame_start", f0)
	Mats.set_inst(p, &"frame_end", f1)
	Mats.set_inst(p, &"smoke_density", density)


## The baked clouds fill less of their square than a round puff does of its
## own: so much bigger a puff makes as big a cloud.
const FUEL_GROW := 1.5
const DUST_GROW := 1.1
## Frames of the dust bake from a full cloud to the wisps it thins into.
const DUST_F0 := 18.0
const DUST_F1 := 52.0
## How much light the dust bake sends back of what a smoke puff's colour says
## (its light runs through the whole cloud: at full, brick dust came out white).
const DUST_GAIN := 0.6


func _pm(dir: Vector3, spread: float, v0: float, v1: float, grav: Vector3, s0: float, s1: float) -> ParticleProcessMaterial:
	var pm := ParticleProcessMaterial.new()
	pm.direction = dir
	pm.spread = spread
	pm.initial_velocity_min = v0
	pm.initial_velocity_max = v1
	pm.gravity = grav
	pm.scale_min = s0
	pm.scale_max = s1
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.lifetime_randomness = 0.35
	return pm


# --- explosion rigs ----------------------------------------------------------------

## A magnesium illumination flare sheds fine sparks and pale smoke. The
## smoke stays in world space after the parachute has carried the flare on.
func make_flare_trail() -> Node3D:
	var root := Node3D.new()
	var q := Settings.fx_mult()
	var pm := _pm(Vector3.UP, 20.0, 0.3, 0.8, WIND * 0.4 + Vector3(0, 0.3, 0), 0.55, 0.90)
	pm.damping_min = 0.8
	pm.damping_max = 1.2
	pm.scale_curve = _curve([Vector2(0, 0.9), Vector2(0.15, 1.8), Vector2(1, 6.0)])
	pm.color_ramp = _ramp([0.0, 0.04, 0.3, 1.0], [Color(0.65, 0.63, 0.58, 0), Color(0.65, 0.63, 0.58, 0.28), Color(0.65, 0.63, 0.58, 0.14), Color(0.65, 0.63, 0.58, 0)])
	# Close spacing connects the fresh smoke as the charge descends; lower
	# opacity avoids turning the overlapping wisps into opaque white beads.
	# The smoke hangs a good while: a star shell leaves a long, thickening
	# column standing over where it came down, leaning with the wind.
	var smoke := _sys(maxi(40, int(288 * q)), 13.0, pm, flare_smoke_mat)
	smoke.one_shot = false
	smoke.explosiveness = 0.0
	smoke.emitting = true
	Mats.set_inst(smoke, &"local_light", Vector3(3.0, 2.8, 2.3))
	root.add_child(part(smoke))
	pm = _pm(Vector3.DOWN, 18.0, 0.3, 1.2, Vector3(0, -2.0, 0), 0.5, 1.0)
	pm.particle_flag_align_y = true
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.color_ramp = _ramp([0.0, 1.0], [Color(1.0, 0.88, 0.65, 0.7), Color(1.0, 0.5, 0.15, 0)])
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.13)
	var sparks := _sys(maxi(3, int(12 * q)), 0.7, pm, spark_mat, mesh)
	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks.emitting = true
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	root.add_child(part(sparks))
	return root

func _build_rig(cls: String) -> Node3D:
	var c: Dictionary = CLASSES[cls]
	var k: float = c.k
	var rig := Node3D.new()
	add_child(rig)
	var layers := {}
	layers["flash"] = _rig_flash(k)
	if int(c.fl) > 0:
		_rig_burning(c, k, layers)
	layers["sparks"] = _rig_sparks(c, k)
	for key: Variant in layers:
		layers[key] = part(layers[key])
		rig.add_child(layers[key])
	rig.set_meta("layers", layers)
	rig.set_meta("t", -1000.0)
	return rig


## A blast's flash.
func _rig_flash(k: float) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 0.0, 0.0, 0.0, Vector3.ZERO, 6.5 * k, 8.0 * k)
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.3)])
	pm.color_ramp = _ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var fl := _sys(1, 0.09, pm, flash_mat)
	fl.explosiveness = 1.0
	return fl


## Heavy rounds: burning fragments flung out in arcs, still alight where
## they land, and flames licking about the crater a moment after.
func _rig_burning(c: Dictionary, k: float, layers: Dictionary) -> void:
	var pm := _pm(Vector3.UP, 62.0, 6.0 * sqrt(k), 14.0 * sqrt(k), Vector3(0, -9.8, 0), 0.10 * sqrt(k), 0.25 * sqrt(k))
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.3
	pm.damping_max = 0.8
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.1
	pm.collision_friction = 1.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(0.75, 0.75), Vector2(1, 0.0)])
	var frag := _sys(c.fl, 2.2, pm, blast_flame_mat)
	frag.explosiveness = 1.0
	frag.randomness = 0.5
	frag.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	layers["flaming"] = frag
	# and flames licking about the crater a moment after
	pm = _pm(Vector3.UP, 30.0, 0.3, 1.2, Vector3(0, 1.8, 0) + WIND * 0.6, 0.6 * sqrt(k), 1.15 * sqrt(k))
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.9 * k
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(0.25, 1.0), Vector2(1, 0.2)])
	var ab := _sys(c.ab, 1.0, pm, blast_flame_mat)
	ab.explosiveness = 0.0
	ab.randomness = 0.6
	ab.lifetime = 0.9
	ab.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	layers["afterburn"] = ab


## A blast's sparks and hot fragments.
func _rig_sparks(c: Dictionary, k: float) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 85.0, 12.0 * sqrt(k), 30.0 * sqrt(k), Vector3(0, -9.8, 0), 0.6, 1.3)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 1.0
	pm.damping_max = 3.0
	pm.particle_flag_align_y = true
	pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
	pm.collision_bounce = 0.35
	pm.collision_friction = 0.4
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.6, 0.3, 0)])
	var spm := QuadMesh.new()
	spm.size = Vector2(0.05, 0.9)
	var sp := _sys(c.sp, 0.9, pm, spark_mat, spm)
	sp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sp.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	return sp


func _get_rig(cls: String) -> Node3D:
	var arr: Array = _rigs[cls]
	var now := _rig_clock
	var life := RIG_LIFE
	var oldest: Node3D = null
	for r: Variant in arr:
		if now - float(r.get_meta("t")) > life + 0.5:
			return r
		if oldest == null or float(r.get_meta("t")) < float(oldest.get_meta("t")):
			oldest = r
	if arr.size() < maxi(2, int(MAX_RIGS[cls] * Settings.fx_mult())):
		var nr := _build_rig(cls)
		arr.append(nr)
		return nr
	return oldest


func _fire_layer(p: GeometryInstance3D, ratio: float, seed_v: float) -> void:
	if ratio <= 0.0:
		set_emitting(p, false)
		p.visible = false
		return
	p.visible = true
	set_ratio(p, clampf(ratio, 0.05, 1.0))
	Mats.set_inst(p, &"seed", seed_v)
	restart_particles(p)
	set_emitting(p, true)


## Full explosion at `p`. A size of 1.4 represents the visual scale of a
## roughly 110 mm HE shell; calibre alone doesn't determine blast appearance.
func explode(p: Vector3, size: float, kind := "he", on_hull := false) -> void:
	var cls := "s" if size < 0.75 else ("m" if size < 1.6 else "l")
	if kind == "frag":
		cls = "s"
	var rig := _get_rig(cls)
	rig.global_position = p
	rig.set_meta("t", _rig_clock)
	rig.set_meta("shown", true)
	var layers: Dictionary = rig.get_meta("layers")
	# A recycled rig must not bring a previous fuel fire into an airburst.
	for layer: GeometryInstance3D in layers.values():
		set_emitting(layer, false)
		layer.visible = false
	var distance := world.cam.cam.global_position.distance_to(p) if world and world.cam else 0.0
	var detail := clampf(100.0 / maxf(distance, 100.0), 0.2, 1.0)
	var fx := Settings.fx_mult() * detail
	var gy := world.ground_y(p) if world else 0.0
	var ground := not on_hull and p.y - gy < 1.6
	var sv := randf() * 100.0
	_blast_flash(p, size, kind, cls, layers, sv)
	var cloud := blasts.burst(Vector3(p.x, gy + 0.04, p.z) if ground else p, size, kind, detail, ground)
	if on_hull:
		# A short flare leaves the vehicle’s own burner visible through the smoke.
		cloud.life = 1.8
		cloud.material.set_shader_parameter("duration", cloud.life)
	elif kind != "fuel" and detail > 0.3:
		# the charge itself: fire for an instant, then its dark smoke
		blasts.burst(Vector3(p.x, gy + 0.04, p.z) if ground else p, size, "core_frag" if kind == "frag" else "core", detail, ground, cloud)
	_fire_layer(layers.sparks, fx * (1.0 if kind == "fuel" else 0.08), sv)
	if world and world.fx and world.fx.gunfx:
		world.fx.gunfx.blast_fragments(p, size, kind, ground, detail, cloud)
	if layers.has("flaming") and kind == "fuel" and size >= 1.15:
		_fire_layer(layers.flaming, fx * clampf((size - 0.9) / 2.4, 0.12, 0.4), sv + 6.0)
	if ground:
		_blast_on_ground(p, size, kind, gy, layers, fx, detail, sv)
	if not on_hull and fx >= 0.6 and kind != "frag":
		_shockwave(p + Vector3(0, 0.3, 0), size)


## A blast's flash: the gun effects' analytic flash and glare where there
## are gun effects, else the rig's own.
func _blast_flash(p: Vector3, size: float, kind: String, cls: String, layers: Dictionary, sv: float) -> void:
	(layers.flash as Node3D).position = Vector3(0, 0.9 * float(CLASSES[cls].k), 0)
	var flash_scale := float(CLASSES[cls].k) * (0.22 if kind == "frag" else (0.55 if kind == "he" else 1.0))
	pm_set(layers.flash, &"scale_min", 6.5 * flash_scale)
	pm_set(layers.flash, &"scale_max", 8.0 * flash_scale)
	var flash_life := 0.075 if kind == "frag" else (0.08 if kind == "he" else 0.09)
	(layers.flash as Node).set(&"lifetime", flash_life)
	if world and world.fx and world.fx.gunfx:
		# The shared analytic flash starts immediately. A very short GPU emitter
		# can finish between simulation steps before its first visible particle.
		var k := sqrt(maxf(size, 0.1))
		var radius := (0.6 if kind == "frag" else (1.4 if kind == "he" else 0.92)) * k
		var at := p + Vector3.UP * (0.35 if kind == "frag" else (0.14 if kind == "fuel" else 0.8)) * k
		world.fx.gunfx.flash(at, radius, flash_life + 0.03, GunFx.HOT)
		if kind != "fuel":
			# the glare round it: for a couple of frames the burst is too bright
			# to look at, and washes out what is near it
			world.fx.gunfx.flash(at, radius * 2.1, flash_life * 2.0, Color(1.0, 0.72, 0.42, 0.22))
	else:
		_fire_layer(layers.flash, 1.0, sv)


## What a blast on the ground leaves: a fuel blast's fire burning on and its
## smoke hanging over it, and a scorch mark.
func _blast_on_ground(p: Vector3, size: float, kind: String, gy: float, layers: Dictionary, fx: float, detail: float, sv: float) -> void:
	if layers.has("afterburn") and kind == "fuel" and size >= 1.3:
		_fire_layer(layers.afterburn, fx, sv + 5.0)
	if kind == "fuel" and size >= 0.9 and detail > 0.35 and not OS.has_environment("FL_NO_PLUMES"):
		plume(p, size)
	if Settings.get_v("decals") and not BattleScars.on_ground():
		# (where the ground keeps its scars the burst's soot is in them: BattleScars.blast)
		# HE exposes soil; it does not leave the broad black soot of a fuel
		# fire. A smaller, lighter mark keeps the crater's bowl and rim legible.
		var mark_size := 0.6 + 0.25 * size if kind == "frag" else (2.4 * size + 1.0 if kind == "fuel" else 1.5 * size + 0.5)
		var mark_strength := 1.0 if kind == "fuel" else (0.22 if kind == "frag" else 0.35)
		scorch(Vector3(p.x, gy, p.z), mark_size, mark_strength)


func _shockwave(p: Vector3, size: float) -> void:
	if _wave_pool.is_empty():
		return
	var w: MeshInstance3D = _wave_pool.pop_back()
	w.visible = true
	w.global_position = p
	w.scale = Vector3.ONE * 0.1
	_waves.append([w, 0.0, size])


## Burnt ground that stays: kept in the ground's scars where it can be
## (BattleScars), else a scorch decal that fades.
func ground_scorch(p: Vector3, d: float, strength := 1.0) -> void:
	if BattleScars.on_ground() and world and world.atmo and world.atmo.grass:
		BattleScars.scorch(world.atmo.grass, p, d, strength)
	elif Settings.get_v("decals"):
		scorch(p, d, strength)


func scorch(p: Vector3, d: float, strength := 1.0) -> void:
	var dc: Decal
	if _decals.size() >= 70:
		var old: Array = _decals.pop_front()
		dc = old[0]
	else:
		dc = Decal.new()
		dc.texture_albedo = scorch_tex
		dc.cull_mask = Res.GROUND_DECAL_LAYER
		dc.upper_fade = 0.4
		dc.lower_fade = 0.4
		dc.distance_fade_enabled = true
		dc.distance_fade_begin = 170.0
		dc.distance_fade_length = 40.0
		add_child(dc)
	dc.size = Vector3(d, 1.0, d)
	dc.global_position = p
	dc.rotation.y = randf() * TAU
	dc.modulate = Color(1, 1, 1, clampf(strength, 0.0, 1.0))
	_decals.append([dc, 0.0, 150.0, dc.modulate.a])


# --- small pooled emitters (impacts, launch smoke, muzzle smoke) ---------------

func _build_small(kind: String) -> GeometryInstance3D:
	var pm: ParticleProcessMaterial
	var p: GPUParticles3D
	match kind:
		"dust":
			pm = _pm(Vector3.UP, 35.0, 0.6, 2.2, Vector3(0.2, 0.4, 0.1), 0.35, 0.8)
			pm.damping_min = 2.0
			pm.damping_max = 3.0
			pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.0)])
			pm.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(0.5, 0.45, 0.37, 0.0), Color(0.5, 0.45, 0.37, 0.7), Color(0.55, 0.5, 0.43, 0.0)])
			pm.scale_min *= DUST_GROW
			pm.scale_max *= DUST_GROW
			p = _sys(5, 1.4, pm, dust_smoke_mat)
			baked(p, DUST_F0, DUST_F1)
		"dirt_spurt":
			pm = _pm(Vector3.UP, 20.0, 3.0, 6.0, Vector3(0, -12.0, 0), 0.2, 0.45)
			pm.scale_curve = _curve([Vector2(0, 0.6), Vector2(1, 1.0)])
			pm.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(0.25, 0.2, 0.14, 0.0), Color(0.25, 0.2, 0.14, 1.0), Color(0.3, 0.26, 0.2, 0.0)])
			p = _sys(6, 0.7, pm, smoke_mat)
			Mats.set_inst(p, &"density", 1.3)
		"water_spurt":
			# a bullet into the water: a thin white spout and a little spray
			pm = _pm(Vector3.UP, 8.0, 2.8, 5.2, Vector3(0, -9.8, 0), 0.18, 0.4)
			pm.scale_curve = _curve([Vector2(0, 0.5), Vector2(1, 1.4)])
			pm.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.93, 0.96, 0.98, 0.0), Color(0.93, 0.96, 0.98, 0.95), Color(0.9, 0.94, 0.96, 0.0)])
			p = _sys(8, 0.8, pm, smoke_mat)
			Mats.set_inst(p, &"density", 1.2)
		"smoke":
			pm = _pm(Vector3.UP, 40.0, 1.0, 3.0, Vector3(0.4, 0.7, 0.2), 1.0, 1.9)
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 0.4
			pm.damping_min = 1.5
			pm.damping_max = 2.5
			pm.scale_curve = _curve([Vector2(0, 0.35), Vector2(1, 1.0)])
			pm.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.55, 0.53, 0.5, 0.0), Color(0.55, 0.53, 0.5, 0.7), Color(0.6, 0.58, 0.55, 0.0)])
			pm.scale_min *= FUEL_GROW
			pm.scale_max *= FUEL_GROW
			p = _sys(9, 3.2, pm, flare_smoke_mat)
			baked(p, 19.0, 56.0)
		"fire":
			pm = _pm(Vector3.UP, 40.0, 1.0, 3.5, Vector3(0, 3.0, 0), 0.7, 1.3)
			pm.damping_min = 3.0
			pm.damping_max = 4.0
			pm.scale_curve = _curve([Vector2(0, 0.5), Vector2(1, 1.0)])
			pm.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(0.2, 0.18, 0.16, 0.0), Color(0.2, 0.18, 0.16, 1.0), Color(0.3, 0.28, 0.26, 0.0)])
			p = _sys(8, 0.9, pm, smoke_mat)
			Mats.set_inst(p, &"heat", 1.2)
			Mats.set_inst(p, &"heat_fade", 0.6)
		"brass":
			pm = _pm(Vector3.UP, 25.0, 2.5, 4.0, Vector3(0, -9.8, 0), 0.8, 1.2)
			pm.particle_flag_rotate_y = true
			pm.angular_velocity_min = -900.0
			pm.angular_velocity_max = 900.0
			pm.collision_mode = ParticleProcessMaterial.COLLISION_RIGID
			pm.collision_bounce = 0.35
			pm.collision_friction = 0.5
			var bm := BoxMesh.new()
			bm.size = Vector3(0.018, 0.018, 0.06)
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.85, 0.62, 0.28)
			bmat.metallic = 0.9
			bmat.roughness = 0.3
			p = _sys(3, 1.6, pm, bmat, bm)
			p.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
		_:  # spark
			pm = _pm(Vector3.UP, 55.0, 4.0, 11.0, Vector3(0, -9.8, 0), 0.4, 0.9)
			pm.angle_min = 0.0
			pm.angle_max = 0.0
			pm.particle_flag_align_y = true
			pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
			pm.color_ramp = _ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.6, 0.3, 0)])
			var spm := QuadMesh.new()
			spm.size = Vector2(0.03, 0.4)
			p = _sys(10, 0.35, pm, spark_mat, spm)
			p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 14, 16))
	var n := part(p)
	add_child(n)
	return n


func puff(kind: String, pos: Vector3, dir := Vector3.UP) -> void:
	var entry: Array = _small.get(kind, [])
	if entry.is_empty():
		return
	var arr: Array = entry[0]
	var cap := 24 if kind in ["dust", "spark", "dirt_spurt", "brass", "water_spurt"] else 12
	var p: GeometryInstance3D
	if arr.size() < cap:
		p = _build_small(kind)
		arr.append(p)
	else:
		p = arr[entry[1]]
		entry[1] = (entry[1] + 1) % arr.size()
	p.global_position = pos
	# rotate the emitter so its local up follows `dir`
	if dir.length() > 0.01 and absf(dir.normalized().dot(Vector3.UP)) < 0.98:
		p.global_basis = Basis(Quaternion(Vector3.UP, dir.normalized()))
	else:
		p.global_basis = Basis()
	_fire_layer(p, Settings.fx_mult(), randf() * 50.0)


# --- persistent emitters: burning wrecks, vehicle smoke, smoke screens ----------

## Thin exhaust left in world space as a running tank moves away.
func make_engine_exhaust(diesel: bool) -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 18.0, 0.45, 0.85, WIND * 0.38 + Vector3.UP * 0.24, 0.48, 0.75)
	pm.scale_curve = _curve([Vector2(0, 0.35), Vector2(0.45, 1.0), Vector2(1, 1.7)])
	var shade := Color(0.23, 0.22, 0.2, 0.27 if diesel else 0.12)
	pm.color_ramp = _ramp([0.0, 0.14, 1.0], [Color(shade, 0.0), shade, Color(shade, 0.0)])
	var haze := _sys(14, 1.35, pm, smoke_mat)
	haze.one_shot = false
	haze.explosiveness = 0.0
	Mats.set_inst(haze, &"heat", 0.0)
	return part(haze)


## Continuous fire + smoke for burning vehicles and wrecks. Returns a holder whose
## children are the emitters; call set_burning(holder, fire, smoke) to tune.
func make_burner(size: float, engine_grille := false) -> Node3D:
	return make_fire(Vector3(0.55, 0.45, 0.55) * size, SMOKE_FUEL, engine_grille)


# --- fire ----------------------------------------------------------------------------
# A fire is tongues of flame (FLAME_SHADER) licking up out of whatever is
# burning - each one narrows and cools from yellow-white through orange to a
# sooty red as it rises - with sparks swirling up on the heat, a column of
# smoke leaning off downwind whose look and movement depend on what's burning
# (SMOKE_LOOKS) and whose underside the flames light up, a light flickering on
# everything round it, and the crackle of it close to.

const SMOKE_WOOD := 0
const SMOKE_FUEL := 1
const SMOKE_LEAVES := 2
const SMOKE_GRASS := 3
## What each kind of fire's smoke looks like and how it moves, from what
## burns in it:
## - WOOD (timber, crates, a house and its furniture): grey-brown billows
##   rolling up well above the roof, sooty while it roars, paler as it dies.
## - FUEL (a vehicle: diesel, oil, tyres, upholstery): a dense, oily black
##   column that shoots up hot and fast and leans little, going grey only
##   once there is nothing left but the hulk.
## - LEAVES (a tree or a hedge alight): green wood and leaves boil their
##   water off with the smoke: thick, soft, pale grey-white billows.
## - GRASS (a grass fire): fine dry stems burn clean and fast: thin, pale
##   tan-grey smoke that the wind lays over low across the field, ragged and
##   see-through, rising off the front where the grass is burning, not off
##   the black ground behind it.
## c0 the smoke as it leaves the fire, c1 as it thins; cool what it pales to
## as the fire dies down and it smoulders (SMOKE_SHADER's "smoulder");
## rise / lift / lean scale how fast it leaves the fire, its buoyancy and how
## far the wind bends it; grow its puffs' size; life (s) how long a puff
## lasts; frames the stretch of the bake it plays; dens and peak its opacity;
## soot how black and solid it is (SMOKE_SHADER's "soot": contrast and density);
## count its share of puffs. plume: the pall over it (SmokePlumes) as
## [shade, lit, thickness, height], shade its share of SmokeShadow's dark.
const SMOKE_LOOKS: Array[Dictionary] = [
	{"c0": Color(0.11, 0.1, 0.09), "c1": Color(0.34, 0.32, 0.3), "cool": Color(0.5, 0.5, 0.5), "peak": 0.92, "soot": 0.45,
		"rise": 1.0, "lift": 1.0, "lean": 1.0, "grow": 1.0, "life": 8.5, "frames": Vector2(19.0, 56.0), "dens": 0.9, "count": 1.0,
		"plume": [Color(0.3, 0.29, 0.27), Color(0.8, 0.78, 0.75), 1.0, 1.0], "shade": 1.0},
	{"c0": Color(0.03, 0.031, 0.034), "c1": Color(0.075, 0.077, 0.082), "cool": Color(0.32, 0.32, 0.33), "peak": 1.0, "soot": 1.0,
		"rise": 1.0, "lift": 3.2, "lean": 0.55, "grow": 1.1, "life": 9.0, "frames": Vector2(19.0, 54.0), "dens": 1.0, "count": 1.8,
		"plume": [Color(0.09, 0.088, 0.088), Color(0.24, 0.235, 0.235), 1.0, 1.35], "shade": 0.9},
	{"c0": Color(0.36, 0.36, 0.35), "c1": Color(0.6, 0.6, 0.6), "cool": Color(0.62, 0.63, 0.65), "peak": 0.45, "soot": 0.0,
		"rise": 1.0, "lift": 1.3, "lean": 1.0, "grow": 1.3, "life": 9.5, "frames": Vector2(27.0, 60.0), "dens": 0.55, "count": 0.9,
		"plume": [Color(0.5, 0.51, 0.53), Color(0.96, 0.96, 0.95), 0.9, 0.9], "shade": 0.75},
	{"c0": Color(0.8, 0.76, 0.62), "c1": Color(0.86, 0.85, 0.82), "cool": Color(0.8, 0.8, 0.8), "peak": 0.3, "soot": 0.0,
		"rise": 0.45, "lift": 0.3, "lean": 1.9, "grow": 1.0, "life": 9.0, "frames": Vector2(DUST_F0 + 6.0, DUST_F1 + 6.0), "dens": 0.45, "count": 1.0,
		"plume": [Color(0.48, 0.45, 0.4), Color(0.92, 0.88, 0.8), 0.5, 0.6], "shade": 0.45},
]
const WIND := Fires.WIND
var flame_mat: ShaderMaterial
var grass_flame_mat: ShaderMaterial
var fire_light := 1.0  # how much a fire lights its surroundings (far more at night)
var _char_shader: Shader
var _burn_shader: Shader
var _smoulders: Array = []  # [holder, t, secs]
var _ground_fires: Array = []  # [holder, t, life, radius, scars done, embers (Decal or null)]
## Embers: ground a grass fire has burnt over smoulders for a while after the
## flames have gone by, glowing through the ash in cracks and spots that
## flicker and die away as they cool. At night that glow is what's left of a
## burnt field: a dull red scatter where the fire went, brightest just behind
## its front. A decal of glowing cracks over the burn (emissive only, ground
## only), growing with the fire and fading out EMBER_LIFE seconds after it's
## done. By day the sun swamps it, as it does a real one. Looks only.
const EMBER_LIFE := 75.0
## How brightly fresh embers glow (the decal's emission energy).
const EMBER_GLOW := 1.5
var _embers: Array = []  # [decal, age, flicker seed, life]: fires that have gone out, cooling
var ember_tex: ImageTexture  # the glow: hot cracks and spots in a ragged disc
var ember_mask: ImageTexture  # where it glows (the decal's albedo alpha: black ash under the glow)


## The embers' textures: a cellular pattern's cell edges are the cracks
## between clods of ash, where the heat shows; spots of coal in the cells; the
## whole in a ragged disc like the scorch's. Its colour runs from deep red at
## the faint edges to orange where it's hottest.
static func _paint_embers(out: Dictionary) -> void:
	var es := 128
	var glow := Image.create(es, es, false, Image.FORMAT_RGBA8)
	var mask := Image.create(es, es, false, Image.FORMAT_RGBA8)
	var cells := FastNoiseLite.new()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cells.frequency = 0.09
	cells.seed = 7
	var blot := FastNoiseLite.new()
	blot.frequency = 0.05
	blot.fractal_octaves = 3
	blot.seed = 11
	for y in es:
		for x in es:
			var p := Vector2(x - es * 0.5, y - es * 0.5) / (es * 0.5)
			var r := p.length()
			var disc := clampf((0.85 + blot.get_noise_2d(x, y) * 0.25 - r) / 0.2, 0.0, 1.0)
			# (cell edges: the sub of the two nearest distances is small along an edge)
			var crack := 1.0 - clampf((cells.get_noise_2d(x, y) + 1.0) * 4.5, 0.0, 1.0)
			var coal := clampf(blot.get_noise_2d(x * 3.1 + 40.0, y * 3.1) * 3.0 - 1.0, 0.0, 1.0)
			# (most of the burn is grey ash already: the glow lies in scattered patches of it)
			var patchy := clampf(blot.get_noise_2d(x * 0.8 + 90.0, y * 0.8) * 2.5 + 0.1, 0.0, 1.0)
			var k := clampf(maxf(crack * 0.7, coal) * patchy * disc, 0.0, 1.0)
			var hot := Color(0.9, 0.06, 0.01).lerp(Color(1.0, 0.32, 0.05), k * k)
			glow.set_pixel(x, y, Color(hot.r * k, hot.g * k, hot.b * k, 1.0))
			mask.set_pixel(x, y, Color(0.02, 0.015, 0.012, clampf(k * 1.6, 0.0, 1.0) * disc))
	glow.generate_mipmaps()
	mask.generate_mipmaps()
	out["ember"] = glow
	out["ember_mask"] = mask


## A patch of embers `d` across at p (ground only), not yet glowing.
func _ember_decal(p: Vector3, d: float) -> Decal:
	var dc := Decal.new()
	dc.texture_albedo = ember_mask
	dc.texture_emission = ember_tex
	dc.emission_energy = 0.0
	dc.albedo_mix = 1.0
	dc.cull_mask = Res.GROUND_DECAL_LAYER
	dc.upper_fade = 0.4
	dc.lower_fade = 0.4
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 170.0
	dc.distance_fade_length = 40.0
	dc.size = Vector3(d, 1.0, d)
	add_child(dc)
	dc.global_position = p
	dc.rotation.y = randf() * TAU
	return dc


## How embers flicker as the air over them stirs: two slow waves out of step,
## one per patch.
static func ember_flicker(t: float, seed_k: float) -> float:
	return 0.78 + 0.14 * sin(t * 2.3 + seed_k * 6.0) + 0.08 * sin(t * 5.7 + seed_k * 13.0)


## A fire filling the box `ext` (half extents) around the holder: flames,
## sparks, smoke, light and sound, all off until set_burning / set_fire.
## Add it to the tree and place it where the fire is. `ground`: a grass fire
## (ground_fire), which throws up flecks of burning grass, not sparks.
func make_fire(ext: Vector3, smoke_kind := SMOKE_WOOD, engine_grille := false, ground := false) -> Node3D:
	var h := Node3D.new()
	var fuel := smoke_kind == SMOKE_FUEL
	var area := maxf(ext.x * ext.z * 4.0, 0.4)
	var k := clampf(sqrt(area) * 0.5, 0.45, 2.6)
	var aabb := AABB(Vector3(-ext.x - 16.0, -ext.y - 2.0, -ext.z - 16.0), Vector3(ext.x * 2.0 + 32.0, ext.y + 48.0, ext.z * 2.0 + 32.0))
	_fire_flames(h, ext, fuel, area, aabb, ground)
	if k >= 1.0 and not engine_grille and not ground:
		_fire_brands(h, ext, area)
	_fire_smoke(h, ext, smoke_kind, k, area, engine_grille, aabb)
	_fire_glow(h, ext, k)
	_fire_sound(h, smoke_kind, k)
	h.set_meta("fire", 0.0)
	h.set_meta("k", k)
	h.set_meta("ext", ext)  # (the heat haze over it: heat_sources)
	_burners.append(h)
	return h


## A fire's flames, and the sparks (or, on the ground, burning grass) it throws up.
func _fire_flames(h: Node3D, ext: Vector3, fuel: bool, area: float, aabb: AABB, ground: bool) -> void:
	var fsz := clampf(0.75 + 0.5 * minf(ext.x, ext.z) + 0.35 * ext.y, 0.8, 2.6)
	# flames: rising on their own heat, leaning a little with the wind
	var pm := _pm(Vector3.UP, 14.0, 0.4, 1.5, Vector3(0, 2.4, 0) + WIND * 0.7, fsz * 0.7, fsz * 1.2)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(ext.x, ext.y * 0.3, ext.z) if fuel else ext
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.scale_curve = _curve([Vector2(0, 0.35), Vector2(0.22, 1.0), Vector2(0.7, 0.8), Vector2(1, 0.2)])
	if fuel:
		# Fire licks out of the opening; the longer-lived smoke carries the motion aloft.
		pm.initial_velocity_max = 0.95
		pm.gravity = Vector3.UP * 1.2 + WIND * 0.55
		pm.scale_min *= 0.72
		pm.scale_max *= 0.80
	var fl := _sys(clampi(int(12 + area * 3.5), 12, 72), 1.1 if fuel else 1.0, pm, fuel_flame_mat if fuel else flame_mat)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.5
	fl.visibility_aabb = aabb
	Mats.set_inst(fl, &"seed", randf() * 100.0)
	fl.name = "Fire"
	h.add_child(part(fl))
	if ground:
		h.add_child(part(_grass_flecks(ext, aabb)))
	else:
		h.add_child(part(_sparks(ext, area, aabb)))


## A big fire lofts burning flecks high up its column, where the wind
## takes them: they float off downwind well beyond the flames, glowing
## and winking out, some still alight when they come down (the ones
## that start fires are Fires._brands')
func _fire_brands(h: Node3D, ext: Vector3, area: float) -> void:
	var pm := _pm(Vector3.UP, 20.0, 3.0, 6.0, Vector3(0, -0.35, 0) + WIND * 2.4, 0.7, 1.3)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext * 0.6
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.5
	pm.damping_max = 0.9
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 3.0
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_influence_min = 0.08
	pm.turbulence_influence_max = 0.2
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(0.6, 0.85), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 0.35, 0.75, 1.0], [Color(1, 1, 1, 1), Color(1, 0.65, 0.35, 0.9), Color(1, 0.35, 0.12, 0.6), Color(0.8, 0.2, 0.05, 0)])
	var bq := QuadMesh.new()
	bq.size = Vector2(0.05, 0.09)
	var br := _sys(clampi(int(4 + area * 0.6), 4, 18), 6.5, pm, spark_mat, bq)
	br.one_shot = false
	br.explosiveness = 0.0
	br.randomness = 0.8
	br.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	br.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	br.position.y = ext.y
	br.visibility_aabb = AABB(Vector3(-ext.x - 10.0, -ext.y - 4.0, -ext.z - 10.0), Vector3(ext.x * 2.0 + 70.0, ext.y + 30.0, ext.z * 2.0 + 70.0))
	br.name = "Brands"
	h.add_child(part(br))


## A fire's smoke, as what is burning makes it (SMOKE_LOOKS).
func _fire_smoke(h: Node3D, ext: Vector3, smoke_kind: int, k: float, area: float, engine_grille: bool, aabb: AABB) -> void:
	var fuel := smoke_kind == SMOKE_FUEL
	# smoke: thick where it boils off the top of the flames, which light it from
	# below, and moving and coloured as what's burning makes it (SMOKE_LOOKS)
	var look: Dictionary = SMOKE_LOOKS[smoke_kind]
	var c0: Color = look.c0
	var c1: Color = look.c1
	var rise: float = look.rise
	# (it hangs low and rolls off downwind before it climbs: that pall is what
	# blocks sight, see Fires.smokes)
	# Fuel smoke begins wide enough for successive puffs to join above
	# a small engine fire. Reuse the same particle budget as it rises.
	var width := (maxf(1.0, k) * 1.36 if fuel else k) * float(look.grow)
	# (a small fire's smoke rises slower: its puffs crowd into a plume
	# instead of rising one by one like balls of wool)
	var slow := clampf(k, 0.5, 1.0)
	var lean := 1.15 * float(look.lean)
	var pm := _pm(Vector3.UP, 14.0, 0.8 * slow * rise, 2.0 * slow * rise, Vector3(WIND.x * lean, 0.38 * float(look.lift), WIND.z * lean), 1.5 * width, 2.6 * width)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	if fuel:
		# A steady updraft keeps the youngest smoke moving together.
		pm.initial_velocity_min = 0.95
		pm.initial_velocity_max = 1.25
		pm.spread = 8.0
	# Vary the width of the vent independently of the billows above it.
	var source_width := randf_range(0.48, 0.85) if fuel else 1.0
	pm.emission_sphere_radius = maxf(0.4, maxf(ext.x, ext.z) * 0.6) * source_width
	if engine_grille:
		# Feed the baked eddies through a single patch of the grille.
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(ext.x * 0.35, 0.025, ext.z * 0.45)
	pm.damping_min = 0.25
	pm.damping_max = 0.6
	pm.angular_velocity_min = -15.0
	pm.angular_velocity_max = 15.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.3
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_curve = _curve([Vector2(0, 0.65 if fuel else 0.35), Vector2(0.3, 0.9), Vector2(1, 1.9)])
	var cm := c0.lerp(c1, 0.6)
	pm.color_ramp = _ramp([0.0, 0.025 if engine_grille else 0.08, 0.55, 1.0], [Color(c0, 0.0), Color(c0, float(look.peak)), Color(cm, float(look.peak) * 0.57), Color(c1, 0.0)])
	pm.color_initial_ramp = _ramp([0.0, 1.0], [Color(0.85, 0.85, 0.85), Color(1.12, 1.1, 1.08)])
	# (burning fuel and rubber put up a far thicker column than wood)
	if not fuel:
		# (the baked billows fill less of their square than a round puff did)
		pm.scale_min *= FUEL_GROW
		pm.scale_max *= FUEL_GROW
	var puffs := int(clampi(int(26 + area * 2.6), 26, 64) * (1.4 if fuel else 1.0) * float(look.count) / slow)
	# (a grass fire's thin smoke plays the dust bake: a smooth haze thinning
	# into wisps, where the fuel bake's dense billows came out as balls of
	# cotton wool strung along the front)
	var grass := smoke_kind == SMOKE_GRASS
	var smk := _sys(puffs, float(look.life), pm, dust_smoke_mat if grass else flare_smoke_mat)
	smk.one_shot = false
	smk.explosiveness = 0.0
	smk.randomness = 0.12 if fuel else 0.5
	smk.position.y = ext.y * (0.35 if fuel else 0.8)
	if engine_grille:
		smk.position.y = 0.0
		h.set_meta(&"engine_grille", true)
	smk.visibility_aabb = aabb
	smk.name = "Smoke"
	var frames: Vector2 = look.frames
	if fuel:
		smk.set_meta(&"fuel_smoke", true)
		Mats.set_inst(smk, &"local_light", Vector3(0.95, 0.28, 0.06))
	else:
		# (wood smoke plays on through the bake as it thins, where a fuel
		# fire's quick dense column stops at its billows; the thin smoke off
		# leaves and grass plays later still, from its wisps)
		baked(smk, frames.x, frames.y, float(look.dens))
	# (and as the fire dies it pales: set_burning)
	var cool: Color = look.cool
	Mats.set_inst(smk, &"smoulder_col", Vector4(cool.r, cool.g, cool.b, 0.0))
	Mats.set_inst(smk, &"soot", float(look.soot))
	h.set_meta(&"smoke_kind", smoke_kind)
	h.add_child(part(smk))


## The light a fire casts round it (set_burning and _view_process light it).
func _fire_glow(h: Node3D, ext: Vector3, k: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.52, 0.18)
	l.omni_range = 5.0 + 2.5 * k + ext.y
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.name = "Glow"
	l.add_to_group(&"fx_light")
	l.add_to_group(&"probe_light")  # (its glow lights the probes round it: LightProbes)
	h.add_child(l)


## A fire's crackle and roar, playing only while it burns.
func _fire_sound(h: Node3D, smoke_kind: int, k: float) -> void:
	var audible_radius := (6.0 + 3.0 * k) if smoke_kind == SMOKE_FUEL else (3.0 + 2.0 * k)
	var snd := Sfx.make_loop_player("fire", audible_radius, -40.0)
	snd.autoplay = false  # (only while it burns: see set_burning)
	snd.max_distance = 115.0 if smoke_kind == SMOKE_FUEL else 70.0
	snd.name = "Snd"
	h.add_child(snd)


## Sparks and burning flecks a fire carries up and swirls about on its heat:
## white-hot streaks off a burning wreck or house.
func _sparks(ext: Vector3, area: float, aabb: AABB) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 30.0, 1.2, 3.4, Vector3(0, 0.9, 0) + WIND * 0.9, 0.5, 1.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext * 0.8
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.5
	pm.turbulence_noise_scale = 2.2
	pm.turbulence_influence_min = 0.06
	pm.turbulence_influence_max = 0.16
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(0.7, 0.8), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 0.5, 1.0], [Color(1, 1, 1, 1), Color(1, 0.7, 0.4, 0.9), Color(1, 0.5, 0.2, 0)])
	var emq := QuadMesh.new()
	emq.size = Vector2(0.035, 0.13)
	var em := _sys(clampi(int(6 + area * 1.4), 6, 32), 2.4, pm, spark_mat, emq)
	em.one_shot = false
	em.explosiveness = 0.0
	em.randomness = 0.7
	em.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	em.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	em.visibility_aabb = aabb
	em.name = "Embers"
	return em


## What a grass fire throws up instead of sparks: a few flecks of burning
## grass lifted off the front on the warm air, glowing orange and dulling to
## red as they drift a little way downwind and go out. Not streaks, and not
## white: a stem of grass burns far cooler than a timber, and it is ash in a
## moment. They lift off the front itself (ground_fire moves the ring with it).
func _grass_flecks(ext: Vector3, aabb: AABB) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 35.0, 0.15, 0.6, Vector3(0, 0.25, 0) + WIND * 0.5, 0.6, 1.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.1
	pm.emission_ring_radius = ext.x * 0.8
	pm.emission_ring_inner_radius = ext.x * 0.5
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 2.0
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	pm.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.15, 1.0), Vector2(0.75, 0.7), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 0.12, 0.6, 1.0], [Color(1, 0.45, 0.12, 0), Color(1, 0.42, 0.1, 1), Color(0.85, 0.18, 0.04, 0.7), Color(0.5, 0.06, 0.01, 0)])
	var fq := QuadMesh.new()
	fq.size = Vector2(0.03, 0.04)
	# (a handful to the metre of front, however big it grows: a field alight
	# is a few hundred of these at most, against a wreck's sparks)
	var fl := _sys(clampi(int(ext.x * 6.0), 6, 28), 1.6, pm, fleck_mat, fq)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.8
	fl.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY  # (facing the camera: SPARK_SHADER has no billboard of its own)
	fl.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	fl.visibility_aabb = aabb
	fl.name = "Embers"
	return fl


## (view) The hot air over every fire that's alight and in sight, for the heat
## haze (HeatHaze).
func heat_sources(hh: HeatHaze) -> void:
	for b: Variant in _burners:
		if not is_instance_valid(b):
			continue
		var h: Node3D = b
		var f := float(h.get_meta("fire", 0.0))
		# (is_visible_in_tree doesn't ask whether it's in the tree at all: a
		# destroyed vehicle is kept out of it for a while after it's cleared
		# away, its own fire with it, and burns on as its wreck instead)
		if f > 0.02 and h.is_inside_tree() and h.is_visible_in_tree():
			hh.add_fire(h.global_position, h.get_meta("ext", Vector3(0.5, 0.4, 0.5)), f)


## The fires (each holder with its strength, "fire", and size, "ext"), for
## the snow melting round them (SnowMelt).
func burning() -> Array:
	return _burners


## (view) Every fire that's alight, seen or not, as [where, how hard (0..1),
## how big (make_fire's k, 0.45 a small one to 2.6 a house), what's burning
## (SMOKE_WOOD..SMOKE_GRASS)]: the smoke it pours into the air (WeatherGrid,
## SmokePlumes, SmokeShadow).
func fire_sources() -> Array:
	var out := []
	for b: Variant in _burners:
		if is_instance_valid(b) and (b as Node3D).is_inside_tree():
			var f := float(b.get_meta("fire", 0.0))
			if f > 0.02:
				out.append([(b as Node3D).global_position, f, float(b.get_meta("k", 1.0)), int(b.get_meta(&"smoke_kind", SMOKE_WOOD))])
	return out


## A fire made by make_fire at strength f (0..1): its smoke goes on thinly
## even as it dies down.
func set_fire(h: Node3D, f: float) -> void:
	set_burning(h, f, 0.3 + 0.7 * f if f > 0.0 else 0.0)


## The fire's out: what's left smoulders for `secs`, the smoke thinning
## away, then the holder frees itself.
## Unless `embers` is false, the ground under it smoulders as long (a patch the
## fire's size, as a grass fire leaves: see EMBER_LIFE).
func smoulder(h: Node3D, secs: float, embers := true) -> void:
	if h == null or not is_instance_valid(h):
		return
	set_burning(h, 0.0, 0.5)
	if embers and h.has_meta("ext") and Settings.get_v("decals"):
		var ext: Vector3 = h.get_meta("ext")
		var at := h.global_position
		var dc := _ember_decal(Vector3(at.x, at.y - ext.y, at.z), maxf(ext.x, ext.z) * 2.6)
		dc.emission_energy = EMBER_GLOW
		_embers.append([dc, 0.0, randf(), maxf(EMBER_LIFE, secs)])
	if h.get_parent() != self:
		var xf := h.global_transform
		h.get_parent().remove_child(h)
		add_child(h)
		h.global_transform = xf
	_smoulders.append([h, 0.0, secs])


## A material that chars what it's laid over (as material_overlay): black
## creeping over it in blotches as `amount` rises, embers glowing in the
## cracks while `glow` is up.
func char_material() -> ShaderMaterial:
	if _char_shader == null:
		_char_shader = Shader.new()
		_char_shader.code = CHAR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _char_shader
	m.set_shader_parameter("noise_tex", noise_tex)
	return m


## The char for a burning tiled roof (Structure._apply_char): tiles don't
## blacken in blotches as wood does. The smoke forced up under them and out
## between them soots them in streaks, heaviest up towards the ridge, the
## courses still showing through; where the fire has burnt through (`vents`:
## world centre and radius now, four at most, radius 0 none) there's a ragged
## black hole into the loft with embers glowing in it and its charred edges
## glowing, and the tiles over it are blackened up the slope by what pours
## out of it.
func roof_char_material() -> ShaderMaterial:
	if _roof_char_shader == null:
		_roof_char_shader = Shader.new()
		_roof_char_shader.code = ROOF_CHAR_SHADER
	var m := ShaderMaterial.new()
	m.shader = _roof_char_shader
	m.set_shader_parameter("noise_tex", noise_tex)
	return m


var _roof_char_shader: Shader


## A single draw call for the last few lengths of track, shared by all nearby vehicles.
func tread_print(at: Vector3, forward: Vector3, width: float, pitch: float) -> void:
	if world.terrain.kind_at(at) not in [TerrainMap.GROUND, TerrainMap.WOODS, TerrainMap.MUD, TerrainMap.CRATER]:
		return
	if _tread_prints == null:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		var mud := ShaderMaterial.new()
		mud.shader = preload("res://scripts/shaders/tread_print.gdshader")
		plane.material = mud
		_tread_prints = MultiMesh.new()
		_tread_prints.transform_format = MultiMesh.TRANSFORM_3D
		_tread_prints.mesh = plane
		_tread_prints.instance_count = 2048
		_tread_prints.visible_instance_count = 0
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = _tread_prints
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	var ahead := Defs.flat(forward).normalized()
	var across := ahead.cross(Vector3.UP)
	at.y = world.ground_y(at)
	ahead.y = (world.ground_y(at + ahead * pitch) - at.y) / pitch
	across.y = (world.ground_y(at + across * width) - at.y) / width
	at.y += 0.018
	var orient := Basis.looking_at(ahead, across.cross(ahead)).scaled_local(Vector3(width, 1, pitch))
	_tread_prints.set_instance_transform(_next_print, Transform3D(orient, at))
	_next_print = (_next_print + 1) % _tread_prints.instance_count
	if _tread_prints.visible_instance_count < _tread_prints.instance_count:
		_tread_prints.visible_instance_count += 1


## How much there must be to burn (Fires.fuel_at) for a grass fire to stand up
## in flames: open grass (0.3) smoulders along a glowing line, scrub and
## undergrowth (0.55 up) and grass soaked in fuel (0.8 up) flame.
const GRASS_FLAME_FUEL := 0.45
## How much there is to burn (Fires.fuel_at) where a wreck's fuel has run out
## over the ground (Fires.fuel_spill starts those at 0.8 up).
const SPILL_FUEL := 0.78


## A grass fire `r` across at p, burning `life` seconds: a ring of low flames
## creeping outward over black ground, pale smoke, and the grass gone after.
## A grass fire (Fires.start_patch); `fuel` 0..1 how much there is to burn
## there, which sets how high it flames: a low creeping line over open grass,
## flames over a man's height through scrub and undergrowth.
func ground_fire(p: Vector3, r: float, life: float, fuel := 0.5) -> void:
	if _ground_fires.size() >= 24:
		var old: Array = _ground_fires.pop_front()
		smoulder(old[0], 8.0, false)
		if old[5] != null and is_instance_valid(old[5]):
			_embers.append([old[5], 0.0, randf(), EMBER_LIFE])
	# (burning fuel run out over the grass from a wreck smokes as black as
	# the wreck does: Fires.fuel_spill)
	var oily := fuel >= SPILL_FUEL
	var h := make_fire(Vector3(r * 0.5, 0.25, r * 0.5), SMOKE_FUEL if oily else SMOKE_GRASS, false, true)
	# Short open grass doesn't stand up in flames you'd see from above: it
	# goes in a line of glowing, smoking embers creeping out through the
	# stalks, a lick of flame here and there too small to pick out. Drawn as
	# a field of tiny flames it only glittered, so there the front is the
	# glowing line on the ground (BURN_SHADER's "bed") and the flecks lifting
	# off it, and only scrub and undergrowth, or grass soaked in fuel, burn
	# with flames standing up out of them.
	var flames := fuel >= GRASS_FLAME_FUEL
	if not flames:
		h.set_meta(&"no_flames", true)
	add_child(h)
	# (on the ground where it burns, which may be a hillside)
	h.global_position = Vector3(p.x, p.y + 0.25, p.z)
	_ground_fire_bed(h, p, r, fuel, flames)
	_ground_fire_flames(h, r, fuel, oily)
	_ground_fire_smoke(h, r, fuel, oily)
	# (its light from the height of the flames, not from the ground they burn
	# on, where it only grazed the grass round it: a burning field lights the
	# ground well out round it)
	var glow := h.get_node("Glow") as OmniLight3D
	glow.position.y = 1.0 + r * 0.08
	glow.omni_range = maxf(glow.omni_range, (7.0 + r * 1.4) * (0.6 + 0.4 * fuel))
	set_fire(h, 1.0)
	var embers: Decal = null
	ground_scorch(Vector3(p.x, 0.0, p.z), r * 2.3)
	if Settings.get_v("decals"):
		embers = _ember_decal(Vector3(p.x, 0.0, p.z), r)
	_ground_fires.append([h, 0.0, life, r, 0, embers])


## A grass fire's ground itself: a glowing line where the flames meet the
## grass and black, ember-flecked ground behind it (drawn on every setting:
## without it the flames stand on green grass).
func _ground_fire_bed(h: Node3D, p: Vector3, r: float, fuel: float, flames: bool) -> void:
	# (it runs out further downwind and uphill: BURN_SHADER's "drive", and
	# the flames, flecks and the grass it clears lean that way with it)
	var drive := _fire_drive(p)
	var burn := _burn_disc(r * 1.4, h.global_position)
	(burn.material_override as ShaderMaterial).set_shader_parameter(&"fuel", fuel)
	(burn.material_override as ShaderMaterial).set_shader_parameter(&"bed", 0.0 if flames else 1.0)
	(burn.material_override as ShaderMaterial).set_shader_parameter(&"pool", 1.0 if fuel >= SPILL_FUEL else 0.0)
	(burn.material_override as ShaderMaterial).set_shader_parameter(&"drive", drive)
	h.set_meta(&"drive", drive)
	# (and each at its own pace: some take hold at once and run, some smoulder
	# a while before they get going; scrub and brush slower than dry grass)
	h.set_meta(&"pace", randf_range(0.35, 0.75) + 0.25 * fuel)
	h.add_child(burn)
	h.set_meta(&"burn", burn)


## A grass fire's flames: a ring of small tongues along its front, or over
## spilt fuel a pool of broad sheets of flame.
func _ground_fire_flames(h: Node3D, r: float, fuel: float, oily: bool) -> void:
	var fl := h.get_node("Fire") as GeometryInstance3D
	pm_set(fl, &"emission_shape", ParticleProcessMaterial.EMISSION_SHAPE_RING)
	pm_set(fl, &"emission_ring_axis", Vector3.UP)
	pm_set(fl, &"emission_ring_height", 0.1)
	pm_set(fl, &"emission_ring_radius", r * 0.4)
	pm_set(fl, &"emission_ring_inner_radius", r * 0.25)
	# many small short-lived tongues bent over by the wind rather than a few
	# tall ones climbing on their own heat, as high as there is fuel to feed
	# them: ankle to knee high in grass, above a man in brush
	# (their sizes stay as set here, a spread from small to tall, rather than
	# set_burning's narrow band, which stood them in rows of even tongues)
	fl.set_meta(&"own_sizes", true)
	if oily:
		# Spilt fuel burns as a pool, not a front: all over the wet ground at
		# once, in a few broad sheets of flame that merge and roll up
		# together, waist to head high, leaning with the wind and feeding the
		# black smoke (the same flame as the wreck's own: fuel_flame_mat).
		# Not a ring of separate tongues, which read as birthday candles.
		h.set_meta(&"pool", true)
		pm_set(fl, &"emission_ring_inner_radius", 0.0)
		Mats.set_material(fl, fuel_flame_mat)
		pm_set(fl, &"scale_min", 0.8)
		pm_set(fl, &"scale_max", 2.1)
		pm_set(fl, &"initial_velocity_min", 0.3)
		pm_set(fl, &"initial_velocity_max", 1.0)
		pm_set(fl, &"gravity", Vector3(0, 1.4, 0) + WIND * 0.7)
		pm_set(fl, &"scale_curve", _curve([Vector2(0, 0.45), Vector2(0.25, 1.0), Vector2(0.7, 0.85), Vector2(1, 0.25)]))
		fl.set(&"amount", clampi(int(r * 9.0), 10, 36))
		fl.set_meta(&"amount", fl.get(&"amount"))
		fl.set(&"lifetime", 1.2)
	else:
		Mats.set_material(fl, grass_flame_mat)
		pm_set(fl, &"scale_min", 0.05 + 0.3 * fuel)
		pm_set(fl, &"scale_max", 0.2 + 0.85 * fuel)
		pm_set(fl, &"initial_velocity_min", 0.1)
		pm_set(fl, &"initial_velocity_max", 0.2 + 0.4 * fuel)
		pm_set(fl, &"gravity", Vector3(0, 0.4 + 0.9 * fuel, 0) + WIND * 1.1)
		# (enough flames for the whole front once it has spread out: while it is
		# still small only part of them burn, see _process, so the edge stays a
		# line of fire at every size rather than thinning into separate tongues)
		fl.set(&"amount", clampi(int(r * 40.0), 32, 140))
		fl.set_meta(&"amount", fl.get(&"amount"))
		fl.set(&"lifetime", 0.3 + 0.3 * fuel)


## A grass fire's smoke, off its burning front.
func _ground_fire_smoke(h: Node3D, r: float, fuel: float, oily: bool) -> void:
	var sm := h.get_node("Smoke") as GeometryInstance3D
	sm.position = Vector3(0, 0.3, 0)
	# (off the burning front, not the black ground inside it: _process moves
	# the ring out with the front)
	pm_set(sm, &"emission_shape", ParticleProcessMaterial.EMISSION_SHAPE_RING)
	pm_set(sm, &"emission_ring_axis", Vector3.UP)
	pm_set(sm, &"emission_ring_height", 0.2)
	pm_set(sm, &"emission_ring_radius", r * 0.4)
	pm_set(sm, &"emission_ring_inner_radius", r * 0.3)
	# (spilt fuel's black smoke climbs off it in a column, as the wreck's does,
	# and is no broader than the burning pool: the wreck still shows under it)
	pm_set(sm, &"scale_min", (1.9 if oily else 2.4) * DUST_GROW)
	pm_set(sm, &"scale_max", (2.8 if oily else 4.0) * DUST_GROW)
	if oily:
		# (few and broad, ragged wisps drawn in towards the wreck's column,
		# not a scatter of small black balls round it)
		sm.set(&"amount", maxi(8, int(int(sm.get(&"amount")) * 0.45)))
		sm.set_meta(&"amount", sm.get(&"amount"))
		pm_set(sm, &"scale_curve", _curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 2.4)]))
	else:
		# (small where it leaves the grass, opening out into a broad drifting
		# haze as the wind lays it over: the puffs overlap into one veil)
		pm_set(sm, &"scale_curve", _curve([Vector2(0, 0.3), Vector2(0.3, 1.0), Vector2(1, 3.2)]))
	# (thin over open grass; brush and scrub, with more to burn and more of
	# it green, put up more, and browner)
	Mats.set_inst(sm, &"smoke_density", 1.0 if oily else float(SMOKE_LOOKS[SMOKE_GRASS].dens) * (0.7 + 0.6 * fuel))


## Which way a grass fire at p runs fastest, and how much faster than it
## backs (BURN_SHADER's "drive"): with the wind, and up a slope, where the
## flames lean over the grass ahead and dry it before they reach it. Looks
## only: where it spreads to is Fires'.
func _fire_drive(p: Vector3) -> Vector2:
	var d := Vector2(Fires.WIND.x, Fires.WIND.z).normalized() * 0.22
	if world:
		var h := 2.0
		var gx: float = world.ground_y(p + Vector3(h, 0, 0)) - world.ground_y(p - Vector3(h, 0, 0))
		var gz: float = world.ground_y(p + Vector3(0, 0, h)) - world.ground_y(p - Vector3(0, 0, h))
		# (a one-in-five slope about as much again as the wind)
		d += Vector2(gx, gz) / (2.0 * h) * 1.1
	return d.limit_length(0.4)


## The ground under a grass fire, out to `r` round `centre` (draped over the
## ground there): charred black inside the fire's front, a ragged glowing line
## along the front itself, embers dying out behind it. BURN_SHADER draws it
## from the front's radius, which the fire sets as it spreads.
func _burn_disc(r: float, centre: Vector3) -> MeshInstance3D:
	const RINGS := 7
	const SEGS := 28
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in RINGS:
		for si in SEGS:
			var quad_v: Array[Vector2] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := float(si + c.x) * TAU / float(SEGS)
				var d := r * float(ri + c.y) / float(RINGS)
				quad_v.append(Vector2(cos(a), sin(a)) * d)
			for q: Vector2 in quad_v:
				var y := 0.0
				if world:
					y = world.ground_y(centre + Vector3(q.x, 0.0, q.y)) - centre.y
				st.add_vertex(Vector3(q.x, y + 0.06, q.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _burn_shader == null:
		_burn_shader = Shader.new()
		_burn_shader.code = BURN_SHADER
	var m := ShaderMaterial.new()
	m.shader = _burn_shader
	m.set_shader_parameter(&"noise_tex", noise_tex)
	m.set_shader_parameter(&"front", 0.0)
	m.set_shader_parameter(&"seed", randf() * 10.0)
	mi.material_override = m
	return mi


## Something burnt through falls in: a shower of sparks and a gust of ash and
## smoke where it stood, and a black scorch on the ground.
func collapse(p: Vector3, ext: Vector3) -> void:
	var k := clampf(sqrt(maxf(ext.x * ext.z * 4.0, 0.4)) * 0.5, 0.5, 2.5)
	var pm := _pm(Vector3.UP, 60.0, 3.0, 7.0 * sqrt(k), Vector3(0, -2.0, 0) + WIND, 0.6, 1.2)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.5, 0.2, 0)])
	var spq := QuadMesh.new()
	spq.size = Vector2(0.04, 0.22)
	var sp := _sys(int(30 * k * Settings.fx_mult()) + 6, 1.8, pm, spark_mat, spq)
	sp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sp.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	pm = _pm(Vector3.UP, 70.0, 1.0, 3.0, Vector3(WIND.x * 0.4, 0.5, WIND.z * 0.4), 1.4 * k, 2.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.3)])
	pm.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.16, 0.15, 0.14, 0.0), Color(0.16, 0.15, 0.14, 0.8), Color(0.32, 0.31, 0.3, 0.0)])
	pm.scale_min *= FUEL_GROW
	pm.scale_max *= FUEL_GROW
	var ash := _sys(int(14 * k) + 4, 4.5, pm, flare_smoke_mat)
	# (the fire it fell into lights its first billows from inside)
	baked(ash, 19.0, 56.0)
	Mats.set_inst(ash, &"local_light", FIRE_SMOKE_GLOW * 1.6)
	for ps: GeometryInstance3D in [part(sp), part(ash)]:
		add_child(ps)
		ps.global_position = p
		set_emitting(ps, true)
		get_tree().create_timer(6.0).timeout.connect(ps.queue_free)
	ground_scorch(Vector3(p.x, 0.0, p.z), 1.0 + 2.2 * maxf(ext.x, ext.z))


## How big a collapse is (0.7 a garden wall's length, 3 a whole building),
## from the half extents of what fell: its largest face, so a long thin
## wall counts as much as the floor it stood round.
static func collapse_size(ext: Vector3) -> float:
	var face := maxf(ext.x * ext.z, maxf(ext.x * ext.y, ext.z * ext.y)) * 4.0
	return clampf(sqrt(maxf(face, 1.0)) * 0.42, 0.7, 3.0)


## Masonry coming down (a wall blown in, a storey or a whole building
## falling): no flash and no fire, but the dust of the mortar and plaster and
## the brick itself bursting out of it. A curtain of it boils up off the whole
## length of what fell, the heaviest of it pushed out low along the ground by
## the air the falling mass shoves aside (a rolling front that runs out a
## good way past the heap, as a demolition's does), then the cloud hangs and
## drifts off downwind, settling and thinning over some seconds. Grit rains
## out of it. Its colour is the building's: brick dust reddish, render and
## plaster pale, concrete grey. `ext` the half extents of what fell, `yaw`
## its heading, `col` its colour.
func collapse_dust(p: Vector3, ext: Vector3, yaw: float, col: Color) -> void:
	var span := maxf(ext.x, ext.z)
	var k := collapse_size(ext)
	var q := Settings.fx_mult()
	# (dust is the colour of what it came from, greyed: fine powder scatters
	# light as the solid doesn't)
	var dust := _desat(col, 0.35).lerp(Color(0.55, 0.52, 0.48), 0.3)
	var thin := dust.lerp(Color(0.62, 0.6, 0.57), 0.35)
	var box := Vector3(ext.x, maxf(ext.y * 0.5, 0.4), maxf(ext.z, 0.5))
	var rot := Basis(Vector3.UP, yaw)
	var out: Array = []  # [emitter, its offset up from the middle]
	out.append([part(_collapse_curtain(box, k, q, dust, thin, rot)), -box.y * 0.3, 1.2])
	out.append([part(_collapse_front(ext, k, q, dust, thin, rot)), -box.y + 0.5, 1.0])
	out.append([part(_collapse_grit(box, k, q, dust, rot)), 0.0, 0.0])
	for o: Variant in out:
		var ps: GeometryInstance3D = o[0]
		ps.visibility_aabb = AABB(Vector3(-span - 20.0, -3.0, -span - 20.0), Vector3(span * 2.0 + 40.0, 30.0, span * 2.0 + 40.0))
		if float(o[2]) > 0.0:
			baked(ps, DUST_F0, DUST_F1, float(o[2]))
		add_child(ps)
		ps.global_position = p + Vector3(0, float(o[1]), 0)
		set_emitting(ps, true)
		get_tree().create_timer(12.0).timeout.connect(ps.queue_free)


## A collapse's curtain of dust: billowing up off the whole of it, heaviest low down,
## spreading as it rises and hanging there.
func _collapse_curtain(box: Vector3, k: float, q: float, dust: Color, thin: Color, rot: Basis) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 50.0, 0.6, 1.8 + 0.4 * k, Vector3(WIND.x * 0.5, -0.1, WIND.z * 0.5), 2.0 * k, 3.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.angular_velocity_min = -12.0
	pm.angular_velocity_max = 12.0
	# (full-bodied from its first frame: it hides the moment the building gives
	# way to its heap of rubble)
	pm.scale_curve = _curve([Vector2(0, 0.75), Vector2(0.25, 1.0), Vector2(1, 1.7)])
	pm.color_ramp = _ramp([0.0, 0.02, 0.45, 1.0], [Color(dust.r, dust.g, dust.b, 0.0), Color(dust.r, dust.g, dust.b, 0.95), Color(thin.r, thin.g, thin.b, 0.6), Color(thin.r, thin.g, thin.b, 0.0)])
	pm.scale_min *= DUST_GROW
	pm.scale_max *= DUST_GROW
	var curtain := _sys(int((24 + 16 * k) * q) + 8, 10.0, pm, dust_smoke_mat)
	curtain.explosiveness = 0.8
	curtain.basis = rot
	return curtain


## A collapse's rolling front: the air the falling mass shoves aside carries the
## dust out low and fast along the ground, out of the faces most, slowing
## as it spreads.
func _collapse_front(ext: Vector3, k: float, q: float, dust: Color, thin: Color, rot: Basis) -> GPUParticles3D:
	var pm := _pm(Vector3(0, 0.05, 1), 180.0, 1.8 + 0.8 * k, 3.6 + 1.2 * k, Vector3(WIND.x * 0.4, 0.08, WIND.z * 0.4), 1.9 * k, 3.0 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(ext.x, 0.2, maxf(ext.z, 0.4))
	pm.flatness = 0.9
	pm.damping_min = 2.0
	pm.damping_max = 3.2
	pm.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 1.6)])
	pm.color_ramp = _ramp([0.0, 0.03, 0.6, 1.0], [Color(dust.r, dust.g, dust.b, 0.0), Color(dust.r, dust.g, dust.b, 0.9), Color(thin.r, thin.g, thin.b, 0.4), Color(thin.r, thin.g, thin.b, 0.0)])
	pm.scale_min *= DUST_GROW
	pm.scale_max *= DUST_GROW
	var front := _sys(int((30 + 16 * k) * q) + 12, 7.0, pm, dust_smoke_mat)
	front.explosiveness = 0.95
	front.basis = rot
	return front


## The grit and fragments raining out of a collapse's dust.
func _collapse_grit(box: Vector3, k: float, q: float, dust: Color, rot: Basis) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 50.0, 1.5, 4.5, Vector3(0, -9.8, 0), 0.6, 1.4)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.6)])
	var dk := dust.darkened(0.45)
	pm.color_ramp = _ramp([0.0, 0.85, 1.0], [Color(dk.r, dk.g, dk.b, 1.0), Color(dk.r, dk.g, dk.b, 1.0), Color(dk.r, dk.g, dk.b, 0.0)])
	var gq := QuadMesh.new()
	gq.size = Vector2(0.07, 0.07)
	var grit := _sys(int((20 + 14 * k) * q) + 6, 1.6, pm, smoke_mat, gq)
	grit.basis = rot
	Mats.set_inst(grit, &"density", 2.0)
	Mats.set_inst(grit, &"heat", 0.0)
	return grit


## A cook-off's smoke: black from the start, as dark as burning fuel's
## (SMOKE_LOOKS FUEL), thinning to a dark grey as it spreads.
func _cookoff_smoke_ramp() -> GradientTexture1D:
	var look: Dictionary = SMOKE_LOOKS[SMOKE_FUEL]
	var c0: Color = look.c0
	var c1: Color = look.c1
	return _ramp([0.0, 0.08, 0.6, 1.0], [Color(c0, 0.0), Color(c0, 1.0), Color(c0.lerp(c1, 0.6), 0.6), Color(c1, 0.0)])


## Shades a smoke emitter as burning fuel's soot (flare_smoke's "soot"),
## lit orange from below only where it leaves the flame.
func _sooty(smk: GeometryInstance3D) -> void:
	Mats.set_inst(smk, &"soot", 1.0)
	Mats.set_inst(smk, &"smoke_density", 1.6)
	Mats.set_inst(smk, &"local_light", Vector3(0.95, 0.28, 0.06))


## A round cooking off in a burning hull (Fires.cook): a spray of white-hot
## sparks and fragments bursting up and out of the hatches, a little puff of
## dark smoke after it, and, for the first and worst (jet > 0), a jet of flame
## roaring straight up out of the turret for `jet` seconds, as a magazine
## venting through its hatches does, before it dies back into the fire.
func cook_off(p: Vector3, k: float, jet: float) -> void:
	var q := Settings.fx_mult()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.04, 0.3)
	var parts: Array[GeometryInstance3D] = [part(_cookoff_sparks(k, q, sq)), part(_cookoff_smoke(k))]
	var life := 4.0
	if jet > 0.0:
		parts.append_array(_cookoff_jet(q, sq))
		life = jet + 3.0
	for ps in parts:
		ps.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 30, 24))
		add_child(ps)
		ps.global_position = p
		set_emitting(ps, true)
		if ps.name == &"Jet":
			get_tree().create_timer(jet).timeout.connect(func() -> void:
				if is_instance_valid(ps):
					set_emitting(ps, false))
		get_tree().create_timer(life).timeout.connect(ps.queue_free)


## The sparks a cook-off throws out when it goes.
func _cookoff_sparks(k: float, q: float, sq: QuadMesh) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 55.0, 6.0 * k + 3.0, 14.0 * k + 5.0, Vector3(0, -9.8, 0), 0.6, 1.2)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.4
	pm.damping_max = 1.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 0.3, 1.0], [Color(1, 1, 1, 1), Color(1, 0.75, 0.4, 1), Color(1, 0.4, 0.15, 0)])
	var sp := _sys(int((14 + 30 * k) * q) + 4, 1.1, pm, spark_mat, sq)
	sp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sp.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	sp.explosiveness = 1.0
	return sp


## A cook-off's smoke: burning propellant and stowage, as black as fuel smoke.
func _cookoff_smoke(k: float) -> GPUParticles3D:
	var pm := _pm(Vector3.UP, 40.0, 1.0, 2.5, Vector3(WIND.x * 0.8, 0.6, WIND.z * 0.8), 0.7 + k, 1.2 + 1.5 * k)
	pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.6)])
	# (burning propellant and the stowage round it: smoke as black as burning
	# fuel's, lit orange from inside only at its root, never a pale cloud)
	pm.color_ramp = _cookoff_smoke_ramp()
	pm.scale_min *= FUEL_GROW
	pm.scale_max *= FUEL_GROW
	var sm := _sys(int(4 + 6 * k), 2.6, pm, flare_smoke_mat)
	baked(sm, 16.0, 50.0)
	_sooty(sm)
	return sm


## A cook-off's jet: flame driven hard out of the hatch by the burning charges,
## a narrow column several metres high, with sparks thrown up its core
## (narrow and fast, a torch's flame rather than a bonfire's: tongues
## no wider than the hatch, thrown up hard and swelling only near the
## top, where the column slows and rolls over into its smoke)
func _cookoff_jet(q: float, sq: QuadMesh) -> Array[GeometryInstance3D]:
	var parts: Array[GeometryInstance3D] = []
	var pm := _pm(Vector3.UP, 5.0, 12.0, 17.0, Vector3(0, -1.0, 0) + WIND * 1.2, 0.7, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 1.2
	pm.damping_max = 2.0
	pm.scale_curve = _curve([Vector2(0, 0.8), Vector2(0.5, 0.9), Vector2(1, 1.3)])
	var fl := _sys(int(56 * q) + 14, 0.55, pm, jet_flame_mat)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.3
	Mats.set_inst(fl, &"seed", randf() * 100.0)
	var jf := part(fl)
	jf.name = "Jet"
	parts.append(jf)
	# its cap: black smoke thrown up with the flame, rolling out at the
	# top of the column several metres over the hull
	pm = _pm(Vector3.UP, 6.0, 8.0, 11.0, Vector3(WIND.x, 0.8, WIND.z), 1.2, 2.0)
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.scale_curve = _curve([Vector2(0, 0.3), Vector2(0.35, 1.0), Vector2(1, 2.2)])
	pm.color_ramp = _cookoff_smoke_ramp()
	pm.scale_min *= FUEL_GROW
	pm.scale_max *= FUEL_GROW
	var cap := _sys(int(10 * q) + 4, 2.2, pm, flare_smoke_mat)
	cap.one_shot = false
	cap.explosiveness = 0.0
	baked(cap, 16.0, 50.0)
	_sooty(cap)
	var jc := part(cap)
	jc.name = "Jet"
	parts.append(jc)
	# and the moment it goes: a blinding fireball bursting out of the
	# hatch, the first thing anyone sees of a cook-off, from any angle
	pm = _pm(Vector3.UP, 70.0, 2.0, 5.0, Vector3(0, 2.0, 0), 1.8, 2.8)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 3.0
	pm.damping_max = 5.0
	pm.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 1.2)])
	var ball := _sys(int(10 * q) + 6, 0.45, pm, jet_flame_mat)
	ball.explosiveness = 0.9
	Mats.set_inst(ball, &"seed", randf() * 100.0)
	parts.append(part(ball))
	pm = _pm(Vector3.UP, 12.0, 10.0, 18.0, Vector3(0, -6.0, 0) + WIND, 0.6, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.5, 0.2, 0)])
	var js := _sys(int(36 * q) + 8, 1.0, pm, spark_mat, sq)
	js.one_shot = false
	js.explosiveness = 0.0
	js.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	js.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	var jsp := part(js)
	jsp.name = "Jet"
	parts.append(jsp)
	return parts


var _hole_tex: ImageTexture


## A shell hole through masonry, as a decal (Structure._draw_holes), made the
## first time one's wanted: the ragged black of the room behind it, a rim of
## broken brick round that (render and plaster spall off a wider ring than the
## brick under them breaks), then the scar of the blast, the face chipped
## pale and smudged with soot, fading out.
func hole_texture() -> ImageTexture:
	if _hole_tex != null:
		return _hole_tex
	var ss := 128
	var img := Image.create(ss, ss, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.frequency = 0.05
	n.fractal_octaves = 3
	n.seed = 11
	var brick := Color(0.42, 0.26, 0.2)
	var mortar := Color(0.55, 0.52, 0.47)
	for y in ss:
		for x in ss:
			var p := Vector2(x - ss * 0.5, y - ss * 0.5) / (ss * 0.5)
			var r := p.length()
			var ang := atan2(p.y, p.x)
			# (torn, not drilled: a few big lobes where courses gave way, and
			# small bites out of the edge)
			var a := Vector2(cos(ang), sin(ang))
			# ((the noise is sampled round a circle: its radius sets how many
			# lobes - about four - and bites))
			var lobes := n.get_noise_2d(a.x * 13.0, a.y * 13.0) * 0.28
			var jag := lobes + n.get_noise_2d(a.x * 90.0 + 90.0, a.y * 90.0) * 0.06 + n.get_noise_2d(x * 2.0, y * 2.0) * 0.04
			var hole := 0.3 + jag
			var rim := hole + 0.06 + maxf(n.get_noise_2d(x * 1.3 + 50.0, y * 1.3), 0.0) * 0.22
			var grain := n.get_noise_2d(x * 6.0, y * 6.0) * 0.5 + 0.5
			var col: Color
			var al := 1.0
			if r < hole:
				# the dark of the room behind, a little light on its far side
				var v := 0.025 + 0.03 * clampf((p.y + 0.3) * 0.5, 0.0, 1.0)
				col = Color(v, v * 0.95, v * 0.9)
			elif r < rim:
				# the broken edge: brick ends and mortar, darker inward where
				# it's in the hole's shadow
				var t := (r - hole) / maxf(rim - hole, 0.01)
				col = brick.lerp(mortar, 0.25 + 0.5 * grain * grain).darkened(0.3 + 0.4 * (1.0 - t))
			else:
				# the blast's scar: spalled pale near, sooty in streaks, fading
				var t := clampf((r - rim) / maxf(1.0 - rim, 0.01), 0.0, 1.0)
				var streak := 0.5 + 0.5 * sin(ang * 11.0 + n.get_noise_2d(x * 0.6, y * 0.6) * 5.0)
				col = mortar.lerp(Color(0.05, 0.045, 0.04), clampf(0.35 + 0.5 * streak + 0.3 * t, 0.0, 1.0))
				al = (1.0 - smoothstep(0.0, 1.0, t)) * (0.55 + 0.35 * grain) * (0.6 + 0.4 * streak)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, al))
	img.generate_mipmaps()
	_hole_tex = ImageTexture.create_from_image(img)
	return _hole_tex


var _brands_flying: Array = []  # [holder, from, to, t, secs, lift, wobble seed]


## A firebrand (Fires._brands): a burning fleck lofted out of a fire's column,
## floating and tumbling off downwind on an arc, shedding sparks, and coming
## down where the host says it lands. Looks only.
func firebrand(from: Vector3, to: Vector3) -> void:
	if _brands_flying.size() >= 24:
		return
	var d := Defs.flat(to - from).length()
	var pm := _pm(Vector3.UP, 180.0, 0.1, 0.5, Vector3(0, 0.6, 0) + WIND * 0.6, 0.6, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = _curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = _ramp([0.0, 0.4, 1.0], [Color(1, 1, 1, 1), Color(1, 0.6, 0.3, 0.8), Color(1, 0.4, 0.15, 0)])
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.12)
	var trail := _sys(14, 0.55, pm, spark_mat, q)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	trail.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	trail.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var h := part(trail)
	add_child(h)
	h.global_position = from
	set_emitting(h, true)
	# (a brand floats: a few metres a second however far it goes)
	_brands_flying.append([h, from, to, 0.0, clampf(d / 5.5, 1.6, 5.0), 2.5 + d * 0.18, randf() * 10.0])


func _tick_brands(dt: float) -> void:
	for i in range(_brands_flying.size() - 1, -1, -1):
		var b: Array = _brands_flying[i]
		var h: Node3D = b[0]
		if not is_instance_valid(h):
			_brands_flying.remove_at(i)
			continue
		b[3] = float(b[3]) + dt
		var u := clampf(float(b[3]) / float(b[4]), 0.0, 1.0)
		var from: Vector3 = b[1]
		var to: Vector3 = b[2]
		# up on the heat first, then a long drift down on the wind, fluttering
		var arc := sin(PI * sqrt(u)) * float(b[5])
		var w := float(b[6])
		var flutter := Vector3(sin(w + u * 17.0), 0.0, cos(w * 1.3 + u * 13.0)) * 0.6 * sin(PI * u)
		h.global_position = from.lerp(to, u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65) + Vector3(0, arc, 0) + flutter
		if u >= 1.0:
			set_emitting(h, false)
			get_tree().create_timer(0.8).timeout.connect(h.queue_free)
			_brands_flying.remove_at(i)


var _timed: Array = []  # [holder, t, fire_secs, smoke_secs]


## Burns for `fire_s` seconds, then smoulders for `smoke_s` more and frees itself.
func burn_for(h: Node3D, fire_s: float, smoke_s: float) -> void:
	_timed.append([h, 0.0, fire_s, smoke_s])
	set_burning(h, 1.0, 1.0)


## The thin grey thread a mortar bomb or a shell draws behind it, so its arc
## can be followed: a shell's base bleeding a little smoke, not a rocket's
## plume. Its emitter is a box down its local Z, which its owner stretches
## each frame over the way it came (Projectile._trail_along), so it lies as
## one fine line however far a frame carries the shell, and not as a string
## of pale discs.
## `k` scales how thick the trail is: 1 for a gunship's round or a missile's
## re-entry, much less for a field gun's shell (a base-bleed wisp at most).
func make_shell_trail(heavy := false, k := 1.0) -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 180.0, 0.02, 0.12, WIND * 0.3 + Vector3(0, 0.15, 0), 0.55 if not heavy else 0.75, 0.7 if not heavy else 0.95)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.02, 0.02, 0.02)
	pm.scale_curve = _curve([Vector2(0, 0.5), Vector2(1, 2.2)])
	pm.color_ramp = _ramp([0.0, 0.05, 1.0], [Color(0.8, 0.8, 0.79, 0.0), Color(0.78, 0.78, 0.77, (0.2 if heavy else 0.16) * k), Color(0.82, 0.82, 0.82, 0.0)])
	var life := 1.4 if heavy else 1.0
	var rate := (100.0 if gl else 560.0) * maxf(0.5, Settings.fx_mult())
	var p := _sys(int(rate * life), life, pm, smoke_mat)
	p.one_shot = false
	p.explosiveness = 0.0
	p.randomness = 0.1
	p.fixed_fps = 0  # (emitted as the frames come, not in clumps)
	p.emitting = true
	Mats.set_inst(p, &"density", 0.9)
	p.visibility_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 260, 400))
	return part(p)


## Rolling cloud left by a gun firing from an aircraft (toggle `emitting`).
func make_gun_smoke() -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 60.0, 0.5, 2.0, Vector3(0, 0.3, 0), 1.2, 2.2)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 2.0)])
	pm.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.55, 0.54, 0.52, 0.0), Color(0.5, 0.49, 0.47, 0.55), Color(0.62, 0.61, 0.6, 0.0)])
	var p := _sys(220, 2.6, pm, smoke_mat)
	p.one_shot = false
	p.explosiveness = 0.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-300, -80, -300), Vector3(600, 260, 600))
	return part(p)


## Rocket / missile exhaust trail (continuous, world space): the dense white
## smoke a motor pours out, a hand thick at the nozzle and swelling to a metre
## and more as it hangs behind, then thinning away on the wind. Its first two
## metres or so glow with the motor's heat; the flame's light on the rest of
## it comes from AirLights (Projectile.motor). `speed` (m/s) sets how many
## puffs it lays, about one every 20 cm (fewer in the browser, whose
## particles are worked on the CPU), so the trail is a line and not a
## string of beads; `along` makes its emitter a box down its local Z, which
## its owner stretches each frame over the way it flew (emission_box_extents).
const TRAIL_LIFE := 2.4


func make_trail(speed := 60.0, along := false) -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 180.0, 0.05, 0.3, WIND * 0.25 + Vector3(0, 0.25, 0), 0.9, 1.2)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = _curve([Vector2(0, 0.45), Vector2(0.1, 1.0), Vector2(1, 2.4)])
	pm.color_ramp = _ramp([0.0, 0.01, 0.35, 1.0], [Color(0.88, 0.87, 0.85, 0.2), Color(0.88, 0.87, 0.85, 0.42), Color(0.84, 0.83, 0.81, 0.26), Color(0.8, 0.79, 0.77, 0.0)])
	if along:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.03, 0.03, 0.03)
	var rate := clampf((speed if speed > 0.0 else 60.0) / 0.2, 40.0, 150.0 if gl else 360.0) * maxf(0.5, Settings.fx_mult())
	var t := _sys(int(rate * TRAIL_LIFE), TRAIL_LIFE, pm, smoke_mat)
	t.one_shot = false
	t.explosiveness = 0.0
	t.randomness = 0.1
	t.fixed_fps = 0
	t.visibility_aabb = AABB(Vector3(-120, -20, -120), Vector3(240, 60, 240))
	Mats.set_inst(t, &"heat", 0.6)
	Mats.set_inst(t, &"heat_fade", 0.035 / TRAIL_LIFE)
	Mats.set_inst(t, &"density", 0.85)
	t.emitting = true
	return part(t)


## How much the flames light their own smoke (1; FL_DEBUG_AIR_FLIP_GLOW
## turns it off and on for comparisons).
var fire_glow_k := 1.0
## The flames' light on the smoke rising off them (sRGB-ish multiplier on the
## smoke's own colour): a dull orange-red, at most what the flames give.
const FIRE_SMOKE_GLOW := Vector3(0.95, 0.28, 0.06)


## The fire's light on its own smoke: each puff is lit dull orange as it
## leaves the flames and goes dark grey as it climbs away from them (the smoke
## shader fades it with the puff's age), so the undersides of the billows near
## the fire glow, mottled as the smoke is, and only where there's smoke.
func _smoke_glow(h: Node3D, fire: float) -> void:
	var s := h.get_node_or_null("Smoke") as GeometryInstance3D
	if s == null:
		return
	# (a fuel fire's smoke is lit from its vent alone; a burning house or wood
	# puts a whole roof of flame under its darker smoke)
	var k := 1.0 if s.has_meta(&"fuel_smoke") else 1.3 * clampf(fire * 1.2, 0.0, 1.0)
	Mats.set_inst(s, &"local_light", FIRE_SMOKE_GLOW * k * fire_glow_k)


## Every fire's light on its smoke at once (for the off/on comparison).
func set_fire_glow(k: float) -> void:
	fire_glow_k = k
	for b: Variant in _burners:
		if is_instance_valid(b):
			_smoke_glow(b, float(b.get_meta("fire", 0.0)))


func set_burning(h: Node3D, fire: float, smoke: float) -> void:
	if h == null or not is_instance_valid(h):
		return
	var f := h.get_node("Fire") as GeometryInstance3D
	var e := h.get_node("Embers") as GeometryInstance3D
	var s := h.get_node("Smoke") as GeometryInstance3D
	var fx := Settings.fx_mult()
	var grille := h.has_meta(&"engine_grille")
	if grille:
		smoke = maxf(fire, smoke)
		Mats.set_inst(s, &"grille_heat", fire)
	_burn_flames(h, f, e, fire, fx, grille)
	_burn_brands(h, fire, fx)
	_burn_smoke(h, s, fire, smoke, fx)
	_burn_sound(h, fire)
	h.set_meta("fire", fire)
	_smoke_glow(h, fire)
	_show_while_burning(h, f, e, s)


## A burning thing's flames and embers, as strong as its fire.
func _burn_flames(h: Node3D, f: GeometryInstance3D, e: GeometryInstance3D, fire: float, fx: float, grille: bool) -> void:
	set_emitting(f, fire > 0.02 and not grille and not h.has_meta(&"no_flames"))
	if is_emitting(f):
		set_ratio(f, clampf((0.25 + 0.75 * fire) * fx, 0.05, 1.0))
		# a fire dying down burns low
		if not f.has_meta(&"own_sizes"):
			pm_set(f, &"scale_max", float(pm_get(f, &"scale_min")) * (1.15 + 0.6 * fire))
	set_emitting(e, fire > 0.2)
	if is_emitting(e):
		set_ratio(e, clampf(fire * fx, 0.05, 1.0))


## The burning brands a roaring fire throws (Fires._brands).
func _burn_brands(h: Node3D, fire: float, fx: float) -> void:
	var br := h.get_node_or_null("Brands") as GeometryInstance3D
	if br:
		# (only a fire that's roaring throws them: Fires._brands)
		set_emitting(br, fire > 0.6)
		if is_emitting(br):
			set_ratio(br, clampf((fire - 0.5) * 2.0 * fx, 0.05, 1.0))
		br.visible = fire > 0.6


## A burning thing's smoke: black while it burns, paling as it goes out.
func _burn_smoke(h: Node3D, s: GeometryInstance3D, fire: float, smoke: float, fx: float) -> void:
	set_emitting(s, smoke > 0.02)
	if is_emitting(s) and h.has_meta(&"smoke_kind"):
		# a fire going out stops pouring soot: what smoulders on after it is
		# thin pale smoke, grey-white off wood and even off a burnt-out hulk
		# (in eighths, so the browser build's copies of the material stay few)
		# (only once the flames are all but out: while anything still burns
		# a wreck pours black)
		var pale := snappedf(clampf(1.0 - fire / 0.15, 0.0, 1.0) * 0.8, 0.125)
		var sc: Variant = Mats.get_inst(s, &"smoulder_col")
		if sc is Vector4 and not is_equal_approx((sc as Vector4).w, pale):
			var v: Vector4 = sc
			v.w = pale
			Mats.set_inst(s, &"smoulder_col", v)
	if is_emitting(s):
		# A smouldering vent still emits continuously. Modulate its density
		# so adjacent billows overlap even before the flames take hold.
		if s.has_meta(&"fuel_smoke"):
			set_ratio(s, fx)
			# (a wreck burning low still pours thick black smoke: it thins
			# only once there's little left alight)
			Mats.set_inst(s, &"smoke_density", clampf(smoke * 1.8, 0.0, 1.0))
		else:
			set_ratio(s, clampf(smoke * fx, 0.05, 1.0))


## A fire's roar, as loud as it burns, and only while it does.
func _burn_sound(h: Node3D, fire: float) -> void:
	var snd := h.get_node_or_null("Snd") as AudioStreamPlayer3D
	if snd and snd.stream:
		snd.volume_db = linear_to_db(maxf(fire, 0.001)) - 6.0 + 3.0 * float(h.get_meta("k", 1.0))
		if fire > 0.02 and not snd.playing and snd.is_inside_tree():
			snd.play(randf() * 3.0)
		elif fire <= 0.02 and snd.playing:
			snd.stop()


## A fire's parts are shown while it burns or smokes, and hidden once the
## last of its smoke has drifted away.
func _show_while_burning(h: Node3D, f: GeometryInstance3D, e: GeometryInstance3D, s: GeometryInstance3D) -> void:
	if is_emitting(f) or is_emitting(s):
		f.visible = true
		e.visible = true
		s.visible = true
		if h.has_meta("off_at"):
			h.remove_meta("off_at")
	elif f.visible and not h.has_meta("off_at"):
		# hide once the last of the smoke has drifted away
		h.set_meta("off_at", Time.get_ticks_msec() / 1000.0 + float(s.get(&"lifetime")) + 1.0)


## A shell in the water: a white column thrown up and falling back, a crown
## of spray blown out low, and on the surface a ring of foam running outward
## from a boil where the column came down.
func splash(p: Vector3, size: float) -> void:
	var k := clampf(size, 0.4, 2.6)
	var lift := sqrt(k)
	# Slow spray fills the base while faster sheets rise, narrow and fall into the foam.
	var col := _pm(Vector3.UP, 12.0, 2.0 * lift, 17.0 * lift, Vector3(0, -25, 0), 0.5 * k, 1.1 * k)
	col.angle_min = -24.0
	col.angle_max = 24.0
	col.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	col.emission_sphere_radius = 0.65 * k
	col.scale_curve = _curve([Vector2(0, 0.35), Vector2(0.4, 1.0), Vector2(1, 0.45)])
	col.color_ramp = _ramp([0.0, 0.06, 0.6, 1.0], [Color(0.95, 0.97, 0.98, 0.0), Color(0.96, 0.98, 0.99, 1.0), Color(0.88, 0.91, 0.93, 0.55), Color(0.85, 0.88, 0.9, 0.0)])
	var c := _sys(int(56 * k), 1.9 + 0.20 * k, col, spray_mat, Res.quad(Vector2(0.85, 2.2)))
	c.explosiveness = 0.80
	Mats.set_inst(c, &"density", 0.85)
	var sp := _pm(Vector3.UP, 65.0, 3.0 * lift, 8.5 * lift, Vector3(0, -8.0, 0), 0.4 * k, 0.9 * k)
	sp.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.92, 0.95, 0.96, 0.0), Color(0.92, 0.95, 0.96, 0.8), Color(0.9, 0.93, 0.94, 0.0)])
	var s := _sys(int(44 * k), 1.3, sp, spray_mat)
	var ring := _pm(Vector3.UP, 88.0, 2.5 * k, 5.0 * k, Vector3.ZERO, 1.0 * k, 2.2 * k)
	ring.damping_min = 2.0
	ring.damping_max = 3.0
	ring.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(0.9, 0.93, 0.92, 0.0), Color(0.9, 0.93, 0.92, 0.55), Color(0.88, 0.9, 0.9, 0.0)])
	var r := _sys(int(16 * k), 2.6, ring, spray_mat)
	for ps: GeometryInstance3D in [part(c), part(s), part(r)]:
		add_child(ps)
		ps.global_position = p + Vector3(0, 0.1, 0)
		set_emitting(ps, true)
		get_tree().create_timer(4.5).timeout.connect(ps.queue_free)
	var wv := water_view()
	if wv:
		wv.foam(p, 2.2 + 3.2 * k, 7.0 + 3.0 * k, WaterView.RING)
		wv.foam(p, 1.2 + 1.4 * k, 5.0 + 2.0 * k, WaterView.BOIL)


func water_view() -> WaterView:
	return world.atmo.water_view if world.atmo else null


## Spray thrown off the bows of a boat going hard (continuous; emitting follows speed).
func make_spray(size: float) -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 70.0, 1.5, 3.5, Vector3(0, -9.8, 0), 0.35 * size, 0.8 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.9 * size, 0.05, 0.6)
	pm.scale_curve = _curve([Vector2(0, 0.5), Vector2(1, 1.3)])
	pm.color_ramp = _ramp([0.0, 0.1, 1.0], [Color(0.93, 0.95, 0.96, 0.0), Color(0.93, 0.95, 0.96, 0.6), Color(0.9, 0.92, 0.93, 0.0)])
	var d := _sys(int(26 * size), 0.9, pm, spray_mat)
	d.one_shot = false
	d.explosiveness = 0.0
	d.emitting = false
	d.local_coords = false
	d.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 8, 24))
	return part(d)


## How hard a bow drives into the water coming at it (0 to 1): `dig` is how
## far (m) the sea stands above where she's holding her bow, `k` her speed as
## a share of her best. A light boat slaps into every wave; a ship shoulders
## most aside and plunges only into the big ones; none of them when dawdling.
static func bow_slam(dig: float, k: float, weight: int) -> float:
	var need := 0.03 if weight <= 0 else (0.045 if weight == 1 else 0.08)
	return clampf((dig - need) / need, 0.0, 1.0) * smoothstep(0.15, 0.45, k)


## The sheets of spray a bow throws out as it drives into a wave: two
## emitters, port and starboard, to hang at her stem (she faces -Z) and
## restart at each slam (see Vehicle._boat_view).
func make_bow_sheets(size: float) -> Array:
	var out: Array = []
	var lift := sqrt(size)
	for s: float in [-1.0, 1.0]:
		var pm := _pm(Vector3(s * 0.9, 0.8, -0.25).normalized(), 24.0, 3.5 * lift, 8.5 * lift, Vector3(0, -14.0, 0), 0.5 * size, 1.3 * size)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.15 * size, 0.1, 1.2 * size)
		pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(0.5, 1.0), Vector2(1, 1.5)])
		pm.color_ramp = _ramp([0.0, 0.08, 0.55, 1.0], [Color(0.95, 0.97, 0.98, 0.0), Color(0.95, 0.97, 0.98, 0.85), Color(0.9, 0.93, 0.94, 0.45), Color(0.88, 0.91, 0.92, 0.0)])
		var d := _sys(int(30 * size), 1.1, pm, spray_mat)
		d.explosiveness = 0.86
		d.visibility_aabb = AABB(Vector3(-14, -3, -14), Vector3(28, 12, 28))
		out.append(part(d))
	return out


# --- a boat going down ---------------------------------------------------------------

var _sinking: Array = []  # [holder, model, its transform afloat, t, seconds, hull, roll, pitch, burner, next boil]
var _flotsam: Array = []  # [node, drift, spin, t, life, size]


## A boat sunk: her model (handed over by the vehicle as it's cleared away)
## floods and settles, lists over and goes down by the head or the stern,
## burning till the water closes over the fire; foam boils up along her as
## the air comes out, and she leaves a slick of oil with wreckage in it. A
## small boat swamps and rolls; a ship takes longer, her bow or stern rising
## as she goes.
func sink(model: Node3D, burner: Node3D, xf: Transform3D, hull: Vector3) -> void:
	var h := Node3D.new()
	add_child(h)
	h.transform = xf
	h.add_child(model)
	var big := hull.z > 14.0
	if burner:
		model.add_child(burner)
		burner.transform = model.transform.affine_inverse() * burner.transform
		set_burning(burner, 1.0, 1.0)
	var roll := (1.0 if randf() < 0.5 else -1.0) * (randf_range(0.22, 0.4) if big else randf_range(0.6, 1.4))
	var pitch := (1.0 if randf() < 0.5 else -1.0) * (randf_range(0.2, 0.4) if big else randf_range(0.08, 0.22))
	_sinking.append([h, model, model.transform, 0.0, 9.0 + hull.z * 0.6, hull, roll, pitch, burner, 0.0])
	var wv := water_view()
	if wv:
		wv.foam(xf.origin, hull.z * 0.5 + 2.0, 8.0, WaterView.BOIL)
		wv.foam(xf.origin, hull.z * 0.7 + 3.0, 6.0, WaterView.RING)


func _tick_sinking(dt: float) -> void:
	var wv := water_view()
	for i in range(_sinking.size() - 1, -1, -1):
		var sk: Array = _sinking[i]
		var h: Node3D = sk[0]
		var m: Node3D = sk[1]
		sk[3] += dt
		var u: float = sk[3] / float(sk[4])
		var hull: Vector3 = sk[5]
		# she settles fast as she floods, hangs a while listing over, then goes
		var deep := hull.y + 3.5
		var y := -0.6 * smoothstep(0.0, 0.2, u) - (deep - 0.6) * pow(smoothstep(0.2, 1.0, u), 2.0)
		var roll: float = float(sk[6]) * smoothstep(0.0, 0.55, u)
		var pitch: float = float(sk[7]) * pow(smoothstep(0.15, 0.95, u), 1.4)
		if is_instance_valid(m):
			m.transform = Transform3D(Basis.from_euler(Vector3(pitch, 0.0, roll)), Vector3(0, y, 0)) * (sk[2] as Transform3D)
		# the fire burns till the water reaches it
		var b: Variant = sk[8]
		if b != null and is_instance_valid(b) and (b as Node3D).global_position.y < WaterMap.LEVEL + 0.4:
			set_burning(b, 0.0, 0.0)
			sk[8] = null
		# the air coming out of her: foam boiling up along her length
		sk[9] -= dt
		if wv and sk[9] <= 0.0 and u < 0.97:
			sk[9] = randf_range(0.3, 0.6)
			var at := h.transform * Vector3(randf_range(-0.4, 0.4) * hull.x, 0, randf_range(-0.45, 0.45) * hull.z)
			wv.foam(at, randf_range(1.4, 2.4) * maxf(1.0, hull.x * 0.45), randf_range(3.0, 5.0), WaterView.BOIL)
		if u >= 1.0:
			if wv:
				wv.foam(h.position, hull.z * 0.45 + 2.5, 9.0, WaterView.BOIL)
				wv.foam(h.position, hull.z * 1.1 + 6.0, 150.0, WaterView.OIL)
			_wreckage(h.position, hull)
			h.queue_free()
			_sinking.remove_at(i)
	for i in range(_flotsam.size() - 1, -1, -1):
		var f: Array = _flotsam[i]
		var n: Node3D = f[0]
		f[3] += dt
		var age: float = f[3]
		var life: float = f[4]
		f[1] = (f[1] as Vector3) * exp(-dt * 0.08)
		n.position += (f[1] as Vector3) * dt
		n.rotation.y += float(f[2]) * dt
		# bobbing on the swell, waterlogged in the end and gone
		var swell := wv.height_at(n.position) if wv else 0.0
		var sunk := smoothstep(life - 8.0, life, age) * float(f[5]) * 1.5
		n.position.y = WaterMap.LEVEL + swell + 0.03 * sin(age * 1.7 + float(i)) - sunk
		n.rotation.x = 0.12 * sin(age * 1.3 + float(i) * 2.1)
		n.rotation.z = 0.1 * sin(age * 1.1 + float(i))
		if age >= life:
			n.queue_free()
			_flotsam.remove_at(i)


## What floats up from a wreck: planks, crates, cushions, a life jacket,
## drifting apart on the slick.
func _wreckage(p: Vector3, hull: Vector3) -> void:
	var cols := [Color(0.55, 0.44, 0.3), Color(0.46, 0.37, 0.26), Color(0.62, 0.62, 0.6), Color(0.9, 0.4, 0.08), Color(0.75, 0.73, 0.68)]
	var big := 1.0 if hull.z < 14.0 else 1.5
	for i in int(clampf(hull.z * 0.6, 6.0, 16.0)):
		var b := MeshInstance3D.new()
		var sz := randf_range(0.25, 0.8) * big
		b.mesh = Res.box(Vector3(sz, sz * 0.22, sz * randf_range(0.6, 2.8)))
		b.material_override = Res.mat(cols[i % cols.size()])
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.position = p + Vector3(randf_range(-0.6, 0.6) * hull.x, 0, randf_range(-0.4, 0.4) * hull.z)
		b.rotation.y = randf() * TAU
		var drift := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)) * randf_range(0.2, 0.8)
		_flotsam.append([b, drift, randf_range(-0.25, 0.25), 0.0, randf_range(50.0, 90.0), sz * 0.3])


## Dust kicked up behind a moving vehicle (continuous; emitting follows speed):
## a low skirt of it thrown off the wheels or the tracks, on every setting.
func make_dust(size: float, track := false) -> GeometryInstance3D:
	var pm := _pm(Vector3.UP, 50.0, 0.6, 1.4, Vector3(0, 0.1, 0) + WIND * 0.4, 1.4 * size, 2.4 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.20, 0.07, 0.28) if track else Vector3(1.1 * size, 0.1, 0.4)
	pm.damping_min = 0.4
	pm.damping_max = 0.7
	pm.scale_curve = _curve([Vector2(0, 0.45), Vector2(1, 1.4)])
	var a0 := 0.3 if track else 0.42
	pm.color_ramp = _ramp([0.0, 0.12, 1.0], [Color(0.7, 0.6, 0.46, 0.0), Color(0.7, 0.6, 0.46, a0), Color(0.74, 0.65, 0.52, 0.0)])
	var d := _sys(int(16 * size) if track else int(22 * size), 1.8 if track else 2.4, pm, dust_haze_mat)
	d.one_shot = false
	d.explosiveness = 0.0
	d.emitting = false
	d.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 12, 40))
	var near := part(d)
	# The cloud a vehicle leaves over dry ground: thrown up hardest just
	# behind it, then slowing, spreading and thinning into a broad band of
	# haze that hangs along its route and drifts off downwind, seen from far
	# off. With volumetric fog the air itself carries it (DustTrails);
	# without (Low, the browser) this does. (Its lift must outlast its drag,
	# or it sits flat on the ground.)
	pm = _pm(Vector3.UP, 25.0, 0.8, 1.5, Vector3(0, 0.04, 0) + WIND * 0.6, 3.6 * size, 5.4 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.4, 0.3, 0.6) if track else Vector3(1.2 * size, 0.3, 0.6)
	pm.damping_min = 0.2
	pm.damping_max = 0.3
	pm.scale_curve = _curve([Vector2(0, 0.35), Vector2(0.3, 1.0), Vector2(1, 2.3)])
	pm.color_ramp = _ramp([0.0, 0.1, 0.5, 1.0], [Color(0.72, 0.61, 0.46, 0.0), Color(0.72, 0.61, 0.46, 0.36), Color(0.75, 0.65, 0.51, 0.2), Color(0.78, 0.7, 0.57, 0.0)])
	# (many faint sprites overlapping into one band, not a few lumps)
	var b := _sys(int(24 * size) if track else int(36 * size), 7.0, pm, dust_haze_mat)
	b.one_shot = false
	b.explosiveness = 0.0
	b.randomness = 0.4
	b.emitting = false
	b.visibility_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 30, 120))
	b.name = "Billow"
	b.position.y = 0.4
	var billow := part(b)
	near.add_child(billow)
	near.set_meta(&"billow", billow)
	return near


## Starts or stops a vehicle's dust (make_dust): the puffs at its wheels, and
## the billow behind it where the air doesn't carry the dust itself.
static func set_dust(d: GeometryInstance3D, on: bool) -> void:
	set_emitting(d, on)
	# (get_meta with a null default still complains about a missing key)
	var b: GeometryInstance3D = d.get_meta(&"billow") if d.has_meta(&"billow") else null
	if b:
		set_emitting(b, on and not (Settings.get_v("vol_fog") and not gl))


## The downwash of a helicopter low over the ground: dust blown out from
## under the rotor in a ring, rolling up as it spreads (over water, spray
## that falls back). A holder for both, sat on the ground under the aircraft;
## set_rotor_wash picks which and how much.
func make_rotor_wash(radius: float) -> Node3D:
	var h := Node3D.new()
	var k := clampf(radius / 5.0, 0.7, 1.6)
	for wet: bool in [false, true]:
		# low and outward: the air comes down, hits the ground and races out
		# along it, curling up a little at the edge
		var pm := _pm(Vector3.UP, 25.0, 0.3, 1.2, Vector3(0, -0.6, 0) if not wet else Vector3(0, -3.0, 0), (0.8 if wet else 1.5) * k, (1.8 if wet else 3.4) * k)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = radius * 0.8
		pm.emission_ring_inner_radius = radius * 0.2
		pm.emission_ring_height = 0.2
		pm.radial_accel_min = 9.0
		pm.radial_accel_max = 16.0
		pm.damping_min = 2.0
		pm.damping_max = 3.5
		pm.angular_velocity_min = -30.0
		pm.angular_velocity_max = 30.0
		pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(1, 1.0)])
		if wet:
			pm.color_ramp = _ramp([0.0, 0.12, 1.0], [Color(0.92, 0.94, 0.95, 0.0), Color(0.92, 0.94, 0.95, 0.42), Color(0.9, 0.92, 0.93, 0.0)])
		else:
			pm.color_ramp = _ramp([0.0, 0.15, 0.6, 1.0], [Color(0.6, 0.55, 0.45, 0.0), Color(0.6, 0.55, 0.45, 0.3), Color(0.62, 0.58, 0.5, 0.18), Color(0.64, 0.6, 0.52, 0.0)])
		# Dust leaves the rotor disc as a shallow sheet, then lifts and loses density.
		# Spray is heavier and falls back into the water.
		if not wet:
			pm.emission_ring_inner_radius = radius * 0.42
			pm.gravity = WIND * 0.46 + Vector3.UP * 0.48
			pm.radial_accel_min = 11.0
			pm.radial_accel_max = 18.0
			pm.damping_min = 1.0
			pm.damping_max = 1.75
			pm.angle_min = -8.0
			pm.angle_max = 8.0
			pm.angular_velocity_min = -5.0
			pm.angular_velocity_max = 5.0
			pm.scale_curve = _curve([Vector2(0, 0.28), Vector2(0.26, 0.9), Vector2(1, 1.8)])
		var sheet: Mesh = null if wet else Res.quad(Vector2(2.6, 0.69))
		var d := _sys(int((40 if wet else 64) * k), 1.2 if wet else 2.4, pm, smoke_mat, sheet)
		d.one_shot = false
		d.explosiveness = 0.0
		d.emitting = false
		d.visibility_aabb = AABB(Vector3(-radius * 3.0, -2, -radius * 3.0), Vector3(radius * 6.0, 10, radius * 6.0))
		Mats.set_inst(d, &"density", 0.7)
		h.add_child(part(d))
	return h


## How hard the downwash is blowing (0 to 1), over water or dry ground.
static func set_rotor_wash(h: Node3D, strength: float, wet: bool) -> void:
	var on := strength > 0.06
	for i in 2:
		var p := h.get_child(i) as GeometryInstance3D
		var want := on and wet == (i == 1)
		if want != is_emitting(p):
			set_emitting(p, want)
		if want:
			set_ratio(p, clampf(strength, 0.2, 1.0))


## High effects trace the screen through its depth. Lower settings and the
## browser use particles, with fog where the renderer supports it.
func make_smoke_screen() -> Node3D:
	var h := Node3D.new()
	if not gl and Settings.fx_mult() > 0.65:
		var volume := MeshInstance3D.new()
		volume.name = "ScreenVolume"
		volume.mesh = Res.box(Vector3.ONE)
		volume.material_override = screen_volume_mat
		volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		volume.visible = false
		h.add_child(volume)
		return h
	# (it hugs the ground as it rolls off downwind: the cloud is as heavy as the
	# air round it, nothing like a fire's hot smoke)
	var pm := _pm(Vector3.UP, 60.0, 0.35, 1.15, Fires.WIND * 0.68 + Vector3.UP * 0.08, 2.3, 4.1)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.0
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.angular_velocity_min = -10.0
	pm.angular_velocity_max = 10.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 5.0
	pm.turbulence_influence_min = 0.01
	pm.turbulence_influence_max = 0.04
	pm.scale_curve = _curve([Vector2(0, 0.3), Vector2(0.3, 0.9), Vector2(1, 1.0)])
	pm.color_ramp = _ramp([0.0, 0.1, 0.7, 1.0], [Color(0.62, 0.62, 0.6, 0.0), Color(0.5, 0.5, 0.48, 0.75), Color(0.56, 0.56, 0.54, 0.35), Color(0.6, 0.6, 0.58, 0.0)])
	pm.scale_min *= FUEL_GROW
	pm.scale_max *= FUEL_GROW
	var s := _sys(60, 6.0, pm, flare_smoke_mat)
	s.one_shot = false
	s.explosiveness = 0.0
	s.randomness = 0.2
	s.name = "Smoke"
	# (from the bake's later frames: soft billows rolling over into the rags
	# they thin to, not the hard cauliflower of a blast's first seconds)
	baked(s, 30.0, 60.0)
	s.visibility_aabb = AABB(Vector3(-15, -2, -15), Vector3(30, 20, 30))
	s.emitting = false
	h.add_child(part(s))
	if gl:
		return h  # (OpenGL has no volumetric fog: the particles alone)
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	fv.size = Vector3(2, 2, 2)
	var fm := FogMaterial.new()
	fm.density = 0.0
	fm.albedo = Color(0.9, 0.9, 0.88)
	fm.edge_fade = 0.9
	fm.height_falloff = 0.15
	fv.material = fm
	fv.name = "Fog"
	h.add_child(fv)
	return h


func set_smoke_screen(h: Node3D, r: float) -> void:
	var volume := h.get_node_or_null("ScreenVolume") as MeshInstance3D
	if volume:
		# (FL_DEBUG_SMOKE_HIDE: the screen not drawn, its shadow still cast, to
		# see and measure the ground under it)
		volume.visible = r > 0.3 and not _hide_screens
		if volume.visible:
			volume.scale = Vector3(3.15, 1.36, 2.7) * r
			volume.position = (Fires.WIND * 0.58 + Vector3.UP * 0.44) * r
		return
	var s := h.get_node("Smoke") as GeometryInstance3D
	var fv := h.get_node_or_null("Fog") as FogVolume
	set_emitting(s, r > 0.3)
	if is_emitting(s):
		pm_set(s, &"emission_sphere_radius", maxf(0.6, r * 0.7))
		# (a screen is what hides men from the enemy: it must read as one
		# bank on any setting, not puffs with gaps the eye sees through)
		set_ratio(s, clampf(Settings.fx_mult() * 1.2, 0.7, 1.0))
	if fv == null:
		return
	var vol: bool = Settings.get_v("vol_fog")
	fv.visible = vol and r > 0.3
	if fv.visible:
		fv.size = Vector3(r * 2.4, r * 1.3, r * 2.4)
		fv.position = Vector3(0, r * 0.45, 0)
		(fv.material as FogMaterial).density = clampf(r / 6.5, 0.0, 1.0) * 0.07


# --- per-frame ---------------------------------------------------------------------

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("vfx", t0)


func _view_process(dt: float) -> void:
	_rig_clock += dt
	_tick_plumes(dt)
	if not _brands_flying.is_empty():
		_tick_brands(dt)
	if not _sinking.is_empty() or not _flotsam.is_empty():
		_tick_sinking(dt)
	_tick_late_clods(dt)
	_tick_waves(dt)
	_tick_decals(dt)
	_tick_embers(dt)
	_tick_timed_burns(dt)
	_tick_burners()
	_tick_smoulders(dt)
	_tick_ground_fires(dt)
	_hide_old_rigs(dt)


## Clods thrown up by a blast land once the debris comes down.
func _tick_late_clods(dt: float) -> void:
	for i in range(_late_clods.size() - 1, -1, -1):
		var lc: Array = _late_clods[i]
		lc[2] -= dt
		if lc[2] <= 0.0:
			_add_clods(lc[0], lc[1])
			_late_clods.remove_at(i)


## Shockwave rings grow and fade, back to their pool.
func _tick_waves(dt: float) -> void:
	for i in range(_waves.size() - 1, -1, -1):
		var w: Array = _waves[i]
		w[1] += dt
		var k: float = w[1] / 0.32
		var mi: MeshInstance3D = w[0]
		if k >= 1.0:
			mi.visible = false
			_wave_pool.append(mi)
			_waves.remove_at(i)
			continue
		mi.scale = Vector3.ONE * (0.5 + 9.0 * float(w[2]) * sqrt(k))
		Mats.set_inst(mi, &"wave_t", k)


## Scorch decals fade over their last half minute.
func _tick_decals(dt: float) -> void:
	for i in range(_decals.size() - 1, -1, -1):
		var d: Array = _decals[i]
		d[1] += dt
		var a := clampf((float(d[2]) - d[1]) / 30.0, 0.0, 1.0)
		var dc: Decal = d[0]
		dc.modulate.a = a * float(d[3])
		if a <= 0.0:
			dc.queue_free()
			_decals.remove_at(i)


## Burnt-out fires' embers cool and go.
func _tick_embers(dt: float) -> void:
	for i in range(_embers.size() - 1, -1, -1):
		var em: Array = _embers[i]
		em[1] = float(em[1]) + dt
		var dc_e: Decal = em[0]
		var cool := 1.0 - float(em[1]) / float(em[3])
		if cool <= 0.0 or not is_instance_valid(dc_e):
			if is_instance_valid(dc_e):
				dc_e.queue_free()
			_embers.remove_at(i)
			continue
		# (cooling: bright at first, the last of it a dull red speckle)
		dc_e.emission_energy = EMBER_GLOW * cool * cool * cool * ember_flicker(_rig_clock, float(em[2]))
		dc_e.modulate.a = minf(1.0, cool * 3.0)


## Fires set to burn for a while (burn_for) die down, then their smoke.
func _tick_timed_burns(dt: float) -> void:
	for i in range(_timed.size() - 1, -1, -1):
		var tb: Array = _timed[i]
		if not is_instance_valid(tb[0]):
			_timed.remove_at(i)
			continue
		tb[1] += dt
		var fire := clampf(1.0 - (tb[1] - tb[2] * 0.6) / (tb[2] * 0.4), 0.0, 1.0)
		var smk := clampf(1.0 - (tb[1] - tb[2]) / maxf(1.0, tb[3]), 0.0, 1.0)
		set_burning(tb[0], fire, maxf(smk, 0.25 if fire > 0.0 else 0.0))
		if tb[1] > tb[2] + tb[3] + 8.0:
			tb[0].queue_free()
			_timed.remove_at(i)


## Fire lights flicker, and fires due out go out.
func _tick_burners() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# FL_DEBUG_STEADY_FIRE: fires hold one brightness, so pictures taken one
	# after another compare like with like
	if OS.has_environment("FL_DEBUG_STEADY_FIRE"):
		t = 0.0
	for i in range(_burners.size() - 1, -1, -1):
		if not is_instance_valid(_burners[i]):
			_burners.remove_at(i)
			continue
		var h: Node3D = _burners[i]
		var l := h.get_node("Glow") as OmniLight3D
		var f := float(h.get_meta("fire"))
		# fires flicker and gutter: a fast shimmer over slower surges
		var kk := float(h.get_meta("k", 1.0))
		l.light_energy = f * fire_light * (0.7 + 0.35 * kk) * (1.0 + 0.3 * sin(t * 17.0 + i * 1.7) + 0.2 * sin(t * 29.0 + i) + 0.25 * sin(t * 3.1 + i * 0.6)) if f > 0.02 else 0.0
		l.visible = f > 0.02 and not gl and not h.has_meta(&"unlit")  # (no fire light in the browser build: see Fx)
		if h.has_meta("off_at") and t > float(h.get_meta("off_at")):
			h.remove_meta("off_at")
			for nm: String in ["Fire", "Embers", "Smoke"]:
				(h.get_node(nm) as GeometryInstance3D).visible = false


## Smouldering fires smoke less and less, then go.
func _tick_smoulders(dt: float) -> void:
	for i in range(_smoulders.size() - 1, -1, -1):
		var sm: Array = _smoulders[i]
		var hs: Node3D = sm[0]
		if not is_instance_valid(hs):
			_smoulders.remove_at(i)
			continue
		sm[1] = float(sm[1]) + dt
		var left := 1.0 - float(sm[1]) / float(sm[2])
		if left > 0.0:
			if int(sm[1] * 2.0) != int((float(sm[1]) - dt) * 2.0):
				set_burning(hs, 0.0, 0.5 * left)
		elif float(sm[1]) > float(sm[2]) + 10.0:
			hs.queue_free()
			_smoulders.remove_at(i)
		elif is_emitting(hs.get_node("Smoke") as GeometryInstance3D):
			set_burning(hs, 0.0, 0.0)


## Grass fires' fronts creep outward and burn out into smoulders.
func _tick_ground_fires(dt: float) -> void:
	for i in range(_ground_fires.size() - 1, -1, -1):
		var gf: Array = _ground_fires[i]
		var hg: Node3D = gf[0]
		gf[1] = float(gf[1]) + dt
		var u := float(gf[1]) / float(gf[2])
		var r: float = gf[3]
		var ember: Decal = gf[5] if gf[5] != null and is_instance_valid(gf[5]) else null
		if u >= 1.0 or not is_instance_valid(hg):
			_ground_fires.remove_at(i)
			if is_instance_valid(hg):
				smoulder(hg, 12.0, false)
			if ember:
				_embers.append([ember, 0.0, randf(), EMBER_LIFE])
			continue
		# the fire front creeps outward, leaving black ground and no grass
		var gfl := hg.get_node("Fire") as GeometryInstance3D
		var ring := r * (0.4 + 0.6 * pow(u, float(hg.get_meta(&"pace", 0.5))))
		var lean: Vector2 = hg.get_meta(&"drive", Vector2.ZERO) * ring * 0.55
		var lean3 := Vector3(lean.x, 0.0, lean.y)
		if ember:
			# the burnt ground behind the front glows, coming up as it's burnt over
			ember.size = Vector3(ring * 2.2, 1.0, ring * 2.2)
			ember.emission_energy = EMBER_GLOW * smoothstep(0.0, 0.25, u) * ember_flicker(_rig_clock, float(i) * 0.37)
		pm_set(gfl, &"emission_ring_radius", ring)
		var burn: MeshInstance3D = hg.get_meta(&"burn", null)
		if burn:
			var bm := burn.material_override as ShaderMaterial
			bm.set_shader_parameter(&"front", ring)
			bm.set_shader_parameter(&"heat", 1.0 - smoothstep(0.75, 1.0, u) * 0.7)
		# the same flames to the metre of front as it lengthens
		var heat := 1.0 if int(gf[4]) == 0 else 0.4
		set_ratio(gfl, clampf((0.25 + 0.75 * heat) * maxf(0.7, Settings.fx_mult()) * ring / r, 0.05, 1.0))
		# (the band the ragged front wanders through, BURN_SHADER)
		pm_set(gfl, &"emission_ring_radius", ring * 1.15)
		# (a pool of spilt fuel burns all over until it's gone, not at a front)
		pm_set(gfl, &"emission_ring_inner_radius", 0.0 if hg.has_meta(&"pool") else ring * 0.7)
		gfl.position = lean3
		var gem := hg.get_node("Embers") as GeometryInstance3D
		gem.position = lean3
		var gsm := hg.get_node("Smoke") as GeometryInstance3D
		gsm.position = Vector3(lean3.x, gsm.position.y, lean3.z)
		pm_set(gsm, &"emission_ring_radius", ring * 1.05)
		pm_set(gsm, &"emission_ring_inner_radius", ring * 0.75)
		pm_set(gem, &"emission_ring_radius", ring * 1.1)
		pm_set(gem, &"emission_ring_inner_radius", ring * 0.8)
		hg.set_meta("ext", Vector3(ring, 0.25, ring))  # (the heat haze spreads with it)
		if u > 0.8 and int(gf[4]) == 0:
			gf[4] = 1
			set_fire(hg, 0.4)
		if world and world.atmo and world.atmo.grass and int(gf[1] / 3.0) != int((float(gf[1]) - dt) / 3.0):
			world.atmo.grass.scar(hg.global_position + lean3, ring * (1.0 + lean.length() / maxf(ring, 0.01) * 0.6) + 0.7, 1.0)  # (out over the singed edge, BURN_SHADER)


## Every half second, explosion rigs done playing are hidden.
func _hide_old_rigs(dt: float) -> void:
	_rig_check_t -= dt
	if _rig_check_t <= 0.0:
		_rig_check_t = 0.5
		for cls: Variant in _rigs:
			var life := RIG_LIFE + 1.0
			for r: Variant in _rigs[cls]:
				if _rig_clock - float(r.get_meta("t")) > life and r.has_meta("shown"):
					r.remove_meta("shown")
					for key: Variant in r.get_meta("layers"):
						(r.get_meta("layers")[key] as GeometryInstance3D).visible = false


# --- shaders (the long ones are in scripts/shaders/vfx/*.gdshaderinc) ------------

## Spray is drops, not vapour: where smoke is a soft billow, thrown water is
## a ragged cloud of specks with the air showing between them, thinning as it
## flies apart (put into SMOKE_SHADER for spray_mat).
const SPRAY_GRAIN := """float drops_a = texture(noise_tex, nuv * 7.0 + vec2(age * 0.25, -age * 0.4)).r;
	float drops_b = texture(noise_tex, nuv * 19.0 + vec2(0.61, age * 0.3)).g;
	a = min(a * smoothstep(0.4 + age * 0.12, 0.6 + age * 0.12, drops_a * 0.55 + drops_b * 0.45) * 1.7, 1.0);"""

## Dust a vehicle raises (make_dust). Not smoke: no billows rolling over
## each other, but a fine haze, smooth with faint wisps in it, wider than it
## is tall, thickest low down where the heavier grit falls back, and glowing
## where the sun is behind it, as fine dust scatters light forward. Each
## sprite is a wide low ellipse; many faint ones overlapping make one band.
## Two noise reads a pixel and no instance uniforms: cheap on any renderer.
static var DUST_HAZE_SHADER: String = preload("res://scripts/shaders/vfx/dust_haze.gdshaderinc").code


static var SMOKE_SHADER: String = preload("res://scripts/shaders/vfx/smoke.gdshaderinc").code

static var FLASH_SHADER: String = preload("res://scripts/shaders/vfx/flash.gdshaderinc").code

const SPARK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 hot : source_color = vec3(1.0, 0.62, 0.25);
uniform float intensity = 9.0;
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float core = (1.0 - smoothstep(0.0, 1.0, x)) * smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.65, 1.0, UV.y));
	ALBEDO = mix(hot, vec3(1.0, 0.9, 0.7), COLOR.g * 0.5) * intensity * core * COLOR.a;
	ALPHA = clamp(core * COLOR.a, 0.0, 1.0);
}
"""

const TRACER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.55, 0.22);
uniform float intensity = 6.0;
void fragment() {
	ALBEDO = col * intensity;
	ALPHA = 1.0;
}
"""

const WAVE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
instance uniform float wave_t = 0.0;
void fragment() {
	float facing = abs(dot(NORMAL, VIEW));
	float rim = pow(1.0 - facing, 2.0) * smoothstep(0.0, 0.25, facing);
	float k = 1.0 - wave_t;
	vec2 off = NORMAL.xy * rim * k * 0.03;
	vec3 c = textureLod(screen_tex, SCREEN_UV - off, 0.0).rgb;
	ALBEDO = c;
	ALPHA = clamp(rim * 1.6, 0.0, 0.55) * k * k;
}
"""


## A tongue of flame on a camera-facing quad (premultiplied: the hot core
## adds light, the cooler sooty edges darken what's behind). Round at the
## base, drawn up into a wavering point; hottest low down and early in its
## life, cooling to a dull red as it rises and fades.
static var FLAME_SHADER: String = preload("res://scripts/shaders/vfx/flame.gdshaderinc").code


## The ground a grass fire has burnt over (Vfx._burn_disc). A real grass fire
## is a thin line of flame working out across the field, bright where the
## grass is going up, black ground behind it with embers winking out in the
## ash, the line itself ragged where the grass grew thicker or thinner.
static var BURN_SHADER: String = preload("res://scripts/shaders/vfx/burn.gdshaderinc").code


## Char laid over a burning thing (as material_overlay): black creeping over
## it in blotches as `amount` rises, grey ash in places, cracked into blocks
## with embers glowing in the cracks while `glow` is up.
static var CHAR_SHADER: String = preload("res://scripts/shaders/vfx/char.gdshaderinc").code


static var ROOF_CHAR_SHADER: String = preload("res://scripts/shaders/vfx/roof_char.gdshaderinc").code


# --- lingering plumes ------------------------------------------------------------------
# A strike leaves smoke behind: a column that keeps billowing up out of the
# crater for a while, swelling and leaning downwind as it rises, and a haze of
# dust and smoke that rolls out along the ground and hangs there. Several hits
# close together feed the same plume, so a barrage builds one great drifting
# cloud over the target instead of a row of puffs. The emitters work in world
# space, so moving one to a new strike never cuts off the smoke already up.

func _build_plume(cls: String) -> Node3D:
	var spec: Array = PLUMES[cls]
	var k: float = spec[0]
	var h := Node3D.new()
	add_child(h)
	var pm := _pm(Vector3.UP, 24.0, 0.9 * k, 2.6 * k, Vector3(0.2, 0.22, 0.08), 2.0 * k, 3.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.1 * k
	pm.damping_min = 0.16
	pm.damping_max = 0.26
	pm.angular_velocity_min = -7.0
	pm.angular_velocity_max = 7.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6
	pm.turbulence_noise_scale = 9.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_curve = _curve([Vector2(0, 0.45), Vector2(0.2, 1.0), Vector2(0.6, 1.9), Vector2(1, 2.7)])
	pm.color_ramp = _ramp([0.0, 0.06, 0.25, 0.6, 1.0], [Color(0.12, 0.105, 0.09, 0.0), Color(0.13, 0.115, 0.1, 0.78), Color(0.21, 0.2, 0.19, 0.56), Color(0.32, 0.315, 0.31, 0.28), Color(0.42, 0.42, 0.41, 0.0)])
	pm.color_initial_ramp = _ramp([0.0, 1.0], [Color(0.82, 0.82, 0.82), Color(1.18, 1.14, 1.1)])
	var col := _sys(spec[1], spec[2], pm, smoke_mat)
	col.one_shot = false
	col.explosiveness = 0.0
	col.randomness = 0.6
	col.visibility_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 70, 90))
	Mats.set_inst(col, &"density", 0.85)
	Mats.set_inst(col, &"erode", 1.2)
	pm = _pm(Vector3(1, 0, 0), 180.0, 0.4 * k, 1.5 * k, Vector3(0.12, 0.012, 0.05), 3.0 * k, 5.0 * k)
	pm.flatness = 1.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 2.4 * k
	pm.emission_ring_inner_radius = 0.6 * k
	pm.emission_ring_height = 0.3
	pm.damping_min = 0.12
	pm.damping_max = 0.2
	pm.scale_curve = _curve([Vector2(0, 0.4), Vector2(0.3, 1.0), Vector2(1, 1.8)])
	pm.color_ramp = _ramp([0.0, 0.1, 0.6, 1.0], [Color(0.32, 0.29, 0.25, 0.0), Color(0.33, 0.3, 0.26, 0.24), Color(0.38, 0.36, 0.33, 0.14), Color(0.42, 0.41, 0.39, 0.0)])
	var hz := _sys(spec[3], spec[4], pm, smoke_mat)
	hz.one_shot = false
	hz.explosiveness = 0.0
	hz.randomness = 0.5
	hz.visibility_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 20, 90))
	Mats.set_inst(hz, &"density", 0.6)
	Mats.set_inst(hz, &"erode", 0.8)
	hz.position = Vector3(0, 0.6, 0)
	var cn := part(col)
	var hn := part(hz)
	h.add_child(cn)
	h.add_child(hn)
	h.set_meta("col", cn)
	h.set_meta("haze", hn)
	return h


func plume(p: Vector3, size: float) -> void:
	var cls := "L" if size >= 1.8 else "M"
	var spec: Array = PLUMES[cls]
	var emit: float = spec[5] * clampf(size / (2.3 if cls == "L" else 1.3), 0.6, 1.3)
	var life: float = spec[2]
	var ground := Vector3(p.x, world.ground_y(p) + 0.4 if world and p.y > -5.0 else p.y, p.z)
	# another hit right next to a plume still going: feed that one
	for e: Variant in _plumes.L + _plumes.M:
		if float(e[1]) < float(e[2]) and (e[0] as Node3D).global_position.distance_to(ground) < 7.0:
			e[1] = minf(float(e[1]), float(e[2]) * 0.25)
			e[2] = maxf(float(e[2]), emit)
			return
	var arr: Array = _plumes[cls]
	var pick: Variant = null
	var oldest: Variant = null
	for e: Variant in arr:
		if float(e[1]) > float(e[2]) + float(e[3]):
			pick = e
			break
		if oldest == null or float(e[1]) > float(oldest[1]):
			oldest = e
	if pick == null and arr.size() < int(MAX_PLUMES[cls]):
		pick = [_build_plume(cls), 0.0, emit, life]
		arr.append(pick)
	elif pick == null:
		pick = oldest  # its smoke already up keeps drifting: the emitters work in world space
	var node: Node3D = pick[0]
	node.global_position = ground
	pick[1] = 0.0
	# Sample once per activation, including when this holder is recycled.
	var strength := randf_range(0.42, 1.0)
	node.set_meta("strength", strength)
	pick[2] = emit * lerpf(0.65, 1.1, strength)
	pick[3] = life
	var fx := Settings.fx_mult()
	for key: String in ["col", "haze"]:
		var ps: GeometryInstance3D = node.get_meta(key)
		ps.visible = true
		if key == "col":
			var scale_k := float(spec[0]) * strength
			pm_set(ps, &"scale_min", 2.0 * scale_k)
			pm_set(ps, &"initial_velocity_max", 2.6 * scale_k)
			pm_set(ps, &"scale_max", 3.4 * scale_k)
		set_ratio(ps, clampf(fx * strength, 0.1, 1.0))
		Mats.set_inst(ps, &"seed", randf() * 100.0)
		set_emitting(ps, true)


## (view) The strikes' pillars of smoke still standing, as [where, seconds
## since it went up, how much smoke (0..1), how big]: the shade each throws
## (SmokeShadow).
func plume_columns() -> Array:
	var out := []
	for cls: Variant in _plumes:
		var big := float(PLUMES[cls][0])
		for e: Variant in _plumes[cls]:
			var node: Node3D = e[0]
			var t := float(e[1])
			var emit := float(e[2])
			var life := float(e[3])
			var col: GeometryInstance3D = node.get_meta("col")
			if not col.visible or t > emit + life:
				continue
			var amount := float(node.get_meta("strength", 1.0)) * smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(emit * 0.6, emit + life * 0.6, t))
			if amount > 0.02:
				out.append([node.global_position, t, amount, big])
	return out


func _tick_plumes(dt: float) -> void:
	var fx := clampf(Settings.fx_mult(), 0.1, 1.0)
	for cls: Variant in _plumes:
		for e: Variant in _plumes[cls]:
			e[1] = float(e[1]) + dt
			var t: float = e[1]
			var emit: float = e[2]
			var node: Node3D = e[0]
			var col: GeometryInstance3D = node.get_meta("col")
			var hz: GeometryInstance3D = node.get_meta("haze")
			if t < emit:
				# thick at first, thinning to a wisp before it stops
				set_ratio(col, clampf(fx * float(node.get_meta("strength")) * maxf(0.12, exp(-t / (emit * 0.45))), 0.05, 1.0))
				set_emitting(hz, t < emit * 0.4)
			elif is_emitting(col):
				set_emitting(col, false)
				set_emitting(hz, false)
			elif t > emit + float(e[3]) + 1.0 and col.visible:
				col.visible = false
				hz.visible = false
