extends "res://scripts/ui/pilot/hud_armour.gd"
## What the crew of an anti-aircraft vehicle have in front of them: the
## search radar's scope with its sweep going round and every aircraft this
## side can see painted on it, the optical sight with its lead rings for the
## guns, and the missile's seeker, which growls at an aircraft near the sight
## line and boxes the one a missile is flying at.
##
## The hull is an armoured vehicle's, so the driver's panel and the marks seen
## from the hatch are that HUD's.

## The scope's phosphor, the tube behind it, and the ring sight's lit glass.
const PHOSPHOR := Color(0.45, 1.0, 0.55)
const TUBE := Color(0.004, 0.03, 0.016, 0.9)
const RING_GLASS := Color(1.0, 0.82, 0.4)
const SWEEP_S := 3.0  # seconds for the aerial to go round once
const SCAN_EVERY := 0.25  # how often the plot is brought up to date
const AFTERGLOW := 14  # fading lines behind the sweep, close enough to read as one glow
## What the seeker will take, as the host judges a launch (Vehicle._pilot_missile).
const SEEKER_CONE := 0.09
const SEEKER_NEAR := 22.0
## The lead rings: a crossing aircraft at this speed (km/h) is held on its ring.
const RING_TEXT := ["100", "200", "300"]

var contacts: Array[Entity] = []  # aircraft on the plot
var seeker: Entity = null  # what the seeker is growling at
var _scan_wait := 0.0
var _sweep := 0.0


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	t = tele()
	_scan(_dt)
	_sweep = fposmod(_sweep + _dt * TAU / SWEEP_S, TAU)
	match view.view_name():
		PilotView.SIGHT:
			draw_air_sight(ci, size)
		PilotView.SEAT:
			draw_driver(ci, size)
			if has_radar():
				draw_scope(ci, Vector2(118.0, TOP_BAND + 122.0), 84.0)
		_:
			draw_overlay(ci, size)
			if has_radar():
				draw_scope(ci, Vector2(118.0, 150.0), 84.0)
			_seeker_marks(ci, size * 0.5, INF)
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


# --- what the instruments read ------------------------------------------------------------

## A search radar comes with the missiles; a gun on a pickup is laid by eye.
func has_radar() -> bool:
	return v.vdef.has("sam")


func sam_reach() -> float:
	return float(v.vdef.get("sam_range", 160.0))


## How far out the scope shows (m).
func scope_reach() -> float:
	return sam_reach() * 1.5


## Bring the plot up to date: every aircraft in reach that this side can see,
## and of the hostile ones, the one nearest the sight line for the seeker.
func _scan(dt: float) -> void:
	_scan_wait -= dt
	if _scan_wait > 0.0:
		return
	_scan_wait = SCAN_EVERY
	contacts.clear()
	seeker = null
	var reach := scope_reach()
	var from := v.turret_pos()
	var dir := v.pilot_aim_dir()
	var best := SEEKER_CONE
	var armed_sam := int(t.get("sam", 0)) > 0
	for group: Array in [v.world.vehicles, v.world.drones]:
		for e: Entity in group:
			if e == v or e.gone or not e.visible_to_team(v.team):
				continue
			if e is Vehicle and not (e as Vehicle).is_air():
				continue
			var to := e.center_point() - from
			if Defs.flat(to).length() > reach:
				continue
			contacts.append(e)
			var far := to.length()
			if armed_sam and e.is_hostile_to(v.team) and far >= SEEKER_NEAR and far <= sam_reach():
				var off := dir.angle_to(to)
				if off < best:
					best = off
					seeker = e


func _live(e: Entity) -> bool:
	return e != null and is_instance_valid(e) and not e.gone


# --- the radar scope ----------------------------------------------------------------------

## The plan position indicator: the vehicle at the middle, the sight line up
## the scope, range rings, the sweep with its afterglow, and a blip for each
## aircraft, brightest as the sweep passes and fading until it comes round.
func draw_scope(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r + 5.0, TUBE)
	ci.draw_arc(c, r, 0.0, TAU, 64, UiKit.fa(PHOSPHOR, 0.7), 1.0)
	ci.draw_arc(c, r * 2.0 / 3.0, 0.0, TAU, 48, UiKit.fa(PHOSPHOR, 0.22), 1.0)
	ci.draw_arc(c, r / 3.0, 0.0, TAU, 32, UiKit.fa(PHOSPHOR, 0.22), 1.0)
	ci.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), UiKit.fa(PHOSPHOR, 0.14), 1.0)
	ci.draw_line(c - Vector2(0, r), c + Vector2(0, r), UiKit.fa(PHOSPHOR, 0.14), 1.0)
	for i in AFTERGLOW:
		var a := _sweep - float(i) * 0.022
		ci.draw_line(c, c + Vector2(sin(a), -cos(a)) * r, UiKit.fa(PHOSPHOR, (0.8 if i == 0 else 0.3) * (1.0 - float(i) / AFTERGLOW)), 1.5 if i == 0 else 3.0)
	# the sight line is up the scope; north and the bow are marked on the rim
	var sight := v.rotation.y + v.turret_yaw
	_rim_mark(ci, c, r, sight, "N", UiKit.DIM)
	_rim_mark(ci, c, r, v.turret_yaw, "", UiKit.ACCENT)
	ci.draw_line(c + Vector2(0, -r), c + Vector2(0, -r - 6.0), UiKit.TEXT, 1.0)
	# the missiles' reach, as a dashed ring
	var reach := scope_reach()
	ci.draw_arc(c, r * sam_reach() / reach, -PI * 0.5 - 0.5, -PI * 0.5 + 0.5, 12, UiKit.fa(RING_GLASS, 0.5), 1.0)
	var fwd := Vector2(-sin(sight), -cos(sight))
	var right := Vector2(cos(sight), -sin(sight))
	var lock := locked()
	for e in contacts:
		if not _live(e):
			continue
		var rel := Vector2(e.position.x - v.position.x, e.position.z - v.position.z)
		var plot := Vector2(rel.dot(right), -rel.dot(fwd)) / reach
		if plot.length() > 1.0:
			continue
		var p := c + plot * r
		var behind := fposmod(_sweep - atan2(plot.x, -plot.y), TAU)
		var glow := lerpf(1.0, 0.3, behind / TAU)
		if e.is_hostile_to(v.team):
			ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), UiKit.fa(UiKit.BAD, glow))
		else:
			ci.draw_arc(p, 3.5, 0.0, TAU, 10, UiKit.fa(PHOSPHOR, glow), 1.5)
		if e == lock:
			UiKit.ticks(ci, Rect2(p - Vector2(5, 5), Vector2(10, 10)), UiKit.BAD, 4.0, 2.0)
		elif e == seeker:
			UiKit.ticks(ci, Rect2(p - Vector2(5, 5), Vector2(10, 10)), RING_GLASS, 4.0, 2.0)
	UiKit.caps_at(ci, Vector2(c.x - r, c.y + r + 22.0), "radar", 10, UiKit.FAINT)
	var text := "%d M" % int(reach)
	UiKit.mono_at(ci, Vector2(c.x + r - UiKit.mono_w(text, 10), c.y + r + 22.0), text, 10, UiKit.DIM)
	var count := "%d AIR" % contacts.size()
	_mono_c(ci, Vector2(c.x, c.y + r + 22.0), count, 10, PHOSPHOR if contacts.is_empty() else UiKit.WARN)


## A mark on the scope's rim at a bearing `yaw` to the left of straight up.
func _rim_mark(ci: CanvasItem, c: Vector2, r: float, yaw: float, label: String, col: Color) -> void:
	# (a world bearing of 0 is north; the scope is turned by the sight's own)
	var dir := Vector2(sin(yaw), -cos(yaw))
	ci.draw_line(c + dir * (r - 5.0), c + dir * (r + 5.0), col, 1.5)
	if label != "":
		_mono_c(ci, c + dir * (r - 13.0) + Vector2(0.0, 4.0), label, 9, col)


# --- the optical sight --------------------------------------------------------------------

func draw_air_sight(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	var f := sight_scale(size)
	_range(_dt)
	_rings(ci, c, r)
	_lay_mark(ci, c, r, f)
	_seeker_marks(ci, c, r - 24.0)
	_barrel(ci, size, c, r)
	_air_panel(ci, size, c, r)


## The lead rings: a dot for an aircraft coming straight in, a ring for each
## hundred km/h it crosses at, and spokes to judge its course against.
func _rings(ci: CanvasItem, c: Vector2, r: float) -> void:
	var col := RING_GLASS
	ci.draw_circle(c, 3.0, SHADE)
	ci.draw_circle(c, 2.0, col)
	for i in 3:
		var rr := r * 0.17 * float(i + 1)
		ci.draw_arc(c, rr, 0.0, TAU, 72, SHADE, 3.0)
		ci.draw_arc(c, rr, 0.0, TAU, 72, col, 1.2)
		UiKit.mono_at(ci, c + Vector2(4.0, -rr - 4.0), String(RING_TEXT[i]), 9, col)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var dir := Vector2(sin(a), -cos(a))
		var cardinal := i % 3 == 0
		_ln(ci, c + dir * r * (0.06 if cardinal else 0.17), c + dir * r * (0.6 if cardinal else 0.51), col, 1.4)


## The seeker: a ring that sits on the aircraft it growls at, and a box on
## the one a missile is flying at. `within`: only inside this far of the
## middle of the glass (the sight's picture).
func _seeker_marks(ci: CanvasItem, c: Vector2, within: float) -> void:
	if not v.vdef.has("sam"):
		return
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite() and p.distance_to(c) < within:
			UiKit.ticks(ci, Rect2(p - Vector2(18, 18), Vector2(36, 36)), UiKit.BAD, 9.0, 0.0, 1.5)
			_caps_c(ci, p + Vector2(0.0, 34.0), "lock", 11, UiKit.BAD)
	if _live(seeker) and seeker != lock:
		var p := on_glass(seeker.center_point())
		if p.is_finite() and p.distance_to(c) < within:
			# the ring tightens and slackens with the tone
			var beat := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
			ci.draw_arc(p, 20.0 + beat * 3.0, 0.0, TAU, 28, SHADE, 3.5)
			ci.draw_arc(p, 20.0 + beat * 3.0, 0.0, TAU, 28, RING_GLASS, 1.5)
			_caps_c(ci, p + Vector2(0.0, 40.0), "tone", 11, RING_GLASS)


## Beside the eyepiece: the guns and the missiles on the left with what the
## seeker has, the radar scope and the turret over the hull on the right.
func _air_panel(ci: CanvasItem, size: Vector2, c: Vector2, r: float) -> void:
	var x := 28.0
	var y := c.y - 190.0
	var d := v.vdef
	UiKit.caps_at(ci, Vector2(x, y), v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x, y + 16.0), "air defence sight", 11, UiKit.FAINT)
	_field_keys(ci, Vector2(x, y + 50.0))
	y += 90.0
	var mg := String(d.get("mg", ""))
	if mg != "":
		var up := float(t.get("mg", 0.0))
		_row(ci, Vector2(x, y), String(Defs.WEAPONS[mg].get("name", "guns")), "READY" if up >= 1.0 else "FIRING", up, true)
		y += 28.0
	if d.has("sam"):
		var left := int(t.get("sam", 0))
		var up := float(t.get("sam_ready", 0.0)) if left > 0 else 0.0
		var lock := locked()
		var state := "LOCK" if lock != null else ("EMPTY" if left <= 0 else ("RELOAD" if up < 1.0 else ("TONE" if _live(seeker) else "READY")))
		_row(ci, Vector2(x, y), "missiles", state, up)
		y += 22.0
		# a pip for each round still on the rails
		var full := int((d.sam as Array)[0])
		UiKit.pips(ci, Vector2(x + 16.0, y - 8.0), left, 0, maxi(0, full - left))
		y += 26.0
		var mark := lock if lock != null else seeker
		UiKit.caps_at(ci, Vector2(x, y), "target", 10, UiKit.FAINT)
		if _live(mark):
			var to := mark.center_point() - v.turret_pos()
			UiKit.caps_at(ci, Vector2(x + 60.0, y), mark.display_name(), 12, UiKit.BAD if lock != null else RING_GLASS)
			_figure(ci, Vector2(x, y + 24.0), "range", "%4d" % int(round(to.length())), "m")
			_figure(ci, Vector2(x, y + 46.0), "height", "%4d" % int(round(maxf(0.0, mark.position.y - v.world.ground_y(mark.position)))), "m")
			if mark is Vehicle:
				_figure(ci, Vector2(x, y + 68.0), "speed", "%4d" % int(round((mark as Vehicle).velocity.length() * 3.6)), "km/h")
		else:
			UiKit.caps_at(ci, Vector2(x + 60.0, y), "searching", 12, UiKit.DIM)
	var band := size.x * 0.5 - r
	var px := size.x - band * 0.5
	if has_radar():
		draw_scope(ci, Vector2(px, c.y - 120.0), minf(band * 0.36, 120.0))
		_hull_panel(ci, Vector2(px, c.y + 130.0))
	else:
		_hull_panel(ci, Vector2(px, c.y - 40.0))


func _figure(ci: CanvasItem, at: Vector2, label: String, figure: String, unit: String) -> void:
	UiKit.caps_at(ci, at, label, 10, UiKit.FAINT)
	var w := UiKit.mono_at(ci, at + Vector2(60.0, 0.0), figure, 14, LED)
	UiKit.caps_at(ci, at + Vector2(66.0 + w, 0.0), unit, 10, UiKit.FAINT)
