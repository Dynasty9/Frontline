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
	var path := "res://scripts/ui/pilot/hud_%s.gd" % family(for_view.v)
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
	if v == null or not is_instance_valid(v) or view == null or view.v != v:
		return
	draw_hud(face, face.size)


# --- what the instruments read ------------------------------------------------------------

func kmh() -> float:
	return (Defs.flat(v.velocity).length() if v.is_air() else absf(v.speed)) * 3.6


func reversing() -> bool:
	return not v.is_air() and v.speed < -0.2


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
	return project(view.drawn().origin + (v.turret_pos() - v.position) + v.pilot_aim_dir() * 400.0)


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
	if int(d.get("armor", 0)) >= 1 and not v.is_air():
		out.append(["SMOKE", "%d" % int(t.smoke), 1.0 if int(t.smoke) > 0 else 0.0])
	return out


# --- the plain set ------------------------------------------------------------------------

## Everything on the glass. A family's HUD overrides this.
func draw_hud(ci: CanvasItem, size: Vector2) -> void:
	draw_sight(ci, size)
	draw_heading_tape(ci, Vector2(size.x * 0.5, 34.0), 360.0)
	draw_status(ci, Vector2(28.0, size.y - 118.0))
	draw_weapons(ci, Vector2(size.x - 220.0, size.y - 118.0))
	draw_keys(ci, Vector2(size.x * 0.5, size.y - 22.0))


## The sight's mark at the middle of the glass, the gun's wherever the gun
## has got to, and a box on whatever the missile sight has hold of.
func draw_sight(ci: CanvasItem, size: Vector2) -> void:
	var c := size * 0.5
	var col := UiKit.TEXT
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		ci.draw_line(c + d * 4.0, c + d * 14.0, Color(0, 0, 0, 0.55), 3.0)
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
		ci.draw_line(Vector2(x, at.y), Vector2(x, at.y - (8.0 if major else 4.0)), UiKit.DIM, 1.0)
		if major:
			var d := posmod(deg, 360)
			var label: String = {0: "N", 90: "E", 180: "S", 270: "W"}.get(d, "%03d" % d)
			UiKit.mono_at(ci, Vector2(x - UiKit.mono_w(label, 10) * 0.5, at.y - 12.0), label, 10, UiKit.DIM)
	ci.draw_line(at + Vector2(0, 2), at + Vector2(0, 10), UiKit.TEXT, 1.0)
	var text := "%03d" % int(round(hdg)) if int(round(hdg)) < 360 else "000"
	UiKit.mono_at(ci, at + Vector2(-UiKit.mono_w(text, 13) * 0.5, 26.0), text, 13, UiKit.TEXT)
	var off := wrapf(sight_bearing() - hdg, -180.0, 180.0)
	if absf(off) <= 45.0:
		var sx := at.x + off * px
		ci.draw_colored_polygon(PackedVector2Array([Vector2(sx, at.y + 2), Vector2(sx - 4, at.y + 9), Vector2(sx + 4, at.y + 9)]), UiKit.ACCENT)


## Her name, the view, how fast, which way, how high, and the state she's in.
func draw_status(ci: CanvasItem, at: Vector2) -> void:
	UiKit.caps_at(ci, at, v.display_name(), 15, UiKit.TEXT)
	UiKit.caps_at(ci, at + Vector2(0, 16), String(view.view_name()), 11, UiKit.FAINT)
	var y := at.y + 44.0
	var speed := "%3d" % int(round(kmh()))
	var w := UiKit.mono_at(ci, Vector2(at.x, y), speed, 26, UiKit.TEXT)
	UiKit.caps_at(ci, Vector2(at.x + w + 6.0, y), "km/h" + ("  rev" if reversing() else ""), 11, UiKit.FAINT)
	if v.is_air():
		var alt := "%3d" % int(round(agl()))
		var aw := UiKit.mono_at(ci, Vector2(at.x + 130.0, y), alt, 26, UiKit.TEXT)
		UiKit.caps_at(ci, Vector2(at.x + 130.0 + aw + 6.0, y), "m agl", 11, UiKit.FAINT)
		UiKit.mono_at(ci, Vector2(at.x + 130.0, y + 18.0), "%+.1f m/s" % climb(), 11, UiKit.DIM)
		if v.is_heli():
			UiKit.caps_at(ci, Vector2(at.x, y + 18.0), "hover hold" if view.hover else "free", 11, UiKit.ACCENT if view.hover else UiKit.FAINT)
	elif v.is_boat():
		# the engines and the helm as they've answered
		UiKit.caps_at(ci, Vector2(at.x + 130.0, y - 12.0), "engines", 10, UiKit.FAINT)
		_bar(ci, Rect2(at.x + 130.0, y - 8.0, 110.0, 5.0), v._throttle)
		UiKit.caps_at(ci, Vector2(at.x + 130.0, y + 12.0), "helm", 10, UiKit.FAINT)
		_bar(ci, Rect2(at.x + 130.0, y + 16.0, 110.0, 5.0), -v._rudder)
	var hp := float(tele().hp) if not tele().is_empty() and float(tele().hp) > 0.0 else v.health_frac()
	UiKit.caps_at(ci, Vector2(at.x, y + 40.0), "hull", 10, UiKit.FAINT)
	UiKit.steps(ci, Vector2(at.x + 36.0, y + 31.0), hp * 12.0, 12, UiKit.GOOD if hp > 0.5 else (UiKit.WARN if hp > 0.25 else UiKit.BAD), 7.0, 10.0)


## A centred gauge: a value from -1 to 1 either side of the middle.
func _bar(ci: CanvasItem, r: Rect2, value: float) -> void:
	ci.draw_rect(r, UiKit.RULE2, false, 1.0)
	var mid := r.position.x + r.size.x * 0.5
	var to := mid + clampf(value, -1.0, 1.0) * r.size.x * 0.5
	ci.draw_rect(Rect2(minf(mid, to), r.position.y, absf(to - mid), r.size.y), UiKit.ACCENT)
	ci.draw_line(Vector2(mid, r.position.y - 2.0), Vector2(mid, r.end.y + 2.0), UiKit.TEXT, 1.0)


## Each weapon: its name, how many are left where they're counted, and a bar
## that fills as it reloads.
func draw_weapons(ci: CanvasItem, at: Vector2) -> void:
	var y := at.y
	for w: Array in weapons():
		var ready := float(w[2])
		UiKit.caps_at(ci, Vector2(at.x, y + 10.0), String(w[0]), 12, UiKit.TEXT if ready >= 1.0 else UiKit.DIM)
		if String(w[1]) != "":
			UiKit.mono_at(ci, Vector2(at.x + 112.0, y + 10.0), String(w[1]), 12, UiKit.TEXT)
		var r := Rect2(at.x + 136.0, y + 3.0, 56.0, 5.0)
		ci.draw_rect(r, UiKit.RULE2, false, 1.0)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(ready, 0.0, 1.0), r.size.y)), UiKit.GOOD if ready >= 1.0 else UiKit.WARN)
		y += 20.0


## The keys he's most likely to want, across the foot of the glass.
func draw_keys(ci: CanvasItem, at: Vector2) -> void:
	var keys := [["pilot_view", "view"], ["pilot_exit", "hand back"]]
	if view.view_name() == PilotView.SIGHT:
		keys.push_front(["pilot_zoom", "zoom"])
	if v.is_heli():
		keys.push_front(["pilot_hover", "hover hold"])
	var total := 0.0
	for k: Array in keys:
		total += UiKit.mono_w(Keys.label(String(k[0])), 10) + 8.0 + 6.0 + UiKit.caps_w(String(k[1]), 10) + 18.0
	var x := at.x - total * 0.5
	for k: Array in keys:
		x += UiKit.key(ci, Vector2(x, at.y - 11.0), Keys.label(String(k[0]))) + 6.0
		x += UiKit.caps_at(ci, Vector2(x, at.y), String(k[1]), 10, UiKit.FAINT) + 18.0
