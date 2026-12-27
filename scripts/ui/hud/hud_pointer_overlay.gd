class_name HudPointerOverlay
extends HudOverlay
## Cursor feedback redraws independently of the army's cached status counters.

## The cursor label for each targeted ability; anything not listed is a grenade.
const ABILITY_LABELS := {
	"smoke": "Smoke",
	"mortar_he": "Mortar HE", "pit_he": "Mortar HE",
	"mortar_smoke": "Mortar smoke", "pit_smoke": "Mortar smoke",
	"mortar_illum": "Mortar illum", "pit_illum": "Mortar illum",
	"arty_he": "Artillery salvo",
	"drop": "Drop your commander",
}
## What the cover preview's ground readout leads with for a pending order mode.
const ORDER_MODE_LABELS := {"assault": "Attack-move · ", "defend": "Defend · ", "rope": "Fast-rope · "}

func _draw() -> void:
	var w := hud.world
	var inp := w.input
	if inp == null or w.cam == null:
		return
	var cam := w.cam.cam
	var lt := w.local_team
	if inp.lmb and inp.dragging:
		var r := Rect2(inp.drag_start, Vector2.ZERO).expand(hud.root.get_global_mouse_position())
		draw_rect(r, Color(0.6, 1.0, 0.6, 0.1))
		draw_rect(r, Color(0.6, 1.0, 0.6, 0.75), false, 1.0)
	var mp: Vector2 = inp._mouse()
	if not inp.veh_preview.is_empty():
		_vehicle_preview(inp, cam)
	if not inp.preview.is_empty():
		_cover_preview(inp, cam, mp)
	if inp.rmb:
		_facing_arrow(inp, cam)
	if inp.place_kind != "" and inp.ghost_err != "":
		UiKit.caps_at(self, mp + Vector2(18, 26), inp.ghost_err, 12, UiKit.BAD)
	elif inp.aiming_fire_mission():
		_fire_mission_preview(inp, mp)
	elif inp.ability.begins_with("support:") or inp.ability.begins_with("demo:"):
		_support_preview(inp, mp)
	elif inp.ability == "blow_bridge" or inp.ability == "rig_bridge":
		_bridge_hint(inp, mp)
	elif inp.ability != "":
		_hint(mp, ABILITY_LABELS.get(inp.ability, "Grenade"), _grid_at(mp), UiKit.WARN)
	elif inp.place_drag and not inp.line_items.is_empty():
		var ok := 0
		for it: Variant in inp.line_items:
			if it[2]:
				ok += 1
		_hint(mp, "%d × %s" % [ok, Defs.BUILDINGS[inp.place_kind].name], "%d SUP" % (ok * int(Defs.BUILDINGS[inp.place_kind].cost)), UiKit.GOOD)
	elif inp.pinging or inp.order_mode != "":
		pass
	elif inp.hover and inp.hover.visible and inp.has_units() and inp.hover.is_hostile_to(lt):
		_hint(mp, "Attack", "", UiKit.BAD)
	elif hud.focus_sid != 0:
		var man: Soldier = inp.hover as Soldier if inp.hover is Soldier and inp.hover.visible else null
		_squad_card(hud.focus_sid, man, _card_at(mp))
	elif hud.focus_veh != 0:
		var fv := hud.world.entity(hud.focus_veh) as Vehicle
		if fv and not fv.gone:
			_vehicle_card(fv, _card_at(mp))
	elif inp.hover and inp.hover.visible and inp.hover is Soldier:
		_hover_card(inp.hover as Soldier, mp)



## Rigging or blowing a bridge: what a click will do to the bridge under the cursor.
func _bridge_hint(inp: PlayerInput, mp: Vector2) -> void:
	var lt := hud.world.local_team
	var br: Structure = inp.bridge_at(hud.world.cam.ground_point(mp))
	var rigged := br != null and br.armed_for(lt)
	var what := "Fire charges" if rigged else ("Rig bridge" if inp.ability == "rig_bridge" else "Blow bridge")
	_hint(mp, what, (("RIGGED " if rigged else "") + br.display_name()) if br else "CLICK A BRIDGE", UiKit.BAD if br else UiKit.WARN)

## Company of Heroes style cover pips where each man will end up, a facing
## arrow while dragging, and what the ground under the cursor is worth.
func _cover_preview(inp: Variant, cam: Camera3D, mp: Vector2) -> void:
	var cols := [Color(1.0, 0.36, 0.3), Color(0.82, 0.82, 0.8), Color(1.0, 0.8, 0.28), Color(0.42, 0.95, 0.45)]
	# fighting positions by what they're made of: soft (hides you), medium, hard, fortified
	var mat_cols := [Color(1.0, 0.8, 0.28), Color(0.74, 0.92, 0.36), Color(0.42, 0.95, 0.45), Color(0.42, 0.95, 0.45)]
	var w := hud.world
	var gp: Vector3 = w.cam.ground_point(inp.rmb_start if inp.rmb else mp)
	var near_info := {}
	var near_d := 3.0
	for sl: Variant in inp.preview:
		var p: Vector3 = sl[0] + Vector3(0, 0.12, 0)
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		var lvl: int = int(sl[1])
		var info: Dictionary = sl[2] if sl.size() > 2 else {}
		var col: Color = cols[clampi(lvl + 1, 0, 3)]
		if not info.is_empty():
			# on a trench's fire step: a firing position, facing the order's way;
			# behind a barrier: a tick towards it, the way he'll face and fire over it
			var trench := info.has("trench")
			col = mat_cols[2] if trench else mat_cols[int(info.mat)]
			_facing_tick(cam, p, sp, inp.preview_face if trench else info.n as Vector3, col, true)
			var d := Defs.flat((sl[0] as Vector3) - gp).length()
			if d < near_d:
				near_d = d
				near_info = info
		elif inp.rmb:
			# open ground: a tick the way he'll face
			_facing_tick(cam, p, sp, inp.preview_face, col, false)
		_shield(sp, col, lvl)
	if inp.hover == null or not inp.hover.is_hostile_to(w.local_team):
		var lbl: String = ORDER_MODE_LABELS.get(inp.order_mode, "")
		var cs: String = w.terrain.describe(gp, gp + inp.preview_face * 40.0) if w.terrain else ""
		if near_info.has("trench"):
			cs = "Heavy cover  -  Trench fire step"
		elif not near_info.is_empty():
			cs = Cover.describe(near_info)
		var pos: Vector2 = (inp.rmb_start if inp.rmb else mp) + Vector2(18, 44)
		var x := pos.x + UiKit.caps_at(self, pos, lbl, 11, UiKit.ACCENT)
		UiKit.caps_at(self, Vector2(x, pos.y), cs, 11, UiKit.TEXT)


## A short tick from a man's cover pip the way he'll face: bold where he has
## cover to fire from, finer on open ground.
func _facing_tick(cam: Camera3D, p: Vector3, sp: Vector2, dir: Vector3, col: Color, bold: bool) -> void:
	var tv := (cam.unproject_position(p + dir * 0.8) - sp).limit_length(17.0 if bold else 14.0)
	draw_line(sp, sp + tv, Color(0, 0, 0, 0.6 if bold else 0.5), 4.5 if bold else 4.0, true)
	draw_line(sp, sp + tv, col, 2.2 if bold else 1.8, true)


## The facing being dragged out: a broad arrow laid flat on the ground from
## the spot the order was given, so it reads in perspective as the way the
## line will face rather than a cursor trail.
func _facing_arrow(inp: Variant, cam: Camera3D) -> void:
	var face: Vector3 = inp.drag_face()
	if face.length() < 0.1:
		return
	var w := hud.world
	var gp: Vector3 = inp.rmb_gp
	var side := face.cross(Vector3.UP).normalized()
	var length := 9.0
	var half := 0.55
	var head := 2.6
	var y := Vector3(0, 0.15, 0)
	var ring := [gp - side * half, gp + face * (length - head) - side * half, gp + face * (length - head) - side * head * 0.8,
		gp + face * length, gp + face * (length - head) + side * head * 0.8, gp + face * (length - head) + side * half, gp + side * half]
	var pts := PackedVector2Array()
	for q: Vector3 in ring:
		var p3 := Vector3(q.x, w.ground_y(q), q.z) + y
		if cam.is_position_behind(p3):
			return
		pts.append(cam.unproject_position(p3))
	var col: Color = UiKit.ACCENT
	# (drawn as the shaft and the head: MapSymbols.poly wants each piece convex)
	MapSymbols.poly(self, PackedVector2Array([pts[0], pts[1], pts[5], pts[6]]), Color(col.r, col.g, col.b, 0.45))
	MapSymbols.poly(self, PackedVector2Array([pts[2], pts[3], pts[4]]), Color(col.r, col.g, col.b, 0.85))
	var outline := pts.duplicate()
	outline.append(pts[0])
	draw_polyline(outline, Color(0, 0, 0, 0.55), 3.0, true)
	draw_polyline(outline, col, 1.4, true)


## Each vehicle's ghost where it will stop: its hull's outline laid on the
## ground, the front plate drawn heavy with a chevron (the way it will face),
## the way there as a dashed line whose chevrons point the way the hull will
## be moving, and a word on how it gets there.
func _vehicle_preview(inp: Variant, cam: Camera3D) -> void:
	var w := hud.world
	var col: Color = UiKit.ACCENT
	for g: Variant in inp.veh_preview:
		var v: Vehicle = g[0]
		if not is_instance_valid(v):
			continue
		var spot: Vector3 = g[1]
		var yaw: float = g[2]
		var mode: String = g[3]
		var fwd := Defs.dir_of(yaw)
		var right := fwd.cross(Vector3.UP)
		var sz: Vector3 = v._hull_size()
		var hl := sz.z * 0.5
		var hw := sz.x * 0.5
		var y := Vector3(0, 0.2, 0)
		var corners := [spot + fwd * hl - right * hw, spot + fwd * hl + right * hw, spot - fwd * hl + right * hw, spot - fwd * hl - right * hw]
		var sc := PackedVector2Array()
		var behind := false
		for c: Vector3 in corners:
			var p3 := Vector3(c.x, w.ground_y(c), c.z) + y
			behind = behind or cam.is_position_behind(p3)
			sc.append(cam.unproject_position(p3))
		var from := v.position + y
		var to := spot + y
		if not cam.is_position_behind(from) and not cam.is_position_behind(to) and mode != VehicleApproach.PIVOT:
			_route_line(cam.unproject_position(from), cam.unproject_position(to), mode == VehicleApproach.REV)
		if behind:
			continue
		MapSymbols.poly(self, sc, Color(col.r, col.g, col.b, 0.16))
		var ring := sc.duplicate()
		ring.append(sc[0])
		draw_polyline(ring, Color(0, 0, 0, 0.5), 3.0, true)
		draw_polyline(ring, Color(col.r, col.g, col.b, 0.7), 1.3, true)
		# the front plate, and a chevron pointing out of it
		draw_line(sc[0], sc[1], Color(0, 0, 0, 0.6), 5.0, true)
		draw_line(sc[0], sc[1], col, 3.0, true)
		var nose3 := spot + fwd * (hl + 1.4) + y
		var mid3 := spot + fwd * (hl * 0.35) + y
		if not cam.is_position_behind(nose3):
			var nose := cam.unproject_position(nose3)
			var mid := cam.unproject_position(mid3)
			MapSymbols.poly(self, PackedVector2Array([nose, mid.lerp(sc[1], 0.55), mid, mid.lerp(sc[0], 0.55)]), Color(col.r, col.g, col.b, 0.9))
		var words := {VehicleApproach.FWD: "Drive in", VehicleApproach.REV: "Reverse in", VehicleApproach.PIVOT: "Turn in place"}
		var label: String = words.get(mode, "")
		var at := cam.unproject_position(spot - fwd * (hl * 0.3) + y)
		UiKit.caps_at(self, at + Vector2(-UiKit.mono_w(label, 11) * 0.5, 4), label, 11, UiKit.INTEL if mode == VehicleApproach.REV else UiKit.TEXT)


## A dashed line from a to b with chevrons pointing the way it goes; blue
## when it will be backing down it.
func _route_line(a: Vector2, b: Vector2, rev: bool) -> void:
	var d := b - a
	var l := d.length()
	if l < 20.0:
		return
	var u := d / l
	var n := Vector2(-u.y, u.x)
	var base: Color = UiKit.INTEL if rev else UiKit.TEXT
	var col := Color(base.r, base.g, base.b, 0.6)
	var t := 0.0
	while t < l:
		draw_line(a + u * t, a + u * minf(t + 9.0, l), col, 1.6, true)
		t += 15.0
	var k := 40.0
	while k < l - 12.0:
		var c := a + u * k
		draw_polyline(PackedVector2Array([c - u * 5.0 + n * 5.0, c + u * 2.0, c - u * 5.0 - n * 5.0]), col, 2.0, true)
		k += 40.0


func _shield(c: Vector2, col: Color, lvl: int) -> void:
	if lvl == 0:
		draw_circle(c, 4.0, Color(0, 0, 0, 0.55))
		draw_circle(c, 2.6, Color(col.r, col.g, col.b, 0.85))
		return
	var s := 1.0 if lvl != 1 else 0.85
	var pts := PackedVector2Array([c + Vector2(-7, -8) * s, c + Vector2(7, -8) * s, c + Vector2(7, 0) * s, c + Vector2(0, 8) * s, c + Vector2(-7, 0) * s])
	var outline := PackedVector2Array([c + Vector2(-8.5, -9.5) * s, c + Vector2(8.5, -9.5) * s, c + Vector2(8.5, 0.5) * s, c + Vector2(0, 10) * s, c + Vector2(-8.5, 0.5) * s])
	MapSymbols.poly(self, outline, Color(0, 0, 0, 0.6))
	MapSymbols.poly(self, pts, col)
	if lvl == 2:
		draw_line(c + Vector2(-3.5, -4), c + Vector2(-3.5, 2), Color(0, 0, 0, 0.55), 2.0)
		draw_line(c + Vector2(3.5, -4), c + Vector2(3.5, 2), Color(0, 0, 0, 0.55), 2.0)
	elif lvl == 1:
		draw_line(c + Vector2(0, -4), c + Vector2(0, 2), Color(0, 0, 0, 0.55), 2.0)
	else:
		draw_line(c + Vector2(0, -5), c + Vector2(0, 0), Color(1, 1, 1, 0.9), 2.0)
		draw_circle(c + Vector2(0, 3), 1.2, Color(1, 1, 1, 0.9))


## Where the support will land: rings, the strafing strip or the bombing line,
## the gunship's orbit, and an arrow for the run-in direction; for a recon
## flight, the ground it will see.
func _support_preview(inp: Variant, mp: Vector2) -> void:
	var w := hud.world
	var k: String = inp.ability.get_slice(":", 1)
	var sd: Dictionary = Defs.SUPPORT.get(k, {})
	var gp: Vector3 = w.cam.ground_point(inp.ab_start if inp.ab_drag else mp)
	var dir: Vector3 = inp.support_dir()
	var red := Color(1.0, 0.42, 0.3, 0.95)
	var side := dir.cross(Vector3.UP)
	match String(sd.get("shape", "circle")):
		"strafe":
			var a := gp - dir * 20.0
			var b := gp + dir * 20.0
			_ground_poly([a + side * 3.0, b + side * 3.0, b - side * 3.0, a - side * 3.0], red)
			_ground_arrow(gp - dir * 34.0, gp - dir * 22.0, red)
		"line" when sd.has("drop"):
			# a drop: the strip the stick comes down on, and where the men form up
			var half := Paradrop.exit_along(Paradrop.stick_of(String(sd.drop)) - 1, Paradrop.stick_of(String(sd.drop))) * 0.6 + float(Defs.PARA.scatter)
			var a := gp - dir * half
			var b := gp + dir * half
			var wd := float(Defs.PARA.scatter)
			_ground_poly([a + side * wd, b + side * wd, b - side * wd, a - side * wd], Color(1.0, 0.7, 0.4, 0.85))
			_ground_ring(gp, 4.0, Color(1, 1, 1, 0.5))
			_ground_arrow(gp - dir * (half + 22.0), gp - dir * (half + 6.0), red)
		"line":
			for i in 4:
				_ground_ring(gp + dir * (-15.0 + i * 10.0), 4.0, Color(1.0, 0.7, 0.4, 0.85))
			_ground_arrow(gp - dir * 32.0, gp - dir * 20.0, red)
		"orbit":
			_ground_ring(gp, float(sd.get("r", 38.0)), red)
			_ground_ring(gp, Projectile.AC_R * 0.45, Color(1, 1, 1, 0.25))
		"sweep":
			# the strip a recon pass's camera sees, along its track and on past
			# the spot both ways (as much of it as is in front of the camera)
			var rr := float(sd.get("r", 80.0))
			var ln := 200.0
			while ln > 25.0 and (w.cam.cam.is_position_behind(gp - dir * ln) or w.cam.cam.is_position_behind(gp + dir * ln)):
				ln *= 0.6
			_ground_poly([gp - dir * ln + side * rr, gp + dir * ln + side * rr, gp + dir * ln - side * rr, gp - dir * ln - side * rr], RECON_COL)
			_ground_arrow(gp - dir * 30.0, gp + dir * 12.0, RECON_COL)
		"watch":
			_ground_ring(gp, float(sd.get("r", 80.0)), RECON_COL)
			_ground_ring(gp, Projectile.AC_R * 0.45, Color(1, 1, 1, 0.25))
		_:
			_ground_ring(gp, float(sd.get("r", 14.0)), red)
	var cost := int(sd.get("cost", 0))
	_hint(mp, String(sd.get("name", k)), ("%d SUP" % cost) if inp.ability.begins_with("support:") else "DEMO", UiKit.BAD)


## The guns a fire mission being aimed would be fired by: [where, gun] each
## (FireMission.GUNS); empty for a battery behind the lines.
func _fm_guns(inp: PlayerInput) -> Array:
	var out: Array = []
	var w := hud.world
	if inp.ability.begins_with("mortar_"):
		for s: Soldier in inp.selected_soldiers():
			if int(s.udef.get("mortar", 0)) > 0 and s.life == Soldier.Life.ALIVE:
				out.append([s.position, "mortar"])
	elif inp.ability.begins_with("pit_"):
		var st := w.entity(inp.sel_structure) as Structure
		if st and not st.gone:
			out.append([st.position, "pit"])
	elif inp.ability == "arty_he":
		for id: int in inp.sel_vehicles:
			var v := w.entity(id) as Vehicle
			if v and not v.gone and v.vdef.has("art"):
				out.append([v.position, FireMission.gun_of_art(v.vdef.art)])
	return out


## Aiming a fire mission, everything a fire direction centre would tell the
## observer, drawn where it will happen: each gun's reach and its line to the
## target, where every round is aimed (the sheaf), the ground most of them
## will fall in (twice the probable error, longer in range than across), and
## in figures the range, bearing in mils, charge and elevation and time of flight.
func _fire_mission_preview(inp: PlayerInput, mp: Vector2) -> void:
	var w := hud.world
	var at: Vector3 = w.cam.ground_point(inp.ab_start if inp.ab_drag else mp)
	var to := inp.fm_line_end()
	var sheaf := inp.fm_sheaf_now()
	var n := inp.fm_rounds_now()
	var k := inp.ability.get_slice(":", 1) if inp.ability.contains(":") else ""
	var guns := _fm_guns(inp)
	var from := Vector3.INF
	var gid := ""
	var ok := true
	var err := Vector3.ZERO
	var open := 12.0
	var longest := 60.0
	var tof := 0.0
	if k != "":
		# a battery far behind our lines: its rounds come in along the axis of advance
		var back := Vector3(0, 0, 1) if w.local_team != 1 else Vector3(0, 0, -1)
		if inp.ability.begins_with("demo:"):
			back = -inp.support_dir()
		from = at + back * 400.0
		err = FireMission.battery_errors(k)
		var rr := float(Defs.SUPPORT.get(k, {}).get("r", 14.0))
		open = rr * 0.75
		longest = rr * 2.8
		tof = float(FireMission.BATTERIES[k].tof)
		if sheaf == FireMission.LINE and to == Vector3.INF:
			to = at + Vector3(-back.z, 0, back.x) * rr
	else:
		var best := INF
		for g: Array in guns:
			var gp: Vector3 = g[0]
			var d := Defs.flat(at - gp).length()
			var in_r := FireMission.in_range(String(g[1]), d)
			var gcol := Color(UiKit.WARN.r, UiKit.WARN.g, UiKit.WARN.b, 0.55) if in_r else Color(UiKit.BAD.r, UiKit.BAD.g, UiKit.BAD.b, 0.7)
			# its reach: the nearest it can fire (a mortar's steepest) and the farthest
			_ground_dashed_ring(gp, float(FireMission.gun(String(g[1])).min), Color(gcol.r, gcol.g, gcol.b, 0.3))
			_ground_dashed_ring(gp, float(FireMission.gun(String(g[1])).max), gcol)
			_ground_dashes(gp, at, gcol)
			if d < best:
				best = d
				from = gp
				gid = String(g[1])
		if gid == "":
			_hint(mp, "Fire mission", "NO GUN SELECTED", UiKit.BAD)
			return
		var rng_m := Defs.flat(at - from).length()
		ok = FireMission.in_range(gid, rng_m)
		err = FireMission.errors(gid, rng_m)
		open = float(FireMission.gun(gid).open)
		longest = float(FireMission.gun(gid).line)
		tof = FireMission.time_of_flight(gid, clampf(rng_m, float(FireMission.gun(gid).min), float(FireMission.gun(gid).max)))
	var along := Defs.flat(at - from)
	var pts := FireMission.sheaf_points(sheaf, at, to if to != Vector3.INF else at, n, open, longest)
	var col := UiKit.WARN if ok else UiKit.BAD
	if inp.ability.ends_with("smoke") or inp.ability.ends_with("illum") or k == "smoke":
		col = UiKit.TEXT if ok else UiKit.BAD
	# where most rounds fall: twice the probable error each way, the gun's own
	# spread and an unregistered gun's aiming error together
	var ra := 2.0 * sqrt(err.x * err.x + err.z * err.z)
	var rb := 2.0 * sqrt(err.y * err.y + 0.36 * err.z * err.z)
	if sheaf == FireMission.LINE:
		var a := pts[0]
		var b := pts[pts.size() - 1]
		var lc := Color(col.r, col.g, col.b, 0.9)
		_ground_dashes(a, b, lc, 2.0)
	var drawn := {}
	for p: Vector3 in pts:
		var key := Vector2i(roundi(p.x * 2.0), roundi(p.z * 2.0))
		if drawn.has(key):
			continue
		drawn[key] = true
		_ground_ellipse(p, along, ra, rb, Color(col.r, col.g, col.b, 0.55), 1.2, 0.07)
		var c := _on_ground(p)
		if not w.cam.cam.is_position_behind(c):
			var sp := w.cam.cam.unproject_position(c)
			draw_line(sp + Vector2(-4, 0), sp + Vector2(4, 0), col, 1.6, true)
			draw_line(sp + Vector2(0, -4), sp + Vector2(0, 4), col, 1.6, true)
	var sheaf_name := String({FireMission.POINT: "CONVERGED", FireMission.AREA: "OPEN", FireMission.LINE: "LINEAR"}.get(sheaf, ""))
	var what := "%s · %d RDS · %s" % [String(Defs.SUPPORT.get(k, {}).get("name", k)) if k != "" else String(HudPointerOverlay.ABILITY_LABELS.get(inp.ability, "Fire mission")), n, sheaf_name]
	var code := ""
	if k != "":
		# (the battery is kilometres back: its range and bearing are the fire direction centre's business)
		code = ("TOF %d S · %d SUP" % [int(roundf(tof)), int(Defs.SUPPORT.get(k, {}).get("cost", 0))]) if inp.ability.begins_with("support:") else "TOF %d S · DEMO" % int(roundf(tof))
	elif not ok:
		code = "OUT OF RANGE %d-%d M" % [int(FireMission.gun(gid).min), int(FireMission.gun(gid).max)]
	else:
		var rng2 := Defs.flat(at - from).length()
		var el := ""
		if FireMission.gun(gid).has("charges"):
			el = " · CH %d EL %04d" % [FireMission.charge_for(gid, rng2) + 1, int(roundf(FireMission.elevation(gid, rng2) / TAU * FireMission.MILS))]
		code = "%d M · AZ %04d%s · TOF %d S" % [int(rng2), FireMission.azimuth_mils(from, at), el, int(roundf(tof))]
	_hint(mp, what, code, col)


## A cursor hint (docs/UI.md, Codes): what the click will do in capitals, and
## its figure in mono after it.
func _hint(mp: Vector2, what: String, code: String, col: Color) -> void:
	var x := mp.x + 18.0 + UiKit.caps_at(self, mp + Vector2(18, 26), what, 12, col)
	if code != "":
		UiKit.mono_at(self, Vector2(x + 8.0, mp.y + 26), code, 12, UiKit.TEXT)


## The grid square under the cursor, for a hint.
func _grid_at(mp: Vector2) -> String:
	var cam := hud.world.cam.cam
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	if absf(d.y) < 0.0001:
		return ""
	var t := -o.y / d.y
	return Defs.grid_ref(o + d * t) if t > 0.0 else ""


func _hover_card(s: Soldier, mp: Vector2) -> void:
	var nm := s.display_name()
	var sub: String = Defs.TEAM_NAMES[s.team] if s.team >= 0 else ""
	var own := _co_owner(s)
	if own != 0:
		sub += " · Shared control" if s.team == hud.world.local_team else ""
	var act := s.doing_text()
	var ac: Color = Hud.CAT_COLORS.get(s.doing_cat(), UiKit.DIM)
	match s.life:
		Soldier.Life.DOWNED:
			act = "Wounded · " + act
			ac = UiKit.BAD
		Soldier.Life.DEAD:
			act = "Killed in action"
			ac = UiKit.BAD
	var wd := maxf(UiKit.caps_w(nm, 14) + UiKit.caps_w(sub, 11) + 16.0, UiKit.caps_w(act, 11)) + 24.0
	wd = maxf(wd, 176.0)
	var r := Rect2(mp + Vector2(24, 24), Vector2(wd, 64.0 if act != "" else 48.0))
	_card(r)
	UiKit.caps_at(self, r.position + Vector2(12, 20), nm, 14, UiKit.TEXT)
	if s.team >= 0:
		UiKit.caps_at(self, r.position + Vector2(20 + UiKit.caps_w(nm, 14), 20), sub, 11, Net.player_color(own) if own != 0 else Defs.TEAM_COLORS[s.team].lightened(0.35))
	var hf := s.health_frac()
	var x := r.position.x + 12.0
	x += UiKit.mono_at(self, Vector2(x, r.position.y + 39), "HP", 10, UiKit.FAINT) + 5.0
	x += UiKit.steps(self, Vector2(x, r.position.y + 31), hf * 8.0, 8, UiKit.GOOD if hf > 0.5 else (UiKit.WARN if hf > 0.25 else UiKit.BAD), 4.0, 8.0) + 12.0
	x += UiKit.mono_at(self, Vector2(x, r.position.y + 39), "AM", 10, UiKit.FAINT) + 5.0
	UiKit.steps(self, Vector2(x, r.position.y + 31), s.ammo_fraction() * 8.0, 8, UiKit.INTEL, 4.0, 8.0)
	if act != "":
		UiKit.caps_at(self, r.position + Vector2(12, 56), act, 11, ac)


func _vehicle_card(v: Vehicle, mp: Vector2) -> void:
	var nm := v.display_name()
	var sub: String = Defs.TEAM_NAMES[v.team] if v.team >= 0 else ""
	var own := _co_owner(v)
	if own != 0:
		sub += " · Shared control" if v.team == hud.world.local_team else ""
	var hf := v.health_frac()
	var st := "Track broken" if (v.flags & Vehicle.F_TRACK) != 0 else ("Burning" if hf < 0.2 else ("Smoking" if hf < 0.4 else ""))
	var d: Dictionary = Defs.VEHICLES.get(v.vkind, {})
	var role := String(d.get("role", ""))
	var men := 0
	for pk: Variant in v.pax:
		men += int(pk[1]) if pk is Array and pk.size() > 1 else 0
	var code := _vehicle_code(v)
	var wd := maxf(maxf(UiKit.caps_w(nm, 14) + UiKit.caps_w(sub, 11) + 40.0, UiKit.caps_w(role, 11) + 24.0), 236.0)
	var hgt := 50.0 + (16.0 if role != "" else 0.0) + (16.0 if code != "" else 0.0) + (16.0 if st != "" else 0.0)
	var r := _fit_card(Rect2(mp, Vector2(wd, hgt)))
	_card(r)
	UiKit.caps_at(self, r.position + Vector2(12, 20), nm, 14, UiKit.TEXT)
	if v.team >= 0:
		UiKit.caps_at(self, r.position + Vector2(20 + UiKit.caps_w(nm, 14), 20), sub, 11, Net.player_color(own) if own != 0 else Defs.TEAM_COLORS[v.team].lightened(0.35))
	var x := r.position.x + 12.0
	x += UiKit.mono_at(self, Vector2(x, r.position.y + 39), "HP", 10, UiKit.FAINT) + 5.0
	x += UiKit.steps(self, Vector2(x, r.position.y + 31), hf * 12.0, 12, UiKit.GOOD if hf > 0.5 else (UiKit.WARN if hf > 0.25 else UiKit.BAD), 6.0, 8.0) + 14.0
	if men > 0:
		UiKit.mono_at(self, Vector2(x, r.position.y + 39), "%d ABOARD" % men, 10, UiKit.DIM)
	var y := r.position.y + 58.0
	if role != "":
		UiKit.caps_at(self, Vector2(r.position.x + 12, y), role, 11, UiKit.FAINT)
		y += 16.0
	if code != "":
		UiKit.mono_at(self, Vector2(r.position.x + 12, y), code, 11, UiKit.ACCENT if v.team == hud.world.local_team else UiKit.DIM)
		y += 16.0
	if st != "":
		UiKit.caps_at(self, Vector2(r.position.x + 12, y), st, 11, UiKit.BAD)


## Where a hover card goes: beside the order of battle when the hand is on
## one of its rows, else down and right of the cursor.
func _card_at(mp: Vector2) -> Vector2:
	if not hud.orbat.hovered().is_empty():
		return Vector2(hud.orbat.global_position.x + HudOrbat.W + 18.0, mp.y - 18.0)
	return mp + Vector2(24, 24)


## Keeps a card on the screen (it flips to the cursor's other side at an edge).
func _fit_card(r: Rect2) -> Rect2:
	var vs := get_viewport_rect().size
	if r.end.x > vs.x - 8.0:
		r.position.x = r.position.x - r.size.x - 48.0
	if r.end.y > vs.y - 8.0:
		r.position.y = vs.y - 8.0 - r.size.y
	r.position.x = maxf(8.0, r.position.x)
	r.position.y = maxf(8.0, r.position.y)
	return r


## A vehicle's order as a code, as far as anyone can tell from outside.
func _vehicle_code(v: Vehicle) -> String:
	if v.team != hud.world.local_team and hud.world.local_team >= 0:
		return ""
	if (v.flags & Vehicle.F_TRACK) != 0:
		return "IMMOBILISED"
	if (v.flags & Vehicle.F_FIRE) != 0:
		return "ENGAGING"
	if Defs.flat(v.position - v._last_pos).length() > 0.02:
		return "MOVING"
	return "HOLDING"


## The squad under the hand (docs/UI.md, Hover card): who they are and what
## they are, how many are still fighting, their nerve and their ammunition,
## what they were told to do and what they're doing about it; and the man
## under the cursor, if there is one. An enemy squad shows only what can be
## seen of it.
func _squad_card(sid: int, man: Soldier, at: Vector2) -> void:
	var w := hud.world
	var mem: Array = []
	for s in w.soldiers:
		if s.sid == sid:
			mem.append(s)
	if mem.is_empty():
		return
	var team: int = mem[0].team
	var lt := w.local_team
	var own := team == lt or lt < 0
	var alive := 0
	var hurt := 0
	var ammo := 0.0
	for s: Variant in mem:
		if s.life == Soldier.Life.DOWNED:
			hurt += 1
		elif s.life == Soldier.Life.ALIVE or s.life == Soldier.Life.HIDDEN:
			alive += 1
			ammo += s.ammo_fraction()
	ammo = ammo / maxf(1.0, float(alive))
	var st: Dictionary = hud.squad_state(sid, mem) if own else {}
	var cs := Squad.callsign_of(team, sid) if own else "Enemy"
	var kind := hud.sel_info._squad_name(mem)
	var sym: Array = MapSymbols.squad_symbol(mem)
	var side: String = Defs.TEAM_NAMES[team] if team >= 0 else ""
	var wd := maxf(296.0, UiKit.caps_w(cs, 14) + UiKit.caps_w(kind, 11) + UiKit.caps_w(side, 10) + 70.0)
	var lines := 1 + (2 if own else 0) + (1 if man != null else 0)
	var r := _fit_card(Rect2(at, Vector2(wd, 40.0 + lines * 18.0)))
	_card(r)
	var x0 := r.position.x + 12.0
	var y := r.position.y + 22.0
	MapSymbols.nato(self, Vector2(x0 + 9.0, y - 5.0), 18.0, own, team, sym[0], "", 1.0)
	var x := x0 + 26.0 + UiKit.caps_at(self, Vector2(x0 + 26.0, y), cs, 14, UiKit.TEXT)
	UiKit.caps_at(self, Vector2(x + 8.0, y), kind, 11, UiKit.FAINT)
	if team >= 0:
		UiKit.caps_at(self, Vector2(r.end.x - 12.0 - UiKit.caps_w(side, 10), y), side, 10, Defs.TEAM_COLORS[team].lightened(0.35))
	y += 22.0
	_card_strength(r, y, mem.size(), alive, hurt, own, st)
	y += 18.0
	if own:
		_card_supply(r, y, ammo, st)
		y += 18.0
		_card_told(r, y, st)
		y += 18.0
	if man != null:
		_card_man(r, y, man, own)


## Strength: a pip per man, how many are fit to fight, and their nerve.
func _card_strength(r: Rect2, y: float, men: int, alive: int, hurt: int, own: bool, st: Dictionary) -> void:
	var x0 := r.position.x + 12.0
	var x := x0 + UiKit.mono_at(self, Vector2(x0, y), "STR", 10, UiKit.FAINT) + 8.0
	x += UiKit.pips(self, Vector2(x, y - 9.0), alive, hurt, men - alive - hurt) + 8.0
	UiKit.mono_at(self, Vector2(x, y), "%d/%d" % [alive, men], 11, UiKit.TEXT if alive * 2 > men else UiKit.BAD)
	if own and int(st.get("morale", -1)) >= 0:
		var mcol: Color = [UiKit.GOOD, UiKit.WARN, Color(1.0, 0.62, 0.35), UiKit.BAD][int(st.mstate)]
		var mtxt: String = SquadBrain.STATE_NAMES[int(st.mstate)].to_upper()
		UiKit.mono_at(self, Vector2(r.end.x - 12.0 - UiKit.mono_w(mtxt, 11), y), mtxt, 11, mcol)
	elif not own:
		UiKit.mono_at(self, Vector2(r.end.x - 12.0 - UiKit.mono_w("IN SIGHT", 10), y), "IN SIGHT", 10, UiKit.BAD)


## How much ammunition is left, and the XO's task if it has one.
func _card_supply(r: Rect2, y: float, ammo: float, st: Dictionary) -> void:
	var x0 := r.position.x + 12.0
	var x := x0 + UiKit.mono_at(self, Vector2(x0, y), "AMMO", 10, UiKit.FAINT) + 8.0
	UiKit.steps(self, Vector2(x, y - 9.0), ammo * 8.0, 8, UiKit.WARN if ammo < 0.3 else UiKit.INTEL, 5.0, 9.0)
	var xo := String(st.get("xo", ""))
	if xo != "":
		var xt := "XO · " + String(Hud.INTENT_CODES.get(xo, xo.to_upper()))
		UiKit.mono_at(self, Vector2(r.end.x - 12.0 - UiKit.mono_w(xt, 10), y), xt, 10, UiKit.ACCENT)


## What it was told, and what it's doing about it.
func _card_told(r: Rect2, y: float, st: Dictionary) -> void:
	var x0 := r.position.x + 12.0
	UiKit.rule(self, Vector2(x0, y - 11.5), Vector2(r.end.x - 12.0, y - 11.5))
	var code := String(st.code)
	while code.length() > 3 and UiKit.mono_w(code, 11) > r.size.x - 24.0:
		code = code.substr(0, code.length() - 2)
	var cc: Color = st.col
	UiKit.mono_at(self, Vector2(x0, y + 3.0), code, 11, UiKit.ACCENT if cc == UiKit.DIM or cc == UiKit.TEXT else cc)


## The man under the cursor: name, role, health and what he's doing.
func _card_man(r: Rect2, y: float, man: Soldier, own: bool) -> void:
	var x0 := r.position.x + 12.0
	var role := "SL" if (man.flags & Soldier.F_LEADER) != 0 else HudSelInfo._role(man)
	var act := man.doing_text()
	if man.life == Soldier.Life.DOWNED:
		act = "Wounded"
	var mx := x0 + UiKit.mono_at(self, Vector2(x0, y + 3.0), "›", 11, UiKit.FAINT) + 6.0
	mx += UiKit.caps_at(self, Vector2(mx, y + 3.0), man.sname if own else String(man.udef.get("name", man.utype)), 12, UiKit.TEXT) + 8.0
	mx += UiKit.mono_at(self, Vector2(mx, y + 3.0), role, 10, UiKit.FAINT) + 8.0
	var hf := man.health_frac()
	mx += UiKit.steps(self, Vector2(mx, y - 6.0), hf * 5.0, 5, UiKit.GOOD if hf > 0.5 else (UiKit.WARN if hf > 0.25 else UiKit.BAD), 4.0, 8.0) + 8.0
	if act != "" and own:
		var at2 := act.to_upper()
		while at2.length() > 3 and UiKit.mono_w(at2, 10) > r.end.x - 12.0 - mx:
			at2 = at2.substr(0, at2.length() - 2)
		UiKit.mono_at(self, Vector2(mx, y + 3.0), at2, 10, Hud.CAT_COLORS.get(man.doing_cat(), UiKit.DIM))


## A hover card's ground: ink with corner ticks (docs/UI.md, Panels).
func _card(r: Rect2) -> void:
	draw_rect(r, UiKit.fa(UiKit.INK, 0.9))
	UiKit.ticks(self, r, UiKit.RULE2, UiKit.TICK_ARM, 0.0)
