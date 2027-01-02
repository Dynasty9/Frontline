class_name HudOverlay
extends Control

var hud: Hud
var raster: SubViewport
var _placed: Array = []
var _groups := {}  # sid -> {"mem": [...], "c": centroid of the living, "n": living, "team": t, "lead": squad leader}
var _sel_sids := {}
var _pt := 0
var _team_structs: Array = []
var _ts_t := 0
var _map_labels := {}
var _plates := {}  # structure eid -> its NamePlate
var _marker_offsets := {}
var _label_epoch := 0
var _groups_at := -1000
const CLOSE_Z := 22.0
const FAR_Z := 42.0
var _refresh_left := 0.0
var _refresh_view := Transform3D.IDENTITY
var _hits: Array = []  # [Rect2, "sq"/"veh", id] for each symbol drawn: what the cursor is over
static var _contact_mesh: ArrayMesh
var _symbols := SymbolBatch.new()
var _marker_squads: Array = []  # [sid, screen point, size, batched] (reused)
var _marker_vehicles: Array = []  # [vehicle, screen point, size, batched, mine, symbol] (reused)


func _input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		_refresh_left = 0.0


func refresh_for_view(dt: float, camera: Camera3D) -> void:
	# Blast shake should not rebuild every counter between status refreshes.
	var view := camera.global_transform
	if raster:
		if not hud.root.is_visible_in_tree():
			raster.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_refresh_left = 0.0
			return
		var pixels := Vector2i(hud.get_viewport().get_visible_rect().size)
		if raster.size != pixels:
			raster.size = pixels
			_refresh_left = 0.0
	_refresh_left -= dt
	if _refresh_left > 0.0 and view == _refresh_view:
		return
	_refresh_left = maxf(0.0, _refresh_left + 1.0 / 15.0) if _refresh_left <= 0.0 else 1.0 / 15.0
	_refresh_view = view
	queue_redraw()
	if raster:
		raster.render_target_update_mode = SubViewport.UPDATE_ONCE

func _draw() -> void:
	_label_epoch += 1
	var w := hud.world
	var inp := w.input
	if inp == null or w.cam == null:
		return
	var cam := w.cam.cam
	var vs := get_viewport().get_visible_rect().size
	var lt := w.local_team
	var zoom: float = w.cam.dist
	_nuke_rings(w, cam)
	_fire_mission_marks(w, cam)
	# Three levels of detail. Close up: each man's name, what he's doing, what
	# he says and who he's dealing with. Further out: an icon per man. Zoomed
	# out: one symbol per squad with its orders, and new orders as they come
	# down from the commander.
	var a_close := clampf((CLOSE_Z - zoom) / 5.0, 0.0, 1.0)
	var a_mid := clampf((zoom - CLOSE_Z + 5.0) / 5.0, 0.0, 1.0) * clampf((FAR_Z + 8.0 - zoom) / 8.0, 0.0, 1.0)
	var a_far := clampf((zoom - FAR_Z) / 10.0, 0.0, 1.0)
	var labels_on: bool = hud.map_layer("labels")
	var a_units := a_far
	if hud.map_layer("units") and zoom > CLOSE_Z:
		# Do not stack large squad counters on top of individual men at
		# normal command zoom. Bring them in gradually as the models recede.
		a_units = maxf(a_far, smoothstep(CLOSE_Z + 6.0, FAR_Z, zoom) * 0.72)
	if hud.tactical:
		# the map view: symbols, orders and contacts on a dimmed battlefield
		a_units = 1.0
		a_close = 0.0
		a_mid = 0.0
		labels_on = false
		_map_grid(cam, vs)
	elif not hud.map_layer("units"):
		a_units = 0.0
	_pt = Time.get_ticks_usec()
	_refresh_team_structs()
	_clear_placed()
	_build_groups(inp)
	_mark("groups")
	_town_marks()
	_structure_labels(cam, vs, zoom)
	_mark("structure labels")
	if hud.map_layer("intel"):
		_intel(cam, vs, lt)
	if hud.map_layer("ranges"):
		_ranges(cam)
	_sight_rings()
	_order_graphics(lt, maxf(a_far, a_units * 0.9))
	_intent_graphics(lt, maxf(a_far, a_units * 0.9))
	_mark("orders")
	if int(w.mission_info.get("over", 0)) == 0 and not HudObjectives.shown(w).is_empty():
		_mission_marks(cam, vs)
	var men := _men_on_screen(cam, vs) if a_close + a_mid > 0.0 else []
	_mark("men on screen")
	if a_close > 0.0:
		_interactions(cam, men, a_close)
	if a_close + a_mid > 0.0:
		_leader_marks(men, maxf(a_close, a_mid))
		_sectors(cam, maxf(a_close, a_mid))
	_mark("interactions")
	if Settings.get_v("bubbles"):
		_moods(cam, vs, maxf(a_close, a_mid))
		_speech(cam, vs, a_close, a_mid)
	_mark("speech")
	if labels_on and a_close > 0.0:
		_name_tags(men, a_close, zoom, lt)
	if labels_on and a_mid > 0.0:
		_status_icons(men, a_mid)
	_mark("labels")
	_nato_markers(cam, lt, a_units)
	_finish_map_labels()
	_mark("symbols")
	_command_links(cam, a_units)
	_mark("command links")
	_soldier_bars(cam, lt, zoom)
	_vehicle_bars(cam, lt)
	_structure_bars(cam, lt)
	_pings(cam, vs)
	_follow_caption(vs)


## The few structures that carry a name or a progress bar (HQs, FOBs, anything
## being built): picked out of the hundreds of walls and trees twice a second.
func _refresh_team_structs() -> void:
	var w := hud.world
	_ts_t -= 1
	if _ts_t <= 0:
		_ts_t = 30
		_team_structs.assign(w.owned_structures)
		for st2 in w.sim_structures:
			if st2.team < 0 and st2.label_h > 0.0:
				_team_structs.append(st2)


## Health bars: selected, wounded or downed friendlies.
func _soldier_bars(cam: Camera3D, lt: int, zoom: float) -> void:
	var w := hud.world
	var cpos := cam.global_position
	for s in w.soldiers:
		if not s.visible or s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DEAD:
			continue
		var own: bool = s.team == lt
		var want: bool = s.selected or (own and s.life == Soldier.Life.DOWNED) or (own and s.health_frac() < 0.98 and s.life == Soldier.Life.ALIVE)
		# At squad-symbol distance the strength pips already say how the
		# squad is doing; per-man bars would cover the tiny soldier models.
		if not want or (zoom >= FAR_Z and s.life != Soldier.Life.DOWNED):
			continue
		var p: Vector3 = s.position + Vector3(0, 2.1, 0)
		if cam.is_position_behind(p) or cpos.distance_to(p) > 160.0:
			continue
		var sp := cam.unproject_position(p)
		if s.life == Soldier.Life.DOWNED:
			var a2 := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
			draw_rect(Rect2(sp + Vector2(-2, -7), Vector2(4, 14)), Color(1, 0.15, 0.1, a2))
			draw_rect(Rect2(sp + Vector2(-7, -2), Vector2(14, 4)), Color(1, 0.15, 0.1, a2))
			_bar(sp + Vector2(-12, 9), Vector2(24, 3), s.health_frac(), Color(1, 0.3, 0.3))
			continue
		var hf: float = s.health_frac()
		_bar(sp + Vector2(-11, 2), Vector2(22, 3), hf, Color(1.0, 0.25, 0.2).lerp(Color(0.4, 0.95, 0.4), hf))
		if s.selected:
			_bar(sp + Vector2(-11, 6), Vector2(22, 2), s.ammo_fraction(), Color(0.45, 0.7, 1.0))


## Health bars of selected or damaged vehicles, and a thrown track.
func _vehicle_bars(cam: Camera3D, lt: int) -> void:
	var w := hud.world
	for v in w.vehicles:
		if not v.visible or not (v.selected or (v.team == lt and v.health_frac() < 0.99)):
			continue
		var p2: Vector3 = v.position + Vector3(0, 3.6, 0)
		if cam.is_position_behind(p2):
			continue
		var sp2 := cam.unproject_position(p2)
		_bar(sp2 + Vector2(-24, 0), Vector2(48, 4), v.health_frac(), UiKit.GOOD)
		if (v.flags & Vehicle.F_TRACK) != 0:
			UiKit.caps_at(self, sp2 + Vector2(-24, -5), "Track hit", 11, UiKit.BAD)


## Build, capture and damage bars over structures.
func _structure_bars(cam: Camera3D, lt: int) -> void:
	var cpos := cam.global_position
	for st: Variant in _team_structs:
		if st.gone or (st.team < 0 and st.skind != "town") or not st.visible:
			continue
		var capturable: bool = st.skind == "fob" or st.skind == "town" or st.skind == "depot"
		var need: bool = (not st.built) or (capturable and st.cap_prog > 0.0) or (st.team == lt and st.hp < st.max_hp * 0.98 and st.is_player_building())
		if not need:
			continue
		var p3: Vector3 = st.position + Vector3(0, 4.5 if st.skind != "town" else st.label_h - 2.4, 0)
		if cam.is_position_behind(p3) or cpos.distance_to(p3) > (170.0 if st.skind != "town" else 320.0):
			continue
		var sp3 := cam.unproject_position(p3)
		if not st.built:
			_bar(sp3 + Vector2(-30, 0), Vector2(60, 4), st.progress, UiKit.WARN)
		elif capturable and st.cap_prog > 0.0 and st.cap_team >= 0:
			_bar(sp3 + Vector2(-40, 0), Vector2(80, 6), st.cap_prog / 100.0, Defs.TEAM_COLORS[st.cap_team])
			UiKit.caps_at(self, sp3 + Vector2(-40, -5), "Capturing", 11, UiKit.TEXT)
		else:
			_bar(sp3 + Vector2(-30, 0), Vector2(60, 3), st.hp / maxf(1.0, st.max_hp), UiKit.GOOD)


## Map pings: a pulsing ring until each runs out.
func _pings(cam: Camera3D, vs: Vector2) -> void:
	var w := hud.world
	var now := w.time
	for i in range(w.pings.size() - 1, -1, -1):
		var pg: Array = w.pings[i]
		if pg[1] < now:
			w.pings.remove_at(i)
			continue
		var pp: Vector3 = pg[0] + Vector3(0, 2, 0)
		if cam.is_position_behind(pp):
			continue
		var spp := cam.unproject_position(pp)
		spp = spp.clamp(Vector2(24, 60), vs - Vector2(24, 240))
		var col2 := Color(0.5, 0.9, 1.0) if pg[2] == "intel" else Color(1, 0.55, 0.3)
		var rr := 8.0 + fmod(now * 1.5, 1.0) * 10.0
		draw_arc(spp, rr, 0, TAU, 24, Color(col2.r, col2.g, col2.b, 1.0 - fmod(now * 1.5, 1.0) * 0.7), 2.0)
		draw_circle(spp, 3.0, col2)


## Follow caption (observer director): who the camera is following and what he is doing.
func _follow_caption(vs: Vector2) -> void:
	var w := hud.world
	var d := w.director
	if d and d.active and d._subject and not d._subject.gone and d._subject is Soldier:
		var sj: Soldier = d._subject
		var cap: String = sj.display_name()
		var side: String = Defs.TEAM_NAMES[sj.team] if sj.team >= 0 else ""
		var act := sj.doing_text()
		var cw := maxf(UiKit.caps_w(cap, 15) + UiKit.caps_w(side, 11) + 14.0, UiKit.caps_w(act, 12)) + 36.0
		var cr := Rect2(vs.x * 0.5 - cw * 0.5, vs.y - 92 - float(w.settings.get("replay_controls_height", 0.0)), cw, 50.0 if act != "" else 32.0)
		draw_rect(cr, UiKit.fa(UiKit.INK, 0.82))
		UiKit.ticks(self, cr, UiKit.RULE2, UiKit.TICK_ARM, 0.0)
		var cx := cr.position.x + 18.0 + UiKit.caps_at(self, Vector2(cr.position.x + 18, cr.position.y + 22), cap, 15, UiKit.TEXT)
		if sj.team >= 0:
			UiKit.caps_at(self, Vector2(cx + 14, cr.position.y + 22), side, 11, Defs.TEAM_COLORS[sj.team].lightened(0.35))
		if act != "":
			UiKit.caps_at(self, Vector2(cr.position.x + 18, cr.position.y + 40), act, 12, Hud.CAT_COLORS.get(sj.doing_cat(), UiKit.DIM))


const RECON_COL := Color(0.5, 0.88, 1.0, 0.9)  # what recon will see (sight rings, recon calls)


func _ground_poly(pts: Array, col: Color) -> void:
	var cam := hud.world.cam.cam
	var out := PackedVector2Array()
	for p: Variant in pts:
		var q: Vector3 = p + Vector3(0, 0.1, 0)
		if cam.is_position_behind(q):
			return
		out.append(cam.unproject_position(q))
	out.append(out[0])
	draw_polyline(out, col, 2.0, true)
	MapSymbols.poly(self, out, Color(col.r, col.g, col.b, 0.12))

## A point on the ground itself (hills included), a little above it.
func _on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, hud.world.ground_y(p) + 0.15, p.z)


## A ring of `r` metres round `c`, dashed, following the ground.
func _ground_dashed_ring(c: Vector3, r: float, col: Color) -> void:
	var cam := hud.world.cam.cam
	var seg := PackedVector2Array()
	var n := clampi(int(TAU * r / 5.0), 24, 96)
	for i in range(0, n, 2):
		var p := _on_ground(c + Vector3(cos(TAU * i / n) * r, 0.0, sin(TAU * i / n) * r))
		var q := _on_ground(c + Vector3(cos(TAU * (i + 1) / n) * r, 0.0, sin(TAU * (i + 1) / n) * r))
		if cam.is_position_behind(p) or cam.is_position_behind(q):
			return
		seg.append(cam.unproject_position(p))
		seg.append(cam.unproject_position(q))
	draw_multiline(seg, col, 1.4, true)


func _ground_arrow(a: Vector3, b: Vector3, col: Color) -> void:
	var cam := hud.world.cam.cam
	if cam.is_position_behind(a) or cam.is_position_behind(b):
		return
	var sa := cam.unproject_position(a + Vector3(0, 0.1, 0))
	var sb := cam.unproject_position(b + Vector3(0, 0.1, 0))
	draw_line(sa, sb, col, 3.0, true)
	var dv := (sb - sa).normalized()
	var nv := Vector2(-dv.y, dv.x)
	MapSymbols.poly(self, PackedVector2Array([sb + dv * 10.0, sb - dv * 4.0 + nv * 8.0, sb - dv * 4.0 - nv * 8.0]), col)

# --- levels of detail -------------------------------------------------------

func _build_groups(inp: Variant) -> void:
	_sel_sids.clear()
	for sid: Variant in inp.sel_squads:
		_sel_sids[sid] = true
	# Membership and squad markers are an overview; selection stays immediate.
	var now := Time.get_ticks_msec()
	if now - _groups_at < 100:
		return
	_groups_at = now
	_groups.clear()
	# Who is in each squad first, then each squad's figures from its own men:
	# a few hundred dictionary writes rather than several thousand.
	var members := {}
	for s in hud.world.soldiers:
		if s.sid == 0 or not s.visible or s.life == Soldier.Life.HIDDEN:
			continue
		var mem: Array = members.get(s.sid, [])
		if mem.is_empty():
			members[s.sid] = mem
		mem.append(s)
	for sid: Variant in members:
		var mem: Array = members[sid]
		var c := Vector3.ZERO
		var n := 0
		var firing := 0
		var supp := 0
		var lead: Soldier = null
		var pips := PackedColorArray()
		pips.resize(mem.size())
		var i := 0
		for s: Soldier in mem:
			if s.life == Soldier.Life.ALIVE:
				pips[i] = PIP_UP
				c += s.position
				n += 1
				if (s.flags & Soldier.F_SHOOTING) != 0:
					firing += 1
				if (s.flags & (Soldier.F_SUPP | Soldier.F_PINNED)) != 0:
					supp += 1
				if (s.flags & Soldier.F_LEADER) != 0:
					lead = s
			else:
				pips[i] = PIP_DOWN if s.life == Soldier.Life.DOWNED else PIP_LOST
			i += 1
		var team: int = mem[0].team
		var call_key := (team + 1) * 1000000 + int(sid)
		var callsign: String = _callsigns.get(call_key, "")
		if callsign == "":
			callsign = Squad.callsign_of(team, int(sid)).to_upper()
			_callsigns[call_key] = callsign
		_groups[sid] = {"mem": mem, "c": c / float(n) if n > 0 else c, "n": n, "team": team, "lead": lead, "firing": firing, "supp": supp,
			"pips": pips, "symbol": MapSymbols.squad_symbol(mem), "callsign": callsign}

const PIP_UP := Color(0.92, 0.95, 0.9)  # a squad symbol's strength pips: standing,
const PIP_DOWN := Color(1, 0.32, 0.26)  # down,
const PIP_LOST := Color(0.32, 0.32, 0.3)  # lost
static var _callsigns := {}  # (team + 1) * 1e6 + sid -> its callsign in capitals

func _men_on_screen(cam: Camera3D, vs: Vector2) -> Array:
	var out := []
	var center := vs * 0.5
	for s in hud.world.soldiers:
		if not s.visible or s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
			continue
		var p0: Vector3 = s.position + Vector3(0, _head_h(s), 0)
		if cam.is_position_behind(p0):
			continue
		var sp0 := cam.unproject_position(p0)
		if sp0.x < -40 or sp0.y < -20 or sp0.x > vs.x + 40 or sp0.y > vs.y + 20:
			continue
		out.append([sp0.distance_squared_to(center), s, sp0])
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
	return out

static func _head_h(e: Entity) -> float:
	if e is Pet:
		return 0.55 + 0.5 * Pet.SIZE[(e as Pet).species]
	if not e is Soldier:
		return 3.2
	var s: Soldier = e
	if s.life == Soldier.Life.DOWNED or s.posture == Soldier.Post.PRONE:
		return 0.8
	if s.posture == Soldier.Post.CROUCH:
		return 1.55
	return 2.0

static func _glyph_of(s: Soldier) -> String:
	if (s.flags & Soldier.F_PINNED) != 0 and s.life == Soldier.Life.ALIVE:
		return "pinned"
	var g: String = MapSymbols.DOING_GLYPH[s.doing] if s.doing >= 0 and s.doing < MapSymbols.DOING_GLYPH.size() else ""
	if g == "" and (s.flags & Soldier.F_NOAMMO) != 0:
		return "noammo"
	return g

## FOB and HQ names: drawn here rather than in the 3D scene so roads and
## smoke can never cover them.
func _structure_labels(cam: Camera3D, vs: Vector2, zoom: float) -> void:
	var fs := 13 if zoom < 30.0 else (12 if zoom < 70.0 else 11)
	for st: Variant in _team_structs:
		if st.gone or st.label_h <= 0.0 or not st.visible:
			continue
		var p: Vector3 = st.position + Vector3(0, st.label_h, 0)
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		if sp.x < -120 or sp.x > vs.x + 120 or sp.y < -30 or sp.y > vs.y + 30:
			continue
		var code := "WRECKED" if st.wrecked else ""
		if st.skind == "town":
			code = "TOWN" if st.variant == 1 else "VILLAGE"
		var mc := UiKit.TEXT
		if st.team >= 0:
			mc = Defs.TEAM_COLORS[st.team]
		elif st.skind == "town":
			mc = Structure.C_TOWN_FLAG
		var plate: NamePlate = _plates.get(st.eid)
		if plate == null:
			plate = NamePlate.new()
			plate.show_behind_parent = true
			add_child(plate)
			_plates[st.eid] = plate
		plate.set_plate(st.display_name(), code, fs, mc, st.wrecked)
		plate.position = sp
		plate.epoch = _label_epoch
		plate.visible = true
		_place_rect(Rect2(sp.x + plate.left, sp.y - fs - 5, plate.width, fs + 10))
	for eid: Variant in _plates.keys():
		var plate: NamePlate = _plates[eid]
		if plate.epoch == _label_epoch:
			continue
		var e := hud.world.entity(int(eid))
		if e != null and not e.gone:
			plate.visible = false
		else:
			plate.queue_free()
			_plates.erase(eid)


## A structure's name plate (its colour's square, its name and what it is),
## kept as drawn while only its place on the screen changes, as MapLabel keeps
## a squad's name: shaping and laying out the same few words again on every
## redraw of a moving camera cost more than moving them.
class NamePlate extends Node2D:
	var text := ""
	var code := ""
	var font_size := 0
	var mark := Color.WHITE
	var wrecked := false
	var name_w := 0.0
	var left := 0.0  # where the plate starts, from its anchor
	var width := 0.0
	var epoch := 0

	func set_plate(t: String, c: String, fs: int, mc: Color, wr: bool) -> void:
		if text == t and code == c and font_size == fs and mark == mc and wrecked == wr:
			return
		text = t
		code = c
		font_size = fs
		mark = mc
		wrecked = wr
		name_w = UiKit.caps_w(t, fs)
		var cw := UiKit.mono_w(c, fs - 2) + 8.0 if c != "" else 0.0
		left = -(name_w + cw) * 0.5 - 10
		width = name_w + cw + 14
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(left, -font_size * 0.5 - 3.0, 6, 6), mark)
		UiKit.caps_at(self, Vector2(left + 12, 0), text, font_size, UiKit.TEXT)
		if code != "":
			UiKit.mono_at(self, Vector2(left + 20 + name_w, 0), code, font_size - 2, UiKit.BAD if wrecked else UiKit.DIM)

## Each squad's orders drawn on the ground: dashed arrows for moves, a bold
## axis of advance and an objective ring for assaults, a defended arc for
## positions to hold. Zoomed out: every squad; closer in, the ones you've
## selected. The whole route shows for selected squads and fresh orders
## (drawing itself in as the order goes out); otherwise a short arrow
## points the way, so a zoomed-out map stays readable.
func _order_graphics(lt: int, a_far: float) -> void:
	var now := Time.get_ticks_msec()
	for sid: Variant in hud.orders:
		var o: Array = hud.orders[sid]
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty() or int(g["n"]) == 0:
			continue
		var sel := _sel_sids.has(sid)
		var a := order_alpha(int(sid), o, lt, sel)
		if a <= 0.02:
			continue
		a = maxf(a_far, 0.75) * a
		if o.size() > 6 and o[6] != null:
			_plan_graphics(o[6], int(o[4]), a, sel)
			continue
		var age := 1e9 if int(o[5]) < 0 else (now - int(o[5])) / 1000.0
		var grow := clampf(age / 0.7, 0.0, 1.0)
		var tc: Color = Defs.TEAM_COLORS[int(o[4])]
		var from: Vector3 = g["c"]
		var to: Vector3 = o[1]
		var face: Vector3 = o[2]
		var dd := Defs.flat(to - from)
		var full_k := 1.0 if sel else clampf(7.0 - age, 0.0, 1.0)
		var stub := minf(dd.length(), 20.0)
		var reach := lerpf(stub, dd.length(), full_k)
		var whole := full_k > 0.99
		if not whole:
			a *= lerpf(0.6, 1.0, full_k)
		if dd.length() > 0.1:
			to = from + dd.normalized() * reach
		var far := reach > 9.0
		match String(o[0]):
			"move", "bound":
				if far:
					_ground_path(from, to, tc.lightened(0.35), a * 0.8, grow, true, 2.0)
			"retreat":
				if far:
					_ground_path(from, to, Color(1.0, 0.76, 0.36), a * 0.85, grow, true, 2.0)
			"assault":
				if far:
					_ground_path(from, to, tc.lightened(0.15), a, grow, false, 3.5 if whole else 2.5)
				if whole:
					_dashed_ring(to, 5.0, tc.lightened(0.3), a * 0.8 * grow)
			"attack":
				if far:
					_ground_path(from, to, Color(1.0, 0.45, 0.35), a, grow, false, 2.5)
			"defend", "ambush":
				if far:
					_ground_path(from, to, tc.lightened(0.35), a * 0.55, grow, true, 1.5)
				if whole or dd.length() < 25.0:
					_defend_arc(o[1], face, tc.lightened(0.35), a * grow)
			"build":
				if far:
					_ground_path(from, to, UiKit.WARN, a * 0.55, grow, true, 1.5)

## What each intent's phase looks like on the map.
const XO_PHASES := {"hold": "HOLDING", "held": "HOLDING OBJ", "ready": "IN RESERVE", "committed": "COMMITTED",
	"screen": "SCREENING", "attack": "ATTACKING", "set": "LYING IN WAIT"}
## How far apart the XO spaces squads for each intent (Delegation.SPREAD).
const XO_SPREAD := {"hold": 18.0, "take": 13.0, "screen": 34.0, "reserve": 14.0, "ambush": 50.0}
var _xo_sq := {}  # sid -> intent kind, this frame (for the tab on the squad symbol)


## The XO's tasks (see Delegation), in the side's colour: a sector's bracket
## with its front ticks, an objective's ring, a screen's long dashed line, a
## reserve's assembly ring (and, committed, the arrow to the fight it went
## to), an ambush's killing zone. Each is tagged XO and its grid, with its
## phase, and a faint tether runs to it from each squad carrying it out.
func _intent_graphics(lt: int, a_far: float) -> void:
	_xo_sq.clear()
	var w := hud.world
	if lt < 0 or lt >= w.team_info.size():
		return
	var tc: Color = Defs.TEAM_COLORS[lt].lightened(0.35)
	for it: Variant in (w.team_info[lt] as Dictionary).get("dg", []):
		var kind := String(it[1])
		var pos: Vector3 = it[2]
		var sids: Array = it[4]
		var sel := false
		for sid: Variant in sids:
			_xo_sq[int(sid)] = kind
			if _sel_sids.has(sid) or int(sid) == hud.focus_sid:
				sel = true
		for eid: Variant in it[5]:
			var v := w.entity(int(eid))
			if v and (v.selected or v.eid == hud.focus_veh):
				sel = true
		if not hud.map_layer("orders") and not sel:
			continue
		var a := 0.95 if sel else maxf(a_far, 0.45)
		var n := maxi(1, sids.size())
		var half: float = (n - 1) * 0.5 * float(XO_SPREAD.get(kind, 16.0)) + 9.0
		_intent_shape(it, half, tc, a)
		_intent_tethers(sids, pos, half + 6.0, tc, a)
		_intent_tag(it, a)


## One task's shape on the ground; half is how far its line runs each way.
func _intent_shape(it: Array, half: float, tc: Color, a: float) -> void:
	var pos: Vector3 = it[2]
	var face: Vector3 = it[3]
	var lat := face.cross(Vector3.UP).normalized()
	match String(it[1]):
		"hold":
			# the sector's forward edge, a little in front of the line, open to the rear
			var fe: Vector3 = pos + face * 9.0
			_ground_path(fe - lat * half, fe + lat * half, tc, a, 1.0, false, 3.0, false)
			for k: float in [-1.0, 1.0]:
				var e: Vector3 = fe + lat * half * k
				_ground_path(e, e - face * 8.0, tc, a, 1.0, false, 3.0, false)
			for i in int(half / 8.0) * 2 + 1:
				var tp: Vector3 = fe + lat * (i * 8.0 - int(half / 8.0) * 8.0)
				_ground_path(tp, tp + face * 3.0, tc, a, 1.0, false, 2.0, false)
		"screen":
			_ground_path(pos - lat * half, pos + lat * half, tc, a, 1.0, true, 2.5, false)
			for k: float in [-1.0, 1.0]:
				var e2: Vector3 = pos + lat * half * k
				_ground_path(e2 - face * 5.0, e2 + face * 5.0, tc, a, 1.0, false, 2.5, false)
		"take":
			_dashed_ring(pos, 10.0, tc, a)
		"reserve":
			_dashed_ring(pos, half, tc, a * 0.85)
			if String(it[6]) == "committed":
				_ground_path(pos, it[7], UiKit.ACCENT, a, 1.0, false, 3.0)
		"ambush":
			_ground_path(pos - lat * 22.0, pos + lat * 22.0, Color(1.0, 0.5, 0.35), a * 0.85, 1.0, true, 2.5, false)
			_ground_path(pos - face * 26.0, pos - face * 4.0, tc, a * 0.7, 1.0, false, 2.0)


## Who's carrying it out: a faint line in from each squad further off than reach.
func _intent_tethers(sids: Array, pos: Vector3, reach: float, tc: Color, a: float) -> void:
	for sid: Variant in sids:
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty() or int(g["n"]) == 0:
			continue
		var gc: Vector3 = g["c"]
		if Defs.flat(gc - pos).length() > reach:
			_ground_path(gc, pos, tc, a * 0.35, 1.0, true, 1.2, false)


## Its tag: XO, what it is and its grid, with its phase under it.
func _intent_tag(it: Array, a: float) -> void:
	var kind := String(it[1])
	var pos: Vector3 = it[2]
	var face: Vector3 = it[3]
	var cam := hud.world.cam.cam
	# the tag in front of a line (clear of the squads on it), else on the spot
	var p0 := pos + (face * 16.0 if kind in ["hold", "screen"] else Vector3.ZERO) + Vector3(0, 0.3, 0)
	if cam.is_position_behind(p0):
		return
	var sp := cam.unproject_position(p0) + Vector2(0, -16)
	# an attack under way draws its own objective and phase: the XO's tag sits above them
	var planned := kind == "take" and String(it[6]) == "attack"
	if planned:
		sp.y -= 30.0
	_tag(sp, "XO %s %s" % [String(Hud.INTENT_CODES.get(kind, kind.to_upper())), Defs.grid_ref(pos)], UiKit.ACCENT, a)
	var ph := String(XO_PHASES.get(String(it[6]), ""))
	if ph != "" and not planned:
		UiKit.caps_at(self, sp + Vector2(-UiKit.caps_w(ph, 10) * 0.5, 18), ph, 10, UiKit.fa(UiKit.TEXT, 0.85 * a))


## A delegated squad's symbol carries a small XO tab: the XO is running it.
func _xo_tab(at: Vector2, a: float) -> void:
	var tw := UiKit.mono_w("XO", 8)
	var r := Rect2(at, Vector2(tw + 6.0, 11.0))
	draw_rect(r, UiKit.fa(UiKit.INK, 0.6 * a))
	draw_string(UiKit.mono(600), r.position + Vector2(3.0, 8.8), "XO", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, UiKit.fa(UiKit.ACCENT, a))


func _ground_path(a: Vector3, b: Vector3, col: Color, alpha: float, grow: float, dashed: bool, width: float, arrow := true) -> void:
	var cam := hud.world.cam.cam
	var d := Defs.flat(b - a)
	var l := d.length() * grow
	if l < 1.5:
		return
	var dir := d.normalized()
	var start := Vector3(a.x, 0.3, a.z)
	var end := start + dir * l
	if cam.is_position_behind(start) or cam.is_position_behind(end):
		return
	var bounds := Rect2(cam.unproject_position(start), Vector2.ZERO).expand(cam.unproject_position(end))
	if not bounds.grow(20.0).intersects(get_viewport_rect()):
		return
	# Solid orders are straight on the flat ground; only dashes need samples.
	var n := maxi(2, int(l / 2.5)) if dashed else 1
	var pts := PackedVector2Array()
	for i in n + 1:
		var p := a + dir * (l * i / n)
		p.y = 0.3
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
	var c := Color(col.r, col.g, col.b, alpha)
	var sh := Color(0, 0, 0, alpha * 0.45)
	if dashed:
		var segments := PackedVector2Array()
		for i in range(0, pts.size() - 1, 2):
			segments.append(pts[i])
			segments.append(pts[i + 1])
		draw_multiline(segments, sh, width + 2.0, true)
		draw_multiline(segments, c, width, true)
	else:
		draw_polyline(pts, sh, width + 2.0, true)
		draw_polyline(pts, c, width, true)
	if not arrow:
		return
	var tip := pts[pts.size() - 1]
	var back := pts[0]
	if (tip - back).length() < 4.0:
		return
	var dv := (tip - back).normalized()
	var nv := Vector2(-dv.y, dv.x)
	var hs := 5.0 + width * 1.8
	var head := PackedVector2Array([tip + dv * hs, tip - dv * hs * 0.5 + nv * hs * 0.8, tip - dv * hs * 0.5 - nv * hs * 0.8])
	MapSymbols.poly(self, head, c)

func _dashed_ring(c3: Vector3, r: float, col: Color, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var cam := hud.world.cam.cam
	var pts := PackedVector2Array()
	for i in 33:
		var ang := TAU * i / 32.0
		var p := c3 + Vector3(cos(ang) * r, 0, sin(ang) * r)
		p.y = 0.3
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
	var c := Color(col.r, col.g, col.b, alpha)
	var segments := PackedVector2Array()
	for i in range(0, pts.size() - 1, 2):
		segments.append(pts[i])
		segments.append(pts[i + 1])
	draw_multiline(segments, Color(0, 0, 0, alpha * 0.4), 4.0, true)
	draw_multiline(segments, c, 2.0, true)

## Our own artillery in the air, kept quiet: each group of rounds coming
## down together gets one soft outline round the ground they were aimed at
## and a small count of the seconds to the first of them, warming as it
## closes (the real fall isn't shown: nobody knows that till it lands).
func _fire_mission_marks(w: World, _cam: Camera3D) -> void:
	var lt := w.local_team
	# [aims, soonest seconds left, whole flight of that round]
	var groups: Array = []
	for p: Projectile in w.projectiles:
		if not is_instance_valid(p) or p.aim_at == Vector3.INF or (p.team != lt and lt >= 0) or not p.is_shell():
			continue
		var left := p.shell_t - p.life_t
		if left <= 0.0:
			continue
		var into: Array = []
		for g: Array in groups:
			for q: Vector3 in g[0]:
				if Defs.flat(q - p.aim_at).length() < 26.0 and absf(float(g[1]) - left) < 4.0:
					into = g
					break
			if not into.is_empty():
				break
		if into.is_empty():
			groups.append([[p.aim_at], left, p.shell_t])
		else:
			(into[0] as Array).append(p.aim_at)
			if left < float(into[1]):
				into[1] = left
				into[2] = p.shell_t
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
	for g: Array in groups:
		var left2 := float(g[1])
		var hot := left2 <= FireMission.SPLASH_LEAD
		var col := UiKit.WARN.lerp(UiKit.BAD, 0.6) if hot else UiKit.TEXT
		var a := (0.35 + 0.25 * pulse) if hot else 0.3
		var top := _beaten_zone(g[0], Vector3(0, 0, -1), 4.0, 4.0, UiKit.fa(col, a), 1.2, 0.04 if hot else 0.025)
		if top.x != INF:
			var txt := "%d" % ceili(left2)
			UiKit.mono_at(self, top + Vector2(-UiKit.mono_w(txt, 11) * 0.5, -6.0), txt, 11, UiKit.fa(col, 0.85))


## The ground a group of rounds will fall in, as one soft shape: every aim
## point's ellipse (`a` m along `fwd`, `b` across) wrapped in a single hull,
## a faint fill and a thin line. Returns the shape's top point on the screen
## (INF when it's behind the camera), for a label.
func _beaten_zone(aims: Array, fwd: Vector3, a: float, b: float, col: Color, width := 1.2, fill := 0.03) -> Vector2:
	var cam := hud.world.cam.cam
	var f := Vector3(fwd.x, 0.0, fwd.z).normalized() if Vector3(fwd.x, 0.0, fwd.z).length() > 0.001 else Vector3(0, 0, -1)
	var sd := Vector3(-f.z, 0.0, f.x)
	var flat := PackedVector2Array()
	for c: Vector3 in aims:
		for i in 16:
			var t := TAU * i / 16.0
			var q := c + f * cos(t) * a + sd * sin(t) * b
			flat.append(Vector2(q.x, q.z))
	var hull := Geometry2D.convex_hull(flat)
	if hull.size() < 3:
		return Vector2(INF, INF)
	# (long straight hull edges are split so the line follows the ground)
	var pts := PackedVector2Array()
	var top := Vector2(INF, INF)
	for i in hull.size() - 1:
		var h0 := hull[i]
		var h1 := hull[i + 1]
		var n := clampi(int(h0.distance_to(h1) / 3.0), 1, 24)
		for j in n:
			var h := h0.lerp(h1, float(j) / float(n))
			var q := _on_ground(Vector3(h.x, 0.0, h.y))
			if cam.is_position_behind(q):
				return Vector2(INF, INF)
			var sp := cam.unproject_position(q)
			pts.append(sp)
			if sp.y < top.y:
				top = sp
	pts.append(pts[0])
	if fill > 0.0:
		MapSymbols.poly(self, pts, Color(col.r, col.g, col.b, fill))
	draw_polyline(pts, Color(0, 0, 0, col.a * 0.25), width + 1.5, true)
	draw_polyline(pts, col, width, true)
	return top


## A nuclear strike's ground on the ground itself: the ring it's coming down
## in (red, with the seconds left), then the poisoned ground (amber), so a
## commander sees where not to send his men without looking at the map.
func _nuke_rings(w: World, cam: Camera3D) -> void:
	var zs: Array = w.team_info[maxi(0, w.local_team)].get("nk", [])
	for z: Array in zs:
		var warn := int(z[4]) == Nuke.WARN
		var col := UiKit.BAD if warn else UiKit.WARN
		var c3 := Vector3(float(z[0]), 0.0, float(z[1]))
		var r := float(z[2])
		var pts := PackedVector2Array()
		var top := Vector2(INF, INF)
		for i in 49:
			var ang := TAU * i / 48.0
			var p := c3 + Vector3(cos(ang) * r, 0, sin(ang) * r)
			p.y = w.ground_y(p) + 0.4
			if cam.is_position_behind(p):
				pts.clear()
				break
			var sp := cam.unproject_position(p)
			pts.append(sp)
			if sp.y < top.y:
				top = sp
		if pts.size() < 2:
			continue
		draw_polyline(pts, Color(0, 0, 0, 0.45), 5.0, true)
		draw_polyline(pts, UiKit.fa(col, 0.9), 2.4, true)
		var left := float(z[3]) - w.time - (1.0 if warn else 0.0)
		var txt := ("NUCLEAR STRIKE  %ds" if warn else "FALLOUT  %ds") % int(ceil(maxf(0.0, left)))
		UiKit.mono_at(self, top + Vector2(-UiKit.mono_w(txt, 12) * 0.5, -8.0), txt, 12, col)


## Each town's ground as a ring in its holder's colours (the town's own while
## nobody holds it) when the camera is over it, and whenever someone is
## taking it - then pulsing in the taker's colour.
func _town_marks() -> void:
	var w := hud.world
	var f: Vector3 = w.cam.focus_pos
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 220.0)
	for st: Variant in _team_structs:
		if st.gone or st.skind != "town" or st.zone_r <= 0.0:
			continue
		var taking: bool = st.cap_team >= 0 and st.cap_prog > 0.0
		var a := clampf((st.zone_r + 90.0 - Defs.flat(st.zone_c - f).length()) / 60.0, 0.0, 1.0) * 0.4
		var col: Color = Defs.TEAM_COLORS[st.team] if st.team >= 0 else Structure.C_TOWN_FLAG
		if taking:
			a = maxf(a, 0.75)
			col = (Defs.TEAM_COLORS[st.cap_team] as Color).lerp(col, pulse * 0.6)
		_dashed_ring(st.zone_c, st.zone_r, col, a)


## A mission's objectives where they are: the area as a ring on the ground, and
## over it a diamond with its letter and how far it is from the camera's
## centre. One off the screen waits at the edge, pointing the way.
func _mission_marks(cam: Camera3D, vs: Vector2) -> void:
	var w := hud.world
	var t := Time.get_ticks_msec() / 1000.0
	for o: Variant in HudObjectives.shown(w).get("objs", []):
		if int(o[2]) != MissionDirector.ACTIVE or o[4] == null:
			continue
		var p: Vector3 = o[4]
		var col: Color = UiKit.ACCENT if not bool(o[7]) else Color(0.75, 0.8, 0.85)
		var r := float(o[5])
		if String(o[3]) in ["reach", "clear", "hold", "extract", "deliver"] and r > 0.0:
			_dashed_ring(p, r, col, 0.55)
		var top := p + Vector3(0, 7.0, 0)
		var sp := cam.unproject_position(top)
		var behind := cam.is_position_behind(top)
		var margin := 46.0
		var inside := not behind and sp.x > margin and sp.x < vs.x - margin and sp.y > margin and sp.y < vs.y - margin
		var dist := Defs.flat(p - w.cam.focus_pos).length()
		if inside:
			var bob := sin(t * 2.4) * 2.0
			var c := sp + Vector2(0, bob)
			draw_line(c + Vector2(0, 13), cam.unproject_position(p + Vector3(0, 0.3, 0)), Color(col.r, col.g, col.b, 0.35), 1.0, true)
			HudObjectives.diamond(self, c, 15.0, String(o[0]), col, 1.0)
			if dist > 25.0:
				HudObjectives._at(self, c - Vector2(0, 22), "%d m" % int(dist), 12, Color(col.r, col.g, col.b, 0.95), 700, 0.5)
		else:
			# to the edge of the screen, along the line from its centre
			var mid := vs * 0.5
			var d := sp - mid
			if behind:
				d = -d
			if d.length() < 1.0:
				d = Vector2(0, 1)
			var k := minf((mid.x - margin) / maxf(absf(d.x), 0.001), (mid.y - margin) / maxf(absf(d.y), 0.001))
			var e := mid + d * k
			# (clear of the wave strip a Holdout run shows across the top centre)
			if (w.mission_info.has("hold") or w.mission_info.has("trench")) and absf(e.x - mid.x) < (190.0 if w.mission_info.has("hold") else 310.0):
				e.y = maxf(e.y, 108.0)
			var dn := d.normalized()
			HudObjectives.diamond(self, e, 13.0, String(o[0]), col, 0.95)
			var tip := e + dn * 23.0
			draw_colored_polygon(PackedVector2Array([tip, e + dn * 15.0 + dn.orthogonal() * 6.0, e + dn * 15.0 - dn.orthogonal() * 6.0]), Color(col.r, col.g, col.b, 0.95))
			HudObjectives._at(self, e - dn * 30.0 + Vector2(0, 4), "%d m" % int(dist), 11, Color(col.r, col.g, col.b, 0.9), 700, 0.5)


## The "defend" tactical sign: an arc across the front with ticks facing out.
func _defend_arc(c3: Vector3, face: Vector3, col: Color, alpha: float) -> void:
	if alpha <= 0.02:
		return
	var cam := hud.world.cam.cam
	var base := atan2(face.z, face.x) if face.length() > 0.1 else -PI * 0.5
	var r := 7.0
	var pts := PackedVector2Array()
	var ticks := PackedVector2Array()
	for i in 15:
		var ang := base + deg_to_rad(-70.0 + i * 10.0)
		var dv := Vector3(cos(ang), 0, sin(ang))
		var p := c3 + dv * r
		p.y = 0.3
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
		if i % 2 == 1:
			ticks.append(pts[pts.size() - 1])
			ticks.append(cam.unproject_position(p + dv * 1.4))
	var c := Color(col.r, col.g, col.b, alpha)
	draw_polyline(pts, Color(0, 0, 0, alpha * 0.45), 5.0, true)
	draw_polyline(pts, c, 3.0, true)
	draw_multiline(ticks, c, 2.0, true)

## Who's dealing with whom, close up: chat partners, a medic and his patient,
## a guard and his prisoner.
func _interactions(cam: Camera3D, men: Array, a: float) -> void:
	var w := hud.world
	for m: Variant in men:
		var s: Soldier = m[1]
		if s.doing_ent == 0:
			continue
		var o: Entity = w.entity(s.doing_ent)
		if o == null or not o.visible or not o is Soldier:
			continue
		var os: Soldier = o
		match s.doing:
			35:
				if os.doing_ent != s.eid or s.eid < os.eid:
					_link(cam, s, os, Hud.CAT_COLORS["idle"], a * 0.6, true, "chat")
			9, 10:
				_link(cam, s, os, Hud.CAT_COLORS["medic"], a * 0.85, false, "medic")
			16:
				_link(cam, s, os, UiKit.DIM, a * 0.5, true, "eye")

func _link(cam: Camera3D, s: Soldier, o: Soldier, col: Color, alpha: float, dashed: bool, gk: String) -> void:
	var pa: Vector3 = s.position + Vector3(0, _head_h(s) - 0.35, 0)
	var pb: Vector3 = o.position + Vector3(0, _head_h(o) - 0.35, 0)
	if cam.is_position_behind(pa) or cam.is_position_behind(pb):
		return
	var a2 := cam.unproject_position(pa)
	var b2 := cam.unproject_position(pb)
	var c := Color(col.r, col.g, col.b, alpha)
	var mid := (a2 + b2) * 0.5 + Vector2(0, -minf(18.0, a2.distance_to(b2) * 0.3))
	var pts := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		pts.append(a2.lerp(mid, t).lerp(mid.lerp(b2, t), t))
	if dashed:
		for i in range(0, pts.size() - 1, 2):
			draw_line(pts[i], pts[i + 1], c, 1.6, true)
	else:
		draw_polyline(pts, Color(0, 0, 0, alpha * 0.4), 3.4, true)
		draw_polyline(pts, c, 1.8, true)
	if gk != "":
		MapSymbols.glyph(self, gk, pts[6], 6.0, col, alpha)

## Squad leaders wear sergeant's chevrons; when an order comes in over the
## radio, the set lights up next to them.
func _leader_marks(men: Array, a: float) -> void:
	var now := Time.get_ticks_msec()
	for m: Variant in men:
		var s: Soldier = m[1]
		if (s.flags & Soldier.F_LEADER) == 0 or s.life != Soldier.Life.ALIVE:
			continue
		var sp: Vector2 = m[2] + Vector2(0, -6)
		var tc: Color = (Defs.TEAM_COLORS[s.team] if s.team >= 0 else Color.WHITE).lightened(0.3)
		for i in 2:
			var y := sp.y - i * 4.0
			var pts := PackedVector2Array([Vector2(sp.x - 5, y + 2.5), Vector2(sp.x, y - 1.0), Vector2(sp.x + 5, y + 2.5)])
			draw_polyline(pts, Color(0, 0, 0, 0.6 * a), 3.4, true)
			draw_polyline(pts, Color(tc.r, tc.g, tc.b, a), 1.8, true)
		var o: Array = hud.orders.get(s.sid, [])
		if not o.is_empty() and int(o[5]) >= 0 and now - int(o[5]) < 3500:
			# the order lands with a flicker (on, off, on), then holds steady
			# (docs/UI.md, Motion: nothing pulses)
			var since := now - int(o[5])
			if UiMotion.reduced() or since < 60 or since >= 120:
				MapSymbols.glyph(self, "radio", sp + Vector2(13, -2), 6.5, Color(0.6, 1.0, 0.7), a)

const TALK_RANK := {"medic": 0, "shout": 1, "radio": 2, "chat": 3}
const TALK_CLOSE := 6  # speech bubbles at most, close up
const TALK_MID := 3  # ...and further out


static func _talk_kind(e: Entity, t: String) -> String:
	var lo := t.to_lower()
	if lo.contains("medic") or lo.contains("man down") or lo.contains(" is hit") or lo.contains("wounded"):
		return "medic"
	if e is Soldier:
		var s: Soldier = e
		if (s.doing >= 35 and s.doing <= 41) or (s.doing in [0, 8] and not t.ends_with("!")):
			return "chat"
		if (s.flags & Soldier.F_LEADER) != 0 and (t.begins_with("Copy") or t.begins_with("Roger") or t.begins_with("Moving to") or t.begins_with("Wilco")):
			return "radio"
	return "shout"

static func _order_words(o: Array) -> String:
	var g := Defs.grid_ref(o[1])
	match String(o[0]):
		"move":
			return "move to %s." % g
		"assault":
			return "assault %s." % g
		"defend":
			return "dig in at %s." % g
		"bound":
			return "bound forward to %s." % g
		"ambush":
			return "lay an ambush at %s." % g
		"retreat":
			return "fall back."
		"attack":
			return "engage at %s." % g
		"build":
			return "build at %s." % g
		"hold":
			return "hold your position."
		"tunnel":
			return "into the tunnels."
	return String(o[0]) + "."

static func _order_tag(o: Array) -> String:
	var k := String(o[0])
	var words := {"move": "MOVE", "assault": "ASSAULT", "defend": "DEFEND", "retreat": "FALL BACK", "attack": "ENGAGE", "build": "BUILD", "hold": "HOLD", "tunnel": "TUNNELS", "bound": "BOUND", "ambush": "AMBUSH"}
	return String(words.get(k, k.to_upper())) + ("" if k in ["retreat", "hold", "tunnel"] else " " + Defs.grid_ref(o[1]))

## Speech: comic bubbles close up (light for banter, dark for shouts, red for
## casualties, green for the radio); further out only the shouts, cut short.
## New orders are heard over each squad leader's radio first.
func _speech(cam: Camera3D, vs: Vector2, a_close: float, a_mid: float) -> void:
	if a_close + a_mid <= 0.0:
		return
	var w := hud.world
	var now := Time.get_ticks_msec()
	var items := []
	if w.fx:
		for b: Variant in w.fx.talk:
			var e: Entity = w.entity(int(b[0]))
			if e == null or not e.visible:
				continue
			var age := (now - int(b[2])) / 1000.0
			var f := clampf((float(b[3]) - age) * 3.0, 0.0, 1.0) * clampf(age * 10.0, 0.0, 1.0)
			items.append([e, String(b[1]), f, _talk_kind(e, String(b[1])), age])
	for sid: Variant in hud.orders:
		var o: Array = hud.orders[sid]
		if int(o[5]) < 0:
			continue
		var age2 := (now - int(o[5])) / 1000.0
		if age2 > 3.5:
			continue
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty() or g["lead"] == null or order_alpha(int(sid), o, hud.world.local_team, _sel_sids.has(sid)) <= 0.0:
			continue
		var hq := "Six" if int(o[4]) == 0 else "Command"
		items.append([g["lead"], "%s: %s" % [hq, _order_words(o)], clampf((3.5 - age2) * 3.0, 0.0, 1.0) * clampf(age2 * 10.0, 0.0, 1.0), "radio", 9.0])
	# Only a few voices at once, the ones that matter most: a man hit before
	# a shout, a shout before the radio, the radio before banter; then the
	# nearest the middle of the view. Further out, fewer still.
	if items.size() > 1:
		var mid := vs * 0.5
		for it: Variant in items:
			var e0: Entity = it[0]
			var p0: Vector3 = e0.position + Vector3(0, _head_h(e0), 0)
			var d0 := 1e9 if cam.is_position_behind(p0) else cam.unproject_position(p0).distance_to(mid)
			var sel0: bool = e0 is Soldier and (_sel_sids.has((e0 as Soldier).sid) or (e0 as Soldier).sid == hud.focus_sid)
			it.append(float(TALK_RANK.get(String(it[3]), 3)) * 2000.0 + d0 - (3000.0 if sel0 else 0.0))
		items.sort_custom(func(x: Variant, y: Variant) -> bool: return float(x[5]) < float(y[5]))
		var cap := TALK_CLOSE if a_close > 0.0 else TALK_MID
		if items.size() > cap:
			items.resize(cap)
	for it: Variant in items:
		var e: Entity = it[0]
		var kind: String = it[3]
		# a squad leader shouting orders: you see the word go out to his men
		if a_close > 0.0 and e is Soldier and ((e as Soldier).flags & Soldier.F_LEADER) != 0 and kind == "shout" and float(it[4]) < 1.5:
			_command_fan(cam, e, (1.5 - float(it[4])) / 1.5 * a_close)
		var p: Vector3 = e.position + Vector3(0, _head_h(e), 0)
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p) + Vector2(0, -16)
		if sp.x < -150 or sp.x > vs.x + 150 or sp.y < -60 or sp.y > vs.y + 40:
			continue
		if a_close > 0.0:
			_bubble(sp, it[1], kind, float(it[2]) * a_close, 12, 220.0)
		elif kind != "chat":
			var t: String = it[1]
			if t.length() > 24:
				t = t.substr(0, 22).strip_edges() + "..."
			_bubble(sp, t, kind, float(it[2]) * a_mid, 11, 170.0)

## Feelings: a small round badge just over a man's head for a few seconds (a
## tear, a start of fear, a heart...). It pops in, bobs once and fades; drawn
## before the speech so a bubble steps up over it rather than hiding it.
const MOOD_COLS := [Color(0.55, 0.78, 1.0), Color(1.0, 0.85, 0.3), Color(1.0, 0.78, 0.38), Color(0.78, 0.7, 0.92), Color(1.0, 0.38, 0.45), Color(0.95, 0.95, 0.95)]

func _moods(cam: Camera3D, vs: Vector2, a: float) -> void:
	var w := hud.world
	if a <= 0.0 or w.fx == null or w.fx.moods.is_empty():
		return
	var now := Time.get_ticks_msec()
	var shown := 0
	for m: Variant in w.fx.moods:
		var e: Entity = w.entity(int(m[0]))
		if e == null or not e.visible:
			continue
		var p: Vector3 = e.position + Vector3(0, _head_h(e), 0)
		if cam.is_position_behind(p) or cam.global_position.distance_to(p) > 160.0:
			continue
		var sp := cam.unproject_position(p) + Vector2(0, -12)
		if sp.x < -20 or sp.y < -20 or sp.x > vs.x + 20 or sp.y > vs.y + 20:
			continue
		var age := (now - int(m[2])) / 1000.0
		var f := clampf((Personality.MOOD_SECS - age) * 2.0, 0.0, 1.0) * a
		if f <= 0.01:
			continue
		# a quick pop past full size and back, then a slow rise
		var pop := minf(age * 6.0, 1.0)
		var sc := pop * (1.0 + 0.25 * sin(pop * PI))
		sp.y -= age * 3.0
		_mood_badge(sp, int(m[1]), 8.0 * sc, f)
		_place_rect(Rect2(sp - Vector2(10, 10), Vector2(20, 20)))
		shown += 1
		if shown >= 24:
			break

func _mood_badge(c: Vector2, kind: int, r: float, a: float) -> void:
	if r <= 0.5:
		return
	var col: Color = MOOD_COLS[clampi(kind, 0, MOOD_COLS.size() - 1)]
	col.a = a
	draw_circle(c, r + 1.5, Color(0.04, 0.05, 0.06, 0.78 * a))
	draw_arc(c, r + 1.5, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.55 * a), 1.0, true)
	var k := r / 8.0
	match kind:
		Personality.MOOD_GRIEF:  # a tear
			draw_circle(c + Vector2(0, 1.8) * k, 3.3 * k, col)
			MapSymbols.poly(self, PackedVector2Array([c + Vector2(-3.0, 1.0) * k, c + Vector2(3.0, 1.0) * k, c + Vector2(0, -5.2) * k]), col)
		Personality.MOOD_FEAR:  # a start: !
			draw_rect(Rect2(c + Vector2(-1.2, -5.0) * k, Vector2(2.4, 6.4) * k), col)
			draw_circle(c + Vector2(0, 3.8) * k, 1.4 * k, col)
		Personality.MOOD_RESOLVE:  # a chevron, up
			draw_polyline(PackedVector2Array([c + Vector2(-4.2, 2.2) * k, c + Vector2(0, -2.4) * k, c + Vector2(4.2, 2.2) * k]), col, 2.2 * k, true)
		Personality.MOOD_SHAKEN:  # a scribble
			draw_polyline(PackedVector2Array([c + Vector2(-4.5, 0) * k, c + Vector2(-2.5, -2.5) * k, c + Vector2(-0.5, 2.5) * k, c + Vector2(1.5, -2.5) * k, c + Vector2(3.5, 2.5) * k, c + Vector2(4.8, 0) * k]), col, 1.5 * k, true)
		Personality.MOOD_LOVE:  # a heart
			draw_circle(c + Vector2(-2.0, -1.2) * k, 2.4 * k, col)
			draw_circle(c + Vector2(2.0, -1.2) * k, 2.4 * k, col)
			MapSymbols.poly(self, PackedVector2Array([c + Vector2(-4.3, -0.4) * k, c + Vector2(4.3, -0.4) * k, c + Vector2(0, 4.6) * k]), col)
		_:  # mercy: a small cross
			var cr := Color(0.9, 0.2, 0.2, a)
			draw_rect(Rect2(c + Vector2(-1.3, -4.2) * k, Vector2(2.6, 8.4) * k), cr)
			draw_rect(Rect2(c + Vector2(-4.2, -1.3) * k, Vector2(8.4, 2.6) * k), cr)

func _command_fan(cam: Camera3D, lead: Soldier, a: float) -> void:
	var g: Dictionary = _groups.get(lead.sid, {})
	if g.is_empty():
		return
	var p0: Vector3 = lead.position + Vector3(0, _head_h(lead) - 0.3, 0)
	if cam.is_position_behind(p0):
		return
	var s0 := cam.unproject_position(p0)
	var k := clampf(1.0 - a, 0.0, 1.0)
	for s: Variant in g["mem"]:
		if s == lead or s.life != Soldier.Life.ALIVE:
			continue
		var p1: Vector3 = s.position + Vector3(0, _head_h(s) - 0.3, 0)
		if cam.is_position_behind(p1) or Defs.flat(p1 - p0).length() > 35.0:
			continue
		var s1 := cam.unproject_position(p1)
		draw_line(s0, s1, Color(1.0, 0.86, 0.55, 0.3 * a), 1.2, true)
		draw_circle(s0.lerp(s1, k), 2.4, Color(1.0, 0.86, 0.55, 0.9 * a))

func _bubble(anchor: Vector2, text: String, kind: String, a: float, fs: int, wmax: float) -> void:
	if a <= 0.01:
		return
	var weight := 600 if kind != "chat" else 400
	var lines := MapSymbols.wrap(text, fs, weight, wmax)
	var lw := 0.0
	for l: Variant in lines:
		lw = maxf(lw, UiKit.text_width(l, fs, weight))
	var icon := 15.0 if kind == "radio" else 0.0
	var lh := fs + 3.0
	var sz := Vector2(lw + 16.0 + icon, lines.size() * lh + 8.0)
	var r := Rect2(anchor + Vector2(-sz.x * 0.5, -sz.y - 8.0), sz)
	var tries := 0
	while tries < 4 and _overlaps(r):
		r.position.y -= sz.y * 0.5 + 4.0
		tries += 1
	_place_rect(r)
	var bg := UiKit.fa(UiKit.INK, 0.88)
	var fg := UiKit.TEXT
	var edge := UiKit.fa(UiKit.ACCENT, 0.5)
	match kind:
		"chat":
			bg = Color(0.95, 0.94, 0.89, 0.94)
			fg = Color(0.1, 0.11, 0.1)
			edge = Color(0, 0, 0, 0.25)
		"radio":
			bg = Color(0.03, 0.1, 0.06, 0.92)
			fg = Color(0.62, 1.0, 0.72)
			edge = Color(0.4, 0.85, 0.55, 0.7)
		"medic":
			bg = Color(0.13, 0.04, 0.04, 0.92)
			fg = Color(1.0, 0.74, 0.7)
			edge = Color(1.0, 0.4, 0.35, 0.8)
	bg.a *= a
	fg.a *= a
	edge.a *= a
	# the tail points at whoever's talking
	var tx := clampf(anchor.x, r.position.x + 9.0, r.end.x - 9.0)
	if anchor.y > r.end.y + 1.0:
		MapSymbols.poly(self, PackedVector2Array([Vector2(tx - 5, r.end.y - 1), Vector2(tx + 5, r.end.y - 1), anchor]), bg)
	draw_style_box(UiKit.boxc(bg, 0, edge, 1, 0.0), r)
	var x0 := r.position.x + 8.0
	if kind == "radio":
		MapSymbols.glyph(self, "radio", Vector2(x0 + 5, r.position.y + r.size.y * 0.5), 6.0, fg, a, false)
		x0 += icon
	var y := r.position.y + 3.0 + fs
	for l: Variant in lines:
		if kind == "chat":
			draw_string(UiKit.font(weight), Vector2(x0, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
		else:
			UiKit.text(self, Vector2(x0, y), l, fs, fg, weight)
		y += lh

## Close up: name, an icon and what he's doing, over each man near the
## middle of the screen.
func _name_tags(men: Array, a: float, zoom: float, lt: int) -> void:
	for i in mini(men.size(), 40):
		var s: Soldier = men[i][1]
		var txt := s.doing_text()
		var cat := s.doing_cat()
		# routine states only right up close; the interesting ones a little further out
		if (txt == "" or cat in ["idle", "move"]) and zoom > 17.0:
			txt = ""
		var gk := _glyph_of(s)
		var col: Color = Hud.CAT_COLORS.get(cat, UiKit.DIM)
		if gk == "pinned":
			col = UiKit.BAD
		var fs := 11
		var nw := UiKit.caps_w(s.sname, fs)
		var tw := nw + (UiKit.caps_w(txt, fs) + 8.0 if txt != "" else 0.0) + (15.0 if gk != "" else 0.0)
		var sp: Vector2 = men[i][2]
		var rect := Rect2(sp.x - tw * 0.5 - 6, sp.y - 32, tw + 12, 16)
		var tries := 0
		while tries < 3 and _overlaps(rect):
			rect.position.y -= 17
			tries += 1
		if _overlaps(rect):
			continue
		_place_rect(rect)
		var al := a * (1.0 if s.team == lt or lt < 0 else 0.85)
		if s.team >= 0:
			var tc: Color = Defs.TEAM_COLORS[s.team]
			draw_rect(Rect2(rect.position + Vector2(0, 3), Vector2(2, 10)), Color(tc.r, tc.g, tc.b, al))
		var x := rect.position.x + 6.0
		if gk != "":
			MapSymbols.glyph(self, gk, Vector2(x + 5, rect.position.y + 8), 6.0, col, al, false)
			x += 15.0
		UiKit.caps_at(self, Vector2(x, rect.position.y + 12), s.sname, fs, UiKit.fa(UiKit.TEXT, al))
		if txt != "":
			UiKit.caps_at(self, Vector2(x + nw + 8.0, rect.position.y + 12), txt, fs, Color(col.r, col.g, col.b, al))

## Mid zoom: no names, just an icon over each man doing something worth
## knowing about.
func _status_icons(men: Array, a: float) -> void:
	for i in mini(men.size(), 90):
		var s: Soldier = men[i][1]
		if s.life == Soldier.Life.DOWNED:
			continue  # the red cross over him says it
		var gk := _glyph_of(s)
		if gk in ["", "cover", "smoke", "eye"]:
			continue
		var col: Color = Hud.CAT_COLORS.get(s.doing_cat(), UiKit.DIM)
		if gk == "pinned":
			col = UiKit.BAD
		var sp: Vector2 = men[i][2] + Vector2(0, -22)
		var r := Rect2(sp - Vector2(8, 8), Vector2(16, 16))
		if _overlaps(r):
			continue
		_place_rect(r)
		MapSymbols.glyph(self, gk, sp, 6.5, col, a * (0.55 if gk == "chat" else 0.78), false)

## Zoomed out: one unit symbol per squad, with what it's been told to do, a
## pip per man, a burst when it's in contact and its callsign; a new order
## pulses the symbol and shows under it for a few seconds.
func _nato_markers(cam: Camera3D, lt: int, a: float) -> void:
	_hits.clear()
	if a <= 0.0:
		return
	var now := Time.get_ticks_msec()
	var vsz := get_viewport().get_visible_rect().size
	var subtle := not hud.tactical
	# Two passes: first where every symbol goes (crowded ones nudged apart,
	# each one's patch of screen noted for the cursor), and the symbols
	# themselves in one draw call a kind (SymbolBatch); then what's drawn over
	# and around them, squad by squad.
	_symbols.begin(MapSymbols.atlas)
	var squads := _place_squads(cam, lt, a, vsz, subtle)
	var vehicles := _place_vehicles(cam, lt, a, vsz, subtle)
	_symbols.draw_symbols(self)
	_mark_squads(squads, lt, a, now, subtle)
	_symbols.draw_rects(self)
	_mark_vehicles(vehicles, a, subtle)


## Where each squad's symbol goes (crowded ones nudged apart, with a leader
## line down to the squad; each one's patch of screen noted for the cursor),
## the symbol into the batch: [sid, screen point, size, batched] a squad.
func _place_squads(cam: Camera3D, lt: int, a: float, vsz: Vector2, subtle: bool) -> Array:
	var squads: Array = _marker_squads
	squads.clear()
	for sid: Variant in _groups:
		var g: Dictionary = _groups[sid]
		if int(g["n"]) == 0:
			continue
		var p: Vector3 = (g["c"] as Vector3) + Vector3(0, 4.2, 0)
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p)
		if sp.x < -80 or sp.y < -80 or sp.x > vsz.x + 80 or sp.y > vsz.y + 80:
			continue
		# squads bunched together: nudge the symbols apart, with a leader line
		# down to where the squad really is
		var foot := Rect2(sp + Vector2(-24, -14), Vector2(62, 46))
		var nudged := _marker_offset(int(sid), foot)
		_marker_offsets[int(sid)] = nudged
		_place_rect(Rect2(foot.position + nudged, foot.size))
		if nudged != Vector2.ZERO:
			var ground := cam.unproject_position(g["c"] as Vector3)
			draw_line(ground, sp + nudged + Vector2(0, 10), Color(1, 1, 1, 0.45 * a), 1.0, true)
			draw_circle(ground, 2.5, Color(1, 1, 1, 0.7 * a))
			sp += nudged
		var tm: int = g["team"]
		var mine := tm == lt or lt < 0
		var sym: Array = g.symbol
		var sel := _sel_sids.has(sid)
		var sz := (30.0 if sel else 26.0) if hud.tactical else (26.0 if sel else 23.0)
		var hw := sz * 0.5
		_hits.append([Rect2(sp - Vector2(hw + 6.0, hw + 4.0), Vector2(sz + 12.0, sz + 18.0)), "sq", int(sid)])
		var batched := _batch_symbol(sp, sz, mine, tm, sym[0], a, subtle)
		squads.append([sid, sp, sz, batched])
	return squads


## The same for the vehicles (not trucks), each one stepped aside if its place
## is taken: [vehicle, screen point, size, batched, ours, symbol] a vehicle.
func _place_vehicles(cam: Camera3D, lt: int, a: float, vsz: Vector2, subtle: bool) -> Array:
	var w := hud.world
	var vehicles: Array = _marker_vehicles
	vehicles.clear()
	for v in w.vehicles:
		if not v.visible or v.team < 0 or v.vkind == "truck":
			continue
		var p2: Vector3 = v.position + Vector3(0, 6.0, 0)
		if cam.is_position_behind(p2):
			continue
		var vp := cam.unproject_position(p2)
		if vp.x < -80 or vp.y < -80 or vp.x > vsz.x + 80 or vp.y > vsz.y + 80:
			continue
		var vr := Rect2(vp - Vector2(18, 14), Vector2(36, 28))
		for off: Vector2 in [Vector2.ZERO, Vector2(0, -32), Vector2(40, -16), Vector2(-40, -16)]:
			if not _overlaps(Rect2(vr.position + off, vr.size)):
				if off != Vector2.ZERO:
					draw_line(cam.unproject_position(v.position), vp + off + Vector2(0, 10), Color(1, 1, 1, 0.45 * a), 1.0, true)
				vp += off
				vr.position += off
				break
		_place_rect(vr)
		_hits.append([vr.grow(4.0), "veh", v.eid])
		var vs3: Array = MapSymbols.vehicle_symbol(v.vkind)
		var vsz2 := 28.0 if hud.tactical else 24.0
		var vmine: bool = v.team == lt or lt < 0
		var vbatched := _batch_symbol(vp, vsz2, vmine, v.team, vs3[0], a, subtle)
		vehicles.append([v, vp, vsz2, vbatched, vmine, vs3])
	return vehicles


## What's drawn over and around each squad's symbol: its order pulse,
## selection, focus, co-commander and XO tabs, contact and suppression, the
## order glyph, veterancy, a pip per man, its callsign and order tag.
func _mark_squads(squads: Array, lt: int, a: float, now: int, subtle: bool) -> void:
	for row: Array in squads:
		var sid: Variant = row[0]
		var sp: Vector2 = row[1]
		var sz: float = row[2]
		var g: Dictionary = _groups[sid]
		var tm: int = g["team"]
		var mine := tm == lt or lt < 0
		var sym: Array = g.symbol
		var sel := _sel_sids.has(sid)
		var hw := sz * 0.5
		var o: Array = hud.orders.get(sid, [])
		var age := 1e9 if o.is_empty() or int(o[5]) < 0 else (now - int(o[5])) / 1000.0
		# its order only while the hand is on it, it's selected, or just given
		var oa := 0.0 if o.is_empty() else order_alpha(int(sid), o, lt, sel)
		if age < 1.6 and oa > 0.0:
			var k := age / 1.6
			draw_arc(sp, 16.0 + k * 28.0, 0.0, TAU, 32, Color(1, 1, 1, (1.0 - k) * 0.85 * a), 2.0, true)
		var supp: int = g.supp
		var alive: int = g.n
		if row[3]:
			MapSymbols.nato_tag(self, sp, sz, sym[1], a)
		else:
			MapSymbols.nato(self, sp, sz, mine, tm, sym[0], sym[1], a, subtle)
		# under the hand, in the order of battle or here on the map
		var focused := int(sid) == hud.focus_sid
		_squad_held(int(sid), sp, sz, mine, a)
		_squad_badges(g, o, sp, hw, a, oa)
		var ty := _squad_pips(g, sp, hw, a) + 15.0
		# its name only when it helps: picked out (selected, or under the hand
		# here or in the list), on the tactical map, under fire, or just ordered.
		# A field of names over every squad hides the battle they're fighting.
		var named := sel or focused or hud.tactical or age < 6.0 \
			or (supp * 2 >= maxi(1, alive) and alive > 0)
		if mine and named:
			_map_text(Vector2i(int(sid), 0), Vector2(sp.x, ty), g.callsign, UiKit.cond(600, 1), 11, UiKit.fa(UiKit.TEXT, 0.95 * a))
			ty += 13.0
		if oa > 0.0 and (age < Hud.ACK_SECS or int(sid) == hud.focus_sid or sel):
			var tag := _order_tag(o)
			var ta := oa * a
			var tcol := UiKit.ACCENT
			_map_text(Vector2i(int(sid), 1), Vector2(sp.x, ty), tag, UiKit.mono(400), 10, Color(tcol.r, tcol.g, tcol.b, ta))


## Whose hand a squad is in: selected, under the cursor, a teammate's, the XO's.
func _squad_held(sid: int, sp: Vector2, sz: float, mine: bool, a: float) -> void:
	var w := hud.world
	var hw := sz * 0.5
	if _sel_sids.has(sid):
		draw_arc(sp, hw + 7.0, 0.0, TAU, 28, Color(1, 1, 1, 0.55 * a), 1.5, true)
	if sid == hud.focus_sid:
		# the accent's ticks find it, so a name in the list finds its place
		UiKit.ticks(self, Rect2(sp - Vector2(hw + 4.0, hw + 2.0), Vector2(sz + 8.0, sz + 4.0)), UiKit.fa(UiKit.ACCENT, a), 5.0, 3.0, 1.5)
	# Shared troops have no exclusive controller. Only mark a teammate
	# who is actively selecting them, not the commander who recruited them.
	var by := int(w.coop.sel_sq.get(sid, 0)) if w.coop else 0
	if by != 0:
		draw_arc(sp, hw + 7.0, 0.0, TAU, 28, HudCoop._a(Net.player_color(by), 0.55 * a), 1.3, true)
		_owner_tab(sp + Vector2(hw + 1.0, -sz * 0.34 - 12.0), by, a)
	if mine and _xo_sq.has(sid):
		_xo_tab(sp + Vector2(-hw - 20.0, -sz * 0.34 - 12.0), a)


## What's happening to a squad, round its symbol: in contact, suppressed, its
## order's glyph (oa: how strongly the order shows), veterancy.
func _squad_badges(g: Dictionary, o: Array, sp: Vector2, hw: float, a: float, oa: float) -> void:
	var firing: int = g.firing
	var supp: int = g.supp
	var alive: int = g.n
	if firing > 0:
		_contact_burst(sp + Vector2(-hw - 3.0, -hw * 0.62), a)
	if supp * 2 >= maxi(1, alive) and alive > 0:
		MapSymbols.glyph(self, "supp", sp + Vector2(-hw - 5.0, hw * 0.5), 6.5, UiKit.WARN, a)
	if oa > 0.0:
		var og: String = MapSymbols.ORDER_GLYPH.get(String(o[0]), "")
		if og != "":
			MapSymbols.glyph(self, og, sp + Vector2(hw + 10.0, -1.0), 7.5, MapSymbols.ORDER_COLORS.get(String(o[0]), UiKit.TEXT), a * oa)
	# veterancy: a gold chevron a rank, over the symbol (the squads it knows
	# the record of: its own side's)
	if o.size() > 9 and int(o[9]) > 0:
		MapSymbols.vet_chevrons(self, sp.x - 7.0, sp.y - hw * 0.68 - 9.0, int(o[9]), -1.0, a, true, 1.4)


## Strength: a pip per man (white standing, red down, grey lost), all
## of them in one draw call (SymbolBatch).
## Returns how far down the screen they start.
func _squad_pips(g: Dictionary, sp: Vector2, hw: float, a: float) -> float:
	var mem: Array = g["mem"]
	var py := sp.y + hw * 0.68 + 4.0
	var px := sp.x - mem.size() * 2.5
	var pips: PackedColorArray = g.pips
	# (one dark strip under them all: the same as a dark edge round each,
	# since they sit edge to edge)
	_symbols.add_rect(Rect2(px - 0.5, py - 0.5, 5.0 * pips.size(), 4), Color(0, 0, 0, 0.6 * a))
	_symbols.add_row(Vector2(px + 2.0, py + 1.5), 5.0, Vector2(4, 3), pips, a)
	return py


## Each vehicle's symbol (when it wasn't batched), its focus ticks and whose
## hand it's in.
func _mark_vehicles(vehicles: Array, a: float, subtle: bool) -> void:
	var w := hud.world
	for row: Array in vehicles:
		var v: Vehicle = row[0]
		var vp: Vector2 = row[1]
		var vs3: Array = row[5]
		if row[3]:
			MapSymbols.nato_tag(self, vp, row[2], vs3[1], a)
		else:
			MapSymbols.nato(self, vp, row[2], row[4], v.team, vs3[0], vs3[1], a, subtle)
		if v.selected or v.eid == hud.focus_veh:
			UiKit.ticks(self, Rect2(vp - Vector2(17, 13), Vector2(34, 26)), UiKit.fa(UiKit.ACCENT, a), 5.0, 2.0, 1.5)
		var vby := int(w.coop.sel_veh.get(v.eid, 0)) if w.coop else 0
		if vby != 0:
			draw_arc(vp, 21.0, 0.0, TAU, 28, HudCoop._a(Net.player_color(vby), 0.55 * a), 1.3, true)
			_owner_tab(vp + Vector2(6.0, -22.5), vby, a)


## A symbol into this refresh's batch, or false while there's no atlas to
## draw it from (it's drawn on its own then, with MapSymbols.nato).
func _batch_symbol(c: Vector2, w: float, mine: bool, team: int, glyph: String, a: float, subtle: bool) -> bool:
	var cell: Array = MapSymbols.nato_cell(mine, team, glyph, subtle)
	if (cell[1] as Rect2).size == Vector2.ZERO:
		return false
	_symbols.add(cell[0], cell[1], c, MapSymbols.nato_quad(w), Color(1, 1, 1, a))
	return true

## The squad or vehicle whose symbol is under `p` (screen), as ["sq", sid] or
## ["veh", eid], or [] (see Hud.focus_sid).
func marker_at(p: Vector2) -> Array:
	for i in range(_hits.size() - 1, -1, -1):
		if (_hits[i][0] as Rect2).has_point(p):
			return [_hits[i][1], _hits[i][2]]
	return []


## Is this squad's order one the commander should see now? Its own side's
## while it is selected or under the hand, for a moment after it is given
## (the acknowledgement), or all of them on the tactical map (Tab: the
## planning board) or with the Orders layer on. Returns
## the strength to draw it at (0: not at all).
func order_alpha(sid: int, o: Array, lt: int, sel: bool) -> float:
	var mine := int(o[4]) == lt or lt < 0
	if not mine:
		return 0.0
	if sel or sid == hud.focus_sid:
		return 1.0
	if hud.map_layer("orders") or hud.tactical:
		return 0.6
	if int(o[5]) < 0:
		return 0.0
	var age := (Time.get_ticks_msec() - int(o[5])) / 1000.0
	return clampf((Hud.ACK_SECS - age) / 0.6, 0.0, 1.0)


func _marker_offset(sid: int, foot: Rect2) -> Vector2:
	# Keep a clear placement as units move, avoiding jitter and repeated searches.
	if _marker_offsets.has(sid):
		var previous: Vector2 = _marker_offsets[sid]
		if not _overlaps(Rect2(foot.position + previous, foot.size)):
			return previous
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, -38), Vector2(46, -22), Vector2(-46, -22), Vector2(0, -76), Vector2(92, -22), Vector2(-92, -22), Vector2(46, -60), Vector2(-46, -60)]:
		if not _overlaps(Rect2(foot.position + offset, foot.size)):
			return offset
	return Vector2.ZERO


## Retain shaped text and drawing commands while the camera moves its anchor.
class MapLabel extends Node2D:
	var text := ""
	var face: Font
	var font_size := 0
	var width := 0.0
	var epoch := 0

	func set_text(value: String, font: Font, pixels: int) -> void:
		if text == value and face == font and font_size == pixels:
			return
		text = value
		face = font
		font_size = pixels
		width = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		queue_redraw()

	func _draw() -> void:
		UiKit.text_f(self, face, Vector2.ZERO, text, font_size, Color.WHITE)


func _map_text(key: Vector2i, anchor: Vector2, text: String, face: Font, pixels: int, color: Color) -> void:
	var label: MapLabel = _map_labels.get(key)
	if label == null:
		label = MapLabel.new()
		label.show_behind_parent = true
		add_child(label)
		_map_labels[key] = label
	label.set_text(text, face, pixels)
	label.position = anchor - Vector2(label.width * 0.5, 0)
	label.modulate = color
	label.epoch = _label_epoch
	label.visible = true


func _finish_map_labels() -> void:
	for sid: Variant in _marker_offsets.keys():
		if not _groups.has(sid):
			_marker_offsets.erase(sid)
	for key: Variant in _map_labels.keys():
		var label: MapLabel = _map_labels[key]
		label.visible = label.epoch == _label_epoch
		if not _groups.has(key.x):
			label.queue_free()
			_map_labels.erase(key)


## The other human commander a unit belongs to (0: yours, the AI's or nobody's).
func _co_owner(e: Entity) -> int:
	var own: int = e.owner_peer
	return own if own > 0 and own != hud.world.local_peer and Net.players.has(own) else 0


## An allied commander currently selecting this unit: a light initials tab.
func _owner_tab(at: Vector2, peer: int, a: float) -> void:
	var ini := hud.world.coop.initials(peer) if hud.world.coop else "?"
	var tw := UiKit.mono_w(ini, 8)
	var r := Rect2(at, Vector2(tw + 6.0, 11.0))
	draw_rect(r, UiKit.fa(UiKit.INK, 0.3 * a))
	draw_string(UiKit.mono(500), r.position + Vector2(3.0, 8.8), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudCoop._a(Net.player_color(peer).lightened(0.4), 0.8 * a))


## Zoomed out: each order is seen leaving HQ - a link from the commander's
## headquarters to the squad, with the message running down it in team colour.
## Recruitment ownership does not tell us which ally issued the order.
func _command_links(cam: Camera3D, a: float) -> void:
	if a <= 0.0:
		return
	var now := Time.get_ticks_msec()
	var hq := {}
	for st in hud.world.owned_structures:
		if st.skind == "depot" and st.team >= 0:
			hq[st.team] = st.position
	for sid: Variant in hud.orders:
		var o: Array = hud.orders[sid]
		if int(o[5]) < 0 or not hq.has(int(o[4])):
			continue
		var age := (now - int(o[5])) / 1000.0
		if age > 2.2:
			continue
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty() or int(g["n"]) == 0:
			continue
		var p0: Vector3 = hq[int(o[4])] + Vector3(0, 6.0, 0)
		var p1: Vector3 = (g["c"] as Vector3) + Vector3(0, 4.2, 0)
		if cam.is_position_behind(p0) or cam.is_position_behind(p1):
			continue
		var s0 := cam.unproject_position(p0)
		var s1 := cam.unproject_position(p1)
		var tc: Color = Defs.TEAM_COLORS[int(o[4])].lightened(0.4)
		var fade := clampf((2.2 - age) * 2.0, 0.0, 1.0) * a
		var mid := (s0 + s1) * 0.5 + Vector2(0, -minf(90.0, s0.distance_to(s1) * 0.18))
		var pts := PackedVector2Array()
		for i in 25:
			var t := i / 24.0
			pts.append(s0.lerp(mid, t).lerp(mid.lerp(s1, t), t))
		for i in range(0, pts.size() - 1, 2):
			draw_line(pts[i], pts[i + 1], Color(tc.r, tc.g, tc.b, 0.55 * fade), 1.5, true)
		var k := clampf(age / 0.9, 0.0, 1.0)
		var idx := int(k * 23.99)
		var dot := pts[idx].lerp(pts[idx + 1], k * 24.0 - idx)
		draw_circle(dot, 3.5, Color(1, 1, 1, 0.95 * fade))
		draw_circle(dot, 7.0, Color(tc.r, tc.g, tc.b, 0.3 * fade))

func _contact_burst(c: Vector2, a: float) -> void:
	if not c.is_finite() or absf(c.x) > 19990.0 or absf(c.y) > 19990.0:
		return
	if _contact_mesh == null:
		var shape := PackedVector2Array()
		for i in 16:
			var angle := TAU * i / 16.0
			shape.append(Vector2(cos(angle), sin(angle)) * (1.0 if i % 2 == 0 else 0.45))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = shape
		arrays[Mesh.ARRAY_INDEX] = Geometry2D.triangulate_polygon(shape)
		_contact_mesh = ArrayMesh.new()
		_contact_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	var t := Time.get_ticks_msec() / 1000.0
	var r := 6.5 + sin(t * 11.0) * 1.3
	# Triangulate once; every firing squad shares the same pulsing star.
	var transform := Transform2D(t, Vector2(r, r), 0.0, c)
	draw_mesh(_contact_mesh, null, transform, Color(1.0, 0.55, 0.2, 0.95 * a))


func _ground_ring(c: Vector3, r: float, col: Color) -> void:
	var cam := hud.world.cam.cam
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		var p := c + Vector3(cos(a) * r, 0.1, sin(a) * r)
		if cam.is_position_behind(p):
			return
		pts.append(cam.unproject_position(p))
	draw_polyline(pts, col, 2.0, true)


const PGRID := 64.0
var _pgrid := {}  # Vector2i cell -> [Rect2]


func _clear_placed() -> void:
	_placed.clear()
	_pgrid.clear()


func _place_rect(r: Rect2) -> void:
	_placed.append(r)
	for cx in range(floori(r.position.x / PGRID), floori(r.end.x / PGRID) + 1):
		for cy in range(floori(r.position.y / PGRID), floori(r.end.y / PGRID) + 1):
			var k := Vector2i(cx, cy)
			var a: Variant = _pgrid.get(k)
			if a == null:
				_pgrid[k] = [r]
			else:
				a.append(r)


func _overlaps(r: Rect2) -> bool:
	for cx in range(floori(r.position.x / PGRID), floori(r.end.x / PGRID) + 1):
		for cy in range(floori(r.position.y / PGRID), floori(r.end.y / PGRID) + 1):
			var a: Variant = _pgrid.get(Vector2i(cx, cy))
			if a == null:
				continue
			for o: Variant in a:
				if (o as Rect2).intersects(r):
					return true
	return false

func _bar(p: Vector2, sz: Vector2, f: float, col: Color) -> void:
	draw_rect(Rect2(p - Vector2(1, 1), sz + Vector2(2, 2)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(p, Vector2(sz.x * clampf(f, 0.0, 1.0), sz.y)), col)


# --- attack plans, intelligence, ranges, the map grid ---------------------------------

var _plans_drawn := {}


## An attack plan on the ground: the objective (OBJ, with the phase under it),
## the support-by-fire position with its fire converging on the objective,
## and the assault element's route out to the flank and in.
func _plan_graphics(pl: Array, team: int, a: float, _sel: bool) -> void:
	var cam := hud.world.cam.cam
	var obj: Vector3 = pl[1]
	var sbf: Vector3 = pl[2]
	var ap: Vector3 = pl[3]
	var key := "%d|%d|%d" % [int(obj.x), int(obj.z), Engine.get_frames_drawn()]
	if _plans_drawn.has(key):
		return
	_plans_drawn[key] = true
	var tc: Color = Defs.TEAM_COLORS[team].lightened(0.3)
	var fire := Color(1.0, 0.5, 0.3)
	var phase := String(pl[0])
	# support by fire: a bracket facing the objective, fire lines converging on it
	var to := Defs.flat(obj - sbf)
	if to.length() > 4.0:
		var d := to.normalized()
		var lat := d.cross(Vector3.UP)
		var firing := phase in ["assault", "fallback", "fix"] or (phase == "move")
		var fa := a * (1.0 if firing else 0.55)
		for k: float in [-1.0, 1.0]:
			_ground_path(sbf + lat * k * 3.0 + d * 2.5, obj - d * 4.0 + lat * k * 1.5, fire, fa * 0.75, 1.0, true, 1.6)
		var p0 := sbf + Vector3(0, 0.3, 0)
		if not cam.is_position_behind(p0):
			var sp := cam.unproject_position(p0)
			var bl := PackedVector2Array()
			for i in 9:
				var ang := -PI * 0.5 + (i - 4) * 0.2
				var pp := sbf + (d.rotated(Vector3.UP, ang + PI * 0.5) * 3.2)
				bl.append(cam.unproject_position(pp + Vector3(0, 0.3, 0)))
			draw_polyline(bl, Color(0, 0, 0, 0.5 * a), 5.0, true)
			draw_polyline(bl, Color(fire.r, fire.g, fire.b, a), 3.0, true)
			_tag(sp + Vector2(0, 16), "SBF", fire, a)
	# assault route: out to the flank, then in
	var cpts := []
	for sid: Variant in hud.orders:
		var o2: Array = hud.orders[sid]
		if o2.size() > 6 and o2[6] != null and (o2[6][1] as Vector3).distance_to(obj) < 0.5:
			var gr: Dictionary = _groups.get(sid, {})
			if not gr.is_empty() and int(gr["n"]) > 0:
				cpts.append(gr["c"])
	if phase in ["plan", "move", "fix"]:
		var start: Vector3 = sbf
		var bd := -1.0
		for c: Variant in cpts:
			var dd: float = Defs.flat(c - sbf).length()
			if dd > bd:
				bd = dd
				start = c
		if phase != "fix":
			_ground_path(start, ap, tc, a * 0.85, 1.0, true, 2.5, false)
		_ground_path(ap, obj, tc, a, 1.0, false, 3.5)
		var pa := ap + Vector3(0, 0.3, 0)
		if not cam.is_position_behind(pa):
			_tag(cam.unproject_position(pa) + Vector2(0, 16), "AP", tc, a)
	elif phase == "assault":
		_ground_path(ap, obj, tc, a, 1.0, false, 4.0)
	# the objective
	_dashed_ring(obj, 7.0, tc, a)
	var po := obj + Vector3(0, 0.3, 0)
	if not cam.is_position_behind(po):
		var so := cam.unproject_position(po)
		_tag(so + Vector2(0, -2), "OBJ " + Defs.grid_ref(obj), tc, a)
		var pn: String = String(Hud.PHASE_NAMES.get(phase, phase)).to_upper()
		UiKit.caps_at(self, so + Vector2(-UiKit.caps_w(pn, 10) * 0.5, 18), pn, 10, UiKit.fa(UiKit.TEXT, 0.85 * a))


func _tag(at: Vector2, text: String, col: Color, a: float) -> void:
	var tw := UiKit.mono_w(text, 10)
	var r := Rect2(at.x - tw * 0.5 - 6, at.y - 12, tw + 12, 16)
	draw_rect(r, UiKit.fa(UiKit.INK, 0.8 * a))
	UiKit.ticks(self, r, Color(col.r, col.g, col.b, 0.9 * a), 4.0, 0.0)
	UiKit.mono_at(self, Vector2(r.position.x + 6, r.position.y + 12), text, 10, Color(col.r, col.g, col.b, a), false)


## Where the enemy was last seen: hollow diamonds that fade with age, with
## how long ago. (Enemies in sight right now have their own symbols.)
func _intel(cam: Camera3D, vs: Vector2, lt: int) -> void:
	var w := hud.world
	var teams: Array = [lt] if lt >= 0 else []
	if lt < 0 and w.view_team >= 0:
		teams = [w.view_team]
	for t: Variant in teams:
		if t >= w.team_info.size():
			continue
		var il: Array = (w.team_info[t] as Dictionary).get("intel", [])
		for it: Variant in il:
			var age := float(it[2])
			if age < 3.0:
				continue  # in sight: drawn as a unit
			var p: Vector3 = it[0] + Vector3(0, 0.5, 0)
			if cam.is_position_behind(p):
				continue
			var sp := cam.unproject_position(p)
			if sp.x < -20 or sp.y < -20 or sp.x > vs.x + 20 or sp.y > vs.y + 20:
				continue
			var a := clampf(1.0 - age / 90.0, 0.25, 0.9)
			var red := Color(1.0, 0.42, 0.36, a)
			var hs := 8.0 if String(it[1]) == "inf" else 10.0
			var d := PackedVector2Array([sp + Vector2(0, -hs), sp + Vector2(hs, 0), sp + Vector2(0, hs), sp + Vector2(-hs, 0), sp + Vector2(0, -hs)])
			draw_polyline(d, Color(0, 0, 0, 0.5 * a), 4.0, true)
			draw_polyline(d, red, 2.0, true)
			UiKit.mono_at(self, sp + Vector2(-3, 4), "?", 10, red)
			if age > 10.0:
				UiKit.mono_at(self, sp + Vector2(hs + 3, 4), "%dS" % int(age), 9, UiKit.fa(UiKit.TEXT, 0.6 * a))


## What each man of a selected squad is watching while it holds: a faint
## wedge on the ground from where he kneels, so you can see the squad's
## all-round cover (and the gap if a man goes down).
func _sectors(cam: Camera3D, a: float) -> void:
	for sid: Variant in _sel_sids:
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty():
			continue
		for s: Variant in g["mem"]:
			if s.life != Soldier.Life.ALIVE or not s.visible or s._view_speed > 0.4:
				continue
			var p: Vector3 = s.position + Vector3(0, 0.08, 0)
			if cam.is_position_behind(p):
				continue
			var yaw: float = s.rotation.y
			var pts := PackedVector2Array([cam.unproject_position(p)])
			var ok := true
			for i in 7:
				var q := p + Defs.dir_of(yaw + deg_to_rad(-24.0 + i * 8.0)) * 10.0
				if cam.is_position_behind(q):
					ok = false
					break
				pts.append(cam.unproject_position(q))
			if not ok:
				continue
			var col: Color = Defs.TEAM_COLORS[s.team].lightened(0.35) if s.team >= 0 else UiKit.ACCENT
			MapSymbols.poly(self, pts, Color(col.r, col.g, col.b, 0.07 * a))
			pts.append(pts[0])
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.28 * a), 1.0, true)


## How far the selected units can reach.
func _ranges(_cam: Camera3D) -> void:
	var w := hud.world
	for sid: Variant in _sel_sids:
		var g: Dictionary = _groups.get(sid, {})
		if g.is_empty() or int(g["n"]) == 0:
			continue
		var r := 0.0
		for s: Variant in g["mem"]:
			if s.life == Soldier.Life.ALIVE:
				var wpn: Dictionary = s.cur_weapon()
				if not wpn.is_empty():
					r = maxf(r, float(wpn.get("range", 0.0)))
		if r > 0.0:
			_dashed_ring(g["c"], r, Color(1.0, 0.85, 0.5), 0.55)
	for id: Variant in w.input.sel_vehicles:
		var v := w.entity(id)
		if v and not v.gone:
			var vr := 95.0 if v.vdef.get("cannon", false) else 80.0
			_dashed_ring(v.position, vr, Color(1.0, 0.85, 0.5), 0.55)


## How far your eyes see, in pale blue: a watchtower being placed (and with a
## lookout up it) or picked out, a drone or a recon vehicle selected - the
## weapon ranges layer adds every selected vehicle's.
func _sight_rings() -> void:
	var w := hud.world
	var inp := w.input
	if inp.place_kind == "watchtower" and inp.ghost:
		var gp: Vector3 = inp.ghost.position
		gp.y = 0.0
		_dashed_ring(gp, Vision.TOWER, RECON_COL, 0.6)
		_dashed_ring(gp, Vision.TOWER_MANNED, RECON_COL, 0.3)
	if inp.sel_structure != 0:
		var st := w.entity(inp.sel_structure)
		if st is Structure and not st.gone and st.built and st.team >= 0 and (st.skind == "watchtower" or hud.map_layer("ranges")):
			var r := Vision.structure_sight(st)
			if r > 0.0:
				_dashed_ring(st.position, r, RECON_COL, 0.6)
	for id: Variant in inp.sel_vehicles:
		var v := w.entity(id)
		if v is Vehicle and not v.gone and (v.base() == "uav" or (v.vdef.has("sight") and (hud.map_layer("ranges") or float(v.vdef.sight) >= 75.0))):
			_dashed_ring(v.position, float(v.vdef.get("sight", Vision.VEHICLE)), RECON_COL, 0.55)


## The map grid the radio uses (A-H across, 1-8 down), drawn on the ground.
func _map_grid(cam: Camera3D, vs: Vector2) -> void:
	var col := Color(0.75, 0.9, 1.0, 0.16)
	var cell := MapDims.CELL
	for i in MapDims.GRID + 1:
		var x := -MapDims.HALF + i * cell
		var pts := PackedVector2Array()
		var pts2 := PackedVector2Array()
		for k in MapDims.GRID * 4 + 1:
			var z := -MapDims.HALF + k * cell * 0.25
			var p1 := Vector3(x, 0.2, z)
			var p2 := Vector3(z, 0.2, x)
			if cam.is_position_behind(p1) or cam.is_position_behind(p2):
				pts = PackedVector2Array()
				pts2 = PackedVector2Array()
				break
			pts.append(cam.unproject_position(p1))
			pts2.append(cam.unproject_position(p2))
		if pts.size() > 1:
			draw_polyline(pts, col, 1.0, true)
			draw_polyline(pts2, col, 1.0, true)
	for cx in MapDims.GRID:
		for cz in MapDims.GRID:
			var c := Vector3(-MapDims.HALF + cx * cell + 3.0, 0.2, -MapDims.HALF + cz * cell + 5.0)
			if cam.is_position_behind(c):
				continue
			var sp := cam.unproject_position(c)
			if sp.x < 0 or sp.y < 0 or sp.x > vs.x or sp.y > vs.y:
				continue
			UiKit.mono_at(self, sp, "%s%d" % ["ABCDEFGHIJKLMNOP"[cx], cz + 1], 10, Color(0.75, 0.9, 1.0, 0.45))


func _mark(nm: String) -> void:
	hud.world.vp("ovl " + nm, _pt)
	_pt = Time.get_ticks_usec()
