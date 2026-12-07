extends PilotHud
## What the crew of a tank, an APC or an IFV have in front of them.
##
## Through the sight it is the gunner's primary sight: a round picture with
## the graticule etched on it, the laser's range and the loader's lamp in the
## field, and the fire-control panel beside the eyepiece. The Coalition's
## vehicles carry the NATO pattern (a centre mark, mil lines, stepped stadia);
## the other side's the Soviet one (chevrons, a range scale down the side, the
## curved stadiametric rangefinder). From the seat it is the driver's panel:
## speed, revs, gear, heading and the warning lamps. Head out of the hatch, or
## from outside, only the marks a commander needs.
##
## The anti-aircraft vehicles' HUD extends this one for the hull they share.

## The graticules' own light: a NATO sight's is lit red, a Soviet one's by a
## yellow lamp; the fire-control readouts are green LEDs.
const WEST_GLASS := Color(1.0, 0.36, 0.26)
const EAST_GLASS := Color(1.0, 0.86, 0.42)
const LED := Color(0.5, 1.0, 0.56)
const SHADE := Color(0.0, 0.0, 0.0, 0.42)  # under each etched line, so it reads on sunlit ground
const BARREL := Color(0.008, 0.01, 0.009)  # the inside of the sight's tube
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
const TOP_BAND := 64.0  # the housing over the driver's vision block

var t := {}  # the weapons' state this frame (Pilot.telemetry)
var range_m := -1.0  # what the laser last read (m; -1: nothing in reach)
var rpm := IDLE
var gear := "N"
var _dt := 0.016
var _range_wait := 0.0
var _east := -1
var _mask: Array[PackedVector2Array] = []
var _mask_for := Vector3.ZERO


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
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


# --- what the instruments read ------------------------------------------------------------

func hull_hp() -> float:
	var hp := float(t.get("hp", 0.0))
	return hp if hp > 0.0 else v.health_frac()


## Pixels to a radian through the sight at its magnification.
func sight_scale(size: Vector2) -> float:
	return size.y * 0.5 / tan(deg_to_rad(float(PilotView.SIGHT_FOV[view.zoom_i])) * 0.5)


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
	return on_glass(view.drawn().origin + (v.turret_pos() - v.position) + v.pilot_aim_dir() * 400.0)


func locked() -> Entity:
	var e: Entity = v.world.entities.get(int(t.get("lock", 0)))
	return e if e != null and is_instance_valid(e) and not e.gone else null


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

## An etched line: itself, over its own shadow.
func _ln(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.5) -> void:
	ci.draw_line(a, b, SHADE, w + 1.5)
	ci.draw_line(a, b, col, w)


func _mono_c(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color) -> void:
	UiKit.mono_at(ci, Vector2(at.x - UiKit.mono_w(s, size) * 0.5, at.y), s, size, col)


func _caps_c(ci: CanvasItem, at: Vector2, s: String, size: int, col: Color) -> void:
	UiKit.caps_at(ci, Vector2(at.x - UiKit.caps_w(s, size) * 0.5, at.y), s, size, col)


## The sight's tube: everything outside the round picture, blacked out. Four
## corner pieces, worked out once for a size of glass.
func _barrel(ci: CanvasItem, size: Vector2, c: Vector2, r: float) -> void:
	var key := Vector3(size.x, size.y, r)
	if key != _mask_for:
		_mask_for = key
		_mask.clear()
		for q in 4:
			var sx := 1.0 if q == 0 or q == 3 else -1.0
			var sy := -1.0 if q < 2 else 1.0
			var pts := PackedVector2Array()
			for i in 25:
				var a := float(i) / 24.0 * PI * 0.5
				pts.append(c + Vector2(sx * sin(a), sy * cos(a)) * r)
			pts.append(Vector2(c.x + sx * (size.x * 0.5 + 2.0), c.y))
			pts.append(Vector2(c.x + sx * (size.x * 0.5 + 2.0), c.y + sy * (size.y * 0.5 + 2.0)))
			pts.append(Vector2(c.x, c.y + sy * (size.y * 0.5 + 2.0)))
			_mask.append(pts)
	for pts in _mask:
		ci.draw_colored_polygon(pts, BARREL)
	# the picture darkens toward the edge of the lens
	ci.draw_arc(c, r - 3.0, 0.0, TAU, 96, Color(0, 0, 0, 0.55), 7.0)
	ci.draw_arc(c, r - 10.0, 0.0, TAU, 96, Color(0, 0, 0, 0.22), 9.0)
	ci.draw_arc(c, r + 1.0, 0.0, TAU, 96, UiKit.RULE2, 1.0)


## How many mils between hash marks, for them to stand a readable way apart.
func _mil_step(mil: float, apart: float) -> float:
	for s: float in MIL_STEPS:
		if s * mil >= apart:
			return s
	return 100.0


## One line of the fire-control panel: a lamp, the weapon, what it's doing,
## and a bar that fills as it loads. `ready` under 0: she has none.
func _row(ci: CanvasItem, at: Vector2, label: String, state: String, ready: float, live := false) -> void:
	var col := UiKit.GOOD if ready >= 1.0 else UiKit.WARN
	var lamp := Rect2(at.x, at.y - 9.0, 8.0, 8.0)
	if ready >= 1.0:
		ci.draw_rect(lamp, col)
	else:
		ci.draw_rect(lamp, col, false, 1.0)
	UiKit.caps_at(ci, at + Vector2(16.0, 0.0), label, 12, UiKit.ACCENT if live else UiKit.TEXT)
	UiKit.mono_at(ci, at + Vector2(132.0, 0.0), state, 11, col)
	var bar := Rect2(at.x + 16.0, at.y + 5.0, 176.0, 2.0)
	ci.draw_rect(bar, UiKit.LINE)
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(ready, 0.0, 1.0), bar.size.y)), col)


## The hull from above with the turret on it: which way the gun points over
## the hull, and where the sight is asking it to go.
func _turret(ci: CanvasItem, at: Vector2, s: float, col: Color) -> void:
	var hull := Rect2(at.x - s * 0.27, at.y - s * 0.5, s * 0.54, s)
	ci.draw_rect(hull, col, false, 1.0)
	# her bow
	ci.draw_line(Vector2(hull.position.x, hull.position.y + s * 0.14), Vector2(hull.end.x, hull.position.y + s * 0.14), col, 1.0)
	var yaw := v.turret_yaw
	var gun := Vector2(-sin(yaw), -cos(yaw))
	ci.draw_arc(at, s * 0.17, 0.0, TAU, 20, UiKit.TEXT, 1.0)
	ci.draw_line(at + gun * s * 0.17, at + gun * s * 0.72, UiKit.TEXT, 2.0)
	var ask := wrapf(view.pilot.controls.aim_yaw - v.rotation.y, -PI, PI)
	var mark := at + Vector2(-sin(ask), -cos(ask)) * s * 0.84
	ci.draw_arc(mark, 2.5, 0.0, TAU, 8, UiKit.ACCENT, 1.5)


func _weapon_rows(ci: CanvasItem, at: Vector2) -> void:
	var d := v.vdef
	var y := at.y
	var coax_live := (view.pilot.controls.buttons & PilotInput.FIRE2) != 0
	var mg := String(d.get("mg", ""))
	if bool(d.get("cannon", false)):
		var load := float(t.get("cannon", 0.0))
		_row(ci, Vector2(at.x, y), round_name(), "READY" if load >= 1.0 else "LOADING", load, not coax_live)
		y += 28.0
		if mg != "":
			var up := float(t.get("mg", 0.0))
			_row(ci, Vector2(at.x, y), String(Defs.WEAPONS[mg].get("name", "MG")), "READY" if up >= 1.0 else "FIRING", up, coax_live)
			y += 28.0
	elif mg != "":
		var up := float(t.get("mg", 0.0))
		_row(ci, Vector2(at.x, y), round_name(), "READY" if up >= 1.0 else "FIRING", up, true)
		y += 28.0
	if d.has("atgm"):
		var left := int(t.get("atgm", 0))
		var up := float(t.get("atgm_ready", 0.0)) if left > 0 else 0.0
		var state := "TRACK" if locked() != null else ("EMPTY" if left <= 0 else ("READY" if up >= 1.0 else "RELOAD"))
		_row(ci, Vector2(at.x, y), "MISSILE  %d" % left, state, up)
		y += 28.0
	if int(d.get("armor", 0)) >= 1:
		UiKit.caps_at(ci, Vector2(at.x + 16.0, y), "smoke", 12, UiKit.TEXT)
		UiKit.pips(ci, Vector2(at.x + 132.0, y - 9.0), int(t.get("smoke", 0)))


# --- the gunner's sight -------------------------------------------------------------------

func draw_gunner(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	var f := sight_scale(size)
	var glass := EAST_GLASS if eastern() else WEST_GLASS
	_range(_dt)
	if eastern():
		_reticle_east(ci, c, r, f, glass)
	else:
		_reticle_west(ci, c, r, f, glass)
	_lay_mark(ci, c, r, f)
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite() and p.distance_to(c) < r - 20.0:
			UiKit.ticks(ci, Rect2(p - Vector2(16, 16), Vector2(32, 32)), UiKit.BAD, 8.0, 0.0, 1.5)
	_barrel(ci, size, c, r)
	_gunner_panel(ci, size, c, r)


## The range the laser read and the loader's lamp, in the foot of the field.
func _field_readout(ci: CanvasItem, at: Vector2, col: Color) -> void:
	var text := "%04d" % int(round(range_m)) if range_m >= 0.0 else "----"
	var w := UiKit.mono_w(text, 18)
	UiKit.mono_at(ci, Vector2(at.x - w * 0.5, at.y), text, 18, col)
	var lamp := Rect2(at.x - w * 0.5 - 22.0, at.y - 13.0, 12.0, 12.0)
	if loaded():
		ci.draw_rect(lamp, col)
	else:
		ci.draw_rect(lamp, col, false, 1.5)
	UiKit.caps_at(ci, Vector2(at.x + w * 0.5 + 10.0, at.y), round_name(), 12, col)


## The NATO pattern: an open centre with a dot, mil lines out to either side
## and below it, and stepped stadia low on the left.
func _reticle_west(ci: CanvasItem, c: Vector2, r: float, f: float, col: Color) -> void:
	var mil := f * 0.001
	var gap := 12.0
	var reach := r * 0.5
	ci.draw_circle(c, 2.5, SHADE)
	ci.draw_circle(c, 1.5, col)
	ci.draw_arc(c, 6.0, 0.0, TAU, 20, col, 1.0)
	_ln(ci, c + Vector2(gap, 0), c + Vector2(reach, 0), col)
	_ln(ci, c - Vector2(gap, 0), c - Vector2(reach, 0), col)
	_ln(ci, c + Vector2(0, gap), c + Vector2(0, reach), col)
	_ln(ci, c - Vector2(0, gap), c - Vector2(0, gap + 16.0), col)
	var step := _mil_step(mil, 16.0)
	var k := 1
	while k * step * mil < reach:
		var off := k * step * mil
		if off > gap + 4.0:
			var tall := 9.0 if k % 2 == 0 else 5.0
			_ln(ci, c + Vector2(off, -tall), c + Vector2(off, tall), col, 1.4)
			_ln(ci, c + Vector2(-off, -tall), c + Vector2(-off, tall), col, 1.4)
			_ln(ci, c + Vector2(-tall, off), c + Vector2(tall, off), col, 1.4)
			if k % 2 == 0:
				var label := "%d" % int(k * step)
				_mono_c(ci, c + Vector2(off, -14.0), label, 9, col)
				_mono_c(ci, c + Vector2(-off, -14.0), label, 9, col)
		k += 1
	_stadia(ci, c + Vector2(-r * 0.62, r * 0.5), f, r * 0.24, col, false)
	_field_readout(ci, c + Vector2(0.0, r * 0.8), LED)


## The Soviet pattern: a centre chevron with more below it for the drop of
## the shot, lead marks out to the sides, the range scale down the left with
## its pointer at the range read, and the rangefinder's curve below.
func _reticle_east(ci: CanvasItem, c: Vector2, r: float, f: float, col: Color) -> void:
	var mil := f * 0.001
	_chevron(ci, c, 11.0, col, 2.0)
	var step := _mil_step(mil, 22.0)
	# the lead marks: strokes, every other one a small chevron with its figure
	var k := 1
	while k * step * mil < r * 0.48:
		var off := k * step * mil
		_lead_mark(ci, c + Vector2(off, 0.0), k, step, col)
		_lead_mark(ci, c - Vector2(off, 0.0), k, step, col)
		k += 1
	# the chevrons below, for longer shots
	for i in range(1, 4):
		var down := float(i) * maxf(step * mil * 1.5, 30.0)
		if down > r * 0.42:
			break
		_chevron(ci, c + Vector2(0.0, down), 7.0, col, 1.5)
		_ln(ci, c + Vector2(-16.0, down + 9.0), c + Vector2(-10.0, down + 9.0), col, 1.4)
		_ln(ci, c + Vector2(10.0, down + 9.0), c + Vector2(16.0, down + 9.0), col, 1.4)
	# the range scale: hundreds of metres, read against the pointer
	var x := c.x - r * 0.7
	var top := c.y - r * 0.42
	var foot := c.y + r * 0.18
	_ln(ci, Vector2(x, top), Vector2(x, foot), col, 1.4)
	for i in 9:
		var y := lerpf(foot, top, float(i) / 8.0)
		var major := i % 2 == 0
		_ln(ci, Vector2(x, y), Vector2(x - (10.0 if major else 5.0), y), col, 1.4)
		if major:
			UiKit.mono_at(ci, Vector2(x - 24.0, y + 4.0), "%d" % (i / 2), 10, col)
	if range_m >= 0.0:
		var y := lerpf(foot, top, clampf(range_m / RANGE_MOST, 0.0, 1.0))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x + 4.0, y), Vector2(x + 14.0, y - 5.0), Vector2(x + 14.0, y + 5.0)]), col)
	_stadia(ci, c + Vector2(-r * 0.5, r * 0.56), f, r * 0.22, col, true)
	# the loaded lamp, up in the corner of the field
	var lamp := c + Vector2(-r * 0.46, -r * 0.6)
	if loaded():
		ci.draw_circle(lamp, 6.0, col)
	else:
		ci.draw_arc(lamp, 6.0, 0.0, TAU, 16, col, 1.5)
	UiKit.caps_at(ci, lamp + Vector2(12.0, 4.0), round_name(), 11, col)
	var text := "%04d" % int(round(range_m)) if range_m >= 0.0 else "----"
	_mono_c(ci, c + Vector2(0.0, r * 0.82), text, 18, col)


## One of the marks out to the side of the centre chevron: a stroke, or at
## every other one a small chevron with how many mils out it is.
func _lead_mark(ci: CanvasItem, p: Vector2, k: int, step: float, col: Color) -> void:
	if k % 2 == 0:
		_chevron(ci, p, 6.0, col, 1.5)
		_mono_c(ci, p + Vector2(0.0, 26.0), "%d" % int(k * step), 9, col)
	else:
		_ln(ci, p + Vector2(0.0, 2.0), p + Vector2(0.0, 10.0), col, 1.4)


## A chevron with its point at `apex`: the point is the aiming mark.
func _chevron(ci: CanvasItem, apex: Vector2, s: float, col: Color, w: float) -> void:
	_ln(ci, apex, apex + Vector2(-s, s * 1.5), col, w)
	_ln(ci, apex, apex + Vector2(s, s * 1.5), col, w)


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
		if h > tallest or h < 5.0:
			continue
		var p := Vector2(x + 13.0, at.y - roundf(h))
		if curve:
			if last.is_finite():
				_ln(ci, last, p, col, 1.4)
			_ln(ci, p, p + Vector2(0.0, 4.0), col, 1.4)
			last = p
		else:
			_ln(ci, Vector2(x + 3.0, p.y), Vector2(x + 23.0, p.y), col, 1.4)
		_mono_c(ci, p + Vector2(0.0, -5.0), String(STADIA_TEXT[i]), 9, col)
		x += 26.0
	if x > at.x:
		_ln(ci, at, Vector2(x, at.y), col, 1.4)


## Where the sight is asking the gun to go, while the turret is still on its
## way there (the picture is the gun's own).
func _lay_mark(ci: CanvasItem, c: Vector2, r: float, f: float) -> void:
	var ctl := view.pilot.controls
	var gun := v.pilot_aim_dir()
	var off := Vector2(-wrapf(ctl.aim_yaw - (v.rotation.y + v.turret_yaw), -PI, PI), -(ctl.aim_pitch - asin(clampf(gun.y, -1.0, 1.0)))) * f
	if off.length() < 5.0:
		return
	var p := c + off.limit_length(r * 0.9)
	_ln(ci, p + Vector2(-7, 0), p + Vector2(0, -7), UiKit.ACCENT, 1.0)
	_ln(ci, p + Vector2(0, -7), p + Vector2(7, 0), UiKit.ACCENT, 1.0)
	_ln(ci, p + Vector2(7, 0), p + Vector2(0, 7), UiKit.ACCENT, 1.0)
	_ln(ci, p + Vector2(0, 7), p + Vector2(-7, 0), UiKit.ACCENT, 1.0)


## The fire-control panel either side of the eyepiece: the field selected,
## the range, each weapon; and on the right the turret over the hull.
func _gunner_panel(ci: CanvasItem, size: Vector2, c: Vector2, r: float) -> void:
	var x := 28.0
	var y := c.y - 150.0
	UiKit.caps_at(ci, Vector2(x, y), v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x, y + 16.0), "gunner's sight", 11, UiKit.FAINT)
	_field_keys(ci, Vector2(x, y + 50.0))
	UiKit.caps_at(ci, Vector2(x, y + 104.0), "range", 10, UiKit.FAINT)
	var text := "%04d" % int(round(range_m)) if range_m >= 0.0 else "----"
	var w := UiKit.mono_at(ci, Vector2(x + 60.0, y + 106.0), text, 26, LED)
	UiKit.caps_at(ci, Vector2(x + 66.0 + w, y + 106.0), "m", 11, UiKit.FAINT)
	_weapon_rows(ci, Vector2(x, y + 146.0))
	_hull_panel(ci, Vector2(size.x - (size.x * 0.5 - r) * 0.5, c.y - 40.0))


## The field of view in use, of the three.
func _field_keys(ci: CanvasItem, at: Vector2) -> void:
	UiKit.caps_at(ci, at, "field", 10, UiKit.FAINT)
	var x := at.x + 60.0
	for i in MAGNIFICATION.size():
		x += UiKit.key(ci, Vector2(x, at.y - 12.0), String(MAGNIFICATION[i]), i == view.zoom_i) + 6.0


## The turret over the hull, both their bearings, her speed and her state.
func _hull_panel(ci: CanvasItem, at: Vector2) -> void:
	_turret(ci, at, 96.0, UiKit.DIM)
	var y := at.y + 96.0
	UiKit.caps_at(ci, Vector2(at.x - 70.0, y), "hull", 10, UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(at.x - 36.0, y), "%03d" % (int(round(heading())) % 360), 13, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x + 10.0, y), "gun", 10, UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(at.x + 42.0, y), "%03d" % (int(round(fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0))) % 360), 13, UiKit.TEXT)
	var w := UiKit.mono_at(ci, Vector2(at.x - 70.0, y + 30.0), "%3d" % int(round(kmh())), 20, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x - 64.0 + w, y + 30.0), "km/h  rev" if reversing() else "km/h", 10, UiKit.FAINT)
	var hp := hull_hp()
	UiKit.steps(ci, Vector2(at.x - 70.0, y + 44.0), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 9.0, 8.0)


# --- the driver's panel -------------------------------------------------------------------

func draw_driver(ci: CanvasItem, size: Vector2) -> void:
	_engine(_dt)
	# the housing over his vision block, with the compass let into it
	ci.draw_rect(Rect2(0.0, 0.0, size.x, TOP_BAND), BARREL)
	UiKit.rule(ci, Vector2(0.0, TOP_BAND), Vector2(size.x, TOP_BAND), UiKit.RULE2)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 30.0), 360.0)
	var w := minf(size.x - 40.0, 760.0)
	var r := Rect2((size.x - w) * 0.5, size.y - 226.0, w, 176.0)
	ci.draw_rect(r, UiKit.PANEL)
	UiKit.ticks(ci, r, UiKit.RULE2, 9.0, 0.0)
	var most := ceilf(float(v.vdef.get("speed", 8.0)) * 3.6 * 1.25 / 10.0) * 10.0
	_dial(ci, Vector2(r.position.x + 100.0, r.position.y + 92.0), 70.0, kmh(), most, 5.0, 2, "%d" % int(round(kmh())), "km/h", -1.0)
	_dial(ci, Vector2(r.end.x - 100.0, r.position.y + 92.0), 70.0, rpm / 100.0, 30.0, 2.0, 5, "%d" % (int(round(rpm / 50.0)) * 50), "rpm", REDLINE / 100.0)
	var mid := r.position.x + w * 0.5
	_caps_c(ci, Vector2(mid, r.position.y + 26.0), v.display_name(), 13, UiKit.TEXT)
	_caps_c(ci, Vector2(mid - 62.0, r.position.y + 54.0), "gear", 10, UiKit.FAINT)
	_mono_c(ci, Vector2(mid - 62.0, r.position.y + 96.0), gear, 38, UiKit.ACCENT if gear == "R" else UiKit.TEXT)
	_caps_c(ci, Vector2(mid + 62.0, r.position.y + 54.0), "heading", 10, UiKit.FAINT)
	_mono_c(ci, Vector2(mid + 62.0, r.position.y + 92.0), "%03d" % (int(round(heading())) % 360), 28, UiKit.TEXT)
	# the warning lamps: what's left of her decides which are lit
	var hp := hull_hp()
	var blink := (Time.get_ticks_msec() / 300) % 2 == 0
	var x := mid - 181.0
	var y := r.end.y - 40.0
	x += _lamp(ci, Vector2(x, y), "hull", hp < 0.75, UiKit.WARN)
	x += _lamp(ci, Vector2(x, y), "engine", hp < 0.5, UiKit.WARN)
	x += _lamp(ci, Vector2(x, y), "fire", hp < 0.25 and blink, UiKit.BAD)
	x += _lamp(ci, Vector2(x, y), "brake", (view.pilot.controls.buttons & PilotInput.BRAKE) != 0, UiKit.ACCENT)
	_lamp(ci, Vector2(x, y), "reverse", reversing(), UiKit.TEXT)


## A round gauge: a needle over three quarters of a circle, figures under it.
## `label_every`: a figure at every so-many ticks. `red_from`: where the red
## band starts (under 0: none).
func _dial(ci: CanvasItem, c: Vector2, r: float, value: float, most: float, step: float, label_every: int, figure: String, unit: String, red_from: float) -> void:
	var a0 := PI * 0.75
	var sweep := PI * 1.5
	ci.draw_arc(c, r, a0, a0 + sweep, 48, UiKit.RULE2, 1.0)
	if red_from >= 0.0:
		ci.draw_arc(c, r - 3.0, a0 + sweep * red_from / most, a0 + sweep, 12, UiKit.BAD, 3.0)
	var n := int(round(most / step))
	for i in n + 1:
		var a := a0 + sweep * float(i) / float(n)
		var dir := Vector2(cos(a), sin(a))
		var major := i % label_every == 0
		ci.draw_line(c + dir * r, c + dir * (r - (9.0 if major else 5.0)), UiKit.DIM, 1.0)
		if major:
			_mono_c(ci, c + dir * (r - 20.0) + Vector2(0.0, 4.0), "%d" % int(round(i * step)), 9, UiKit.FAINT)
	var a := a0 + sweep * clampf(value / most, 0.0, 1.0)
	var needle := Vector2(cos(a), sin(a))
	ci.draw_line(c - needle * 8.0, c + needle * (r - 12.0), UiKit.ACCENT, 2.0)
	ci.draw_circle(c, 4.0, UiKit.TEXT)
	_mono_c(ci, c + Vector2(0.0, r * 0.62), figure, 18, UiKit.TEXT)
	_caps_c(ci, c + Vector2(0.0, r * 0.62 + 14.0), unit, 9, UiKit.FAINT)


## A warning lamp: lit, its colour fills it. Returns how far to the next.
func _lamp(ci: CanvasItem, at: Vector2, label: String, lit: bool, col: Color) -> float:
	var r := Rect2(at, Vector2(68.0, 22.0))
	if lit:
		ci.draw_rect(r, col)
		_caps_c(ci, Vector2(r.position.x + r.size.x * 0.5, r.end.y - 6.0), label, 11, UiKit.ON_ACCENT)
	else:
		ci.draw_rect(r, UiKit.RULE2, false, 1.0)
		UiKit.caps_at(ci, Vector2(r.position.x + (r.size.x - UiKit.caps_w(label, 11)) * 0.5, r.end.y - 6.0), label, 11, UiKit.FAINT, false)
	return r.size.x + 6.0


# --- head out, and from outside -----------------------------------------------------------

func draw_overlay(ci: CanvasItem, size: Vector2) -> void:
	draw_marks(ci, size)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	draw_status(ci, Vector2(28.0, size.y - 118.0))
	draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
	_turret(ci, Vector2(size.x * 0.5, size.y - 84.0), 48.0, UiKit.DIM)


## The sight's mark in the middle, the gun's where the gun has got to, and a
## box on what a missile is tracking.
func draw_marks(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	for d: Vector2 in ARMS:
		ci.draw_line(c + d * 4.0, c + d * 14.0, SHADE, 3.0)
		ci.draw_line(c + d * 5.0, c + d * 13.0, UiKit.TEXT, 1.5)
	var g := gun_on_glass()
	if g.is_finite():
		ci.draw_arc(g, 9.0, 0.0, TAU, 24, UiKit.ACCENT, 1.0)
		ci.draw_circle(g, 1.5, UiKit.ACCENT)
		if g.distance_to(c) > 24.0:
			var along := (g - c).normalized()
			ci.draw_line(c + along * 14.0, g - along * 9.0, UiKit.fa(UiKit.ACCENT, 0.4), 1.0)
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(16, 16), Vector2(32, 32)), UiKit.BAD, 8.0, 0.0)
