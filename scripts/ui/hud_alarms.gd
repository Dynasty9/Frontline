class_name HudAlarms
extends Control
## While the side panels are hidden (Hud.reveal, docs/UI.md "Quiet by default"),
## the order of battle still speaks up when it must: a squad that has just been
## pinned, broken or run short of ammunition, or a vehicle just immobilised or
## badly hit, gets a line here for a few seconds, where the list would be: its
## symbol, its callsign and the alarm. Click the line to pick the unit, as in
## the list. Being in a fight isn't an alarm (it's what a battle is), and an
## alarm that stays doesn't keep shouting: it says so once, then waits in the
## list for the commander's hand.

const SHOW_S := 6.0  # how long a new alarm stays up
const MAX_ROWS := 4
const SCAN_S := 0.25  # how often the units are looked over

var hud: Hud
var alpha := 0.0  # how far the list is hidden: 1 when it's out of sight
var _since := {}  # "sq:12" / "veh:40" -> [alarm, when it began (msec)]
var _rows: Array = []  # [Rect2, kind, id, commandable]
var _scan_t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Looks the side's units over for alarms that have just begun.
func tick(dt: float) -> void:
	_scan_t -= dt
	if _scan_t > 0.0:
		return
	_scan_t = SCAN_S
	var w := hud.world
	if w == null or w.input == null or w.local_team < 0:
		_since.clear()
		return
	var now := Time.get_ticks_msec()
	var by_sid := {}
	for s in w.soldiers:
		if s.sid == 0 or s.team != w.local_team:
			continue
		if not by_sid.has(s.sid):
			by_sid[s.sid] = []
		by_sid[s.sid].append(s)
	var seen := {}
	for sid: Variant in by_sid:
		var mem: Array = by_sid[sid]
		var alive := false
		for s: Variant in mem:
			if s.life == Soldier.Life.ALIVE or s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DOWNED:
				alive = true
				break
		if not alive:
			continue
		var alarm := HudOrbat.squad_alarm(hud.squad_state(int(sid), mem))
		if alarm == "CONTACT":
			alarm = ""
		_note("sq:%d" % int(sid), alarm, now, seen)
	for v in w.vehicles:
		if v.team != w.local_team or v.gone or v.vkind == "truck":
			continue
		var va := ""
		if (v.flags & Vehicle.F_TRACK) != 0:
			va = "IMMOBILISED"
		elif v.health_frac() < 0.4:
			va = "BADLY DAMAGED"
		_note("veh:%d" % v.eid, va, now, seen)
	for k: Variant in _since.keys():
		if not seen.has(k):
			_since.erase(k)
	queue_redraw()


func _note(key: String, alarm: String, now: int, seen: Dictionary) -> void:
	if alarm == "":
		return
	seen[key] = true
	var was: Array = _since.get(key, [])
	if was.is_empty() or String(was[0]) != alarm:
		_since[key] = [alarm, now]


## The alarms still worth saying, newest first: [key, alarm, age in seconds].
func current() -> Array:
	var now := Time.get_ticks_msec()
	var out := []
	for k: Variant in _since:
		var age := (now - int(_since[k][1])) / 1000.0
		if age < SHOW_S:
			out.append([String(k), String(_since[k][0]), age])
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return float(a[2]) < float(b[2]))
	return out.slice(0, MAX_ROWS)


func _draw() -> void:
	_rows.clear()
	if alpha <= 0.01 or hud == null or hud.world == null:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	var w := hud.world
	var y := 0.0
	for it: Variant in current():
		var parts := String(it[0]).split(":")
		var kind := parts[0]
		var id := int(parts[1])
		var age: float = it[2]
		# arrive with a flicker, leave quickly at the end
		var a := alpha * clampf((SHOW_S - age) / 0.4, 0.0, 1.0)
		if not UiMotion.reduced() and age < 0.12 and fmod(age, 0.12) >= 0.06:
			a = 0.0
		var r := Rect2(0, y, HudOrbat.W, HudOrbat.ROW_H)
		var col := UiKit.BAD if String(it[1]) in ["ROUTING", "IMMOBILISED", "BADLY DAMAGED"] else UiKit.WARN
		var nm := ""
		var team := w.local_team
		var sym: Array = ["inf", ""]
		var mine := false
		if kind == "sq":
			var mem := []
			for s in w.soldiers:
				if s.sid == id:
					mem.append(s)
			if mem.is_empty():
				continue
			nm = Squad.callsign_of(team, id)
			sym = MapSymbols.squad_symbol(mem)
			mine = w.input.is_mine(mem[0])
		else:
			var v := w.entity(id)
			if v == null or not (v is Vehicle):
				continue
			nm = String(v.display_name())
			sym = MapSymbols.vehicle_symbol(v.vkind)
			mine = w.input.is_mine(v)
		_rows.append([r, kind, id, mine])
		draw_rect(r, UiKit.fa(UiKit.INK, 0.55 * a))
		draw_rect(Rect2(r.position.x, r.position.y + 3.0, 2.0, r.size.y - 6.0), UiKit.fa(col, a))
		MapSymbols.nato(self, Vector2(15, y + HudOrbat.ROW_H * 0.5), 17.0, true, team, sym[0], "", a)
		var x := 30.0 + UiKit.caps_at(self, Vector2(30, y + 17), nm, 13, UiKit.fa(UiKit.TEXT, a))
		UiKit.mono_at(self, Vector2(maxf(x + 12.0, 128.0), y + 17), String(it[1]), 12, UiKit.fa(col, a))
		y += HudOrbat.ROW_H + 2.0
	mouse_filter = Control.MOUSE_FILTER_STOP if not _rows.is_empty() and alpha > 0.5 else Control.MOUSE_FILTER_IGNORE


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		for r: Variant in _rows:
			if (r[0] as Rect2).has_point(mb.position):
				hud.orbat._pick(String(r[1]), int(r[2]), bool(r[3]), mb.shift_pressed, mb.double_click)
				accept_event()
				return
