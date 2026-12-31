extends UnitTest
## The one body of smoke off a fire (SmokeColumn): it climbs while the fire
## feeds it, and leaves the ground and goes when the fire is out.


func test_it_climbs_off_a_fire_that_is_lit() -> void:
	var smoke := SmokeColumn.new(Vfx.SMOKE_FUEL, 1.0)
	smoke.emitting = true
	smoke.run_on(1.0)
	var early := _reach(smoke)
	smoke.run_on(1.0)
	check(_reach(smoke).y > early.y and early.y > 1.0, "its head climbs")
	eq(_reach(smoke).x, 0.0, "and its foot stays on the fire")
	smoke.free()


func test_it_leaves_a_fire_that_is_out_and_is_gone_in_its_lifetime() -> void:
	for kind in SmokeColumn.WAYS.size():
		var smoke := SmokeColumn.new(kind, 1.4)
		smoke.emitting = true
		smoke.run_on(60.0)
		smoke.emitting = false
		smoke.run_on(smoke.lifetime * 0.5)
		check(_reach(smoke).x > 1.0, "kind %d: its foot is off the ground" % kind)
		smoke.run_on(smoke.lifetime * 0.5)
		check(_reach(smoke).x >= _form(smoke).x, "kind %d: none of it is left" % kind)
		smoke.free()


func test_a_new_strike_starts_its_column_from_the_ground() -> void:
	var smoke := SmokeColumn.new(SmokeColumn.STRIKE, 1.0)
	smoke.emitting = true
	smoke.run_on(60.0)
	smoke.emitting = false
	smoke.run_on(2.0)
	smoke.cast(SmokeColumn.STRIKE, 2.0)
	eq(_reach(smoke), Vector4.ZERO, "none of the last one's smoke is left in it")
	eq(_form(smoke).y, 2.0, "and it is as broad as the new one")
	smoke.free()


func _reach(smoke: SmokeColumn) -> Vector4:
	return smoke.get_instance_shader_parameter(&"reach")


func _form(smoke: SmokeColumn) -> Vector4:
	return Mats.get_inst(smoke, &"form")
