extends PilotHud
## What the man at a boat's wheel or on a ship's bridge has in front of him.
##
## From the seat it's the helm console. An open boat (an RHIB, a runabout)
## has an outboard's cluster: tachometer, speed in knots, a compass, the
## trim she's running at, the helm and a sounder's figure. Anything bigger
## has a bridge: a gyro repeater (the card turns, the lubber line stays), a
## speed log, a rudder angle indicator (port red, starboard green) over a
## rate-of-turn bar, the engines (a telegraph on a displacement hull, levers
## on a fast one), shaft revolutions, an echo sounder with its trace, and a
## navigation radar.
##
## Through the sight it's the gun director's glass: a stabilised cross with
## lead marks, the mounting's bearing (true, and red or green off the bow),
## the range along the gun's line and whether the gun is ready. From the
## hatch and outside, a strip: course, speed, rudder, engines, weapons.
##
## Port and starboard: the hull's `_rudder` and `yaw_rate` are positive to
## the left, which is port, which is red and on the left of every gauge here.

# The colours the real instruments have, where they have them.
const PORT_RED := Color(0.95, 0.27, 0.22)
const STBD_GREEN := Color(0.25, 0.86, 0.42)
const PHOSPHOR := Color(0.45, 1.0, 0.55)  # a radar's trace
const SCOPE_BG := Color(0.012, 0.045, 0.03, 0.96)  # and the tube it glows on

const KNOTS := 1.943844  # knots to a metre a second
const RUDDER_MOST := 35.0  # hard over, in degrees: where a ship's stops are
const OPEN_BOAT := 9.0  # hulls shorter than this (m) are steered from an open console

# The radar's picture: echoes kept by bearing off the bow and by range, and
# painted afresh on each bearing as the trace sweeps over it, as a real
# set's are. Coarse (4 degrees by a twenty-eighth of the range) and a few
# dozen soundings of the water map a frame.
const RADAR_BEARINGS := 90
const RADAR_BINS := 28
const SWEEP_S := 2.4  # one turn of the aerial
const CONTACTS_MOST := 24
const NOTHING := 0
const LAND := 1
const COAST := 2  # the first land the beam meets: the bright edge

# The echo sounder's trace: the last dozen seconds under the keel.
const TRACE_N := 48
const TRACE_EVERY := 0.25
const TRACE_DEEP := 4.0  # the foot of the trace (m): the sea here is nowhere deep
const SHOALING := 0.8  # less water than this under her (m) and the sounder goes amber
const SHOAL := 0.3  # and less than this, red: she's about to touch

## How fast each gun's round leaves it (m/s): what the lead marks are cut for.
const MUZZLE := {"lmg": 825.0, "gmg": 240.0, "bushmaster": 1100.0, "zu23": 970.0}
const LEAD_KNOTS := [10.0, 20.0, 30.0]

var _t := 0.0
var _k := 1.0  # the glass against a 1600 x 900 one: every size here is times this
var _sweep := 0.0  # where the trace is, clockwise from the bow (radians)
var _echo := PackedByteArray()
var _painted := false  # the picture is whole (it isn't kept up while nobody's looking)
var _contacts := PackedVector3Array()  # x, z on the map and the hull's length
var _contact_n := 0
var _contact_t := 0.0
var _trace := PackedFloat32Array()
var _trace_i := 0
var _trace_t := 0.0
var _under_keel := -1.0  # water under her (m); less than nothing: no sounding


func _ready() -> void:
	super._ready()
	_echo.resize(RADAR_BEARINGS * RADAR_BINS)
	_contacts.resize(CONTACTS_MOST)
	_trace.resize(TRACE_N)
	_trace.fill(-1.0)


func _process(dt: float) -> void:
	super._process(dt)
	if v == null or not is_instance_valid(v) or view == null:
		return
	_t += dt
	_trace_t -= dt
	if _trace_t <= 0.0:
		_trace_t = TRACE_EVERY
		_under_keel = _sound()
		_trace[_trace_i] = _under_keel
		_trace_i = (_trace_i + 1) % TRACE_N
	if has_radar() and view.view_name() == PilotView.SEAT:
		_scan(dt)
	else:
		_painted = false


# --- what she is --------------------------------------------------------------------------

## Steered from an open console (an RHIB, a runabout) rather than a bridge.
func open_boat() -> bool:
	return v._hull_size().z < OPEN_BOAT


func has_radar() -> bool:
	return not open_boat()


## How far the radar looks (m): a patrol ship's further than a river boat's.
func radar_range() -> float:
	return 400.0 if v._hull_size().z >= 15.0 else 240.0


func knots() -> float:
	return absf(v.speed) * KNOTS


func top_knots() -> float:
	return float(v.vdef.speed) * KNOTS


## Her rudder as it lies, in degrees: positive to port.
func rudder_deg() -> float:
	return v._rudder * RUDDER_MOST


## The helm as the man has it (-1 hard a-starboard .. 1 hard a-port): the
## rudder follows it at its own pace.
func helm_order() -> float:
	return clampf(-view.pilot.controls.steer, -1.0, 1.0)


func engine_order() -> float:
	return clampf(view.pilot.controls.throttle, -1.0, 1.0)


## Her rate of turn in degrees a second, positive to port, and the most she
## ever makes (where the helm's pull and the hull's grip meet).
func rate_of_turn() -> float:
	return rad_to_deg(v.yaw_rate)


func rate_most() -> float:
	return rad_to_deg(sqrt(float(v._hull_k()[5]) / maxf(v._turn_radius(), 1.0)))


## Engine revolutions: an outboard screams, a ship's diesels turn slower and
## a trawler's one big engine slowest of all.
func rpm_most() -> float:
	if open_boat():
		return 6000.0
	return 900.0 if bool(v.vdef.get("displacement", false)) else 2400.0


func rpm() -> float:
	var most := rpm_most()
	var idle := most * 0.12
	return idle + (most * 0.96 - idle) * absf(v._throttle)


## The angle an open boat runs at, bow up: she climbs her own bow wave as
## she gathers way, then gets over it and planes flatter.
func trim_deg() -> float:
	var x := clampf(absf(v.speed) / maxf(float(v.vdef.speed), 0.1), 0.0, 1.0) / 0.35
	return 6.0 * x * exp(1.0 - x)


## The water under her keel where she lies (m), or less than nothing where
## there's no sounding to be had.
func _sound() -> float:
	var w: WaterMap = v.world.water
	if w == null or v.world.terrain == null or w.is_empty():
		return -1.0
	return maxf(0.0, w.depth_at(v.position) - float(v.vdef.get("draft", 0.5)))


func _has_cam() -> bool:
	return v.world.cam != null and v.world.cam.cam != null


func _mg() -> String:
	return String(v.vdef.get("mg", ""))


## The gun's bearing off the bow in degrees: green (positive) to starboard,
## red to port, the way a lookout reports it.
func gun_relative() -> float:
	return wrapf(-rad_to_deg(v.turret_yaw), -180.0, 180.0)


# --- the radar's picture ------------------------------------------------------------------

func _scan(dt: float) -> void:
	if not _painted:
		for b in RADAR_BEARINGS:
			_ping(b)
		_painted = true
	var from := int(_sweep / TAU * RADAR_BEARINGS)
	_sweep = fposmod(_sweep + dt * TAU / SWEEP_S, TAU)
	var to := int(_sweep / TAU * RADAR_BEARINGS) % RADAR_BEARINGS
	var b := from % RADAR_BEARINGS
	var n := 0
	while b != to and n < RADAR_BEARINGS:
		b = (b + 1) % RADAR_BEARINGS
		_ping(b)
		n += 1
	_contact_t -= dt
	if _contact_t <= 0.0:
		_contact_t = 0.25
		_plot()


## One bearing's echoes: the water map sounded along it from her out to the
## radar's range. Land paints; the first of it, the shore, paints brightest.
func _ping(b: int) -> void:
	var tm: TerrainMap = v.world.terrain
	if tm == null:
		return
	var yaw := v.rotation.y
	var a := (b + 0.5) / RADAR_BEARINGS * TAU
	# (her bow is -Z turned by yaw; `a` is clockwise from it, seen from above)
	var dx := -sin(yaw) * cos(a) + cos(yaw) * sin(a)
	var dz := -cos(yaw) * cos(a) - sin(yaw) * sin(a)
	var step := radar_range() / RADAR_BINS
	var edge := MapDims.HALF
	var at := Vector3.ZERO
	var was_land := false
	var o := b * RADAR_BINS
	for r in RADAR_BINS:
		var d := (r + 0.5) * step
		at.x = v.position.x + dx * d
		at.z = v.position.z + dz * d
		var land := false
		if absf(at.x) < edge and absf(at.z) < edge:
			land = tm.base[tm.idx_of(at)] < TerrainMap.WATER
		_echo[o + r] = NOTHING if not land else (LAND if was_land else COAST)
		was_land = land


## The boats and ships her side can see, within the radar's range.
func _plot() -> void:
	_contact_n = 0
	for e: Vehicle in v.world.vehicles_near(v.position, radar_range()):
		if e == v or e.gone or not e.is_boat() or not e.visible_to_team(v.team):
			continue
		_contacts[_contact_n] = Vector3(e.position.x, e.position.z, e._hull_size().z)
		_contact_n += 1
		if _contact_n >= CONTACTS_MOST:
			break


# --- on the glass -------------------------------------------------------------------------

func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	_k = clampf(minf(size.x / 1600.0, size.y / 900.0), 0.7, 2.5)
	match view.view_name():
		PilotView.SEAT:
			if open_boat():
				_draw_console(ci, size)
			else:
				_draw_bridge(ci, size)
		PilotView.SIGHT:
			_draw_director(ci, size)
		_:
			_draw_strip(ci, size)


func _fs(n: float) -> int:
	return maxi(8, roundi(n * _k))


## A point `r` from `c` on a bearing in degrees, clockwise from straight up.
func _pt(c: Vector2, r: float, deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return c + Vector2(sin(a), -cos(a)) * r


## An arc between two such bearings.
func _arc(ci: CanvasItem, c: Vector2, r: float, d0: float, d1: float, col: Color, w := 1.0) -> void:
	ci.draw_arc(c, r, deg_to_rad(d0 - 90.0), deg_to_rad(d1 - 90.0), maxi(4, int(absf(d1 - d0) / 5.0) + 2), col, w)


func _mono_c(ci: CanvasItem, p: Vector2, t: String, size: int, col: Color) -> void:
	UiKit.mono_at(ci, Vector2(p.x - UiKit.mono_w(t, size) * 0.5, p.y), t, size, col)


func _caps_c(ci: CanvasItem, p: Vector2, t: String, size: int, col: Color) -> void:
	UiKit.caps_at(ci, Vector2(p.x - UiKit.caps_w(t, size) * 0.5, p.y), t, size, col)


## An instrument's face: a dark dial in a hairline rim, its name under it.
func _face(ci: CanvasItem, c: Vector2, r: float, title: String) -> void:
	ci.draw_circle(c, r, UiKit.fa(UiKit.INK, 0.94))
	ci.draw_arc(c, r, 0.0, TAU, 48, UiKit.RULE2, 1.0)
	if title != "":
		_caps_c(ci, Vector2(c.x, c.y + r + 16.0 * _k), title, _fs(10), UiKit.FAINT)


func _needle(ci: CanvasItem, c: Vector2, r: float, deg: float, col: Color, w := 2.0) -> void:
	ci.draw_line(_pt(c, -r * 0.16, deg), _pt(c, r, deg), col, w * _k)
	ci.draw_circle(c, 3.0 * _k, col)


## A round gauge reading 0 to `most` over three quarters of its face, with a
## figure every `major`, the last of it red from `red` on, and the value in
## figures under the needle.
func _gauge(ci: CanvasItem, c: Vector2, r: float, title: String, value: float, most: float, major: float, per := 1.0, figures := "", red := -1.0) -> void:
	_face(ci, c, r, title)
	var n := roundi(most / major)
	for i in n * 2 + 1:
		var d := lerpf(-135.0, 135.0, float(i) / float(n * 2))
		var whole := i % 2 == 0
		ci.draw_line(_pt(c, r * (0.8 if whole else 0.88), d), _pt(c, r * 0.95, d), UiKit.DIM if whole else UiKit.RULE2, 1.0)
		if whole and (n <= 8 or i % 4 == 0):
			_mono_c(ci, _pt(c, r * 0.62, d) + Vector2(0, 3.5 * _k), "%d" % roundi(major * i * 0.5 / per), _fs(9), UiKit.DIM)
	if red >= 0.0:
		_arc(ci, c, r * 0.95, lerpf(-135.0, 135.0, red / most), 135.0, UiKit.BAD, 2.0 * _k)
	_needle(ci, c, r * 0.78, lerpf(-135.0, 135.0, clampf(value / most, 0.0, 1.0)), UiKit.ACCENT)
	if figures != "":
		_mono_c(ci, Vector2(c.x, c.y + r * 0.62), figures, _fs(13), UiKit.TEXT)


## A bar that fills to port (left, red) or to starboard (right, green) of
## its middle: `port` is -1 .. 1, positive to port.
func _side_bar(ci: CanvasItem, r: Rect2, port: float) -> void:
	ci.draw_rect(r, UiKit.fa(UiKit.INK, 0.9))
	ci.draw_rect(r, UiKit.RULE2, false, 1.0)
	var mid := r.position.x + r.size.x * 0.5
	var to := mid - clampf(port, -1.0, 1.0) * r.size.x * 0.5
	ci.draw_rect(Rect2(minf(mid, to), r.position.y + 1.0, absf(to - mid), r.size.y - 2.0), PORT_RED if port > 0.0 else STBD_GREEN)
	ci.draw_line(Vector2(mid, r.position.y - 2.0), Vector2(mid, r.end.y + 2.0), UiKit.TEXT, 1.0)


func _side_text(port: float, unit := "") -> String:
	if absf(port) < 0.5:
		return "MID"
	return "%s %02d%s" % ["P" if port > 0.0 else "S", roundi(absf(port)), unit]


func _side_col(port: float) -> Color:
	return UiKit.DIM if absf(port) < 0.5 else (PORT_RED if port > 0.0 else STBD_GREEN)


## Her name, where he's looking from, and the state of her hull and guns.
func _plate(ci: CanvasItem, at: Vector2, place: String) -> void:
	UiKit.caps_at(ci, at, v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(0, 16), place, 11, UiKit.FAINT)
	var t := tele()
	var hp := float(t.hp) if float(t.hp) > 0.0 else v.health_frac()
	UiKit.caps_at(ci, at + Vector2(0, 40), "hull", 10, UiKit.FAINT)
	UiKit.steps(ci, at + Vector2(36, 31), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 7.0, 10.0)
	draw_weapons(ci, at + Vector2(0, 52))


## The cross at the middle of the glass and the ring on the gun, as every
## vehicle has them (they need a camera to be laid against).
func _marks(ci: CanvasItem, size: Vector2) -> void:
	if _has_cam():
		draw_sight(ci, size)


# --- an open boat's console ---------------------------------------------------------------

func _draw_console(ci: CanvasItem, size: Vector2) -> void:
	var k := _k
	_marks(ci, size)
	var w := 660.0 * k
	var h := 176.0 * k
	var r := Rect2(size.x * 0.5 - w * 0.5, size.y - h, w, h)
	ci.draw_rect(r, UiKit.PANEL)
	UiKit.rule(ci, r.position, Vector2(r.end.x, r.position.y), UiKit.RULE2)
	UiKit.ticks(ci, r, UiKit.RULE2, UiKit.TICK_ARM, 0.0)
	var cy := r.position.y + 78.0 * k
	var x := r.position.x
	_gauge(ci, Vector2(x + 76.0 * k, cy), 54.0 * k, "rpm x 1000", rpm(), rpm_most(), 1000.0, 1000.0, "%4d" % (roundi(rpm() / 10.0) * 10), rpm_most() * 0.9)
	var top := ceilf(top_knots() / 10.0) * 10.0
	_gauge(ci, Vector2(x + 214.0 * k, cy), 64.0 * k, "knots" + ("  astern" if reversing() else ""), knots(), top, 5.0, 1.0, "%4.1f" % knots())
	_draw_repeater(ci, Vector2(x + 352.0 * k, cy), 54.0 * k, "compass")
	# the trim she's running at: a bubble up a short scale
	var tx := x + 440.0 * k
	var tr := Rect2(tx, cy - 46.0 * k, 12.0 * k, 92.0 * k)
	ci.draw_rect(tr, UiKit.fa(UiKit.INK, 0.94))
	ci.draw_rect(tr, UiKit.RULE2, false, 1.0)
	for i in 5:
		var ty := tr.end.y - tr.size.y * i / 4.0
		ci.draw_line(Vector2(tr.end.x, ty), Vector2(tr.end.x + 4.0 * k, ty), UiKit.DIM, 1.0)
	var trim := trim_deg()
	var by := tr.end.y - tr.size.y * clampf(trim / 8.0, 0.0, 1.0)
	ci.draw_rect(Rect2(tr.position.x + 1.0, by - 3.0 * k, tr.size.x - 2.0, 6.0 * k), UiKit.ACCENT)
	_caps_c(ci, Vector2(tx + 6.0 * k, cy + 70.0 * k), "trim", _fs(10), UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(tr.end.x + 8.0 * k, by + 4.0 * k), "%.0f°" % trim, _fs(10), UiKit.DIM)
	# the helm, the engine and the sounder, in a column
	var cx := x + 500.0 * k
	var cw := 136.0 * k
	UiKit.caps_at(ci, Vector2(cx, r.position.y + 30.0 * k), "helm", _fs(10), UiKit.FAINT)
	var helm := _side_text(rudder_deg())
	UiKit.mono_at(ci, Vector2(cx + cw - UiKit.mono_w(helm, _fs(11)), r.position.y + 30.0 * k), helm, _fs(11), _side_col(rudder_deg()))
	_side_bar(ci, Rect2(cx, r.position.y + 36.0 * k, cw, 7.0 * k), v._rudder)
	UiKit.caps_at(ci, Vector2(cx, r.position.y + 68.0 * k), "engine", _fs(10), UiKit.FAINT)
	var eng := _engine_text()
	UiKit.mono_at(ci, Vector2(cx + cw - UiKit.mono_w(eng, _fs(11)), r.position.y + 68.0 * k), eng, _fs(11), UiKit.WARN if v._throttle < -0.02 else UiKit.DIM)
	_bar(ci, Rect2(cx, r.position.y + 74.0 * k, cw, 7.0 * k), v._throttle)
	UiKit.caps_at(ci, Vector2(cx, r.position.y + 108.0 * k), "depth", _fs(10), UiKit.FAINT)
	_draw_depth_figure(ci, Vector2(cx, r.position.y + 132.0 * k), _fs(18))
	_plate(ci, Vector2(28.0, size.y - 118.0), "at the wheel")
	draw_keys(ci, Vector2(size.x * 0.5, r.position.y - 12.0))


func _engine_text() -> String:
	if absf(v._throttle) < 0.02:
		return "NEUTRAL"
	return "%s %3d" % ["AHD" if v._throttle > 0.0 else "AST", roundi(absf(v._throttle) * 100.0)]


## The sounder's figure: metres under the keel, amber as it shoals and red
## (and blinking) when she's about to touch.
func _draw_depth_figure(ci: CanvasItem, at: Vector2, size: int) -> void:
	if _under_keel < 0.0:
		UiKit.mono_at(ci, at, "--.-", size, UiKit.FAINT)
		return
	var col := _depth_col()
	var w := UiKit.mono_at(ci, at, "%4.1f" % minf(_under_keel, 99.9), size, col)
	UiKit.caps_at(ci, at + Vector2(w + 5.0 * _k, 0), "m", _fs(10), UiKit.FAINT)
	if _under_keel < SHOAL and fmod(_t, 0.8) < 0.5:
		UiKit.caps_at(ci, at + Vector2(w + 22.0 * _k, 0), "shoal", _fs(11), UiKit.BAD)


func _depth_col() -> Color:
	return UiKit.BAD if _under_keel < SHOAL else (UiKit.WARN if _under_keel < SHOALING else UiKit.TEXT)


# --- a bridge -----------------------------------------------------------------------------

func _draw_bridge(ci: CanvasItem, size: Vector2) -> void:
	var k := _k
	_marks(ci, size)
	var top := size.y - 214.0 * k
	ci.draw_rect(Rect2(0.0, top, size.x, size.y - top), UiKit.PANEL)
	UiKit.rule(ci, Vector2(0.0, top), Vector2(size.x, top), UiKit.RULE2)
	_plate(ci, Vector2(28.0, top + 34.0), "on the bridge")
	var scope := Vector2(size.x - 152.0 * k, size.y - 156.0 * k)
	var x0 := 250.0 * k
	var slot := (scope.x - 148.0 * k - x0) / 6.0
	var cy := size.y - 128.0 * k
	var r := minf(60.0 * k, slot * 0.42)
	_draw_repeater(ci, Vector2(x0 + slot * 0.5, cy), r, "gyro")
	var most := ceilf(top_knots() / 10.0) * 10.0
	_gauge(ci, Vector2(x0 + slot * 1.5, cy), r, "log  knots" + ("  astern" if reversing() else ""), knots(), most, 5.0 if most > 15.0 else 2.0, 1.0, "%4.1f" % knots())
	_draw_rudder(ci, Vector2(x0 + slot * 2.5, cy), r)
	if bool(v.vdef.get("displacement", false)):
		_draw_telegraph(ci, Vector2(x0 + slot * 3.5, cy), r)
	else:
		_draw_levers(ci, Vector2(x0 + slot * 3.5, cy), r)
	var rm := rpm_most()
	_gauge(ci, Vector2(x0 + slot * 4.5, cy), r, "rpm x 100", rpm(), rm, rm / 6.0, 100.0, "%4d" % (roundi(rpm() / 10.0) * 10), rm * 0.9)
	_draw_sounder(ci, Rect2(x0 + slot * 5.0 + 8.0 * k, cy - r, slot - 16.0 * k, r * 2.0))
	_draw_radar(ci, scope, 124.0 * k)
	draw_keys(ci, Vector2(size.x * 0.5, top - 12.0))


## The gyro repeater: the card turns under a fixed lubber line, so the
## figure at the top is the way her bow points. The mark on its rim is the
## bearing the sight is laid on.
func _draw_repeater(ci: CanvasItem, c: Vector2, r: float, title: String) -> void:
	_face(ci, c, r, title)
	var hdg := heading()
	for i in 36:
		var deg := i * 10
		var d := deg - hdg
		var major := i % 3 == 0
		ci.draw_line(_pt(c, r * (0.8 if major else 0.87), d), _pt(c, r * 0.95, d), UiKit.DIM if major else UiKit.RULE2, 1.0)
		if major:
			var cardinal := i % 9 == 0
			var label: String = "NESW"[i / 9] if cardinal else "%02d" % (deg / 10)
			_mono_c(ci, _pt(c, r * 0.62, d) + Vector2(0, 3.5 * _k), label, _fs(11 if cardinal else 9), UiKit.TEXT if cardinal else UiKit.DIM)
	if PilotView.armed(v):
		var s := sight_bearing() - hdg
		ci.draw_line(_pt(c, r * 0.9, s), _pt(c, r * 1.0, s), UiKit.ACCENT, 2.0 * _k)
	# the lubber line: her bow
	var tip := _pt(c, r * 0.8, 0.0)
	ci.draw_colored_polygon(PackedVector2Array([tip, _pt(c, r * 1.02, -5.0), _pt(c, r * 1.02, 5.0)]), UiKit.ACCENT)
	var text := "%03d" % (roundi(hdg) % 360)
	_mono_c(ci, c + Vector2(0, 5.0 * _k), text, _fs(15), UiKit.TEXT)


## The rudder angle indicator: the pointer hangs from the top of the face
## and swings to the side the rudder is over, red to port and green to
## starboard, with the helm he has on marked outside the scale; under it,
## how fast she's turning.
func _draw_rudder(ci: CanvasItem, c: Vector2, r: float) -> void:
	_face(ci, c, r, "")
	var pivot := c + Vector2(0, -r * 0.62)
	var arm := r * 1.38
	var gain := 1.25  # the scale is spread a little wider than the angles on it
	var most := RUDDER_MOST * gain
	# (straight down from the pivot is bearing 180; port is to the left of it)
	_arc(ci, pivot, arm, 180.0, 180.0 + most, PORT_RED, 3.0 * _k)
	_arc(ci, pivot, arm, 180.0 - most, 180.0, STBD_GREEN, 3.0 * _k)
	for i in range(-3, 4):
		var d := 180.0 + i * 10.0 * gain
		ci.draw_line(_pt(pivot, arm - 7.0 * _k, d), _pt(pivot, arm, d), UiKit.TEXT, 1.0)
		if i != 0:
			_mono_c(ci, _pt(pivot, arm - 15.0 * _k, d) + Vector2(0, 3.0 * _k), "%d" % (absi(i) * 10), _fs(8), UiKit.DIM)
	var ordered := 180.0 + helm_order() * most
	ci.draw_colored_polygon(PackedVector2Array([_pt(pivot, arm + 2.0 * _k, ordered), _pt(pivot, arm + 9.0 * _k, ordered - 3.5), _pt(pivot, arm + 9.0 * _k, ordered + 3.5)]), UiKit.ACCENT)
	var lies := 180.0 + rudder_deg() * gain
	ci.draw_line(pivot, _pt(pivot, arm - 9.0 * _k, lies), UiKit.TEXT, 2.0 * _k)
	ci.draw_circle(pivot, 3.5 * _k, UiKit.TEXT)
	UiKit.caps_at(ci, c + Vector2(-r * 0.78, -r * 0.2), "port", _fs(8), PORT_RED)
	UiKit.caps_at(ci, c + Vector2(r * 0.78 - UiKit.caps_w("stbd", _fs(8)), -r * 0.2), "stbd", _fs(8), STBD_GREEN)
	_mono_c(ci, c + Vector2(0, r * 0.14), _side_text(rudder_deg()), _fs(12), _side_col(rudder_deg()))
	# the rate of turn
	var y := c.y + r + 6.0 * _k
	var rot := rate_of_turn()
	_side_bar(ci, Rect2(c.x - r, y, r * 2.0, 6.0 * _k), rot / rate_most())
	UiKit.caps_at(ci, Vector2(c.x - r, y + 22.0 * _k), "rudder", _fs(10), UiKit.FAINT)
	var text := "%4.1f°/s" % absf(rot)
	UiKit.mono_at(ci, Vector2(c.x + r - UiKit.mono_w(text, _fs(10)), y + 22.0 * _k), text, _fs(10), _side_col(rot * 2.0))


const ORDERS := ["FULL", "HALF", "SLOW", "STOP", "SLOW", "HALF", "FULL"]

## The engine order telegraph of a ship with one big engine: the handle is
## the order rung down, the pointer what the engine room has answered.
func _draw_telegraph(ci: CanvasItem, c: Vector2, r: float) -> void:
	_face(ci, c, r, "engine telegraph")
	var order := engine_order()
	var rung := roundi(order * 3.0)
	for i in 7:
		var mid := (i - 3) * 38.0
		var on := i - 3 == rung
		var col := UiKit.ACCENT if on else (UiKit.RULE2 if i != 3 else UiKit.DIM)
		_arc(ci, c, r * 0.9, mid - 17.0, mid + 17.0, col, (4.0 if on else 2.0) * _k)
		_mono_c(ci, _pt(c, r * 0.68, mid) + Vector2(0, 3.0 * _k), ORDERS[i], _fs(7), UiKit.TEXT if on else UiKit.DIM)
	UiKit.caps_at(ci, c + Vector2(-r * 0.7, r * 0.62), "astern", _fs(8), UiKit.WARN if v._throttle < -0.02 else UiKit.FAINT)
	UiKit.caps_at(ci, c + Vector2(r * 0.7 - UiKit.caps_w("ahead", _fs(8)), r * 0.62), "ahead", _fs(8), UiKit.TEXT if v._throttle > 0.02 else UiKit.FAINT)
	# answered, then the handle over it
	_needle(ci, c, r * 0.5, v._throttle * 114.0, UiKit.TEXT, 1.5)
	var d := order * 114.0
	ci.draw_line(_pt(c, r * 0.84, d), _pt(c, r * 1.06, d), UiKit.ACCENT, 3.0 * _k)
	ci.draw_circle(_pt(c, r * 1.06, d), 4.5 * _k, UiKit.ACCENT)


## The levers of a boat on jets or twin screws: forward of the gate is
## ahead, back is astern. The knobs are where the engines have got to, the
## ticks beside the slots where his hand has them.
func _draw_levers(ci: CanvasItem, c: Vector2, r: float) -> void:
	var half := r * 0.86
	var ordered := c.y - engine_order() * half
	var lies := c.y - v._throttle * half
	for side: float in [-1.0, 1.0]:
		var x := c.x + side * 15.0 * _k
		ci.draw_rect(Rect2(x - 3.0 * _k, c.y - half, 6.0 * _k, half * 2.0), UiKit.fa(UiKit.INK, 0.94))
		ci.draw_rect(Rect2(x - 3.0 * _k, c.y - half, 6.0 * _k, half * 2.0), UiKit.RULE2, false, 1.0)
		ci.draw_line(Vector2(x + side * 6.0 * _k, ordered), Vector2(x + side * 14.0 * _k, ordered), UiKit.ACCENT, 2.0 * _k)
		ci.draw_line(Vector2(x, c.y), Vector2(x, lies), UiKit.WARN if v._throttle < 0.0 else UiKit.ACCENT, 4.0 * _k)
		ci.draw_rect(Rect2(x - 9.0 * _k, lies - 4.0 * _k, 18.0 * _k, 8.0 * _k), UiKit.TEXT)
	ci.draw_line(Vector2(c.x - 30.0 * _k, c.y), Vector2(c.x + 30.0 * _k, c.y), UiKit.DIM, 1.0)
	var lx := c.x + 36.0 * _k
	UiKit.caps_at(ci, Vector2(lx, c.y - half + 8.0 * _k), "ahead", _fs(8), UiKit.TEXT if v._throttle > 0.02 else UiKit.FAINT)
	UiKit.caps_at(ci, Vector2(lx, c.y + 3.0 * _k), "n", _fs(8), UiKit.FAINT)
	UiKit.caps_at(ci, Vector2(lx, c.y + half), "astern", _fs(8), UiKit.WARN if v._throttle < -0.02 else UiKit.FAINT)
	var pct := "%3d%%" % roundi(absf(v._throttle) * 100.0)
	UiKit.mono_at(ci, Vector2(c.x - 34.0 * _k - UiKit.mono_w(pct, _fs(11)), c.y + 4.0 * _k), pct, _fs(11), UiKit.TEXT)
	_caps_c(ci, Vector2(c.x, c.y + r + 16.0 * _k), "engines", _fs(10), UiKit.FAINT)


## The echo sounder: the water under her keel in figures, and its trace over
## the last few seconds, the bed rising towards the top as it shoals.
func _draw_sounder(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, UiKit.fa(UiKit.INK, 0.94))
	UiKit.ticks(ci, r, UiKit.RULE2, 6.0, 0.0)
	_draw_depth_figure(ci, r.position + Vector2(8.0 * _k, 26.0 * _k), _fs(20))
	var plot := Rect2(r.position.x + 8.0 * _k, r.position.y + 38.0 * _k, r.size.x - 16.0 * _k, r.size.y - 46.0 * _k)
	UiKit.rule(ci, plot.position, Vector2(plot.end.x, plot.position.y), UiKit.RULE2)  # her keel
	var col := UiKit.fa(_depth_col(), 0.9)
	var last := Vector2.INF
	for i in TRACE_N:
		var d := _trace[(_trace_i + i) % TRACE_N]
		if d < 0.0:
			last = Vector2.INF
			continue
		var p := Vector2(plot.position.x + plot.size.x * i / float(TRACE_N - 1), plot.position.y + plot.size.y * clampf(d / TRACE_DEEP, 0.0, 1.0))
		if last.is_finite():
			ci.draw_line(last, p, col, 1.5)
		last = p
	_caps_c(ci, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 16.0 * _k), "under keel", _fs(10), UiKit.FAINT)


## The navigation radar, head up: her own bow is the line to the top. Range
## rings, the shore as the trace last painted it, other vessels as short
## bright arcs, and the bearing line laid where the sight looks.
func _draw_radar(ci: CanvasItem, c: Vector2, r: float) -> void:
	var k := _k
	ci.draw_circle(c, r + 5.0 * k, UiKit.fa(UiKit.INK, 0.96))
	ci.draw_circle(c, r, SCOPE_BG)
	# the shore, ring by ring: runs of like echoes drawn as one arc
	var ring := r / RADAR_BINS
	var per := 360.0 / RADAR_BEARINGS
	var land := UiKit.fa(PHOSPHOR, 0.2)
	var coast := UiKit.fa(PHOSPHOR, 0.78)
	for bin in RADAR_BINS:
		var rad := (bin + 0.5) * ring
		var run := NOTHING
		var from := 0
		for b in RADAR_BEARINGS + 1:
			var e: int = _echo[b * RADAR_BINS + bin] if b < RADAR_BEARINGS else -1
			if e == run:
				continue
			if run != NOTHING:
				_arc(ci, c, rad, from * per, b * per, coast if run == COAST else land, ring + 0.6)
			run = e
			from = b
	# the rings and the bearing scale round the rim
	var dim := UiKit.fa(PHOSPHOR, 0.28)
	for i in range(1, 5):
		ci.draw_arc(c, r * i / 4.0, 0.0, TAU, 48, dim if i < 4 else UiKit.fa(PHOSPHOR, 0.6), 1.0)
	for i in 36:
		var d := i * 10.0
		ci.draw_line(_pt(c, r, d), _pt(c, r + (5.0 if i % 3 == 0 else 3.0) * k, d), UiKit.DIM, 1.0)
	# the afterglow behind the trace, and the trace
	var sweep := rad_to_deg(_sweep)
	for i in 4:
		_arc(ci, c, r * 0.5, sweep - (i + 1) * 9.0, sweep - i * 9.0, UiKit.fa(PHOSPHOR, 0.13 - i * 0.03), r)
	ci.draw_line(c, _pt(c, r, sweep), UiKit.fa(PHOSPHOR, 0.85), 1.5)
	# other vessels, brightest just after the trace has passed over them
	var yaw := v.rotation.y
	var px := r / radar_range()
	for i in _contact_n:
		var dx := _contacts[i].x - v.position.x
		var dz := _contacts[i].y - v.position.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist > radar_range() or dist < 1.0:
			continue
		var ahead := -dx * sin(yaw) - dz * cos(yaw)
		var stbd := dx * cos(yaw) - dz * sin(yaw)
		var brg := rad_to_deg(atan2(stbd, ahead))
		var age := fposmod(sweep - brg, 360.0) / 360.0
		var half := maxf(2.5, rad_to_deg(_contacts[i].z * 0.5 / dist) + 1.5)
		_arc(ci, c, dist * px, brg - half, brg + half, UiKit.fa(PHOSPHOR.lightened(0.4), 1.0 - age * 0.55), 3.5 * k)
	# her head, herself, and the bearing line
	ci.draw_line(c, _pt(c, r, 0.0), UiKit.fa(UiKit.TEXT, 0.7), 1.0)
	ci.draw_circle(c, 2.0 * k, UiKit.TEXT)
	var ebl := wrapf(sight_bearing() - heading(), -180.0, 180.0)
	for i in 12:
		ci.draw_line(_pt(c, r * (i + 0.15) / 12.0, ebl), _pt(c, r * (i + 0.7) / 12.0, ebl), UiKit.ACCENT, 1.0)
	# what the set is doing, in its corners
	var fs := _fs(10)
	# (beside the tube's shoulders, clear of the picture)
	var left := c.x - r * 0.74
	var right := c.x + r * 0.74
	var name := "radar  hu"
	UiKit.caps_at(ci, Vector2(left - UiKit.caps_w(name, fs), c.y - r + 4.0 * k), name, fs, UiKit.fa(PHOSPHOR, 0.9))
	var rng := "RNG %d M" % roundi(radar_range())
	UiKit.mono_at(ci, Vector2(left - UiKit.mono_w(rng, fs), c.y - r + 17.0 * k), rng, fs, UiKit.DIM)
	var rr := "RR %d" % roundi(radar_range() / 4.0)
	UiKit.mono_at(ci, Vector2(left - UiKit.mono_w(rr, fs), c.y - r + 30.0 * k), rr, fs, UiKit.DIM)
	UiKit.mono_at(ci, Vector2(right, c.y - r + 4.0 * k), "HDG %03d" % (roundi(heading()) % 360), fs, UiKit.DIM)
	UiKit.mono_at(ci, Vector2(right, c.y - r + 17.0 * k), "TGT %d" % _contact_n, fs, UiKit.DIM if _contact_n == 0 else UiKit.TEXT)
	var eb := "EBL %s%03d" % ["G" if ebl > -0.5 else "R", roundi(absf(ebl))]
	UiKit.mono_at(ci, Vector2(c.x + r + 4.0 * k - UiKit.mono_w(eb, fs), c.y + r + 2.0 * k), eb, fs, UiKit.ACCENT)


# --- the gun director's sight -------------------------------------------------------------

func _draw_director(ci: CanvasItem, size: Vector2) -> void:
	var k := _k
	var c := size * 0.5
	var col := UiKit.TEXT
	var shade := Color(0, 0, 0, 0.5)
	var mg := _mg()
	var w: Dictionary = Defs.WEAPONS.get(mg, {})
	var arm := 300.0 * k
	var gap := 26.0 * k
	# the cross: open at the middle, a dot on the gun's line
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		ci.draw_line(c + d * gap, c + d * arm, shade, 3.0)
		ci.draw_line(c + d * gap, c + d * arm, col, 1.5)
	ci.draw_line(c + Vector2(0, gap), c + Vector2(0, 230.0 * k), shade, 3.0)
	ci.draw_line(c + Vector2(0, gap), c + Vector2(0, 230.0 * k), col, 1.5)
	ci.draw_line(c + Vector2(0, -gap), c + Vector2(0, -70.0 * k), shade, 3.0)
	ci.draw_line(c + Vector2(0, -gap), c + Vector2(0, -70.0 * k), col, 1.5)
	ci.draw_circle(c, 1.6 * k, UiKit.ACCENT)
	ci.draw_arc(c, 9.0 * k, 0.0, TAU, 24, col, 1.0)
	for i in range(1, 6):
		var y := c.y + gap + i * 36.0 * k
		ci.draw_line(Vector2(c.x - (8.0 if i % 2 == 0 else 4.0) * k, y), Vector2(c.x + (8.0 if i % 2 == 0 else 4.0) * k, y), col, 1.0)
	# lead marks: how far ahead of a vessel crossing at so many knots to lay
	# (the angle is her speed over the round's, whatever the range)
	var fov := float(PilotView.SIGHT_FOV[view.zoom_i])
	var per_rad := size.y * 0.5 / tan(deg_to_rad(fov) * 0.5)
	var muzzle := float(MUZZLE.get(mg, 900.0))
	var marked := false
	for kn: float in LEAD_KNOTS:
		var off := (kn / KNOTS) / muzzle * per_rad
		if off < gap + 6.0 * k or off > arm:
			continue
		marked = true
		for side: float in [-1.0, 1.0]:
			var x := c.x + side * off
			ci.draw_line(Vector2(x, c.y - 9.0 * k), Vector2(x, c.y + 9.0 * k), shade, 3.0)
			ci.draw_line(Vector2(x, c.y - 9.0 * k), Vector2(x, c.y + 9.0 * k), col, 1.5)
			_mono_c(ci, Vector2(x, c.y + 22.0 * k), "%d" % roundi(kn), _fs(9), UiKit.DIM)
	if marked:
		UiKit.caps_at(ci, c + Vector2(arm - UiKit.caps_w("lead  kn", _fs(9)), -14.0 * k), "lead  kn", _fs(9), UiKit.FAINT)
	UiKit.ticks(ci, Rect2(c - Vector2(arm, 230.0 * k), Vector2(arm, 230.0 * k) * 2.0), UiKit.fa(UiKit.TEXT, 0.7), 14.0 * k, 0.0)
	# where the sight is laid, while the mounting is still training onto it
	var on := true
	if _has_cam():
		var want := project(view.drawn().origin + (v.turret_pos() - v.position) + view.aim_dir() * 400.0)
		if want.is_finite() and want.distance_to(c) > 7.0 * k:
			on = false
			var q := 7.0 * k
			ci.draw_polyline(PackedVector2Array([want + Vector2(0, -q), want + Vector2(q, 0), want + Vector2(0, q), want + Vector2(-q, 0), want + Vector2(0, -q)]), UiKit.ACCENT, 1.0)
		elif not want.is_finite():
			on = false
		var lock: Entity = v.world.entities.get(int(tele().lock))
		if lock != null and not lock.gone:
			var p := project(lock.center_point())
			if p.is_finite():
				UiKit.ticks(ci, Rect2(p - Vector2(16, 16), Vector2(32, 32)), UiKit.BAD, 8.0, 0.0)
	draw_heading_tape(ci, Vector2(c.x, 34.0), 360.0)
	# the mounting: bearing, off the bow, elevation
	var lx := c.x - arm
	var ly := c.y + 150.0 * k
	var true_brg := fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0)
	var rel := gun_relative()
	_readout(ci, Vector2(lx + 12.0 * k, ly), "brg", "%03d" % (roundi(true_brg) % 360), UiKit.TEXT)
	_readout(ci, Vector2(lx + 12.0 * k, ly + 22.0 * k), "rel", "%s %03d" % ["G" if rel > -0.5 else "R", roundi(absf(rel))], STBD_GREEN if rel > -0.5 else PORT_RED)
	_readout(ci, Vector2(lx + 12.0 * k, ly + 44.0 * k), "elv", "%+05.1f°" % rad_to_deg(asin(clampf(v.pilot_aim_dir().y, -1.0, 1.0))), UiKit.TEXT)
	# the range along the gun's line to the water, against what the gun reaches
	var rx := c.x + arm - 150.0 * k
	var reach := float(w.get("range", 0.0))
	var rng := _range()
	var in_reach := rng <= reach
	_readout(ci, Vector2(rx, ly), "rng", "%04d M" % roundi(rng) if rng < 9999.0 else "---- M", UiKit.TEXT if in_reach else UiKit.DIM)
	_readout(ci, Vector2(rx, ly + 22.0 * k), "max", "%04d M" % roundi(reach), UiKit.DIM)
	_readout(ci, Vector2(rx, ly + 44.0 * k), "mag", "x%.1f" % (float(PilotView.SIGHT_FOV[0]) / fov), UiKit.DIM)
	# the gun, and what it's doing
	var t := tele()
	var name := String(w.get("name", "gun")) if mg != "" else "main gun"
	var ready := float(t.mg) >= 1.0 if mg != "" else float(t.cannon) >= 1.0
	var state := "ready" if ready else "loading"
	var by := c.y + 262.0 * k
	_caps_c(ci, Vector2(c.x, by), name, _fs(13), UiKit.TEXT)
	_caps_c(ci, Vector2(c.x, by + 18.0 * k), "%s  ·  %s  ·  %s" % ["stab", "on target" if on else "training", state], _fs(11), UiKit.GOOD if ready and on else UiKit.WARN)
	if rng < 9999.0 and not in_reach:
		_caps_c(ci, Vector2(c.x, by + 36.0 * k), "out of range", _fs(11), UiKit.WARN)
	_draw_missiles(ci, Vector2(c.x, by + 54.0 * k), t)
	_draw_train(ci, Vector2(300.0 + 34.0 * k, size.y - 70.0), 34.0 * k)
	_draw_way(ci, Vector2(28.0, size.y - 64.0))
	draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
	draw_keys(ci, Vector2(c.x, size.y - 22.0))


func _readout(ci: CanvasItem, at: Vector2, label: String, value: String, col: Color) -> void:
	UiKit.caps_at(ci, at, label, _fs(10), UiKit.FAINT)
	UiKit.mono_at(ci, at + Vector2(38.0 * _k, 0), value, _fs(13), col)


## How far along the gun's line the sea is (m): the range to anything on
## the water. Laid on the horizon or above it there's no such range.
func _range() -> float:
	var dir := v.pilot_aim_dir()
	if dir.y > -0.002:
		return INF
	return (v.turret_pos().y - WaterMap.LEVEL) / -dir.y


## Missiles, where a vessel carries them: how many, whether the next is
## ready, and whether the sight has hold of something.
func _draw_missiles(ci: CanvasItem, at: Vector2, t: Dictionary) -> void:
	var y := at.y
	for pair: Array in [["sam", "sam_ready"], ["atgm", "atgm_ready"]]:
		if not v.vdef.has(String(pair[0])):
			continue
		var left := int(t[pair[0]])
		var ok := left > 0 and float(t[pair[1]]) >= 1.0
		var tracking := int(t.lock) != 0
		var text := "%s  %d  ·  %s  ·  %s" % [String(pair[0]), left, "ready" if ok else ("reloading" if left > 0 else "empty"), "track" if tracking else "no track"]
		_caps_c(ci, Vector2(at.x, y), text, _fs(11), UiKit.BAD if tracking else (UiKit.TEXT if ok else UiKit.DIM))
		y += 18.0 * _k


## The training indicator: her hull from above, bow up, and the way the
## mounting points across it.
func _draw_train(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 40, UiKit.RULE2, 1.0)
	_arc(ci, c, r, -30.0, 0.0, PORT_RED, 2.0 * _k)
	_arc(ci, c, r, 0.0, 30.0, STBD_GREEN, 2.0 * _k)
	var bow := c + Vector2(0, -r * 0.72)
	var pl := c + Vector2(-r * 0.24, -r * 0.2)
	var sl := c + Vector2(r * 0.24, -r * 0.2)
	var pq := c + Vector2(-r * 0.24, r * 0.66)
	var sq := c + Vector2(r * 0.24, r * 0.66)
	ci.draw_line(bow, pl, UiKit.DIM, 1.0)
	ci.draw_line(bow, sl, UiKit.DIM, 1.0)
	ci.draw_line(pl, pq, UiKit.DIM, 1.0)
	ci.draw_line(sl, sq, UiKit.DIM, 1.0)
	ci.draw_line(pq, sq, UiKit.DIM, 1.0)
	var mount := c + Vector2(0, -r * 0.25)
	ci.draw_line(mount, _pt(mount, r * 0.95, gun_relative()), UiKit.ACCENT, 2.0 * _k)
	ci.draw_circle(mount, 2.5 * _k, UiKit.ACCENT)
	_caps_c(ci, Vector2(c.x, c.y + r + 14.0 * _k), "train", _fs(9), UiKit.FAINT)


# --- the hatch and outside ----------------------------------------------------------------

## Out in the air he has only what he'd carry in his head: her course and
## speed, where the rudder lies and what the engines are doing.
func _draw_strip(ci: CanvasItem, size: Vector2) -> void:
	_marks(ci, size)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	var at := Vector2(28.0, size.y - 146.0)
	UiKit.caps_at(ci, at, v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(0, 16), String(view.view_name()), 11, UiKit.FAINT)
	_draw_way(ci, at + Vector2(0, 48))
	var t := tele()
	var hp := float(t.hp) if float(t.hp) > 0.0 else v.health_frac()
	UiKit.caps_at(ci, at + Vector2(0, 122), "hull", 10, UiKit.FAINT)
	UiKit.steps(ci, at + Vector2(36, 113), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 7.0, 10.0)
	draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


## Course and speed in figures, with the rudder and the engines as bars.
func _draw_way(ci: CanvasItem, at: Vector2) -> void:
	var w := UiKit.mono_at(ci, at, "%03d" % (roundi(heading()) % 360), 22, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(w + 5.0, 0), "cse", 10, UiKit.FAINT)
	var x := at.x + 92.0
	var sw := UiKit.mono_at(ci, Vector2(x, at.y), "%4.1f" % knots(), 22, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x + sw + 5.0, at.y), "kn" + ("  astern" if reversing() else ""), 10, UiKit.WARN if reversing() else UiKit.FAINT)
	var y := at.y + 24.0
	UiKit.caps_at(ci, Vector2(at.x, y + 6.0), "rudder", 10, UiKit.FAINT)
	_side_bar(ci, Rect2(at.x + 56.0, y, 110.0, 6.0), v._rudder)
	UiKit.mono_at(ci, Vector2(at.x + 174.0, y + 7.0), _side_text(rudder_deg()), 11, _side_col(rudder_deg()))
	UiKit.caps_at(ci, Vector2(at.x, y + 24.0), "engines", 10, UiKit.FAINT)
	_bar(ci, Rect2(at.x + 56.0, y + 18.0, 110.0, 6.0), v._throttle)
	UiKit.mono_at(ci, Vector2(at.x + 174.0, y + 25.0), _engine_text(), 11, UiKit.WARN if v._throttle < -0.02 else UiKit.DIM)
