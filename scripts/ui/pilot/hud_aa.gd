extends "res://scripts/ui/pilot/hud_armour.gd"
## What the crew of an anti-aircraft vehicle have in front of them: the
## search radar's scope with its sweep going round and every aircraft this
## side can see painted on it, the optical sight with its lead rings for the
## guns, and the missile's seeker, which growls at an aircraft near the sight
## line and boxes the one a missile is flying at.
##
## The hull is an armoured vehicle's, so the driver's console and the marks
## seen from the hatch are that HUD's; the scope takes the console's
## right-hand end in every view.

const SWEEP_S := 3.0  # seconds for the aerial to go round once
const SCAN_EVERY := 0.25  # how often the plot is brought up to date
## What the seeker will take, as the host judges a launch (Vehicle._pilot_missile).
const SEEKER_CONE := 0.09
const SEEKER_NEAR := 22.0
## The lead rings: a crossing aircraft at this speed (km/h) is held on its ring.
const RING_TEXT := ["100", "200", "300"]

var contacts: Array[Entity] = []  # aircraft on the plot
var seeker: Entity = null  # what the seeker is growling at
var _scan_wait := 0.0
var _sweep := 0.0


func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	t = tele()
	_scan(_dt)
	_sweep = fposmod(_sweep + _dt * TAU / SWEEP_S, TAU)
	match view.view_name():
		PilotView.SIGHT:
			draw_air_sight(ci, size)
		PilotView.SEAT:
			draw_driver(ci, size)
		_:
			draw_overlay(ci, size)
			_seeker_marks(ci, size * 0.5, INF)
	if has_radar():
		draw_scope(ci, scope_at(size), scope_r(size))
	part_keys(ci, size)


# --- what the instruments read ------------------------------------------------------------

## A search radar comes with the missiles; a gun on a pickup is laid by eye.
func has_radar() -> bool:
	return v.vdef.has("sam")


func scoped() -> bool:
	return has_radar()


func sam_reach() -> float:
	return float(v.vdef.get("sam_range", 160.0))


## How far out the scope shows (m).
func scope_reach() -> float:
	return sam_reach() * 1.5


## Bring the plot up to date: every aircraft in reach that this side can see,
## and of the hostile ones, the one nearest the sight line for the seeker.
func _scan(dt: float) -> void:
	_scan_wait -= dt
	if _scan_wait > 0.0:
		return
	_scan_wait = SCAN_EVERY
	contacts.clear()
	seeker = null
	var reach := scope_reach()
	var from := v.turret_pos()
	var dir := v.pilot_aim_dir()
	var best := SEEKER_CONE
	var armed_sam := int(t.get("sam", 0)) > 0
	for group: Array in [v.world.vehicles, v.world.drones]:
		for e: Entity in group:
			if e == v or e.gone or not e.visible_to_team(v.team):
				continue
			if e is Vehicle and not (e as Vehicle).is_air():
				continue
			var to := e.center_point() - from
			if Defs.flat(to).length() > reach:
				continue
			contacts.append(e)
			var far := to.length()
			if armed_sam and e.is_hostile_to(v.team) and far >= SEEKER_NEAR and far <= sam_reach():
				var off := dir.angle_to(to)
				if off < best:
					best = off
					seeker = e


func _live(e: Entity) -> bool:
	return e != null and is_instance_valid(e) and not e.gone


# --- the radar scope ----------------------------------------------------------------------

## The plan position indicator: the vehicle at the middle, the sight line up
## the scope, range rings, the sweep with its afterglow, and a blip for each
## aircraft, brightest as the sweep passes and fading until it comes round.
func draw_scope(ci: CanvasItem, c: Vector2, r: float) -> void:
	var reach := scope_reach()
	part_scope(ci, c, r, 3, "radar", "%d M" % int(reach))
	ci.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), UiKit.fa(PHOSPHOR, 0.14), 1.0)
	ci.draw_line(c - Vector2(0, r), c + Vector2(0, r), UiKit.fa(PHOSPHOR, 0.14), 1.0)
	part_sweep(ci, c, r, rad_to_deg(_sweep))
	# the sight line is up the scope; north and the bow are marked on the rim
	var sight := v.rotation.y + v.turret_yaw
	_rim_mark(ci, c, r, sight, "N", UiKit.DIM)
	_rim_mark(ci, c, r, v.turret_yaw, "", UiKit.ACCENT)
	# the missiles' reach, as an arc across the sight line
	ci.draw_arc(c, r * sam_reach() / reach, -PI * 0.5 - 0.5, -PI * 0.5 + 0.5, 12, UiKit.fa(PHOSPHOR, 0.6), 1.0, true)
	var fwd := Vector2(-sin(sight), -cos(sight))
	var right := Vector2(cos(sight), -sin(sight))
	var lock := locked()
	var box := Rect2(-5.0 * k, -5.0 * k, 10.0 * k, 10.0 * k)
	for e in contacts:
		if not _live(e):
			continue
		var rel := Vector2(e.position.x - v.position.x, e.position.z - v.position.z)
		var plot := Vector2(rel.dot(right), -rel.dot(fwd)) / reach
		if plot.length() > 1.0:
			continue
		var p := c + plot * r
		var behind := fposmod(_sweep - atan2(plot.x, -plot.y), TAU)
		var glow := lerpf(1.0, 0.3, behind / TAU)
		if e.is_hostile_to(v.team):
			ci.draw_rect(Rect2(p - Vector2(3, 3) * k, Vector2(6, 6) * k), UiKit.fa(UiKit.BAD, glow))
		else:
			ci.draw_arc(p, 3.5 * k, 0.0, TAU, 10, UiKit.fa(PHOSPHOR, glow), 1.5, true)
		if e == lock:
			UiKit.ticks(ci, Rect2(p + box.position, box.size), UiKit.BAD, 4.0 * k, 2.0 * k)
		elif e == seeker:
			UiKit.ticks(ci, Rect2(p + box.position, box.size), UiKit.WARN, 4.0 * k, 2.0 * k)
	mono_c(ci, Vector2(c.x, c.y + r + 19.0 * k), "%d AIR" % contacts.size(), fs(10), UiKit.DIM if contacts.is_empty() else UiKit.WARN)


## A mark on the scope's rim at a bearing `yaw` to the left of straight up.
func _rim_mark(ci: CanvasItem, c: Vector2, r: float, yaw: float, label: String, col: Color) -> void:
	# (a world bearing of 0 is north; the scope is turned by the sight's own)
	var dir := Vector2(sin(yaw), -cos(yaw))
	ci.draw_line(c + dir * (r - 5.0 * k), c + dir * (r + 5.0 * k), col, 1.5 * k, true)
	if label != "":
		mono_c(ci, c + dir * (r - 13.0 * k) + Vector2(0.0, 4.0 * k), label, fs(9), col)


# --- the optical sight --------------------------------------------------------------------

func draw_air_sight(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var r := sight_r(size)
	var f := sight_scale(size)
	_range(_dt)
	_rings(ci, c, r)
	_lay_mark(ci, c, r, f)
	_seeker_marks(ci, c, r - 24.0 * k)
	part_eyepiece(ci, size, c, r)
	part_heading(ci, size)
	part_ident(ci, size, "AIR DEFENCE SIGHT")
	_air_readouts(ci, size)
	# the turret over the hull stands on the scope where she carries one
	if has_radar():
		_hull_panel(ci, scope_at(size) - Vector2(0.0, scope_r(size) + 36.0 * k), 72.0 * k)
	else:
		_hull_panel(ci, Vector2(scope_at(size).x, size.y - (FOOT + 18.0) * k), 88.0 * k)


## The lead rings: a dot for an aircraft coming straight in, a ring for each
## hundred km/h it crosses at, and spokes to judge its course against.
func _rings(ci: CanvasItem, c: Vector2, r: float) -> void:
	var col := GLASS_AMBER
	ci.draw_circle(c, 3.0 * k, SHADE)
	ci.draw_circle(c, 2.0 * k, col)
	for i in 3:
		var rr := r * 0.17 * float(i + 1)
		ci.draw_arc(c, rr, 0.0, TAU, 72, SHADE, 3.0, true)
		ci.draw_arc(c, rr, 0.0, TAU, 72, col, 1.2, true)
		UiKit.mono_at(ci, c + Vector2(4.0 * k, -rr - 4.0 * k), String(RING_TEXT[i]), fs(9), col)
	for i in 12:
		var a := float(i) * TAU / 12.0
		var dir := Vector2(sin(a), -cos(a))
		var cardinal := i % 3 == 0
		ln(ci, c + dir * r * (0.06 if cardinal else 0.17), c + dir * r * (0.6 if cardinal else 0.51), col, 1.4)


## The seeker: a ring that sits on the aircraft it growls at, and a box on
## the one a missile is flying at. `within`: only inside this far of the
## middle of the glass (the sight's picture).
func _seeker_marks(ci: CanvasItem, c: Vector2, within: float) -> void:
	if not v.vdef.has("sam"):
		return
	var lock := locked()
	if lock != null:
		var p := on_glass(lock.center_point())
		if p.is_finite() and p.distance_to(c) < within:
			UiKit.ticks(ci, Rect2(p - Vector2(18, 18) * k, Vector2(36, 36) * k), UiKit.BAD, 9.0 * k, 0.0, 1.5)
			caps_c(ci, p + Vector2(0.0, 34.0 * k), "lock", fs(11), UiKit.BAD)
	if _live(seeker) and seeker != lock:
		var p := on_glass(seeker.center_point())
		if p.is_finite() and p.distance_to(c) < within:
			# the ring tightens and slackens with the tone
			var beat := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.02)
			var rr := (20.0 + beat * 3.0) * k
			ci.draw_arc(p, rr, 0.0, TAU, 28, SHADE, 3.5, true)
			ci.draw_arc(p, rr, 0.0, TAU, 28, GLASS_AMBER, 1.5, true)
			caps_c(ci, p + Vector2(0.0, 40.0 * k), "tone", fs(11), GLASS_AMBER)


## The readouts beside the eyepiece, standing on the identity block: the
## field selected, and for the missiles what the seeker has (its name, how
## far, how high, how fast) with a lamp for its tone and one for a lock. A
## gun laid by eye gets the laser's range instead.
func _air_readouts(ci: CanvasItem, size: Vector2) -> void:
	var x := MARGIN * k
	var y := stand_y(size) - 22.0 * k
	if not v.vdef.has("sam"):
		part_readout(ci, Vector2(x, y - 28.0 * k), "range", range_text(), "m")
		_fields(ci, Vector2(x, y - 58.0 * k))
		return
	var lock := locked()
	var ready := int(t.get("sam", 0)) > 0 and float(t.get("sam_ready", 0.0)) >= 1.0
	var lx := x + part_lamp(ci, Vector2(x, y), "tone", lock == null and ready and _live(seeker), UiKit.WARN)
	part_lamp(ci, Vector2(lx, y), "lock", lock != null, UiKit.BAD)
	var mark := lock if lock != null else seeker
	UiKit.caps_at(ci, Vector2(x, y - 92.0 * k), "target", fs(10), UiKit.FAINT)
	if _live(mark):
		var to := mark.center_point() - v.turret_pos()
		UiKit.caps_at(ci, Vector2(x, y - 74.0 * k), mark.display_name(), fs(13), UiKit.BAD if lock != null else UiKit.WARN)
		var ry := y - 48.0 * k
		part_readout(ci, Vector2(x, ry), "range", "%4d" % int(round(to.length())), "m", 14.0)
		part_readout(ci, Vector2(x + 72.0 * k, ry), "height", "%4d" % int(round(maxf(0.0, mark.position.y - v.world.ground_y(mark.position)))), "m", 14.0)
		if mark is Vehicle:
			part_readout(ci, Vector2(x + 144.0 * k, ry), "speed", "%4d" % int(round((mark as Vehicle).velocity.length() * 3.6)), "km/h", 14.0)
	else:
		UiKit.caps_at(ci, Vector2(x, y - 74.0 * k), "searching", fs(13), UiKit.DIM)
	_fields(ci, Vector2(x, y - 122.0 * k))
