class_name WindowLights
extends Node3D
## Lamplight thrown out of lit windows into the street, by dusk and night.
##
## A lit window's glass glows (the `window_lit` surface), but a lamp in a room
## lights more than its window: the light falls out through the glass onto the
## pavement, the sill and whoever walks past, in a pool the shape of the
## window with the bars of its frame across it. That pool is what makes a
## street at night read as lived in, and what a soldier crossing it is seen in.
##
## Each window the builders lit is recorded with its model (BuildingKit.lamp,
## Structure.lamps). Ten times a second the windows nearest the camera's focus
## are handed a spot light each from a small pool: the lamp hangs in the room
## behind the glass, a little above the window's head, and shines out through
## it. The nearest few (Shadows from fire and flares) cast shadows, and then
## the wall round the window and the frame's bars cut the light to the
## window's shape as they would in life; the rest are a soft cone the size of
## the window, which the wall's outside face, turned away from the lamp, never
## takes. A window keeps its light while it stays among the nearest, and a
## light coming on fades up, so the pools don't pop as the camera pans.
##
## Looks only: the lights are drawn on each screen and never simulated.

## How many windows throw light at once, by the Effects setting (Low, Medium, High).
const POOL := [0, 16, 40]
## The browser draws every light per object: fewer.
const WEB_POOL := 8
## How many of the nearest cast shadows (the window's shape), by Shadows from fire and flares.
const SHADOWED := [0, 4, 10]
## How far from the camera's focus a window may be and still light the street.
const REACH := 80.0
## Where the room's lamp hangs: this far behind the glass, and this far above the window's head.
const LAMP_BACK := 1.5
const LAMP_UP := 0.35
## A lamp's light through a window of 1.4 m^2 at full lamplight (night), and how far it reaches.
const ENERGY := 16.0
const RANGE := 10.0
## Warm, like the glass (Mats "window_lit": col_c), a touch paler since it has spread.
const COLOR := Color(1.0, 0.78, 0.56)
## How quickly a light handed a window fades up (per second).
const FADE_IN := 4.0

var atmo: Atmosphere
var _pool: Array[SpotLight3D] = []
## Which window each pooled light has: a key ("eid:index"), or "" for none.
var _keys: Array[String] = []
var _fade := PackedFloat32Array()
var _energy := PackedFloat32Array()
var _t := 0.0
## FL_DEBUG_WINDOW_FLIP_SHOT=PATH: FL_DEBUG_WINDOW_FLIP_AT seconds into the battle (8), the
## battle holds still and the same frame is saved with the lights on, off and
## on again (PATH_on.png, PATH_off.png, PATH_on2.png), then the game quits.
var _flip_off := false


func setup(a: Atmosphere) -> void:
	atmo = a
	name = "WindowLights"


func _ready() -> void:
	if OS.has_environment("FL_DEBUG_WINDOW_FLIP_SHOT"):
		_flip(OS.get_environment("FL_DEBUG_WINDOW_FLIP_SHOT"))


func _flip(path: String) -> void:
	var at := float(OS.get_environment("FL_DEBUG_WINDOW_FLIP_AT")) if OS.has_environment("FL_DEBUG_WINDOW_FLIP_AT") else 8.0
	while atmo == null or atmo.world == null or atmo.world.time < at:
		await get_tree().process_frame
	Engine.time_scale = 0.0
	for step: Array in [["on", false], ["off", true], ["on2", false]]:
		_flip_off = step[1]
		_t = 0.0
		for f in 45:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [path, step[0]])
	get_tree().quit()


func tick(dt: float) -> void:
	# lights handed a window fade up between the picks
	for i in _pool.size():
		if _keys[i] != "" and _fade[i] < 1.0:
			_fade[i] = minf(1.0, _fade[i] + dt * FADE_IN)
			_pool[i].light_energy = _energy[i] * _fade[i]
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.1
	var glow: float = atmo.by_mood(Atmosphere.LAMPLIGHT, 0.0)
	var want := 0
	var shadowed := 0
	if glow > 0.05 and atmo.world.cam != null:
		if OS.has_feature("web"):
			want = WEB_POOL
		else:
			want = int(POOL[clampi(int(Settings.get_v("effects")), 0, 2)])
			if int(Settings.get_v("shadows")) > 0:
				shadowed = int(SHADOWED[clampi(int(Settings.get_v("light_shadows")), 0, 2)])
	# (FL_DEBUG_WINDOW_AB=off or =soft, to time what they cost)
	if _flip_off:
		want = 0
	match OS.get_environment("FL_DEBUG_WINDOW_AB"):
		"off":
			want = 0
		"soft":
			shadowed = 0
	var picked := {}
	if want > 0:
		picked = pick(atmo.world.structures_near(atmo.world.cam.focus_pos, REACH), atmo.world.cam.focus_pos, want)
	if OS.has_environment("FL_DEBUG_WINDOW_LIGHTS"):
		print("WINDOW_LIGHTS glow=%.2f want=%d shadowed=%d picked=%d" % [glow, want, shadowed, picked.size()])
	# the nearest few cast shadows (pick lists them nearest first)
	var shade := {}
	for key: String in picked:
		if shade.size() >= shadowed:
			break
		shade[key] = true
	_grow(want)
	# keep the lights that still have a window among the picked; free the rest
	for i in _pool.size():
		if _keys[i] != "" and picked.has(_keys[i]):
			_aim(i, picked[_keys[i]], glow, shade.has(_keys[i]))
			picked.erase(_keys[i])
		else:
			_keys[i] = ""
			_pool[i].visible = false
	# hand the windows newly picked to free lights
	var free := 0
	for key: String in picked:
		while free < _pool.size() and _keys[free] != "":
			free += 1
		if free >= _pool.size():
			break
		_keys[free] = key
		_fade[free] = 0.0
		_aim(free, picked[key], glow, shade.has(key))


## The n lit windows nearest `focus` among `structures`, nearest first: key
## -> [world transform of the model, lamp] (a lamp as BuildingKit.lamp records it).
static func pick(structures: Array, focus: Vector3, n: int) -> Dictionary:
	var scored := []
	for st in structures:
		var s := st as Structure
		if s == null or s.lamps.is_empty() or s.dark or not s.view_active or s.model == null or not s.model.is_visible_in_tree():
			continue
		var xf := s.model.global_transform
		for i in s.lamps.size():
			var lamp: Array = s.lamps[i]
			var p: Vector3 = xf * (lamp[0] as Vector3)
			scored.append([p.distance_squared_to(focus), "%d:%d" % [s.eid, i], xf, lamp])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out := {}
	for i in mini(n, scored.size()):
		out[scored[i][1]] = [scored[i][2], scored[i][3]]
	return out


func _grow(n: int) -> void:
	while _pool.size() < n:
		var l := SpotLight3D.new()
		l.light_color = COLOR
		l.shadow_enabled = false
		l.spot_range = RANGE
		l.spot_attenuation = 1.2
		# (a soft beam in the night's mist, never a searchlight)
		l.light_volumetric_fog_energy = 0.6
		l.light_specular = 0.6
		# a lamp's bulb and shade, not a point: the window's edges blur a little
		l.light_size = 0.06
		l.shadow_bias = 0.04
		l.shadow_normal_bias = 1.0
		l.visible = false
		add_child(l)
		_pool.append(l)
		_keys.append("")
		_fade.append(0.0)
		_energy.append(0.0)


## Hang light i in the room behind its window and shine it out through the
## glass; `shadowed`, the wall and frame cut it to the window's shape.
func _aim(i: int, pick: Array, glow: float, shadowed: bool) -> void:
	var xf: Transform3D = pick[0]
	var lamp: Array = pick[1]
	var c: Vector3 = xf * (lamp[0] as Vector3)
	var out: Vector3 = (xf.basis * (lamp[1] as Vector3)).normalized()
	var size: Vector2 = lamp[2]
	var at := c - out * LAMP_BACK + Vector3.UP * (size.y * 0.5 + LAMP_UP)
	var dir := (c - at).normalized()
	var l := _pool[i]
	l.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), at)
	# the window as the lamp sees it: its half-width and its half-height
	# foreshortened by how steeply the lamp looks down through it. A shadowed
	# light may spill past it (the wall stops that); a soft one is the
	# window's own size, fading out towards its rim.
	var dist := at.distance_to(c)
	var ax := atan(size.x * 0.5 / dist)
	var ay := atan(size.y * 0.5 * absf(dir.dot(out)) / dist)
	l.spot_angle = rad_to_deg(maxf(ax, ay) * (1.5 if shadowed else 1.0))
	l.spot_angle_attenuation = 0.2 if shadowed else 0.6
	l.shadow_enabled = shadowed
	# brighter in some rooms than others, as the glass is
	var room := fposmod(sin(c.x * 12.9898 + c.z * 78.233 + floorf(c.y * 0.4) * 37.719) * 43758.5453, 1.0)
	_energy[i] = ENERGY * glow * (0.55 + 0.6 * room) * size.x * size.y / 1.4
	l.light_energy = _energy[i] * _fade[i]
	l.visible = true
