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
## None in the browser: its renderer compiles shaders again for every new
## light, a hitch mid-battle (as Headlights); the glass still glows there.
const WEB_POOL := 0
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
## Room lamps: when men go into a lived-in house and its roof lifts away (so
## the commander can see them), the room with the lamp on is lit from inside,
## warm, by a lamp under the ceiling; it casts shadows, so its light stays
## within the walls and comes out only through the windows and doors. For the
## nearest ROOMS houses so opened.
const ROOMS := 2
const ROOM_ENERGY := 1.6
const ROOM_UP := 2.3  # (the lamp under a ground floor's ceiling, above the ground)

var atmo: Atmosphere
var _pool: Array[SpotLight3D] = []
## Which window each pooled light has: a key ("eid:index"), or "" for none.
var _keys: Array[String] = []
var _fade := PackedFloat32Array()
var _energy := PackedFloat32Array()
var _hearth := PackedFloat32Array()  # each light's firelight phase, or -1 for a steady lamp
var _clock := 0.0
var _t := 0.0
var _rooms: Array[OmniLight3D] = []


func setup(a: Atmosphere) -> void:
	atmo = a
	name = "WindowLights"


func tick(dt: float) -> void:
	_clock += dt
	# lights handed a window fade up between the picks, and firelight flickers
	for i in _pool.size():
		if _keys[i] == "":
			continue
		if _fade[i] < 1.0:
			_fade[i] = minf(1.0, _fade[i] + dt * FADE_IN)
		if _fade[i] < 1.0 or _hearth[i] >= 0.0:
			_pool[i].light_energy = _energy[i] * _fade[i] * (flicker(_clock, _hearth[i]) if _hearth[i] >= 0.0 else 1.0)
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
	if atmo.debug_off == &"window_lights":
		want = 0
	match OS.get_environment("FL_DEBUG_WINDOW_AB"):
		"off":
			want = 0
		"soft":
			shadowed = 0
	var picked := {}
	if want > 0:
		picked = pick(atmo.world.structures_near(atmo.world.cam.focus_pos, REACH), atmo.world.cam.focus_pos, want)
		var eye := atmo.get_viewport().get_camera_3d()
		if atmo.eyes_in_room() and eye != null:
			for key: String in picked.keys():
				if behind(picked[key], eye.global_position):
					picked.erase(key)
	if OS.has_environment("FL_DEBUG_WINDOW_LIGHTS"):
		print("WINDOW_LIGHTS t=%.1f glow=%.2f want=%d shadowed=%d picked=%d rooms=%d" % [atmo.world.time, glow, want, shadowed, picked.size(), _rooms.filter(func(r: OmniLight3D) -> bool: return r.visible).size()])
	_light_rooms(glow if shadowed > 0 else 0.0)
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


## The lit windows, for the wet street to reflect (WetLights): each pane's
## glow, seen from in front of it, a little dimmer than the lamp's own pool
## (the glass glows over its whole size, not as a bulb).
func wet_sources(wet: WetLights, cam: Vector3, fwd: Vector3) -> void:
	for i in _pool.size():
		var l := _pool[i]
		if _keys[i] == "" or not l.visible or l.light_energy <= 0.05:
			continue
		var out := -l.global_basis.z
		var glass := l.global_position + out * LAMP_BACK
		wet.offer(glass, l.light_color.srgb_to_linear() * (l.light_energy * 0.5), 0.6, Vector3(out.x, 0.0, out.z).normalized(), -0.2, cam, fwd)


## Light the rooms of the nearest lived-in houses whose roofs have lifted away
## (`glow` 0: none, as when the lights' shadows are off, since without one a
## lamp in a room lights the street through its walls).
func _light_rooms(glow: float) -> void:
	var lit: Array = []
	if atmo.debug_off == &"room_lamps":
		glow = 0.0
	if glow > 0.05 and atmo.world.cam != null:
		lit = open_rooms(atmo.world.structures_near(atmo.world.cam.focus_pos, REACH), atmo.world.cam.focus_pos, ROOMS)
	while _rooms.size() < lit.size():
		var l := OmniLight3D.new()
		l.light_color = COLOR
		l.omni_attenuation = 1.3
		l.shadow_enabled = true
		l.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
		l.light_size = 0.1
		l.shadow_bias = 0.04
		l.shadow_normal_bias = 1.0
		l.light_volumetric_fog_energy = 0.0
		add_child(l)
		_rooms.append(l)
	for i in _rooms.size():
		var l := _rooms[i]
		if i >= lit.size():
			l.visible = false
			continue
		var roof: Structure = lit[i]
		var at := roof.position
		l.global_position = Vector3(at.x, atmo.world.ground_y(at) + ROOM_UP, at.z)
		l.omni_range = maxf(roof.size.x, roof.size.z) * 0.75 + 1.5
		l.light_energy = ROOM_ENERGY * glow
		l.visible = true


## The roofs among `structures`, nearest `focus` first (at most n), that are
## lifted away (men inside), or have men under them while the player sees
## through someone's own eyes, over a house with a lamp lit in it: a lit window
## of a wall under the roof's footprint.
static func open_rooms(structures: Array, focus: Vector3, n: int) -> Array:
	var roofs: Array = []
	var walls: Array = []
	for st: Variant in structures:
		var s := st as Structure
		if s == null or s.gone or s.dark or s.model == null:
			continue
		if s.skind == StructureKind.ROOF and (s.men_under or not s.model.visible) and not s.burnt:
			roofs.append(s)
		elif not s.lamps.is_empty():
			walls.append(s)
	var out: Array = []
	for r: Structure in roofs:
		var half := Vector2(r.size.x * 0.5 + 0.6, r.size.z * 0.5 + 0.6)
		var c := Vector2(r.position.x, r.position.z)  # (an entity's position is the world's: see Structure._roof_view)
		var lit := false
		for w: Structure in walls:
			var xf := w.model.global_transform
			for lamp: Array in w.lamps:
				var p: Vector3 = xf * (lamp[0] as Vector3)
				if Defs.point_in_obb(Vector2(p.x, p.z), c, half, r.yaw):
					lit = true
					break
			if lit:
				break
		if lit:
			out.append(r)
	out.sort_custom(func(a: Structure, b: Structure) -> bool: return a.position.distance_squared_to(focus) < b.position.distance_squared_to(focus))
	return out.slice(0, n)


## Whether the house at `p` has a fire in the grate rather than a lamp lit
## (one in seven): its firelight's phase (0..TAU), or -1 for a steady lamp.
## The same integer hash of its 4 m cell as the window glass's (Mats: lit), so
## glass and the light it throws flicker together.
static func hearth(p: Vector3) -> float:
	const M := 0xFFFFFFFF
	var x := (floori(p.x * 0.25) + 4096) & M
	var z := (floori(p.z * 0.25) + 4096) & M
	var h := ((x * 1597334677) & M) ^ ((z * 3812015801) & M)
	h = ((h ^ (h >> 16)) * 2246822519) & M
	h ^= h >> 13
	if (h & 1023) >= 140:
		return -1.0
	return float((h >> 10) & 255) / 255.0 * TAU


## Firelight's flicker at time t for a phase (as the glass's).
static func flicker(t: float, phase: float) -> float:
	return 0.8 + 0.12 * sin(t * 7.3 + phase) + 0.08 * sin(t * 17.9 + phase * 3.0)


## The n lit windows nearest `focus` among `structures`, nearest first: key
## -> [world transform of the model, lamp] (a lamp as BuildingKit.lamp records it).
static func pick(structures: Array, focus: Vector3, n: int) -> Dictionary:
	var scored := []
	for st: Variant in structures:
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


## Is `eye` in the room behind this window (of `pick`'s)? The lamp hung there
## to light the street would put a hard bright ring on the wall round it: in
## the room only the room's own lamp is seen (_light_rooms).
static func behind(window: Array, eye: Vector3) -> bool:
	var xf: Transform3D = window[0]
	var lamp: Array = window[1]
	var off := eye - xf * (lamp[0] as Vector3)
	return off.length() < RANGE and off.dot(xf.basis * (lamp[1] as Vector3)) < 0.0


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
		_hearth.append(-1.0)


## Hang light i in the room behind its window and shine it out through the
## glass; `shadowed`, the wall and frame cut it to the window's shape.
func _aim(i: int, pick_v: Array, glow: float, shadowed: bool) -> void:
	var xf: Transform3D = pick_v[0]
	var lamp: Array = pick_v[1]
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
	_hearth[i] = hearth(c)
	l.light_color = COLOR * Color(1.0, 0.8, 0.6) if _hearth[i] >= 0.0 else COLOR
	l.light_energy = _energy[i] * _fade[i]
	l.visible = true
