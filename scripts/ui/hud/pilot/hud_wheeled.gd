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

const IDLE_RPM := 750.0
const FUEL := 0.72

var _rpm := IDLE_RPM
var _clock := 0.0
var _belt := -1.0
var _range := -1.0
var _range_in := 0


func _process(dt: float) -> void:
	super(dt)
	if not is_instance_valid(v) or view == null:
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
	return clampf(0.46 + (1.0 - hull_frac()) * 0.5 + (_rpm - 2000.0) / 9000.0, 0.0, 1.0)


func _speed_top() -> float:
	return maxf(40.0, ceilf(float(v.vdef.get("speed", 10.0)) * 3.6 * 1.25 / 20.0) * 20.0)


# --- the glass ------------------------------------------------------------------------------

func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	match view.view_name():
		PilotView.SEAT:
			part_heading(ci, size)
			if in_cab():
				part_corner(ci, size)
			else:
				_cluster(ci, part_console(ci, size))
			part_ident(ci, size, "driver's seat")
		PilotView.SIGHT:
			match sight_kind():
				"station":
					_station(ci, size)
				"launcher":
					_launcher(ci, size)
				"telescope":
					_telescope(ci, size)
				"reflex":
					_reflex(ci, size)
				_:
					_ring(ci, size)
			part_heading(ci, size)
			part_ident(ci, size, "weapon station" if sight_kind() == "station" else "gunner's sight")
		_:
			# head out of the hatch, or standing behind her: only what he'd
			# carry in his head
			draw_sight(ci, size)
			part_heading(ci, size)
			var at := part_console(ci, size).position + Vector2(8.0, 10.0) * k
			part_readout(ci, at, "speed", "%3d" % int(round(kmh())), "km/h  rev" if reversing() else "km/h")
			var g := gear()
			part_readout(ci, at + Vector2(150.0 * k, 0.0), "gear", "R" if g < 0 else ("N" if g == 0 else "D%d" % g))
			part_ident(ci, size, "head out" if view.view_name() == PilotView.HATCH else String(view.view_name()))
	part_keys(ci, size)


# --- the dial cluster ---------------------------------------------------------------------

## The driver's dials, lamps and gear, in the middle of the console's room.
func _cluster(ci: CanvasItem, room: Rect2) -> void:
	var simple := plain()
	var hp := hull_frac()
	var big := 52.0 * k
	var small := 30.0 * k
	var pitch := small * 2.0 + 24.0 * k
	var wide := (2.0 if simple else 4.0) * big + (0.0 if simple else 24.0 * k) + 28.0 * k + pitch * 3.0 + 6.0 * k + 64.0 * k
	var c := Vector2(room.position.x + maxf(8.0 * k, (room.size.x - wide) * 0.5) + big, room.position.y + big + 2.0 * k)
	if not simple:
		part_dial(ci, c, big, _rpm, 4000.0, 500.0, "rpm x1000", "%.1f" % (_rpm / 1000.0), 3200.0, 2, 1000.0)
		c.x += big * 2.0 + 24.0 * k
	part_dial(ci, c, big, kmh(), _speed_top(), 10.0, "km/h", "%d" % int(round(kmh())), -1.0, 2)
	# the small gauges, their tops level with the big ones
	c = Vector2(c.x + big + 28.0 * k + small, room.position.y + small + 2.0 * k)
	var lamps_x := c.x - small
	part_dial(ci, c, small, FUEL, 1.0, 0.25, "fuel")
	_low_band(ci, c, small, 0.12)
	c.x += pitch
	part_dial(ci, c, small, _temp(), 1.0, 0.25, "temp", "", 0.84)
	c.x += pitch
	if simple:
		# a lorry's brakes are air: the tank sags a little each time they go on
		part_dial(ci, c, small, 0.82 - (0.12 if view.pilot.controls.has(PilotInput.BRAKE) else 0.0), 1.0, 0.25, "air")
		_low_band(ci, c, small, 0.35)
	else:
		part_dial(ci, c, small, 0.62 if hp > 0.25 else 0.4, 1.0, 0.25, "volts")
		_low_band(ci, c, small, 0.3)
	# the gear, and under it what the gun is doing, for the man who has to
	# drive to it
	var gx := c.x + small + 30.0 * k
	var g := gear()
	part_readout(ci, Vector2(gx, room.position.y + 10.0 * k), "gear", "R" if g < 0 else ("N" if g == 0 else "D%d" % g), "", 26.0,
		UiKit.ACCENT if g < 0 else UiKit.TEXT)
	var is_ready := _weapon_ready()
	if is_ready >= 0.0 and not simple:
		part_lamp(ci, Vector2(gx, room.position.y + 70.0 * k), "gun", true, UiKit.GOOD if is_ready >= 1.0 else UiKit.WARN)
	# the lamps, in a row under the small gauges
	var lamps := [
		["b/o", UiKit.GOOD, v.world.dark],
		["brake", UiKit.BAD, view.pilot.controls.has(PilotInput.BRAKE)],
	]
	if simple:
		lamps.append(["eng", UiKit.BAD if hp <= 0.25 else UiKit.WARN, hp <= 0.5])
	else:
		lamps.append_array([
			["eng", UiKit.WARN, hp <= 0.5],
			["oil", UiKit.BAD, hp <= 0.25],
			["temp", UiKit.BAD, _temp() >= 0.84],
			["warn", UiKit.BAD, hp <= 0.25 and fmod(_clock, 0.8) < 0.45],
		])
	var at := Vector2(lamps_x, room.position.y + 112.0 * k)
	for l: Array in lamps:
		at.x += part_lamp(ci, at, String(l[0]), bool(l[2]), l[1])


## The same on the dashboard of a modelled cab.
func panel_readings() -> Dictionary:
	var out := super()
	var g := gear()
	out["big"] = [[kmh(), _speed_top(), 10.0, "km/h", 2, 1.0, -1.0], [_rpm, 4000.0, 250.0, "rpm x1000", 4, 1000.0, 3200.0]]
	out["small"][1][0] = _temp()
	out["figures"][0][1] = "R" if g < 0 else ("N" if g == 0 else "D%d" % g)
	return out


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


## The red at the bottom of a dial's scale (fuel, volts, air), up to `upto` of
## its sweep: `part_dial` marks only the top.
func _low_band(ci: CanvasItem, c: Vector2, r: float, upto: float) -> void:
	ci.draw_arc(c, r - 4.0 * k, deg_to_rad(DIAL_FROM), deg_to_rad(DIAL_FROM + DIAL_SWEEP * upto), 12, UiKit.BAD, 2.0 * k, true)


# --- sights -------------------------------------------------------------------------------

## Under an open sight, in the console: the weapon, what's left of its belt
## and whether it will fire.
func _belt_line(ci: CanvasItem, size: Vector2) -> void:
	var mg := String(v.vdef.get("mg", ""))
	if mg == "":
		return
	var at := part_console(ci, size).position + Vector2(8.0, 10.0) * k
	part_readout(ci, at, String(Defs.WEAPONS[mg].get("name", "MG")), "%03d" % int(ceilf(maxf(_belt, 0.0))), "rds")
	var is_ready := float(tele().mg) >= 1.0
	part_lamp(ci, at + Vector2(0.0, 62.0 * k), "ready" if is_ready else "firing", true, UiKit.GOOD if is_ready else UiKit.WARN)


## An arc of a sight held in front of the eye: shaded, as `ln` is.
func _arc(ci: CanvasItem, c: Vector2, r: float, col: Color, w := 1.5) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 64, SHADE, w + 2.0, true)
	ci.draw_arc(c, r, 0.0, TAU, 64, col, w, true)


## A pintle gun's anti-aircraft pattern sight: two rings on spokes at the
## muzzle end, and the post he lays in the middle of them.
func _ring(ci: CanvasItem, size: Vector2) -> void:
	_belt_line(ci, size)
	var c := size * 0.5
	var outer := 150.0 * k
	var inner := 62.0 * k
	_arc(ci, c, outer, GLASS_WHITE, 1.5 * k)
	_arc(ci, c, inner, GLASS_WHITE, 1.5 * k)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		ln(ci, c + d * inner, c + d * outer, GLASS_WHITE, 1.0 * k)
	# the stalk the rings stand on, and the bead at the centre
	ln(ci, c + Vector2(0, outer), Vector2(c.x, size.y - (CONSOLE_H - 18.0) * k), GLASS_WHITE, 2.5 * k)
	ln(ci, c + Vector2(0, inner), c + Vector2(0, 8.0 * k), GLASS_WHITE, 1.0 * k)
	ci.draw_circle(c, 4.5 * k, SHADE)
	ci.draw_circle(c, 2.5 * k, GLASS_WHITE)


## A reflex sight: a lit ring and dot floating in a framed window.
func _reflex(ci: CanvasItem, size: Vector2) -> void:
	_belt_line(ci, size)
	var c := size * 0.5
	var half := Vector2(120.0, 96.0) * k
	# the hood round the glass, the foot it bolts on by and its stalk
	var top := c.y - half.y
	var foot := c.y + half.y
	var cut := 18.0 * k
	var hood := UiKit.fa(GLASS_WHITE, 0.7)
	var pts := [Vector2(c.x - half.x - 14.0 * k, foot), Vector2(c.x - half.x, foot), Vector2(c.x - half.x, top + cut),
		Vector2(c.x - half.x + cut, top), Vector2(c.x + half.x - cut, top), Vector2(c.x + half.x, top + cut),
		Vector2(c.x + half.x, foot), Vector2(c.x + half.x + 14.0 * k, foot)]
	for i in pts.size() - 1:
		ln(ci, pts[i], pts[i + 1], hood, 1.5 * k)
	ln(ci, Vector2(c.x - half.x, foot), Vector2(c.x + half.x, foot), hood, 1.5 * k)
	ln(ci, Vector2(c.x, foot), Vector2(c.x, size.y - (CONSOLE_H - 18.0) * k), hood, 2.5 * k)
	var lit := UiKit.fa(GLASS_RED, 0.85)
	ci.draw_arc(c, 34.0 * k, 0.0, TAU, 48, lit, 1.5 * k, true)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 34.0 * k, c + d * 44.0 * k, lit, 1.5 * k)
	ci.draw_circle(c, 2.5 * k, GLASS_RED)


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


## A remote weapon station's screen: the camera's picture, the aiming cross,
## the brackets of the next field of view in, and along the edges the range,
## the belt, where the mount points and what it's looking with.
func _station(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var mg := String(v.vdef.get("mg", ""))
	var w: Dictionary = Defs.WEAPONS.get(mg, {})
	var dim := UiKit.fa(PHOSPHOR, 0.5)
	part_screen(ci, size)
	var room := part_console(ci, size)
	# the cross: open at the middle, a dot where the round goes
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ln(ci, c + d * 14.0 * k, c + d * 70.0 * k, PHOSPHOR)
	for i in range(1, 4):
		for sx: float in [-1.0, 1.0]:
			var x := c.x + sx * (70.0 + i * 36.0) * k
			ci.draw_line(Vector2(x, c.y - 5.0 * k), Vector2(x, c.y + 5.0 * k), dim, 1.0)
	ci.draw_circle(c, 1.5 * k, PHOSPHOR)
	# what the next magnification in would show
	var zi := clampi(view.zoom_i, 0, PilotView.SIGHT_FOV.size() - 1)
	if zi + 1 < PilotView.SIGHT_FOV.size():
		var share := tan(deg_to_rad(float(PilotView.SIGHT_FOV[zi + 1])) * 0.5) / tan(deg_to_rad(float(PilotView.SIGHT_FOV[zi])) * 0.5)
		var half := size * 0.5 * share
		UiKit.ticks(ci, Rect2(c - half, half * 2.0), PHOSPHOR, 18.0 * k, 0.0, 1.5)
	# along the top: the camera, and the field of view it's on
	var ty := 30.0 * k
	UiKit.caps_at(ci, Vector2(MARGIN * k, ty), "day tv", fs(13), PHOSPHOR)
	var names := ["WFOV", "MFOV", "NFOV"]
	var fx := size.x - MARGIN * k - _fields_w(names)
	part_fields(ci, Vector2(fx, ty), names)
	var mag := "%.1fx" % (float(PilotView.SIGHT_FOV[0]) / float(PilotView.SIGHT_FOV[zi]))
	UiKit.mono_at(ci, Vector2(fx - 12.0 * k - UiKit.mono_w(mag, fs(13)), ty), mag, fs(13), PHOSPHOR)
	# along the bottom: the belt, the range, where the mount points
	var at := room.position + Vector2(8.0, 10.0) * k
	var col_w := minf(150.0 * k, room.size.x / 5.0)
	part_readout(ci, at, String(w.get("name", "MG")), "%03d" % int(ceilf(maxf(_belt, 0.0))), "rds", 22.0, PHOSPHOR)
	var reach := float(w.get("range", 100.0))
	var rng := _lased(reach * 4.0)
	part_readout(ci, at + Vector2(col_w, 0.0), "range", "%04d" % int(rng) if rng > 0.0 else "----", "m", 22.0, PHOSPHOR)
	var gun_brg := fposmod(-rad_to_deg(v.rotation.y + v.turret_yaw), 360.0)
	part_readout(ci, at + Vector2(col_w * 2.0, 0.0), "azimuth", "%03d" % (int(round(gun_brg)) % 360), "", 22.0, PHOSPHOR)
	part_readout(ci, at + Vector2(col_w * 3.0, 0.0), "elevation", "%+05.1f" % rad_to_deg(asin(clampf(v.pilot_aim_dir().y, -1.0, 1.0))), "", 22.0, PHOSPHOR)
	var is_ready := float(tele().mg) >= 1.0
	var lamp := at + Vector2(0.0, 62.0 * k)
	lamp.x += part_lamp(ci, lamp, "armed" if is_ready else "firing", true, UiKit.GOOD if is_ready else UiKit.WARN)
	part_lamp(ci, lamp, "beyond effective range", rng > reach)
	# where the mount points over the hull, seen from above
	var hc := Vector2(size.x - (MARGIN + 40.0) * k, size.y - (FOOT + 62.0) * k)
	caps_c(ci, hc - Vector2(0.0, 40.0 * k), "mount", fs(10), UiKit.FAINT)
	ci.draw_rect(Rect2(hc - Vector2(9.0, 17.0) * k, Vector2(18.0, 34.0) * k), dim, false, 1.0)
	ci.draw_line(hc - Vector2(0, 17.0 * k), hc - Vector2(0, 22.0 * k), dim, 1.0)
	var rel := -v.turret_yaw
	ci.draw_line(hc, hc + Vector2(sin(rel), -cos(rel)) * 26.0 * k, PHOSPHOR, 2.0)
	ci.draw_circle(hc, 3.0 * k, PHOSPHOR)


## What the missile sight has hold of, or null.
func _locked() -> Entity:
	var e: Entity = v.world.entities.get(int(tele().lock))
	return e if e != null and not e.gone else null


## A missile launcher's tracking sight: the eyepiece, a cross with stadia, the
## gate in the middle that the target has to sit in, and the box that closes
## on it once the missile can be guided.
func _launcher(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	part_eyepiece(ci, size, c, r)
	var t := tele()
	var left := int(t.atgm)
	var is_ready := left > 0 and float(t.atgm_ready) >= 1.0
	var lock := _locked()
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN]:
		# (the lower limb stops short of the missile count)
		ci.draw_line(c + d * 46.0 * k, c + d * (r * 0.56 if d == Vector2.DOWN else r - 8.0), GLASS_WHITE, 1.0)
		for i in range(1, 6):
			var p := c + d * (46.0 + i * 44.0) * k
			var across := Vector2(d.y, d.x) * (6.0 if i % 2 == 0 else 3.0) * k
			ci.draw_line(p - across, p + across, GLASS_WHITE, 1.0)
	ci.draw_line(c + Vector2.UP * 46.0 * k, c + Vector2.UP * 120.0 * k, GLASS_WHITE, 1.0)
	# the gate
	var gate := Rect2(c - Vector2(34.0, 34.0) * k, Vector2(68.0, 68.0) * k)
	UiKit.ticks(ci, gate, UiKit.BAD if lock != null else GLASS_WHITE, 14.0 * k, 0.0, 1.5)
	ci.draw_circle(c, 1.5 * k, GLASS_WHITE)
	var above := c - Vector2(0.0, 132.0 * k)
	if lock != null:
		var p := project(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(22.0, 22.0) * k, Vector2(44.0, 44.0) * k), UiKit.BAD, 10.0 * k, 0.0, 2.0)
		mono_c(ci, above, "LOCK  %04d m" % int(lock.center_point().distance_to(v.turret_pos())), fs(13), UiKit.BAD)
	else:
		caps_c(ci, above, "no target" if is_ready else ("reloading" if left > 0 else "expended"), fs(13), UiKit.DIM if is_ready else UiKit.WARN)
	# what's on the rails, under the cross
	var total := int(v.vdef.atgm[0]) if v.vdef.has("atgm") else maxi(left, 1)
	var sw := 8.0 * k
	var py := c.y + r * 0.62
	UiKit.steps(ci, Vector2(c.x - (total * (sw + 2.0) - 2.0) * 0.5, py), float(left), total, UiKit.GOOD if is_ready else UiKit.WARN, sw, 16.0 * k)
	caps_c(ci, Vector2(c.x, py + 34.0 * k), "missiles  %d / %d" % [left, total], fs(11), UiKit.TEXT)
	mono_c(ci, Vector2(c.x, py + 50.0 * k), "%d - %d m" % [22, int(float(v.vdef.get("atgm_range", 125.0)))], fs(10), UiKit.DIM)
	_mag(ci, Vector2(c.x + r * 0.3, py + 12.0 * k))


## A recoilless rifle's telescope: a chevron for point-blank and a ladder of
## lower marks for the drop further out, with lead marks either side.
func _telescope(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := size.y * 0.47
	part_eyepiece(ci, size, c, r)
	var faint := UiKit.fa(GLASS_WHITE, 0.5)
	ci.draw_polyline(PackedVector2Array([c + Vector2(-12.0, 14.0) * k, c, c + Vector2(12.0, 14.0) * k]), GLASS_WHITE, 1.5, true)
	for i in range(1, 5):
		var y := c.y + i * 38.0 * k
		var half := (26.0 - i * 3.0) * k
		ci.draw_line(Vector2(c.x - half, y), Vector2(c.x + half, y), GLASS_WHITE, 1.0)
		UiKit.mono_at(ci, Vector2(c.x + half + 8.0 * k, y + 4.0 * k), "%d" % (i * 2), fs(10), GLASS_WHITE)
	ci.draw_line(c + Vector2(0, 14.0 * k), c + Vector2(0, 4.0 * 38.0 * k), faint, 1.0)
	for sx: float in [-1.0, 1.0]:
		for i in range(1, 5):
			var x := c.x + sx * i * 46.0 * k
			ci.draw_line(Vector2(x, c.y - (7.0 if i % 2 == 0 else 4.0) * k), Vector2(x, c.y), GLASS_WHITE, 1.0)
		ci.draw_line(Vector2(c.x + sx * 30.0 * k, c.y), Vector2(c.x + sx * (r - 8.0), c.y), faint, 1.0)
	# loaded, or the loader still at it
	var readiness := clampf(float(tele().cannon), 0.0, 1.0)
	var col := UiKit.GOOD if readiness >= 1.0 else UiKit.WARN
	var py := c.y + r * 0.66
	caps_c(ci, Vector2(c.x, py), "loaded" if readiness >= 1.0 else "loading", fs(12), col)
	var sw := 7.0 * k
	UiKit.steps(ci, Vector2(c.x - (10.0 * (sw + 2.0) - 2.0) * 0.5, py + 8.0 * k), readiness * 10.0, 10, col, sw, 8.0 * k)
	_mag(ci, Vector2(c.x + r * 0.3, py + 12.0 * k))


## The magnifications a sight has, as they'd be engraved on its ring.
func _mag_names() -> Array:
	var names := []
	for fov: float in PilotView.SIGHT_FOV:
		names.append("%.1fx" % (float(PilotView.SIGHT_FOV[0]) / fov))
	return names


## The magnification an eyepiece is set to.
func _mag(ci: CanvasItem, at: Vector2) -> void:
	part_fields(ci, at, _mag_names())


## How wide `part_fields` draws `names`, to stand it against a right edge.
func _fields_w(names: Array) -> float:
	var w := 0.0
	for t: String in names:
		w += UiKit.mono_w(t, fs(10)) + 14.0 * k
	return w - 4.0 * k
