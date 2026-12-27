extends PilotHud
## What the crew of a tank, an APC or an IFV have in front of them.
##
## Through the sight it is the gunner's primary sight: a round picture with
## the graticule etched on it, the laser's range and the loader's lamp in the
## field, the fire-control readouts beside the eyepiece on the left and the
## turret over the hull on the right. The Coalition's vehicles carry the NATO
## pattern (a centre mark, mil lines, stepped stadia); the other side's the
## Soviet one (chevrons, a range scale down the side, the curved stadiametric
## rangefinder). From the seat it is the driver's console: speed, revs, gear,
## heading and the warning lamps. Head out of the hatch, or from outside, only
## the marks a commander needs.
##
## Everything is built from PilotHud's parts and sits in its layout; the
## anti-aircraft vehicles' HUD extends this one for the hull they share.

## What each of the sight's three fields magnifies (PilotView.SIGHT_FOV).
const MAGNIFICATION := ["3X", "8X", "20X"]
## The stadia: a target this tall (m) standing between the base line and a
## step is at that step's range.
const TARGET_H := 2.5
const STADIA := [50.0, 75.0, 100.0, 150.0, 200.0, 300.0, 400.0]
const STADIA_TEXT := ["5", "7", "10", "15", "20", "30", "40"]  # tens of metres
const MIL_STEPS := [1.0, 2.0, 5.0, 10.0, 20.0, 50.0]
const RANGE_MOST := 400.0  # as far as the laser reads (m)
const RANGE_EVERY := 0.2  # it ranges five times a second
const GEARS := ["1", "2", "3", "4", "5"]
const IDLE := 750.0
const REDLINE := 2600.0
const ARMS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]  # the sight mark's four

var t := {}  # the weapons' state this frame (Pilot.telemetry)
var range_m := -1.0  # what the laser last read (m; -1: nothing in reach)
var rpm := IDLE
var gear := "N"
var _dt := 0.016
var _range_wait := 0.0
var _east := -1


func _process(dt: float) -> void:
	_dt = dt
	super(dt)


## Whose pattern her instruments follow: the vehicle's side settles it.
func eastern() -> bool:
	if _east < 0:
		var east := int(v.vdef.get("team", 0)) == 1
		if OS.has_environment("FL_DEBUG_SIGHT"):
			# "east" or "west", and optionally which field: "east,2"
			var ask := OS.get_environment("FL_DEBUG_SIGHT").split(",")
			east = ask[0] == "east"
			if ask.size() > 1:
				view.zoom_i = clampi(int(ask[1]), 0, PilotView.SIGHT_FOV.size() - 1)
		_east = 1 if east else 0
	return _east == 1


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	t = tele()
	match view.view_name():
		PilotView.SIGHT:
			draw_gunner(ci, size)
		PilotView.SEAT:
			draw_driver(ci, size)
		_:
			draw_overlay(ci, size)
	part_keys(ci, size)


# --- what the instruments read ------------------------------------------------------------

## Whether a scope takes the console's right-hand end (the anti-aircraft
## vehicles' radar does).
func scoped() -> bool:
	return false


## Pixels to a radian through the sight at its magnification.
func sight_scale(size: Vector2) -> float:
	return size.y * 0.5 / tan(deg_to_rad(float(PilotView.SIGHT_FOV[view.zoom_i])) * 0.5)


## How big the sight's round picture is: as big as the glass allows with the
## heading tape clear above it and the keys below.
func sight_r(size: Vector2) -> float:
	return minf(size.x * 0.46, size.y * 0.5 - 66.0 * k)


## Where the sight's readouts stand: on the identity block's name line.
func stand_y(size: Vector2) -> float:
	return ident_top(size) - 15.0 * k


## Where a point in the world falls on the glass (INF if it can't be said:
## behind him, or no camera to say it).
func on_glass(p: Vector3) -> Vector2:
	var rig := v.world.cam
	if rig == null or rig.cam == null or not rig.cam.is_inside_tree():
		return Vector2.INF
	return project(p)


func gun_on_glass() -> Vector2:
	if not v.is_inside_tree():
		return Vector2.INF
	return on_glass(view.gun_mark())


func locked() -> Entity:
	var e: Entity = v.world.entities.get(int(t.get("lock", 0)))
	return e if is_instance_valid(e) and not e.gone else null


## Whether the gun the sight serves has a round up.
func loaded() -> bool:
	return float(t.get("cannon" if bool(v.vdef.get("cannon", false)) else "mg", 0.0)) >= 1.0


## The round in the breech, as the ammunition selector names it.
func round_name() -> String:
	var d := v.vdef
	if bool(d.get("cannon", false)):
		if float(d.get("gun", {}).get("at", 0.0)) > 450.0:
			return "KE"
		return "HEAT" if eastern() else "MPAT"
	var mg := String(d.get("mg", ""))
	return String(Defs.WEAPONS[mg].get("name", "MG")) if mg != "" else ""


## The laser's reading as its display shows it.
func range_text() -> String:
	return "%04d" % int(round(range_m)) if range_m >= 0.0 else "----"


func hull_bearing() -> String:
	return "%03d" % (int(round(heading())) % 360)


func gun_bearing() -> String:
	return "%03d" % (int(round(fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0))) % 360)


## The laser rangefinder: down the gun's line to the first vehicle on it, or
## to the ground. A few times a second, as the real one's readout refreshes.
func _range(dt: float) -> void:
	_range_wait -= dt
	if _range_wait > 0.0:
		return
	_range_wait = RANGE_EVERY
	var from := v.turret_pos()
	var dir := v.pilot_aim_dir()
	var best := -1.0
	var d := 4.0
	while d < RANGE_MOST:
		var p := from + dir * d
		if p.y <= v.world.ground_y(p):
			best = d
			break
		d *= 1.15
	for e: Vehicle in v.world.vehicles:
		if e == v or e.gone or not e.visible_to_team(v.team):
			continue
		var to := e.center_point() - from
		var far := to.length()
		if far < RANGE_MOST and (best < 0.0 or far < best) and dir.angle_to(to) < maxf(0.012, 1.6 / far):
			best = far
	range_m = best


## The engine as the driver hears it: a gear from how fast she's going, the
## revs climbing through each gear and with his foot.
func _engine(dt: float) -> void:
	var top := maxf(float(v.vdef.get("speed", 8.0)), 1.0)
	var frac := clampf(absf(v.speed) / top, 0.0, 1.0)
	var foot := absf(view.pilot.controls.throttle)
	var want := IDLE + foot * 500.0
	if reversing():
		gear = "R"
		want = 850.0 + minf(frac * 3.0, 1.0) * 1500.0
	elif frac < 0.02:
		gear = "N" if foot == 0.0 else "1"
	else:
		var gears := 4 if bool(v.vdef.get("tracked", false)) else 5
		var g := mini(int(frac * gears), gears - 1)
		gear = GEARS[g]
		want = 950.0 + (frac * gears - g) * 1400.0 + foot * 220.0
	rpm = lerpf(rpm, want, 1.0 - exp(-dt * 5.0))


# --- drawing's small change ---------------------------------------------------------------

## How many mils between hash marks, for them to stand a readable way apart.
func _mil_step(mil: float, apart: float) -> float:
	for s: float in MIL_STEPS:
		if s * mil >= apart:
			return s
	return 100.0


## The hull from above with the turret on it: which way the gun points over
## the hull, and where the sight is asking it to go.
func _turret(ci: CanvasItem, at: Vector2, s: float, col: Color) -> void:
	var hull := Rect2(at.x - s * 0.27, at.y - s * 0.5, s * 0.54, s)
	ci.draw_rect(hull, col, false, 1.0)
	# her bow
	ci.draw_line(Vector2(hull.position.x, hull.position.y + s * 0.14), Vector2(hull.end.x, hull.position.y + s * 0.14), col, 1.0)
	var yaw := v.turret_yaw
	var gun := Vector2(-sin(yaw), -cos(yaw))
	ci.draw_arc(at, s * 0.17, 0.0, TAU, 20, UiKit.TEXT, 1.0, true)
	ci.draw_line(at + gun * s * 0.17, at + gun * s * 0.72, UiKit.TEXT, 2.0 * k, true)
	var ask := wrapf(view.pilot.controls.aim_yaw - v.rotation.y, -PI, PI)
	var mark := at + Vector2(-sin(ask), -cos(ask)) * s * 0.84
	ci.draw_arc(mark, 2.5 * k, 0.0, TAU, 8, UiKit.ACCENT, 1.5 * k, true)


## The turret over the hull with both their bearings and her speed under it,
## the lot standing on `foot` (the middle of its bottom edge).
func _hull_panel(ci: CanvasItem, foot: Vector2, s: float) -> void:
	var y := foot.y - 20.0 * k
	var x := foot.x - 88.0 * k
	part_readout(ci, Vector2(x, y), "hull", hull_bearing(), "", 14.0)
	part_readout(ci, Vector2(x + 58.0 * k, y), "gun", gun_bearing(), "", 14.0)
	part_readout(ci, Vector2(x + 116.0 * k, y), "km/h rev" if reversing() else "km/h", "%3d" % int(round(kmh())), "", 14.0)
	_turret(ci, Vector2(foot.x, y - 24.0 * k - s * 0.84), s, UiKit.DIM)


# --- the gunner's sight -------------------------------------------------------------------

func draw_gunner(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := sight_r(size)
	var f := sight_scale(size)
	_range(_dt)
	if eastern():
		_reticle_east(ci, c, r, f, GLASS_AMBER)
	else:
		_reticle_west(ci, c, r, f, GLASS_RED)
	_lay_mark(ci, c, r, f)
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite() and p.distance_to(c) < r - 20.0 * k:
			UiKit.ticks(ci, Rect2(p - Vector2(16, 16) * k, Vector2(32, 32) * k), UiKit.BAD, 8.0 * k, 0.0, 1.5)
	part_eyepiece(ci, size, c, r)
	part_heading(ci, size)
	part_ident(ci, size, "GUNNER'S SIGHT")
	_gunner_readouts(ci, size)
	_hull_panel(ci, Vector2(scope_at(size).x, size.y - (FOOT + 18.0) * k), 88.0 * k)


## The range the laser read and the loader's lamp, in the foot of the field:
## the lamp fills when a round is up.
func _field_readout(ci: CanvasItem, at: Vector2) -> void:
	var text := range_text()
	var w := UiKit.mono_w(text, fs(18))
	UiKit.mono_at(ci, Vector2(at.x - w * 0.5, at.y), text, fs(18), UiKit.TEXT)
	var up := loaded()
	var col := UiKit.GOOD if up else UiKit.WARN
	var lamp := Rect2(at.x - w * 0.5 - 22.0 * k, at.y - 13.0 * k, 12.0 * k, 12.0 * k)
	if up:
		ci.draw_rect(lamp, col)
	else:
		ci.draw_rect(lamp, col, false, 1.5)
	UiKit.caps_at(ci, Vector2(at.x + w * 0.5 + 10.0 * k, at.y), round_name(), fs(12), col)


## The NATO pattern: an open centre with a dot, mil lines out to either side
## and below it, and stepped stadia low on the left.
func _reticle_west(ci: CanvasItem, c: Vector2, r: float, f: float, col: Color) -> void:
	var mil := f * 0.001
	var gap := 12.0 * k
	var reach := r * 0.5
	ci.draw_circle(c, 2.5 * k, SHADE)
	ci.draw_circle(c, 1.5 * k, col)
	ci.draw_arc(c, 6.0 * k, 0.0, TAU, 20, col, 1.0, true)
	ln(ci, c + Vector2(gap, 0), c + Vector2(reach, 0), col)
	ln(ci, c - Vector2(gap, 0), c - Vector2(reach, 0), col)
	ln(ci, c + Vector2(0, gap), c + Vector2(0, reach), col)
	ln(ci, c - Vector2(0, gap), c - Vector2(0, gap + 16.0 * k), col)
	var step := _mil_step(mil, 16.0 * k)
	var n := 1
	while n * step * mil < reach:
		var off := n * step * mil
		if off > gap + 4.0 * k:
			var tall := (9.0 if n % 2 == 0 else 5.0) * k
			ln(ci, c + Vector2(off, -tall), c + Vector2(off, tall), col, 1.4)
			ln(ci, c + Vector2(-off, -tall), c + Vector2(-off, tall), col, 1.4)
			ln(ci, c + Vector2(-tall, off), c + Vector2(tall, off), col, 1.4)
			if n % 2 == 0:
				var label := "%d" % int(n * step)
				mono_c(ci, c + Vector2(off, -14.0 * k), label, fs(9), col)
				mono_c(ci, c + Vector2(-off, -14.0 * k), label, fs(9), col)
		n += 1
	_stadia(ci, c + Vector2(-r * 0.62, r * 0.5), f, r * 0.24, col, false)
	_field_readout(ci, c + Vector2(0.0, r * 0.8))


## The Soviet pattern: a centre chevron with more below it for the drop of
## the shot, lead marks out to the sides, the range scale down the left with
## its pointer at the range read, and the rangefinder's curve below. Its lamp
## and its figures are lit by the graticule's own lamp, so they share its colour.
func _reticle_east(ci: CanvasItem, c: Vector2, r: float, f: float, col: Color) -> void:
	var mil := f * 0.001
	_chevron(ci, c, 11.0 * k, col, 2.0)
	var step := _mil_step(mil, 22.0 * k)
	# the lead marks: strokes, every other one a small chevron with its figure
	var n := 1
	while n * step * mil < r * 0.48:
		var off := n * step * mil
		_lead_mark(ci, c + Vector2(off, 0.0), n, step, col)
		_lead_mark(ci, c - Vector2(off, 0.0), n, step, col)
		n += 1
	# the chevrons below, for longer shots
	for i in range(1, 4):
		var down := float(i) * maxf(step * mil * 1.5, 30.0 * k)
		if down > r * 0.42:
			break
		_chevron(ci, c + Vector2(0.0, down), 7.0 * k, col, 1.5)
		var y := down + 9.0 * k
		ln(ci, c + Vector2(-16.0 * k, y), c + Vector2(-10.0 * k, y), col, 1.4)
		ln(ci, c + Vector2(10.0 * k, y), c + Vector2(16.0 * k, y), col, 1.4)
	# the range scale: hundreds of metres, read against the pointer
	var x := c.x - r * 0.7
	var top := c.y - r * 0.42
	var foot := c.y + r * 0.18
	ln(ci, Vector2(x, top), Vector2(x, foot), col, 1.4)
	for i in 9:
		var y := lerpf(foot, top, float(i) / 8.0)
		var major := i % 2 == 0
		ln(ci, Vector2(x, y), Vector2(x - (10.0 if major else 5.0) * k, y), col, 1.4)
		if major:
			UiKit.mono_at(ci, Vector2(x - 24.0 * k, y + 4.0 * k), "%d" % (i >> 1), fs(10), col)
	if range_m >= 0.0:
		var y := lerpf(foot, top, clampf(range_m / RANGE_MOST, 0.0, 1.0))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x + 4.0 * k, y), Vector2(x + 14.0 * k, y - 5.0 * k), Vector2(x + 14.0 * k, y + 5.0 * k)]), col)
	_stadia(ci, c + Vector2(-r * 0.5, r * 0.56), f, r * 0.22, col, true)
	# the loaded lamp, up in the corner of the field
	var lamp := c + Vector2(-r * 0.46, -r * 0.6)
	if loaded():
		ci.draw_circle(lamp, 6.0 * k, col)
	else:
		ci.draw_arc(lamp, 6.0 * k, 0.0, TAU, 16, col, 1.5, true)
	UiKit.caps_at(ci, lamp + Vector2(12.0, 4.0) * k, round_name(), fs(11), col)
	mono_c(ci, c + Vector2(0.0, r * 0.82), range_text(), fs(18), col)


## One of the marks out to the side of the centre chevron: a stroke, or at
## every other one a small chevron with how many mils out it is.
func _lead_mark(ci: CanvasItem, p: Vector2, n: int, step: float, col: Color) -> void:
	if n % 2 == 0:
		_chevron(ci, p, 6.0 * k, col, 1.5)
		mono_c(ci, p + Vector2(0.0, 26.0 * k), "%d" % int(n * step), fs(9), col)
	else:
		ln(ci, p + Vector2(0.0, 2.0 * k), p + Vector2(0.0, 10.0 * k), col, 1.4)


## A chevron with its point at `apex`: the point is the aiming mark.
func _chevron(ci: CanvasItem, apex: Vector2, s: float, col: Color, w: float) -> void:
	ln(ci, apex, apex + Vector2(-s, s * 1.5), col, w)
	ln(ci, apex, apex + Vector2(s, s * 1.5), col, w)


## The stadia, from `at` (the left end of the base line) rightward: a step
## for each range a standing target still shows a readable height at. The
## NATO sight draws them as separate steps; the Soviet one joins them into
## the rangefinder's curve.
func _stadia(ci: CanvasItem, at: Vector2, f: float, tallest: float, col: Color, curve: bool) -> void:
	# (on whole pixels: a hairline between two rows of them greys out)
	at = at.floor() + Vector2(0.5, 0.5)
	var x := at.x
	var last := Vector2.INF
	for i in STADIA.size():
		var h := f * TARGET_H / float(STADIA[i])
		if h > tallest or h < 5.0 * k:
			continue
		var p := Vector2(x + 13.0 * k, at.y - roundf(h))
		if curve:
			if last.is_finite():
				ln(ci, last, p, col, 1.4)
			ln(ci, p, p + Vector2(0.0, 4.0 * k), col, 1.4)
			last = p
		else:
			ln(ci, Vector2(x + 3.0 * k, p.y), Vector2(x + 23.0 * k, p.y), col, 1.4)
		mono_c(ci, p + Vector2(0.0, -5.0 * k), String(STADIA_TEXT[i]), fs(9), col)
		x += 26.0 * k
	if x > at.x:
		ln(ci, at, Vector2(x, at.y), col, 1.4)


## Where the sight is asking the gun to go, while the turret is still on its
## way there (the picture is the gun's own).
func _lay_mark(ci: CanvasItem, c: Vector2, r: float, f: float) -> void:
	var ctl := view.pilot.controls
	var gun := v.pilot_aim_dir()
	var off := Vector2(-wrapf(ctl.aim_yaw - (v.rotation.y + v.turret_yaw), -PI, PI), -(ctl.aim_pitch - asin(clampf(gun.y, -1.0, 1.0)))) * f
	if off.length() < 5.0 * k:
		return
	var p := c + off.limit_length(r * 0.9)
	var s := 7.0 * k
	ln(ci, p + Vector2(-s, 0), p + Vector2(0, -s), UiKit.ACCENT, 1.0)
	ln(ci, p + Vector2(0, -s), p + Vector2(s, 0), UiKit.ACCENT, 1.0)
	ln(ci, p + Vector2(s, 0), p + Vector2(0, s), UiKit.ACCENT, 1.0)
	ln(ci, p + Vector2(0, s), p + Vector2(-s, 0), UiKit.ACCENT, 1.0)


## The fire-control readouts beside the eyepiece, standing on the identity
## block: the field selected, the range, the round up, and a lamp each for
## the round loaded, the coaxial gun firing and a missile tracking.
func _gunner_readouts(ci: CanvasItem, size: Vector2) -> void:
	var d := v.vdef
	var x := MARGIN * k
	var y := stand_y(size) - 22.0 * k
	var up := loaded()
	var lx := x + part_lamp(ci, Vector2(x, y), "loaded", up, UiKit.GOOD)
	if bool(d.get("cannon", false)) and String(d.get("mg", "")) != "":
		lx += part_lamp(ci, Vector2(lx, y), "coax", (view.pilot.controls.buttons & PilotInput.FIRE2) != 0, UiKit.ACCENT)
	if d.has("atgm"):
		part_lamp(ci, Vector2(lx, y), "track", locked() != null, UiKit.BAD)
	part_readout(ci, Vector2(x, y - 52.0 * k), "round", round_name(), "", 18.0, UiKit.GOOD if up else UiKit.WARN)
	part_readout(ci, Vector2(x, y - 108.0 * k), "range", range_text(), "m")
	_fields(ci, Vector2(x, y - 138.0 * k))


## The field of view in use, of the three, under its label.
func _fields(ci: CanvasItem, at: Vector2) -> void:
	UiKit.caps_at(ci, at - Vector2(0.0, 20.0 * k), "field", fs(10), UiKit.FAINT)
	part_fields(ci, at, MAGNIFICATION)


# --- the driver's console -----------------------------------------------------------------

func draw_driver(ci: CanvasItem, size: Vector2) -> void:
	_engine(_dt)
	part_heading(ci, size)
	if in_cab():
		part_corner(ci, size)
		part_ident(ci, size, "DRIVER'S SEAT")
		return
	var room := part_console(ci, size, scoped())
	part_ident(ci, size, "DRIVER'S SEAT")
	var mid := room.position.x + room.size.x * 0.5
	var r := minf(56.0 * k, (room.size.y - 22.0 * k) * 0.5)
	var cy := room.position.y + r + 2.0 * k
	var most := ceilf(float(v.vdef.get("speed", 8.0)) * 3.6 * 1.25 / 10.0) * 10.0
	part_dial(ci, Vector2(mid - 240.0 * k, cy), r, kmh(), most, 5.0, "km/h", "%d" % int(round(kmh())), -1.0, 2 if most <= 80.0 else 4)
	part_dial(ci, Vector2(mid + 240.0 * k, cy), r, rpm / 100.0, 30.0, 2.0, "rpm x100", "%d" % (int(round(rpm / 50.0)) * 50), REDLINE / 100.0, 5)
	var y := room.position.y + 12.0 * k
	part_readout(ci, Vector2(mid - 96.0 * k, y), "gear", gear, "", 34.0, UiKit.ACCENT if gear == "R" else UiKit.TEXT)
	part_readout(ci, Vector2(mid + 16.0 * k, y), "heading", hull_bearing(), "", 34.0)
	# the warning lamps: what's left of her decides which are lit
	var hp := hull_frac()
	var blink := (Time.get_ticks_msec() / 300) % 2 == 0
	var lamps := [
		["hull", hp < 0.75, UiKit.WARN],
		["engine", hp < 0.5, UiKit.WARN],
		["fire", hp < 0.25 and blink, UiKit.BAD],
		["brake", (view.pilot.controls.buttons & PilotInput.BRAKE) != 0, UiKit.ACCENT],
		["reverse", reversing(), UiKit.TEXT]]
	var w := -14.0 * k
	for l: Array in lamps:
		w += 27.0 * k + UiKit.caps_w(String(l[0]), fs(10))
	var x := mid - w * 0.5
	for l: Array in lamps:
		x += part_lamp(ci, Vector2(x, room.end.y - 10.0 * k), String(l[0]), bool(l[1]), l[2])


## The same on the dashboard of a modelled cab.
func panel_readings() -> Dictionary:
	var out := super()
	var most := ceilf(float(v.vdef.get("speed", 8.0)) * 3.6 * 1.25 / 10.0) * 10.0
	out["big"] = [[kmh(), most, 5.0, "km/h", 2, 1.0, -1.0], [rpm, 3000.0, 250.0, "rpm x100", 2, 100.0, REDLINE]]
	out["figures"][0][1] = gear
	return out


# --- head out, and from outside -----------------------------------------------------------

func draw_overlay(ci: CanvasItem, size: Vector2) -> void:
	draw_marks(ci, size)
	part_heading(ci, size)
	var room := part_console(ci, size, scoped())
	part_ident(ci, size, "HEAD OUT" if view.view_name() == PilotView.HATCH else "OUTSIDE")
	var mid := room.get_center()
	_turret(ci, mid, 66.0 * k, UiKit.DIM)
	var y := room.position.y + 34.0 * k
	part_readout(ci, Vector2(mid.x - 200.0 * k, y), "speed", "%3d" % int(round(kmh())), "km/h rev" if reversing() else "km/h", 26.0)
	part_readout(ci, Vector2(mid.x + 90.0 * k, y), "hull", hull_bearing(), "", 26.0)
	part_readout(ci, Vector2(mid.x + 170.0 * k, y), "gun", gun_bearing(), "", 26.0)


## The sight's mark in the middle, the gun's where the gun has got to, and a
## box on what a missile is tracking.
func draw_marks(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	for d: Vector2 in ARMS:
		ln(ci, c + d * 5.0 * k, c + d * 13.0 * k, UiKit.TEXT)
	var g := gun_on_glass()
	if g.is_finite():
		ci.draw_arc(g, 9.0 * k, 0.0, TAU, 24, UiKit.ACCENT, 1.0, true)
		ci.draw_circle(g, 1.5 * k, UiKit.ACCENT)
		if g.distance_to(c) > 24.0 * k:
			var along := (g - c).normalized()
			ci.draw_line(c + along * 14.0 * k, g - along * 9.0 * k, UiKit.fa(UiKit.ACCENT, 0.4), 1.0)
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(16, 16) * k, Vector2(32, 32) * k), UiKit.BAD, 8.0 * k, 0.0)
