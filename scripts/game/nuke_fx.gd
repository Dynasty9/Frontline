class_name NukeFx
extends Node3D
## (view) A nuclear burst as it's seen and heard (Nuke has what it does).
##
## A flash that whites out the screen for a blink and lights the whole field;
## the fireball, white-hot, swelling to some thirty metres in under a second,
## then rising and cooling through orange and red to smoke; the condensation
## and dust of the shock front racing out along the ground at the speed of
## sound; the stem it sucks up behind it, and the cap rolling round itself at
## the top - the mushroom; the base surge of dust spreading out over the
## ground. Heard when the sound gets there, felt as the ground wave arrives.
## A handful of meshes and one light for a minute and a half: no particles.

const LIFE := 95.0
const CLOUD_SHADER := preload("res://scripts/shaders/nuke_cloud.gdshader")

var world: World
var gz := Vector3.ZERO  # ground zero, on the ground
var tt := 0.0  # seconds since the burst

var _ball: MeshInstance3D
var _stem: MeshInstance3D
var _cap: MeshInstance3D
var _surge: MeshInstance3D
var _shock: MeshInstance3D
var _light: OmniLight3D
var _flash: ColorRect
var _flash_layer: CanvasLayer
var _mats: Array[ShaderMaterial] = []
var _shook := false


static func burst(w: World, p: Vector3) -> NukeFx:
	var n := NukeFx.new()
	n.world = w
	n.gz = p
	n.name = "NukeFx"
	var parent: Node = w.fx.vfx if w.fx and w.fx.vfx else w
	parent.add_child(n)
	return n


func _ready() -> void:
	top_level = true
	global_position = gz
	_ball = _part(_sphere(), 2.2, 1.0)
	_stem = _part(_cyl(0.55, 1.0), 1.4, 1.6)
	_cap = _part(_torus(), 2.0, -1.0)
	_surge = _part(_cyl(0.75, 1.0), 1.6, 0.6)
	_shock = _part(_torus(), 0.8, 0.4)
	_light = OmniLight3D.new()
	_light.shadow_enabled = false
	_light.light_color = Color(1.0, 0.95, 0.85)
	_light.omni_attenuation = 1.2
	add_child(_light)
	# the flash itself: for a blink nothing on the screen but white
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(gz) if cam else 0.0
	if d < 2600.0:
		_flash_layer = CanvasLayer.new()
		_flash_layer.layer = 90
		_flash = ColorRect.new()
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.color = Color(1.0, 0.97, 0.9, 0.0)
		_flash.set_meta("k", clampf(1.25 - d / 2000.0, 0.25, 0.92))
		_flash_layer.add_child(_flash)
		add_child(_flash_layer)
	# the air round it lights up (what the browser's renderer draws as its flash)
	var air: AirLights = world.atmo.air.lights if world.atmo and world.atmo.air else null
	if air:
		air.flash(gz + Vector3(0, 30, 0), Color(1.0, 0.92, 0.8), 60.0, 420.0, 1.2)
	if world.atmo:
		world.atmo.heat.blast(gz, 6.0)
		if world.atmo.air:
			world.atmo.air.blast(gz, 4.0, false, 0.0)  # (the pall left hanging over the ground)
	if world.fx and world.fx.vfx:
		world.fx.vfx.crater(gz, 6.0)
		world.fx.vfx.explode(gz + Vector3(0, 0.5, 0), 3.0, "he")  # (earth and debris thrown up at its foot)
	if world.atmo and world.atmo.grass:
		world.atmo.grass.scar(gz, 70.0, 1.0)  # the grass burnt off round ground zero
	# the sound: the crack, then the long roll of it, when it gets here
	var heard := d
	var late := Sfx.travel_time(gz) if heard < 400.0 else minf(heard / Sfx.SOUND_SPEED, 8.0)
	_play_later("nuke_boom", late, 8.0 - clampf(heard / 120.0, 0.0, 14.0))
	_play_later("thunder", late + 1.2, 2.0 - clampf(heard / 150.0, 0.0, 12.0))
	_shake_at = late
	world.stat("nuke_fx")
	_step()


var _shake_at := 0.0


func _play_later(snd: String, after: float, vol: float) -> void:
	if after <= 0.02:
		Sfx.play_far(snd, vol, 1.0)
		return
	get_tree().create_timer(after).timeout.connect(func(): Sfx.play_far(snd, vol, 1.0))


func _process(dt: float) -> void:
	tt += dt
	if tt > LIFE:
		queue_free()
		return
	_step()


func _step() -> void:
	var heat := exp(-tt / 2.2)
	# the fireball: out to thirty metres in under a second, then up and cooling
	var r := 30.0 * (1.0 - exp(-tt * 5.0)) + 0.35 * tt
	var rise := 0.0 if tt < 0.8 else 150.0 * (1.0 - exp(-(tt - 0.8) / 11.0))
	var flat := lerpf(1.0, 0.6, clampf((tt - 2.0) / 10.0, 0.0, 1.0))
	var wide := lerpf(1.0, 1.45, clampf((tt - 2.0) / 12.0, 0.0, 1.0))
	var drift := Fires.WIND * maxf(0.0, tt - 15.0) * 0.6  # (and the wind takes it, in the end)
	var top := Vector3(0, r * 0.85 + rise, 0) + drift
	_ball.position = top
	_ball.scale = Vector3(r * wide, r * flat, r * wide)
	var fade := 1.0 - clampf((tt - 45.0) / (LIFE - 45.0), 0.0, 1.0)
	_look(_ball, heat, 0.96 * fade)
	# the stem it draws up after it, and the cap rolling round its rim
	_look(_stem, 0.0, 0.0)
	if tt > 1.2:
		var h := maxf(1.0, top.y - r * flat * 0.6)
		var sr := lerpf(6.0, 13.0, clampf(tt / 20.0, 0.0, 1.0))
		_stem.position = Vector3(drift.x * 0.5, h * 0.5, drift.z * 0.5)
		_stem.scale = Vector3(sr, h, sr)
		_look(_stem, heat * 0.5, minf(1.0, (tt - 1.2) / 2.0) * 0.8 * fade)
	_look(_cap, 0.0, 0.0)
	if tt > 1.8:
		var cr := r * wide * 0.95
		_cap.position = top - Vector3(0, r * flat * 0.25, 0)
		_cap.scale = Vector3(cr, cr * 0.55, cr)
		_look(_cap, heat * 0.8, minf(1.0, (tt - 1.8) / 2.5) * 0.9 * fade)
	# the base surge: dust driven out over the ground
	var sr2 := 150.0 * (1.0 - exp(-tt / 4.5))
	_surge.scale = Vector3(sr2, 9.0 + 5.0 * clampf(tt / 10.0, 0.0, 1.0), sr2)
	_surge.position = Vector3(0, 2.0, 0) + drift * 0.3
	_look(_surge, 0.0, 0.7 * clampf(tt / 1.5, 0.0, 1.0) * (1.0 - clampf((tt - 12.0) / 40.0, 0.0, 1.0)))
	# the shock front: a pale ring racing out at the speed of sound
	_look(_shock, 0.0, 0.0)
	if tt < 1.4:
		var shr := 20.0 + 340.0 * tt
		_shock.scale = Vector3(shr, 4.0, shr)
		_shock.position = Vector3(0, 2.5, 0)
		_look(_shock, 0.0, 0.55 * (1.0 - tt / 1.4))
	# the light: a flash brighter than day, then the glow of the fireball
	_light.position = top
	_light.light_energy = 70.0 * exp(-tt * 3.0) + 7.0 * heat
	_light.omni_range = lerpf(220.0, 600.0, exp(-tt * 0.8))
	_light.light_color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.45, 0.15), clampf(tt / 3.0, 0.0, 1.0))
	_light.visible = tt < 12.0
	if _flash:
		var a := float(_flash.get_meta("k")) * exp(-tt * 3.5)
		_flash.color.a = a
		if a < 0.01 and tt > 0.5:
			_flash_layer.queue_free()
			_flash = null
	if not _shook and tt >= _shake_at:
		_shook = true
		if world.cam and Settings.get_v("shake"):
			var d := world.cam.focus_pos.distance_to(gz)
			world.cam.shake(clampf(1.3 - d / 900.0, 0.15, 1.2))
	for m in _mats:
		m.set_shader_parameter("t", tt)


func _look(mi: MeshInstance3D, heat: float, a: float) -> void:
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("alpha", a)
	mi.visible = a > 0.005


func _part(mesh: Mesh, sc: float, roll: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = CLOUD_SHADER
	m.set_shader_parameter("scale", sc)
	m.set_shader_parameter("roll", roll)
	mi.material_override = m
	_mats.append(m)
	add_child(mi)
	return mi


static func _sphere() -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 40
	s.rings = 20
	return s


static func _cyl(top: float, bottom: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = 1.0
	c.radial_segments = 28
	c.rings = 8
	c.cap_top = false
	c.cap_bottom = false
	return c


static func _torus() -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = 0.55
	t.outer_radius = 1.0
	t.rings = 40
	t.ring_segments = 16
	return t
