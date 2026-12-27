class_name NukeFx
extends Node3D
## (view) A nuclear burst as it's seen and heard (Nuke has what it does).
##
## The flash first: for a blink the screen is white and the whole field is lit
## from one point. The fireball swells to near fifty metres in under a second,
## white-hot, with the shock front's condensation shell racing out ahead of it
## over the ground; the dust of the base surge comes rolling out after. Then
## it lifts: the hot gas turns itself inside out into a torus that rolls up
## its outside and down through its middle, glowing orange through the smoke
## underneath, and sucks a stem of dust up from the ground behind it - the
## mushroom - climbing to some three hundred metres while it cools to smoke,
## the wind leaning its top over, until it thins away. Heard when the sound
## gets there: the crack, the long roll of it, the ground shaking.
##
## The cloud is one ray-marched volume (nuke_volume.gdshader) shaped here, a
## moment at a time, from a few signed distances: one box, one light, no
## particles.

const LIFE := 150.0  # (Nuke.FALLOUT_T: the poisoned ground glows as long as it lasts)
## How far the heat scorches the ground: burnt black to stubble near the middle,
## browned and withered further out, the green only coming back past this.
const SCORCH_R := 260.0
const VOLUME_SHADER := preload("res://scripts/shaders/nuke_volume.gdshader")
const BOX := Vector3(560.0, 440.0, 560.0)
const SHOCK_BOX := Vector3(780.0, 440.0, 780.0)  # (wide enough for the shock's ring, while it runs)
const LIFT := 215.0  # the box's middle over ground zero (its floor a few metres under it)

var world: World
var gz := Vector3.ZERO  # ground zero, on the ground
var tt := 0.0  # seconds since the burst

var _volume: MeshInstance3D
var _mat: ShaderMaterial
var _light: OmniLight3D
var _flash: ColorRect
var _flash_layer: CanvasLayer
## The bursts of earth thrown up in a ring round the foot of the fireball, still
## to come: one a frame, for seven bursts begun at once took 45 ms in the very
## frame of the flash. They're all up inside a tenth of a second, while the
## flash still fills the screen and before the fireball has swollen out to them.
const SPOUTS := 6
var _spouts := 0
var _shook := false
var _scorched := 0.0  # how far out the heat has burnt the ground so far (m)
var _shake_at := 0.0
var _rad_layer: CanvasLayer
var _rad_mat: ShaderMaterial
var _geiger_t := 0.0
var rad := 0.0  # how hot the ground under the camera is, 0..1
var _gamma := 0.0  # the burst's own flash of gamma rays, on the counter


static func burst(w: World, p: Vector3) -> NukeFx:
	var n := NukeFx.new()
	n.world = w
	n.gz = p
	n.name = "NukeFx"
	var parent: Node = (w.fx.vfx as Node) if w.fx and w.fx.vfx else (w as Node)
	parent.add_child(n)
	return n


func _ready() -> void:
	top_level = true
	global_position = gz
	_build_volume()
	_light = OmniLight3D.new()
	_light.shadow_enabled = true
	_light.light_color = Color(1.0, 0.95, 0.85)
	_light.omni_attenuation = 1.1
	_light.light_size = 30.0
	add_child(_light)
	# the flash itself: for a blink nothing on the screen but white
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(gz) if cam else 0.0
	if d < 3000.0:
		_flash_layer = CanvasLayer.new()
		_flash_layer.layer = 90
		_flash = ColorRect.new()
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.color = Color(1.0, 0.98, 0.94, 0.0)
		_flash.set_meta("k", clampf(1.3 - d / 2200.0, 0.3, 0.95))
		_flash_layer.add_child(_flash)
		add_child(_flash_layer)
	# the air round it lights up (what the browser's renderer draws as its flash)
	var air: AirLights = world.atmo.air.lights if world.atmo and world.atmo.air else null
	if air:
		air.flash(gz + Vector3(0, 40, 0), Color(1.0, 0.92, 0.8), 80.0, 600.0, 1.0)
	if world.atmo:
		world.atmo.heat.blast(gz, 8.0)
	if world.fx and world.fx.vfx:
		var vfx: Vfx = world.fx.vfx
		vfx.craters.add(gz, 6.0)
		# earth and wreckage thrown up at its foot, under the fireball
		vfx.explode(gz + Vector3(0, 0.5, 0), 3.0, "he")
		_spouts = SPOUTS  # (and round it, over the next frames)
	if world.atmo and world.atmo.grass:
		world.atmo.grass.scar(gz, 70.0, 1.0)  # the grass burnt off round ground zero
		_scorch_to(SCORCH_R * 0.2)
	_build_radiation()
	# the sound: the crack, then the long roll of it, when it gets here
	var late := Sfx.travel_time(gz) if d < 400.0 else minf(d / Sfx.SOUND_SPEED, 8.0)
	_play_later("nuke_boom", late, 8.0 - clampf(d / 120.0, 0.0, 14.0))
	_play_later("big_boom", late + 0.05, 6.0 - clampf(d / 120.0, 0.0, 14.0))
	_play_later("thunder", late + 1.4, 3.0 - clampf(d / 150.0, 0.0, 12.0))
	_play_later("thunder", late + 4.5, -2.0 - clampf(d / 150.0, 0.0, 12.0))
	_shake_at = late
	world.stat("nuke_fx")
	_step()


func _next_spout() -> void:
	var a := TAU * (SPOUTS - _spouts) / float(SPOUTS) + 0.4
	_spouts -= 1
	(world.fx.vfx as Vfx).explode(gz + Vector3(cos(a), 0.0, sin(a)) * 34.0 + Vector3(0, 0.4, 0), 2.2, "he")


## How badly the heat burns the ground `d` metres from ground zero, `ang` round
## it: 1 near the middle, falling away to nothing by SCORCH_R whichever way.
static func scorched_at(d: float, ang: float) -> float:
	var rag := 1.0 + 0.14 * sin(ang * 5.0 + 1.3) + 0.08 * sin(ang * 13.0 - 0.4) + 0.05 * sin(d * 0.21 + ang * 3.0)
	var f := d / (SCORCH_R * rag / 1.27)
	if f < 0.27:
		return 1.0
	return clampf(lerpf(1.0, 0.0, (f - 0.27) / 0.73), 0.0, 1.0)


## How black ground burnt `v` is: charred through the middle distance, only
## singed where the green comes back.
static func sooted(v: float) -> float:
	return smoothstep(0.0, 0.75, v)


## Burns the ground out to `to` metres from ground zero, the ring past what's
## burnt already (the heat flash takes everything in sight at once; painted a
## ring a frame so the map's few hundred thousand cells don't all land in one
## frame). Ragged, the way a fire front is, never quite round.
func _scorch_to(to: float) -> void:
	if world.atmo == null or world.atmo.grass == null or to <= _scorched:
		return
	var grass: Grass = world.atmo.grass
	var img: Image = grass.scar_img
	var half := float(MapDims.HALF)
	var ri := int(ceil(to)) + 1
	var cx := floori(gz.x + half)
	var cz := floori(gz.z + half)
	var from := _scorched
	for z: int in range(maxi(0, cz - ri), mini(MapDims.N, cz + ri + 1)):
		var dz := z + 0.5 - half - gz.z
		if absf(dz) > to:
			continue
		# (only the cells of this row inside the ring)
		var span := sqrt(maxf(0.0, to * to - dz * dz))
		var inner := sqrt(maxf(0.0, from * from - dz * dz)) if absf(dz) < from else 0.0
		for side: int in [-1, 1]:
			var a := floori(gz.x + half + side * inner)
			var b := floori(gz.x + half + side * span)
			for x: int in range(mini(a, b), maxi(a, b) + 1):
				if x < 0 or x >= MapDims.N:
					continue
				var dx := x + 0.5 - half - gz.x
				var d := sqrt(dx * dx + dz * dz)
				if d < from or d > to:
					continue
				var v := scorched_at(d, atan2(dz, dx))
				if v <= 0.0:
					continue
				# (red the grass burnt off it, alpha the soot, BattleScars: the
				# earth thrown up and the snow melted there stay as they are)
				var cur := img.get_pixel(x, z)
				var burnt := Color(maxf(cur.r, v), cur.g, cur.b, maxf(cur.a, sooted(v)))
				if burnt != cur:
					img.set_pixel(x, z, burnt)
	grass.scar_changed(Rect2i(cx - ri, cz - ri, ri * 2 + 1, ri * 2 + 1))
	_scorched = to


func _build_volume() -> void:
	_volume = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_volume.mesh = box
	_volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volume.scale = SHOCK_BOX
	_volume.position = Vector3(0, LIFT, 0)
	_volume.extra_cull_margin = 40.0
	_mat = ShaderMaterial.new()
	_mat.shader = VOLUME_SHADER
	var noise := VolumetricClouds.noise()
	_mat.set_shader_parameter("shape_noise", noise[0])
	_mat.set_shader_parameter("detail_noise", noise[1])
	_mat.set_shader_parameter("box_size", SHOCK_BOX)
	_mat.set_shader_parameter("box_lift", LIFT)
	var fx := Settings.fx_mult()
	_mat.set_shader_parameter("steps", 72 if fx >= 1.0 else (56 if fx >= 0.6 else 40))
	_mat.set_shader_parameter("light_steps", 3 if fx >= 0.6 else 2)
	# lit as the battle's own smoke is
	var sm: ShaderMaterial = world.fx.vfx.smoke_mat if world.fx and world.fx.vfx else null
	if sm:
		for key: String in ["sun_dir", "sun_col", "sun_energy", "amb_col", "amb_energy"]:
			var value: Variant = sm.get_shader_parameter(key)
			if value != null:
				_mat.set_shader_parameter(key, value)
	_mat.render_priority = 2  # (over the battle's own smoke and dust)
	_volume.material_override = _mat
	add_child(_volume)


## Radiation can't be seen, so it's shown as a game shows it: the fallout
## and the ground it settles on glowing a sickly green (nuke_volume.gdshader),
## the edges of the picture tinged green and pulsing while the camera is over
## the poisoned ground, and a Geiger counter ticking faster the hotter it is.
const RAD_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform float amount = 0.0;
uniform float pulse = 1.0;
void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float edge = smoothstep(0.3, 0.9, length(uv));
	float p = mix(1.0, 0.8 + 0.2 * sin(TIME * 2.4), pulse);
	COLOR = vec4(0.22, 0.62, 0.12, clamp(amount * edge * edge * p * 0.22, 0.0, 0.18));
}
"""


func _build_radiation() -> void:
	_rad_layer = CanvasLayer.new()
	_rad_layer.layer = 89
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = RAD_SHADER
	_rad_mat = ShaderMaterial.new()
	_rad_mat.shader = sh
	_rad_mat.set_shader_parameter("pulse", 0.0 if Settings.get_v("reduce_motion") else 1.0)
	r.material = _rad_mat
	_rad_layer.add_child(r)
	add_child(_rad_layer)


## How hot the poisoned ground is (0..1), as the fallout comes down on it and
## then cools over the minutes.
func _hot(t: float) -> float:
	return smoothstep(3.0, 14.0, t) * (1.0 - 0.7 * minf(1.0, t / Nuke.FALLOUT_T)) * (1.0 - smoothstep(Nuke.FALLOUT_T - 15.0, Nuke.FALLOUT_T, t))


## The glow, and how much of the poisoned ground the camera's over.
func _radiation(t: float) -> void:
	var hot := _hot(t)
	_mat.set_shader_parameter("hot_R", Nuke.FALLOUT_R)
	_mat.set_shader_parameter("hot_a", hot)
	_mat.set_shader_parameter("hot_glow", hot * (2.2 + 0.4 * sin(t * 1.3)))
	rad = 0.0
	if world.cam:
		var dz := Defs.flat(world.cam.focus_pos - gz).length()
		var near := 1.0 - smoothstep(150.0, 450.0, world.cam.global_position.distance_to(gz))
		rad = hot * (1.0 - smoothstep(Nuke.FALLOUT_R * 0.5, Nuke.FALLOUT_R * 2.0, dz)) * near
	if _rad_mat:
		_rad_mat.set_shader_parameter("amount", rad)
	# (the counter screams at the burst's own flash of gamma rays)
	_gamma = 2.5 * exp(-t * 2.0)


func _geiger(dt: float) -> void:
	var r := rad + _gamma
	if r < 0.03:
		return
	_geiger_t -= dt
	while _geiger_t <= 0.0:
		Sfx.play_far("geiger", -10.0 + 6.0 * minf(r, 1.0), randf_range(0.9, 1.15))
		_geiger_t += -log(maxf(randf(), 0.001)) / (1.5 + 40.0 * minf(r, 1.5))


func _play_later(snd: String, after: float, vol: float) -> void:
	if after <= 0.02:
		Sfx.play_far(snd, vol, 0.8)
		return
	get_tree().create_timer(after).timeout.connect(func() -> void: Sfx.play_far(snd, vol, 0.8))


func _process(dt: float) -> void:
	tt += dt
	if _spouts > 0:
		_next_spout()
	# the ground burnt outwards with the heat, behind the shock front
	if _scorched < SCORCH_R:
		_scorch_to(minf(SCORCH_R, SCORCH_R * (0.2 + tt * 0.32)))
	if tt > LIFE:
		if world.atmo:
			world.atmo.fallout_haze = 0.0
		queue_free()
		return
	_step()
	_geiger(dt)


## The cloud's shape at `tt`: the timings are those of film of low-yield
## tests, scaled to the battlefield.
func _step() -> void:
	var t := tt
	var heat := 1.0 if t < 0.4 else exp(-(t - 0.4) / 8.0)
	var rf := 48.0 * (1.0 - exp(-t * 3.5))  # the fireball
	var lift := 0.0 if t < 0.8 else 265.0 * (1.0 - exp(-(t - 0.8) / 15.0))
	var turned := smoothstep(1.2, 10.0, t)  # from a ball to a ring rolling round itself
	var cap_h := rf * 0.95 + lift
	var ring_rad := rf * 0.25 + 72.0 * (1.0 - exp(-maxf(0.0, t - 1.0) / 9.0))
	var ring_r := rf * 0.8 + 20.0 * (1.0 - exp(-maxf(0.0, t - 1.0) / 12.0))
	var stem_r := 0.0 if t < 1.0 else 21.0 * (1.0 - exp(-(t - 1.0) / 3.5))
	var surge_rad := 0.0 if t < 0.25 else 245.0 * (1.0 - exp(-(t - 0.25) / 4.5))
	var surge_r := 6.0 + 15.0 * (1.0 - exp(-t / 6.0))
	var fade := 1.0 - smoothstep(45.0, 115.0, t)
	var drift := Fires.WIND * maxf(0.0, t - 8.0) * 0.9
	_mat.set_shader_parameter("age", t)
	_mat.set_shader_parameter("cap_h", cap_h)
	_mat.set_shader_parameter("ring_R", ring_rad)
	_mat.set_shader_parameter("ring_r", ring_r)
	_mat.set_shader_parameter("core_k", 1.0 - turned)
	_mat.set_shader_parameter("stem_r", stem_r * (0.6 + 0.4 * fade))
	_mat.set_shader_parameter("surge_R", surge_rad)
	_mat.set_shader_parameter("surge_r", surge_r)
	_mat.set_shader_parameter("shell_r", 30.0 + 360.0 * t)
	_mat.set_shader_parameter("shell_a", 0.85 * (1.0 - smoothstep(0.15, 0.75, t)) if t < 0.75 else 0.0)
	_mat.set_shader_parameter("roll", 1.6 * log(1.0 + t / 1.5))
	_mat.set_shader_parameter("heat", heat)
	_mat.set_shader_parameter("density", fade)
	_mat.set_shader_parameter("drift", drift)
	# the collar of condensation round the stem, and the ice over the cap
	_mat.set_shader_parameter("collar_h", cap_h * 0.52)
	_mat.set_shader_parameter("collar_R", stem_r * 1.6 + ring_rad * 0.75)
	_mat.set_shader_parameter("collar_a", smoothstep(3.0, 6.0, t) * (1.0 - smoothstep(14.0, 24.0, t)))
	_mat.set_shader_parameter("pileus_a", smoothstep(1.0, 2.2, t) * (1.0 - smoothstep(4.5, 8.0, t)))
	# the shock wave over the ground: out past the dust in a second and a half
	_mat.set_shader_parameter("shock_R", 370.0 * (1.0 - exp(-t / 0.8)))
	_mat.set_shader_parameter("shock_a", smoothstep(0.03, 0.15, t) * (1.0 - smoothstep(1.6, 3.2, t)))
	_mat.set_shader_parameter("surge_in", 1.0 - 0.85 * smoothstep(5.0, 16.0, t))
	_mat.set_shader_parameter("surge_out", 1.0 - 0.7 * smoothstep(10.0, 35.0, t))
	_mat.set_shader_parameter("ion", smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.5, 2.5, t)))
	# the fallout coming down downwind, once the cloud's high enough to drop it
	_mat.set_shader_parameter("fall_a", smoothstep(12.0, 30.0, t) * fade)
	_mat.set_shader_parameter("fall_dir", Fires.WIND.normalized())
	_radiation(t)
	_film_camera(t)
	_fit_box(t)
	_haze(t)
	_mat.set_shader_parameter("glow_gain", 9.0 if t > 0.3 else 40.0)
	_light_up(t, cap_h, drift, heat)
	_fade_flash(t)
	_shake_when_heard(t)
	_volume.visible = fade > 0.01 or _hot(t) > 0.01


## FL_DEBUG_NUKE_CAM: the changelog clip's camera - on the hamlet for the
## flash, pulled back for the cloud, in again over the ruins.
func _film_camera(t: float) -> void:
	if world.cam and OS.has_environment("FL_DEBUG_NUKE_CAM"):
		var cd := lerpf(lerpf(230.0, 650.0, smoothstep(2.5, 11.0, t)), 320.0, smoothstep(17.0, 28.0, t))
		world.cam.dist = cd
		world.cam.target_dist = cd
		world.cam.pitch_deg = lerpf(lerpf(9.0, 7.0, smoothstep(2.5, 11.0, t)), -14.0, smoothstep(17.0, 28.0, t))


## The box the cloud is marched in: wide while the shock's ring runs, then
## drawn in round the cloud (every pixel of it is marched).
func _fit_box(t: float) -> void:
	var box := SHOCK_BOX if t < 3.3 else BOX
	if not _volume.scale.is_equal_approx(box):
		_volume.scale = box
		_mat.set_shader_parameter("box_size", box)


## The dust it leaves hanging over the whole field, browning the light.
func _haze(t: float) -> void:
	if world.atmo:
		var near := 1.0
		if world.cam:
			near = clampf(1.3 - world.cam.focus_pos.distance_to(gz) / 1500.0, 0.25, 1.0)
		world.atmo.fallout_haze = smoothstep(0.5, 12.0, t) * (1.0 - smoothstep(60.0, 120.0, t)) * near


## The light: a flash brighter than day, then the glow of the fireball.
func _light_up(t: float, cap_h: float, drift: Vector3, heat: float) -> void:
	_light.position = Vector3(drift.x * 0.5, cap_h, drift.z * 0.5)
	_light.light_energy = 120.0 * exp(-t * 3.0) + 10.0 * heat * heat
	_light.omni_range = lerpf(300.0, 800.0, exp(-t * 0.7))
	_light.light_color = Color(1.0, 0.96, 0.88).lerp(Color(1.0, 0.42, 0.12), clampf(t / 2.5, 0.0, 1.0))
	_light.visible = t < 25.0
	_light.shadow_enabled = t < 4.0


## The white of the flash, fading off the screen.
func _fade_flash(t: float) -> void:
	if _flash:
		var a := float(_flash.get_meta("k")) * exp(-t * 2.6)
		_flash.color.a = a
		if a < 0.01 and t > 0.5:
			_flash_layer.queue_free()
			_flash = null


## The ground shaking, once the sound of it gets here.
func _shake_when_heard(t: float) -> void:
	if not _shook and t >= _shake_at:
		_shook = true
		if world.cam and Settings.get_v("shake"):
			var d := world.cam.focus_pos.distance_to(gz)
			world.cam.shake(clampf(1.4 - d / 900.0, 0.2, 1.2))
