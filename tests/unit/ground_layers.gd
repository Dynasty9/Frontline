extends UnitTest
## What lies on the ground or a wall (a grass fire's burn, a building's char,
## tread prints, the road and what's laid on it) is see-through, so it is
## sorted with the smoke, dust and flames. It must draw before them all: they
## stand in front of it, and drawn after a cloud it paints over the cloud.


func test_ground_layers_draw_under_the_smoke() -> void:
	check(GroundFires.GROUND_LAYER < 0, "a burn draws before the smoke at 0")
	var v := Vfx.new()
	check(v.char_material().render_priority < 0, "a building's char draws before its smoke")
	check(v.roof_char_material().render_priority < 0, "a roof's char draws before its smoke")
	v.free()
