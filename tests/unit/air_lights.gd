extends UnitTest
## The battle's lights in the smoke and the air (AirLights).


## The air's falloff (air_lights.gdshaderinc, air_light_falloff).
func _falloff(d: float, r: float) -> float:
	var w := maxf(1.0 - d * d / (r * r), 0.0)
	return w * w / (1.0 + d * d * 20.0 / (r * r))


func test_a_flare_lights_the_dust_under_it_as_it_lights_the_ground() -> void:
	var l := OmniLight3D.new()
	l.light_energy = FlareViews.FLARE_ENERGY
	l.omni_range = FlareViews.FLARE_RANGE
	l.omni_attenuation = FlareViews.FLARE_DECAY
	var e := AirLights.steady_energy(l)
	# the ground 40 to 60 m from the charge has E / d^2 of it; the air there
	# should have about as much, not the hundreds that blazed dust white
	for d: float in [40.0, 60.0]:
		var air := e * _falloff(d, l.omni_range)
		var ground := l.light_energy / (d * d)
		check(air > ground * 0.4 and air < ground * 2.5, "at %d m the air has %.2f, the ground %.2f" % [int(d), air, ground])
	l.free()


func test_the_gentler_lights_give_their_energy_as_it_is() -> void:
	var l := OmniLight3D.new()
	l.light_energy = 4.0
	l.omni_range = 12.0
	l.omni_attenuation = 1.4  # (a fire's glow)
	check(is_equal_approx(AirLights.steady_energy(l), 4.0), "a fire's glow is unchanged")
	l.free()


## A star shell's light on its own smoke (flare_smoke.gdshader, local_at): what
## reaches a puff d metres from the charge.
func _smoke_light(d: float) -> float:
	var h := FlareViews.FLARE_SMOKE_HALF
	return FlareViews.FLARE_SMOKE_LIGHT.y * h * h / (h * h + d * d)


func test_a_flare_blazes_its_smoke_beside_it_and_dims_it_up_the_column() -> void:
	check(_smoke_light(0.5) > 3.0, "beside the charge the smoke is white-hot (%.2f)" % _smoke_light(0.5))
	check(_smoke_light(10.0) < 0.25, "ten metres up it is dim (%.2f)" % _smoke_light(10.0))
	check(_smoke_light(FlareViews.FLARE_SMOKE_HALF) * 2.0 - FlareViews.FLARE_SMOKE_LIGHT.y < 0.01, "halved at FLARE_SMOKE_HALF")


func test_a_flare_canopy_is_lit_but_not_burnt_white() -> void:
	# (its cloth at the crown, the brightest part, under the tonemapper's white)
	var crown := 0.78 * FlareViews.FLARE_CLOTH_GLOW
	check(crown > 0.6 and crown < 1.4, "the crown of the canopy draws at %.2f" % crown)
	check(FlareViews.FLARE_CLOTH_SHADER.contains("unshaded"), "the charge's 3000 never lights the canopy itself")
