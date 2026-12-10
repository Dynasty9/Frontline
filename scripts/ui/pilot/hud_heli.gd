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
## Outside, the plain console: speed, height, climb and the power figures.
##
## The symbols are the base's PHOSPHOR, shaded so they read on bright ground;
## who she is, her hull and her weapons stand bottom left in every view, in the
## interface's own colours (`part_ident`), as on every other vehicle.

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
	part_keys(ci, size)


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


## The symbols' fainter shade: scales, captions, what isn't the reading itself.
func _dim() -> Color:
	return UiKit.fa(PHOSPHOR, 0.6)


## A figure's box on the symbology: shaded, so the figure reads over anything.
func _box(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, SHADE)
	ci.draw_rect(r, PHOSPHOR, false, 1.2)


# --- the pilot's helmet display -----------------------------------------------------------

func _draw_flight(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	_draw_ladder(ci, c)
	_draw_datum(ci, c)
	_draw_hover(ci, c)
	_draw_heading(ci, Vector2(c.x, 46.0 * k), 520.0 * k)
	_draw_airspeed(ci, c + Vector2(-330.0, 0.0) * k)
	_draw_ralt(ci, c + Vector2(330.0, 0.0) * k)
	_draw_power(ci, c + Vector2(-376.0, -230.0) * k)
	_draw_captions(ci, c)
	part_ident(ci, size, "pilot")


## The horizon and the ladder, in a frame that banks and pitches with her: the
## horizon drops as the nose comes up, and banking right lifts its right end
## (the world tips the other way past a banking cockpit). Rungs every ten
## degrees; those below the horizon are dashed, as on every ladder, so a
## glance tells up from down.
func _draw_ladder(ci: CanvasItem, c: Vector2) -> void:
	var ppd := LADDER_DEG * k
	var pitch_deg := rad_to_deg(v.flight_pitch)
	var reach := 165.0 * k
	ci.draw_set_transform(c, v.flight_roll, Vector2.ONE)
	var hy := pitch_deg * ppd
	if absf(hy) < reach:
		var gap := 70.0 * k
		var span := 260.0 * k
		ln(ci, Vector2(-span, hy), Vector2(-gap, hy), PHOSPHOR)
		ln(ci, Vector2(gap, hy), Vector2(span, hy), PHOSPHOR)
	var first := int(ceil((pitch_deg - reach / ppd) / float(RUNG))) * RUNG
	var last := int(floor((pitch_deg + reach / ppd) / float(RUNG))) * RUNG
	for e in range(first, last + 1, RUNG):
		if e == 0:
			continue
		var y := (pitch_deg - float(e)) * ppd
		var w := 56.0 * k
		var inner := 34.0 * k
		var tip := 7.0 * k * (1.0 if e > 0 else -1.0)  # the ends point at the horizon
		for side: float in [-1.0, 1.0]:
			var a := Vector2(side * inner, y)
			var b := Vector2(side * (inner + w), y)
			if e > 0:
				ln(ci, a, b, PHOSPHOR, 1.2)
			else:
				for i in 3:
					var t0 := float(i) / 3.0
					ln(ci, a.lerp(b, t0), a.lerp(b, t0 + 0.2), PHOSPHOR, 1.2)
			ln(ci, b, b + Vector2(0, tip), PHOSPHOR, 1.2)
			var label := "%d" % absi(e)
			var lx := side * (inner + w + 8.0 * k) - (UiKit.mono_w(label, fs(11)) if side < 0.0 else 0.0)
			UiKit.mono_at(ci, Vector2(lx, y + 4.0 * k), label, fs(11), PHOSPHOR)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# the bank scale over the top, and a pointer that stays with the horizon
	var r := 150.0 * k
	for deg: float in [-30.0, -20.0, -10.0, 0.0, 10.0, 20.0, 30.0]:
		ln(ci, on_ring(c, r, deg - 90.0), on_ring(c, r - (10.0 if int(deg) % 30 == 0 else 6.0) * k, deg - 90.0), _dim(), 1.0)
	var pa := v.flight_roll - PI * 0.5
	var pd := Vector2(cos(pa), sin(pa))
	var pn := Vector2(-pd.y, pd.x)
	var tip_p := c + pd * (r - 12.0 * k)
	ci.draw_colored_polygon(PackedVector2Array([tip_p, tip_p - pd * 9.0 * k + pn * 5.0 * k, tip_p - pd * 9.0 * k - pn * 5.0 * k]), PHOSPHOR)


## The fixed mark of her own nose: what the horizon is read against.
func _draw_datum(ci: CanvasItem, c: Vector2) -> void:
	var w := 26.0 * k
	ln(ci, c + Vector2(-w - 18.0 * k, 0), c + Vector2(-w, 0), PHOSPHOR, 2.0)
	ln(ci, c + Vector2(-w, 0), c + Vector2(-w * 0.5, 8.0 * k), PHOSPHOR, 2.0)
	ln(ci, c + Vector2(w + 18.0 * k, 0), c + Vector2(w, 0), PHOSPHOR, 2.0)
	ln(ci, c + Vector2(w, 0), c + Vector2(w * 0.5, 8.0 * k), PHOSPHOR, 2.0)
	ci.draw_circle(c, 2.0 * k, PHOSPHOR)


## The hover symbols, seen from above with the nose up the glass: the velocity
## vector from the centre is her drift over the ground (full scale 6 kt in the
## hover, 60 kt once she's moving on), and the cue at its tip is where the
## vector is going next; a ring round the centre marks the hover's scale.
func _draw_hover(ci: CanvasItem, c: Vector2) -> void:
	var fwd := Defs.dir_of(v.rotation.y)
	var right := fwd.cross(Vector3.UP)
	var vel := Defs.flat(v.velocity)
	var kt := vel.length() * 3.6 * KT
	var full := 6.0 if kt < 10.0 else 60.0
	var r := 110.0 * k
	var ppk := r / full
	var drift := Vector2(vel.dot(right), -vel.dot(fwd)) * 3.6 * KT * ppk
	if drift.length() > r:
		drift = drift.normalized() * r
	ci.draw_arc(c, r, 0.0, TAU, 48, _dim(), 1.0, true)
	if drift.length() > 2.0:
		ln(ci, c, c + drift, PHOSPHOR, 2.0)
	# the cue: where the vector will be in a second or so at this acceleration
	var a := _accel()
	var cue := drift + Vector2(a.dot(right), -a.dot(fwd)) * 3.6 * KT * ppk * 1.2
	if cue.length() > r * 1.15:
		cue = cue.normalized() * r * 1.15
	ci.draw_arc(c + cue, 6.0 * k, 0.0, TAU, 16, SHADE, 3.5, true)
	ci.draw_arc(c + cue, 6.0 * k, 0.0, TAU, 16, PHOSPHOR, 1.5, true)
	UiKit.mono_at(ci, c + Vector2(r + 6.0 * k, r * 0.72), "%d KT" % int(full), fs(10), _dim())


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
		ln(ci, Vector2(x, at.y), Vector2(x, at.y - (9.0 if major else 5.0) * k), PHOSPHOR, 1.2)
		if major:
			var label: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(d, "%02d" % int(float(d) * 0.1))
			mono_c(ci, Vector2(x, at.y - 13.0 * k), label, fs(12), PHOSPHOR)
	var text := "%03d" % (int(round(hdg)) % 360)
	var bw := UiKit.mono_w(text, fs(15)) + 12.0 * k
	_box(ci, Rect2(at.x - bw * 0.5, at.y + 6.0 * k, bw, 22.0 * k))
	mono_c(ci, Vector2(at.x, at.y + 23.0 * k), text, fs(15), PHOSPHOR)
	var off := wrapf(sight_bearing() - hdg, -180.0, 180.0)
	var hx := at.x + clampf(off, -60.0, 60.0) * px
	ci.draw_colored_polygon(PackedVector2Array([Vector2(hx, at.y + 1.0 * k), Vector2(hx - 5.0 * k, at.y - 8.0 * k), Vector2(hx + 5.0 * k, at.y - 8.0 * k)]), _dim())


## Airspeed: knots in a box, on a tape that runs past it ten knots a mark.
func _draw_airspeed(ci: CanvasItem, at: Vector2) -> void:
	var kt := _knots()
	var ppk := 2.6 * k
	var half := 120.0 * k
	var first := int(floor((kt - half / ppk) / 10.0)) * 10
	for n in range(maxi(first, 0), int(kt + half / ppk) + 10, 10):
		var y := at.y - (float(n) - kt) * ppk
		if absf(y - at.y) > half:
			continue
		var major := n % 50 == 0
		ln(ci, Vector2(at.x + 30.0 * k, y), Vector2(at.x + (30.0 - (10.0 if major else 5.0)) * k, y), PHOSPHOR, 1.0)
		if major and absf(y - at.y) > 20.0 * k:
			var label := "%d" % n
			UiKit.mono_at(ci, Vector2(at.x + 14.0 * k - UiKit.mono_w(label, fs(10)), y + 4.0 * k), label, fs(10), _dim())
	ln(ci, Vector2(at.x + 30.0 * k, at.y - half), Vector2(at.x + 30.0 * k, at.y + half), _dim(), 1.0)
	var text := "%d" % int(round(kt))
	var r := Rect2(at.x - 46.0 * k, at.y - 13.0 * k, 62.0 * k, 26.0 * k)
	_box(ci, r)
	UiKit.mono_at(ci, Vector2(r.end.x - 6.0 * k - UiKit.mono_w(text, fs(16)), at.y + 6.0 * k), text, fs(16), PHOSPHOR)
	UiKit.mono_at(ci, Vector2(r.position.x, r.position.y - 6.0 * k), "KT", fs(10), _dim())


## Radar altitude: feet in a box, the bar beside it rising from the ground to
## two hundred feet, and the climb caret on its own scale beside the bar
## (centre level, a thousand feet a minute either way at the ends).
func _draw_ralt(ci: CanvasItem, at: Vector2) -> void:
	var ft := _ralt_ft()
	var h := 240.0 * k
	var bar := Rect2(at.x - 26.0 * k, at.y - h * 0.5, 8.0 * k, h)
	ln(ci, Vector2(bar.position.x, bar.end.y), Vector2(bar.end.x + 12.0 * k, bar.end.y), PHOSPHOR)
	for n in range(0, int(RALT_SCALE) + 1, 50):
		var y := bar.end.y - float(n) / RALT_SCALE * h
		ln(ci, Vector2(bar.position.x - 6.0 * k, y), Vector2(bar.position.x, y), _dim(), 1.0)
	var fill := clampf(ft / RALT_SCALE, 0.0, 1.0) * h
	if fill > 0.5:
		ci.draw_rect(Rect2(bar.position.x, bar.end.y - fill, bar.size.x, fill), _dim())
		ln(ci, Vector2(bar.position.x, bar.end.y - fill), Vector2(bar.end.x, bar.end.y - fill), PHOSPHOR, 2.0)
	# the climb scale
	var vx := bar.end.x + 10.0 * k
	var mid := at.y
	ln(ci, Vector2(vx, mid - h * 0.5), Vector2(vx, mid + h * 0.5), _dim(), 1.0)
	for n: int in [-1000, -500, 0, 500, 1000]:
		var y := mid - float(n) / VSI_SCALE * h * 0.5
		ln(ci, Vector2(vx, y), Vector2(vx + (8.0 if n == 0 else 5.0) * k, y), _dim(), 1.0)
	var cy := mid - clampf(_fpm() / VSI_SCALE, -1.0, 1.0) * h * 0.5
	ci.draw_colored_polygon(PackedVector2Array([Vector2(vx + 2.0 * k, cy), Vector2(vx + 12.0 * k, cy - 5.0 * k), Vector2(vx + 12.0 * k, cy + 5.0 * k)]), PHOSPHOR)
	var r := Rect2(at.x + 12.0 * k, at.y - 13.0 * k, 70.0 * k, 26.0 * k)
	_box(ci, r)
	UiKit.mono_at(ci, Vector2(r.position.x + 8.0 * k, at.y + 6.0 * k), "R%d" % int(round(ft)), fs(16), PHOSPHOR if ft >= LOW_ALT_FT else UiKit.BAD)
	UiKit.mono_at(ci, Vector2(r.position.x, r.position.y - 6.0 * k), "FT AGL", fs(10), _dim())
	UiKit.mono_at(ci, Vector2(r.position.x, r.end.y + 16.0 * k), "%+d FPM" % int(round(_fpm() / 10.0) * 10.0), fs(10), _dim())


## Torque and rotor speed, top left, as the power gauges on the real display.
func _draw_power(ci: CanvasItem, at: Vector2) -> void:
	var q := _torque()
	var lx := UiKit.mono_w("100%", fs(16)) + 8.0 * k
	UiKit.mono_at(ci, at, "%3d%%" % int(round(q)), fs(16), PHOSPHOR if q < 100.0 else (UiKit.WARN if q < 115.0 else UiKit.BAD))
	UiKit.mono_at(ci, at + Vector2(lx, 0.0), "TRQ", fs(10), _dim())
	var nr := v.rotor_rpm * 100.0
	UiKit.mono_at(ci, at + Vector2(0, 22.0 * k), "%3d%%" % int(round(nr)), fs(16), PHOSPHOR if nr >= 97.0 else UiKit.WARN)
	UiKit.mono_at(ci, at + Vector2(lx, 22.0 * k), "NR", fs(10), _dim())


## The words she flashes up: the hover hold, and the cautions a pilot has to
## hear about at once.
func _draw_captions(ci: CanvasItem, c: Vector2) -> void:
	if _hover_hold():
		mono_c(ci, c + Vector2(0, 150.0 * k), "HOVER HOLD", fs(14), PHOSPHOR)
	var warn := _warning()
	if warn != "" and fmod(v.world.time, 0.8) < 0.5:
		mono_c(ci, c + Vector2(0, -170.0 * k), warn, fs(16), _warning_col(warn))


## Whether the hover hold is on, as the controls sent this tick have it.
func _hover_hold() -> bool:
	return view.pilot.controls.has(PilotInput.HOVER)


func _warning() -> String:
	var hp := hull_frac()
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


## A caution is amber; what will kill her in seconds is red.
func _warning_col(warn: String) -> Color:
	return UiKit.WARN if warn == "HULL DAMAGE" else UiKit.BAD


## The weapon line on the gunner's symbology: each station and its state.
func _draw_stores_line(ci: CanvasItem, at: Vector2) -> void:
	var t := tele()
	var parts: PackedStringArray = []
	if String(v.vdef.get("mg", "")) != "":
		parts.append("GUN " + ("RDY" if float(t.mg) >= 1.0 else "---"))
	if int(v.vdef.get("rockets", 0)) > 0:
		parts.append("RKT " + ("RDY" if float(t.rockets) >= 1.0 else "%d%%" % int(float(t.rockets) * 100.0)))
	if v.vdef.has("atgm"):
		parts.append("MSL %d %s" % [int(t.atgm), "RDY" if int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0 else "---"])
	mono_c(ci, at, "   ".join(parts), fs(12), PHOSPHOR)


# --- the gunner's sight -------------------------------------------------------------------

func _draw_gunner(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var fov: float = PilotView.SIGHT_FOV[view.zoom_i]
	var f := size.y * 0.5 / tan(deg_to_rad(fov) * 0.5)  # px per unit of tan(angle) off the axis
	part_screen(ci, size)
	_draw_fov(ci, size, fov)
	# the line-of-sight reticle: a cross with its middle left open
	var gap := 14.0 * k
	var arm := 90.0 * k
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ln(ci, c + d * gap, c + d * arm, PHOSPHOR)
		ln(ci, c + d * arm, c + d * arm + Vector2(d.y, d.x) * 6.0 * k, PHOSPHOR)
	# range to where the sight rests on the ground
	var hit := _ground_hit(_eye(), _look(), 3000.0)
	var rng := "R----" if not hit.is_finite() else "R%04d" % int(round(_eye().distance_to(hit)))
	mono_c(ci, c + Vector2(0, arm + 24.0 * k), rng, fs(14), PHOSPHOR)
	_draw_stores_line(ci, c + Vector2(0, arm + 44.0 * k))
	# the gun cross: where the gun really points (it lags the sight as it slews)
	if String(v.vdef.get("mg", "")) != "":
		var g := gun_point() if _has_cam() else c
		if g.is_finite():
			var w := 7.0 * k
			ln(ci, g + Vector2(-w, 0), g + Vector2(w, 0), PHOSPHOR, 2.0)
			ln(ci, g + Vector2(0, -w), g + Vector2(0, w), PHOSPHOR, 2.0)
	if int(v.vdef.get("rockets", 0)) > 0:
		_draw_rocket_cue(ci, size, c)
	if v.vdef.has("atgm"):
		_draw_missile(ci, c, f)
	_draw_heading(ci, Vector2(c.x, 46.0 * k), 360.0 * k)
	var el := rad_to_deg(asin(clampf(_look().y, -1.0, 1.0)))
	var az := wrapf(sight_bearing() - heading(), -180.0, 180.0)
	var x := MARGIN * k
	UiKit.mono_at(ci, Vector2(x, 120.0 * k), "AZ %+04d" % int(round(az)), fs(13), PHOSPHOR)
	UiKit.mono_at(ci, Vector2(x, 140.0 * k), "EL %+04d" % int(round(el)), fs(13), PHOSPHOR)
	UiKit.mono_at(ci, Vector2(x, 166.0 * k), "%d KT  R%d FT" % [int(round(_knots())), int(round(_ralt_ft()))], fs(11), _dim())
	var warn := _warning()
	if warn != "" and fmod(v.world.time, 0.8) < 0.5:
		mono_c(ci, Vector2(c.x, 112.0 * k), warn, fs(14), _warning_col(warn))
	part_ident(ci, size, "gunner's sight")


## The sensor's frame: brackets at the corners of the picture, and bottom
## right the field of view in use (wide, medium, narrow) with what it
## magnifies.
func _draw_fov(ci: CanvasItem, size: Vector2, fov: float) -> void:
	var m := Vector2(size.x * 0.5 - size.y * 0.55, size.y * 0.12)
	var r := Rect2(m, size - m * 2.0)
	var a := 40.0 * k
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
		ln(ci, corner, corner + Vector2(a * sx, 0), PHOSPHOR, 2.0)
		ln(ci, corner, corner + Vector2(0, a * sy), PHOSPHOR, 2.0)
	var w := -4.0 * k
	for n: String in FOV_NAMES:
		w += UiKit.mono_w(n, fs(10)) + 14.0 * k
	var at := Vector2(size.x - MARGIN * k - w, size.y - (FOOT + 18.0) * k)
	part_fields(ci, at, FOV_NAMES)
	var mag := tan(deg_to_rad(PilotView.SIGHT_FOV[0]) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	var x := at.x + UiKit.caps_at(ci, at + Vector2(0.0, -22.0 * k), "tv", fs(10), UiKit.FAINT) + 8.0 * k
	UiKit.mono_at(ci, Vector2(x, at.y - 22.0 * k), "%.0f°  x%.1f" % [fov, mag], fs(11), UiKit.TEXT)


## Rockets go where the nose points: the pipper is where a salvo would land
## with the nose as it is, and the steering cue says which way to bring the
## nose to put the pipper on the sight.
func _draw_rocket_cue(ci: CanvasItem, size: Vector2, c: Vector2) -> void:
	var nose := Defs.dir_of(v.rotation.y)
	var dir := (nose + Vector3(0, tan(v.flight_pitch) - 0.08, 0)).normalized()
	var from := v.position + Vector3(0, 1.2, 0)
	var fall := _ground_hit(from, dir, 220.0)
	if not fall.is_finite():
		fall = from + dir * 220.0
	var p := project(fall) if _has_cam() else Vector2.INF
	var inside := p.is_finite() and Rect2(Vector2.ZERO, size).grow(-30.0 * k).has_point(p)
	if inside:
		ci.draw_arc(p, 11.0 * k, 0.0, TAU, 24, SHADE, 3.5, true)
		ci.draw_arc(p, 11.0 * k, 0.0, TAU, 24, PHOSPHOR, 1.5, true)
		ci.draw_circle(p, 2.0 * k, PHOSPHOR)
	# the steering cue: an I-beam left or right of the reticle, as far off as
	# the pipper is
	var off := (p.x - c.x) if inside else (-200.0 * k if wrapf(sight_bearing() - heading(), -180.0, 180.0) > 0.0 else 200.0 * k)
	var x := c.x + clampf(off, -180.0 * k, 180.0 * k)
	var y := c.y - 120.0 * k
	ln(ci, Vector2(x, y - 10.0 * k), Vector2(x, y + 10.0 * k), PHOSPHOR, 2.0)
	ln(ci, Vector2(x - 6.0 * k, y - 10.0 * k), Vector2(x + 6.0 * k, y - 10.0 * k), PHOSPHOR, 2.0)
	ln(ci, Vector2(x - 6.0 * k, y + 10.0 * k), Vector2(x + 6.0 * k, y + 10.0 * k), PHOSPHOR, 2.0)
	UiKit.mono_at(ci, Vector2(x + 10.0 * k, y + 4.0 * k), "RKT", fs(10), _dim())


## The missile's constraint box: how far off the sight line a target may be
## for the seeker to take it. Dashed while no missile is ready, solid when one
## is, and the lock boxed in red with its range when the seeker has hold of one.
func _draw_missile(ci: CanvasItem, c: Vector2, f: float) -> void:
	var t := tele()
	var is_ready := int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0
	var half := minf(tan(0.09) * f, 260.0 * k)
	var r := Rect2(c - Vector2(half, half * 0.7), Vector2(half * 2.0, half * 1.4))
	if is_ready:
		ci.draw_rect(r, SHADE, false, 3.0)
		ci.draw_rect(r, PHOSPHOR, false, 1.5)
	else:
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			var a: Vector2 = corners[i]
			var b: Vector2 = corners[(i + 1) % 4]
			for j in 8:
				ln(ci, a.lerp(b, float(j) / 8.0), a.lerp(b, (float(j) + 0.5) / 8.0), _dim(), 1.2)
	var lock: Entity = v.world.entities.get(int(t.lock))
	var locked := lock != null and not lock.gone
	var label := "MSL %d  %s" % [int(t.atgm), "RDY" if is_ready else ("RELOAD" if int(t.atgm) > 0 else "EMPTY")]
	if locked:
		label += "  LOCK"
		if _has_cam():
			var p := project(lock.center_point())
			if p.is_finite():
				UiKit.ticks(ci, Rect2(p - Vector2(14, 14) * k, Vector2(28, 28) * k), UiKit.BAD, 9.0 * k, 0.0, 2.0)
				UiKit.mono_at(ci, p + Vector2(20.0, -18.0) * k, "%dm" % int(round(v.position.distance_to(lock.center_point()))), fs(11), UiKit.BAD)
	UiKit.mono_at(ci, Vector2(r.position.x, r.position.y - 8.0 * k), label, fs(11), UiKit.BAD if locked else (PHOSPHOR if is_ready else _dim()))


# --- outside -------------------------------------------------------------------------------

## From outside she has no helmet display, only the console every vehicle has:
## the compass at the top, and along the bottom how fast, how high, how she's
## climbing and what the engines are giving.
func _draw_outside(ci: CanvasItem, size: Vector2) -> void:
	if _gunship() and _has_cam():
		draw_sight(ci, size)
	part_heading(ci, size)
	var room := part_console(ci, size)
	var step := minf(150.0 * k, room.size.x / 6.0)
	var at := room.position + Vector2(18.0 * k, room.size.y - 62.0 * k)
	var ft := _ralt_ft()
	var q := _torque()
	var nr := v.rotor_rpm * 100.0
	part_readout(ci, at, "speed", "%d" % int(round(_knots())), "kt")
	part_readout(ci, at + Vector2(step, 0.0), "height", "%d" % int(round(ft)), "ft agl", 22.0, UiKit.TEXT if ft >= LOW_ALT_FT else UiKit.BAD)
	part_readout(ci, at + Vector2(step * 2.0, 0.0), "climb", "%+d" % int(round(_fpm() / 10.0) * 10.0), "fpm")
	part_readout(ci, at + Vector2(step * 3.0, 0.0), "torque", "%d" % int(round(q)), "%", 22.0, UiKit.TEXT if q < 100.0 else (UiKit.WARN if q < 115.0 else UiKit.BAD))
	part_readout(ci, at + Vector2(step * 4.0, 0.0), "rotor", "%d" % int(round(nr)), "%", 22.0, UiKit.TEXT if nr >= 97.0 else UiKit.WARN)
	part_lamp(ci, at + Vector2(0.0, 52.0 * k), "hover hold", _hover_hold(), UiKit.GOOD)
	var warn := _warning()
	if warn != "":
		caps_c(ci, Vector2(size.x * 0.5, 96.0 * k), warn, fs(13), _warning_col(warn))
	part_ident(ci, size, "outside")
