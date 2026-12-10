extends Node3D
## Distant orographic cloud banks; bounded volumes leave the battlefield clear.

var material := ShaderMaterial.new()


func setup(atmo: Atmosphere) -> void:
	material.shader = preload("res://scripts/game/weather/mountain_clouds.gdshader")
	material.set_shader_parameter("noise_tex", preload("res://assets/sky/cloud_noise.res"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(atmo.world.settings.get("seed", 1)) + 1907
	var phase := rng.randf() * TAU
	for i in 8:
		var angle := phase + i * TAU / 8.0 + rng.randf_range(-0.12, 0.12)
		var direction := Vector2(cos(angle), sin(angle))
		var reach := (MapDims.HALF + 1100.0) / maxf(absf(direction.x), absf(direction.y))
		var bank := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		bank.mesh = box
		bank.material_override = material
		bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bank.position = Vector3(direction.x * reach, rng.randf_range(320.0, 420.0), direction.y * reach)
		bank.scale = Vector3(rng.randf_range(1400.0, 1750.0), rng.randf_range(440.0, 620.0), 900.0)
		bank.rotation.y = -angle
		add_child(bank)
	apply_settings(atmo)


func apply_settings(atmo: Atmosphere) -> void:
	var quality := clampi(int(Settings.get_v("mountain_clouds")), 0, 4)
	# (soft banks of the old kind look painted beside clouds with depth)
	visible = quality > 0 and not atmo._vc_on
	material.set_shader_parameter("steps", [8, 8, 12, 20, 32][quality])
	material.set_shader_parameter("detail", quality >= 3)
	material.set_shader_parameter("still", bool(Settings.get_v("reduce_motion")))
	# (the light as it is now: a mood's own, or one blending into the next while time passes)
	var mood: Dictionary = atmo._d if not atmo._d.is_empty() else Atmosphere.MOODS[atmo.mood]
	material.set_shader_parameter("lit_color", (mood.get("tint", mood.sun) as Color) * atmo.by_mood(LIT, 0.95))
	material.set_shader_parameter("shade_color", (mood.fog as Color) * 0.8)
	var sunlight := Basis.from_euler(Vector3(deg_to_rad(-float(mood.elev)), deg_to_rad(float(mood.azim)), 0.0)).z
	material.set_shader_parameter("sun_direction", sunlight)
	material.set_shader_parameter("coverage", atmo.by_mood(COVERAGE, 0.56))


## How brightly the light catches the banks (moonlight barely), and how much
## of the sky they cover, by mood.
const LIT := {"night": 0.11, "rain_night": 0.04, "rain_dusk": 0.45}
## (Rain after dark is one low lid from end to end: no banks stand out of it.)
const COVERAGE := {"rain": 0.47, "rain_dusk": 1.3, "rain_night": 1.3, "overcast": 0.47, "snow": 0.47}
