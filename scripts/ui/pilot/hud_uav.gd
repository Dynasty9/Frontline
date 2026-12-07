extends PilotHud
## A drone flown from the ground: what its operator sees is the camera's feed
## on a ground-station screen, with the telemetry burnt into its corners. Top
## left the platform and the sensor's mode and field of view; top right the
## mission clock, the data link's strength and a north arrow turned to the
## sensor's bearing; bottom left where she is (heading, height, ground speed);
## bottom right where the camera looks (its bearing and elevation, the slant
## range to the ground there and that point's grid). A reticle with an open
## centre marks the line of sight; an armed drone adds her missiles and lock.
##
## Outside there's no feed, only a light overlay of the same figures.

## Feed overlays are drawn white, the way ground-station video burns them in.
const FEED := Color(0.94, 0.95, 0.92)
const FEED_FAINT := Color(0.94, 0.95, 0.92, 0.55)
const SHADOW := Color(0.0, 0.0, 0.0, 0.55)
const KT := 1.0 / 1.852
const FT := 3.28084
const FOV_NAMES := ["WIDE", "MED", "NAR"]
const LINK_RANGE := 1400.0  # m: past this from where she was taken over, the link fades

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
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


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


func _text(ci: CanvasItem, p: Vector2, t: String, size := 13, col := FEED) -> float:
	return UiKit.mono_at(ci, p, t, size, col)


func _text_r(ci: CanvasItem, p: Vector2, t: String, size := 13, col := FEED) -> void:
	UiKit.mono_at(ci, Vector2(p.x - UiKit.mono_w(t, size), p.y), t, size, col)


func _line(ci: CanvasItem, a: Vector2, b: Vector2, col := FEED, w := 1.5) -> void:
	ci.draw_line(a, b, SHADOW, w + 2.0)
	ci.draw_line(a, b, col, w)


# --- the feed -------------------------------------------------------------------------------

func _draw_feed(ci: CanvasItem, size: Vector2) -> void:
	var s := size.y / 900.0
	var c := size * 0.5
	var m := Vector2(48.0, 44.0) * s
	var r := Rect2(m, size - m * 2.0 - Vector2(0, 30.0 * s))
	# the feed's frame: corner brackets, not a box over the picture
	var a := 46.0 * s
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
		var sx := 1.0 if corner.x < c.x else -1.0
		var sy := 1.0 if corner.y < c.y else -1.0
		_line(ci, corner, corner + Vector2(a * sx, 0), FEED, 2.0)
		_line(ci, corner, corner + Vector2(0, a * sy), FEED, 2.0)
	_draw_reticle(ci, c, s)
	var look := _look()
	var eye := _eye()
	var hit := _ground_hit(eye, look, 4000.0)
	var pad := Vector2(16.0, 26.0) * s
	var lh := 20.0 * s
	# top left: the platform and the sensor
	var tl := r.position + pad
	var fov := _fov()
	var aspect := size.x / maxf(size.y, 1.0)
	var hfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * aspect))
	var sight := view.view_name() == PilotView.SIGHT
	var zoom := String(FOV_NAMES[view.zoom_i]) if sight else "WIDE"
	var mag := tan(deg_to_rad(70.0) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	_text(ci, tl, v.display_name().to_upper(), 14)
	_text(ci, tl + Vector2(0, lh), "EO DAY   %s   HFOV %.1f°" % [zoom, hfov], 12)
	_text(ci, tl + Vector2(0, lh * 2.0), "ZOOM x%.1f   %s" % [mag, "SENSOR SLAVED" if not sight else "SENSOR ON GIMBAL"], 12, FEED_FAINT)
	# top right: clock, link, north
	var tr := Vector2(r.end.x, r.position.y) + Vector2(-pad.x, pad.y)
	var secs := v.world.time
	_text_r(ci, tr, "T+%02d:%02d:%02d" % [int(secs / 3600.0), int(fmod(secs / 60.0, 60.0)), int(fmod(secs, 60.0))], 13)
	var link := _link()
	var lt := "LINK %3d%%" % int(round(link * 100.0))
	_text_r(ci, tr + Vector2(0, lh * 1.2), lt, 12, FEED if link > 0.3 else UiKit.BAD)
	_draw_link(ci, tr + Vector2(-UiKit.mono_w(lt, 12) - 44.0 * s, lh * 1.2), s, link)
	_draw_north(ci, tr + Vector2(-26.0 * s, lh * 3.2), s)
	# bottom left: where she is
	var bl := Vector2(r.position.x, r.end.y) + Vector2(pad.x, -pad.y * 0.6)
	var gs := Defs.flat(v.velocity).length() * 3.6 * KT
	_text(ci, bl - Vector2(0, lh * 3.0), "HDG %03d" % (int(round(heading())) % 360), 13)
	_text(ci, bl - Vector2(0, lh * 2.0), "ALT %4d FT AGL" % int(round(agl() * FT)), 13)
	_text(ci, bl - Vector2(0, lh), "GS  %3d KT   VS %+d FPM" % [int(round(gs)), int(round(climb() * 196.85 / 10.0) * 10.0)], 13)
	_text(ci, bl, "POS %s" % _grid(v.position), 13, FEED_FAINT)
	# bottom right: where the sensor looks
	var br := r.end + Vector2(-pad.x, -pad.y * 0.6)
	var el := rad_to_deg(asin(clampf(look.y, -1.0, 1.0)))
	var az := fposmod(-rad_to_deg(atan2(-look.x, -look.z)), 360.0)
	_text_r(ci, br - Vector2(0, lh * 3.0), "SNSR AZ %03d  EL %+03d" % [int(round(az)) % 360, int(round(el))], 13)
	if hit.is_finite():
		_text_r(ci, br - Vector2(0, lh * 2.0), "SLR %5d M" % int(round(eye.distance_to(hit))), 13)
		_text_r(ci, br - Vector2(0, lh), "TGT %s" % _grid(hit), 13)
		_text_r(ci, br, "TGT ELEV %d FT" % int(round(hit.y * FT)), 13, FEED_FAINT)
	else:
		_text_r(ci, br - Vector2(0, lh * 2.0), "SLR ----- M", 13, FEED_FAINT)
		_text_r(ci, br - Vector2(0, lh), "TGT ---- ----", 13, FEED_FAINT)
	if PilotView.armed(v):
		_draw_weapon(ci, c, s, r)
	var hp := float(tele().hp) if float(tele().hp) > 0.0 else v.health_frac()
	if hp <= 0.5:
		var on := fmod(v.world.time, 0.8) < 0.5
		if on:
			var t := "AIRFRAME DAMAGE" if hp > 0.25 else "AIRFRAME CRITICAL"
			UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(t, 15) * 0.5, r.position.y + 70.0 * s), t, 15, UiKit.BAD)
	if link < 0.3:
		var t2 := "LINK DEGRADED"
		UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(t2, 15) * 0.5, r.position.y + 92.0 * s), t2, 15, UiKit.WARN)


## The line of sight: four bars with the middle left open, so the reticle
## never hides what it's laid on, and a small dot at the centre.
func _draw_reticle(ci: CanvasItem, c: Vector2, s: float) -> void:
	var gap := 18.0 * s
	var arm := 60.0 * s
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_line(ci, c + d * gap, c + d * arm, FEED, 1.5)
	ci.draw_circle(c, 2.5 * s, SHADOW)
	ci.draw_circle(c, 1.5 * s, FEED)
	# the corner marks of the centre box
	UiKit.ticks(ci, Rect2(c - Vector2(gap, gap) * 0.6, Vector2(gap, gap) * 1.2), FEED_FAINT, 5.0 * s, 0.0, 1.0)


## Five bars, filled as the link is strong.
func _draw_link(ci: CanvasItem, at: Vector2, s: float, link: float) -> void:
	for i in 5:
		var h := (4.0 + float(i) * 3.0) * s
		var rr := Rect2(at.x + float(i) * 7.0 * s, at.y - h, 5.0 * s, h)
		var on := link >= (float(i) + 0.5) / 5.0
		ci.draw_rect(rr, FEED if on else FEED_FAINT, on)


## An arrow turned to north as the sensor sees it: straight up when the
## camera looks north.
func _draw_north(ci: CanvasItem, at: Vector2, s: float) -> void:
	var look := _look()
	var bearing := fposmod(-rad_to_deg(atan2(-look.x, -look.z)), 360.0)
	var a := deg_to_rad(-bearing) - PI * 0.5
	var d := Vector2(cos(a), sin(a))
	var n := Vector2(-d.y, d.x)
	var r := 16.0 * s
	ci.draw_arc(at, r, 0.0, TAU, 24, FEED_FAINT, 1.0)
	var tip := at + d * r
	ci.draw_colored_polygon(PackedVector2Array([tip, at - d * r * 0.4 + n * r * 0.45, at, at - d * r * 0.4 - n * r * 0.45]), FEED)
	UiKit.mono_at(ci, at + d * (r + 10.0 * s) - Vector2(4.0, -4.0), "N", 11, FEED)


## The missiles: count and readiness under the reticle, and the lock boxed
## with its range when the seeker has one.
func _draw_weapon(ci: CanvasItem, c: Vector2, s: float, r: Rect2) -> void:
	var t := tele()
	var parts: PackedStringArray = []
	if v.vdef.has("atgm"):
		var ready := int(t.atgm) > 0 and float(t.atgm_ready) >= 1.0
		parts.append("MSL %d %s" % [int(t.atgm), "RDY" if ready else ("RELOAD" if int(t.atgm) > 0 else "EMPTY")])
	if String(v.vdef.get("mg", "")) != "":
		parts.append("GUN " + ("RDY" if float(t.mg) >= 1.0 else "---"))
	var lock: Entity = v.world.entities.get(int(t.lock))
	var locked := lock != null and not lock.gone
	if locked:
		parts.append("LOCK")
		if _has_cam():
			var p := project(lock.center_point())
			if p.is_finite():
				UiKit.ticks(ci, Rect2(p - Vector2(16, 16) * s, Vector2(32, 32) * s), UiKit.BAD, 9.0 * s, 0.0, 2.0)
				UiKit.mono_at(ci, p + Vector2(22.0, -20.0) * s, "%dm" % int(round(v.position.distance_to(lock.center_point()))), 11, UiKit.BAD)
	var text := "   ".join(parts)
	UiKit.mono_at(ci, Vector2(c.x - UiKit.mono_w(text, 13) * 0.5, c.y + 96.0 * s), text, 13, UiKit.BAD if locked else FEED)
	draw_weapons(ci, Vector2(r.end.x - 230.0 * s, r.end.y - 170.0 * s))


# --- outside --------------------------------------------------------------------------------

func _draw_outside(ci: CanvasItem, size: Vector2) -> void:
	if PilotView.armed(v) and _has_cam():
		draw_sight(ci, size)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	var at := Vector2(28.0, size.y - 118.0)
	UiKit.caps_at(ci, at, v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(0, 16), String(view.view_name()), 11, UiKit.FAINT)
	var y := at.y + 44.0
	var gs := Defs.flat(v.velocity).length() * 3.6 * KT
	var w := UiKit.mono_at(ci, Vector2(at.x, y), "%3d" % int(round(gs)), 26, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x + w + 6.0, y), "kt", 11, UiKit.FAINT)
	var aw := UiKit.mono_at(ci, Vector2(at.x + 120.0, y), "%4d" % int(round(agl() * FT)), 26, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x + 120.0 + aw + 6.0, y), "ft agl", 11, UiKit.FAINT)
	var link := _link()
	UiKit.caps_at(ci, Vector2(at.x, y + 18.0), "link %d%%" % int(round(link * 100.0)), 11, UiKit.DIM if link > 0.3 else UiKit.BAD)
	var hp := float(tele().hp) if float(tele().hp) > 0.0 else v.health_frac()
	UiKit.caps_at(ci, Vector2(at.x, y + 40.0), "hull", 10, UiKit.FAINT)
	UiKit.steps(ci, Vector2(at.x + 36.0, y + 31.0), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 7.0, 10.0)
	if PilotView.armed(v):
		draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
