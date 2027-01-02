extends UnitTest
## Through a man's own eyes the shade is darker, the colour calmer and the far
## air thicker (PersonGrade); on the commander's map nothing of it shows.

const NIGHT := "night"
var _mood := "golden"


func _by_mood(table: Dictionary, other: float) -> float:
	return float(table.get(_mood, other))


func _clear_day() -> FogPlan:
	var fog := FogPlan.new()
	fog.fog_density = 0.3
	fog.fog_depth_begin = 332.0
	fog.fog_depth_end = 2832.0
	fog.fog_sky_affect = 0.35
	return fog


func test_the_map_keeps_its_own_picture() -> void:
	check(is_equal_approx(PersonGrade.saturation(_by_mood, 0.0), 1.0), "The map's colour stays")
	check(is_equal_approx(PersonGrade.contrast(_by_mood, 0.0), 1.0), "The map's contrast stays")
	check(is_equal_approx(PersonGrade.shade_lift(_by_mood, 0.0), 1.0), "The map's shade stays lifted")
	var fog := _clear_day()
	PersonGrade.thicken(fog, _by_mood, 0.0)
	check(is_equal_approx(fog.fog_density, 0.3) and is_equal_approx(fog.fog_depth_begin, 332.0), "The map's air stays clear")


func test_in_person_the_far_air_thickens_and_the_fight_stays_clear() -> void:
	check(PersonGrade.saturation(_by_mood, 1.0) < 0.9, "The colour is calmer")
	check(PersonGrade.contrast(_by_mood, 1.0) > 1.0, "The contrast is stronger")
	check(PersonGrade.shade_lift(_by_mood, 1.0) < 1.0, "The shade is left darker")
	var fog := _clear_day()
	PersonGrade.thicken(fog, _by_mood, 1.0)
	var at := func(d: float) -> float: return fog.fog_density * clampf((d - fog.fog_depth_begin) / (fog.fog_depth_end - fog.fog_depth_begin), 0.0, 1.0)
	check(float(at.call(50.0)) == 0.0, "No haze at fifty metres")
	check(float(at.call(200.0)) < 0.08, "Hardly any at two hundred, where men fight")
	check(float(at.call(1200.0)) > 0.3, "The far hills lie in it")


func test_weather_already_in_the_air_is_never_thinned() -> void:
	_mood = "sandstorm"
	var fog := _clear_day()
	fog.fog_density = 0.99
	fog.fog_depth_begin = 77.0
	PersonGrade.thicken(fog, _by_mood, 1.0)
	check(is_equal_approx(fog.fog_density, 0.99) and is_equal_approx(fog.fog_depth_begin, 77.0), "A sandstorm is as thick as it was")
	_mood = "hazy"
	PersonGrade.thicken(fog, _by_mood, 1.0)
	check(is_equal_approx(fog.fog_density, 0.99), "Air thicker than the haze stays so")


func test_night_keeps_its_light() -> void:
	_mood = NIGHT
	check(is_equal_approx(PersonGrade.saturation(_by_mood, 1.0), 1.0), "Night is drained already")
	check(is_equal_approx(PersonGrade.contrast(_by_mood, 1.0), 1.0), "Night is dark enough")
	check(is_equal_approx(PersonGrade.shade_lift(_by_mood, 1.0), 1.0), "Night's shade stays lifted")
