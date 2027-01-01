extends "res://tests/lib/input_test.gd"
## What he holds takes its light from the sky and the probes (NearLight).


func _metal() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.2, 0.3, 0.4)
	m.metallic = 0.7
	m.ao_enabled = true
	m.ao_light_affect = 0.65
	m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return m


func test_a_material_keeps_what_it_was() -> void:
	var m := _metal()
	var t := NearLight.twin(m)
	eq(t.get_shader_parameter("albedo"), m.albedo_color, "its colour")
	eq(t.get_shader_parameter("metallic"), m.metallic, "its metal")
	eq(t.get_shader_parameter("ao_from"), Vector4(0, 1, 0, 0), "its openings, off the same channel")
	eq(NearLight.twin(m), t, "one for each material, shared as it was")
	check(NearLight.twin(_metal()) != t, "and not another's")


func test_glass_and_glows_are_left() -> void:
	var glass := _metal()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	eq(NearLight.twin(glass), null, "see-through")
	var glow := _metal()
	glow.emission_enabled = true
	eq(NearLight.twin(glow), null, "a glow")
	eq(NearLight.twin(null), null, "nothing at all")


func test_the_shader_has_no_light_from_the_engine() -> void:
	var code := NearLight.lit(NearLight.SHADER)
	check(code.contains("vec4 probe_light("), "it reads the probes")
	check(code.find("AO = 0.0;") > code.find("AO *= probe_k.x;"), "then shuts the engine's own light from all round out")


func test_it_follows_the_sky() -> void:
	var t := NearLight.twin(_metal())
	NearLight.tick({"day": 1.0}, 1.0, true, Color(1, 1, 1))
	var day: Vector3 = t.get_shader_parameter("near_zenith")
	NearLight.tick({"night": 1.0}, 1.0, true, Color(0, 0, 0))
	var night: Vector3 = t.get_shader_parameter("near_zenith")
	check(day.y > night.y * 5.0, "dark by night")
	NearLight.tick({"day": 0.5, "night": 0.5}, 1.0, true, Color(0, 0, 0))
	check(is_equal_approx((t.get_shader_parameter("near_zenith") as Vector3).y, (day.y + night.y) * 0.5), "half way between them at the turn")


func test_every_mood_has_its_sky() -> void:
	for mood: String in Atmosphere.MOODS:
		check(NearLight.SKY.has(mood), mood)
