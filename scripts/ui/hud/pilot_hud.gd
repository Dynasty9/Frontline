class_name PilotHud
extends CanvasLayer
## What a player at a vehicle's controls has in front of him: this is the
## plain set every vehicle gets (speed, heading, height, the hull's state,
## each weapon's readiness, where the sight and the gun point), and the base
## the vehicle families build their own instruments on.
##
## A family's HUD is a script at res://scripts/ui/pilot/hud_<family>.gd that
## extends this one and overrides `draw_hud` (and may call the pieces here);
## `make` picks it up by name. See `family` for the names.

var view: PilotView
var v: Vehicle
var face: Control


## The HUD for the vehicle `view` is flying: its family's if there is one.
static func make(for_view: PilotView) -> PilotHud:
	var path := "res://scripts/ui/hud/pilot/hud_%s.gd" % family(for_view.v)
	var h: PilotHud = (load(path) as GDScript).new() if ResourceLoader.exists(path) else PilotHud.new()
	h.view = for_view
	h.v = for_view.v
	return h


## Which instruments a vehicle carries: "armour" (tanks, APCs and IFVs),
## "aa" (anti-aircraft), "arty" (self-propelled guns and rocket launchers),
## "heli", "uav", "naval" (boats and ships) or "wheeled" (cars and trucks).
static func family(vehicle: Vehicle) -> String:
	match vehicle.base():
		"attack_heli", "lift_heli":
			return "heli"
		"uav":
			return "uav"
		"boat":
			return "naval"
		"spaa":
			return "aa"
	if vehicle.vdef.has("art"):
		return "arty"
	if vehicle.base() in ["tank", "afv"]:
		return "armour"
	return "wheeled"


func _ready() -> void:
	layer = 6
	face = Control.new()
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.draw.connect(_on_draw)
	add_child(face)


func _process(_dt: float) -> void:
	face.queue_redraw()


func _on_draw() -> void:
	if not is_instance_valid(v) or view == null or view.v != v:
		return
	k = face.size.y / 900.0
	FieldMarks.draw(face, face.size, v.world, k)
	draw_hud(face, face.size)
	draw_notices(face, face.size)
	if view.card:
		part_card(face, face.size, v.display_name(), controls())


# --- what the instruments read ------------------------------------------------------------

func kmh() -> float:
	return (Defs.flat(v.velocity).length() if v.is_heli() else absf(v.speed)) * 3.6


func reversing() -> bool:
	return not v.is_heli() and v.speed < -0.2


## The hull's heading in degrees, 0 north (up the map), clockwise.
func heading() -> float:
	return fposmod(-rad_to_deg(v.rotation.y), 360.0)


## The sight's bearing, the same way.
func sight_bearing() -> float:
	return fposmod(-rad_to_deg(view.pilot.controls.aim_yaw), 360.0)


## Height over the ground (m).
func agl() -> float:
	return maxf(0.0, v.position.y - v.world.ground_y(v.position))


func climb() -> float:
	return v.velocity.y


func tele() -> Dictionary:
	return view.pilot.telemetry()


## Where on the screen the gun really points (INF if that's behind the camera).
func gun_point() -> Vector2:
	return project(view.gun_mark())


func project(p: Vector3) -> Vector2:
	var cam := v.world.cam.cam
	if cam.is_position_behind(p):
		return Vector2.INF
	return cam.unproject_position(p)


## The weapons she carries, for a status list: [[name, state text, ready 0..1], ...].
func weapons() -> Array:
	var t := tele()
	var d := v.vdef
	var out := []
	if d.has("art"):
		out.append(["GUN" if String(d.art.get("shell", "arty")) != "grad" else "ROCKETS", "", float(t.arty)])
	elif bool(d.get("cannon", false)):
		out.append(["MAIN GUN", "", float(t.cannon)])
	if String(d.get("mg", "")) != "":
		out.append([String(Defs.WEAPONS[d.mg].get("name", "MG")).to_upper(), "", float(t.mg)])
	if int(d.get("rockets", 0)) > 0:
		out.append(["ROCKETS", "", float(t.rockets)])
	if d.has("atgm"):
		out.append(["ATGM", "%d" % int(t.atgm), float(t.atgm_ready) if int(t.atgm) > 0 else 0.0])
	if d.has("sam"):
		out.append(["SAM", "%d" % int(t.sam), float(t.sam_ready) if int(t.sam) > 0 else 0.0])
	if int(d.get("armor", 0)) >= 1 and not v.is_heli():
		out.append(["SMOKE", "%d" % int(t.smoke), 1.0 if int(t.smoke) > 0 else 0.0])
	return out


# --- the parts every family builds from ---------------------------------------------------
#
# One glass, laid out the same whatever she is (sizes are for a 900 px tall
# glass and scale with it, `k`):
#   top centre      the heading tape (`part_heading`)
#   bottom left     who she is, the state of her hull, her weapons (`part_ident`)
#   bottom middle   the console: her dials and readouts (`part_console` gives the room)
#   bottom right    a scope, if she carries one (`scope_at`, `scope_r`, `part_scope`)
#   the foot        the keys, on one line (`part_keys`)
# Interface colours are UiKit's tokens. The only colours of their own are what
# real instruments glow or are etched in, below, and they stay inside sights,
# scopes and symbology.

const PHOSPHOR := Color(0.45, 1.0, 0.55)  # a radar's trace, a helmet display's or a weapon screen's symbols
const TUBE := Color(0.008, 0.035, 0.022, 0.94)  # the tube a trace glows on
const GLASS_RED := Color(1.0, 0.36, 0.26)  # a lit graticule, western pattern; a reflex sight's dot
const GLASS_AMBER := Color(1.0, 0.84, 0.42)  # the eastern pattern's, and an air-defence sight's rings
const GLASS_WHITE := Color(0.95, 0.94, 0.86)  # lines etched in a telescope; a sensor feed's text
const PORT := Color(0.95, 0.27, 0.22)  # a ship's two sides
const STARBOARD := Color(0.25, 0.86, 0.42)
const SHADE := Color(0.0, 0.0, 0.0, 0.5)  # under a line drawn on the world, so it reads on bright ground
const EYEPIECE := Color(0.0, 0.0, 0.0, 0.97)  # round a sight's picture

const MARGIN := 28.0
const FOOT := 28.0  # the keys' line along the bottom
const CONSOLE_H := 196.0
const SIDE_W := 300.0  # the identity block's and the scope's share of the console, each end
const DIAL_FROM := 135.0  # a dial sweeps from lower left, over the top, to lower right (degrees, clockwise from +x)
const DIAL_SWEEP := 270.0

var k := 1.0  # the glass against a 900 px tall one


## A font size for this glass.
func fs(n: float) -> int:
	return maxi(9, roundi(n * k))


## How whole she is, 0 to 1.
func hull_frac() -> float:
	var t := tele()
	return float(t.hp) if not t.is_empty() and float(t.hp) > 0.0 else v.health_frac()


func hull_col(hp: float) -> Color:
	return UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD)


## A line on the world: shaded underneath so it reads on sunlit ground.
func ln(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.5) -> void:
	ci.draw_line(a, b, SHADE, w + 2.0)
	ci.draw_line(a, b, col, w)


## Figures centred on `at` (its baseline).
func mono_c(ci: CanvasItem, at: Vector2, t: String, size: int, col: Color) -> void:
	UiKit.mono_at(ci, at - Vector2(UiKit.mono_w(t, size) * 0.5, 0.0), t, size, col)


## A label centred on `at`.
func caps_c(ci: CanvasItem, at: Vector2, t: String, size: int, col: Color) -> void:
	UiKit.caps_at(ci, at - Vector2(UiKit.caps_w(t, size) * 0.5, 0.0), t, size, col)


## A point `r` out from `c` at `deg` (clockwise from +x, as the screen turns).
func on_ring(c: Vector2, r: float, deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return c + Vector2(cos(a), sin(a)) * r


## The heading tape in its place at the top.
func part_heading(ci: CanvasItem, size: Vector2) -> void:
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0 * k), 360.0 * k)


## The keys in their place along the foot.
func part_keys(ci: CanvasItem, size: Vector2) -> void:
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 9.0 * k))


## The ink behind the console: the bottom edge's scrim, darkest at the edge
## and gone `h` px up (the whole width, as one scrim serves an edge).
func part_scrim(ci: CanvasItem, size: Vector2, h: float, most := 0.86) -> void:
	var ink := UiKit.panel_shade(most)
	var none := UiKit.fa(ink, 0.0)
	var mid := size.y - h * 0.62
	ci.draw_polygon(PackedVector2Array([Vector2(0, size.y - h), Vector2(size.x, size.y - h), Vector2(size.x, mid), Vector2(0, mid)]),
		PackedColorArray([none, none, ink, ink]))
	ci.draw_rect(Rect2(0.0, mid, size.x, size.y - mid), ink)


## The console along the bottom: its scrim, and the room between the identity
## block and the scope for a family's dials and readouts (returned). A rule
## runs along the top of that room, ticked at its ends. `ink`: how dark the
## scrim gets, less where there is something to see behind it.
func part_console(ci: CanvasItem, size: Vector2, with_scope := false, ink := 0.86) -> Rect2:
	var h := CONSOLE_H * k
	part_scrim(ci, size, h * (1.75 if with_scope else 1.35), ink)
	var x0 := SIDE_W * k
	var x1 := size.x - (SIDE_W if with_scope else MARGIN) * k
	var top := size.y - h + 18.0 * k
	UiKit.rule(ci, Vector2(x0, top), Vector2(x1, top), UiKit.RULE2)
	for x: float in [x0, x1]:
		ci.draw_line(Vector2(x, top), Vector2(x, top + 6.0 * k), UiKit.RULE2, 1.0)
	return Rect2(x0, top + 14.0 * k, x1 - x0, size.y - FOOT * k - top - 14.0 * k)


## Who she is and how she is, bottom left: her name, where the player sits
## (`place`: "GUNNER'S SIGHT", "ON THE BRIDGE"...), the hull's state as steps,
## and a row for each weapon (`part_weapons`), the lot standing on the foot.
func part_ident(ci: CanvasItem, size: Vector2, place: String, with_weapons := true) -> void:
	var rows: Array = weapons() if with_weapons else []
	var x := MARGIN * k
	var y := ident_top(size, with_weapons)
	UiKit.caps_at(ci, Vector2(x, y), v.display_name(), fs(15), UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(x, y + 17.0 * k), place, fs(11), UiKit.FAINT)
	var hp := hull_frac()
	UiKit.caps_at(ci, Vector2(x, y + 44.0 * k), "hull", fs(10), UiKit.FAINT)
	UiKit.steps(ci, Vector2(x + 40.0 * k, y + 35.0 * k), hp * 12.0, 12, hull_col(hp), 7.0 * k, 10.0 * k)
	part_weapons(ci, Vector2(x, y + 58.0 * k), rows)


## Where the identity block starts: what a family stands on it goes above this.
func ident_top(size: Vector2, with_weapons := true) -> float:
	var rows := weapons().size() if with_weapons else 0
	return size.y - FOOT * k - 14.0 * k - rows * 20.0 * k - 58.0 * k


## A row for each weapon: its name, how many are left where they're counted,
## and steps that fill as it loads (the accent while loading, GOOD when ready).
func part_weapons(ci: CanvasItem, at: Vector2, rows: Array) -> void:
	var y := at.y
	var w := (SIDE_W - MARGIN - 36.0) * k
	for r: Array in rows:
		var readiness := clampf(float(r[2]), 0.0, 1.0)
		UiKit.caps_at(ci, Vector2(at.x, y + 13.0 * k), String(r[0]), fs(11), UiKit.TEXT if readiness >= 1.0 else UiKit.DIM)
		if String(r[1]) != "":
			var n := String(r[1])
			UiKit.mono_at(ci, Vector2(at.x + w - 62.0 * k - UiKit.mono_w(n, fs(11)), y + 13.0 * k), n, fs(11), UiKit.TEXT)
		UiKit.steps(ci, Vector2(at.x + w - 54.0 * k, y + 5.0 * k), readiness * 6.0, 6, UiKit.GOOD if readiness >= 1.0 else UiKit.ACCENT, 7.0 * k, 8.0 * k)
		UiKit.rule(ci, Vector2(at.x, y + 18.0 * k), Vector2(at.x + w, y + 18.0 * k), UiKit.LINE)
		y += 20.0 * k


## A readout: its label over its figure, the unit after it. Returns its width.
func part_readout(ci: CanvasItem, at: Vector2, label: String, figure: String, unit := "", size := 22.0, col := UiKit.TEXT) -> float:
	UiKit.caps_at(ci, at, label, fs(10), UiKit.FAINT)
	var w := UiKit.mono_at(ci, at + Vector2(0.0, (size + 6.0) * k), figure, fs(size), col)
	if unit != "":
		w += 5.0 * k + UiKit.caps_at(ci, at + Vector2(w + 5.0 * k, (size + 6.0) * k), unit, fs(10), UiKit.FAINT)
	return maxf(w, UiKit.caps_w(label, fs(10)))


## A dial, the one pattern for every round gauge: a hairline ring, ticks every
## `major` (figured every `figure_every` of them, divided by `per`), a red arc
## from `red_from` up, the needle in the accent, its reading in figures inside
## and its title in capitals underneath.
func part_dial(ci: CanvasItem, c: Vector2, r: float, value: float, most: float, major: float, title: String,
		reading := "", red_from := -1.0, figure_every := 1, per := 1.0) -> void:
	ci.draw_circle(c, r, UiKit.panel_shade(0.55))
	ci.draw_arc(c, r, 0.0, TAU, 64, UiKit.RULE2, 1.0, true)
	if red_from >= 0.0 and red_from < most:
		ci.draw_arc(c, r - 4.0 * k, deg_to_rad(DIAL_FROM + DIAL_SWEEP * red_from / most), deg_to_rad(DIAL_FROM + DIAL_SWEEP), 24, UiKit.BAD, 2.0 * k, true)
	var n := int(round(most / major))
	for i in n + 1:
		var deg := DIAL_FROM + DIAL_SWEEP * float(i) / float(n)
		var figured := i % maxi(figure_every, 1) == 0
		ci.draw_line(on_ring(c, r - (9.0 if figured else 5.0) * k, deg), on_ring(c, r - 1.0, deg), UiKit.TEXT if figured else UiKit.DIM, 1.0, true)
		if figured and r >= 34.0 * k:
			var text := UiKit.fmt_num(float(i) * major / per)
			mono_c(ci, on_ring(c, r - 20.0 * k, deg) + Vector2(0.0, 4.0 * k), text, fs(9), UiKit.DIM)
	part_needle(ci, c, r - 12.0 * k, DIAL_FROM + DIAL_SWEEP * clampf(value / most, 0.0, 1.0))
	if reading != "":
		mono_c(ci, c + Vector2(0.0, r * 0.58), reading, fs(13), UiKit.TEXT)
	caps_c(ci, c + Vector2(0.0, r + 16.0 * k), title, fs(10), UiKit.FAINT)


## A dial's needle, pointing `deg` (clockwise from +x).
func part_needle(ci: CanvasItem, c: Vector2, length: float, deg: float, col := UiKit.ACCENT) -> void:
	ci.draw_line(on_ring(c, length * -0.16, deg), on_ring(c, length, deg), col, 2.0 * k, true)
	ci.draw_circle(c, 3.0 * k, col)
	ci.draw_circle(c, 1.2 * k, UiKit.panel_shade(1.0))


## A warning lamp: a square step and its legend, dark until lit, then in the
## colour of what it means (UiKit.GOOD, WARN or BAD). Returns its width, so a
## row of them can be laid end to end.
func part_lamp(ci: CanvasItem, at: Vector2, legend: String, lit: bool, col := UiKit.WARN) -> float:
	var s := 8.0 * k
	ci.draw_rect(Rect2(at.x, at.y - s, s, s), col if lit else UiKit.RULE2, lit)
	return s + 5.0 * k + UiKit.caps_at(ci, Vector2(at.x + s + 5.0 * k, at.y), legend, fs(10), col if lit else UiKit.FAINT) + 14.0 * k


## A meter either side of its middle (helm, rudder, trim): hairline frame, the
## accent from the middle out to `value` (-1 to 1).
func part_centre_bar(ci: CanvasItem, r: Rect2, value: float, col := UiKit.ACCENT) -> void:
	ci.draw_rect(r, UiKit.RULE2, false, 1.0)
	var mid := r.position.x + r.size.x * 0.5
	var to := mid + clampf(value, -1.0, 1.0) * r.size.x * 0.5
	ci.draw_rect(Rect2(minf(mid, to), r.position.y, absf(to - mid), r.size.y), col)
	ci.draw_line(Vector2(mid, r.position.y - 2.0), Vector2(mid, r.end.y + 2.0), UiKit.TEXT, 1.0)


## Where a scope sits, bottom right, and how big it is.
func scope_at(size: Vector2) -> Vector2:
	return Vector2(size.x - (SIDE_W * 0.5 + 6.0) * k, size.y - (FOOT + 20.0) * k - scope_r(size))


func scope_r(_size: Vector2) -> float:
	return 112.0 * k


## A scope's tube: the dark glass, `rings` range rings, a rim ticked every 30
## degrees, its title over it on the left and the range it shows on the right.
## What's plotted on it is the family's, in PHOSPHOR.
func part_scope(ci: CanvasItem, c: Vector2, r: float, rings: int, title: String, reach := "") -> void:
	ci.draw_circle(c, r, TUBE)
	for i in range(1, rings + 1):
		ci.draw_arc(c, r * float(i) / float(rings), 0.0, TAU, 64, UiKit.fa(PHOSPHOR, 0.9 if i == rings else 0.22), 1.0, true)
	for deg in range(0, 360, 30):
		ci.draw_line(on_ring(c, r, deg), on_ring(c, r + (6.0 if deg % 90 == 0 else 3.0) * k, deg), UiKit.fa(PHOSPHOR, 0.7), 1.0, true)
	UiKit.caps_at(ci, Vector2(c.x - r, c.y - r - 10.0 * k), title, fs(10), UiKit.FAINT)
	if reach != "":
		UiKit.mono_at(ci, Vector2(c.x + r - UiKit.mono_w(reach, fs(10)), c.y - r - 10.0 * k), reach, fs(10), UiKit.DIM)


## The trace going round a scope: a line at `deg` (clockwise from up) with its
## afterglow fading behind it.
func part_sweep(ci: CanvasItem, c: Vector2, r: float, deg: float) -> void:
	for i in 14:
		ci.draw_line(c, on_ring(c, r, deg - 90.0 - float(i) * 1.6), UiKit.fa(PHOSPHOR, 0.5 * (1.0 - float(i) / 14.0)), 2.0, true)


## A sight's eyepiece: everything outside the round picture blacked out, and
## the hairline where the glass meets the tube.
func part_eyepiece(ci: CanvasItem, size: Vector2, c: Vector2, r: float) -> void:
	var far := size.length()
	var pts := PackedVector2Array()
	pts.resize(4)
	for i in 48:
		var a0 := TAU * float(i) / 48.0
		var a1 := TAU * float(i + 1) / 48.0
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		pts[0] = c + d0 * r
		pts[1] = c + d0 * far
		pts[2] = c + d1 * far
		pts[3] = c + d1 * r
		ci.draw_colored_polygon(pts, EYEPIECE)
	ci.draw_arc(c, r, 0.0, TAU, 96, UiKit.RULE2, 2.0 * k, true)


## A sensor screen's frame (a weapon station, a drone's feed): scrims top and
## bottom for its text to sit on, and nothing boxed.
func part_screen(ci: CanvasItem, size: Vector2) -> void:
	var ink := UiKit.panel_shade(0.8)
	var none := UiKit.fa(ink, 0.0)
	var h := 70.0 * k
	ci.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, h), Vector2(0, h)]), PackedColorArray([ink, ink, none, none]))
	part_scrim(ci, size, 150.0 * k, 0.8)


## The magnification in use, as the three fields of a sight: the one in use
## filled with the accent (a row of segments, as the menus' choices are).
func part_fields(ci: CanvasItem, at: Vector2, names: Array) -> void:
	var x := at.x
	for i in names.size():
		var t := String(names[i])
		var w := UiKit.mono_w(t, fs(10)) + 10.0 * k
		var r := Rect2(x, at.y - 12.0 * k, w, 16.0 * k)
		var on := i == view.zoom_i
		ci.draw_rect(r, UiKit.ACCENT if on else UiKit.RULE2, on)
		UiKit.mono_at(ci, Vector2(x + 5.0 * k, at.y), t, fs(10), UiKit.ON_ACCENT if on else UiKit.DIM, not on)
		x += w + 4.0 * k


# --- the dashboard in front of him ----------------------------------------------------------
#
# In a seat with a modelled cab (VehicleInterior) the instruments are on the
# dashboard, not on the glass: the cab asks for each of its panels as a picture.
# They're drawn as the things themselves (a black face, white figures, a painted
# needle), not in the interface's colours.

const FACE := Color(0.012, 0.013, 0.014)
const FIGURE := Color(0.86, 0.87, 0.8)
const NEEDLE := Color(1.0, 0.38, 0.12)
const BEZEL := Color(0.17, 0.17, 0.165)


## Whether he sits in a modelled cab, its dials in front of him.
func in_cab() -> bool:
	return view != null and view.interior != null and view.view_name() == PilotView.SEAT


## Draws panel `screen` of the cab's dashboard over all of `size`. A family
## whose instruments read more than this overrides `panel_readings` or this.
func draw_panel(ci: CanvasItem, size: Vector2, _screen: int) -> void:
	var glass := k
	var r := panel_readings()
	part_dashboard(ci, size, r["big"], r["small"], r["figures"], r["lamps"])
	k = glass


## What the dashboard shows. big and small: its dials, each [value, most,
## division, title, figured every how many divisions, what a figure is divided
## by, red from (-1 none)]; figures: [label, text]; lamps: [legend, lit, colour].
func panel_readings() -> Dictionary:
	var hp := hull_frac()
	var most := maxf(40.0, ceilf(float(v.vdef.get("speed", 10.0)) * 3.6 * 1.25 / 20.0) * 20.0)
	return {"big": [[kmh(), most, 10.0, "km/h", 2, 1.0, -1.0], [engine_rpm(), 3000.0, 250.0, "rpm x100", 2, 100.0, 2600.0]],
		"small": small_dials(), "figures": [["gear", "R" if reversing() else "D"], ["heading", "%03d" % (int(round(heading())) % 360)]],
		"lamps": [["engine", hp <= 0.5, UiKit.WARN], ["fire", hp <= 0.25, UiKit.BAD],
			["brake", view.pilot.controls.has(PilotInput.BRAKE), UiKit.BAD], ["lights", v.world.dark, UiKit.GOOD]]}


## The revs, where a family doesn't work out its own: up with her speed and his foot.
func engine_rpm() -> float:
	var frac := clampf(absf(v.speed) / maxf(float(v.vdef.get("speed", 10.0)), 1.0), 0.0, 1.0)
	return 750.0 + frac * 1300.0 + absf(view.pilot.controls.throttle) * 350.0


## The three little gauges every engine has: fuel, how hot she is (a hurt
## engine runs hot), and her oil or battery.
func small_dials() -> Array:
	var hp := hull_frac()
	return [[0.72, 1.0, 0.25, "fuel", 9, 1.0, -1.0], [clampf(0.44 + (1.0 - hp) * 0.5, 0.0, 1.0), 1.0, 0.25, "temp", 9, 1.0, 0.84],
		[0.6 if hp > 0.25 else 0.15, 1.0, 0.25, "oil", 9, 1.0, -1.0]]


## A dashboard: two big dials with the figures between them and the small ones
## and the lamps below; on a panel much wider than it's tall, all in a row.
func part_dashboard(ci: CanvasItem, size: Vector2, big: Array, small: Array, figures: Array, lamps: Array) -> void:
	k = size.y / 300.0
	ci.draw_rect(Rect2(Vector2.ZERO, size), FACE)
	var row := size.x > size.y * 2.2
	if row:
		k = size.y / 170.0
	var y := size.y * (0.5 if row else 0.35)
	var r := size.y * (0.43 if row else 0.3)
	for i in big.size():
		part_gauge(ci, Vector2(size.x * (0.35 + 0.3 * i if row else 0.25 + 0.5 * i), y), r, big[i])
	for i in small.size():
		var at := Vector2(size.x * (0.13 + 0.185 * i), size.y * 0.81)
		if row:
			at = Vector2(size.x * [0.12, 0.88, 0.88][i], size.y * [0.5, 0.27, 0.74][i])
		part_gauge(ci, at, size.y * ((0.3 if i == 0 else 0.2) if row else 0.14), small[i])
	if not row:
		for i in figures.size():
			var fy := size.y * (0.2 + 0.2 * i)
			caps_c(ci, Vector2(size.x * 0.5, fy), String(figures[i][0]), fs(10), UiKit.fa(FIGURE, 0.6))
			mono_c(ci, Vector2(size.x * 0.5, fy + 25.0 * k), String(figures[i][1]), fs(23), FIGURE)
	for i in lamps.size():
		var at := Vector2(size.x * 0.5, size.y * (0.2 + 0.17 * i)) if row else Vector2(size.x * (0.66 + 0.2 * (i % 2)), size.y * (0.75 + 0.12 * (i / 2)))
		var lit := bool(lamps[i][1])
		var col: Color = lamps[i][2]
		ci.draw_circle(at, 5.0 * k, col if lit else UiKit.fa(col.darkened(0.8), 1.0))
		ci.draw_arc(at, 6.5 * k, 0.0, TAU, 20, BEZEL, 2.0 * k, true)
		if row:
			continue
		UiKit.caps_at(ci, at + Vector2(12.0, 4.0) * k, String(lamps[i][0]), fs(9), col if lit else UiKit.fa(FIGURE, 0.5))


## One round instrument, `d` as `panel_readings` gives them.
func part_gauge(ci: CanvasItem, c: Vector2, r: float, d: Array) -> void:
	var most := float(d[1])
	var n := int(round(most / float(d[2])))
	var every := int(d[4])
	ci.draw_circle(c, r, BEZEL)
	ci.draw_circle(c, r * 0.94, FACE)
	var red := float(d[6])
	if red >= 0.0 and red < most:
		ci.draw_arc(c, r * 0.86, deg_to_rad(DIAL_FROM + DIAL_SWEEP * red / most), deg_to_rad(DIAL_FROM + DIAL_SWEEP), 24, UiKit.BAD, r * 0.05, true)
	for i in n + 1:
		var deg := DIAL_FROM + DIAL_SWEEP * float(i) / float(n)
		var figured := i % every == 0
		ci.draw_line(on_ring(c, r * (0.76 if figured else 0.82), deg), on_ring(c, r * 0.9, deg), FIGURE, maxf(1.0, r * (0.03 if figured else 0.015)), true)
		if figured and every < 9:
			mono_c(ci, on_ring(c, r * 0.6, deg) + Vector2(0.0, r * 0.06), UiKit.fmt_num(float(i) * float(d[2]) / float(d[5])), maxi(8, int(r * 0.17)), FIGURE)
	caps_c(ci, c + Vector2(0.0, r * (0.42 if every < 9 else 0.62)), String(d[3]), maxi(8, int(r * (0.13 if every < 9 else 0.28))), UiKit.fa(FIGURE, 0.75))
	var at := DIAL_FROM + DIAL_SWEEP * clampf(float(d[0]) / most, 0.0, 1.0)
	ci.draw_line(on_ring(c, r * -0.15, at), on_ring(c, r * 0.8, at), NEEDLE, maxf(2.0, r * 0.045), true)
	ci.draw_circle(c, r * 0.1, BEZEL)


## Behind the words in the bottom left corner, when there's no console along
## the foot for them to stand on.
func part_corner(ci: CanvasItem, size: Vector2) -> void:
	var ink := UiKit.panel_shade(0.72)
	var none := UiKit.fa(ink, 0.0)
	var top := ident_top(size) - 40.0 * k
	var w := SIDE_W * 1.35 * k
	ci.draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(w, size.y), Vector2(0, size.y)]), PackedColorArray([none, none, ink]))


# --- the controls card --------------------------------------------------------------------

## Every key she answers to, for the controls card: [[group, [[action, what it
## does], ...]], ...]. An action starting "@" is not a key but what is
## written in its place ("@mouse").
func controls() -> Array:
	var d := v.vdef
	var out := []
	if v.is_heli():
		out.append(["flying", [["@mouse", "look: the nose follows"], ["fly_fwd", "forward"], ["fly_back", "back"],
			["fly_left", "slide left"], ["fly_right", "slide right"], ["fly_up", "climb"], ["fly_down", "descend"],
			["fly_turn_left", "turn left"], ["fly_turn_right", "turn right"], ["fly_free_look", "free look"],
			["fly_hover", "hover hold"]]])
	else:
		var boat := v.is_boat()
		out.append(["driving", [["drive_fwd", "engines ahead" if boat else "accelerate"],
			["drive_back", "astern" if boat else "brake, reverse"], ["drive_left", "helm to port" if boat else "steer left"],
			["drive_right", "helm to starboard" if boat else "steer right"], ["drive_brake", "brake" if boat else "handbrake"]]])
	var arms := []
	if PilotView.armed(v):
		arms.append(["@mouse", "lay the sight"])
		var main := "fire"
		if d.has("art"):
			main = "fire for effect"
		elif bool(d.get("cannon", false)):
			main = "main gun"
		elif String(d.get("mg", "")) != "":
			main = "machine gun"
		if main != "fire" or d.has("art"):
			arms.append(["pilot_fire", main])
		if v.base() == "attack_heli" and int(d.get("rockets", 0)) > 0:
			arms.append(["pilot_fire2", "rockets"])
		elif bool(d.get("cannon", false)) and String(d.get("mg", "")) != "":
			arms.append(["pilot_fire2", "coaxial gun"])
		if d.has("atgm") or d.has("sam"):
			arms.append(["pilot_missile", "missile"])
		arms.append(["pilot_zoom", "sight zoom"])
	if int(d.get("armor", 0)) >= 1 and not v.is_heli():
		arms.append(["pilot_smoke", "smoke"])
	if not arms.is_empty():
		out.append(["weapons", arms])
	out.append(["view and seat", [["pilot_view", "next view"], ["pilot_mark", "mark for your side"], ["@wheel", "zoom, or camera distance"],
		["pilot_exit", "get out" if view.pilot.body != null else "hand back"], ["help", "this card"]]])
	return out


## The card itself: a panel over the middle of the glass, a column for each
## group of keys, in Signal's manner (corner ticks, caps, keys as caps).
func part_card(ci: CanvasItem, size: Vector2, title: String, groups: Array) -> void:
	var row_h := 24.0 * k
	var col_w := 270.0 * k
	var pad := 26.0 * k
	var rows := 0
	for g: Array in groups:
		rows = maxi(rows, (g[1] as Array).size())
	var w := col_w * groups.size() + pad * 2.0
	var h := 86.0 * k + rows * row_h + pad
	var box := Rect2(((size - Vector2(w, h)) * 0.5).round(), Vector2(w, h).round())
	ci.draw_rect(Rect2(Vector2.ZERO, size), UiKit.panel_shade(0.35))
	ci.draw_rect(box, UiKit.panel_shade(0.92))
	UiKit.ticks(ci, box, UiKit.ACCENT, 12.0 * k)
	UiKit.caps_at(ci, box.position + Vector2(pad, pad + 6.0 * k), "controls", fs(11), UiKit.FAINT)
	UiKit.caps_at(ci, box.position + Vector2(pad, pad + 26.0 * k), title, fs(17), UiKit.TEXT)
	var close := Keys.label("help")
	var cw := UiKit.mono_w(close, 10) + 8.0 + 6.0 + UiKit.caps_w("close", 10)
	var cx := box.end.x - pad - cw
	cx += UiKit.key(ci, Vector2(cx, box.position.y + pad - 5.0 * k), close) + 6.0
	UiKit.caps_at(ci, Vector2(cx, box.position.y + pad + 6.0 * k), "close", 10, UiKit.DIM)
	var top := box.position.y + 76.0 * k
	UiKit.rule(ci, Vector2(box.position.x + pad, top - 10.0 * k), Vector2(box.end.x - pad, top - 10.0 * k), UiKit.RULE2)
	for i in groups.size():
		var g: Array = groups[i]
		var x := box.position.x + pad + i * col_w
		UiKit.caps_at(ci, Vector2(x, top + 6.0 * k), String(g[0]), fs(10), UiKit.ACCENT)
		# (the keys in a column as wide as the widest of them, what they do after)
		var caps: Array[String] = []
		var widest := 0.0
		for row: Array in g[1]:
			var id := String(row[0])
			var cap := id.substr(1).to_upper() if id.begins_with("@") else Keys.label(id)
			caps.append(cap if cap != "" else "-")
			widest = maxf(widest, UiKit.mono_w(caps[-1], 10) + 8.0)
		var y := top + 14.0 * k
		for j in caps.size():
			y += row_h
			UiKit.key(ci, Vector2(x, y - 13.0 * k), caps[j])
			UiKit.caps_at(ci, Vector2(x + widest + 12.0 * k, y), String(g[1][j][1]), fs(11), UiKit.TEXT)


## What the glass says over everything else when it matters: the rotor still
## coming up to speed (she won't lift till it's there).
func draw_notices(ci: CanvasItem, size: Vector2) -> void:
	if v.is_heli() and v.rotor_rpm < 0.999:
		var at := Vector2(size.x * 0.5, size.y * 0.5 - 96.0 * k)
		caps_c(ci, at, "rotor spooling up", fs(14), UiKit.WARN)
		var bar := Rect2(at.x - 80.0 * k, at.y + 10.0 * k, 160.0 * k, 4.0 * k)
		ci.draw_rect(bar, UiKit.RULE2, false, 1.0)
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(v.rotor_rpm, 0.0, 1.0), bar.size.y)), UiKit.WARN)
		mono_c(ci, at + Vector2(0.0, 30.0 * k), "%d%%" % int(v.rotor_rpm * 100.0), fs(11), UiKit.DIM)


# --- the plain set ------------------------------------------------------------------------

## Everything on the glass. A family's HUD overrides this.
func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	draw_sight(ci, size)
	part_heading(ci, size)
	part_ident(ci, size, String(view.view_name()))
	part_keys(ci, size)


## The sight's mark at the middle of the glass, the gun's wherever the gun
## has got to, and a box on whatever the missile sight has hold of.
func draw_sight(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var col := UiKit.TEXT
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 4.0, c + d * 14.0, SHADE, 3.0)
		ci.draw_line(c + d * 5.0, c + d * 13.0, col, 1.5)
	if PilotView.armed(v):
		var g := gun_point()
		if g.is_finite():
			ci.draw_arc(g, 9.0, 0.0, TAU, 24, UiKit.ACCENT, 1.0)
			if g.distance_to(c) > 14.0:
				ci.draw_line(c + (g - c).normalized() * 14.0, g - (g - c).normalized() * 9.0, UiKit.fa(UiKit.ACCENT, 0.4), 1.0)
	var lock: Entity = v.world.entities.get(int(tele().lock))
	if lock != null and not lock.gone:
		var p := project(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(16, 16), Vector2(32, 32)), UiKit.BAD, 8.0, 0.0)


## A strip of the compass centred on `at`, `width` px across, with the hull's
## heading under the lubber line and the sight's bearing marked on it.
func draw_heading_tape(ci: CanvasItem, at: Vector2, width: float) -> void:
	var hdg := heading()
	var px := width / 90.0  # 90 degrees across the strip
	UiKit.rule(ci, at + Vector2(-width * 0.5, 0), at + Vector2(width * 0.5, 0), UiKit.RULE2)
	var first := int(floor((hdg - 45.0) / 5.0)) * 5
	for deg in range(first, first + 95, 5):
		var x := at.x + (deg - hdg) * px
		if absf(x - at.x) > width * 0.5:
			continue
		var major := posmod(deg, 15) == 0
		ci.draw_line(Vector2(x, at.y), Vector2(x, at.y - (8.0 if major else 4.0) * k), UiKit.DIM, 1.0)
		if major:
			var d := posmod(deg, 360)
			var label: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(d, "%03d" % d)
			mono_c(ci, Vector2(x, at.y - 12.0 * k), label, fs(10), UiKit.DIM)
	ci.draw_line(at + Vector2(0, 2), at + Vector2(0, 10.0 * k), UiKit.TEXT, 1.0)
	var text := "%03d" % int(round(hdg)) if int(round(hdg)) < 360 else "000"
	mono_c(ci, at + Vector2(0.0, 26.0 * k), text, fs(13), UiKit.TEXT)
	var off := wrapf(sight_bearing() - hdg, -180.0, 180.0)
	if absf(off) <= 45.0:
		var sx := at.x + off * px
		ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, at.y + 2), Vector2(sx - 4.0 * k, at.y + 9.0 * k), Vector2(sx + 4.0 * k, at.y + 9.0 * k)]), UiKit.ACCENT)


## The keys he's most likely to want, across the foot of the glass.
func draw_keys(ci: CanvasItem, at: Vector2) -> void:
	var keys := [["pilot_view", "view"], ["pilot_exit", "get out" if view.pilot.body != null else "hand back"], ["help", "controls"]]
	if view.view_name() == PilotView.SIGHT:
		keys.push_front(["pilot_zoom", "zoom"])
	if v.is_heli():
		keys.push_front(["fly_hover", "hover hold"])
	var total := 0.0
	for key: Array in keys:
		total += UiKit.mono_w(Keys.label(String(key[0])), 10) + 8.0 + 6.0 + UiKit.caps_w(String(key[1]), 10) + 18.0
	var x := at.x - total * 0.5
	for key: Array in keys:
		x += UiKit.key(ci, Vector2(x, at.y - 11.0), Keys.label(String(key[0]))) + 6.0
		x += UiKit.caps_at(ci, Vector2(x, at.y), String(key[1]), 10, UiKit.DIM) + 18.0


## Where a line from `from` along `dir` first meets the ground, out to `reach`
## (INF if it doesn't): walked in steps that lengthen with the distance, then
## pinned down by halving.
func _ground_hit(from: Vector3, dir: Vector3, reach: float) -> Vector3:
	var w := v.world
	var t := 0.0
	var step := 3.0
	while t < reach:
		var nt := minf(t + step, reach)
		var p := from + dir * nt
		if p.y <= w.ground_y(p):
			var lo := t
			var hi := nt
			for i in 6:
				var m := (lo + hi) * 0.5
				var q := from + dir * m
				if q.y <= w.ground_y(q):
					hi = m
				else:
					lo = m
			return from + dir * hi
		t = nt
		step = maxf(3.0, t * 0.04)
	return Vector3.INF
