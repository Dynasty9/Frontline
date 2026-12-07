extends UnitTest
## The battle's lights in the smoke and the air (AirLights).


## The air's falloff (air_lights.gdshaderinc, air_light_falloff).
func _falloff(d: float, r: float) -> float:
	var w := maxf(1.0 - d * d / (r * r), 0.0)
	return w * w / (1.0 + d * d * 20.0 / (r * r))


func test_a_flare_lights_the_dust_under_it_as_it_lights_the_ground() -> void:
	var l := OmniLight3D.new()
	l.light_energy = Atmosphere.FLARE_ENERGY
	l.omni_range = Atmosphere.FLARE_RANGE
	l.omni_attenuation = Atmosphere.FLARE_DECAY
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
