extends UnitTest
## The smoke of burning fuel as its fire goes out (FireViews): it thins away
## rather than turning at once into thick pale balls lit by flames long dead.


func _smoke_after(left: float, fire := 0.0) -> Array:
	var views := FireViews.new(null)
	var h := Node3D.new()
	var s := GPUParticles3D.new()
	s.name = "Smoke"
	s.set_meta(&"fuel_smoke", true)
	h.add_child(s)
	h.set_meta(&"smoke_kind", Vfx.SMOKE_FUEL)
	Mats.set_inst(s, &"smoulder_col", Vector4(0.32, 0.32, 0.33, 0.0))
	if left >= 0.0:
		h.set_meta(&"left", left)
	views._burn_smoke(h, s, fire, 0.5 * absf(left), 1.0)
	views._smoke_glow(h, fire)
	var out := [Mats.get_inst(s, &"smoke_density"), (Mats.get_inst(s, &"smoulder_col") as Vector4).w, Mats.get_inst(s, &"local_light")]
	h.free()
	return out


func test_burnt_out_fuel_thins_as_it_pales() -> void:
	var fresh := _smoke_after(1.0)
	var half := _smoke_after(0.5)
	eq(float(fresh[1]), 0.0, "The black smoke in the air doesn't turn pale the moment the flames die")
	check(float(half[1]) > 0.2, "It pales as it goes")
	check(float(half[0]) < 0.3 * float(fresh[0]), "and is thin by then: %s of %s" % [half[0], fresh[0]])


func test_no_glow_without_flames() -> void:
	eq(_smoke_after(1.0)[2], Vector3.ZERO, "Smoke isn't lit by a fire that's out")
	check((_smoke_after(-1.0, 1.0)[2] as Vector3).x > 0.1, "but it is by one that burns")


func test_a_damaged_engine_still_smokes_grey() -> void:
	check(float(_smoke_after(-1.0)[1]) > 0.5, "A holed engine with no flames smokes grey as before")


## (blended past fully opaque, the smoke takes away more of the flame behind it
## than is there: its red and green go below nothing and the puff turns blue)
func test_dense_smoke_is_never_more_than_opaque() -> void:
	var alpha := ""
	for line in FileAccess.get_file_as_string("res://scripts/shaders/flare_smoke.gdshader").split("\n"):
		if line.strip_edges().begins_with("ALPHA ="):
			alpha = line
	check(alpha.contains("min(dense * COLOR.a * smoke_density, 1.0)"), "its density is capped: %s" % alpha.strip_edges())
