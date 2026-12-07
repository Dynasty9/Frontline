extends PilotHud
## What the driver and gunner of a car or truck have in front of them.
##
## From the seat: the dial cluster a military vehicle carries. Scout cars,
## MRAPs and gun trucks get a tachometer, speedometer, fuel, temperature and
## volts, the gear and a row of lamps; trucks, vans and supply haulers get the
## plainer set a lorry has (speed, fuel, temperature, brake air).
##
## Through the sight: whatever the weapon itself is aimed with. A pintle gun
## has a ring and post (a reflex window on the lighter guns); a remote weapon
## station shows its screen; a missile launcher its tracking sight with the
## gate that closes on what it has hold of; a recoilless rifle its telescope.
##
## The game has no fuel, engine speed or belt count, so those are worked out
## here: fuel stands steady, the engine's speed follows the road speed and the
## driver's foot through the gears, a hurt vehicle runs hot and lights its
## lamps, and the belt counts down as the trigger is held.

# an instrument's own colours (the dials are painted, not themed)
const FACE := Color(0.035, 0.04, 0.036, 0.94)
const PANEL_INK := Color(0.07, 0.075, 0.066, 0.9)
const BEZEL := Color(0.3, 0.31, 0.28)
const MARK := Color(0.86, 0.87, 0.8)
const MARK_DIM := Color(0.86, 0.87, 0.8, 0.45)
const NEEDLE := Color(0.96, 0.4, 0.16)
const REDLINE := Color(0.86, 0.22, 0.16)
const LAMP_OFF := Color(0.16, 0.17, 0.155)
const LAMP_GREEN := Color(0.4, 0.92, 0.45)
const LAMP_AMBER := Color(1.0, 0.72, 0.22)
const LAMP_RED := Color(1.0, 0.3, 0.22)
const STEEL := Color(0.06, 0.062, 0.058, 0.95)
const STEEL_EDGE := Color(0.42, 0.43, 0.4, 0.8)
const REFLEX := Color(1.0, 0.27, 0.2)
const SCREEN := Color(0.62, 0.96, 0.68)  # a weapon station's symbology
const SCREEN_DIM := Color(0.62, 0.96, 0.68, 0.5)
const SCOPE_BLACK := Color(0.0, 0.0, 0.0, 0.96)
const GLASS := Color(0.95, 0.93, 0.8)  # a telescope's etched lines

const DIAL_FROM := 2.35619  # 135 degrees: a dial's sweep: lower left, over the top, to lower right
const DIAL_TO := 7.06858  # 405
const IDLE_RPM := 750.0
const FUEL := 0.72

var _rpm := IDLE_RPM
var _clock := 0.0
var _belt := -1.0
var _range := -1.0
var _range_in := 0


func _process(dt: float) -> void:
	super(dt)
	if v == null or not is_instance_valid(v) or view == null:
		return
	_clock += dt
	_rpm = lerpf(_rpm, _rpm_wanted(), clampf(dt * 5.0, 0.0, 1.0))
	var mg := String(v.vdef.get("mg", ""))
	if mg != "":
		var w: Dictionary = Defs.WEAPONS[mg]
		if _belt < 0.0:
			_belt = float(w.get("mag", 100))
		var trigger := PilotInput.FIRE2 if bool(v.vdef.get("cannon", false)) else PilotInput.FIRE
		if view.pilot.controls.has(trigger):
			_belt -= dt / maxf(float(w.get("interval", 0.1)), 0.01)
			if _belt < 0.0:
				# (the next box goes on)
				_belt = float(w.get("mag", 100))


# --- what she is ---------------------------------------------------------------------------

## A lorry's plain panel rather than a fighting vehicle's cluster.
func plain() -> bool:
	return v.base() in ["util", "supply"] or v.vkind == "quadbike"


## What her weapon is aimed with: "" (unarmed), "launcher", "telescope" (a
## recoilless rifle), "station" (a remote weapon station), "reflex" or "ring".
func sight_kind() -> String:
	var d := v.vdef
	if OS.has_environment("FL_DEBUG_PILOT_SIGHT"):
		# (to look at a sight on a vehicle that doesn't carry it)
		return OS.get_environment("FL_DEBUG_PILOT_SIGHT")
	if d.has("atgm"):
		return "launcher"
	if bool(d.get("cannon", false)):
		return "telescope"
	var mg := String(d.get("mg", ""))
	if mg == "":
		return ""
	if "RCWS" in String(d.get("pattern", "")) or "RCWS" in String(d.get("name", "")):
		return "station"
	return "reflex" if mg in ["lmg", "mmg", "minigun"] else "ring"


func _hp() -> float:
	var t := tele()
	return float(t.hp) if float(t.hp) > 0.0 else v.health_frac()


func _gears() -> int:
	return 6 if plain() else 4


func _speed_frac() -> float:
	return clampf(absf(v.speed) / maxf(float(v.vdef.get("speed", 10.0)), 0.1), 0.0, 1.0)


## The gear she'd be in: 0 standing, -1 backing, else 1 up to her top gear.
func gear() -> int:
	if reversing():
		return -1
	if absf(v.speed) < 0.2 and absf(view.pilot.controls.throttle) < 0.05:
		return 0
	return clampi(int(_speed_frac() * 0.999 * _gears()) + 1, 1, _gears())


## The engine's speed for the road speed and the driver's foot: it climbs
## through each gear and drops back at the change, and a foot hard down holds
## it higher.
func _rpm_wanted() -> float:
	var foot := absf(view.pilot.controls.throttle)
	var g := gear()
	if g == 0:
		return IDLE_RPM
	var through := _speed_frac() * 2.2 if g < 0 else fposmod(_speed_frac() * 0.999 * _gears(), 1.0)
	return lerpf(1150.0, 2450.0, clampf(through, 0.0, 1.0)) + foot * 520.0


## How hot she runs (0 cold, 1 boiling): a hurt engine runs hot.
func _temp() -> float:
	return clampf(0.46 + (1.0 - _hp()) * 0.5 + (_rpm - 2000.0) / 9000.0, 0.0, 1.0)


func _speed_top() -> float:
	return maxf(40.0, ceilf(float(v.vdef.get("speed", 10.0)) * 3.6 * 1.25 / 20.0) * 20.0)


# --- the glass ------------------------------------------------------------------------------

func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	var k := clampf(size.y / 900.0, 0.7, 2.0)
	match view.view_name():
		PilotView.SEAT:
			draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
			_cluster(ci, size, k * 1.2)
		PilotView.SIGHT:
			match sight_kind():
				"station":
					_station(ci, size, k)
				"launcher":
					_launcher(ci, size, k)
				"telescope":
					_telescope(ci, size, k)
				"reflex":
					_reflex(ci, size, k)
				_:
					_ring(ci, size, k)
		_:
			# head out of the hatch, or standing behind her: only what he'd
			# carry in his head
			draw_sight(ci, size)
			draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
			draw_status(ci, Vector2(28.0, size.y - 118.0))
			draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


# --- the dial cluster ---------------------------------------------------------------------

func _cluster(ci: CanvasItem, size: Vector2, k: float) -> void:
	var simple := plain()
	var w := (590.0 if simple else 800.0) * k
	var h := 178.0 * k
	var r := Rect2(size.x * 0.5 - w * 0.5, size.y - 40.0 - h, w, h)
	# the panel: a pressed-steel binnacle, cut away at the top corners
	var cut := 26.0 * k
	ci.draw_colored_polygon(PackedVector2Array([
		r.position + Vector2(cut, 0), Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut),
		r.end, Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)]), PANEL_INK)
	ci.draw_polyline(PackedVector2Array([
		Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut), r.position + Vector2(cut, 0),
		Vector2(r.end.x - cut, r.position.y), Vector2(r.end.x, r.position.y + cut), r.end]), UiKit.RULE2, 1.0)
	var cy := r.position.y + h * 0.5 + 4.0 * k
	var big := 68.0 * k
	var small := 36.0 * k
	var hp := _hp()
	if simple:
		var c := Vector2(r.position.x + 110.0 * k, cy)
		_dial(ci, c, big, kmh() / _speed_top(), _speed_top(), 10.0, 2, "km/h", -1.0, k)
		_small(ci, Vector2(r.position.x + 232.0 * k, cy), small, FUEL, "FUEL", "E", "F", 0.12, false, k)
		_small(ci, Vector2(r.position.x + 322.0 * k, cy), small, _temp(), "TEMP", "C", "H", 0.84, true, k)
		# a lorry's brakes are air: the tank sags a little each time they go on
		var air := 0.82 - (0.12 if view.pilot.controls.has(PilotInput.BRAKE) else 0.0)
		_small(ci, Vector2(r.position.x + 412.0 * k, cy), small, air, "AIR", "0", "10", 0.35, false, k)
		var lx := r.position.x + 476.0 * k
		_gear_box(ci, Vector2(lx, r.position.y + 16.0 * k), k)
		_lamp(ci, Vector2(lx, r.position.y + 82.0 * k), "B/O", LAMP_GREEN, v.world.dark, k, 96.0)
		_lamp(ci, Vector2(lx, r.position.y + 108.0 * k), "BRAKE", LAMP_RED, view.pilot.controls.has(PilotInput.BRAKE), k, 96.0)
		_lamp(ci, Vector2(lx, r.position.y + 134.0 * k), "ENG", LAMP_RED if hp <= 0.25 else LAMP_AMBER, hp <= 0.5, k, 96.0)
	else:
		_dial(ci, Vector2(r.position.x + 110.0 * k, cy), big, _rpm / 4000.0, 4.0, 0.5, 2, "rpm x1000", 3.2 / 4.0, k)
		_dial(ci, Vector2(r.position.x + 270.0 * k, cy), big, kmh() / _speed_top(), _speed_top(), 10.0, 2, "km/h", -1.0, k)
		_small(ci, Vector2(r.position.x + 396.0 * k, cy - 40.0 * k), small, FUEL, "FUEL", "E", "F", 0.12, false, k)
		_small(ci, Vector2(r.position.x + 486.0 * k, cy - 40.0 * k), small, _temp(), "TEMP", "C", "H", 0.84, true, k)
		_small(ci, Vector2(r.position.x + 576.0 * k, cy - 40.0 * k), small, 0.62 if hp > 0.25 else 0.4, "VOLTS", "18", "30", 0.3, false, k)
		# the lamps, in a row under the small gauges
		var ly := r.end.y - 44.0 * k
		var lx := r.position.x + 362.0 * k
		var flash := fmod(_clock, 0.8) < 0.45
		var lamps := [
			["B/O", LAMP_GREEN, v.world.dark],
			["BRAKE", LAMP_RED, view.pilot.controls.has(PilotInput.BRAKE)],
			["ENG", LAMP_AMBER, hp <= 0.5],
			["OIL", LAMP_RED, hp <= 0.25],
			["TEMP", LAMP_RED, _temp() >= 0.84],
			["WARN", LAMP_RED, hp <= 0.25 and flash],
		]
		for l: Array in lamps:
			_lamp(ci, Vector2(lx, ly), String(l[0]), l[1], bool(l[2]), k)
			lx += 43.0 * k
		_gear_box(ci, Vector2(r.position.x + 640.0 * k, r.position.y + 26.0 * k), k)
		# and what the gun is doing, for the man who has to drive to it
		var ready := _weapon_ready()
		if ready >= 0.0:
			_lamp(ci, Vector2(r.position.x + 640.0 * k, r.position.y + 100.0 * k), "GUN", LAMP_GREEN if ready >= 1.0 else LAMP_AMBER, true, k, 96.0)
		UiKit.caps_at(ci, Vector2(r.position.x + 640.0 * k, r.end.y - 14.0 * k), v.display_name(), int(11.0 * k), UiKit.FAINT, false)


## Her main weapon's readiness (0..1), or -1 unarmed.
func _weapon_ready() -> float:
	var t := tele()
	var d := v.vdef
	if d.has("atgm"):
		return float(t.atgm_ready) if int(t.atgm) > 0 else 0.0
	if bool(d.get("cannon", false)):
		return float(t.cannon)
	if String(d.get("mg", "")) != "":
		return float(t.mg)
	return -1.0


## A round dial: `frac` of the way round its sweep, numbered to `top` with a
## tick every `step` (a number every `every` ticks), red from `red` on.
func _dial(ci: CanvasItem, c: Vector2, r: float, frac: float, top: float, step: float, every: int, unit: String, red: float, k: float) -> void:
	ci.draw_circle(c, r, FACE)
	ci.draw_arc(c, r, 0.0, TAU, 48, BEZEL, 2.0 * k, true)
	if red >= 0.0:
		ci.draw_arc(c, r - 5.0 * k, lerpf(DIAL_FROM, DIAL_TO, red), DIAL_TO, 16, REDLINE, 3.0 * k, true)
	var n := int(round(top / step))
	var size := int(10.0 * k)
	for i in n + 1:
		var a := lerpf(DIAL_FROM, DIAL_TO, float(i) / n)
		var dir := Vector2(cos(a), sin(a))
		var major := i % every == 0
		ci.draw_line(c + dir * (r - 3.0 * k), c + dir * (r - (11.0 if major else 7.0) * k), MARK if major else MARK_DIM, (1.5 if major else 1.0) * k)
		if major:
			var label := "%d" % int(round(i * step))
			var at := c + dir * (r - 22.0 * k)
			UiKit.mono_at(ci, at + Vector2(-UiKit.mono_w(label, size) * 0.5, size * 0.36), label, size, MARK, false)
	UiKit.caps_at(ci, c + Vector2(-UiKit.caps_w(unit, int(9.0 * k)) * 0.5, r * 0.52), unit, int(9.0 * k), MARK_DIM, false)
	_needle(ci, c, r - 12.0 * k, lerpf(DIAL_FROM, DIAL_TO, clampf(frac, 0.0, 1.04)), k)


func _needle(ci: CanvasItem, c: Vector2, length: float, a: float, k: float) -> void:
	var dir := Vector2(cos(a), sin(a))
	ci.draw_line(c - dir * (length * 0.16), c + dir * length, NEEDLE, 2.0 * k, true)
	ci.draw_circle(c, 4.0 * k, BEZEL)


## A small gauge with a quarter-turn sweep across its top: `frac` between the
## two end marks, a red band at the low end (or the high one).
func _small(ci: CanvasItem, c: Vector2, r: float, frac: float, title: String, lo: String, hi: String, band: float, band_high: bool, k: float) -> void:
	var from := deg_to_rad(210.0)
	var to := deg_to_rad(330.0)
	ci.draw_circle(c, r, FACE)
	ci.draw_arc(c, r, 0.0, TAU, 32, BEZEL, 1.5 * k, true)
	if band_high:
		ci.draw_arc(c, r - 4.0 * k, lerpf(from, to, band), to, 8, REDLINE, 2.5 * k, true)
	else:
		ci.draw_arc(c, r - 4.0 * k, from, lerpf(from, to, band), 8, REDLINE, 2.5 * k, true)
	for i in 5:
		var a := lerpf(from, to, i / 4.0)
		var dir := Vector2(cos(a), sin(a))
		ci.draw_line(c + dir * (r - 3.0 * k), c + dir * (r - (9.0 if i % 2 == 0 else 6.0) * k), MARK, 1.0 * k)
	var size := int(8.0 * k)
	UiKit.mono_at(ci, c + Vector2(-r * 0.62, -r * 0.02), lo, size, MARK_DIM, false)
	UiKit.mono_at(ci, c + Vector2(r * 0.62 - UiKit.mono_w(hi, size), -r * 0.02), hi, size, MARK_DIM, false)
	UiKit.caps_at(ci, c + Vector2(-UiKit.caps_w(title, size) * 0.5, r * 0.62), title, size, MARK, false)
	var pivot := c + Vector2(0, r * 0.3)
	_needle(ci, pivot, r * 0.95, lerpf(deg_to_rad(222.0), deg_to_rad(318.0), clampf(frac, 0.0, 1.0)), k)


## A lamp with its legend: lit in its colour, or dark.
func _lamp(ci: CanvasItem, at: Vector2, legend: String, col: Color, lit: bool, k: float, width := 38.0) -> void:
	var r := Rect2(at, Vector2(width * k, 20.0 * k))
	ci.draw_rect(r, UiKit.fa(col, 0.9) if lit else LAMP_OFF)
	ci.draw_rect(r, BEZEL, false, 1.0)
	var size := int(9.0 * k)
	UiKit.caps_at(ci, Vector2(r.position.x + (r.size.x - UiKit.caps_w(legend, size)) * 0.5, r.end.y - 6.0 * k), legend, size, UiKit.ON_ACCENT if lit else MARK_DIM, false)


## The gear in its window.
func _gear_box(ci: CanvasItem, at: Vector2, k: float) -> void:
	var r := Rect2(at, Vector2(96.0 * k, 56.0 * k))
	ci.draw_rect(r, FACE)
	ci.draw_rect(r, BEZEL, false, 1.0)
	UiKit.caps_at(ci, at + Vector2(7.0 * k, 14.0 * k), "gear", int(9.0 * k), MARK_DIM, false)
	var g := gear()
	var text := "R" if g < 0 else ("N" if g == 0 else "D%d" % g)
	var size := int(28.0 * k)
	UiKit.mono_at(ci, Vector2(r.end.x - 8.0 * k - UiKit.mono_w(text, size), r.end.y - 10.0 * k), text, size, NEEDLE if g < 0 else MARK, false)


# --- sights -------------------------------------------------------------------------------

## The line of a weapon's name, its belt and whether it will fire, under an
## open sight.
func _gun_line(ci: CanvasItem, size: Vector2, k: float) -> void:
	var mg := String(v.vdef.get("mg", ""))
	if mg == "":
		return
	var ready := float(tele().mg) >= 1.0
	var y := size.y - 64.0
	var x := size.x * 0.5 - 150.0 * k
	x += UiKit.caps_at(ci, Vector2(x, y), String(Defs.WEAPONS[mg].get("name", "MG")), int(13.0 * k), UiKit.TEXT) + 14.0 * k
	x += UiKit.mono_at(ci, Vector2(x, y), "%03d" % int(ceilf(maxf(_belt, 0.0))), int(15.0 * k), UiKit.TEXT) + 6.0 * k
	x += UiKit.caps_at(ci, Vector2(x, y), "rds", int(10.0 * k), UiKit.FAINT) + 18.0 * k
	UiKit.caps_at(ci, Vector2(x, y), "ready" if ready else "firing", int(11.0 * k), UiKit.GOOD if ready else UiKit.WARN)


## A pintle gun's anti-aircraft pattern sight: two rings on spokes at the
## muzzle end, and the post he lays in the middle of them.
func _ring(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	for pass_i in 2:
		var col := STEEL if pass_i == 0 else STEEL_EDGE
		var w := (5.0 if pass_i == 0 else 1.0) * k
		ci.draw_arc(c, 150.0 * k, 0.0, TAU, 64, col, w, true)
		ci.draw_arc(c, 62.0 * k, 0.0, TAU, 48, col, w, true)
		for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
			ci.draw_line(c + d * 62.0 * k, c + d * 150.0 * k, col, w * 0.8)
		# the stalk the rings stand on, and the bead at the centre
		ci.draw_line(c + Vector2(0, 150.0 * k), Vector2(c.x, size.y), col, w * 2.0)
		ci.draw_line(c + Vector2(0, 62.0 * k), c + Vector2(0, 8.0 * k), col, w * 0.8)
	ci.draw_circle(c, 3.0 * k, STEEL)
	ci.draw_arc(c, 3.0 * k, 0.0, TAU, 12, STEEL_EDGE, 1.0, true)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	_gun_line(ci, size, k)


## A reflex sight: a lit ring and dot floating in a framed window.
func _reflex(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	var half := Vector2(120.0, 96.0) * k
	# the hood: thick at the foot where it bolts on, thin round the glass
	var top := c.y - half.y
	var foot := c.y + half.y
	ci.draw_polyline(PackedVector2Array([
		Vector2(c.x - half.x, foot), Vector2(c.x - half.x, top + 18.0 * k), Vector2(c.x - half.x + 18.0 * k, top),
		Vector2(c.x + half.x - 18.0 * k, top), Vector2(c.x + half.x, top + 18.0 * k), Vector2(c.x + half.x, foot)]), STEEL, 6.0 * k, true)
	ci.draw_rect(Rect2(c.x - half.x - 14.0 * k, foot, half.x * 2.0 + 28.0 * k, 22.0 * k), STEEL)
	ci.draw_rect(Rect2(c.x - 20.0 * k, foot + 22.0 * k, 40.0 * k, size.y - foot), STEEL)
	ci.draw_rect(Rect2(c - half + Vector2(3.0, 3.0) * k, half * 2.0 - Vector2(6.0, 6.0) * k), Color(0.5, 0.75, 0.7, 0.05))
	ci.draw_arc(c, 34.0 * k, 0.0, TAU, 48, UiKit.fa(REFLEX, 0.85), 1.5 * k, true)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 34.0 * k, c + d * 44.0 * k, UiKit.fa(REFLEX, 0.85), 1.5 * k)
	ci.draw_circle(c, 2.5 * k, REFLEX)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	_gun_line(ci, size, k)


## The black of an eyepiece round a clear circle of radius `r`.
func _eyepiece(ci: CanvasItem, size: Vector2, r: float) -> void:
	var c := size * 0.5
	var reach := c.length() + 4.0
	if reach > r:
		ci.draw_arc(c, (r + reach) * 0.5, 0.0, TAU, 96, SCOPE_BLACK, reach - r + 2.0)
	ci.draw_arc(c, r, 0.0, TAU, 96, Color(0.2, 0.2, 0.18), 2.0, true)


## How far off the ground is along the gun's line (m), or -1 if it's sky: what
## a laser rangefinder would read. Worked out a few times a second.
func _lased(reach: float) -> float:
	_range_in -= 1
	if _range_in > 0:
		return _range
	_range_in = 8
	var from := v.turret_pos() + Vector3.UP * 0.3
	var dir := v.pilot_aim_dir()
	_range = -1.0
	var d := 6.0
	while d <= reach:
		var p := from + dir * d
		if p.y <= v.world.ground_y(p):
			_range = d
			break
		d += 6.0
	return _range


## A remote weapon station's screen: the camera's picture in a frame, the
## aiming cross, the brackets of the next field of view in, and round the
## edge the range, the belt, where the mount points and what it's looking with.
func _station(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	var mg := String(v.vdef.get("mg", ""))
	var w: Dictionary = Defs.WEAPONS.get(mg, {})
	# the monitor's frame
	var bar := 46.0 * k
	ci.draw_rect(Rect2(0, 0, size.x, bar), UiKit.fa(UiKit.INK, 0.86))
	ci.draw_rect(Rect2(0, size.y - bar * 1.9, size.x, bar * 1.9), UiKit.fa(UiKit.INK, 0.86))
	ci.draw_line(Vector2(0, bar), Vector2(size.x, bar), SCREEN_DIM, 1.0)
	ci.draw_line(Vector2(0, size.y - bar * 1.9), Vector2(size.x, size.y - bar * 1.9), SCREEN_DIM, 1.0)
	# the cross: open at the middle, a dot where the round goes
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 14.0 * k, c + d * 70.0 * k, Color(0, 0, 0, 0.5), 3.0)
		ci.draw_line(c + d * 14.0 * k, c + d * 70.0 * k, SCREEN, 1.5)
	for i in range(1, 4):
		for sx: float in [-1.0, 1.0]:
			var x := c.x + sx * (70.0 + i * 36.0) * k
			ci.draw_line(Vector2(x, c.y - 5.0 * k), Vector2(x, c.y + 5.0 * k), SCREEN_DIM, 1.0)
	ci.draw_circle(c, 1.5 * k, SCREEN)
	# what the next magnification in would show
	var zi := clampi(view.zoom_i, 0, PilotView.SIGHT_FOV.size() - 1)
	if zi + 1 < PilotView.SIGHT_FOV.size():
		var share := tan(deg_to_rad(float(PilotView.SIGHT_FOV[zi + 1])) * 0.5) / tan(deg_to_rad(float(PilotView.SIGHT_FOV[zi])) * 0.5)
		var half := Vector2(size.x, size.y) * 0.5 * share
		UiKit.ticks(ci, Rect2(c - half, half * 2.0), SCREEN, 18.0 * k, 0.0, 1.5)
	# the top bar: the camera, the field of view, the bearing
	var ts := int(13.0 * k)
	var ty := bar - 16.0 * k
	UiKit.caps_at(ci, Vector2(24.0 * k, ty), "day tv", ts, SCREEN, false)
	var fields := ["WFOV", "MFOV", "NFOV"]
	var mag := "%s  %.1fx" % [fields[zi], float(PilotView.SIGHT_FOV[0]) / float(PilotView.SIGHT_FOV[zi])]
	UiKit.mono_at(ci, Vector2(size.x - 24.0 * k - UiKit.mono_w(mag, ts), ty), mag, ts, SCREEN, false)
	var gun_brg := fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0)
	var az := "AZ %03d" % (int(round(gun_brg)) % 360)
	UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(az, ts) * 0.5, ty), az, ts, SCREEN, false)
	# the bottom bar: the weapon and its belt, the range, the elevation
	var by := size.y - bar * 1.9 + 26.0 * k
	var ready := float(tele().mg) >= 1.0
	var x := 24.0 * k
	x += UiKit.caps_at(ci, Vector2(x, by), String(w.get("name", "MG")), ts, SCREEN, false) + 16.0 * k
	x += UiKit.caps_at(ci, Vector2(x, by), "rds", int(10.0 * k), SCREEN_DIM, false) + 6.0 * k
	UiKit.mono_at(ci, Vector2(x, by), "%03d" % int(ceilf(maxf(_belt, 0.0))), int(18.0 * k), SCREEN, false)
	UiKit.caps_at(ci, Vector2(24.0 * k, by + 20.0 * k), "armed" if ready else "firing", int(11.0 * k), SCREEN if ready else LAMP_AMBER, false)
	var reach := float(w.get("range", 100.0))
	var rng := _lased(reach * 4.0)
	var rtext := "RNG %04d m" % int(rng) if rng > 0.0 else "RNG ---- m"
	var rs := int(18.0 * k)
	UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(rtext, rs) * 0.5, by), rtext, rs, SCREEN, false)
	if rng > reach:
		var far := "beyond effective range"
		UiKit.caps_at(ci, Vector2(c.x - UiKit.caps_w(far, int(10.0 * k)) * 0.5, by + 20.0 * k), far, int(10.0 * k), LAMP_AMBER, false)
	var el := "EL %+05.1f" % rad_to_deg(asin(clampf(v.pilot_aim_dir().y, -1.0, 1.0)))
	UiKit.mono_at(ci, Vector2(size.x - 150.0 * k - UiKit.mono_w(el, ts), by), el, ts, SCREEN, false)
	# where the mount points over the hull, seen from above
	var hc := Vector2(size.x - 80.0 * k, size.y - bar * 1.9 + 34.0 * k)
	ci.draw_rect(Rect2(hc - Vector2(9.0, 17.0) * k, Vector2(18.0, 34.0) * k), SCREEN_DIM, false, 1.0)
	ci.draw_line(hc - Vector2(0, 17.0 * k), hc - Vector2(0, 22.0 * k), SCREEN_DIM, 1.0)
	var rel := -v.turret_yaw
	ci.draw_line(hc, hc + Vector2(sin(rel), -cos(rel)) * 26.0 * k, SCREEN, 2.0)
	ci.draw_circle(hc, 3.0 * k, SCREEN)


## What the missile sight has hold of, or null.
func _locked() -> Entity:
	var e: Entity = v.world.entities.get(int(tele().lock))
	return e if e != null and not e.gone else null


## A missile launcher's tracking sight: the eyepiece, a cross with stadia, the
## gate in the middle that the target has to sit in, and the box that closes
## on it once the missile can be guided.
func _launcher(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	_eyepiece(ci, size, r)
	var t := tele()
	var left := int(t.atgm)
	var ready := left > 0 and float(t.atgm_ready) >= 1.0
	var lock := _locked()
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		# (the lower limb stops short of the missile count)
		ci.draw_line(c + d * 46.0 * k, c + d * (r * 0.56 if d == Vector2.DOWN else r - 8.0), GLASS, 1.0)
		for i in range(1, 6):
			var p := c + d * (46.0 + i * 44.0) * k
			var across := Vector2(d.y, d.x) * (6.0 if i % 2 == 0 else 3.0) * k
			ci.draw_line(p - across, p + across, GLASS, 1.0)
	ci.draw_line(c + Vector2.UP * 46.0 * k, c + Vector2.UP * 120.0 * k, GLASS, 1.0)
	# the gate
	var gate := Rect2(c - Vector2(34.0, 34.0) * k, Vector2(68.0, 68.0) * k)
	UiKit.ticks(ci, gate, UiKit.BAD if lock != null else GLASS, 14.0 * k, 0.0, 1.5)
	ci.draw_circle(c, 1.5 * k, GLASS)
	var ts := int(13.0 * k)
	if lock != null:
		var p := project(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(22.0, 22.0) * k, Vector2(44.0, 44.0) * k), UiKit.BAD, 10.0 * k, 0.0, 2.0)
		var d := lock.center_point().distance_to(v.turret_pos())
		var text := "LOCK  %04d m" % int(d)
		UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(text, ts) * 0.5, c.y - 132.0 * k), text, ts, UiKit.BAD)
	else:
		var text := "no target" if ready else ("reloading" if left > 0 else "expended")
		UiKit.caps_at(ci, Vector2(c.x - UiKit.caps_w(text, ts) * 0.5, c.y - 132.0 * k), text, ts, UiKit.DIM if ready else UiKit.WARN)
	# what's on the rails, under the cross
	var total := int(v.vdef.atgm[0])
	var px := c.x - (total * 14.0 - 4.0) * k * 0.5
	var py := c.y + r * 0.62
	for i in total:
		var cell := Rect2(px + i * 14.0 * k, py, 10.0 * k, 22.0 * k)
		if i < left:
			ci.draw_rect(cell, UiKit.GOOD if ready or i < left - 1 else UiKit.WARN)
		else:
			ci.draw_rect(cell, GLASS, false, 1.0)
	var label := "missiles  %d / %d" % [left, total]
	UiKit.caps_at(ci, Vector2(c.x - UiKit.caps_w(label, int(11.0 * k)) * 0.5, py + 40.0 * k), label, int(11.0 * k), UiKit.TEXT)
	var reach := "%d - %d m" % [22, int(float(v.vdef.get("atgm_range", 125.0)))]
	UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(reach, int(10.0 * k)) * 0.5, py + 56.0 * k), reach, int(10.0 * k), UiKit.DIM)
	_mag(ci, Vector2(c.x + r * 0.5, c.y + r * 0.62), k)


## A recoilless rifle's telescope: a chevron for point-blank and a ladder of
## lower marks for the drop further out, with lead marks either side.
func _telescope(ci: CanvasItem, size: Vector2, k: float) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	_eyepiece(ci, size, r)
	ci.draw_polyline(PackedVector2Array([c + Vector2(-12.0, 14.0) * k, c, c + Vector2(12.0, 14.0) * k]), GLASS, 1.5, true)
	for i in range(1, 5):
		var y := c.y + i * 38.0 * k
		var half := (26.0 - i * 3.0) * k
		ci.draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), GLASS, 1.0)
		UiKit.mono_at(ci, Vector2(c.x + half + 8.0 * k, y + 4.0 * k), "%d" % (i * 2), int(10.0 * k), GLASS, false)
	ci.draw_line(c + Vector2(0, 14.0 * k), c + Vector2(0, 4.0 * 38.0 * k), UiKit.fa(GLASS, 0.5), 1.0)
	for sx: float in [-1.0, 1.0]:
		for i in range(1, 5):
			var x := c.x + sx * i * 46.0 * k
			ci.draw_line(Vector2(x, c.y - (7.0 if i % 2 == 0 else 4.0) * k), Vector2(x, c.y), GLASS, 1.0)
		ci.draw_line(Vector2(c.x + sx * 30.0 * k, c.y), Vector2(c.x + sx * (r - 8.0), c.y), UiKit.fa(GLASS, 0.5), 1.0)
	# loaded, or the loader still at it
	var ready := clampf(float(tele().cannon), 0.0, 1.0)
	var ts := int(12.0 * k)
	var text := "loaded" if ready >= 1.0 else "loading"
	var py := c.y + r * 0.66
	UiKit.caps_at(ci, Vector2(c.x - UiKit.caps_w(text, ts) * 0.5, py), text, ts, UiKit.GOOD if ready >= 1.0 else UiKit.WARN)
	var bar := Rect2(c.x - 50.0 * k, py + 8.0 * k, 100.0 * k, 5.0 * k)
	ci.draw_rect(bar, UiKit.RULE2, false, 1.0)
	ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ready, bar.size.y)), UiKit.GOOD if ready >= 1.0 else UiKit.WARN)
	_mag(ci, Vector2(c.x + r * 0.5, c.y + r * 0.62), k)


## The magnification an eyepiece is set to.
func _mag(ci: CanvasItem, at: Vector2, k: float) -> void:
	var zi := clampi(view.zoom_i, 0, PilotView.SIGHT_FOV.size() - 1)
	UiKit.mono_at(ci, at, "%.1fx" % (float(PilotView.SIGHT_FOV[0]) / float(PilotView.SIGHT_FOV[zi])), int(12.0 * k), GLASS)
