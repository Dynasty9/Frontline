extends PilotHud
## A drone flown from the ground: what its operator sees is the camera's feed
## on a ground-station screen, with the telemetry burnt into its corners. Top
## left where she is (heading, height, ground speed, her grid); top right the
## mission clock, the data link's strength and a north arrow turned to the
## sensor's bearing; bottom right the sensor and where it looks (its mode and
## field of view, its bearing and elevation, the slant range to the ground
## there and that point's grid). Bottom left is what every vehicle has there:
## her name, her hull and her weapons. A reticle with an open centre marks the
## line of sight; an armed drone adds her missiles and lock.
##
## The feed's text is the base's GLASS_WHITE, the way ground-station video
## burns it in. Outside there's no feed, only the plain console with the same
## figures.

const KT := 1.0 / 1.852
const FT := 3.28084
const FPM := 196.85  # m/s to feet a minute
const FOV_NAMES := ["WIDE", "MED", "NAR"]
const LINK_RANGE := 1400.0  # m: past this from where she was taken over, the link fades
const LINK_POOR := 0.3

## Where the operator took her over: the link is reckoned from there, as a
## ground station's dish stays where it was set up.
var _home := Vector3.INF


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	if not _home.is_finite():
		_home = v.position
	if view.view_name() == PilotView.OUTSIDE:
		_draw_outside(ci, size)
	else:
		_draw_feed(ci, size)
	part_keys(ci, size)


func _has_cam() -> bool:
	return v.world.cam != null and v.world.cam.cam != null


func _eye() -> Vector3:
	return v.world.cam.cam.global_position if _has_cam() else v.position


func _look() -> Vector3:
	if _has_cam():
		return -v.world.cam.cam.global_basis.z
	return v.pilot_aim_dir() if view.view_name() == PilotView.SIGHT else view.aim_dir()


func _fov() -> float:
	if _has_cam():
		return v.world.cam.cam.fov
	return float(PilotView.SIGHT_FOV[view.zoom_i]) if view.view_name() == PilotView.SIGHT else 70.0


## Where the line of sight first meets the ground, out to `reach` (INF if it
## doesn't): stepped out and then pinned down by halving.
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


## A map grid for a point: metres east and north of the map's south-west
## corner (north is up the map, -z).
func _grid(p: Vector3) -> String:
	return "%04d %04d" % [clampi(int(p.x + MapDims.HALF), 0, 9999), clampi(int(MapDims.HALF - p.z), 0, 9999)]


## The link's strength, 0..1: falling off with distance from the ground
## station, better the higher she flies (more of the ground in view of the dish).
func _link() -> float:
	var d := Defs.flat(v.position - _home).length()
	return clampf(1.0 - d / (LINK_RANGE + agl() * 10.0), 0.05, 1.0)


func _knots() -> float:
	return Defs.flat(v.velocity).length() * 3.6 * KT


## The feed's fainter text: what's there to be found, not read at a glance.
func _dim() -> Color:
	return UiKit.fa(GLASS_WHITE, 0.6)


func _text(ci: CanvasItem, p: Vector2, t: String, size := 13.0, col := GLASS_WHITE) -> float:
	return UiKit.mono_at(ci, p, t, fs(size), col)


## The same, ending at `p`.
func _text_r(ci: CanvasItem, p: Vector2, t: String, size := 13.0, col := GLASS_WHITE) -> void:
	UiKit.mono_at(ci, Vector2(p.x - UiKit.mono_w(t, fs(size)), p.y), t, fs(size), col)


# --- the feed -------------------------------------------------------------------------------

func _draw_feed(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var sight := view.view_name() == PilotView.SIGHT
	part_screen(ci, size)
	# the picture's corners, ticked: a frame, not a box over the picture
	# (outside the margin the identity block and the text keep to)
	var m := Vector2(14.0, 14.0) * k
	var r := Rect2(m, size - m * 2.0)
	UiKit.ticks(ci, r, GLASS_WHITE, 30.0 * k, 0.0, 2.0)
	_draw_reticle(ci, c)
	var look := _look()
	var eye := _eye()
	var hit := _ground_hit(eye, look, 4000.0)
	var pad := Vector2(30.0, 34.0) * k
	var lh := 20.0 * k
	# top left: where she is
	var tl := r.position + pad
	_text(ci, tl, "HDG %03d" % (int(round(heading())) % 360))
	_text(ci, tl + Vector2(0, lh), "ALT %4d FT AGL" % int(round(agl() * FT)))
	_text(ci, tl + Vector2(0, lh * 2.0), "GS  %3d KT   VS %+d FPM" % [int(round(_knots())), int(round(climb() * FPM / 10.0) * 10.0)])
	_text(ci, tl + Vector2(0, lh * 3.0), "POS %s" % _grid(v.position), 13.0, _dim())
	# top right: clock, link, north
	var top_right := Vector2(r.end.x, r.position.y) + Vector2(-pad.x, pad.y)
	var secs := v.world.time
	_text_r(ci, top_right, "T+%02d:%02d:%02d" % [int(secs / 3600.0), int(fmod(secs / 60.0, 60.0)), int(fmod(secs, 60.0))])
	var link := _link()
	var lt := "LINK %3d%%" % int(round(link * 100.0))
	_text_r(ci, top_right + Vector2(0, lh * 1.2), lt, 12.0, GLASS_WHITE if link > LINK_POOR else UiKit.BAD)
	_draw_link(ci, top_right + Vector2(-UiKit.mono_w(lt, fs(12)) - 44.0 * k, lh * 1.2), link)
	_draw_north(ci, top_right + Vector2(-26.0 * k, lh * 3.4))
	# bottom right: the sensor, and where it looks
	var br := Vector2(r.end.x - pad.x, size.y - (FOOT + 16.0) * k)
	var fov := _fov()
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * size.x / maxf(size.y, 1.0)))
	var mag := tan(deg_to_rad(70.0) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	var el := rad_to_deg(asin(clampf(look.y, -1.0, 1.0)))
	var az := fposmod(-rad_to_deg(atan2(-look.x, -look.z)), 360.0)
	if hit.is_finite():
		_text_r(ci, br, "TGT ELEV %d FT" % int(round(hit.y * FT)), 13.0, _dim())
		_text_r(ci, br - Vector2(0, lh), "TGT %s" % _grid(hit))
		_text_r(ci, br - Vector2(0, lh * 2.0), "SLR %5d M" % int(round(eye.distance_to(hit))))
	else:
		_text_r(ci, br - Vector2(0, lh), "TGT ---- ----", 13.0, _dim())
		_text_r(ci, br - Vector2(0, lh * 2.0), "SLR ----- M", 13.0, _dim())
	_text_r(ci, br - Vector2(0, lh * 3.0), "SNSR AZ %03d  EL %+03d" % [int(round(az)) % 360, int(round(el))])
	_text_r(ci, br - Vector2(0, lh * 4.2), "ZOOM x%.1f   %s" % [mag, "SENSOR ON GIMBAL" if sight else "SENSOR SLAVED"], 12.0, _dim())
	var mode := "EO DAY   HFOV %.1f°" % hfov
	_text_r(ci, br - Vector2(0, lh * 5.2), mode if sight else "EO DAY   WIDE   HFOV %.1f°" % hfov, 12.0)
	if sight:
		# the gimbal's three fields, the one in use lit
		var w := 10.0 * k
		for n: String in FOV_NAMES:
			w += UiKit.mono_w(n, fs(10)) + 14.0 * k
		part_fields(ci, Vector2(br.x - UiKit.mono_w(mode, fs(12)) - w, br.y - lh * 5.2), FOV_NAMES)
	if PilotView.armed(v):
		_draw_weapon(ci, c)
	var hp := hull_frac()
	if hp <= 0.5 and fmod(v.world.time, 0.8) < 0.5:
		mono_c(ci, Vector2(c.x, r.position.y + 96.0 * k), "AIRFRAME DAMAGE" if hp > 0.25 else "AIRFRAME CRITICAL", fs(15), UiKit.WARN if hp > 0.25 else UiKit.BAD)
	if link < LINK_POOR:
		mono_c(ci, Vector2(c.x, r.position.y + 118.0 * k), "LINK DEGRADED", fs(15), UiKit.WARN)
	part_ident(ci, size, "sensor on gimbal" if sight else "ground station")


## The line of sight: four bars with the middle left open, so the reticle
## never hides what it's laid on, and a small dot at the centre.
func _draw_reticle(ci: CanvasItem, c: Vector2) -> void:
	var gap := 18.0 * k
	var arm := 60.0 * k
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ln(ci, c + d * gap, c + d * arm, GLASS_WHITE)
	ci.draw_circle(c, 2.5 * k, SHADE)
	ci.draw_circle(c, 1.5 * k, GLASS_WHITE)
	# the corner marks of the centre box
	UiKit.ticks(ci, Rect2(c - Vector2(gap, gap) * 0.6, Vector2(gap, gap) * 1.2), _dim(), 5.0 * k, 0.0, 1.0)


## The link as square steps, lit as it is strong (left of `at`'s figure).
func _draw_link(ci: CanvasItem, at: Vector2, link: float) -> void:
	UiKit.steps(ci, Vector2(at.x, at.y - 9.0 * k), link * 5.0, 5, GLASS_WHITE if link > LINK_POOR else UiKit.BAD, 5.0 * k, 9.0 * k)


## An arrow turned to north as the sensor sees it: straight up when the
## camera looks north.
func _draw_north(ci: CanvasItem, at: Vector2) -> void:
	var look := _look()
	var bearing := fposmod(-rad_to_deg(atan2(-look.x, -look.z)), 360.0)
	var d := on_ring(Vector2.ZERO, 1.0, -bearing - 90.0)
	var n := Vector2(-d.y, d.x)
	var r := 16.0 * k
	ci.draw_arc(at, r, 0.0, TAU, 24, _dim(), 1.0, true)
	ci.draw_colored_polygon(PackedVector2Array([at + d * r, at - d * r * 0.4 + n * r * 0.45, at, at - d * r * 0.4 - n * r * 0.45]), GLASS_WHITE)
	mono_c(ci, at + d * (r + 10.0 * k) + Vector2(0.0, 4.0 * k), "N", fs(11), GLASS_WHITE)


## The missiles: count and readiness under the reticle, and the lock boxed in
## red with its range when the seeker has one.
func _draw_weapon(ci: CanvasItem, c: Vector2) -> void:
	var t := tele()
	var parts: PackedStringArray = []
	if v.vdef.has("atgm"):
		var is_ready := int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0
		parts.append("MSL %d %s" % [int(t.atgm), "RDY" if is_ready else ("RELOAD" if int(t.atgm) > 0 else "EMPTY")])
	if String(v.vdef.get("mg", "")) != "":
		parts.append("GUN " + ("RDY" if float(t.mg) >= 1.0 else "---"))
	var lock: Entity = v.world.entities.get(int(t.lock))
	var locked := lock != null and not lock.gone
	if locked:
		parts.append("LOCK")
		if _has_cam():
			var p := project(lock.center_point())
			if p.is_finite():
				UiKit.ticks(ci, Rect2(p - Vector2(16, 16) * k, Vector2(32, 32) * k), UiKit.BAD, 9.0 * k, 0.0, 2.0)
				UiKit.mono_at(ci, p + Vector2(22.0, -20.0) * k, "%dm" % int(round(v.position.distance_to(lock.center_point()))), fs(11), UiKit.BAD)
	mono_c(ci, c + Vector2(0.0, 96.0 * k), "   ".join(parts), fs(13), UiKit.BAD if locked else GLASS_WHITE)


# --- outside --------------------------------------------------------------------------------

## From outside there's no feed, only the console every vehicle has: the
## compass at the top, and along the bottom how fast, how high and how good
## the link is.
func _draw_outside(ci: CanvasItem, size: Vector2) -> void:
	if PilotView.armed(v) and _has_cam():
		draw_sight(ci, size)
	part_heading(ci, size)
	var room := part_console(ci, size)
	var step := minf(150.0 * k, room.size.x / 5.0)
	var at := room.position + Vector2(18.0 * k, room.size.y - 62.0 * k)
	part_readout(ci, at, "speed", "%d" % int(round(_knots())), "kt")
	part_readout(ci, at + Vector2(step, 0.0), "height", "%d" % int(round(agl() * FT)), "ft agl")
	part_readout(ci, at + Vector2(step * 2.0, 0.0), "climb", "%+d" % int(round(climb() * FPM / 10.0) * 10.0), "fpm")
	var link := _link()
	var poor := link <= LINK_POOR
	var lx := at.x + step * 3.0
	part_readout(ci, Vector2(lx, at.y), "link", "%d" % int(round(link * 100.0)), "%", 22.0, UiKit.BAD if poor else UiKit.TEXT)
	UiKit.steps(ci, Vector2(lx, at.y + 40.0 * k), link * 8.0, 8, UiKit.BAD if poor else UiKit.GOOD, 7.0 * k, 8.0 * k)
	part_lamp(ci, at + Vector2(0.0, 52.0 * k), "link degraded", poor, UiKit.WARN)
	part_ident(ci, size, "outside")
