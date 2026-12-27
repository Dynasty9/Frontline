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
## In both, the tactical picture (`HeliPicture`) stands over the world: every
## unit her side knows of, friend and enemy, marked where it is as the pilot
## looks about or the gunner lays the gun, in the symbols of the real display
## (a diamond round an enemy, a circle round a friend, the kind of unit inside),
## the enemies numbered in the order her fire-control computer would engage
## them and the next to shoot boxed. The one nearest the line of sight gets its
## data block (what it is, its range), the field-of-regard box at the foot
## shows where the head or the sight is looking against the nose and where the
## enemies are, and the cueing dots on the reticle point the way to the next to
## shoot when it's out of view. A gunship with a fire-control radar (`fcr`) has
## its page bottom right: the ground sector ahead of the nose, the bar sweeping
## across it, and what the radar has found painted where it is.
##
## Outside, the plain console: speed, height, climb and the power figures, and
## the units marked over the world.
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
const SYM := 10.0  # an enemy symbol's half-size (px on a 900 px glass); a friend's is smaller
const FRIEND_SHOWN := 900.0  # m: friends further than this are left off the helmet display
const CUE_PX := 70.0  # how near the line of sight a contact must be for its data block (px)
const IFF_PX := 26.0  # a friend this near the line of sight, in gun range: the friendly caution
const NUMBERED := 8  # enemies numbered in the firing order on the glass
const FOR_AZ := 120.0  # the field of regard: degrees either side of the nose
const FOR_UP := 20.0  # and above and below it
const FOR_DOWN := 60.0
const FCR_SECTOR := 45.0  # the radar page's sector, either side of the nose
const FCR_SCAN_S := 2.6  # one pass of the bar across the sector and back
const FCR_SCALES := [0.25, 0.5, 1.0]  # the page's range scales, shares of the radar's reach

var picture := HeliPicture.new()


func _process(dt: float) -> void:
	super._process(dt)
	if is_instance_valid(v) and view != null:
		picture.tick(v, dt)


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
	draw_contacts(ci, size)
	_draw_ladder(ci, c)
	_draw_datum(ci, c)
	_draw_hover(ci, c)
	_draw_heading(ci, Vector2(c.x, 46.0 * k), 520.0 * k)
	_draw_airspeed(ci, c + Vector2(-330.0, 0.0) * k)
	_draw_ralt(ci, c + Vector2(330.0, 0.0) * k)
	_draw_power(ci, c + Vector2(-376.0, -230.0) * k)
	_draw_captions(ci, c)
	_draw_cue_dots(ci, size, c, 30.0 * k)
	_draw_regard(ci, Vector2(c.x, size.y - (FOOT + 74.0) * k))
	if in_cab():
		part_corner(ci, size)
	else:
		_draw_fcr_page(ci, size)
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
## hear about at once. The hold stands in the status block under the power
## figures, top left, where nothing on the ground is ever marked (in the middle
## of the glass it sat on the enemies just under the nose).
func _draw_captions(ci: CanvasItem, c: Vector2) -> void:
	if _hover_hold():
		var at := c + Vector2(-376.0, -230.0 + 50.0) * k
		var t := "HOVER HOLD"
		_box(ci, Rect2(at.x - 5.0 * k, at.y - 15.0 * k, UiKit.mono_w(t, fs(13)) + 10.0 * k, 20.0 * k))
		UiKit.mono_at(ci, at, t, fs(13), PHOSPHOR)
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
	draw_contacts(ci, size)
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
	_draw_cue_dots(ci, size, c, gap + 8.0 * k)
	_draw_regard(ci, Vector2(c.x, size.y - (FOOT + 74.0) * k))
	_draw_fcr_page(ci, size)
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
	if _has_cam():
		draw_contacts(ci, size, false)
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


# --- the tactical picture on the glass -----------------------------------------------------

## Every unit in the picture, marked where it stands in the world, and the
## one nearest the line of sight with its data block (`cued`: false outside,
## where there's no sight line to cue from).
func draw_contacts(ci: CanvasItem, size: Vector2, cued := true) -> void:
	if not _has_cam():
		return
	var c := size * 0.5
	var room := Rect2(Vector2.ZERO, size).grow(-12.0 * k)
	var best: Dictionary = {}
	var best_px := CUE_PX * k
	var best_at := Vector2.INF
	for i in range(picture.contacts.size() - 1, -1, -1):  # (the most dangerous drawn last, on top)
		var con: Dictionary = picture.contacts[i]
		if not con.hostile and float(con.range) > FRIEND_SHOWN:
			continue
		var p := project(con.pos)
		if not p.is_finite() or not room.has_point(p):
			continue
		_symbol(ci, p, con, SYM * k)
		var pri := int(con.pri)
		if pri == 1:
			UiKit.ticks(ci, Rect2(p - Vector2.ONE * SYM * 1.6 * k, Vector2.ONE * SYM * 3.2 * k), PHOSPHOR, 6.0 * k, 0.0, 1.5)
		if pri >= 1 and pri <= NUMBERED:
			UiKit.mono_at(ci, p + Vector2(SYM * 1.5, -SYM * 0.9) * k, "%d" % pri, fs(10), PHOSPHOR)
		var off := p.distance_to(c)
		if cued and off < best_px:
			best_px = off
			best = con
			best_at = p
	if not best.is_empty():
		_draw_data_block(ci, best, best_at, best_px)


## The cued contact's data block, beside it: what it is and its range, and the
## friendly caution when the sight is on one of ours inside the gun's reach.
func _draw_data_block(ci: CanvasItem, con: Dictionary, p: Vector2, off: float) -> void:
	var rng := int(round(float(con.range)))
	var code: String = HeliPicture.CODE[con.kind]
	var top := "%s %s" % [("TGT %d" % int(con.pri)) if con.hostile else "FRND", code]
	var low := "R%04d  %s" % [rng, String(con.name).to_upper()]
	if con.hostile and bool(con.fcr):
		top += "  FCR"
	if bool(con.moving):
		top += "  MOV"
	var at := p + Vector2(SYM * 2.0, SYM * 2.4) * k
	var col := PHOSPHOR if con.hostile else _dim()
	UiKit.mono_at(ci, at, top, fs(11), col)
	UiKit.mono_at(ci, at + Vector2(0.0, 15.0 * k), low, fs(11), col)
	var reach := float(Defs.WEAPONS.get(String(v.vdef.get("mg", "")), {}).get("range", 0.0))
	if not con.hostile and off < IFF_PX * k and rng < reach * 1.5 and fmod(v.world.time, 0.6) < 0.4:
		mono_c(ci, Vector2(p.x, p.y - SYM * 3.0 * k), "FRIENDLY", fs(14), UiKit.WARN)


## A contact's symbol: the frame says whose it is (a diamond round an enemy, a
## circle round a friend, as the NATO symbols have it) and the mark inside
## what it is. A friend's is smaller and fainter: the enemy is what's looked for.
func _symbol(ci: CanvasItem, p: Vector2, con: Dictionary, s: float) -> void:
	var hostile: bool = con.hostile
	var col := PHOSPHOR if hostile else UiKit.fa(PHOSPHOR, 0.62)
	var r := s if hostile else s * 0.78
	if hostile:
		_shape(ci, PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), col, 1.6)
	else:
		ci.draw_arc(p, r, 0.0, TAU, 20, SHADE, 3.2, true)
		ci.draw_arc(p, r, 0.0, TAU, 20, col, 1.2, true)
	_glyph(ci, p, int(con.kind), r * 0.55, col)


## The mark for each kind of unit, `h` its half-size: tracks under a hull, a
## hull on wheels, an air-defence dish, a rotor over a body, a drone's
## chevron, a hull on the water, the infantry's cross.
func _glyph(ci: CanvasItem, p: Vector2, kind: int, h: float, col: Color) -> void:
	match kind:
		HeliPicture.Kind.TRACKED:
			_shape(ci, PackedVector2Array([p + Vector2(-h, -h * 0.45), p + Vector2(h, -h * 0.45), p + Vector2(h, h * 0.15), p + Vector2(-h, h * 0.15)]), col)
			ci.draw_arc(p + Vector2(-h * 0.55, h * 0.5), h * 0.35, PI * 0.5, PI * 1.5, 8, col, 1.0, true)
			ci.draw_arc(p + Vector2(h * 0.55, h * 0.5), h * 0.35, -PI * 0.5, PI * 0.5, 8, col, 1.0, true)
			ci.draw_line(p + Vector2(-h * 0.55, h * 0.85), p + Vector2(h * 0.55, h * 0.85), col, 1.0, true)
		HeliPicture.Kind.WHEELED:
			_shape(ci, PackedVector2Array([p + Vector2(-h, -h * 0.45), p + Vector2(h, -h * 0.45), p + Vector2(h, h * 0.2), p + Vector2(-h, h * 0.2)]), col)
			ci.draw_arc(p + Vector2(-h * 0.5, h * 0.6), h * 0.25, 0.0, TAU, 8, col, 1.0, true)
			ci.draw_arc(p + Vector2(h * 0.5, h * 0.6), h * 0.25, 0.0, TAU, 8, col, 1.0, true)
		HeliPicture.Kind.AIR_DEFENCE:
			ci.draw_arc(p + Vector2(0, h * 0.5), h * 0.9, PI, TAU, 12, col, 1.2, true)
			ci.draw_line(p + Vector2(-h, h * 0.5), p + Vector2(h, h * 0.5), col, 1.2, true)
			ci.draw_line(p + Vector2(0, h * 0.5), p + Vector2(0, -h * 0.9), col, 1.2, true)
		HeliPicture.Kind.HELO:
			ci.draw_line(p + Vector2(-h * 1.1, -h * 0.6), p + Vector2(h * 1.1, -h * 0.6), col, 1.4, true)
			ci.draw_line(p + Vector2(0, -h * 0.6), p + Vector2(0, -h * 0.1), col, 1.2, true)
			ci.draw_arc(p + Vector2(-h * 0.2, h * 0.3), h * 0.4, 0.0, TAU, 10, col, 1.2, true)
			ci.draw_line(p + Vector2(h * 0.2, h * 0.3), p + Vector2(h * 1.0, h * 0.3), col, 1.2, true)
		HeliPicture.Kind.UAV:
			ci.draw_polyline(PackedVector2Array([p + Vector2(-h, -h * 0.4), p + Vector2(0, h * 0.5), p + Vector2(h, -h * 0.4)]), col, 1.4, true)
		HeliPicture.Kind.BOAT:
			_shape(ci, PackedVector2Array([p + Vector2(-h, -h * 0.2), p + Vector2(h, -h * 0.2), p + Vector2(h * 0.6, h * 0.5), p + Vector2(-h * 0.6, h * 0.5)]), col)
		_:
			ci.draw_line(p + Vector2(-h * 0.8, -h * 0.6), p + Vector2(h * 0.8, h * 0.6), col, 1.2, true)
			ci.draw_line(p + Vector2(-h * 0.8, h * 0.6), p + Vector2(h * 0.8, -h * 0.6), col, 1.2, true)


## A closed outline, shaded under so it reads on bright ground.
func _shape(ci: CanvasItem, pts: PackedVector2Array, col: Color, w := 1.0) -> void:
	pts.append(pts[0])
	ci.draw_polyline(pts, SHADE, w + 2.0, true)
	ci.draw_polyline(pts, col, w, true)


## Where a world point lies off the nose: degrees right of it (x) and up (y).
func _off_nose(p: Vector3) -> Vector2:
	var d := p - _eye()
	var az := wrapf(-rad_to_deg(atan2(-d.x, -d.z)) - heading(), -180.0, 180.0)  # (the same way round as `heading`)
	var el := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	return Vector2(az, el)


## The cueing dots: four round the reticle, and those on the side the next to
## shoot lies lit, so the eyes know which way to turn when it isn't in view.
func _draw_cue_dots(ci: CanvasItem, size: Vector2, c: Vector2, r: float) -> void:
	if picture.nts.is_empty() or not _has_cam():
		return
	var p := project(picture.nts.pos)
	if p.is_finite() and Rect2(Vector2.ZERO, size).grow(-40.0 * k).has_point(p):
		return  # (in view: its box is cue enough)
	# which way to turn, as the camera sees it: right/left and up/down
	var cam := v.world.cam.cam
	var local: Vector3 = cam.global_transform.affine_inverse() * Vector3(picture.nts.pos)
	var want := Vector2(local.x, -local.y)
	if local.z > 0.0 and absf(want.x) < 0.001:
		want.x = 1.0  # (dead astern: either way round)
	want = want.normalized()
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var lit := d.dot(want) > 0.38
		var at := c + d * r
		if lit:
			ci.draw_circle(at, 3.6 * k, SHADE)
			ci.draw_circle(at, 2.6 * k, PHOSPHOR)
		else:
			ci.draw_arc(at, 2.4 * k, 0.0, TAU, 10, _dim(), 1.0, true)


## The field-of-regard box at the foot of the glass: the space the head and the
## sight can look into, the nose at the cross in it; the box inside it is
## where the view looks now, and the dots in it the enemies in the picture.
func _draw_regard(ci: CanvasItem, at: Vector2) -> void:
	if not _has_cam():
		return
	var w := 150.0 * k
	var per := w / (FOR_AZ * 2.0)  # px a degree
	var h := (FOR_UP + FOR_DOWN) * per
	var box := Rect2(at.x - w * 0.5, at.y - h * 0.5, w, h)
	var nose := Vector2(at.x, box.position.y + FOR_UP * per)
	ci.draw_rect(box, SHADE)
	ci.draw_rect(box, _dim(), false, 1.0)
	ln(ci, nose + Vector2(-5.0 * k, 0), nose + Vector2(5.0 * k, 0), _dim(), 1.0)
	ln(ci, nose + Vector2(0, -4.0 * k), nose + Vector2(0, 4.0 * k), _dim(), 1.0)
	for con: Dictionary in picture.contacts:
		if not con.hostile:
			continue
		var o := _off_nose(con.pos)
		var q := nose + Vector2(clampf(o.x, -FOR_AZ, FOR_AZ), -clampf(o.y, -FOR_DOWN, FOR_UP)) * per
		ci.draw_circle(q, (2.6 if int(con.pri) == 1 else 1.7) * k, PHOSPHOR)
	# the view's own box: as wide as the camera sees, where it looks
	var cam := v.world.cam.cam
	var look := _off_nose(_eye() + _look() * 100.0)
	var vfov := cam.fov
	var aspect := ci.get_viewport_rect().size.aspect()
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(vfov) * 0.5) * aspect))
	var fc := nose + Vector2(clampf(look.x, -FOR_AZ, FOR_AZ), -clampf(look.y, -FOR_DOWN, FOR_UP)) * per
	var fs_box := Vector2(maxf(hfov * per, 4.0 * k), maxf(vfov * per, 3.0 * k))
	var fr := Rect2(fc - fs_box * 0.5, fs_box).intersection(box.grow(1.0))
	ci.draw_rect(fr, PHOSPHOR, false, 1.4)
	UiKit.mono_at(ci, Vector2(box.position.x, box.position.y - 5.0 * k), "%d HOSTILE" % picture.hostiles, fs(9), _dim())
	var fr_t := "%d FRIEND" % picture.friends
	UiKit.mono_at(ci, Vector2(box.end.x - UiKit.mono_w(fr_t, fs(9)), box.position.y - 5.0 * k), fr_t, fs(9), _dim())


# --- the fire-control radar page -----------------------------------------------------------

## Whether she carries a fire-control radar.
func has_fcr() -> bool:
	return HeliRadar.reach(v) > 0.0


## The radar's ground page, bottom right: the sector ahead of the nose as a
## wedge from her at its point, range arcs a quarter of the reach apart, the
## bar sweeping across it, and in it every unit the picture has: enemies the
## radar itself holds bright with their place in the firing order, those only
## the data link knows of faint, and friends in their circles.
func _draw_fcr_page(ci: CanvasItem, size: Vector2) -> void:
	if has_fcr():
		var box := Vector2(260.0, 196.0) * k
		_draw_fcr(ci, Rect2(size - Vector2(MARGIN, FOOT + 54.0) * k - box, box))


## That page over `room`.
func _draw_fcr(ci: CanvasItem, room: Rect2) -> void:
	var reach := HeliRadar.reach(v)
	var w := room.size.x
	var h := room.size.y
	ci.draw_rect(room, TUBE)
	ci.draw_rect(room, UiKit.fa(PHOSPHOR, 0.35), false, 1.0)
	var o := Vector2(room.position.x + w * 0.5, room.end.y - 12.0 * k)
	var r := h - 36.0 * k
	var shown := _fcr_scale(reach)
	var px := r / shown
	var hdg := heading()
	# the wedge and its arcs
	for i in range(1, 5):
		var rr := r * float(i) / 4.0
		ci.draw_arc(o, rr, deg_to_rad(-90.0 - FCR_SECTOR), deg_to_rad(-90.0 + FCR_SECTOR), 24, UiKit.fa(PHOSPHOR, 0.8 if i == 4 else 0.25), 1.0, true)
	for deg: float in [-FCR_SECTOR, FCR_SECTOR]:
		ci.draw_line(o, on_ring(o, r, deg - 90.0), UiKit.fa(PHOSPHOR, 0.8), 1.0, true)
	for deg: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		ci.draw_line(on_ring(o, r, deg - 90.0), on_ring(o, r + (6.0 if deg == 0.0 else 3.0) * k, deg - 90.0), UiKit.fa(PHOSPHOR, 0.7), 1.0, true)
	# the scan bar, back and forth across the sector
	var phase := fposmod(v.world.time / FCR_SCAN_S, 1.0)
	var bar := (absf(phase * 2.0 - 1.0) * 2.0 - 1.0) * FCR_SECTOR
	if v.is_air():
		ci.draw_line(o, on_ring(o, r, bar - 90.0), UiKit.fa(PHOSPHOR, 0.55), 2.0, true)
	# the contacts, where they are off the nose
	var yaw := v.rotation.y
	var found := 0
	for i in range(picture.contacts.size() - 1, -1, -1):
		var con: Dictionary = picture.contacts[i]
		var d := Defs.flat(Vector3(con.pos) - v.position)
		var dist := d.length()
		if dist > shown or dist < 1.0:
			continue
		var ahead := -d.x * sin(yaw) - d.z * cos(yaw)
		var right := d.x * cos(yaw) - d.z * sin(yaw)
		var brg := rad_to_deg(atan2(right, ahead))
		if absf(brg) > FCR_SECTOR:
			continue
		if int(con.kind) == HeliPicture.Kind.INFANTRY:
			continue  # (the radar sees hulls, not men)
		var p := on_ring(o, dist * px, brg - 90.0)
		var held: bool = con.fcr
		if con.hostile and held:
			found += 1
		var s := 6.5 * k
		if con.hostile and not held:
			_glyph(ci, p, int(con.kind), s * 0.6, UiKit.fa(PHOSPHOR, 0.4))
			continue
		_symbol(ci, p, con, s)
		if int(con.pri) >= 1 and int(con.pri) <= 16:
			UiKit.mono_at(ci, p + Vector2(s + 2.0 * k, -s * 0.4), "%d" % int(con.pri), fs(9), PHOSPHOR)
		if int(con.pri) == 1:
			UiKit.ticks(ci, Rect2(p - Vector2.ONE * s * 1.7, Vector2.ONE * s * 3.4), PHOSPHOR, 4.0 * k, 0.0, 1.2)
	# herself at the point, and what the set is doing in the corners
	ci.draw_colored_polygon(PackedVector2Array([o + Vector2(0, -6.0 * k), o + Vector2(-4.0 * k, 3.0 * k), o + Vector2(4.0 * k, 3.0 * k)]), PHOSPHOR)
	var f := fs(10)
	var top := room.position.y + 15.0 * k
	var lx := room.position.x + 8.0 * k
	var rx := room.end.x - 8.0 * k
	UiKit.mono_at(ci, Vector2(lx, top), "FCR GTM", f, PHOSPHOR if v.is_air() else _dim())
	var rt := "%03d  R%d" % [int(round(hdg)) % 360, int(round(shown))]
	UiKit.mono_at(ci, Vector2(rx - UiKit.mono_w(rt, f), top), rt, f, _dim())
	var foot := room.end.y - 6.0 * k
	UiKit.mono_at(ci, Vector2(lx, foot), "TGT %d" % found if v.is_air() else "STBY", f, PHOSPHOR if found > 0 else _dim())
	var nts := picture.nts
	if not nts.is_empty():
		var nt := "NTS %s %d" % [HeliPicture.CODE[nts.kind], int(round(float(nts.range)))]
		UiKit.mono_at(ci, Vector2(rx - UiKit.mono_w(nt, f), foot), nt, f, PHOSPHOR)


## The cockpit's own two screens: the flight page on the left one; on the
## right the radar's ground page, or the engine's gauges if she has no radar.
func draw_panel(ci: CanvasItem, size: Vector2, screen: int) -> void:
	var glass := k
	k = size.y / 260.0
	var room := Rect2(Vector2.ZERO, size)
	if screen == 0:
		_draw_flight_page(ci, room)
	elif has_fcr():
		_draw_fcr(ci, room)
	else:
		_draw_engine_page(ci, room)
	k = glass


## The horizon behind her nose, her speed, height and heading.
func _draw_flight_page(ci: CanvasItem, room: Rect2) -> void:
	var c := room.size * 0.5
	var far := room.size.length()
	var roll := v.model.rotation.z if v.model else 0.0
	var pitch := v.model.rotation.x if v.model else 0.0
	ci.draw_rect(room, SKY_PAGE)
	# (banking right, the world tips to the left past her)
	var along := Vector2.RIGHT.rotated(roll)
	var down := along.orthogonal() * -1.0
	var per_deg := 2.6 * k
	var level := c + down * rad_to_deg(pitch) * per_deg
	ci.draw_colored_polygon(PackedVector2Array([level - along * far, level + along * far, level + along * far + down * far * 2.0, level - along * far + down * far * 2.0]), GROUND_PAGE)
	ci.draw_line(level - along * far, level + along * far, GLASS_WHITE, 2.0 * k, true)
	for deg: int in [-30, -20, -10, 10, 20, 30]:
		var at := level - down * float(deg) * per_deg
		ci.draw_line(at - along * 22.0 * k, at + along * 22.0 * k, GLASS_WHITE, 1.0 * k, true)
	for side: float in [-1.0, 1.0]:
		ci.draw_line(c + Vector2(side * 14.0 * k, 0.0), c + Vector2(side * 38.0 * k, 0.0), GLASS_AMBER, 3.0 * k, true)
	ci.draw_circle(c, 2.5 * k, GLASS_AMBER)
	var ink := Color(0.0, 0.0, 0.0, 0.8)
	var y := c.y - 13.0 * k
	for box: Array in [[5.0 * k, "%3d" % int(round(_knots())), "KT"], [room.size.x - 63.0 * k, "%4d" % int(round(_ralt_ft())), "FT"]]:
		ci.draw_rect(Rect2(float(box[0]), y, 58.0 * k, 26.0 * k), ink)
		UiKit.mono_at(ci, Vector2(float(box[0]) + 5.0 * k, y + 20.0 * k), String(box[1]), fs(19), PHOSPHOR)
		UiKit.mono_at(ci, Vector2(float(box[0]) + 5.0 * k, y - 5.0 * k), String(box[2]), fs(11), GLASS_WHITE)
	ci.draw_rect(Rect2(c.x - 27.0 * k, 4.0 * k, 54.0 * k, 25.0 * k), ink)
	mono_c(ci, Vector2(c.x, 23.0 * k), "%03d" % (int(round(heading())) % 360), fs(18), PHOSPHOR)
	ci.draw_rect(Rect2(0.0, room.size.y - 27.0 * k, room.size.x, 27.0 * k), ink)
	UiKit.mono_at(ci, Vector2(8.0 * k, room.size.y - 8.0 * k), "TRQ %d" % int(round(_torque())), fs(15), PHOSPHOR if _torque() < 100.0 else UiKit.WARN)
	var climbing := "%+d FPM" % int(round(_fpm() / 10.0) * 10.0)
	UiKit.mono_at(ci, Vector2(room.size.x - 8.0 * k - UiKit.mono_w(climbing, fs(15)), room.size.y - 8.0 * k), climbing, fs(15), PHOSPHOR)


const SKY_PAGE := Color(0.05, 0.2, 0.42)
const GROUND_PAGE := Color(0.2, 0.12, 0.05)


## The engine and rotor as columns, and what she's hurt by.
func _draw_engine_page(ci: CanvasItem, room: Rect2) -> void:
	ci.draw_rect(room, TUBE)
	mono_c(ci, Vector2(room.size.x * 0.5, 22.0 * k), "ENGINE", fs(14), _dim())
	var hp := hull_frac()
	var columns := [["TRQ", _torque() / 120.0, _torque(), 0.84], ["NR", v.rotor_rpm / 1.2, v.rotor_rpm * 100.0, 0.95],
		["TGT", 0.5 + (1.0 - hp) * 0.45, 520.0 + (1.0 - hp) * 380.0, 0.8], ["FUEL", 0.72, 72.0, 2.0]]
	var top := 44.0 * k
	var tall := room.size.y - 104.0 * k
	for i in columns.size():
		var x := room.size.x * (0.14 + 0.24 * i)
		var frac := clampf(float(columns[i][1]), 0.0, 1.0)
		var col := UiKit.WARN if frac > float(columns[i][3]) else PHOSPHOR
		ci.draw_rect(Rect2(x - 9.0 * k, top, 18.0 * k, tall), _dim(), false, 1.0 * k)
		ci.draw_rect(Rect2(x - 9.0 * k, top + tall * (1.0 - frac), 18.0 * k, tall * frac), col)
		mono_c(ci, Vector2(x, top + tall + 20.0 * k), "%d" % int(round(float(columns[i][2]))), fs(14), col)
		mono_c(ci, Vector2(x, top + tall + 38.0 * k), String(columns[i][0]), fs(11), _dim())
	var warn := _warning()
	if warn != "":
		mono_c(ci, Vector2(room.size.x * 0.5, room.size.y - 6.0 * k), warn, fs(13), _warning_col(warn))


## The range scale the page is on: the shortest that still holds every enemy
## ahead in the sector (the crew step it out as contacts come in further off).
func _fcr_scale(reach: float) -> float:
	var far := 0.0
	var yaw := v.rotation.y
	for con: Dictionary in picture.contacts:
		if not con.hostile or int(con.kind) == HeliPicture.Kind.INFANTRY:
			continue
		var d := Defs.flat(Vector3(con.pos) - v.position)
		var ahead := -d.x * sin(yaw) - d.z * cos(yaw)
		if ahead > d.length() * HeliRadar.SECTOR:
			far = maxf(far, d.length())
	for share: float in FCR_SCALES:
		if far * 1.15 <= reach * share:
			return reach * share
	return reach
