extends PilotHud
## What the layer of a self-propelled gun or rocket launcher works from.
##
## A gun like this isn't pointed at what it hits: it is laid, on a bearing
## and an elevation, and the round comes down wherever that puts it. So the
## console carries the laying figures: the bearing the piece is laid on and
## the one ordered, in mils; the elevation on the quadrant; the range that
## gives, the round's time of flight and the charge it takes; whether the piece
## is ready, laying, firing or loading; and beside them, as a scope, a plan of
## the ground with the gun at the middle, its shortest and longest reach as
## rings, and the fall of shot.
## Through the sight he has a panoramic telescope: a cross graduated in mils
## that holds true at every magnification. A rocket launcher shows its tubes.
##
## Western pieces divide the circle into 6400 mils; the eastern ones into
## 6000, written 00-00. The game sets range by how high the sight is laid
## (`Vehicle.pilot_fall_of_shot`), so the quadrant reads that as a low-angle
## elevation, and the charge is the band of the range it falls in.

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
	if not is_instance_valid(v) or view == null:
		return
	_clock += dt
	# (the host says only "ready" or how far through the reload she is, so
	# the salvo is followed from the moment the piece stops being ready)
	var is_ready := _ready_now()
	if _was_ready and not is_ready:
		_fired_at = _clock
	_was_ready = is_ready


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


## Seconds from the shot to the burst (as `VehicleArtillery._fire_shell` flies it).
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
	var sight := view.view_name() == PilotView.SIGHT
	if sight:
		_pantel(ci, size)
		_mil_tape(ci, Vector2(size.x * 0.5, 34.0 * k), 420.0 * k)
	else:
		_fall_mark(ci)
		draw_sight(ci, size)
		part_heading(ci, size)
	if in_cab():
		part_corner(ci, size)
	else:
		_laying(ci, part_console(ci, size, true))
	_plan(ci, scope_at(size), scope_r(size))
	var place := String(view.view_name())
	match view.view_name():
		PilotView.SIGHT:
			place = "layer's sight"
		PilotView.SEAT:
			place = "driver's seat"
		PilotView.HATCH:
			place = "head out"
	part_ident(ci, size, place)
	part_keys(ci, size)


## Where the round will come down, marked on the ground itself.
func _fall_mark(ci: CanvasItem) -> void:
	var f := fall()
	f.y = v.world.ground_y(f)
	var p := project(f)
	if not p.is_finite():
		return
	var col := UiKit.ACCENT if state() == "ready" else UiKit.DIM
	var r := 9.0 * k
	var pts := [p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]
	for i in 4:
		ln(ci, pts[i], pts[(i + 1) & 3], col)
	ln(ci, p + Vector2(0, -r), p + Vector2(0, -r - 22.0 * k), col, 1.0)
	UiKit.mono_at(ci, p + Vector2(6.0 * k, -r - 12.0 * k), "%d m" % int(round(fall_range())), fs(11), col)


## The colour of what the piece is doing.
func state_col(st: String) -> Color:
	return UiKit.GOOD if st == "ready" else (UiKit.BAD if st == "firing" else UiKit.WARN)


## The laying figures, set out in the console's room: along the top the
## bearing she's laid on and the one ordered, the elevation and the charge it
## takes, the range that gives and the round's time of flight; under them the
## piece's state, what's in the breech or the tubes, and her road speed.
func _laying(ci: CanvasItem, room: Rect2) -> void:
	var col_w := minf(150.0 * k, (room.size.x - 16.0 * k) / 6.0)
	var x := room.position.x + 8.0 * k
	var y := room.position.y + 10.0 * k
	# bearing: where she's laid (and the mils to her circle), and where the
	# sight wants her
	var on := absf(wrapf(ordered() - laid(), -PI, PI)) <= 0.06
	part_readout(ci, Vector2(x, y), "azimuth  %d" % circle(), mil_text(mils(laid())), "mils")
	part_readout(ci, Vector2(x + col_w, y), "ordered", mil_text(mils(ordered())), "", 22.0, UiKit.DIM if on else UiKit.WARN)
	part_readout(ci, Vector2(x + col_w * 2.0, y), "elevation", mil_text(mils(elevation())), "mils")
	if not rockets():
		var cw := part_readout(ci, Vector2(x + col_w * 3.0, y), "charge", "%d" % charge())
		UiKit.steps(ci, Vector2(x + col_w * 3.0 + cw + 10.0 * k, y + 14.0 * k), float(charge()), 5, UiKit.ACCENT, 6.0 * k, 14.0 * k)
	part_readout(ci, Vector2(x + col_w * 4.0, y), "range", "%3d" % int(round(fall_range())), "m", 22.0, UiKit.ACCENT)
	part_readout(ci, Vector2(x + col_w * 5.0, y), "time of flight", "%.1f" % time_of_flight(), "s")
	UiKit.rule(ci, Vector2(room.position.x, y + 44.0 * k), Vector2(room.end.x, y + 44.0 * k), UiKit.LINE)
	# the piece: its state, and how far through the reload she is
	y += 64.0 * k
	var st := state()
	var col := state_col(st)
	var a := clampf(float(tele().arty), 0.0, 1.0)
	UiKit.caps_at(ci, Vector2(x, y), "piece", fs(10), UiKit.FAINT)
	var s := 10.0 * k
	ci.draw_rect(Rect2(x, y + 24.0 * k - s, s, s), col)
	UiKit.caps_at(ci, Vector2(x + s + 7.0 * k, y + 24.0 * k), st, fs(15), col)
	if st == "loading":
		var sw := 6.0 * k
		var bw := UiKit.steps(ci, Vector2(x, y + 36.0 * k), a * 16.0, 16, UiKit.WARN, sw, 8.0 * k)
		UiKit.mono_at(ci, Vector2(x + bw + 8.0 * k, y + 44.0 * k), "%2d s" % int(ceilf((1.0 - a) * float(v.vdef.art.get("cd", 18.0)))), fs(10), UiKit.DIM)
	# what's in the breech or the tubes
	var n := salvo()
	var have := loaded()
	var rx := x + col_w * 2.0
	part_readout(ci, Vector2(rx, y), "tubes" if rockets() else "rounds", "%d / %d" % [have, n], ("ripple of %d" if rockets() else "burst of %d") % n, 18.0)
	UiKit.steps(ci, Vector2(rx, y + 36.0 * k), float(have), n, UiKit.WARN if st == "loading" else UiKit.GOOD, 8.0 * k, 12.0 * k)
	part_readout(ci, Vector2(x + col_w * 5.0, y), "speed", "%3d" % int(round(kmh())), "km/h  rev" if reversing() else "km/h", 18.0)


## The plan: north up, the gun in the middle, her shortest and longest reach
## as rings, the way the hull faces, the line she's laid on and the fall of
## shot with the spread to expect round it.
func _plan(ci: CanvasItem, c: Vector2, r: float) -> void:
	var a: Dictionary = v.vdef.art
	var far := float(a.get("max", 230.0))
	var near := float(a.get("min", 40.0))
	var px := r / far
	part_scope(ci, c, r, 1, "rocket plan" if rockets() else "gun plan", "%d m" % int(far))
	# ground too close to hit, and the ring halfway out
	ci.draw_circle(c, near * px, UiKit.fa(UiKit.BAD, 0.1))
	ci.draw_arc(c, near * px, 0.0, TAU, 32, UiKit.fa(UiKit.BAD, 0.6), 1.0, true)
	ci.draw_arc(c, (near + far) * 0.5 * px, 0.0, TAU, 48, UiKit.fa(PHOSPHOR, 0.22), 1.0, true)
	caps_c(ci, c + Vector2(0.0, -r + 16.0 * k), "N", fs(10), UiKit.fa(PHOSPHOR, 0.7))
	# the hull, and the bearing the sight asks for
	var hull := heading() * PI / 180.0
	var hd := Vector2(sin(hull), -cos(hull))
	var side := Vector2(-hd.y, hd.x)
	ci.draw_colored_polygon(PackedVector2Array([c + hd * 9.0 * k, c - hd * 6.0 * k + side * 5.0 * k, c - hd * 6.0 * k - side * 5.0 * k]), PHOSPHOR)
	var want := ordered()
	ci.draw_line(c, c + Vector2(sin(want), -cos(want)) * r, UiKit.fa(PHOSPHOR, 0.3), 1.0)
	# the line of fire and where it ends
	var f := fall() - v.position
	var p := c + Vector2(f.x, f.z) * px
	var col := PHOSPHOR if state() == "ready" else UiKit.fa(PHOSPHOR, 0.5)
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
func _pantel(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	part_eyepiece(ci, size, c, r)
	var zi := clampi(view.zoom_i, 0, PilotView.SIGHT_FOV.size() - 1)
	var fov := deg_to_rad(float(PilotView.SIGHT_FOV[zi]))
	var per_mil := (size.y * 0.5) / tan(fov * 0.5) * (TAU / circle())
	var step := _mil_step(per_mil)
	for axis in 2:
		_mil_axis(ci, c, r, axis, step, per_mil)
	# the centre: a small open cross
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 2.0 * k, c + d * 6.0 * k, GLASS_WHITE, 1.5)
	# what a division is worth and the magnification in, up where the console
	# leaves the picture clear
	var names := []
	for f: float in PilotView.SIGHT_FOV:
		names.append("%.1fx" % (float(PilotView.SIGHT_FOV[0]) / f))
	var at := c + Vector2(r * 0.24, -r * 0.7)
	part_fields(ci, at, names)
	UiKit.mono_at(ci, at + Vector2(0.0, 20.0 * k), "1 div = %d mil" % step, fs(11), GLASS_WHITE)


## The finest graduation (in mils) still 9 px apart at this magnification.
func _mil_step(per_mil: float) -> int:
	for s: int in TICK_STEPS:
		if s * per_mil >= 9.0 * k:
			return s
	return TICK_STEPS[TICK_STEPS.size() - 1]


## One arm of the cross (axis 0: across, 1: down), graduated every `step` mils
## both ways out from the centre, every fifth long and the long ones numbered.
func _mil_axis(ci: CanvasItem, c: Vector2, r: float, axis: int, step: int, per_mil: float) -> void:
	var gap := 10.0 * k
	var lab := fs(11)
	var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
	var across := Vector2.DOWN if axis == 0 else Vector2.RIGHT
	var most := r * (0.86 if axis == 0 else 0.6)
	ci.draw_line(c + along * gap, c + along * most, GLASS_WHITE, 1.0)
	ci.draw_line(c - along * gap, c - along * most, GLASS_WHITE, 1.0)
	var n := int(most / (step * per_mil))
	for i in range(1, n + 1):
		var long := i % 5 == 0
		for sgn: float in [-1.0, 1.0]:
			var p := c + along * (sgn * i * step * per_mil)
			ci.draw_line(p - across * (7.0 if long else 3.5) * k, p + across * (7.0 if long else 3.5) * k, GLASS_WHITE, 1.0)
			if long and i % 10 == 0 or (long and n < 12):
				var text := "%d" % (i * step)
				if axis == 0:
					mono_c(ci, p + Vector2(0.0, -11.0 * k), text, lab, GLASS_WHITE)
				else:
					UiKit.mono_at(ci, p + Vector2(11.0 * k, lab * 0.36), text, lab, GLASS_WHITE)


## The azimuth scale in mils: a strip centred on the bearing the piece is laid
## on, with the bearing ordered marked on it. It stands where the heading tape
## does in the other views.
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
			ci.draw_line(Vector2(x, at.y), Vector2(x, at.y - (8.0 if major else 4.0) * k), UiKit.DIM, 1.0)
			if major:
				mono_c(ci, Vector2(x, at.y - 12.0 * k), "%02d" % floori(posmod(m, circle()) / 100.0), fs(10), UiKit.DIM)
		m += 20
	ci.draw_line(at + Vector2(0, 2.0 * k), at + Vector2(0, 10.0 * k), UiKit.TEXT, 1.0)
	mono_c(ci, at + Vector2(0.0, 26.0 * k), mil_text(now), fs(13), UiKit.TEXT)
	var off := mils(wrapf(ordered() - laid(), -PI, PI))
	if absf(off) <= span * 0.5:
		var sx := at.x + off * px
		ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, at.y + 2.0 * k), Vector2(sx - 4.0 * k, at.y + 9.0 * k), Vector2(sx + 4.0 * k, at.y + 9.0 * k)]), UiKit.ACCENT)
