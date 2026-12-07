class_name CommanderHud
extends PilotHud
## What a player in his commander's boots has on the glass: the same glass a
## vehicle's instruments are drawn on (`PilotHud`: its layout, its parts, its
## tokens), carrying what a man knows of himself. The heading tape at the top;
## bottom left who he is, how whole he is, the rounds in his magazine and in
## his pouches, his grenades; the keys along the foot.
##
## Under his canopy: how high he is, how fast he's coming down and how long
## he has, and a mark on the ground where he lands if he holds his line. On
## his feet: a cross where his rifle is laid, and the key that climbs into the
## vehicle beside him when there is one.

var cv: CommanderView
var _fall := 0.0  # how fast he's coming down, as it's drawn (m/s)
var _drift := Vector3.ZERO  # and how he's going across the ground: the wind's carry and his slip together
var _last := Vector3.INF


func _process(dt: float) -> void:
	if cv != null and cv.s != null and is_instance_valid(cv.s) and dt > 0.0:
		# (read off how he moves: what flies him is the host's, as it is every paratrooper's)
		var at := cv.s.position
		if _last != Vector3.INF:
			var e := 1.0 - exp(-dt * 4.0)
			_fall = lerpf(_fall, (_last.y - at.y) / dt, e)
			_drift = _drift.lerp(Defs.flat(at - _last) / dt, e)
		_last = at
	super(dt)


func _on_draw() -> void:
	if cv == null or cv.s == null or not is_instance_valid(cv.s) or not cv.s.is_inside_tree():
		return
	k = face.size.y / 900.0
	draw_hud(face, face.size)


## Which way he's looking, in degrees, 0 north (up the map), clockwise.
func heading() -> float:
	return fposmod(-rad_to_deg(cv.pilot.controls.aim_yaw), 360.0)


func sight_bearing() -> float:
	return heading()


func project(p: Vector3) -> Vector2:
	var cam := cv.world.cam.cam
	if cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p)


## Height over the ground (m).
func agl() -> float:
	return maxf(0.0, cv.s.position.y - cv.world.ground_y(cv.s.position))


## His kit as the host last told it: {"hp", "mag", "reserve", "frags",
## "reload"} (before its first word, what can be seen from here).
func kit() -> Dictionary:
	var t := cv.pilot.body_telemetry()
	if float(t.hp) < 0.0:
		var w := cv.s.cur_weapon()
		t = {"hp": cv.s.health_frac(), "mag": float(w.get("mag", 0)), "reserve": 0.0, "frags": 0.0, "reload": 1.0}
	return t


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	var s := cv.s
	var aloft := CommanderBody.in_air(s)
	if aloft:
		_draw_landing(ci, size)
	else:
		_draw_cross(ci, size)
		_draw_board(ci, size)
	part_heading(ci, size)
	if aloft:
		_draw_descent(ci, part_console(ci, size))
	else:
		part_scrim(ci, size, CONSOLE_H * k * 1.1)
	_draw_ident(ci, size)
	_draw_keys(ci, Vector2(size.x * 0.5, size.y - 9.0 * k))


## Who he is and how he is, bottom left, laid out as a vehicle's identity
## block is: his name, what he's about, his health as steps, and a row each
## for his weapon (rounds in the magazine / in his pouches) and his grenades.
func _draw_ident(ci: CanvasItem, size: Vector2) -> void:
	var s := cv.s
	var t := kit()
	var w := s.cur_weapon()
	var x := MARGIN * k
	var y := size.y - FOOT * k - 14.0 * k - 2.0 * 20.0 * k - 58.0 * k
	UiKit.caps_at(ci, Vector2(x, y), s.sname, fs(15), UiKit.TEXT)
	var state := "under canopy" if CommanderBody.in_air(s) else ("crouched" if s.posture == Soldier.Post.CROUCH else "on foot")
	UiKit.caps_at(ci, Vector2(x, y + 17.0 * k), "commander · " + state, fs(11), UiKit.FAINT)
	var hp := float(t.hp)
	UiKit.caps_at(ci, Vector2(x, y + 44.0 * k), "health", fs(10), UiKit.FAINT)
	UiKit.steps(ci, Vector2(x + 52.0 * k, y + 35.0 * k), hp * 12.0, 12, hull_col(hp), 7.0 * k, 10.0 * k)
	var rows := []
	if not w.is_empty():
		var loading := float(t.reload) < 1.0
		var full := maxf(float(w.get("mag", 1)), 1.0)
		rows.append([String(w.get("name", "weapon")), "%d / %d" % [int(t.mag), int(t.reserve)], float(t.reload) * 0.99 if loading else float(t.mag) / full])
	rows.append(["grenades", "%d" % int(t.frags), 1.0 if int(t.frags) > 0 else 0.0])
	part_weapons(ci, Vector2(x, y + 58.0 * k), rows)


## Under the canopy: the readouts a jumper counts down by, in the console.
func _draw_descent(ci: CanvasItem, room: Rect2) -> void:
	var h := agl()
	var x := room.position.x + 24.0 * k
	var y := room.position.y + 26.0 * k
	x += part_readout(ci, Vector2(x, y), "height", "%3d" % int(round(h)), "m") + 44.0 * k
	x += part_readout(ci, Vector2(x, y), "descent", "%.1f" % maxf(_fall, 0.0), "m/s") + 44.0 * k
	# (still falling free, the canopy has yet to fill: the whole of a jump from here)
	var open := _fall < float(Defs.PARA.fall) * 1.5
	var left := h / float(Defs.PARA.fall) if open else Paradrop.fall_time(h)
	x += part_readout(ci, Vector2(x, y), "to ground", "%2d" % int(ceil(left)), "s") + 44.0 * k
	part_readout(ci, Vector2(x, y), "drift", "%.1f" % _drift.length(), "m/s")
	part_lamp(ci, Vector2(room.position.x + 24.0 * k, y + 74.0 * k), "canopy", open, UiKit.GOOD)


## Where he comes down if he holds his line: a ring on the ground, ticked at
## its quarters, and how far off it is. High up it's under his feet and off
## the glass: then it sits at the edge it lies beyond, with an arrow to it.
func _draw_landing(ci: CanvasItem, size: Vector2) -> void:
	var s := cv.s
	var at := CommanderBody.landing(s.position, _drift, _fall, agl())
	at.y = cv.world.ground_y(at)
	var r := 13.0 * k
	var room := Rect2(MARGIN * k + r, 84.0 * k, size.x - 2.0 * (MARGIN * k + r), size.y - CONSOLE_H * k - 84.0 * k - r - 44.0 * k)
	var p := project(at)
	if not p.is_finite():
		p = Vector2(size.x * 0.5, size.y)  # (under and behind the lens: off the bottom)
	var on := Vector2(clampf(p.x, room.position.x, room.end.x), clampf(p.y, room.position.y, room.end.y))
	if on.distance_to(p) > 1.0:
		var way := (p - on).normalized()
		var tip := on + way * (r + 12.0 * k)
		var side := way.orthogonal() * 5.0 * k
		ci.draw_colored_polygon(PackedVector2Array([tip, tip - way * 8.0 * k + side, tip - way * 8.0 * k - side]), UiKit.ACCENT)
	p = on
	ci.draw_arc(p, r, 0.0, TAU, 32, SHADE, 3.0, true)
	ci.draw_arc(p, r, 0.0, TAU, 32, UiKit.ACCENT, 1.5, true)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ln(ci, p + d * (r - 4.0 * k), p + d * (r + 6.0 * k), UiKit.ACCENT)
	caps_c(ci, p + Vector2(0.0, r + 20.0 * k), "landing", fs(10), UiKit.TEXT)
	mono_c(ci, p + Vector2(0.0, r + 33.0 * k), "%d m" % int(round(Defs.flat(at - s.position).length())), fs(10), UiKit.DIM)


## Where his rifle is laid: a cross on the first ground along his line of
## sight (the middle of the glass, looking through his eyes).
func _draw_cross(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	if cv.view_name() != CommanderView.EYES:
		var from := cv.drawn() + Vector3.UP * cv.eye_height()
		var to := from + cv.aim_dir() * 90.0
		var hit: Dictionary = cv.world.terrain.ray_ground(from, to) if cv.world.terrain != null else {}
		var p := project(hit.position if not hit.is_empty() else to)
		if p.is_finite():
			c = p
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 4.0, c + d * 14.0, SHADE, 3.0)
		ci.draw_line(c + d * 5.0, c + d * 13.0, UiKit.TEXT, 1.5)


## The vehicle beside him he can climb into, and the key that does it.
func _draw_board(ci: CanvasItem, size: Vector2) -> void:
	var seat := cv.boardable()
	if seat == null:
		return
	var key := Keys.label("pilot_exit")
	var text := "board " + seat.display_name()
	var w := UiKit.mono_w(key, 10) + 8.0 + 6.0 + UiKit.caps_w(text, fs(12))
	var at := Vector2(size.x * 0.5 - w * 0.5, size.y * 0.5 + 78.0 * k)
	var x := at.x + UiKit.key(ci, at - Vector2(0.0, 11.0), key, true) + 6.0
	UiKit.caps_at(ci, Vector2(x, at.y), text, fs(12), UiKit.TEXT)


## The keys he's most likely to want, across the foot of the glass.
func _draw_keys(ci: CanvasItem, at: Vector2) -> void:
	var keys := [["pilot_view", "view"], ["commander_leave", "map"]]
	if CommanderBody.in_air(cv.s):
		keys.push_front(["pilot_fwd", "steer (with the movement keys)"])
	else:
		keys = [["pilot_up", "run"], ["pilot_down", "crouch"], ["pilot_missile", "reload"], ["pilot_smoke", "grenade"]] + keys
	var total := 0.0
	for key: Array in keys:
		total += UiKit.mono_w(Keys.label(String(key[0])), 10) + 8.0 + 6.0 + UiKit.caps_w(String(key[1]), 10) + 18.0
	var x := at.x - total * 0.5
	for key: Array in keys:
		x += UiKit.key(ci, Vector2(x, at.y - 11.0), Keys.label(String(key[0]))) + 6.0
		x += UiKit.caps_at(ci, Vector2(x, at.y), String(key[1]), 10, UiKit.DIM) + 18.0
