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
## All of it is laid out and drawn with PilotHud's parts, so a boat's glass
## reads like every other vehicle's: who she is bottom left, the console
## bottom middle, the radar bottom right, the keys along the foot.
##
## Port and starboard: the hull's `rudder` and `yaw_rate` are positive to
## the left, which is port, which is red and on the left of every gauge here.

const KNOTS := 1.943844  # knots to a metre a second
const RUDDER_MOST := 35.0  # hard over, in degrees: where a ship's stops are
const OPEN_BOAT := 9.0  # hulls shorter than this (m) are steered from an open console
const RUDDER_SPREAD := 2.4  # the rudder indicator's scale is spread this much wider than the angles on it
const TELEGRAPH_SWEEP := 135.0  # the telegraph's orders run this far either side of STOP (degrees)

# The console (for a 900 px tall glass, as the base's sizes are).
const DIAL_R := 52.0
const SLOT_W := 168.0  # the room each instrument gets along the console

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
	if not is_instance_valid(v) or view == null:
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
	return v.boat_hull.rudder * RUDDER_MOST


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
	return rad_to_deg(sqrt(float(v.boat_hull.handling()[5]) / maxf(v.boat_hull.turn_radius(), 1.0)))


## Engine revolutions: an outboard screams, a ship's diesels turn slower and
## a trawler's one big engine slowest of all.
func rpm_most() -> float:
	if open_boat():
		return 6000.0
	return 900.0 if bool(v.vdef.get("displacement", false)) else 2400.0


func rpm() -> float:
	var most := rpm_most()
	var idle := most * 0.12
	return idle + (most * 0.96 - idle) * absf(v.boat_hull.throttle)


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
	match view.view_name():
		PilotView.SEAT:
			_draw_seat(ci, size)
		PilotView.SIGHT:
			_draw_director(ci, size)
		_:
			_draw_strip(ci, size)
	part_keys(ci, size)


## A point `r` from `c` on a bearing in degrees, clockwise from straight up:
## the way a compass, a rudder scale and a radar are all read.
func _brg(c: Vector2, r: float, deg: float) -> Vector2:
	return on_ring(c, r, deg - 90.0)


## An arc between two such bearings.
func _arc(ci: CanvasItem, c: Vector2, r: float, d0: float, d1: float, col: Color, w := 1.0) -> void:
	ci.draw_arc(c, r, deg_to_rad(d0 - 90.0), deg_to_rad(d1 - 90.0), maxi(4, int(absf(d1 - d0) / 5.0) + 2), col, w, true)


## The face of a dial that isn't a plain gauge (the gyro repeater, the rudder
## indicator, the telegraph): the same glass, hairline ring and title as
## `part_dial` draws, so they sit in a row with the gauges as one set.
func _dial_face(ci: CanvasItem, c: Vector2, r: float, title: String) -> void:
	ci.draw_circle(c, r, UiKit.panel_shade(0.55))
	ci.draw_arc(c, r, 0.0, TAU, 64, UiKit.RULE2, 1.0, true)
	caps_c(ci, c + Vector2(0.0, r + 16.0 * k), title, fs(10), UiKit.FAINT)


## A tick on such a dial at a bearing, in `part_dial`'s two weights.
func _dial_tick(ci: CanvasItem, c: Vector2, r: float, deg: float, figured: bool) -> void:
	ci.draw_line(_brg(c, r - (9.0 if figured else 5.0) * k, deg), _brg(c, r - 1.0, deg), UiKit.TEXT if figured else UiKit.DIM, 1.0, true)


## What's ordered, against what the needle says has been answered: a short
## mark standing on the outside of a dial's ring.
func _ordered(ci: CanvasItem, c: Vector2, r: float, deg: float, col: Color) -> void:
	ci.draw_line(_brg(c, r + 1.0, deg), _brg(c, r + 6.0 * k, deg), col, 3.0 * k, true)


## A meter that fills to port (left, red) or to starboard (right, green) of
## its middle: `port` is -1 .. 1, positive to port.
func _side_bar(ci: CanvasItem, r: Rect2, port: float) -> void:
	part_centre_bar(ci, r, -port, PORT if port > 0.0 else STARBOARD)


func _side_text(port: float, unit := "") -> String:
	if absf(port) < 0.5:
		return "MID"
	return "%s %02d%s" % ["P" if port > 0.0 else "S", roundi(absf(port)), unit]


func _side_col(port: float) -> Color:
	return UiKit.DIM if absf(port) < 0.5 else (PORT if port > 0.0 else STARBOARD)


## A meter with its name over its left end and its figure over its right.
func _meter(ci: CanvasItem, at: Vector2, w: float, label: String, figure: String, col: Color) -> Rect2:
	UiKit.caps_at(ci, at, label, fs(10), UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(at.x + w - UiKit.mono_w(figure, fs(11)), at.y), figure, fs(11), col)
	return Rect2(at.x, at.y + 6.0 * k, w, 7.0 * k)


## The cross at the middle of the glass and the ring on the gun, as every
## vehicle has them (they need a camera to be laid against).
func _marks(ci: CanvasItem, size: Vector2) -> void:
	if _has_cam():
		draw_sight(ci, size)


func _engine_text() -> String:
	if absf(v.boat_hull.throttle) < 0.02:
		return "NEUTRAL"
	return "%s %3d" % ["AHD" if v.boat_hull.throttle > 0.0 else "AST", roundi(absf(v.boat_hull.throttle) * 100.0)]


func _engine_col() -> Color:
	return UiKit.WARN if v.boat_hull.throttle < -0.02 else UiKit.DIM


## The top of a speed log's scale: the next ten knots over her best.
func _log_most() -> float:
	return ceilf(top_knots() / 10.0) * 10.0


# --- the seat: a bridge, or an open boat's console ----------------------------------------

## One console for every hull. A ship's has her gyro, log, rudder, engines,
## revolutions and sounder in a row, with the radar beside it; an open boat's
## is the same row with an outboard's few instruments on it.
func _draw_seat(ci: CanvasItem, size: Vector2) -> void:
	_marks(ci, size)
	var open := open_boat()
	if in_cab():
		part_corner(ci, size)
		part_ident(ci, size, "at the wheel")
		return
	var room := part_console(ci, size, has_radar())
	part_ident(ci, size, "at the wheel" if open else "on the bridge")
	var n := 5 if open else 6
	var slot := minf(room.size.x / n, SLOT_W * k)
	var r := minf(DIAL_R * k, slot * 0.4)
	# (the row stands in the middle of the glass where the room lets it)
	var x := clampf(size.x * 0.5 - slot * n * 0.5, room.position.x, room.end.x - slot * n)
	var cy := room.position.y + r + 4.0 * k
	var c: Array[Vector2] = []
	var col: Array[Rect2] = []
	for i in n:
		c.append(Vector2(x + slot * (i + 0.5), cy))
		col.append(Rect2(x + slot * i + 16.0 * k, room.position.y, slot - 32.0 * k, room.size.y))
	var most := _log_most()
	var log_title := "astern  kn" if reversing() else ("knots" if open else "log  kn")
	var revs := "%d" % (roundi(rpm() / 10.0) * 10)
	var rm := rpm_most()
	if open:
		part_dial(ci, c[0], r, rpm(), rm, 1000.0, "rpm x 1000", revs, rm * 0.9, 1, 1000.0)
		part_dial(ci, c[1], r, knots(), most, 5.0, log_title, "%.1f" % knots(), -1.0, 2)
		_draw_repeater(ci, c[2], r, "compass")
		_draw_helm_column(ci, col[3])
		_draw_depth(ci, col[4].position + Vector2(0.0, 10.0 * k))
	else:
		_draw_repeater(ci, c[0], r, "gyro")
		part_dial(ci, c[1], r, knots(), most, 5.0 if most > 15.0 else 1.0, log_title, "%.1f" % knots(), -1.0, 2)
		_draw_rudder(ci, c[2], r)
		if bool(v.vdef.get("displacement", false)):
			_draw_telegraph(ci, c[3], r)
		else:
			_draw_levers(ci, c[3], r)
		part_dial(ci, c[4], r, rpm(), rm, rm / 6.0, "rpm x 100", revs, rm * 0.9, 2, 100.0)
		_draw_sounder(ci, col[5])
		_draw_radar(ci, scope_at(size), scope_r(size))


## The same on the console of a modelled boat.
func panel_readings() -> Dictionary:
	var out := super()
	var rm := rpm_most()
	out["big"] = [[knots(), _log_most(), 5.0, "knots", 2, 1.0, -1.0], [rpm(), rm, 500.0, "rpm x1000", 2, 1000.0, rm * 0.9]]
	out["figures"] = [["heading", "%03d" % (int(round(heading())) % 360)], ["astern" if reversing() else "depth m", "%.1f" % (knots() if reversing() else _sound())]]
	return out


## An open boat's helm, engine and trim: three meters, one under another.
func _draw_helm_column(ci: CanvasItem, r: Rect2) -> void:
	var at := r.position + Vector2(0.0, 12.0 * k)
	_side_bar(ci, _meter(ci, at, r.size.x, "helm", _side_text(rudder_deg()), _side_col(rudder_deg())), v.boat_hull.rudder)
	at.y += 40.0 * k
	part_centre_bar(ci, _meter(ci, at, r.size.x, "engine", _engine_text(), _engine_col()), v.boat_hull.throttle,
		UiKit.WARN if v.boat_hull.throttle < 0.0 else UiKit.ACCENT)
	# the trim she's running at: level in the middle, bow up to the right
	at.y += 40.0 * k
	var trim := trim_deg()
	part_centre_bar(ci, _meter(ci, at, r.size.x, "trim", "%.0f° UP" % trim, UiKit.DIM), trim / 8.0)


## The sounder's figure: metres under the keel, amber as it shoals and red
## (with SHOAL blinking beside it) when she's about to touch. Returns its width.
func _draw_depth(ci: CanvasItem, at: Vector2) -> float:
	if _under_keel < 0.0:
		return part_readout(ci, at, "under keel", "--.-", "m", 22.0, UiKit.FAINT)
	var w := part_readout(ci, at, "under keel", "%4.1f" % minf(_under_keel, 99.9), "m", 22.0, _depth_col())
	if _under_keel < SHOAL and fmod(_t, 0.8) < 0.5:
		var lw := UiKit.caps_w("under keel", fs(10))
		UiKit.caps_at(ci, at + Vector2(lw + 8.0 * k, 0.0), "shoal", fs(10), UiKit.BAD)
	return w


func _depth_col() -> Color:
	return UiKit.BAD if _under_keel < SHOAL else (UiKit.WARN if _under_keel < SHOALING else UiKit.TEXT)


## The gyro repeater: the card turns under a fixed lubber line, so the
## figure at the top is the way her bow points. The mark outside its ring is
## the bearing the sight is laid on.
func _draw_repeater(ci: CanvasItem, c: Vector2, r: float, title: String) -> void:
	_dial_face(ci, c, r, title)
	var hdg := heading()
	for i in 36:
		var deg := i * 10
		var d := deg - hdg
		var major := i % 3 == 0
		_dial_tick(ci, c, r, d, major)
		if major and r >= 34.0 * k:
			var cardinal := i % 9 == 0
			var label: String = "NESW"[i / 9] if cardinal else "%02d" % (deg / 10)
			mono_c(ci, _brg(c, r - 20.0 * k, d) + Vector2(0.0, 4.0 * k), label, fs(9), UiKit.TEXT if cardinal else UiKit.DIM)
	if PilotView.armed(v):
		_ordered(ci, c, r, sight_bearing() - hdg, UiKit.ACCENT)
	# the lubber line: her bow
	ci.draw_colored_polygon(PackedVector2Array([_brg(c, r - 10.0 * k, 0.0), _brg(c, r + 3.0 * k, -5.0), _brg(c, r + 3.0 * k, 5.0)]), UiKit.ACCENT)
	# (the card's figures run all the way round, so the reading goes in the middle)
	mono_c(ci, c + Vector2(0.0, 5.0 * k), "%03d" % (roundi(hdg) % 360), fs(13), UiKit.TEXT)


## The rudder angle indicator: the needle hangs from the middle of the face
## and swings to the side the rudder is over, the scale under it red to port
## and green to starboard, with the helm he has on marked outside the ring.
func _draw_rudder(ci: CanvasItem, c: Vector2, r: float) -> void:
	_dial_face(ci, c, r, "rudder")
	var most := RUDDER_MOST * RUDDER_SPREAD
	# (straight down is bearing 180; port is to the left of it, the bearings past 180)
	_arc(ci, c, r - 4.0 * k, 180.0, 180.0 + most, PORT, 2.0 * k)
	_arc(ci, c, r - 4.0 * k, 180.0 - most, 180.0, STARBOARD, 2.0 * k)
	for i in range(-7, 8):
		var d := 180.0 + i * 5.0 * RUDDER_SPREAD
		var figured := i % 2 == 0
		_dial_tick(ci, c, r, d, figured)
		if i % 4 != 0 and figured and r >= 34.0 * k:  # (10 and 30: there isn't the room for 20 between them)
			mono_c(ci, _brg(c, r - 20.0 * k, d) + Vector2(0.0, 4.0 * k), "%d" % (absi(i) * 5), fs(9), UiKit.DIM)
	_ordered(ci, c, r, 180.0 + helm_order() * most, UiKit.TEXT)
	UiKit.caps_at(ci, c + Vector2(-r * 0.7, -r * 0.48), "port", fs(9), PORT)
	UiKit.caps_at(ci, c + Vector2(r * 0.7 - UiKit.caps_w("stbd", fs(9)), -r * 0.48), "stbd", fs(9), STARBOARD)
	mono_c(ci, c + Vector2(0.0, -r * 0.16), _side_text(rudder_deg()), fs(13), _side_col(rudder_deg()))
	part_needle(ci, c, r - 12.0 * k, 90.0 + rudder_deg() * RUDDER_SPREAD)


const ORDERS := ["FULL", "HALF", "SLOW", "STOP", "SLOW", "HALF", "FULL"]

## The engine order telegraph of a ship with one big engine: the lit sector
## and the mark outside the ring are the order rung down, the needle what
## the engine room has answered. Astern is to the left of STOP.
func _draw_telegraph(ci: CanvasItem, c: Vector2, r: float) -> void:
	_dial_face(ci, c, r, "telegraph")
	var order := engine_order()
	var rung := roundi(order * 3.0)
	var sector := TELEGRAPH_SWEEP * 2.0 / 7.0
	for i in 7:
		var mid := (i - 3) * sector
		var on := i - 3 == rung
		_arc(ci, c, r - 4.0 * k, mid - sector * 0.5 + 2.0, mid + sector * 0.5 - 2.0,
			UiKit.ACCENT if on else (UiKit.DIM if i == 3 else UiKit.RULE2), 2.0 * k)
		if r >= 34.0 * k:
			mono_c(ci, _brg(c, r - 18.0 * k, mid) + Vector2(0.0, 4.0 * k), String(ORDERS[i]).left(1) if i != 3 else "0", fs(9), UiKit.TEXT if on else UiKit.DIM)
	_ordered(ci, c, r, order * TELEGRAPH_SWEEP, UiKit.TEXT)
	part_needle(ci, c, r - 12.0 * k, v.boat_hull.throttle * TELEGRAPH_SWEEP - 90.0)
	var text: String = ORDERS[rung + 3]
	if rung != 0:
		text += " AHD" if rung > 0 else " AST"
	mono_c(ci, c + Vector2(0.0, r * 0.58), text, fs(11), UiKit.WARN if rung < 0 else UiKit.TEXT)


## The levers of a boat on jets or twin screws: forward of the gate is
## ahead, back is astern. The knobs are where the engines have got to, the
## marks beside the slots where his hand has them.
func _draw_levers(ci: CanvasItem, c: Vector2, r: float) -> void:
	var half := r - 4.0 * k
	var ordered := c.y - engine_order() * half
	var lies := c.y - v.boat_hull.throttle * half
	for side: float in [-1.0, 1.0]:
		var x := c.x + side * 14.0 * k
		var slot := Rect2(x - 3.0 * k, c.y - half, 6.0 * k, half * 2.0)
		ci.draw_rect(slot, UiKit.panel_shade(0.55))
		ci.draw_rect(slot, UiKit.RULE2, false, 1.0)
		ci.draw_line(Vector2(x + side * 6.0 * k, ordered), Vector2(x + side * 12.0 * k, ordered), UiKit.TEXT, 3.0 * k)
		ci.draw_line(Vector2(x, c.y), Vector2(x, lies), UiKit.WARN if v.boat_hull.throttle < 0.0 else UiKit.ACCENT, 4.0 * k)
		ci.draw_rect(Rect2(x - 8.0 * k, lies - 3.0 * k, 16.0 * k, 6.0 * k), UiKit.TEXT)
	ci.draw_line(Vector2(c.x - 28.0 * k, c.y), Vector2(c.x + 28.0 * k, c.y), UiKit.DIM, 1.0)
	var lx := c.x + 34.0 * k
	UiKit.caps_at(ci, Vector2(lx, c.y - half + 8.0 * k), "ahead", fs(9), UiKit.TEXT if v.boat_hull.throttle > 0.02 else UiKit.FAINT)
	UiKit.caps_at(ci, Vector2(lx, c.y + half), "astern", fs(9), UiKit.WARN if v.boat_hull.throttle < -0.02 else UiKit.FAINT)
	var pct := "%3d%%" % roundi(absf(v.boat_hull.throttle) * 100.0)
	UiKit.mono_at(ci, Vector2(c.x - 32.0 * k - UiKit.mono_w(pct, fs(13)), c.y + 5.0 * k), pct, fs(13), UiKit.TEXT)
	caps_c(ci, c + Vector2(0.0, r + 16.0 * k), "engines", fs(10), UiKit.FAINT)


## The echo sounder and, under it, the rate of turn. The sounder gives the
## water under her keel in figures and its trace over the last few seconds,
## the bed rising towards the rule (her keel) as it shoals.
func _draw_sounder(ci: CanvasItem, r: Rect2) -> void:
	_draw_depth(ci, r.position + Vector2(0.0, 10.0 * k))
	var plot := Rect2(r.position.x, r.position.y + 48.0 * k, r.size.x, 34.0 * k)
	UiKit.rule(ci, plot.position, Vector2(plot.end.x, plot.position.y), UiKit.RULE2)
	UiKit.rule(ci, Vector2(plot.position.x, plot.end.y), plot.end, UiKit.LINE)
	var col := _depth_col()
	var last := Vector2.INF
	for i in TRACE_N:
		var d := _trace[(_trace_i + i) % TRACE_N]
		if d < 0.0:
			last = Vector2.INF
			continue
		var p := Vector2(plot.position.x + plot.size.x * i / float(TRACE_N - 1), plot.position.y + plot.size.y * clampf(d / TRACE_DEEP, 0.0, 1.0))
		if last.is_finite():
			ci.draw_line(last, p, col, 1.5, true)
		last = p
	var rot := rate_of_turn()
	var at := Vector2(r.position.x, r.end.y - 30.0 * k)
	_side_bar(ci, _meter(ci, at, r.size.x, "turn", "%s %.1f°/s" % ["P" if rot > 0.0 else "S", absf(rot)] if absf(rot) >= 0.25 else "0.0°/s", _side_col(rot * 2.0)),
		rot / rate_most())


## The navigation radar, head up: her own bow is the line to the top. The
## shore as the trace last painted it, other vessels as short bright arcs,
## and the bearing line laid where the sight looks.
func _draw_radar(ci: CanvasItem, c: Vector2, r: float) -> void:
	part_scope(ci, c, r, 4, "radar  hu", "%d M" % roundi(radar_range()))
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
	var sweep := rad_to_deg(_sweep)
	part_sweep(ci, c, r, sweep)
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
		_arc(ci, c, dist * px, brg - half, brg + half, UiKit.fa(PHOSPHOR, 1.0 - age * 0.55), 4.0 * k)
	# her head, herself, and the bearing line
	ci.draw_line(c, _brg(c, r, 0.0), UiKit.fa(PHOSPHOR, 0.6), 1.0, true)
	ci.draw_circle(c, 2.0 * k, PHOSPHOR)
	var ebl := wrapf(sight_bearing() - heading(), -180.0, 180.0)
	for i in 12:
		ci.draw_line(_brg(c, r * (i + 0.15) / 12.0, ebl), _brg(c, r * (i + 0.7) / 12.0, ebl), UiKit.ACCENT, 1.0, true)
	# what the set is doing, in the corners the round tube leaves
	var f := fs(10)
	var top := c.y - r + 10.0 * k
	var foot := c.y + r - 2.0 * k
	UiKit.mono_at(ci, Vector2(c.x - r, top), "HDG %03d" % (roundi(heading()) % 360), f, UiKit.DIM)
	var tgt := "TGT %d" % _contact_n
	UiKit.mono_at(ci, Vector2(c.x + r - UiKit.mono_w(tgt, f), top), tgt, f, UiKit.DIM if _contact_n == 0 else UiKit.TEXT)
	UiKit.mono_at(ci, Vector2(c.x - r, foot), "RR %d" % roundi(radar_range() / 4.0), f, UiKit.DIM)
	var eb := "EBL %s%03d" % ["G" if ebl > -0.5 else "R", roundi(absf(ebl))]
	UiKit.mono_at(ci, Vector2(c.x + r - UiKit.mono_w(eb, f), foot), eb, f, UiKit.ACCENT)


# --- the gun director's sight -------------------------------------------------------------

func _draw_director(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var col := GLASS_WHITE
	var mg := _mg()
	var w: Dictionary = Defs.WEAPONS.get(mg, {})
	var arm := 300.0 * k
	var drop := 230.0 * k
	var gap := 26.0 * k
	_draw_strip_foot(ci, size, "gun director")
	_draw_train(ci, Vector2(size.x - (MARGIN + 36.0) * k, size.y - (FOOT + 30.0 + 34.0) * k), 34.0 * k)
	part_heading(ci, size)
	_director_cross(ci, c, col, arm, drop, gap)
	# lead marks: how far ahead of a vessel crossing at so many knots to lay
	# (the angle is her speed over the round's, whatever the range)
	_lead_marks(ci, size, c, col, mg, arm, gap)
	UiKit.ticks(ci, Rect2(c - Vector2(arm, drop), Vector2(arm, drop) * 2.0), UiKit.fa(col, 0.7), 14.0 * k, 0.0)
	# where the sight is laid, while the mounting is still training onto it
	var on := _laying_marks(ci, c)
	# the magnification, in the frame's top right corner
	_magnifications(ci, c, arm, drop)
	# the mounting: bearing, off the bow, elevation
	var ly := c.y + 164.0 * k
	var lx := c.x - arm + 16.0 * k
	_mounting(ci, lx, ly)
	# the range along the gun's line to the water, against what the gun reaches
	var rx := c.x + gap + 34.0 * k
	var reach := float(w.get("range", 0.0))
	var rng := _range()
	var in_reach := rng <= reach
	_range_readouts(ci, rx, ly, rng, reach, in_reach)
	# the gun, and what it's doing
	_gun_state(ci, c, drop, mg, w, on, rng, in_reach)


## The cross: open at the middle, a dot on the gun's line, a ring round it and
## steps down the drop.
func _director_cross(ci: CanvasItem, c: Vector2, col: Color, arm: float, drop: float, gap: float) -> void:
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT]:
		ln(ci, c + d * gap, c + d * arm, col)
	ln(ci, c + Vector2(0.0, gap), c + Vector2(0.0, drop), col)
	ln(ci, c + Vector2(0.0, -gap), c + Vector2(0.0, -70.0 * k), col)
	ci.draw_circle(c, 1.6 * k, col)
	ci.draw_arc(c, 9.0 * k, 0.0, TAU, 24, col, 1.0, true)
	for i in range(1, 6):
		var y := c.y + gap + i * 36.0 * k
		var half := (8.0 if i % 2 == 0 else 4.0) * k
		ln(ci, Vector2(c.x - half, y), Vector2(c.x + half, y), col, 1.0)


## A pair of lead marks for each speed that fits between the cross's gap and
## its arms, and their caption if any did.
func _lead_marks(ci: CanvasItem, size: Vector2, c: Vector2, col: Color, mg: String, arm: float, gap: float) -> void:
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
			ln(ci, Vector2(x, c.y - 9.0 * k), Vector2(x, c.y + 9.0 * k), col)
			mono_c(ci, Vector2(x, c.y + 22.0 * k), "%d" % roundi(kn), fs(9), UiKit.fa(col, 0.8))
	if marked:
		UiKit.caps_at(ci, c + Vector2(arm - UiKit.caps_w("lead  kn", fs(9)), -8.0 * k), "lead  kn", fs(9), UiKit.fa(col, 0.7))


## Where the sight is laid while the mounting trains onto it, and the locked
## target. Returns whether the gun is on the sight's line.
func _laying_marks(ci: CanvasItem, c: Vector2) -> bool:
	var on := true
	if _has_cam():
		var want := project(view.drawn().origin + (v.turret_pos() - v.position) + view.aim_dir() * 400.0)
		if want.is_finite() and want.distance_to(c) > 7.0 * k:
			on = false
			var q := 7.0 * k
			ci.draw_polyline(PackedVector2Array([want + Vector2(0, -q), want + Vector2(q, 0), want + Vector2(0, q), want + Vector2(-q, 0), want + Vector2(0, -q)]), UiKit.ACCENT, 1.0, true)
		elif not want.is_finite():
			on = false
		var lock: Entity = v.world.entities.get(int(tele().lock))
		if lock != null and not lock.gone:
			var p := project(lock.center_point())
			if p.is_finite():
				UiKit.ticks(ci, Rect2(p - Vector2(16, 16) * k, Vector2(32, 32) * k), UiKit.BAD, 8.0 * k, 0.0)
	return on


## The sight's magnifications, the one in use picked out.
func _magnifications(ci: CanvasItem, c: Vector2, arm: float, drop: float) -> void:
	var names := []
	var fields_w := -4.0 * k
	for f: float in PilotView.SIGHT_FOV:
		var field := "x%.1f" % (float(PilotView.SIGHT_FOV[0]) / f)
		names.append(field)
		fields_w += UiKit.mono_w(field, fs(10)) + 14.0 * k
	part_fields(ci, Vector2(c.x + arm - 12.0 * k - fields_w, c.y - drop + 24.0 * k), names)


## Bearing, off the bow (green to starboard, red to port) and elevation.
func _mounting(ci: CanvasItem, lx: float, ly: float) -> void:
	var true_brg := fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0)
	var rel := gun_relative()
	part_readout(ci, Vector2(lx, ly), "bearing", "%03d" % (roundi(true_brg) % 360), "", 18.0)
	part_readout(ci, Vector2(lx + 82.0 * k, ly), "off bow", "%s %03d" % ["G" if rel > -0.5 else "R", roundi(absf(rel))], "", 18.0, STARBOARD if rel > -0.5 else PORT)
	part_readout(ci, Vector2(lx + 178.0 * k, ly), "elev", "%+05.1f°" % rad_to_deg(asin(clampf(v.pilot_aim_dir().y, -1.0, 1.0))), "", 18.0)


## The range to the water along the gun's line, and the gun's reach.
func _range_readouts(ci: CanvasItem, rx: float, ly: float, rng: float, reach: float, in_reach: bool) -> void:
	part_readout(ci, Vector2(rx, ly), "range", "%04d" % roundi(rng) if rng < 9999.0 else "----", "m", 18.0, UiKit.TEXT if in_reach else UiKit.DIM)
	part_readout(ci, Vector2(rx + 120.0 * k, ly), "reach", "%04d" % roundi(reach), "m", 18.0, UiKit.DIM)


## The gun's name, whether it's on target and loaded, out of range, and the
## missiles under it.
func _gun_state(ci: CanvasItem, c: Vector2, drop: float, mg: String, w: Dictionary, on: bool, rng: float, in_reach: bool) -> void:
	var t := tele()
	var nm := String(w.get("name", "gun")) if mg != "" else "main gun"
	var is_ready := float(t.mg) >= 1.0 if mg != "" else float(t.cannon) >= 1.0
	var state := "ready" if is_ready else "loading"
	var by := c.y + drop + 28.0 * k
	caps_c(ci, Vector2(c.x, by), nm, fs(13), UiKit.TEXT)
	caps_c(ci, Vector2(c.x, by + 18.0 * k), "%s  ·  %s  ·  %s" % ["stab", "on target" if on else "training", state], fs(11), UiKit.GOOD if is_ready and on else UiKit.WARN)
	by += 36.0 * k
	if rng < 9999.0 and not in_reach:
		caps_c(ci, Vector2(c.x, by), "out of range", fs(11), UiKit.WARN)
		by += 18.0 * k
	_draw_missiles(ci, Vector2(c.x, by), t)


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
	var tracking := int(t.lock) != 0
	for pair: Array in [["sam", "sam_ready"], ["atgm", "atgm_ready"]]:
		if not v.vdef.has(String(pair[0])):
			continue
		var left := int(t[pair[0]])
		var ok := left > 0 and float(t[pair[1]]) >= 1.0
		var text := "%s  %d  ·  %s  ·  %s" % [String(pair[0]), left, "ready" if ok else ("reloading" if left > 0 else "empty"), "track" if tracking else "no track"]
		caps_c(ci, Vector2(at.x, y), text, fs(11), UiKit.BAD if tracking else (UiKit.TEXT if ok else UiKit.DIM))
		y += 18.0 * k


## The training indicator: her hull from above, bow up, and the way the
## mounting points across it.
func _draw_train(ci: CanvasItem, c: Vector2, r: float) -> void:
	_dial_face(ci, c, r, "train")
	_arc(ci, c, r - 4.0 * k, -30.0, 0.0, PORT, 2.0 * k)
	_arc(ci, c, r - 4.0 * k, 0.0, 30.0, STARBOARD, 2.0 * k)
	var bow := c + Vector2(0, -r * 0.66)
	var pl := c + Vector2(-r * 0.22, -r * 0.2)
	var sl := c + Vector2(r * 0.22, -r * 0.2)
	var pq := c + Vector2(-r * 0.22, r * 0.6)
	var sq := c + Vector2(r * 0.22, r * 0.6)
	ci.draw_polyline(PackedVector2Array([bow, sl, sq, pq, pl, bow]), UiKit.DIM, 1.0, true)
	var mount := c + Vector2(0, -r * 0.2)
	ci.draw_line(mount, _brg(mount, r * 0.7, gun_relative()), UiKit.ACCENT, 2.0 * k, true)
	ci.draw_circle(mount, 2.5 * k, UiKit.ACCENT)


# --- the hatch and outside ----------------------------------------------------------------

## Out in the air he has only what he'd carry in his head: her course and
## speed, where the rudder lies and what the engines are doing.
func _draw_strip(ci: CanvasItem, size: Vector2) -> void:
	_marks(ci, size)
	part_heading(ci, size)
	_draw_strip_foot(ci, size, String(view.view_name()))


## The foot of the glass away from the console: who she is, and beside it
## her course and speed in figures, the rudder and the engines as meters.
func _draw_strip_foot(ci: CanvasItem, size: Vector2, place: String) -> void:
	part_scrim(ci, size, 150.0 * k)
	part_ident(ci, size, place)
	var at := Vector2(SIDE_W * k, size.y - (FOOT + 14.0 + 36.0) * k)
	part_readout(ci, at, "course", "%03d" % (roundi(heading()) % 360))
	at.x += 84.0 * k
	part_readout(ci, at, "astern" if reversing() else "speed", "%4.1f" % knots(), "kn", 22.0, UiKit.WARN if reversing() else UiKit.TEXT)
	at.x += 124.0 * k
	var w := 124.0 * k
	_side_bar(ci, _meter(ci, at + Vector2(0.0, 12.0 * k), w, "rudder", _side_text(rudder_deg()), _side_col(rudder_deg())), v.boat_hull.rudder)
	at.x += w + 24.0 * k
	part_centre_bar(ci, _meter(ci, at + Vector2(0.0, 12.0 * k), w, "engines", _engine_text(), _engine_col()), v.boat_hull.throttle,
		UiKit.WARN if v.boat_hull.throttle < 0.0 else UiKit.ACCENT)
