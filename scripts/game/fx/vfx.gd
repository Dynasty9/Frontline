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
const SMALL_KINDS := ["dust", "smoke", "fire", "spark", "dirt_spurt", "brass", "water_spurt"]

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
var ember_mat: ShaderMaterial  # (burning flecks carried up out of a fire: FireViews)
var ash_fall: AshFall
var fleck_mat: ShaderMaterial  # (burning grass lifted off a grass fire: _grass_flecks)
var tracer_mat: ShaderMaterial
var wave_mat: ShaderMaterial
var fragment_light := Color(1.0, 0.95, 0.9)
var quad: QuadMesh
var blasts: BlastFlipbooks
var films: FilmedBlasts  # (the same blasts from footage, where the settings allow)
var _rigs := {"s": [], "m": [], "l": []}
var _small := {}  # kind -> [array, index]
var _waves: Array = []  # [mi, t, size]
var _wave_pool: Array = []
var _tread_prints: MultiMesh
var _next_print := 0
var _decals: Array = []  # [decal, t, life, initial strength]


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
	films = FilmedBlasts.new()
	films.vfx = self
	add_child(films)
	ash_fall = AshFall.new(self)
	add_child(ash_fall)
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
	films.prewarm(p)
	ash_fall.prewarm()
	for cls: String in ["s", "m", "l"]:
		var rig := _get_rig(cls)
		rig.global_position = p
		for key: Variant in rig.get_meta("layers"):
			_fire_layer(rig.get_meta("layers")[key], 1.0, 0.0)
	for kind: Variant in SMALL_KINDS:
		puff(kind, p)
	strike_plumes.start(p, 1.0)
	strike_plumes.start(p + Vector3(20, 0, 0), 2.4)
	var b := fire_views.make_burner(1.0)
	# Shader warm-up is not a battlefield heat source: it must not thaw snow.
	fire_views.burners.erase(b)
	# (and the dust and engine fires every vehicle brings: their curve and
	# ramp textures made now, not as the first vehicles arrive)
	for track: bool in [false, true]:
		vehicles.make_dust(1.0, track).free()
	var grille := fire_views.make_burner(0.7, true)
	fire_views.burners.erase(grille)
	# (lit and drawn: it keeps the smoke of puffs, which a standing fire no
	# longer has, and the first of those stopped the picture)
	add_child(grille)
	grille.global_position = p
	fire_views.burn_for(grille, 1.0, 1.0)
	add_child(b)
	b.global_position = p
	fire_views.burn_for(b, 1.0, 1.0)
	var ss := projectiles.make_smoke_screen()
	add_child(ss)
	ss.global_position = p
	projectiles.set_smoke_screen(ss, 3.0)
	var cm := MeshInstance3D.new()
	cm.mesh = Res.box(Vector3(1, 1, 1))
	cm.material_overlay = char_material()
	(cm.material_overlay as ShaderMaterial).set_shader_parameter("amount", 0.5)
	(cm.material_overlay as ShaderMaterial).set_shader_parameter("glow", 0.5)
	add_child(cm)
	cm.global_position = p
	var trail := projectiles.make_trail()
	add_child(trail)
	trail.global_position = p
	var flare := projectiles.make_flare_trail()
	add_child(flare)
	flare.global_position = p
	var grass := ground_fires.prewarm(p)
	_shockwave(p, 1.0)
	scorch(p, 1.0)
	# hide everything again once compiled: the prewarm smoke would otherwise
	# drift up out of the ground as stray puffs
	Vfx.when_drawn(get_tree(), func() -> void:
		for cls: String in ["s", "m", "l"]:
			for r: Variant in _rigs[cls]:
				if r.has_meta("shown"):
					continue
				for key: Variant in r.get_meta("layers"):
					(r.get_meta("layers")[key] as GeometryInstance3D).visible = false
		for kind: Variant in SMALL_KINDS:
			for e: Variant in _small[kind][0]:
				(e as GeometryInstance3D).visible = false
		strike_plumes.stop_all()
		b.queue_free()
		ss.queue_free()
		cm.queue_free()
		grille.queue_free()
		for lit: Node3D in grass:
			lit.queue_free()
		trail.queue_free())
	Vfx.when_drawn(get_tree(), flare.queue_free)


## Calls `then` once the effects lit out of sight have been drawn: some
## frames drawn and some time gone, whichever is later (a timer alone ran out
## in the long frames of a battle being built, before any frame drew them).
static func when_drawn(tree: SceneTree, then: Callable, frames := 8, ms := 600) -> void:
	var f0 := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_msec()
	while Engine.get_frames_drawn() - f0 < frames or Time.get_ticks_msec() - t0 < ms:
		await tree.process_frame
	if then.is_valid():
		then.call()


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
			ViewJobs.finish(_images_task)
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
		_images_task = ViewJobs.add(func() -> void: slot[0] = Vfx._paint_images(), "Effects textures")
		return false
	if not ViewJobs.is_done(_images_task):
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
	Craters.paint(out)
	return out


var crater_tex: ImageTexture
var crater_nrm: ImageTexture
## Shell craters and their clods (Craters).
var craters := Craters.new(self)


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
	ember_mat = ShaderMaterial.new()
	ember_mat.shader = load("res://scripts/shaders/vfx/ember.gdshader")
	# (a stem of grass glows duller than a splinter of timber)
	fleck_mat = ember_mat.duplicate()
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
const FIRE_LIGHT := {"night": 2.6, "coast_night": 3.0, "coast_dusk": 1.8, "coast_dawn": 1.4, "rain_night": 2.6, "dusk": 1.5, "rain_dusk": 1.8, "dawn": 1.5, "rain": 1.5, "overcast": 1.5, "snow": 1.5, "sandstorm": 0.45, "sand_dusk": 0.45}
## (in blown sand everything pale takes the air's colour: left as grey as
## elsewhere, a hit tank's smoke looked blue and pasted on)
const SMOKE_GREY := {"sandstorm": 0.25, "sand_dusk": 0.4}


## Copies the scene's sun / sky light into the smoke shader.
func apply_lighting() -> void:
	var at: Atmosphere = world.atmo if world else null
	if at == null or at.sun == null:
		return
	var sd := at.sun.global_transform.basis.z.normalized()
	# smoke takes the light's colour only partly: fully tinted it goes navy at
	# night and brick red at sunset
	var sc := _desat(at.sun.light_color, 0.45 * at.by_mood(SMOKE_GREY, 1.0))
	# (the light as it is now: a mood's own, or one blending into the next while time passes)
	var mood: Dictionary = at._d if not at._d.is_empty() else at.MOODS[at.mood]
	var hz: Color = mood.horizon
	var zn: Color = mood.zenith
	var amb := _desat(hz.lerp(zn, 0.4), 0.55 * at.by_mood(SMOKE_GREY, 1.0))
	# (and the copies of it carrying a smoke's own density, in the browser build)
	for material: Variant in [smoke_mat, spray_mat, flare_smoke_mat, dust_smoke_mat, dust_haze_mat, screen_volume_mat, SmokeColumn.material() if SmokeColumn.wanted() else null]:
		if material == null:
			continue
		Mats.set_shared(material, &"sun_dir", sd)
		Mats.set_shared(material, &"sun_col", sc)
		Mats.set_shared(material, &"sun_energy", at.sun.light_energy * at.by_mood(SMOKE_SUN, 0.75))
		Mats.set_shared(material, &"amb_col", amb)
		Mats.set_shared(material, &"amb_energy", float(mood.ambient) * at.by_mood(SMOKE_SKY, 1.1))

	if SmokeColumn.wanted():
		# (under the pale haze of a coast, browned for a blue sky it came out olive)
		Mats.set_shared(SmokeColumn.material(), &"browned", 0.0 if Mats.coral else 1.0)
	fragment_light = sc * at.sun.light_energy * 0.45 + amb * float(mood.ambient) * 0.7
	fire_light = at.by_mood(FIRE_LIGHT, 0.8)
	if blasts:
		blasts.apply_lighting()
		films.apply_lighting()
	if world.fx and world.fx.gunfx:
		world.fx.gunfx.copy_lighting()


func _desat(c: Color, k: float) -> Color:
	var l := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return c.lerp(Color(l, l, l), k)


# --- particle helpers -------------------------------------------------------------

## Curve and colour-ramp textures, one for each set of points, shared by
## every emitter drawn with it: making one waits for the render thread to
## take its pixels (a frame's GPU time on a busy card), and each vehicle's
## dust and fire made several, 35 ms of the frame it arrived in on an RTX
## 3090 at Cinematic. Never changed once made.
static var _curves := {}
static var _ramps := {}


func _curve(pts: Array) -> CurveTexture:
	var key := var_to_str(pts)
	var t: CurveTexture = _curves.get(key)
	if t != null:
		return t
	var c := Curve.new()
	for p: Variant in pts:
		c.add_point(p)
	t = CurveTexture.new()
	t.curve = c
	_curves[key] = t
	return t


func _ramp(offsets: Array, colors: Array) -> GradientTexture1D:
	var key := var_to_str([offsets, colors])
	var t: GradientTexture1D = _ramps.get(key)
	if t != null:
		return t
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offsets)
	g.colors = PackedColorArray(colors)
	t = GradientTexture1D.new()
	t.gradient = g
	_ramps[key] = t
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


## How far up (m) a burst of fuel can be and still be a vehicle's on the ground.
const FUEL_REACH := 5.0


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
	var foot := Vector3(p.x, gy + 0.04, p.z) if ground else p
	var filmed := FilmedBlasts.wanted() and (kind != "fuel" or p.y - gy < FUEL_REACH)
	_blast_flash(p, size, kind, cls, layers, sv, filmed)
	var cloud := _filmed_burst(p, foot, size, kind, ground, on_hull) if filmed else blasts.burst(foot, size, kind, detail, ground)
	if filmed:
		pass  # (the footage has its own fire and smoke)
	elif on_hull:
		# A short flare leaves the vehicle’s own burner visible through the smoke.
		cloud.life = 1.8
		cloud.material.set_shader_parameter("duration", cloud.life)
	elif kind != "fuel" and detail > 0.3:
		# the charge itself: fire for an instant, then its dark smoke
		blasts.burst(foot, size, "core_frag" if kind == "frag" else "core", detail, ground, cloud)
	_fire_layer(layers.sparks, fx * (1.0 if kind == "fuel" else 0.08), sv)
	if world and world.fx and world.fx.gunfx:
		world.fx.gunfx.blast_fragments(p, size, kind, ground, detail, cloud, filmed)
	if layers.has("flaming") and kind == "fuel" and size >= 1.15:
		_fire_layer(layers.flaming, fx * clampf((size - 0.9) / 2.4, 0.12, 0.4), sv + 6.0)
	if ground:
		_blast_on_ground(p, size, kind, gy, layers, fx, detail, sv)
	elif kind == "fuel" and size >= 0.9 and detail > 0.35 and SmokeColumn.wanted():
		# (a hull's fuel going up leaves its smoke climbing off it too)
		strike_plumes.start(p, size)
	if not on_hull and fx >= 0.6 and kind != "frag":
		_shockwave(p + Vector3(0, 0.3, 0), size)


## The film of a burst: on the ground, against a hull, or in the air. A fuel
## fire going up inside a hull a few metres off the ground stands on the hull.
func _filmed_burst(p: Vector3, foot: Vector3, size: float, kind: String, ground: bool, on_hull: bool) -> BlastFlipbooks.Blast:
	if ground:
		return films.blast(foot, size, kind)
	if kind == "fuel":
		return films.play(FilmedBlasts.FUEL, p - Vector3(0, 0.8, 0), 7.0 * pow(size, 0.8), false)
	# (a missile bursts a little short of what it hits: right by a tank it is
	# the tank it went off against, not the air)
	if world and world.fx and world.fx.armour_at(p, 6.0 if on_hull else 4.5):
		return films.strike(p, size)
	return films.burst_aloft(p, size)


## A blast's flash: the gun effects' analytic flash and glare where there
## are gun effects, else the rig's own.
func _blast_flash(p: Vector3, size: float, kind: String, cls: String, layers: Dictionary, sv: float, filmed: bool) -> void:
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
		# (a film was shot with its own flash and fire)
		if not filmed:
			world.fx.gunfx.flash(at, radius, flash_life + 0.03, GunFx.HOT)
		if kind != "fuel" and not filmed:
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
		strike_plumes.start(p, size)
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


## Scorch marks kept at once, and in the browser: the Compatibility renderer
## draws at most 64 decals in a view (craters, wreck and grass-fire marks
## among them), and 8 on any one ground chunk or road tile (WebDecals).
const SCORCHES := 70
const WEB_SCORCHES := 40


## Whether a mark over `r` (WebDecals.footprint, decal_rect) can go on the
## ground: always, but in the browser only where every chunk and road tile
## under it has room, the oldest scorch marks there moved off to make it
## (WebDecals).
func room_for_ground_mark(r: Rect2) -> bool:
	return not WebDecals.compat or WebDecals.off or WebDecals.make_room(get_tree(), r, _decals)


## FL_DEBUG_WEB_DECALS: every 5 s, how many ground marks the browser would
## drop (WebDecals.report).
var _web_decals_log := OS.has_environment("FL_DEBUG_WEB_DECALS")
var _web_decals_t := 0.0


func _log_web_decals(dt: float) -> void:
	_web_decals_t += dt
	if _web_decals_t < 5.0:
		return
	_web_decals_t = 0.0
	var roads: Array[MeshInstance3D] = []
	if world:
		for mi: Variant in world._road_meshes:
			if mi is MeshInstance3D and (mi as MeshInstance3D).mesh != null:
				roads.append(mi)
	print("WEBDECALS t=%.0f %s" % [world.time if world else 0.0, WebDecals.report(get_tree(), roads)])


func scorch(p: Vector3, d: float, strength := 1.0) -> void:
	var turn := randf() * TAU
	if not room_for_ground_mark(WebDecals.footprint(p, d, turn)):
		return  # (what fills the ground there has to stay: this mark is left out)
	var dc: Decal
	if _decals.size() >= (WEB_SCORCHES if WebDecals.compat else SCORCHES):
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
		dc.add_to_group(WebDecals.GROUP)
		add_child(dc)
	dc.size = Vector3(d, 1.0, d)
	dc.global_position = p
	dc.rotation.y = turn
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
			pm.color_ramp = _ramp([0.0, 0.08, 1.0], [Color(0.44, 0.41, 0.37, 0.0), Color(0.44, 0.41, 0.37, 0.6), Color(0.52, 0.49, 0.45, 0.0)])
			pm.scale_min *= DUST_GROW
			pm.scale_max *= DUST_GROW
			# (the dust's thin wisps. Played from the fuel fire's billows, so
			# small a puff was a hard ball of cotton wool, and nine of them hung
			# apart over every hit on armour)
			p = _sys(9, 2.4, pm, dust_smoke_mat)
			baked(p, DUST_F0 + 6.0, DUST_F1 + 6.0, 0.8)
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


## The grass fires and the embers they leave (GroundFires).
var ground_fires := GroundFires.new(self)
## Boats going down and their wreckage (SinkingBoats).
var sinking := SinkingBoats.new(self)
## The smoke rounds in flight leave and the screens smoke rounds lay (ProjectileFx).
var projectiles := ProjectileFx.new(self)
## Dust, bow spray and rotor wash vehicles throw up (VehicleFx).
var vehicles := VehicleFx.new(self)
## The smoke left standing over strikes (StrikePlumes).
var strike_plumes := StrikePlumes.new(self)
## Buildings falling in and masonry coming down in its dust.
var collapses := CollapseFx.new(self)
## Rounds cooking off in burning hulls.
var cook_offs := CookOffFx.new(self)
## Fires: their flames, smoke and glow, smoulders and firebrands (FireViews).
var fire_views := FireViews.new(self)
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
	m.render_priority = GroundFires.GROUND_LAYER  # (under the smoke pouring off it)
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
	m.render_priority = GroundFires.GROUND_LAYER  # (under the smoke pouring off it)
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
		mud.render_priority = GroundFires.GROUND_LAYER  # (under the dust the tracks throw up)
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


## The flames' light on the smoke rising off them (sRGB-ish multiplier on the
## smoke's own colour): a dull orange-red, at most what the flames give.
const FIRE_SMOKE_GLOW := Vector3(0.95, 0.28, 0.06)


## A shell in the water: a white column thrown up and falling back, a crown
## of spray blown out low, and on the surface a ring of foam running outward
## from a boil where the column came down.
func splash(p: Vector3, size: float) -> void:
	var k := clampf(size, 0.4, 2.6)
	var wv := water_view()
	if wv:
		wv.foam(p, 2.2 + 3.2 * k, 7.0 + 3.0 * k, WaterView.RING)
		wv.foam(p, 1.2 + 1.4 * k, 5.0 + 2.0 * k, WaterView.BOIL)
	if FilmedBlasts.wanted():
		films.play(FilmedBlasts.WATER, p, 7.5 * pow(k, 0.8), false)
		return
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


func water_view() -> WaterView:
	return world.atmo.water_view if world.atmo else null


# --- per-frame ---------------------------------------------------------------------

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("vfx", t0)


func _view_process(dt: float) -> void:
	_rig_clock += dt
	strike_plumes.tick(dt)
	fire_views.tick(dt)
	ash_fall.tick(dt)
	if sinking.busy():
		sinking.tick(dt)
	craters.tick(dt)
	_tick_waves(dt)
	_tick_decals(dt)
	if _web_decals_log:
		_log_web_decals(dt)
	ground_fires.tick_embers(dt, _rig_clock)
	fire_views.tick_burns(dt)
	ground_fires.tick(dt, _rig_clock)
	_hide_old_rigs(dt)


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

## Dust a vehicle raises (VehicleFx.make_dust). Not smoke: no billows rolling over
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


## The ground a grass fire has burnt over (GroundFires._burn_disc). A real grass fire
## is a thin line of flame working out across the field, bright where the
## grass is going up, black ground behind it with embers winking out in the
## ash, the line itself ragged where the grass grew thicker or thinner.
static var BURN_SHADER: String = preload("res://scripts/shaders/vfx/burn.gdshaderinc").code


## Char laid over a burning thing (as material_overlay): black creeping over
## it in blotches as `amount` rises, grey ash in places, cracked into blocks
## with embers glowing in the cracks while `glow` is up.
static var CHAR_SHADER: String = preload("res://scripts/shaders/vfx/char.gdshaderinc").code


static var ROOF_CHAR_SHADER: String = preload("res://scripts/shaders/vfx/roof_char.gdshaderinc").code
