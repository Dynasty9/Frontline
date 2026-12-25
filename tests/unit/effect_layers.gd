extends UnitTest
## How the effects are drawn. What lies on the ground or a wall (a grass
## fire's burn, a building's char, tread prints, the road and what's laid on
## it) is see-through, so it is sorted with the smoke, dust and flames, and it
## must draw before them all: they stand in front of it, and drawn after a
## cloud it paints over the cloud. And the fires' and flares' shadows.


func test_ground_layers_draw_under_the_smoke() -> void:
	check(GroundFires.GROUND_LAYER < 0, "a burn draws before the smoke at 0")
	var v := Vfx.new()
	check(v.char_material().render_priority < 0, "a building's char draws before its smoke")
	check(v.roof_char_material().render_priority < 0, "a roof's char draws before its smoke")
	v.free()


func test_fire_shadows_filter_lightly_under_a_temporal_resolve() -> void:
	eq(Atmosphere.light_filter(3, true), 1, "Cinematic, FSR 2: the soft low filter")
	eq(Atmosphere.light_filter(2, true), 1, "High, FSR 2: the soft low filter")
	eq(Atmosphere.light_filter(3, false), 3, "no temporal resolve: as fine as the sun's")
	eq(Atmosphere.light_filter(0, true), 0, "no shadows: hard")
