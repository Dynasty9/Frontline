class_name AirLayers
extends Node3D
## (view) The air between the camera and the far side of the battlefield, in
## layers, the way it lies on a real morning: mist hugging the ground, pooled
## in the hollows and along the water and torn into wisps by the wind; a haze
## aloft that the sun lights up, so where a cloud or a wood or a house stands
## in the sun's way it casts a shaft of shadow through it; and over each part
## of the map whatever the weather grid says is in the air there (WeatherGrid:
## the mist and rain the weather brings, the dust and the smoke the fighting
## raises).
##
## With volumetric fog (Settings "vol_fog", the desktop's renderer) it is one
## fog volume over the whole map with a fog shader of its own (AIR_SHADER),
## which reads the ground's height (the deformation tiles the ground draws
## with), the weather grid and a drifting noise for the wisps, and is lit by
## the sun through its shadows. Without it, and always in the browser (whose
## renderer has no volumetric fog), the plain fog stands in: the air at the
## camera's focus sets its density and colour, and a height fog lays the mist
## in the low ground (apply_env). Looks only: nothing here reaches the
## simulation (see WeatherGrid).

## Each mood's air: [mist's scale height (m), haze aloft (density a metre),
## how hard the sun lights the fog (its shafts), how much of the light the air
## throws on forward (fog anisotropy: low sun glows through the mist), the
## faint low haze over the whole field in the first tens of metres (density a
## metre: what a low sun's shafts show up in, between the houses and trees and
## down off the ridges; at night the damp air low over the ground that the
## street lights, headlights, flares and flashes glow in, with the moon too
## weak to light it)].
const MOOD := {
	"day": [2.5, 0.0002, 0.8, 0.35, 0.0002],
	"golden": [3.0, 0.0005, 2.6, 0.76, 0.0007],
	"dawn": [14.0, 0.0006, 2.0, 0.66, 0.0012],
	"dusk": [3.5, 0.0005, 2.6, 0.76, 0.0007],
	"overcast": [4.0, 0.0003, 0.5, 0.3, 0.0],
	"night": [3.5, 0.0004, 0.35, 0.6, 0.0045],
	"rain": [4.0, 0.0006, 0.4, 0.3, 0.0],
	# (the wet air after dark glows round the lamps and beams, as the night's does)
	"rain_dusk": [4.0, 0.0005, 0.4, 0.35, 0.003],
	"rain_night": [4.0, 0.0004, 0.35, 0.35, 0.003],
	"hazy": [3.5, 0.0012, 1.4, 0.6, 0.002],
	# (the falling snow thickens the air, and the sun behind the cloud barely
	# lights it: a flat grey-white murk, the same all round)
	"snow": [4.0, 0.0008, 0.35, 0.3, 0.0],
	"sandstorm": [4.0, 0.0008, 0.7, 0.7, 0.0008],
	"sand_dusk": [4.0, 0.0008, 0.7, 0.7, 0.0008],
	# (dust hanging as high as the roofs over streets nobody has swept or watered)
	# (by day it takes little of the sun: lit harder, black smoke went grey behind it)
	"coast_day": [6.0, 0.0012, 0.6, 0.6, 0.0010],
	"coast_gold": [6.0, 0.0015, 2.4, 0.74, 0.0014],
	"coast_dusk": [6.0, 0.0014, 2.4, 0.74, 0.0020],
	"coast_night": [6.0, 0.0012, 0.5, 0.6, 0.0055],
	"coast_dawn": [7.0, 0.0016, 2.4, 0.72, 0.0016],
}
## How thick the bank of dust along a vehicle's route is, by mood. In a
## sandstorm the air is full already, and a bank as thick as on a clear day
## was a flat brown sheet over the whole column: there it only softens the
## plumes at the tracks (VehicleFx.make_dust).
const TRAIL_DUST := {"sandstorm": 0.3, "sand_dusk": 0.3}
## Densities (a metre) where the grid's channel is full: mist at the ground
## (a thin, dense band), and the far field's smoke, dust and rain (close up
## the smoke is SmokePlumes').
const MIST_D := 0.1
## How much of the mist's light is the sky's, spread evenly through it, against
## the sun's thrown through it: a morning's valley mist is a soft pale sheet
## lit all over by the sky, brightening only a little toward a low sun.
const MIST_SKY := 12.0
const SMOKE_D := 0.012
const DUST_D := 0.005
const RAIN_D := 0.003
## (sRGB) smoke a neutral grey with a little sky in it, dust a pale earth
const SMOKE_COL := Color(0.66, 0.67, 0.7)
const DUST_COL := Color(0.78, 0.73, 0.64)
## How heavy the far showers are, by mood.
## (After dark they're lit by nothing: faint, or they'd hang in the sky as dark smudges.)
const RAIN_CURTAINS := {"rain": 1.0, "rain_dusk": 0.3, "rain_night": 0.2}
## The volume reaches this far past the map's edge, thinning out to nothing.
const EDGE := 60.0
## How far the volumetric fog reaches from the camera (m): a little beyond
## what the command camera looks at, from close in to zoomed right out.
const LENGTH := Vector2(260.0, 760.0)

var atmo: Atmosphere
var world: Variant
var grid: WeatherGrid
var plumes: SmokePlumes  # the smoke hanging close up (volumetric fog only)
var trails: DustTrails  # the dust vehicles raise close up (volumetric fog only)
var curtains: RainCurtains  # under rain, the showers further off (both renderers)
var headlights: Headlights  # after dark, the beams of the vehicles driving near the camera (not in the browser)
var wet_lights: WetLights  # the lights reflected down wet roads and puddles (not in the browser)
var lights: AirLights  # the battle's lights in the smoke and the fog (both renderers)
var shadow: SmokeShadow  # the shade the smoke and dust throw (not in the browser)
var volume: FogVolume
var mat: ShaderMaterial
var _mood := ""
var _haze := 0.0
var _mist_h := 6.0
## FL_DEBUG_AIR_AB: the GPU's time per frame with the layers and the caustics
## and without them, switched every two seconds in the same run (so another
## program's load falls on both alike); printed every twelve.
var _ab_on := OS.has_environment("FL_DEBUG_AIR_AB")
var _ab_state := 1
var _ab_t := 0.0
var _ab_skip := 0
var _ab_sum := [0.0, 0.0]
var _ab_n := [0, 0]
var _ab_switches := 0
## FL_DEBUG_AIR_FLIP=S: at S seconds of battle the battle stops still and the
## layers, plumes and caustics flip off and on every thirty frames, four times
## each, then the game quits: the same frozen moment with and without, for
## comparison pictures and flicker clips. Each block's first frame prints
## "AIR FLIP on|off <frame>".
var _flip_at := float(OS.get_environment("FL_DEBUG_AIR_FLIP")) if OS.has_environment("FL_DEBUG_AIR_FLIP") else -1.0
var _flip_frame := -1
## FL_DEBUG_AIR_FLIP_GLOW: the flip leaves the layers on and turns only the
## fires' light on their smoke and the bursts' flash in the pall off and on.
var _flip_glow := OS.has_environment("FL_DEBUG_AIR_FLIP_GLOW")
## FL_DEBUG_AIR_FLIP_LIGHTS: the flip (and FL_DEBUG_AIR_AB's timing) turns
## only the battle's lights in the smoke and the fog (AirLights) off and on.
var _flip_lights := OS.has_environment("FL_DEBUG_AIR_FLIP_LIGHTS")
var _lights_state := 1
## FL_DEBUG_AIR_FLIP_SHADOW: the flip leaves everything on and turns only the
## smoke's shadow off and on (SmokeShadow).
var _flip_shadow := OS.has_environment("FL_DEBUG_AIR_FLIP_SHADOW")
## FL_DEBUG_AIR_FLIP_SHOT=PATH: the flip saves a frame from the middle of each
## block, as PATH_on_<frame>.png / PATH_off_<frame>.png.
var _flip_shot := OS.get_environment("FL_DEBUG_AIR_FLIP_SHOT") if OS.has_environment("FL_DEBUG_AIR_FLIP_SHOT") else ""
## FL_DEBUG_AIR_FLIP_BLOCK=N, FL_DEBUG_AIR_FLIP_FRAMES=M: blocks of N frames
## (30) for M frames in all (240), e.g. many short blocks to time a change
## while other programs' load comes and goes. It prints the GPU's time a frame
## each way at the end.
var _flip_block := int(OS.get_environment("FL_DEBUG_AIR_FLIP_BLOCK")) if OS.has_environment("FL_DEBUG_AIR_FLIP_BLOCK") else 30
var _flip_frames := int(OS.get_environment("FL_DEBUG_AIR_FLIP_FRAMES")) if OS.has_environment("FL_DEBUG_AIR_FLIP_FRAMES") else 240
var _flip_gpu := [[], []]  # (each frame's GPU time, off and on)
var _debug_k := float(OS.get_environment("FL_DEBUG_AIR")) if OS.has_environment("FL_DEBUG_AIR") else 1.0  # thicken it all, to see where it lies


func setup(a: Atmosphere) -> void:
	atmo = a
	world = a.world
	name = "AirLayers"
	grid = WeatherGrid.new(world)
	curtains = RainCurtains.new()
	add_child(curtains)
	curtains.setup(world, atmo)
	lights = AirLights.new()
	add_child(lights)
	lights.setup(world)
	if not Vfx.gl:
		_build_volume()
		headlights = Headlights.new()
		add_child(headlights)
		headlights.setup(world)
		wet_lights = WetLights.new()
		add_child(wet_lights)
		wet_lights.setup(world)
	if SmokeShadow.supported():
		shadow = SmokeShadow.new()
		add_child(shadow)
		shadow.setup(world, self)
	apply_mood(atmo.mood)


## The fog volume over the map, and its shader (Forward+ only).
func _build_volume() -> void:
	mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MapDims.shader(AIR_SHADER.replace("// CLOUD_SHADOW", CloudShadow.PATTERN))
	mat.shader = sh
	var wn := FastNoiseLite.new()
	wn.seed = 23
	wn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wn.frequency = 0.06
	wn.fractal_type = FastNoiseLite.FRACTAL_FBM
	wn.fractal_octaves = 3
	var wisps := NoiseTexture3D.new()
	wisps.width = 64
	wisps.height = 32
	wisps.depth = 64
	wisps.seamless = true
	wisps.noise = wn
	mat.set_shader_parameter("wisps", wisps)
	plumes = SmokePlumes.new()
	add_child(plumes)
	plumes.setup(world, wisps)
	trails = DustTrails.new()
	add_child(trails)
	trails.setup(world, wisps)
	mat.set_shader_parameter("weather", grid.tex)
	mat.set_shader_parameter("wind", Vector2(Fires.WIND.x, Fires.WIND.z).normalized())
	mat.set_shader_parameter("mist_d", MIST_D)
	mat.set_shader_parameter("smoke_d", SMOKE_D)
	mat.set_shader_parameter("dust_d", DUST_D)
	mat.set_shader_parameter("rain_d", RAIN_D)
	mat.set_shader_parameter("edge", EDGE)
	volume = FogVolume.new()
	volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	volume.material = mat
	add_child(volume)
	_fit_volume()


## The volume from below the riverbeds to well above the highest ground.
func _fit_volume() -> void:
	if volume == null:
		return
	var peak: float = world.terrain.landform.peak if world.terrain and world.terrain.landform else 0.0
	var lo := -12.0
	var hi := maxf(peak, 0.0) + 320.0
	volume.size = Vector3(MapDims.SIZE + EDGE * 2.0, hi - lo, MapDims.SIZE + EDGE * 2.0)
	volume.position = Vector3(0.0, (hi + lo) * 0.5, 0.0)


## The ground has arrived (or changed a lot): the grid's hollows and the
## volume's reach follow it.
func survey() -> void:
	grid.survey()
	_fit_volume()
	if mat:
		mat.set_shader_parameter("floor_y", grid.floor_y)
	if mat and atmo.deform_tex:
		mat.set_shader_parameter("deform_tex", atmo.deform_tex)
	if mat and world.water and not world.water.is_empty() and world.water.mask:
		# the water, softened over a few metres: the mist lies along it
		var near := (world.water.mask as Image).duplicate() as Image
		while near.get_width() > 256:
			near.shrink_x2()
		mat.set_shader_parameter("water_near", ImageTexture.create_from_image(near))


func apply_mood(m: String) -> void:
	_mood = m
	grid.mood = m
	var a: Array = MOOD.get(m, MOOD.day)
	_mist_h = float(a[0])
	_haze = float(a[1])
	atmo.sun.light_volumetric_fog_energy = float(a[2])
	if plumes:
		# (smoke is sooty, far darker than mist: where the sun is turned up for
		# the thin air's shafts it mustn't make a plume toward the sun glare)
		plumes.set_sun(float(a[2]))
	atmo.env.volumetric_fog_anisotropy = float(a[3])
	# (the skylight in the air too: turned from the sun the mist is lit blue-grey
	# by the sky rather than going dark. Under a low sun hardly any: the low
	# haze throws the sun's light almost straight on (anisotropy ~0.8), so it's
	# all but clear looking across or away from the sun and bright only toward
	# it, where the air in a house's, a tree's or a ridge's shadow, lit by
	# nothing else, stands out dark between the sunlit rays)
	atmo.env.volumetric_fog_ambient_inject = 0.04 if float(a[4]) > 0.001 else 0.3
	if mat == null:
		return
	var fog: Color = atmo._d.fog
	# (sRGB colours, as the moods' are: the mist near white, cooler at night;
	# the haze the colour of the mood's air; smoke a sooty grey, dust the
	# colour of dry earth)
	var night := Atmosphere.is_night(m)
	mat.set_shader_parameter("mist_col", Color(0.42, 0.48, 0.6) if night else fog.lerp(Color(0.95, 0.96, 0.98), 0.6))
	# (at night the damp air is pale: the moon barely lights it, so it shows only
	# round the lamps and beams, and they light it near white)
	mat.set_shader_parameter("haze_col", Color(0.8, 0.82, 0.86) if night else fog.lerp(Color(0.92, 0.92, 0.92), 0.35))
	mat.set_shader_parameter("smoke_col", SMOKE_COL)
	mat.set_shader_parameter("dust_col", DUST_COL)
	mat.set_shader_parameter("rain_col", Color(0.55, 0.58, 0.62))
	mat.set_shader_parameter("mist_h", _mist_h)
	mat.set_shader_parameter("mist_sky", (Color(0.42, 0.48, 0.6) if night else fog).srgb_to_linear() * (0.05 if night else MIST_SKY))
	mat.set_shader_parameter("haze_d", _haze)
	mat.set_shader_parameter("even", m.begins_with("coast_"))


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	if not grid.surveyed and world.loaded:
		survey()  # (a flat scenario map with no water never bakes a surface)
	grid.wet = maxf(atmo.rain_wet, 0.0)
	grid.tick(dt)
	if _ab_on:
		_ab(dt / maxf(Engine.time_scale, 0.0001))
	if _flip_at >= 0.0:
		_flip()
	if volume:
		var vol: bool = Settings.get_v("vol_fog") and _ab_state != 0
		volume.visible = vol
		if vol:
			mat.set_shader_parameter("drift", grid.drift)
			mat.set_shader_parameter("strength", strength() * _debug_k)
			if world.cam and world.cam.cam:
				mat.set_shader_parameter("cam_pos", world.cam.cam.global_position)
				mat.set_shader_parameter("reach", atmo.env.volumetric_fog_length)
	if plumes:
		plumes.tick(dt, volume != null and volume.visible)
	if trails:
		trails.light_k = (1.0 - 0.7 * clampf(atmo.by_mood(Atmosphere.LAMPLIGHT, 0.0), 0.0, 1.0)) * atmo.by_mood(TRAIL_DUST, 1.0)
		if grid.dust_fresh:
			grid.dust_fresh = false
			trails.feed(grid.vehicle_dust)
		trails.tick(dt, volume != null and volume.visible)
	lights.tick(dt, world.fx.gunfx.now if world.fx and world.fx.gunfx else 0.0)
	if wet_lights:
		wet_lights.tick(lights, headlights)
	if shadow:
		shadow.tick(dt)
	curtains.level = atmo.by_mood(RAIN_CURTAINS, 0.0)
	curtains.tick(dt)
	if headlights:
		headlights.level = atmo.by_mood(Atmosphere.LAMPLIGHT, 0.0)
	if world:
		world.vp("air layers", t0)


func _ab(real_dt: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if _ab_skip > 0:
		_ab_skip -= 1
	else:
		var st := _lights_state if _flip_lights else _ab_state
		_ab_sum[st] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_ab_n[st] += 1
	_ab_t += real_dt
	if _ab_t < 2.0:
		return
	_ab_t = 0.0
	_ab_skip = 6
	_show(1 - (_lights_state if _flip_lights else _ab_state))
	_ab_switches += 1
	if _ab_switches % 6 == 0 and _ab_n[0] > 0 and _ab_n[1] > 0:
		print("AIR A/B gpu: off %.2f ms (%d frames), on %.2f ms (%d frames)" % [_ab_sum[0] / _ab_n[0], _ab_n[0], _ab_sum[1] / _ab_n[1], _ab_n[1]])


## With (1) or without (0) everything this adds: the volume and plumes, the
## water's caustics, and (for the flip) the fog settings as they were before.
func _show(state: int) -> void:
	if _flip_lights and (_flip_frame >= 0 or _ab_on):
		lights.on = state == 1
		_lights_state = state
		return
	if _flip_shadow and _flip_frame >= 0:
		if shadow:
			shadow.enabled_k = float(state)
		return
	if _flip_glow and _flip_frame >= 0:
		if plumes:
			plumes.glow_k = float(state)
		if world.fx and world.fx.vfx:
			world.fx.vfx.fire_views.set_fire_glow(float(state))
		return
	_ab_state = state
	curtains.enabled = state == 1
	if headlights:
		headlights.visible = state == 1
	var wv: WaterView = atmo.water_view
	if wv and wv.mat:
		wv.mat.set_shader_parameter("caustic_k", wv._caustic_k * state)
		if wv.caustics:
			wv.caustics.visible = state == 1 and wv._caustic_k > 0.0 and int(Settings.get_v("water")) >= 2
	if _flip_frame >= 0:
		# (the lamps, flashes and flares back to the fog's default glow, as they
		# were, and no headlights)
		for l in get_tree().get_nodes_in_group(&"fx_light"):
			if not l is Light3D:
				continue
			if state == 0:
				l.set_meta(&"fog_e", l.light_volumetric_fog_energy)
				l.light_volumetric_fog_energy = 1.0
			elif l.has_meta(&"fog_e"):
				l.light_volumetric_fog_energy = float(l.get_meta(&"fog_e"))
		if state == 1:
			apply_mood(_mood)
		else:
			atmo.sun.light_volumetric_fog_energy = 0.8
			atmo.env.volumetric_fog_anisotropy = 0.35
			atmo.env.volumetric_fog_ambient_inject = 0.0
			atmo.env.volumetric_fog_length = LENGTH.x


func _flip() -> void:
	if _flip_frame < 0:
		if world.time < _flip_at:
			return
		Engine.time_scale = 0.0
		_flip_frame = Engine.get_process_frames()
		var to_sun: Vector3 = atmo.sun.global_transform.basis.z.normalized()
		print("AIR FLIP sun: elevation %.1f deg, toward (x %.3f, z %.3f); camera yaw %.3f" % [rad_to_deg(asin(clampf(to_sun.y, -1.0, 1.0))), to_sun.x, to_sun.z, world.cam.yaw if world.cam else 0.0])
	var n := Engine.get_process_frames() - _flip_frame
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if n >= _flip_frames:
		# (the GPU's time a frame each way, leaving out each block's first
		# frames; and the medians, which other programs' bursts don't drag about)
		if _ab_n[0] > 0 and _ab_n[1] > 0:
			print("AIR FLIP gpu: off %.3f ms (%d frames), on %.3f ms (%d frames); medians off %.3f, on %.3f" % [_ab_sum[0] / _ab_n[0], _ab_n[0], _ab_sum[1] / _ab_n[1], _ab_n[1], Defs.median(_flip_gpu[0]), Defs.median(_flip_gpu[1])])
		if shadow and shadow.gpu_n > 0:
			print("AIR FLIP smoke shadow map gpu: %.3f ms (%d frames)" % [shadow.gpu_sum / shadow.gpu_n, shadow.gpu_n])
		get_tree().quit()
		return
	var state := 1 if (n / _flip_block) % 2 == 0 else 0
	if n % _flip_block >= mini(8, _flip_block / 2):
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_ab_sum[state] += ms
		_ab_n[state] += 1
		(_flip_gpu[state] as Array).append(ms)
	if _flip_shot != "" and n % _flip_block == _flip_block / 2:
		var img := get_viewport().get_texture().get_image()
		if img:
			img.save_png("%s_%s_%d.png" % [_flip_shot, "on" if state == 1 else "off", n])
	if n % _flip_block == 0:
		_show(state)
		print("AIR FLIP %s %d" % ["on" if state == 1 else "off", n])


## A blast (fx.gd's _explode): smoke and dust in the grid, and close up a
## plume of its own.
func blast(p: Vector3, size: float, wet: bool, above_ground: float) -> void:
	grid.blast(p, size, wet, above_ground)
	if plumes and not wet and above_ground < 25.0:
		plumes.blast(p, size)


## How much of the layers is drawn: all of it close in, thinning as the camera
## pulls back, so the air never veils the battle the player is looking at
## (haze is scenery, not concealment; see Atmosphere.HAZE_STRENGTH). Gentler
## than the plain haze's falloff, since the layers lie low and the camera
## looks down through them.
func strength() -> float:
	var d: float = world.cam.dist if world.cam else Atmosphere.HAZE_DISTANCE
	return clampf(90.0 / maxf(d, 1.0), 0.45, 1.0)


## The plain fog's share (Atmosphere._apply_haze, after its own): the air at
## the camera's focus thickens and tints the distance fog, and a height fog
## lays the mist in the ground below it. It stands in for the volume where
## there isn't one, and only lays the low mist in the far distance (beyond the
## volume's reach) where there is.
func apply_env(env: FogPlan) -> void:
	if world.cam == null:
		return
	var focus: Vector3 = world.cam.focus_pos
	var air := grid.sample(focus)
	var vol: bool = volume != null and volume.visible
	var s := strength()
	var mist := air.x
	var murk := air.w * 1.4 + air.z
	var fog: Color = atmo._d.fog
	env.fog_light_color = fog
	if _flip_frame >= 0 and _ab_state == 0:
		return  # (flipped off: the plain fog as it was)
	if not vol:
		# (the plain fog is depth fog, Atmosphere.HAZE_SPAN: this air thickens it)
		var add := (mist * 0.0008 + murk * 0.0014 + air.y * 0.001 + _haze * 0.4) * s
		env.fog_density = 1.0 - (1.0 - env.fog_density) * exp(-add * Atmosphere.HAZE_SPAN)
		var tint: Color = SMOKE_COL.lerp(DUST_COL, air.z / maxf(murk, 0.001))
		env.fog_light_color = fog.lerp(tint, clampf(murk * 0.8, 0.0, 0.6))
	else:
		env.volumetric_fog_length = clampf(world.cam.dist * 4.0, LENGTH.x, LENGTH.y)
	# without the volume, the mist lying along the valley floor (a height fog:
	# with the volume it would lie over the whole low ground as one flat sheet)
	if vol:
		return
	var valley: float = float((WeatherGrid.MOOD_AIR.get(_mood, WeatherGrid.MOOD_AIR.day) as Array)[1]) + grid.wet * 0.25
	var hd := valley * 0.12 * s * grid.relief
	if hd > env.fog_height_density:
		env.fog_height = grid.floor_y + _mist_h
		env.fog_height_density = hd


## The --stats line: how much is in the air.
func stats_text() -> String:
	var t := grid.totals()
	return "AIR mist=%.2f rain=%.2f dust=%.3f smoke=%.3f plumes=%d trails=%d lights=%d/%d" % [t.x, t.y, t.z, t.w, plumes.count() if plumes else 0, trails.count() if trails else 0, lights.count, lights.fog_count]


const AIR_SHADER := """
shader_type fog;

uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform sampler2D weather : filter_linear, repeat_disable;
uniform sampler2D water_near : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler3D wisps : filter_linear, repeat_enable;
uniform vec2 drift = vec2(0.0);  // the weather grid's drift downwind (m)
uniform vec2 wind = vec2(0.92, 0.38);
uniform float strength = 1.0;  // how much of it the camera's distance lets through
uniform float mist_d = 0.03;
uniform float mist_h = 6.0;
uniform float floor_y = 0.0;  // the valley floor (WeatherGrid.floor_y)
uniform vec3 mist_sky = vec3(0.0);  // the sky's light in the mist (linear)
uniform float haze_d = 0.0005;
uniform float low_d = 0.0;
uniform float smoke_d = 0.03;
uniform float dust_d = 0.028;
uniform float rain_d = 0.003;
uniform float edge = 60.0;
uniform vec3 cam_pos = vec3(0.0);
uniform bool even = false;  // thin air keeps its colour (see the end of fog())
uniform float reach = 260.0;  // how far the volumetric fog reaches from the camera
uniform vec3 mist_col : source_color = vec3(0.9);
uniform vec3 haze_col : source_color = vec3(0.8);
uniform vec3 smoke_col : source_color = vec3(0.3);
uniform vec3 dust_col : source_color = vec3(0.6, 0.5, 0.36);
uniform vec3 rain_col : source_color = vec3(0.55);
// CLOUD_SHADOW
// TERRAIN_TEXTURE_HELPER
#include "res://scripts/game/fx/air_lights.gdshaderinc"

void fog() {
	vec3 p = WORLD_POSITION;
	float g = terrain_height(deform_tex, (p.xz + __MAP_HALF__) / __MAP_SIZE__);
	float h = max(p.y - g, 0.0);
	vec4 w = texture(weather, (p.xz - drift + __MAP_HALF__) / __MAP_SIZE__);
	// wisps: a broad drift of thicker and thinner air, and finer curls in it,
	// carried along by the wind
	float n1 = texture(wisps, p * vec3(0.006, 0.02, 0.006) - vec3(wind.x, -0.15, wind.y) * TIME * 0.0035).r;
	float n2 = texture(wisps, p * vec3(0.025, 0.06, 0.025) - vec3(wind.x, 0.1, wind.y) * TIME * 0.012).r;
	float wisp = 0.25 + smoothstep(0.15, 0.85, n1) * 1.0 + (n2 - 0.5) * 0.3;
	wisp = clamp(wisp, 0.0, 1.4);
	// (smoke and dust hang in puffs and rags a few metres across, rising as they go)
	float rag = smoothstep(0.35, 0.7, texture(wisps, p * vec3(0.06, 0.09, 0.06) - vec3(wind.x, 0.4, wind.y) * TIME * 0.03).r);
	// the mist, thinning upward from the ground; the haze, clear of the ground
	// and fading out aloft; smoke billowing higher than dust
	// the mist: a thin band, lying where the ground is lower than round about
	// (and along the water), so it fills the valley and the hollows and leaves
	// the rises clear
	float mist = 0.0;
	if (h < mist_h * 6.0 && w.r > 0.002) {
		vec2 uv = (p.xz + __MAP_HALF__) / __MAP_SIZE__;
		float o = 36.0 / __MAP_SIZE__;
		float around = (terrain_height(deform_tex, uv + vec2(o, 0.0)) + terrain_height(deform_tex, uv - vec2(o, 0.0))
			+ terrain_height(deform_tex, uv + vec2(0.0, o)) + terrain_height(deform_tex, uv - vec2(0.0, o))) * 0.25;
		float hollow = clamp((around - g) / 5.0, 0.0, 1.0);
		// WeatherGrid already raises humidity over water. Open water is not
		// an enclosed hollow: applying the full pooling boost twice made a
		// flat shoreline opaque and hid nearby boats in the dawn band.
		float water_lie = texture(water_near, uv).a * 0.2;
		float lie = 0.12 + 1.4 * max(hollow, water_lie);
		// (it lies level, as a real valley's does: filling the low ground up
		// to a soft top a little over its depth above the valley floor, so a
		// hill rises out of it rather than wearing it up its flanks; densest
		// close over the ground. A deep layer, dawn's, is as much water spread
		// thinner)
		float level = smoothstep(mist_h * 1.6, mist_h * 0.3, p.y - floor_y);
		mist = mist_d * min(1.0, 5.0 / mist_h) * w.r * lie * level * (0.35 + 0.65 * exp(-h / mist_h)) * wisp;
	}
	float haze = haze_d * smoothstep(8.0, 40.0, h) * exp(-max(h - 40.0, 0.0) / 220.0) * (0.6 + 0.8 * n1);
	// (and the low haze a low sun's shafts show in, thinning upward)
	haze += low_d * exp(-h / 22.0) * (0.7 + 0.6 * n1);
	float smoke = smoke_d * w.a * exp(-h / 14.0) * (0.05 + wisp * 0.3 + rag * 1.3);
	float dust = dust_d * w.b * exp(-h / 8.0) * (0.05 + wisp * 0.3 + rag * 1.3);
	float rain = rain_d * w.g * exp(-h / 150.0);
	float total = mist + haze + smoke + dust + rain;
	vec2 inside = vec2(__MAP_HALF__ + edge) - abs(p.xz);
	// (thinning out before the fog's reach ends, so its far end is never a line
	// across the view; the plain fog carries on beyond)
	float far = 1.0 - smoothstep(reach * 0.5, reach * 0.95, distance(p, cam_pos));
	DENSITY = total * strength * far * clamp(min(inside.x, inside.y) / edge, 0.0, 1.0);
	vec3 col = (mist_col * mist + haze_col * haze + smoke_col * smoke + dust_col * dust + rain_col * rain) / max(total, 1e-6);
	// under a cloud the air isn't sunlit: follow the sun's ray down to the
	// ground's shadow pattern, so the clouds cast shafts through the haze; and
	// in the shade of a smoke screen or a pall it isn't either, so the shafts
	// stop at the smoke (SmokeShadow: only smoke higher up the ray than this
	// air shades it)
	vec3 to_sun = cloud_sun_disc.xyz;
	float shade = cloud_only(p - to_sun * (h / max(to_sun.y, 0.2))) * smoke_sun(p);
	// and where a ridge stands between this air and a low sun: up the sun's ray
	// over the ground a few times, out to a couple of hundred metres (the
	// houses' and trees' shadows the sun's own shadow map gives the fog)
	if (total > 1e-5 && to_sun.y < 0.5 && to_sun.y > 0.0) {
		vec2 dir = normalize(to_sun.xz);
		float rise = to_sun.y / max(length(to_sun.xz), 0.05);
		float lit = 1.0;
		for (int i = 1; i <= 6; i++) {
			float d = float(i * i) * 6.0;
			float gy = terrain_height(deform_tex, (p.xz + dir * d + __MAP_HALF__) / __MAP_SIZE__);
			lit = min(lit, smoothstep(2.5, -1.0, gy - (p.y + rise * d)));
		}
		shade *= mix(1.0, lit, smoothstep(0.5, 0.25, to_sun.y));
	}
	// the mist takes little of the sun straight through it and is lit by the
	// sky instead, evenly, so it doesn't flare into a glowing band toward a low sun
	float mshare = mist / max(total, 1e-6);
	ALBEDO = col * mix(1.0, shade, 0.75) * mix(1.0, 0.15, mshare);
	EMISSION = mist_sky * mist;
	// the tracers' streaks in this air (AirLights; the fog weighs a volume's
	// emission by its density itself, so they show where the air is thick)
	int nl = int(air_light_info.y);
	if (nl > 0 && DENSITY > 1e-6) {
		vec3 ld;
		EMISSION += air_light(p, nl, ld) * air_light_glow(DENSITY);
	}
	// The engine keeps a volume's colour times its density in whole steps, 2047
	// to one for red and green but only 1023 for blue, and rounds down. Air this
	// thin is a step or two: its blue was rounded away altogether and the haze
	// went yellow (black smoke seen through it came out olive). Rounded up or
	// down by chance instead, the same way for all three, it averages out right.
	if (even && DENSITY > 1e-6) {
		float chance = fract(sin(dot(p, vec3(12.9898, 78.233, 37.719)) + fract(TIME * 7.13) * 91.7) * 43758.5453);
		ALBEDO += chance / (vec3(2047.0, 2047.0, 1023.0) * DENSITY);
	}
}
"""
