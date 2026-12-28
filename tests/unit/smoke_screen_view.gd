extends UnitTest
## A smoke round's screen is set on its emitter and fog only when there is
## something new to show (Projectile.smoke_screen_due): the first frame, a
## cloud that has grown or thinned, or the effects settings it is drawn by
## changed. A cloud holding its size is left alone.


func test_an_unchanged_cloud_is_left_alone() -> void:
	var p := Projectile.new()
	check(p.smoke_screen_due(), "its first frame sets the screen")
	check(not p.smoke_screen_due(), "the same nothing a frame later is left alone")
	p.smoke_r = 2.6
	check(p.smoke_screen_due(), "a cloud that has grown is set")
	check(not p.smoke_screen_due(), "and held at that size, left alone")
	p.smoke_r = 6.5
	check(p.smoke_screen_due(), "grown to its full size, set")
	for i in 5:
		check(not p.smoke_screen_due(), "at its full size frame %d, left alone" % i)
	p.smoke_r = 6.49
	check(p.smoke_screen_due(), "the first sign of thinning is set")
	p.smoke_r = 0.0
	check(p.smoke_screen_due(), "gone, set (it stops emitting)")
	p.free()


func test_a_changed_effects_setting_sets_it_again() -> void:
	var p := Projectile.new()
	p.smoke_r = 6.5
	p.smoke_screen_due()
	check(not p.smoke_screen_due(), "held")
	var effects: Variant = Settings.get_v("effects")
	var vol_fog: Variant = Settings.get_v("vol_fog")
	Settings.v["effects"] = (int(effects) + 1) % 3
	check(p.smoke_screen_due(), "a new effects level sets it")
	check(not p.smoke_screen_due(), "once")
	Settings.v["vol_fog"] = not bool(vol_fog)
	check(p.smoke_screen_due(), "volumetric fog turned over sets it")
	check(not p.smoke_screen_due(), "once")
	Settings.v["effects"] = effects
	Settings.v["vol_fog"] = vol_fog
	p.free()
