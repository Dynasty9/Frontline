extends PilotHud
## A helicopter's glass, modelled on an attack helicopter's helmet display.
##
## From the seat the pilot flies on the flight symbols: a horizon and pitch
## ladder that bank and pitch with the airframe, a heading tape across the top,
## airspeed in knots on the left, radar altitude in feet on the right with its
## rising bar and a vertical-speed caret, and the hover symbols in the middle:
## a velocity vector that grows from the centre the way she's drifting over the
## ground, and an acceleration cue that leads it (put the cue on the centre and
## she stops there). Torque and rotor speed sit top left, as the power gauges
## do on the real display. A gunship adds her weapons; a transport flies on the
## same symbols without them.
##
## Through the sight it is the gunner's picture instead: the line-of-sight
## reticle with its range, the gun cross where the gun really points, the
## rocket pipper where a salvo would fall and a steering cue to bring the nose
## onto it, the missile constraint box (dashed until a missile is ready), the
## lock, the stores and the field of view.
##
## Outside, a light overlay: speed, height, climb, heading and the weapons.

## The symbology's own colour: helmet displays draw in phosphor green.
const SYM := Color(0.45, 1.0, 0.55)
const SYM_FAINT := Color(0.45, 1.0, 0.55, 0.45)
const SHADOW := Color(0.0, 0.0, 0.0, 0.5)
const KT := 1.0 / 1.852  # km/h to knots
const FT := 3.28084  # metres to feet
const FPM := 196.85  # m/s to feet a minute
const RALT_SCALE := 200.0  # ft: the radar-altitude bar's full height
const VSI_SCALE := 1000.0  # fpm either side of level on the climb scale
const LOW_ALT_FT := 20.0
const LADDER_DEG := 5.0  # px a degree of pitch at 900 px tall (compressed, as real ladders are)
const RUNG := 10  # degrees between the ladder's rungs
const G := 9.81
const FOV_NAMES := ["WFOV", "MFOV", "NFOV"]  # the sight's three fields of view, wide to narrow


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	match view.view_name():
		PilotView.SEAT:
			_draw_flight(ci, size)
		PilotView.SIGHT:
			_draw_gunner(ci, size)
		_:
			_draw_outside(ci, size)
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


func _gunship() -> bool:
	return PilotView.armed(v)


func _has_cam() -> bool:
	return v.world.cam != null and v.world.cam.cam != null


# --- what the instruments read ------------------------------------------------------------

func _knots() -> float:
	return kmh() * KT


func _ralt_ft() -> float:
	return agl() * FT


func _fpm() -> float:
	return climb() * FPM


## Engine torque, in percent: what hovering costs, less the lift she gets
## from her own forward speed (translational lift: least power at about half
## her top speed, more again flat out), plus what the collective is asking for
## a climb, and more with a load on the hook.
func _torque() -> float:
	var vmax := maxf(float(v.vdef.speed), 1.0)
	var f := clampf(Defs.flat(v.velocity).length() / vmax, 0.0, 1.0)
	var lift := v.flight.lift if v.flight != null else 0.0
	if agl() < 0.3:
		# sat on her wheels: flat pitch, just turning the rotor over
		return clampf(v.rotor_rpm * 22.0 + maxf(0.0, lift) * 6.0, 0.0, 120.0)
	var q := 68.0 * (1.0 - 0.35 * sin(f * PI * 0.75)) + 20.0 * f * f * f
	q += climb() * 3.0 + lift * 2.0
	if v.sling_cargo != null:
		q += 16.0
	return clampf(q * v.rotor_rpm, 0.0, 120.0)


## The acceleration she's under, flat (m/s²): the tilt of the rotor disc is
## what pushes her (the same sum the flight model makes).
func _accel() -> Vector3:
	var fwd := Defs.dir_of(v.rotation.y)
	var right := fwd.cross(Vector3.UP)
	return fwd * (-G * tan(v.flight_pitch)) + right * (-G * tan(v.flight_roll))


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


func _eye() -> Vector3:
	return v.world.cam.cam.global_position if _has_cam() else v.position + Vector3.UP


func _look() -> Vector3:
	return -v.world.cam.cam.global_basis.z if _has_cam() else v.pilot_aim_dir()


## Text centred on x, baseline at y.
func _mono_c(ci: CanvasItem, p: Vector2, t: String, size: int, col: Color) -> void:
	UiKit.mono_at(ci, Vector2(p.x - UiKit.mono_w(t, size) * 0.5, p.y), t, size, col)


func _line(ci: CanvasItem, a: Vector2, b: Vector2, col := SYM, w := 1.5) -> void:
	ci.draw_line(a, b, SHADOW, w + 2.0)
	ci.draw_line(a, b, col, w)


# --- the pilot's helmet display -----------------------------------------------------------

func _draw_flight(ci: CanvasItem, size: Vector2) -> void:
	var s := size.y / 900.0
	var c := size * 0.5
	_draw_ladder(ci, c, s)
	_draw_datum(ci, c, s)
	_draw_hover(ci, c, s)
	_draw_heading(ci, Vector2(c.x, 46.0 * s), 520.0 * s)
	_draw_airspeed(ci, c + Vector2(-330.0, 0.0) * s, s)
	_draw_ralt(ci, c + Vector2(330.0, 0.0) * s, s)
	_draw_power(ci, c + Vector2(-330.0, -230.0) * s)
	_draw_captions(ci, c, s)
	if _gunship():
		_draw_stores_line(ci, Vector2(c.x, c.y + 250.0 * s))
		draw_weapons(ci, Vector2(size.x - 230.0, size.y - 128.0))
	UiKit.caps_at(ci, Vector2(28.0, size.y - 60.0), v.display_name(), 13, SYM)
	UiKit.caps_at(ci, Vector2(28.0, size.y - 44.0), "%s  ·  flight" % String(view.view_name()), 10, SYM_FAINT)


## The horizon and the ladder, in a frame that banks and pitches with her: the
## horizon drops as the nose comes up, and banking right lifts its right end
## (the world tips the other way past a banking cockpit). Rungs every ten
## degrees; those below the horizon are dashed, as on every ladder, so a
## glance tells up from down.
func _draw_ladder(ci: CanvasItem, c: Vector2, s: float) -> void:
	var ppd := LADDER_DEG * s
	var pitch_deg := rad_to_deg(v.flight_pitch)
	var reach := 165.0 * s
	ci.draw_set_transform(c, v.flight_roll, Vector2.ONE)
	var hy := pitch_deg * ppd
	if absf(hy) < reach:
		var gap := 70.0 * s
		var span := 260.0 * s
		_line(ci, Vector2(-span, hy), Vector2(-gap, hy), SYM, 1.5)
		_line(ci, Vector2(gap, hy), Vector2(span, hy), SYM, 1.5)
	var first := int(ceil((pitch_deg - reach / ppd) / float(RUNG))) * RUNG
	var last := int(floor((pitch_deg + reach / ppd) / float(RUNG))) * RUNG
	for e in range(first, last + 1, RUNG):
		if e == 0:
			continue
		var y := (pitch_deg - float(e)) * ppd
		var w := 56.0 * s
		var inner := 34.0 * s
		var tip := 7.0 * s * (1.0 if e > 0 else -1.0)  # the ends point at the horizon
		for side: float in [-1.0, 1.0]:
			var a := Vector2(side * inner, y)
			var b := Vector2(side * (inner + w), y)
			if e > 0:
				_line(ci, a, b, SYM, 1.2)
			else:
				for k in 3:
					var t0 := float(k) / 3.0
					var t1 := t0 + 0.2
					_line(ci, a.lerp(b, t0), a.lerp(b, t1), SYM, 1.2)
			_line(ci, b, b + Vector2(0, tip), SYM, 1.2)
			var label := "%d" % absi(e)
			var lx := side * (inner + w + 8.0 * s) - (UiKit.mono_w(label, 11) if side < 0.0 else 0.0)
			UiKit.mono_at(ci, Vector2(lx, y + 4.0), label, 11, SYM)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the bank scale over the top, and a pointer that stays with the horizon
	var r := 150.0 * s
	for deg: float in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
		var a := deg_to_rad(deg) - PI * 0.5
		var d := Vector2(cos(a), sin(a))
		_line(ci, c + d * r, c + d * (r - (10.0 if int(deg) % 30 == 0 else 6.0) * s), SYM_FAINT, 1.0)
	var pa := v.flight_roll - PI * 0.5
	var pd := Vector2(cos(pa), sin(pa))
	var pn := Vector2(-pd.y, pd.x)
	var tip_p := c + pd * (r - 12.0 * s)
	ci.draw_colored_polygon(PackedVector2Array([tip_p, tip_p - pd * 9.0 * s + pn * 5.0 * s, tip_p - pd * 9.0 * s - pn * 5.0 * s]), SYM)


## The fixed mark of her own nose: what the horizon is read against.
func _draw_datum(ci: CanvasItem, c: Vector2, s: float) -> void:
	var w := 26.0 * s
	_line(ci, c + Vector2(-w - 18.0 * s, 0), c + Vector2(-w, 0), SYM, 2.0)
	_line(ci, c + Vector2(-w, 0), c + Vector2(-w * 0.5, 8.0 * s), SYM, 2.0)
	_line(ci, c + Vector2(w + 18.0 * s, 0), c + Vector2(w, 0), SYM, 2.0)
	_line(ci, c + Vector2(w, 0), c + Vector2(w * 0.5, 8.0 * s), SYM, 2.0)
	ci.draw_circle(c, 2.0 * s, SYM)


## The hover symbols, seen from above with the nose up the glass: the velocity
## vector from the centre is her drift over the ground (full scale 6 kt in the
## hover, 60 kt once she's moving on), and the cue at its tip is where the
## vector is going next; a ring round the centre marks the hover's scale.
func _draw_hover(ci: CanvasItem, c: Vector2, s: float) -> void:
	var fwd := Defs.dir_of(v.rotation.y)
	var right := fwd.cross(Vector3.UP)
	var vel := Defs.flat(v.velocity)
	var kt := vel.length() * 3.6 * KT
	var full := 6.0 if kt < 10.0 else 60.0
	var r := 110.0 * s
	var ppk := r / full
	var drift := Vector2(vel.dot(right), -vel.dot(fwd)) * 3.6 * KT * ppk
	if drift.length() > r:
		drift = drift.normalized() * r
	ci.draw_arc(c, r, 0.0, TAU, 48, SYM_FAINT, 1.0)
	if drift.length() > 2.0:
		_line(ci, c, c + drift, SYM, 2.0)
	# the cue: where the vector will be in a second or so at this acceleration
	var a := _accel()
	var cue := drift + Vector2(a.dot(right), -a.dot(fwd)) * 3.6 * KT * ppk * 1.2
	if cue.length() > r * 1.15:
		cue = cue.normalized() * r * 1.15
	ci.draw_arc(c + cue, 6.0 * s, 0.0, TAU, 16, SHADOW, 3.5)
	ci.draw_arc(c + cue, 6.0 * s, 0.0, TAU, 16, SYM, 1.5)
	UiKit.mono_at(ci, c + Vector2(r + 6.0 * s, r * 0.72), "%d KT" % int(full), 10, SYM_FAINT)


## The heading tape: thirty degrees between the figures, read in tens as on
## the real tape (33, N, 03), the heading in a box under the lubber line, and
## a caret where the pilot's head is looking.
func _draw_heading(ci: CanvasItem, at: Vector2, width: float) -> void:
	var hdg := heading()
	var px := width / 120.0
	var first := int(floor((hdg - 60.0) / 10.0)) * 10
	for deg in range(first, first + 130, 10):
		var x := at.x + (float(deg) - hdg) * px
		if absf(x - at.x) > width * 0.5:
			continue
		var d := posmod(deg, 360)
		var major := d % 30 == 0
		_line(ci, Vector2(x, at.y), Vector2(x, at.y - (9.0 if major else 5.0)), SYM, 1.2)
		if major:
			var label: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(d, "%02d" % int(float(d) * 0.1))
			_mono_c(ci, Vector2(x, at.y - 13.0), label, 12, SYM)
	var hd := int(round(hdg)) % 360
	var text := "%03d" % hd
	var bw := UiKit.mono_w(text, 15) + 12.0
	ci.draw_rect(Rect2(at.x - bw * 0.5, at.y + 6.0, bw, 22.0), SHADOW)
	ci.draw_rect(Rect2(at.x - bw * 0.5, at.y + 6.0, bw, 22.0), SYM, false, 1.2)
	_mono_c(ci, Vector2(at.x, at.y + 23.0), text, 15, SYM)
	var off := wrapf(sight_bearing() - hdg, -180.0, 180.0)
	var hx := at.x + clampf(off, -60.0, 60.0) * px
	ci.draw_colored_polygon(PackedVector2Array([Vector2(hx, at.y + 1.0), Vector2(hx - 5.0, at.y - 8.0), Vector2(hx + 5.0, at.y - 8.0)]), SYM_FAINT)


## Airspeed: knots in a box, on a tape that runs past it ten knots a mark.
func _draw_airspeed(ci: CanvasItem, at: Vector2, s: float) -> void:
	var kt := _knots()
	var ppk := 2.6 * s
	var half := 120.0 * s
	var first := int(floor((kt - half / ppk) / 10.0)) * 10
	for k in range(maxi(first, 0), int(kt + half / ppk) + 10, 10):
		var y := at.y - (float(k) - kt) * ppk
		if absf(y - at.y) > half:
			continue
		var major := k % 50 == 0
		_line(ci, Vector2(at.x + 30.0 * s, y), Vector2(at.x + (30.0 - (10.0 if major else 5.0)) * s, y), SYM, 1.0)
		if major and absf(y - at.y) > 16.0:
			UiKit.mono_at(ci, Vector2(at.x - 8.0 * s, y + 4.0), "%d" % k, 10, SYM_FAINT)
	_line(ci, Vector2(at.x + 30.0 * s, at.y - half), Vector2(at.x + 30.0 * s, at.y + half), SYM_FAINT, 1.0)
	var text := "%d" % int(round(kt))
	var r := Rect2(at.x - 46.0 * s, at.y - 13.0, 62.0 * s, 26.0)
	ci.draw_rect(r, SHADOW)
	ci.draw_rect(r, SYM, false, 1.2)
	UiKit.mono_at(ci, Vector2(r.end.x - 6.0 - UiKit.mono_w(text, 16), at.y + 6.0), text, 16, SYM)
	UiKit.caps_at(ci, Vector2(r.position.x, r.position.y - 6.0), "kt", 10, SYM_FAINT)


## Radar altitude: feet in a box, the bar beside it rising from the ground to
## two hundred feet, and the climb caret on its own scale beside the bar
## (centre level, a thousand feet a minute either way at the ends).
func _draw_ralt(ci: CanvasItem, at: Vector2, s: float) -> void:
	var ft := _ralt_ft()
	var h := 240.0 * s
	var bar := Rect2(at.x - 26.0 * s, at.y - h * 0.5, 8.0 * s, h)
	_line(ci, Vector2(bar.position.x, bar.end.y), Vector2(bar.end.x + 12.0 * s, bar.end.y), SYM, 1.5)
	for k in range(0, int(RALT_SCALE) + 1, 50):
		var y := bar.end.y - float(k) / RALT_SCALE * h
		_line(ci, Vector2(bar.position.x - 6.0 * s, y), Vector2(bar.position.x, y), SYM_FAINT, 1.0)
	var fill := clampf(ft / RALT_SCALE, 0.0, 1.0) * h
	if fill > 0.5:
		ci.draw_rect(Rect2(bar.position.x, bar.end.y - fill, bar.size.x, fill), SYM_FAINT)
		_line(ci, Vector2(bar.position.x, bar.end.y - fill), Vector2(bar.end.x, bar.end.y - fill), SYM, 2.0)
	# the climb scale
	var vx := bar.end.x + 10.0 * s
	var mid := at.y
	_line(ci, Vector2(vx, mid - h * 0.5), Vector2(vx, mid + h * 0.5), SYM_FAINT, 1.0)
	for k in [-1000, -500, 0, 500, 1000]:
		var y := mid - float(k) / VSI_SCALE * h * 0.5
		_line(ci, Vector2(vx, y), Vector2(vx + (8.0 if k == 0 else 5.0) * s, y), SYM_FAINT, 1.0)
	var cy := mid - clampf(_fpm() / VSI_SCALE, -1.0, 1.0) * h * 0.5
	ci.draw_colored_polygon(PackedVector2Array([Vector2(vx + 2.0 * s, cy), Vector2(vx + 12.0 * s, cy - 5.0 * s), Vector2(vx + 12.0 * s, cy + 5.0 * s)]), SYM)
	var text := "%d" % int(round(ft))
	var r := Rect2(at.x + 12.0 * s, at.y - 13.0, 70.0 * s, 26.0)
	ci.draw_rect(r, SHADOW)
	ci.draw_rect(r, SYM, false, 1.2)
	UiKit.mono_at(ci, Vector2(r.position.x + 8.0, at.y + 6.0), "R" + text, 16, SYM if ft >= LOW_ALT_FT else UiKit.BAD)
	UiKit.caps_at(ci, Vector2(r.position.x, r.position.y - 6.0), "ft agl", 10, SYM_FAINT)
	UiKit.mono_at(ci, Vector2(r.position.x, r.end.y + 16.0), "%+d fpm" % int(round(_fpm() / 10.0) * 10.0), 10, SYM_FAINT)


## Torque and rotor speed, top left, as the power gauges on the real display.
func _draw_power(ci: CanvasItem, at: Vector2) -> void:
	var q := _torque()
	var col := SYM if q < 100.0 else (UiKit.WARN if q < 115.0 else UiKit.BAD)
	UiKit.mono_at(ci, at, "%3d%%" % int(round(q)), 16, col)
	UiKit.caps_at(ci, at + Vector2(54.0, 0.0), "trq", 10, SYM_FAINT)
	var nr := v.rotor_rpm * 100.0
	UiKit.mono_at(ci, at + Vector2(0, 22.0), "%3d%%" % int(round(nr)), 16, SYM if nr >= 97.0 else UiKit.WARN)
	UiKit.caps_at(ci, at + Vector2(54.0, 22.0), "nr", 10, SYM_FAINT)


## The words she flashes up: the hover hold, and the cautions a pilot has to
## hear about at once.
func _draw_captions(ci: CanvasItem, c: Vector2, s: float) -> void:
	if _hover_hold():
		_mono_c(ci, c + Vector2(0, 150.0 * s), "HOVER HOLD", 14, SYM)
	var warn := _warning()
	if warn != "":
		var on := fmod(v.world.time, 0.8) < 0.5
		if on:
			_mono_c(ci, c + Vector2(0, -170.0 * s), warn, 16, UiKit.BAD)
	var hp := _hull()
	UiKit.mono_at(ci, c + Vector2(-330.0 * s - 46.0 * s, 210.0 * s), "HULL %3d%%" % int(round(hp * 100.0)), 11, SYM if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD))


## Whether the hover hold is on, as the controls sent this tick have it.
func _hover_hold() -> bool:
	return view.pilot.controls.has(PilotInput.HOVER)


func _hull() -> float:
	var t := tele()
	return float(t.hp) if not t.is_empty() and float(t.hp) > 0.0 else v.health_frac()


func _warning() -> String:
	var hp := _hull()
	if hp <= 0.25:
		return "HULL CRITICAL"
	if v.rotor_rpm < 0.95 and agl() > 1.0:
		return "ROTOR RPM LOW"
	var ft := _ralt_ft()
	if ft < LOW_ALT_FT and agl() > 0.4 and (climb() < -1.5 or _knots() > 40.0):
		return "ALTITUDE LOW"
	if hp <= 0.5:
		return "HULL DAMAGE"
	return ""


## The weapon line under the hover symbols: each station and its state.
func _draw_stores_line(ci: CanvasItem, at: Vector2) -> void:
	var t := tele()
	var parts: PackedStringArray = []
	if String(v.vdef.get("mg", "")) != "":
		parts.append("GUN " + ("RDY" if float(t.mg) >= 1.0 else "---"))
	if int(v.vdef.get("rockets", 0)) > 0:
		parts.append("RKT " + ("RDY" if float(t.rockets) >= 1.0 else "%d%%" % int(float(t.rockets) * 100.0)))
	if v.vdef.has("atgm"):
		parts.append("MSL %d %s" % [int(t.atgm), "RDY" if int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0 else "---"])
	_mono_c(ci, at, "   ".join(parts), 12, SYM)


# --- the gunner's sight -------------------------------------------------------------------

func _draw_gunner(ci: CanvasItem, size: Vector2) -> void:
	var s := size.y / 900.0
	var c := size * 0.5
	var fov: float = PilotView.SIGHT_FOV[view.zoom_i]
	var f := size.y * 0.5 / tan(deg_to_rad(fov) * 0.5)  # px per unit of tan(angle) off the axis
	_draw_fov(ci, size, s, fov)
	# the line-of-sight reticle: a cross with its middle left open
	var gap := 14.0 * s
	var arm := 90.0 * s
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_line(ci, c + d * gap, c + d * arm, SYM, 1.5)
		_line(ci, c + d * arm, c + d * arm + Vector2(d.y, d.x) * 6.0 * s, SYM, 1.5)
	# range to where the sight rests on the ground
	var hit := _ground_hit(_eye(), _look(), 3000.0)
	var rng := "R----" if not hit.is_finite() else "R%04d" % int(round(_eye().distance_to(hit)))
	_mono_c(ci, c + Vector2(0, arm + 24.0 * s), rng, 14, SYM)
	# the gun cross: where the gun really points (it lags the sight as it slews)
	if String(v.vdef.get("mg", "")) != "":
		var g := gun_point() if _has_cam() else c
		if g.is_finite():
			var w := 7.0 * s
			_line(ci, g + Vector2(-w, 0), g + Vector2(w, 0), SYM, 2.0)
			_line(ci, g + Vector2(0, -w), g + Vector2(0, w), SYM, 2.0)
	if int(v.vdef.get("rockets", 0)) > 0:
		_draw_rocket_cue(ci, size, c, s)
	if v.vdef.has("atgm"):
		_draw_missile(ci, c, s, f)
	_draw_heading(ci, Vector2(c.x, 46.0 * s), 360.0 * s)
	var el := rad_to_deg(asin(clampf(_look().y, -1.0, 1.0)))
	var az := wrapf(sight_bearing() - heading(), -180.0, 180.0)
	UiKit.mono_at(ci, Vector2(28.0, 120.0 * s), "AZ %+04d" % int(round(az)), 13, SYM)
	UiKit.mono_at(ci, Vector2(28.0, 140.0 * s), "EL %+04d" % int(round(el)), 13, SYM)
	UiKit.mono_at(ci, Vector2(28.0, 170.0 * s), "%d KT  R%d FT" % [int(round(_knots())), int(round(_ralt_ft()))], 11, SYM_FAINT)
	_draw_stores_line(ci, Vector2(c.x, size.y - 70.0))
	draw_weapons(ci, Vector2(size.x - 230.0, size.y - 128.0))
	UiKit.caps_at(ci, Vector2(28.0, size.y - 60.0), v.display_name(), 13, SYM)
	UiKit.caps_at(ci, Vector2(28.0, size.y - 44.0), "%s  ·  tv" % String(view.view_name()), 10, SYM_FAINT)


## The sensor's frame: brackets at the corners of the picture, and the field
## of view and magnification in use (wide, medium, narrow).
func _draw_fov(ci: CanvasItem, size: Vector2, s: float, fov: float) -> void:
	var m := Vector2(size.x * 0.5 - size.y * 0.55, size.y * 0.12)
	var r := Rect2(m, size - m * 2.0)
	var a := 40.0 * s
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
		_line(ci, corner, corner + Vector2(a * sx, 0), SYM, 2.0)
		_line(ci, corner, corner + Vector2(0, a * sy), SYM, 2.0)
	var mag := tan(deg_to_rad(PilotView.SIGHT_FOV[0]) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	UiKit.mono_at(ci, Vector2(r.position.x, r.end.y + 20.0 * s), "TV  %s  %.0f°  x%.1f" % [FOV_NAMES[view.zoom_i], fov, mag], 12, SYM)


## Rockets go where the nose points: the pipper is where a salvo would land
## with the nose as it is, and the steering cue says which way to bring the
## nose to put the pipper on the sight.
func _draw_rocket_cue(ci: CanvasItem, size: Vector2, c: Vector2, s: float) -> void:
	var nose := Defs.dir_of(v.rotation.y)
	var dir := (nose + Vector3(0, tan(v.flight_pitch) - 0.08, 0)).normalized()
	var from := v.position + Vector3(0, 1.2, 0)
	var fall := _ground_hit(from, dir, 220.0)
	if not fall.is_finite():
		fall = from + dir * 220.0
	var p := project(fall) if _has_cam() else Vector2.INF
	var inside := p.is_finite() and Rect2(Vector2.ZERO, size).grow(-30.0).has_point(p)
	if inside:
		ci.draw_arc(p, 11.0 * s, 0.0, TAU, 24, SHADOW, 3.5)
		ci.draw_arc(p, 11.0 * s, 0.0, TAU, 24, SYM, 1.5)
		ci.draw_circle(p, 2.0 * s, SYM)
	# the steering cue: an I-beam left or right of the reticle, as far off as
	# the pipper is
	var off := (p.x - c.x) if inside else (-200.0 * s if wrapf(sight_bearing() - heading(), -180.0, 180.0) > 0.0 else 200.0 * s)
	var x := c.x + clampf(off, -180.0 * s, 180.0 * s)
	var y := c.y - 120.0 * s
	_line(ci, Vector2(x, y - 10.0 * s), Vector2(x, y + 10.0 * s), SYM, 2.0)
	_line(ci, Vector2(x - 6.0 * s, y - 10.0 * s), Vector2(x + 6.0 * s, y - 10.0 * s), SYM, 2.0)
	_line(ci, Vector2(x - 6.0 * s, y + 10.0 * s), Vector2(x + 6.0 * s, y + 10.0 * s), SYM, 2.0)
	UiKit.mono_at(ci, Vector2(x + 10.0 * s, y + 4.0), "RKT", 10, SYM_FAINT)


## The missile's constraint box: how far off the sight line a target may be
## for the seeker to take it. Dashed while no missile is ready, solid when one
## is, and the lock boxed with its range when the seeker has hold of one.
func _draw_missile(ci: CanvasItem, c: Vector2, s: float, f: float) -> void:
	var t := tele()
	var ready := int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0
	var half := minf(tan(0.09) * f, 260.0 * s)
	var r := Rect2(c - Vector2(half, half * 0.7), Vector2(half * 2.0, half * 1.4))
	if ready:
		ci.draw_rect(r, SHADOW, false, 3.0)
		ci.draw_rect(r, SYM, false, 1.5)
	else:
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			for k in 8:
				_line(ci, a.lerp(b, float(k) / 8.0), a.lerp(b, (float(k) + 0.5) / 8.0), SYM_FAINT, 1.2)
	var lock: Entity = v.world.entities.get(int(t.lock))
	var label := "MSL %d  %s" % [int(t.atgm), "RDY" if ready else ("RELOAD" if int(t.atgm) > 0 else "EMPTY")]
	if lock != null and not lock.gone and _has_cam():
		var p := project(lock.center_point())
		if p.is_finite():
			UiKit.ticks(ci, Rect2(p - Vector2(14, 14) * s, Vector2(28, 28) * s), UiKit.BAD, 9.0 * s, 0.0, 2.0)
			UiKit.mono_at(ci, p + Vector2(20.0, -18.0) * s, "%dm" % int(round(v.position.distance_to(lock.center_point()))), 11, UiKit.BAD)
		label += "  LOCK"
	UiKit.mono_at(ci, Vector2(r.position.x, r.position.y - 8.0), label, 11, SYM if ready else SYM_FAINT)


# --- outside -------------------------------------------------------------------------------

func _draw_outside(ci: CanvasItem, size: Vector2) -> void:
	if _gunship() and _has_cam():
		draw_sight(ci, size)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	var at := Vector2(28.0, size.y - 118.0)
	UiKit.caps_at(ci, at, v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(0, 16), String(view.view_name()), 11, UiKit.FAINT)
	var y := at.y + 44.0
	var w := UiKit.mono_at(ci, Vector2(at.x, y), "%3d" % int(round(_knots())), 26, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x + w + 6.0, y), "kt", 11, UiKit.FAINT)
	var aw := UiKit.mono_at(ci, Vector2(at.x + 120.0, y), "%4d" % int(round(_ralt_ft())), 26, UiKit.TEXT if _ralt_ft() >= LOW_ALT_FT else UiKit.BAD)
	UiKit.caps_at(ci, Vector2(at.x + 120.0 + aw + 6.0, y), "ft agl", 11, UiKit.FAINT)
	UiKit.mono_at(ci, Vector2(at.x + 120.0, y + 18.0), "%+d fpm" % int(round(_fpm() / 10.0) * 10.0), 11, UiKit.DIM)
	UiKit.caps_at(ci, Vector2(at.x, y + 18.0), "hover hold" if _hover_hold() else "free", 11, UiKit.ACCENT if _hover_hold() else UiKit.FAINT)
	var hp := _hull()
	UiKit.caps_at(ci, Vector2(at.x, y + 40.0), "hull", 10, UiKit.FAINT)
	UiKit.steps(ci, Vector2(at.x + 36.0, y + 31.0), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 7.0, 10.0)
	var warn := _warning()
	if warn != "":
		UiKit.caps_at(ci, Vector2(at.x, at.y - 22.0), warn, 13, UiKit.BAD)
	if _gunship():
		draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
