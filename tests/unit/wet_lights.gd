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
	w.vehicles = [car]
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
	check(wet.count == 0 and wet.strength == 0.0, "dry ground shows no reflection (%d, %.2f)" % [wet.count, wet.strength])
	# nor with the effects on Low
	w.atmo.rain_wet = 1.0
	Settings.v.effects = 0
	wet.tick(air, hl)
	check(wet.count == 0 and wet.strength == 0.0, "none on Low")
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
	check(Atmosphere.GROUND_SHADER.contains("EMISSION += wet_light_streaks(wpos, n, CAMERA_POSITION_WORLD, ROUGHNESS, wet_k)"), "the ground draws it")
	check(Atmosphere.GROUND_SHADER.contains("float wet_k = max(puddle, wet *"), "on the ground's puddles and wet film only")
	check(Atmosphere.ROAD_SHADER.contains("EMISSION += wet_light_streaks(") and Atmosphere.ROAD_SHADER.contains("(wet * 0.55 + pud2 * 0.45) * paved"), "the town's road ribbons draw it")
	check(Mats.SURFACE_SHADER.contains("EMISSION += wet_light_streaks(") and Mats.SURFACE_SHADER.contains("wet * 0.55 + pud * 0.45"), "the street paving draws it")
	var g := WetLights.GLSL
	check(g.contains("global uniform sampler2D wet_lights") and g.contains("global uniform vec4 wet_light_info"), "the lights' globals")
	check(g.contains("float w = wl_wet * wet_light_info.y;") and g.contains("if (count == 0 || w <= 0.001 || dot(to_eye, to_eye) > 129600.0) {\n\t\treturn vec3(0.0);"), "nothing on dry ground or with nothing lit")
	check(g.contains("#if CURRENT_RENDERER != RENDERER_COMPATIBILITY") and g.contains("#else\nvec3 wet_light_streaks(vec3 p, vec3 n, vec3 eye, float wl_rough, float wl_wet) {\n\treturn vec3(0.0);"), "a stub in the browser's renderer")
	check(ProjectSettings.has_setting("shader_globals/wet_lights") and ProjectSettings.has_setting("shader_globals/wet_light_info"), "the globals are declared")
	# the surfaces' wetness follows the ground soaking and drying, so the
	# reflection fades with it
	var wet_tick := _body(FileAccess.get_file_as_string("res://scripts/game/atmosphere.gd"), "func _wet_tick(")
	check(wet_tick.contains("_set_wet(rain_wet)"), "the ground, roads and streets dry with rain_wet")


func _body(src: String, head: String) -> String:
	var at := src.find(head)
	var end := src.find("\nfunc ", at + 1)
	return src.substr(at, end - at)
