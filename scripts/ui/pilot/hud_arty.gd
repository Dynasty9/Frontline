extends PilotHud
## What the layer of a self-propelled gun or rocket launcher works from.
##
## A gun like this isn't pointed at what it hits: it is laid, on a bearing
## and an elevation, and the round comes down wherever that puts it. So the
## glass carries a gun-laying panel: the bearing the piece is laid on and the
## one ordered, in mils; the elevation on the quadrant; the range that gives,
## the round's time of flight and the charge it takes; whether the piece is
## ready, laying, firing or loading; and a plan of the ground with the gun at
## the middle, its shortest and longest reach as rings, and the fall of shot.
## Through the sight he has a panoramic telescope: a cross graduated in mils
## that holds true at every magnification. A rocket launcher shows its tubes.
##
## Western pieces divide the circle into 6400 mils; the eastern ones into
## 6000, written 00-00. The game sets range by how high the sight is laid
## (`Vehicle.pilot_fall_of_shot`), so the quadrant reads that as a low-angle
## elevation, and the charge is the band of the range it falls in.

const GLASS := Color(0.95, 0.93, 0.8)  # a telescope's etched lines
const GLASS_DIM := Color(0.95, 0.93, 0.8, 0.5)
const SCOPE_BLACK := Color(0.0, 0.0, 0.0, 0.96)
const PLAN_INK := Color(0.03, 0.04, 0.035, 0.82)
const DEAD := Color(1.0, 0.5, 0.4, 0.1)  # ground too close to hit
const PITCH_LO := -0.16  # the sight's travel that sets range (Vehicle.pilot_fall_of_shot)
const PITCH_HI := 0.31
const QE_LO := 0.09  # the quadrant elevation shown at shortest and longest range (rad)
const QE_HI := 0.77
const TICK_STEPS := [1, 2, 5, 10, 20, 50, 100]

var _clock := 0.0
var _was_ready := false
var _fired_at := -1000.0


func _process(dt: float) -> void:
	super(dt)
	if v == null or not is_instance_valid(v) or view == null:
		return
	_clock += dt
	# (the host says only "ready" or how far through the reload she is, so
	# the salvo is followed from the moment the piece stops being ready)
	var ready := _ready_now()
	if _was_ready and not ready:
		_fired_at = _clock
	_was_ready = ready


# --- what the piece reads -----------------------------------------------------------------

## Whether she'll take a mission now. (A piece with nothing to shoot at looks
## again every two seconds, and reports those two seconds as the tail of a
## reload: that's a loaded gun waiting, so it reads ready.)
func _ready_now() -> bool:
	return float(tele().arty) >= 1.0 - 2.2 / maxf(float(v.vdef.art.get("cd", 18.0)), 2.3)


func rockets() -> bool:
	return String(v.vdef.art.get("shell", "arty")) == "grad"


## Mils to the circle: 6400 in the west, 6000 in the east.
func circle() -> int:
	return 6000 if String(v.vdef.get("faction", "")) in ["CSAT", "FIA", "Syndikat"] else 6400


func mils(rad: float) -> float:
	return rad / TAU * circle()


## A bearing in mils as the piece's own scales write it.
func mil_text(m: float) -> String:
	var n := posmod(int(round(m)), circle())
	return "%02d-%02d" % [floori(n / 100.0), n % 100] if circle() == 6000 else "%04d" % n


## The bearing the piece is laid on (rad, 0 north, clockwise).
func laid() -> float:
	return fposmod(-(v.rotation.y + v.turret_yaw), TAU)


## And the one the sight asks for.
func ordered() -> float:
	return fposmod(-view.pilot.controls.aim_yaw, TAU)


## How far along its range the sight is laid (0 shortest, 1 longest).
func reach_frac() -> float:
	return clampf(inverse_lerp(PITCH_LO, PITCH_HI, v.pilot_pitch), 0.0, 1.0)


func elevation() -> float:
	return lerpf(QE_LO, QE_HI, reach_frac())


func fall() -> Vector3:
	return v.pilot_fall_of_shot()


func fall_range() -> float:
	return Defs.flat(fall() - v.position).length()


## Seconds from the shot to the burst (as `Vehicle._fire_shell` flies it).
func time_of_flight() -> float:
	return 2.6 + maxf(0.0, fall_range() - float(v.vdef.art.get("muzzle", 4.0))) / 45.0


func charge() -> int:
	return 1 + mini(4, int(reach_frac() * 5.0))


func salvo() -> int:
	return int(v.vdef.art.get("salvo", 3))


## Rounds of the salvo already gone (0 before the first; all of them once
## it's over and she is loading).
func rounds_gone() -> int:
	var t := _clock - _fired_at - float(v.vdef.art.get("lay", 2.0))
	if t < 0.0:
		return 0
	return mini(salvo(), 1 + int(t / maxf(float(v.vdef.art.get("gap", 0.8)), 0.01)))


## "ready", "traversing" (the piece is still coming round to the sight),
## "laying" (a mission is in, the first round not yet away), "firing" or
## "loading".
func state() -> String:
	var a := float(tele().arty)
	if _ready_now():
		return "traversing" if absf(wrapf(ordered() - laid(), -PI, PI)) > 0.06 else "ready"
	var since := _clock - _fired_at
	var lay := float(v.vdef.art.get("lay", 2.0))
	if a <= 0.0 and since < lay + salvo() * float(v.vdef.art.get("gap", 0.8)) + 1.0:
		return "laying" if since < lay else "firing"
	return "loading"


## Rounds or rockets she has ready to go: all of them when ready, what's left
## of the salvo while it goes, and filling again as she loads.
func loaded() -> int:
	match state():
		"ready", "traversing", "laying":
			return salvo()
		"firing":
			return salvo() - rounds_gone()
	return clampi(int(float(tele().arty) * salvo()), 0, salvo() - 1)


# --- the glass ------------------------------------------------------------------------------

func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	var k := clampf(size.y / 900.0, 0.7, 2.0)
	var sight := view.view_name() == PilotView.SIGHT
	if sight:
		_pantel(ci, size, k)
		_mil_tape(ci, Vector2(size.x * 0.5, 40.0), 420.0)
	else:
		_fall_mark(ci, k)
		draw_sight(ci, size)
		draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
		draw_status(ci, Vector2(28.0, size.y - 118.0))
	_laying_panel(ci, Vector2(size.x - 28.0, size.y - 46.0), k)
	_plan(ci, Vector2(28.0 + 92.0 * k, (size.y - 46.0 - 92.0 * k) if sight else (size.y - 150.0 - 92.0 * k)), 84.0 * k, k)
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


## Where the round will come down, marked on the ground itself.
func _fall_mark(ci: CanvasItem, k: float) -> void:
	var f := fall()
	f.y = v.world.ground_y(f)
	var p := project(f)
	if not p.is_finite():
		return
	var col := UiKit.ACCENT if state() == "ready" else UiKit.DIM
	var r := 9.0 * k
	ci.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), Color(0, 0, 0, 0.5), 3.0)
	ci.draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), col, 1.5)
	ci.draw_line(p + Vector2(0, -r), p + Vector2(0, -r - 22.0 * k), col, 1.0)
	UiKit.mono_at(ci, p + Vector2(6.0 * k, -r - 12.0 * k), "%d m" % int(round(fall_range())), int(11.0 * k), col)


## The laying panel, its bottom right corner at `at`.
func _laying_panel(ci: CanvasItem, at: Vector2, k: float) -> void:
	var w := 318.0 * k
	var h := 232.0 * k
	var r := Rect2(at - Vector2(w, h), Vector2(w, h))
	ci.draw_rect(r, UiKit.PANEL_SOFT)
	UiKit.ticks(ci, r, UiKit.RULE2, 9.0 * k, 0.0)
	var x := r.position.x + 14.0 * k
	var y := r.position.y + 22.0 * k
	var lab := int(10.0 * k)
	var fig := int(22.0 * k)
	UiKit.caps_at(ci, Vector2(x, y), "rocket laying" if rockets() else "gun laying", int(12.0 * k), UiKit.TEXT)
	var unit := "mils %d" % circle()
	UiKit.caps_at(ci, Vector2(r.end.x - 14.0 * k - UiKit.caps_w(unit, lab), y), unit, lab, UiKit.FAINT)
	UiKit.rule(ci, Vector2(r.position.x, y + 8.0 * k), Vector2(r.end.x, y + 8.0 * k), UiKit.LINE)
	# bearing: where she's laid, and where the sight wants her
	y += 38.0 * k
	var on := absf(wrapf(ordered() - laid(), -PI, PI)) <= 0.06
	UiKit.caps_at(ci, Vector2(x, y), "azimuth", lab, UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(x + 76.0 * k, y), mil_text(mils(laid())), fig, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x + 172.0 * k, y - 10.0 * k), "ordered", int(9.0 * k), UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(x + 172.0 * k, y + 2.0 * k), mil_text(mils(ordered())), int(13.0 * k), UiKit.DIM if on else UiKit.WARN)
	y += 32.0 * k
	UiKit.caps_at(ci, Vector2(x, y), "elevation", lab, UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(x + 76.0 * k, y), mil_text(mils(elevation())), fig, UiKit.TEXT)
	if not rockets():
		UiKit.caps_at(ci, Vector2(x + 172.0 * k, y - 10.0 * k), "charge", int(9.0 * k), UiKit.FAINT)
		UiKit.steps(ci, Vector2(x + 172.0 * k, y - 6.0 * k), float(charge()), 5, UiKit.ACCENT, 6.0 * k, 9.0 * k)
		UiKit.mono_at(ci, Vector2(x + 220.0 * k, y + 2.0 * k), "%d" % charge(), int(13.0 * k), UiKit.TEXT)
	y += 32.0 * k
	UiKit.caps_at(ci, Vector2(x, y), "range", lab, UiKit.FAINT)
	var rw := UiKit.mono_at(ci, Vector2(x + 76.0 * k, y), "%3d" % int(round(fall_range())), fig, UiKit.ACCENT)
	UiKit.caps_at(ci, Vector2(x + 80.0 * k + rw, y), "m", lab, UiKit.FAINT)
	UiKit.caps_at(ci, Vector2(x + 172.0 * k, y - 10.0 * k), "time of flight", int(9.0 * k), UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(x + 172.0 * k, y + 2.0 * k), "%.1f s" % time_of_flight(), int(13.0 * k), UiKit.TEXT)
	UiKit.rule(ci, Vector2(r.position.x, y + 14.0 * k), Vector2(r.end.x, y + 14.0 * k), UiKit.LINE)
	# the piece: its state, and what's in the breech or the tubes
	y += 38.0 * k
	var st := state()
	var col := UiKit.GOOD if st == "ready" else (UiKit.BAD if st == "firing" else UiKit.WARN)
	UiKit.caps_at(ci, Vector2(x, y), st, int(15.0 * k), col)
	var a := clampf(float(tele().arty), 0.0, 1.0)
	if st == "loading":
		var bar := Rect2(x + 96.0 * k, y - 9.0 * k, 190.0 * k, 5.0 * k)
		ci.draw_rect(bar, UiKit.RULE2, false, 1.0)
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * a, bar.size.y)), UiKit.WARN)
		var left := "%2d s" % int(ceilf((1.0 - a) * float(v.vdef.art.get("cd", 18.0))))
		UiKit.mono_at(ci, Vector2(bar.end.x - UiKit.mono_w(left, lab), y + 8.0 * k), left, lab, UiKit.DIM)
	y += 18.0 * k
	_tubes(ci, Vector2(x, y), k)


## The launcher's tubes as they look from the front (or a gun's rounds for
## the burst): full, or fired.
func _tubes(ci: CanvasItem, at: Vector2, k: float) -> void:
	var n := salvo()
	var have := loaded()
	var lab := int(10.0 * k)
	if rockets():
		var per_row := int(ceil(n / 2.0))
		for i in n:
			var c := at + Vector2((i % per_row) * 19.0 + 8.0, floori(float(i) / per_row) * 19.0 + 8.0) * k
			# (they go from the far end of the pack first)
			if i >= n - have:
				ci.draw_circle(c, 7.0 * k, UiKit.GOOD if state() != "loading" else UiKit.WARN)
			else:
				ci.draw_arc(c, 7.0 * k, 0.0, TAU, 20, UiKit.RULE2, 1.0, true)
		var text := "tubes  %d / %d" % [have, n]
		UiKit.caps_at(ci, at + Vector2(per_row * 19.0 * k + 14.0 * k, 14.0 * k), text, lab, UiKit.TEXT)
		UiKit.caps_at(ci, at + Vector2(per_row * 19.0 * k + 14.0 * k, 30.0 * k), "ripple of %d" % n, lab, UiKit.FAINT)
	else:
		for i in n:
			var cell := Rect2(at.x + i * 15.0 * k, at.y, 10.0 * k, 26.0 * k)
			if i < have:
				ci.draw_rect(cell, UiKit.GOOD if state() != "loading" else UiKit.WARN)
			else:
				ci.draw_rect(cell, UiKit.RULE2, false, 1.0)
		UiKit.caps_at(ci, at + Vector2(n * 15.0 * k + 10.0 * k, 11.0 * k), "rounds  %d / %d" % [have, n], lab, UiKit.TEXT)
		UiKit.caps_at(ci, at + Vector2(n * 15.0 * k + 10.0 * k, 26.0 * k), "burst of %d" % n, lab, UiKit.FAINT)


## The plan: north up, the gun in the middle, her shortest and longest reach
## as rings, the way the hull faces, the line she's laid on and the fall of
## shot with the spread to expect round it.
func _plan(ci: CanvasItem, c: Vector2, r: float, k: float) -> void:
	var a: Dictionary = v.vdef.art
	var far := float(a.get("max", 230.0))
	var near := float(a.get("min", 40.0))
	var px := r / far
	ci.draw_circle(c, r + 8.0 * k, PLAN_INK)
	ci.draw_circle(c, near * px, DEAD)
	ci.draw_arc(c, r, 0.0, TAU, 64, UiKit.RULE2, 1.0, true)
	ci.draw_arc(c, near * px, 0.0, TAU, 32, UiKit.fa(UiKit.BAD, 0.6), 1.0, true)
	ci.draw_arc(c, (near + far) * 0.5 * px, 0.0, TAU, 48, UiKit.LINE, 1.0, true)
	for i in 8:
		var dir := Vector2(sin(i * TAU / 8.0), -cos(i * TAU / 8.0))
		ci.draw_line(c + dir * r, c + dir * (r - (7.0 if i % 2 == 0 else 4.0) * k), UiKit.DIM, 1.0)
	var lab := int(10.0 * k)
	UiKit.caps_at(ci, c + Vector2(-UiKit.caps_w("N", lab) * 0.5, -r - 12.0 * k), "N", lab, UiKit.DIM)
	UiKit.mono_at(ci, c + Vector2(r * 0.72, r * 0.72 + 12.0 * k), "%d m" % int(far), int(9.0 * k), UiKit.FAINT)
	# the hull, and the bearing the sight asks for
	var hull := heading() * PI / 180.0
	var hd := Vector2(sin(hull), -cos(hull))
	var side := Vector2(-hd.y, hd.x)
	ci.draw_colored_polygon(PackedVector2Array([c + hd * 9.0 * k, c - hd * 6.0 * k + side * 5.0 * k, c - hd * 6.0 * k - side * 5.0 * k]), UiKit.TEXT)
	var want := ordered()
	ci.draw_line(c, c + Vector2(sin(want), -cos(want)) * r, UiKit.fa(UiKit.TEXT, 0.25), 1.0)
	# the line of fire and where it ends
	var f := fall() - v.position
	var p := c + Vector2(f.x, f.z) * px
	var live := state() == "ready"
	var col := UiKit.ACCENT if live else UiKit.DIM
	ci.draw_line(c, p, col, 1.5)
	var spread := (float(a.get("scatter", 3.0)) + fall_range() * 0.025) * px
	ci.draw_arc(p, maxf(spread, 4.0 * k), 0.0, TAU, 20, col, 1.0, true)
	ci.draw_line(p + Vector2(-5.0, 0) * k, p + Vector2(5.0, 0) * k, col, 1.0)
	ci.draw_line(p + Vector2(0, -5.0) * k, p + Vector2(0, 5.0) * k, col, 1.0)
	if state() == "firing" and fmod(_clock, 0.5) < 0.25:
		ci.draw_arc(p, maxf(spread, 4.0 * k) + 4.0 * k, 0.0, TAU, 20, UiKit.BAD, 1.5, true)


# --- through the sight --------------------------------------------------------------------

## A panoramic telescope: the eyepiece, and a cross graduated in mils both
## ways. The graduations are true: a mil on the glass is a mil of the world
## at whichever magnification is in.
func _pantel(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	var reach := c.length() + 4.0
	ci.draw_arc(c, (r + reach) * 0.5, 0.0, TAU, 96, SCOPE_BLACK, reach - r + 2.0)
	ci.draw_arc(c, r, 0.0, TAU, 96, Color(0.2, 0.2, 0.18), 2.0, true)
	var zi := clampi(view.zoom_i, 0, PilotView.SIGHT_FOV.size() - 1)
	var fov := deg_to_rad(float(PilotView.SIGHT_FOV[zi]))
	var per_mil := (size.y * 0.5) / tan(fov * 0.5) * (TAU / circle())
	var step: int = TICK_STEPS[TICK_STEPS.size() - 1]
	for s: int in TICK_STEPS:
		if s * per_mil >= 9.0 * k:
			step = s
			break
	var gap := 10.0 * k
	var lab := int(10.0 * k)
	for axis in 2:
		var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
		var most := r * (0.86 if axis == 0 else 0.6)
		ci.draw_line(c + along * gap, c + along * most, GLASS, 1.0)
		ci.draw_line(c - along * gap, c - along * most, GLASS, 1.0)
		var n := int(most / (step * per_mil))
		for i in range(1, n + 1):
			var long := i % 5 == 0
			for sgn: float in [-1.0, 1.0]:
				var p := c + along * (sgn * i * step * per_mil)
				ci.draw_line(p - across * (7.0 if long else 3.5) * k, p + across * (7.0 if long else 3.5) * k, GLASS, 1.0)
				if long and i % 10 == 0 or (long and n < 12):
					var text := "%d" % (i * step)
					var off := Vector2(-UiKit.mono_w(text, lab) * 0.5, -11.0 * k) if axis == 0 else Vector2(11.0 * k, lab * 0.36)
					UiKit.mono_at(ci, p + off, text, lab + 1, GLASS)
	# the centre: a small open cross
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 2.0 * k, c + d * 6.0 * k, GLASS, 1.5)
	var text := "%.1fx   1 div = %d mil" % [float(PilotView.SIGHT_FOV[0]) / float(PilotView.SIGHT_FOV[zi]), step]
	UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(text, int(11.0 * k)) * 0.5, c.y + r * 0.8), text, int(11.0 * k), GLASS)


## The azimuth scale in mils: a strip centred on the bearing the piece is laid
## on, with the bearing ordered marked on it.
func _mil_tape(ci: CanvasItem, at: Vector2, width: float) -> void:
	var span := circle() / 8.0  # an eighth of the circle across the strip
	var px := width / span
	var now := mils(laid())
	UiKit.rule(ci, at + Vector2(-width * 0.5, 0), at + Vector2(width * 0.5, 0), UiKit.RULE2)
	var first := int(floor((now - span * 0.5) / 20.0)) * 20
	var m := first
	while m <= now + span * 0.5 + 20.0:
		var x := at.x + (m - now) * px
		if absf(x - at.x) <= width * 0.5:
			var major := posmod(m, 100) == 0
			ci.draw_line(Vector2(x, at.y), Vector2(x, at.y - (8.0 if major else 4.0)), UiKit.DIM, 1.0)
			if major:
				var label := "%02d" % floori(posmod(m, circle()) / 100.0)
				UiKit.mono_at(ci, Vector2(x - UiKit.mono_w(label, 10) * 0.5, at.y - 12.0), label, 10, UiKit.DIM)
		m += 20
	ci.draw_line(at + Vector2(0, 2), at + Vector2(0, 10), UiKit.TEXT, 1.0)
	var text := mil_text(now)
	UiKit.mono_at(ci, at + Vector2(-UiKit.mono_w(text, 13) * 0.5, 26.0), text, 13, UiKit.TEXT)
	var off := mils(wrapf(ordered() - laid(), -PI, PI))
	if absf(off) <= span * 0.5:
		var sx := at.x + off * px
		ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, at.y + 2), Vector2(sx - 4, at.y + 9), Vector2(sx + 4, at.y + 9)]), UiKit.ACCENT)
