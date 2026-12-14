class_name Rainfall
extends Node3D
## Rain around the camera (Atmosphere's rainy moods): streaks falling past the
## view, splashes where they land near what the camera looks at, and the
## sound of it. Lightning and thunder stay with Atmosphere, which lights the
## sky and the field for each strike.

var _rain: GeometryInstance3D  # (GPU or CPU particles: see Vfx.part)
var _splash: GeometryInstance3D
var _rain_snd: AudioStreamPlayer


## `deform`: the ground's deformation layers (splashes land on dug ground).
func _init(deform: Texture2DArray) -> void:
	_make_rain()
	_make_splashes(deform)
	if Sfx.enabled:
		_rain_snd = Sfx.make_ambience("rain", -11.0)
		add_child(_rain_snd)



## The falling rain round the camera.
func _make_rain() -> void:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(55, 1, 55)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 2.0
	pm.initial_velocity_min = 26.0
	pm.initial_velocity_max = 32.0
	pm.gravity = Vector3.ZERO
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	var rain := GPUParticles3D.new()
	rain.amount = int(4500 * Settings.fx_mult())
	rain.lifetime = 1.6
	rain.preprocess = 1.6
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.025, 0.65)
	rain.draw_pass_1 = q
	var rm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RAIN_SHADER
	rm.shader = sh
	rain.material_override = rm
	rain.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	rain.local_coords = false
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.visibility_aabb = AABB(Vector3(-70, -60, -70), Vector3(140, 80, 140))
	if Vfx.gl:
		rain.amount = int(rain.amount * 0.35)  # (CPU particles in the browser: see Vfx.part)
	_rain = Vfx.part(rain)
	add_child(_rain)


## The splashes on the ground the camera looks at.
func _make_splashes(deform: Texture2DArray) -> void:
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(40, 0.02, 40)
	sp.direction = Vector3.UP
	sp.spread = 40.0
	sp.initial_velocity_min = 0.6
	sp.initial_velocity_max = 1.4
	sp.gravity = Vector3(0, -9.8, 0)
	sp.scale_min = 0.6
	sp.scale_max = 1.2
	var splash := GPUParticles3D.new()
	splash.amount = int(2500 * Settings.fx_mult())
	splash.lifetime = 0.25
	splash.process_material = sp
	var sq := QuadMesh.new()
	sq.size = Vector2(0.08, 0.08)
	splash.draw_pass_1 = sq
	var smat := ShaderMaterial.new()
	var splash_shader := Shader.new()
	splash_shader.code = MapDims.shader(SPLASH_SHADER)
	smat.shader = splash_shader
	smat.set_shader_parameter("deform", deform)
	smat.set_shader_parameter("water_level", WaterMap.LEVEL)
	splash.material_override = smat
	splash.local_coords = false
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	splash.visibility_aabb = AABB(Vector3(-50, -5, -50), Vector3(100, 517, 100))
	if Vfx.gl:
		splash.amount = int(splash.amount * 0.35)
	_splash = Vfx.part(splash)
	add_child(_splash)

## Keeps the rain over the camera and the splashes round what it looks at.
func follow(world: World) -> void:
	var f := world.cam.focus_pos
	_rain.global_position = world.cam.cam.global_position + Vector3(0, 15, 0)
	_splash.global_position = Vector3(f.x, 0, f.z)
	# Individual splash vertices find the ground; distant droplets are subpixel.
	var nearby := world.cam.cam.global_position.distance_to(Vector3(f.x, world.ground_y(f), f.z)) < 140.0
	Vfx.set_emitting(_splash, nearby)
	_splash.visible = nearby


static var RAIN_SHADER: String = preload("res://scripts/shaders/atmosphere/rain_shader.gdshaderinc").code


static var SPLASH_SHADER: String = preload("res://scripts/shaders/atmosphere/splash_shader.gdshaderinc").code
