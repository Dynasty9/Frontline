class_name HudOrbat
extends Control
## Order of battle: every allied unit, grouped by where it fights (infantry,
## support teams, then land, air and sea vehicles), a line each (docs/UI.md,
## Row): its symbol, callsign and strength in pips. What it was told to do
## (MOV D8, DEF E4) shows only under the hand or while it's selected; a row
## speaks up by itself only when the unit needs its commander (PINNED,
## CONTACT, ROUTING, LOW AMMO, IMMOBILISED). It sits
## on the left scrim with no box: a header, then rows with a rule under each.
## Click a row to select the unit and look at it, Shift+click to add it to
## the selection, double-click to zoom in on it. Observers see both sides.

const ROW_H := 26.0
const HEAD_H := 22.0
const SEC_H := 20.0
const W := 320.0

var hud: Hud
var open := true
var _scroll := 0.0
var _content_h := 0.0
var _rows: Array = []  # [Rect2, kind ("sq"/"veh"), id, commandable]
var _sections: Array = []  # [Rect2, [[kind, id], ...]]: a heading selects everything under it
var _head := Rect2()
var _pointer := Vector2.INF  # where the cursor is over the list (rows are matched to it as they're drawn)


## What the list is drawn on: a sheet over it, drawn again only when what
## it shows has changed (_draw).
var _paper: Control


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	open = bool(Settings.get_v("orbat"))
	_paper = Control.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.draw.connect(_paint)
	add_child(_paper)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_pointer = ev.position
		queue_redraw()
	elif ev is InputEventPanGesture:
		# two fingers on a trackpad scroll the list
		_scroll = clampf(_scroll + (ev as InputEventPanGesture).delta.y * 30.0, 0.0, maxf(0.0, _content_h - size.y))
		_rows.clear()  # the rows moved under the cursor: drawn again before they're asked
		queue_redraw()
		accept_event()
	elif ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll = clampf(_scroll + (-ROW_H if mb.button_index == MOUSE_BUTTON_WHEEL_UP else ROW_H), 0.0, maxf(0.0, _content_h - size.y))
			_pointer = mb.position
			_rows.clear()
			queue_redraw()
			accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if _head.has_point(mb.position):
			toggle()
			accept_event()
			return
		for sc: Array in _sections:
			if (sc[0] as Rect2).has_point(mb.position):
				_pick_all(sc[1], mb.shift_pressed)
				accept_event()
				return
		for r: Array in _rows:
			if (r[0] as Rect2).has_point(mb.position):
				_pick(String(r[1]), int(r[2]), bool(r[3]), mb.shift_pressed, mb.double_click)
				accept_event()
				return


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_pointer = Vector2.INF
		queue_redraw()


## The row under the cursor: ["sq", sid] or ["veh", eid], or []. Matched by
## where the rows are now, so a list scrolled under a still cursor follows.
func hovered() -> Array:
	if not open or (is_inside_tree() and not is_visible_in_tree()):
		return []  # folded, or hidden with the rest of the HUD
	for row: Array in _rows:
		if _is_hovered(row[0]):
			return [String(row[1]), int(row[2])]
	return []


func _is_hovered(rect: Rect2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(_pointer) and rect.has_point(_pointer)


func content_h() -> float:
	return _content_h


func toggle() -> void:
	open = not open
	_rows.clear()
	Settings.v["orbat"] = open
	Sfx.ui("click")
	queue_redraw()


func _pick(kind: String, id: int, mine: bool, add: bool, dbl: bool) -> void:
	var w := hud.world
	var inp: PlayerInput = w.input
	if inp == null:
		return
	var at := Vector3.INF
	if kind == "sq":
		var c := Vector3.ZERO
		var n := 0
		for s in w.soldiers:
			if s.sid == id and s.life != Soldier.Life.DEAD and s.life != Soldier.Life.HIDDEN:
				c += s.position
				n += 1
		if n > 0:
			at = c / n
		if mine or w.local_team < 0:
			if not add:
				inp.clear_selection()
			if id in inp.sel_squads:
				inp.sel_squads.erase(id)
			else:
				inp.sel_squads.append(id)
	else:
		var v: Entity = w.entity(id)
		if v:
			at = v.position
		if mine or w.local_team < 0:
			if not add:
				inp.clear_selection()
			if id in inp.sel_vehicles:
				inp.sel_vehicles.erase(id)
			else:
				inp.sel_vehicles.append(id)
	Sfx.ui("click")
	if at != Vector3.INF and w.cam:
		w.cam.glide_to(at, 22.0 if dbl else -1.0)
		if w.director:
			w.director.active = false


## A heading clicked: every unit of yours under it (all the air, all the
## boats), added to the selection with Shift.
func _pick_all(units: Array, add: bool) -> void:
	var inp: PlayerInput = hud.world.input
	if inp == null or units.is_empty():
		return
	if not add:
		inp.clear_selection()
	for u: Array in units:
		if String(u[0]) == "sq":
			if not int(u[1]) in inp.sel_squads:
				inp.sel_squads.append(int(u[1]))
		elif not int(u[1]) in inp.sel_vehicles:
			inp.sel_vehicles.append(int(u[1]))
	Sfx.ui("click")


# --- drawing ------------------------------------------------------------------------------

## What the list showed when it was last drawn, as plain values (_signature).
var _shown: Array = []
## What the last comparison found, waiting for the sheet to be drawn from it.
var _seen: Array = []
## Each listed squad's state (Hud.squad_state) as the last comparison worked
## it out, by squad id: the rows are drawn from these rather than asking again.
var _states := {}
## What the last comparison gathered and laid out ([frame, local team, scroll,
## size, by_sid, squads, vehicles, lines, where they end]): the sheet is drawn
## in the same frame, from the same list, rather than gathering every man
## into his squad and laying the list out a second time (_gathered).
var _gather: Array = []


## Asked for ten times a second by the HUD, and whenever the cursor, the
## scroll or the fold changes: the list is drawn again only if something it
## shows has. Drawing it is a few hundred calls into the renderer (every
## callsign and code twice, for its outline), about 2 ms of script each time
## in an AI battle, and most of the time it drew just what it had before.
func _draw() -> void:
	var started := Time.get_ticks_usec()
	# (rows thrown away by a scroll are found again by drawing them)
	var now := _signature()
	if (open and _rows.is_empty()) or now != _shown:
		_seen = now
		_paper.queue_redraw()
	if hud and hud.world:
		hud.world.vp("roster drawing", started)


func _paint() -> void:
	var started := Time.get_ticks_usec()
	_draw_content()
	# The sheet is drawn from the squads' states the comparison worked out
	# (_states), so it shows just what _seen describes. If anything moved on
	# in between, the next comparison finds it and draws again: never a stale
	# picture, and no second pass over every squad to describe it.
	_shown = _seen
	if hud and hud.world:
		hud.world.vp("roster drawing", started)


## Everything the list's drawing reads, in the order it's drawn: while this
## stays the same, so does the picture. (Anything new shown on a row goes in
## here too.) Every unit's place in the list is in it, but what a row says
## only for the rows on screen: the list scrolls under a window of about ten
## rows, and an observer's list holds both sides' squads, most of them out
## of sight, whose state was worked out ten times a second for nothing.
func _signature() -> Array:
	var w := hud.world if hud else null
	if w == null or w.input == null:
		return [false]
	var lt: int = w.local_team
	var teams: Array = [lt] if lt >= 0 else [0, 1]
	var by_sid := _squads_by_sid(w, teams)
	var sqs := _living_squads(by_sid)
	var vehs := _listed_vehicles(w, teams)
	var inp: PlayerInput = w.input
	var sig: Array = [lt, open, _scroll, size, _pointer, Keys.label("orbat"), sqs.size() + vehs.size()]
	_states.clear()
	_gather.clear()
	if not open:
		return sig
	sig.append_array([inp.sel_squads.duplicate(), inp.sel_vehicles.duplicate(), hud.focus_sid, hud.focus_veh])
	if w.coop:
		sig.append_array([w.coop.sel_sq.duplicate(), w.coop.sel_veh.duplicate()])
	var top := HEAD_H
	var bottom := size.y - 2.0
	var lines := _layout(teams, sqs, vehs, by_sid)
	_gather = [Engine.get_process_frames(), lt, _scroll, size, by_sid, sqs, vehs, lines, _layout_end]
	for line: Array in lines:
		var kind: int = line[0]
		var shown := _visible_row(float(line[1]), ROW_H, top, bottom)
		if kind == Line.SQUAD:
			var sid: int = line[2]
			var mem: Array = by_sid[sid]
			sig.append_array([sid, mem[0].team, inp.is_mine(mem[0]), line[3]])
			if not shown:
				continue
			var st: Dictionary = hud.squad_state(sid, mem)
			_states[sid] = st
			var sel: bool = sid in inp.sel_squads
			var look: bool = sel or _is_hovered(Rect2(0, float(line[1]), W, ROW_H)) or sid == hud.focus_sid
			sig.append_array(_row_shows(st, mem, look, sel))
		elif kind == Line.VEHICLE:
			var v: Vehicle = line[2]
			sig.append_array([v.eid, v.team, inp.is_mine(v), v.vkind])
			if shown:
				sig.append_array([String(v.display_name()), v.health_frac(), v.flags,
					Defs.flat(v.position - v._last_pos).length() > 0.02])
	return sig


func _draw_content() -> void:
	var w := hud.world
	if w == null or w.input == null:
		return
	_rows.clear()
	_sections.clear()
	var lt: int = w.local_team
	var teams: Array = [lt] if lt >= 0 else [0, 1]
	# gather: squads by sid, vehicles (as the comparison just did, if it did)
	var by_sid: Dictionary
	var sqs: Array
	var vehs: Array
	var lines: Array
	if open and _gathered(lt):
		by_sid = _gather[4]
		sqs = _gather[5]
		vehs = _gather[6]
		lines = _gather[7]
		_layout_end = _gather[8]
	else:
		by_sid = _squads_by_sid(w, teams)
		sqs = _living_squads(by_sid)
		vehs = _listed_vehicles(w, teams)
	_draw_head(sqs.size() + vehs.size())
	if not open:
		return
	if lines.is_empty():
		lines = _layout(teams, sqs, vehs, by_sid)
	# body (scrolling, clipped)
	var top := HEAD_H
	var bottom := size.y - 2.0
	for line: Array in lines:
		var y: float = line[1]
		match int(line[0]):
			Line.TEAM:
				_team_header(y, int(line[2]), top, bottom)
			Line.SECTION:
				_add_section(y, line[4], line[5], by_sid)
				_section(y, String(line[2]), top, bottom, int(line[3]))
			Line.SQUAD:
				_squad_row(y, int(line[2]), by_sid[line[2]], top, bottom)
			Line.VEHICLE:
				_vehicle_row(y, line[2], top, bottom)
	_content_h = _layout_end + _scroll + 4.0
	if _content_h > size.y:
		_scroll_bar()


## Whether the comparison gathered and laid out the list this frame, as it
## stands now: the sheet is drawn just after it (_draw queues it), with no
## tick in between, so it is the same list. Drawn on its own (resized,
## shown again) the sheet gathers afresh.
func _gathered(lt: int) -> bool:
	return not _gather.is_empty() and int(_gather[0]) == Engine.get_process_frames() \
		and int(_gather[1]) == lt and float(_gather[2]) == _scroll and _gather[3] == size


## What a line of the list is (_layout).
enum Line { TEAM, SECTION, SQUAD, VEHICLE }

## Where the last layout's lines end, scrolled (_layout).
var _layout_end := 0.0


## The list's lines in the order they're drawn, each where it goes as the list
## is scrolled now: [Line.TEAM, y, team], [Line.SECTION, y, label, count,
## squad ids, vehicles], [Line.SQUAD, y, sid, symbol] or [Line.VEHICLE, y,
## vehicle]. Each side: infantry squads, support teams, then its vehicles by
## where they fight. Both the comparison and the drawing go by it, so they
## agree on which rows are on screen.
## (Kept while what it's laid out from stands: the same squads as gathered,
## the same living squads and listed vehicles on the same sides, and the same
## scroll. Ten times a second it laid the same list out again, most of the
## comparison's time in a big battle once the gathering was kept. The lines
## are only read after, by the comparison and the drawing.)
func _layout(teams: Array, sqs: Array, vehs: Array, by_sid: Dictionary) -> Array:
	var vteams := PackedInt32Array()
	vteams.resize(vehs.size())
	for i in vehs.size():
		vteams[i] = (vehs[i] as Vehicle).team
	if _layout_key.size() == 6 and is_same(_layout_key[0], by_sid) and _layout_key[1] == teams \
			and _layout_key[2] == sqs and _layout_key[3] == vehs and _layout_key[4] == vteams \
			and float(_layout_key[5]) == _scroll:
		_layout_end = _layout_kept_end
		return _layout_kept
	var lines := _lay_out(teams, sqs, vehs, by_sid)
	_layout_key = [by_sid, teams.duplicate(), sqs.duplicate(), vehs.duplicate(), vteams, _scroll]
	_layout_kept = lines
	_layout_kept_end = _layout_end
	return lines


## The last layout (_layout), what it was laid out from, and where it ended.
var _layout_key: Array = []
var _layout_kept: Array = []
var _layout_kept_end := 0.0


func _lay_out(teams: Array, sqs: Array, vehs: Array, by_sid: Dictionary) -> Array:
	var lines := []
	var y := HEAD_H + 2.0 - _scroll
	for t: int in teams:
		var mine_sqs := []
		var support := []
		var syms := {}
		for sid: int in sqs:
			var mem: Array = by_sid[sid]
			if mem[0].team != t:
				continue
			var sym := _symbol_of(sid, mem)
			syms[sid] = sym
			if String(sym[1]) != "" or mem.size() <= 2:
				support.append(sid)
			else:
				mine_sqs.append(sid)
		var by_dom := {"land": [], "air": [], "sea": []}
		for v: Vehicle in vehs:
			if v.team == t:
				(by_dom[domain_of(String(v.vkind))] as Array).append(v)
		if teams.size() > 1:
			lines.append([Line.TEAM, y, t])
			y += SEC_H
		for group: Array in [["Infantry", mine_sqs], ["Support", support]]:
			var sids: Array = group[1]
			if sids.is_empty():
				continue
			lines.append([Line.SECTION, y, String(group[0]), sids.size(), sids, []])
			y += SEC_H
			for sid: int in sids:
				lines.append([Line.SQUAD, y, sid, syms[sid]])
				y += ROW_H
		for dom: Array in DOMAINS:
			var dv: Array = by_dom[dom[0]]
			if dv.is_empty():
				continue
			lines.append([Line.SECTION, y, String(dom[1]), dv.size(), [], dv])
			y += SEC_H
			for v: Vehicle in dv:
				lines.append([Line.VEHICLE, y, v])
				y += ROW_H
	_layout_end = y
	return lines


## The sides' soldiers in squads, by squad id.
## (Typed, one look-up a man, and the sides as a range: [lt] or [0, 1]. Done
## for every man ten times a second, it was a fifth of the list's time.)
## (Kept while nobody has joined or left the list, a squad or a side since
## (Soldier.lineup_rev): the walk over every man was a fifth of the list's
## time again, and in a fight the men stay in their squads for minutes.)
func _squads_by_sid(w: World, teams: Array) -> Dictionary:
	var lo: int = teams[0]
	var hi: int = teams[teams.size() - 1]
	if _by_sid_key.size() == 4 and int(_by_sid_key[0]) == w.get_instance_id() and int(_by_sid_key[1]) == Soldier.lineup_rev \
			and int(_by_sid_key[2]) == lo and int(_by_sid_key[3]) == hi:
		return _by_sid
	var by_sid := {}
	for s: Soldier in w.soldiers:
		var sid: int = s.sid
		var t: int = s.team
		if sid == 0 or t < lo or t > hi:
			continue
		var mem: Variant = by_sid.get(sid)
		if mem == null:
			by_sid[sid] = [s]
		else:
			(mem as Array).append(s)
	_by_sid = by_sid
	_by_sid_key = [w.get_instance_id(), Soldier.lineup_rev, lo, hi]
	_symbols.clear()
	return by_sid


## A squad's map symbol (MapSymbols.squad_symbol), worked out once for the
## squads as gathered (_squads_by_sid): it goes by the kinds of men in it, and
## a man's kind is set before he joins the battle's list, so while nobody
## joins, leaves or changes squad (Soldier.lineup_rev) every squad's symbol
## stands. Looked up for every squad ten times a second to lay the list out,
## it was most of the layout's time in a big battle.
func _symbol_of(sid: int, mem: Array) -> Array:
	var sym: Variant = _symbols.get(sid)
	if sym == null:
		sym = MapSymbols.squad_symbol(mem)
		_symbols[sid] = sym
	return sym


## The squads last gathered (_squads_by_sid), and what they were gathered for:
## [the world's id, Soldier.lineup_rev, first side, last side].
var _by_sid: Dictionary = {}
var _by_sid_key: Array = []
## Each squad's symbol, for the squads last gathered (_symbol_of).
var _symbols: Dictionary = {}


## The squads with someone still in the fight.
func _living_squads(by_sid: Dictionary) -> Array:
	var sqs := []
	for sid: int in by_sid:
		var mem: Array = by_sid[sid]
		var alive := 0
		for s: Soldier in mem:
			if s.life == Soldier.Life.ALIVE or s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DOWNED:
				alive += 1
		if alive > 0:
			sqs.append(sid)
	return sqs


## The sides' vehicles, trucks left out.
func _listed_vehicles(w: World, teams: Array) -> Array:
	var vehs := []
	for v in w.vehicles:
		if v.team in teams and v.vkind != "truck" and not v.gone:
			vehs.append(v)
	return vehs


## The header: the word, the count, a rule; the key (and whether it's open)
## at the end.
func _draw_head(count: int) -> void:
	_head = Rect2(0, 0, W, HEAD_H)
	var x := UiKit.caps_at(_paper, Vector2(0, 15), "Orbat", 11, UiKit.DIM)
	x += 8.0 + UiKit.mono_at(_paper, Vector2(x + 8.0, 15), "%02d" % count, 11, UiKit.FAINT)
	# the key in its hairline box (docs/UI.md, Keys), then open or folded
	var ok := Keys.label("orbat")
	var end := "-" if open else "+"
	var ew := UiKit.mono_w(end, 11)
	UiKit.mono_at(_paper, Vector2(W - ew, 15), end, 11, UiKit.DIM)
	if ok != "":
		var kw := UiKit.mono_w(ok.to_upper(), 10) + 8.0
		UiKit.key(_paper, Vector2(W - ew - 6.0 - kw, 4.0), ok.to_upper(), false, 10)
		ew += kw + 6.0
	UiKit.rule(_paper, Vector2(x + 8.0, 11.5), Vector2(W - ew - 8.0, 11.5))


## The scroll bar: a hairline at the edge.
func _scroll_bar() -> void:
	var frac := size.y / _content_h
	var bh := maxf(24.0, (size.y - HEAD_H - 4.0) * frac)
	var by := HEAD_H + 2.0 + (_scroll / maxf(1.0, _content_h - size.y)) * (size.y - HEAD_H - 4.0 - bh)
	_paper.draw_rect(Rect2(W + 3, by, 2, bh), UiKit.RULE2)


const DOMAINS := [["land", "Land"], ["air", "Air"], ["sea", "Sea"]]


## Where a vehicle fights: "air" (it flies), "sea" (a boat) or "land".
static func domain_of(vkind: String) -> String:
	var d: Dictionary = Defs.VEHICLES.get(vkind, {})
	if d.get("air", false):
		return "air"
	if String(d.get("base", "")) == "boat":
		return "sea"
	return "land"


## What a squad's row says when nobody is looking at it: only what needs the
## commander, else nothing.
static func squad_alarm(st: Dictionary) -> String:
	if int(st.get("mstate", 0)) >= 3 or String(st.code).contains("ROUTING"):
		return "ROUTING"
	if bool(st.pinned):
		return "PINNED"
	if bool(st.low_ammo):
		return "LOW AMMO"
	if bool(st.contact):
		return "CONTACT"
	return ""


## A heading's hit box and the player's own units under it.
func _add_section(y: float, sids: Array, vehs: Array, by_sid: Dictionary) -> void:
	var w := hud.world
	var units := []
	for sid: int in sids:
		# (its first man, as gathered: looking him up in the whole army for every
		# squad was most of the list's drawing time in a big battle)
		var mem: Array = by_sid.get(sid, [])
		if not mem.is_empty() and w.input.is_mine(mem[0]):
			units.append(["sq", int(sid)])
	for v: Vehicle in vehs:
		if w.input.is_mine(v):
			units.append(["veh", v.eid])
	if not units.is_empty():
		_sections.append([Rect2(0, y, W, SEC_H), units])


func _visible_row(y: float, h: float, top: float, bottom: float) -> bool:
	return y >= top - 1.0 and y + h <= bottom


func _team_header(y: float, t: int, top: float, bottom: float) -> float:
	if _visible_row(y, SEC_H, top, bottom):
		var tc: Color = Defs.TEAM_COLORS[t]
		_paper.draw_rect(Rect2(0, y + 7, 7, 7), tc)
		UiKit.caps_at(_paper, Vector2(13, y + 15), Defs.TEAM_NAMES[t], 11, tc.lightened(0.25))
	return y + SEC_H


func _section(y: float, label: String, top: float, bottom: float, n := -1) -> float:
	if _visible_row(y, SEC_H, top, bottom):
		var lx := UiKit.caps_at(_paper, Vector2(0, y + 15), label, 10, UiKit.FAINT)
		if n >= 0:
			UiKit.mono_at(_paper, Vector2(lx + 6.0, y + 15), "%02d" % n, 10, UiKit.FAINT)
	return y + SEC_H


## A row's ground: the selected one washed with the accent fading out across
## it, the one under the cursor faintly lit; a rule under every one.
func _row_bg(r: Rect2, sel: bool) -> void:
	if sel:
		var a := UiKit.fa(UiKit.ACCENT, 0.22)
		var b := UiKit.fa(UiKit.ACCENT, 0.05)
		_paper.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([a, b, b, a]))
	elif _is_hovered(r):
		_paper.draw_rect(r, UiKit.fa(UiKit.TEXT, 0.05))
	UiKit.rule(_paper, Vector2(r.position.x, r.end.y - 0.5), Vector2(r.end.x, r.end.y - 0.5))


## A code's colour: dim unless it needs the commander.
func _code_col(st: Dictionary, sel: bool) -> Color:
	var code := String(st.code)
	if int(st.get("mstate", 0)) >= 3 or code.begins_with("ROUTING") or code.contains("FALL BACK"):
		return UiKit.BAD
	if bool(st.pinned):
		return UiKit.WARN
	return UiKit.ACCENT if sel else UiKit.DIM


func _squad_row(y: float, sid: int, mem: Array, top: float, bottom: float) -> float:
	var w := hud.world
	if not _visible_row(y, ROW_H, top, bottom):
		return y + ROW_H
	var r := Rect2(0, y, W, ROW_H)
	var team: int = mem[0].team
	var mine: bool = w.input.is_mine(mem[0])
	var sel: bool = sid in w.input.sel_squads
	_rows.append([r, "sq", sid, mine])
	_row_bg(r, sel)
	var st: Dictionary = _states[sid] if _states.has(sid) else hud.squad_state(sid, mem)
	var look: bool = sel or _is_hovered(r) or sid == hud.focus_sid
	var sym := _symbol_of(sid, mem)
	MapSymbols.nato(_paper, Vector2(11, y + ROW_H * 0.5), 17.0, team == w.local_team or w.local_team < 0, team, sym[0], "", 1.0)
	var by := int(w.coop.sel_sq.get(sid, 0)) if w.coop else 0
	if by != 0:
		# a co-commander has it selected: his colour down the row's edge
		_paper.draw_rect(Rect2(0, y + 3, 2, ROW_H - 6), Net.player_color(by))
	var x := 26.0 + UiKit.caps_at(_paper, Vector2(26, y + 17), Squad.callsign_of(team, sid), 13, UiKit.ACCENT if sel else UiKit.TEXT)
	var tag := String(sym[1])
	if tag != "":
		x += 5.0 + UiKit.caps_at(_paper, Vector2(x + 5.0, y + 17), tag, 10, UiKit.FAINT)
	if int(st.vet) > 0:
		x += 6.0 + MapSymbols.vet_chevrons(_paper, x + 6.0, y + 12.0, int(st.vet), -1.0)
	var shows := _row_shows(st, mem, look, sel)
	# strength: a pip per man, at the end
	var alive: int = shows[0]
	var hurt: int = shows[1]
	var pw := mem.size() * 5.0 - 2.0
	UiKit.pips(_paper, Vector2(W - pw - 2.0, y + 8), alive, hurt, mem.size() - alive - hurt)
	# what it's doing, as a code, cut to fit
	var cx := maxf(x + 12.0, 128.0)
	var code: String = shows[3]
	var maxw := W - pw - 12.0 - cx
	while code.length() > 3 and UiKit.mono_w(code, 12) > maxw:
		code = code.substr(0, code.length() - 2)
	UiKit.mono_at(_paper, Vector2(cx, y + 17), code, 12, shows[4])
	return y + ROW_H


## What a squad's row shows of how it stands (_squad_row), and so all the
## comparison (_signature) needs of it: [men up, men down, veterancy, its code
## before it's cut to fit, the code's colour]. The whole code under the hand,
## else only an alarm. (The comparison took every man's life and every part
## of the squad's state, most of which a row not looked at never shows: a man
## going to ground or a new grid in a code nobody sees drew the list again,
## nearly half the times it was compared in a 500-man fight.)
func _row_shows(st: Dictionary, mem: Array, look: bool, sel: bool) -> Array:
	var alive := 0
	var hurt := 0
	for s: Soldier in mem:
		if s.life == Soldier.Life.DOWNED:
			hurt += 1
		elif s.life != Soldier.Life.DEAD:
			alive += 1
	var code := String(st.code) if look else squad_alarm(st)
	if st.low_ammo and look:
		code += " · LOW AMMO"
	var cc := _code_col(st, sel)
	if not look:
		cc = {"ROUTING": UiKit.BAD, "PINNED": UiKit.WARN, "LOW AMMO": UiKit.WARN}.get(code, UiKit.TEXT)
	return [alive, hurt, int(st.vet), code, cc]


func _vehicle_row(y: float, v: Vehicle, top: float, bottom: float) -> float:
	var w := hud.world
	if not _visible_row(y, ROW_H, top, bottom):
		return y + ROW_H
	var r := Rect2(0, y, W, ROW_H)
	var mine: bool = w.input.is_mine(v)
	var sel: bool = v.eid in w.input.sel_vehicles
	_rows.append([r, "veh", v.eid, mine])
	_row_bg(r, sel)
	var hf: float = v.health_frac()
	var look: bool = sel or _is_hovered(r) or v.eid == hud.focus_veh
	var vs: Array = MapSymbols.vehicle_symbol(v.vkind)
	MapSymbols.nato(_paper, Vector2(11, y + ROW_H * 0.5), 17.0, v.team == w.local_team or w.local_team < 0, v.team, vs[0], "", 1.0)
	var by := int(w.coop.sel_veh.get(v.eid, 0)) if w.coop else 0
	if by != 0:
		_paper.draw_rect(Rect2(0, y + 3, 2, ROW_H - 6), Net.player_color(by))
	var x := 26.0 + UiKit.caps_at(_paper, Vector2(26, y + 17), String(v.display_name()), 13, UiKit.ACCENT if sel else UiKit.TEXT)
	UiKit.steps(_paper, Vector2(W - 40, y + 8), hf * 6.0, 6, UiKit.GOOD if hf > 0.6 else (UiKit.WARN if hf > 0.3 else UiKit.BAD), 5.0, 9.0)
	var code := "HOLD" if look else ""
	var col := UiKit.ACCENT if sel else UiKit.DIM
	if (v.flags & Vehicle.F_TRACK) != 0:
		code = "IMMOBILISED"
		col = UiKit.BAD
	elif (v.flags & Vehicle.F_FIRE) != 0:
		code = "ENGAGING"
		col = UiKit.WARN
	elif hf < 0.4:
		code = "BADLY DAMAGED"
		col = UiKit.BAD
	elif Defs.flat(v.position - v._last_pos).length() > 0.02 and look:
		code = "MOVING"
	UiKit.mono_at(_paper, Vector2(maxf(x + 12.0, 128.0), y + 17), code, 12, col)
	return y + ROW_H
