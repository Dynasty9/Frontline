extends UnitTest
## Lights smeared down wet roads, without a battle: on wet ground the lamps,
## fires and headlights in view are handed to the ground's shaders, the
## headlights marked as shining one way; on dry ground (and with the effects
## on Low) none are, and the reflection's strength is zero; the ground, the
## town's road ribbons and the street paving all draw it, scaled by how wet
## they are (which follows the ground drying), and none in the browser's
## renderer.


class FakeWorld:
	extends RefCounted
	var cam = null
	var atmo = null
	var fx = null
	var vehicles: Array = []


class FakeAtmo:
	extends RefCounted
	var rain_wet := 1.0
	var window_lights = null
	var air = null
	var debug_off := &""


class FakeCam:
	extends RefCounted
	var cam: Camera3D


class FakeVehicle:
	extends Node3D
	var eid := 1
	var vdef := {}

	func is_air() -> bool:
		return false

	func is_boat() -> bool:
		return false

	func health_frac() -> float:
		return 1.0


func test_wet_ground_reflects_the_lights_in_view_and_dry_ground_none() -> void:
	var effects: int = Settings.v.effects
	Settings.v.effects = 2
	var w := FakeWorld.new()
	w.atmo = FakeAtmo.new()
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 3, 30)  # (low, looking down -z along the road)
	w.cam = FakeCam.new()
	w.cam.cam = cam
	var air := AirLights.new()
	add_child(air)
	air.setup(w)
	var wet := WetLights.new()
	add_child(wet)
	wet.setup(w)
	# a street lamp up the road, and one behind the camera (its reflection
	# would be behind it too)
	var lamp := _lamp(Vector3(4, 5, -10))
	var behind := _lamp(Vector3(0, 5, 60))
	# a vehicle driving toward the camera after dark, its lights on
	var car := FakeVehicle.new()
	car.rotation.y = PI  # (facing +z, toward the camera)
	add_child(car)
	w.vehicles.assign([car])
	var hl := Headlights.new()
	add_child(hl)
	hl.setup(w)
	hl.level = 1.0
	for i in 6:
		car.position += Vector3(0, 0, 2)
		hl._process(0.25)
	air.tick(0.3, 0.0)
	wet.tick(air, hl)
	check(wet.count == 5, "the lamp, the two headlamps and the two tail lights in view are reflected (%d)" % wet.count)
	check(wet.strength > 0.0, "with a strength (%.2f)" % wet.strength)
	check(wet.mirror == 1.0, "and the wet road mirrors the street")
	var faced := 0
	var tails := 0
	var at_lamp := false
	for n in wet.count:
		var p := Vector3(wet._buf[n * 4], wet._buf[n * 4 + 1], wet._buf[n * 4 + 2])
		var face := Vector3(wet._buf[(2 * WetLights.MAX + n) * 4], wet._buf[(2 * WetLights.MAX + n) * 4 + 1], wet._buf[(2 * WetLights.MAX + n) * 4 + 2])
		check(p.z < 40.0, "nothing behind the camera")
		if p.is_equal_approx(lamp.global_position):
			at_lamp = true
			check(face == Vector3.ZERO, "a street lamp shines all ways")
		elif face.z > 0.9:
			faced += 1
		elif face.z < -0.9:
			tails += 1
	check(at_lamp and faced == 2 and tails == 2, "the lamp, the headlamps shining toward the camera and the tail lights away (%s, %d, %d)" % [at_lamp, faced, tails])
	# drying out: still there while the ground holds water (the surfaces' own
	# wetness fades it: Atmosphere._set_wet)
	w.atmo.rain_wet = 0.4
	wet.tick(air, hl)
	check(wet.count == 5 and wet.strength == WetLights.K, "still there while the ground is wet (%.2f)" % wet.strength)
	# dry ground: nothing reflected
	w.atmo.rain_wet = 0.0
	wet.tick(air, hl)
	check(wet.count == 0 and wet.strength == 0.0 and wet.mirror == 0.0, "dry ground shows no reflection, and mirrors nothing (%d, %.2f)" % [wet.count, wet.strength])
	# nor with the effects on Low
	w.atmo.rain_wet = 1.0
	Settings.v.effects = 0
	wet.tick(air, hl)
	check(wet.count == 0 and wet.strength == 0.0 and wet.mirror == 0.0, "none on Low")
	Settings.v.effects = effects
	for n in [hl, car, lamp, behind, wet, air, cam]:
		n.queue_free()


func _lamp(p: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_energy = 5.0
	l.omni_range = 15.0
	l.add_to_group(Atmosphere.LIGHT_GROUP)
	add_child(l)
	l.global_position = p
	return l


## The shaders: the ground (on its puddles and the film on its tracks and
## soil), the town's road ribbons and the street paving all add the
## reflection, scaled by how wet they are; the shared code returns nothing
## when nothing is lit or nothing is wet, and is a stub in the browser's
## renderer.
func test_the_ground_roads_and_streets_draw_the_reflection() -> void:
	check(Atmosphere.GROUND_SHADER.contains("EMISSION += wet_light_streaks(wpos, n, CAMERA_POSITION_WORLD, ROUGHNESS, g_wet_k)"), "the ground draws it")
	check(Atmosphere.GROUND_SHADER.contains("g_wet_k = max(puddle, wet *"), "on the ground's puddles and wet film only")
	check(Atmosphere.ROAD_SHADER.contains("EMISSION += wet_light_streaks(") and Atmosphere.ROAD_SHADER.contains("(wet * 0.55 + pud2 * 0.45) * paved"), "the town's road ribbons draw it")
	check(Mats.SURFACE_SHADER.contains("EMISSION += wet_light_streaks(") and Mats.SURFACE_SHADER.contains("wet * 0.55 + pud * 0.45"), "the street paving draws it")
	# and the stone beside the road soaks with it, so a town reads wet from above
	for kind in ["asphalt", "road_paint", "pavement", "square_paving", "curbstone"]:
		check(Mats.STREET_WET.has(kind), "the rain soaks the %s" % kind)
	check(not Mats.STREET_WET.has("brick") and not Mats.STREET_WET.has("concrete"), "but no wall")
	check(Mats.SURFACE_SHADER.contains("if (wet > 0.0) {"), "whatever its pattern")
	# the soaked grass glints dimly round a lamp that faces the eye
	check(Grass.GRASS_SHADER.contains("EMISSION += wet_light_sheen(wp, wn, CAMERA_POSITION_WORLD, rain_wet"), "the wet grass glints")
	check(WetLights.GLSL.contains("""vec3 wet_light_sheen(vec3 p, vec3 n, vec3 eye, float wl_wet) {
	return vec3(0.0);"""), "none in the browser's renderer")
	var g := WetLights.GLSL
	check(g.contains("global uniform sampler2D wet_lights") and g.contains("global uniform vec4 wet_light_info"), "the lights' globals")
	check(g.contains("float w = wl_wet * wet_light_info.y;") and g.contains("if (count == 0 || w <= 0.001 || dot(to_eye, to_eye) > 129600.0) {\n\t\treturn vec3(0.0);"), "nothing on dry ground or with nothing lit")
	# the road ribbons (drawn over the ground, so out of the engine's own
	# screen-space reflections) mirror the street themselves, switched with the rest
	check(Atmosphere.ROAD_SHADER.contains("vec4 mir = wet_mirror(VERTEX, NORMAL, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, ROUGHNESS, film);"), "the road ribbons mirror the street")
	# a dry road names neither the screen nor the depth and isn't blended, or the
	# engine draws it after everything solid, over ground already lit under it
	var wet_road := Atmosphere.road_source()
	check(wet_road.contains("hint_screen_texture") and wet_road.contains("ALPHA = paved;"), "a wet road mirrors the street and is blended")
	var dry_road := Atmosphere.road_source(false)
	check(not dry_road.contains("hint_screen_texture") and not dry_road.contains("hint_depth_texture") and not dry_road.contains("ALPHA ="), "a dry road is solid")
	check(dry_road.contains("if (paved <= 0.5) {"), "and its broken edge is cut where the blended one is half there")
	if not Vfx.gl:
		var view := Atmosphere.new()
		view.road_mat = ShaderMaterial.new()
		view._set_wet(0.0)
		var dry := view.road_mat.shader
		view._set_wet(0.02)
		check(view.road_mat.shader != dry and view.road_mat.shader.code.contains("hint_screen_texture"), "the road takes its mirror as the rain sets in")
		view._set_wet(0.0)
		check(view.road_mat.shader == dry, "and is solid again once dry")
		view.free()
	var m := WetLights.MIRROR_GLSL
	check(m.contains("if (wet_light_info.z <= 0.0 || wm_wet <= 0.01") and m.contains("for (int i = 0; i < 28; i++)"), "only where it's wet and switched on, in a bounded march")
	# fine enough steps that an edge's reflection doesn't fall into stair steps,
	# and what it finds softened up and down the screen, never a sharp copy
	check(m.contains("t *= 1.2;") and m.contains("float tol = max(0.6, (t - prev_t) * 1.2);"), "the march steps finely and can't step over an edge")
	check(m.count("textureLod(wet_screen, hit_uv") == 5, "the reflection is gathered from a few taps, smeared up and down")
	# from up high a lamp in the wet is a short soft glint, not a comet
	var streaks := WetLights.GLSL
	check(streaks.contains("float graze = 1.0 - smoothstep(0.25, 0.75, ndv);") and streaks.contains("float stretch = 1.0 + (6.0 * (1.0 - ndv) * (1.0 - ndv) + wr * 3.0) * graze;"), "the streak draws out only for a low eye")
	check(m.contains("""#else
vec4 wet_mirror(""") and m.contains("""return vec4(0.0);
}
#endif"""), "a stub in the browser's renderer")
	check(g.contains("#if CURRENT_RENDERER != RENDERER_COMPATIBILITY") and g.contains("#else\nvec3 wet_light_streaks(vec3 p, vec3 n, vec3 eye, float wl_rough, float wl_wet) {\n\treturn vec3(0.0);"), "a stub in the browser's renderer")
	check(ProjectSettings.has_setting("shader_globals/wet_lights") and ProjectSettings.has_setting("shader_globals/wet_light_info"), "the globals are declared")
	# the surfaces' wetness follows the ground soaking and drying, so the
	# reflection fades with it
	var wet_tick := _body(FileAccess.get_file_as_string("res://scripts/game/weather/atmosphere.gd"), "func _wet_tick(")
	check(wet_tick.contains("_set_wet(rain_wet)"), "the ground, roads and streets dry with rain_wet")


func _body(src: String, head: String) -> String:
	var at := src.find(head)
	var end := src.find("\nfunc ", at + 1)
	return src.substr(at, end - at)


## Rain after dark: the wet dusk and the wet night are moods of their own,
## picked now and then where a random battle falls at dusk or by night. The
## lamps, windows and headlights come on as in the dry dusk and night, the
## ground is soaked so the lights smear down it, the fires are damped as in any
## rain, the wet night is as dark as a dry one, and the clock holds them, as it
## holds all weather. Every list of the moods knows them.
func test_rain_at_dusk_and_at_night() -> void:
	for m in Atmosphere.RAINY:
		var dry: String = Atmosphere.RAINY[m]
		check(Atmosphere.MOODS.has(m), "%s is a mood" % m)
		for k in Atmosphere.MOODS.rain:
			check(Atmosphere.MOODS[m].has(k), "%s has its %s" % [m, k])
		check(Atmosphere.is_rain(m) and not Atmosphere.is_rain(dry), "%s rains" % m)
		check(Atmosphere.is_night(m) == (dry == "night"), "%s is as dark as %s" % [m, dry])
		check(Atmosphere.lamplight(m) >= Atmosphere.lamplight(dry), "the lamps are lit in %s" % m)
		check(float(Decor.STREET_LIGHT.get(m, 0.0)) >= Decor.LIGHTS_ON, "the street lights burn in %s" % m)
		check(Atmosphere.lamplight(m) > 0.4, "the headlights are on in %s (Headlights: above 0.4)" % m)
		check(float(Atmosphere.CLOUDINESS.get(m, 0.0)) == 1.0 and float(Atmosphere.SUN_DISC.get(m, 1.0)) == 0.0 and float(Atmosphere.STARS.get(m, 0.0)) == 0.0 and float(Atmosphere.DARK_CLOUD.get(m, 0.0)) > 0.0, "%s is under a lid of cloud, dark with the evening (no stars to darken it)" % m)
		check(Atmosphere.TONES.has(m) and Atmosphere.SATURATION.has(m), "%s has its grade" % m)
		check(not TimeOfDay.runs(m), "the clock holds %s" % m)
		check(AirLayers.MOOD.has(m) and AirLayers.RAIN_CURTAINS.has(m) and WeatherGrid.MOOD_AIR.has(m) and float(WeatherGrid.MOOD_AIR[m][2]) > 0.0, "the air knows %s, and it rains in it" % m)
		check(SettingsPanel.MOODS.has(m) and PhotoMode.MOODS.has(m) and Curtain.MOOD_TEXT.has(m), "the settings, photo mode and the curtain know %s" % m)
		check(Atmosphere.pick_mood({"mood": m, "seed": 5}) == m, "%s can be asked for" % m)
		# under the lid neither sun nor moon lights one side of the murk: no
		# glow round it in the sky and none in the fog, and the far showers are
		# no darker than the air round them
		check(float(Atmosphere.SUN_GLOW.get(m, 1.0)) < 1.0 and float(Atmosphere.FOG_SCATTER.get(m, Atmosphere.FOG_SCATTER_K)) < Atmosphere.FOG_SCATTER_K, "%s has no bright side" % m)
		check(float(RainCurtains.SHADE.get(m, 0.3)) < 0.3, "the far showers in %s are the murk's own grey" % m)
	check(SettingsPanel.MOODS.size() == SettingsPanel.MOOD_NAMES.size(), "every mood in the settings has a name")
	# a battle in the rain at night soaks the ground (so the lights reflect)
	var atmo := Atmosphere.new()
	atmo.mood = "rain_night"
	check(atmo.soaked(), "the wet night soaks the ground")
	atmo.mood = "night"
	check(not atmo.soaked() or OS.has_environment("FL_DEBUG_WET"), "the dry night doesn't")
	check(float(Atmosphere.SUN_GLOW.rain_night) == 0.0 and float(Atmosphere.FOG_SCATTER.rain_night) == 0.0 and float(RainCurtains.SHADE.rain_night) == 0.0, "the wet night is the same grey-blue all round")
	check(Atmosphere.PAINTED_SKY.contains("uniform float sun_glow") and Atmosphere.PAINTED_SKY.contains("sd *= sun_glow;"), "the sky's glow round the light can be turned down")
	atmo.free()
