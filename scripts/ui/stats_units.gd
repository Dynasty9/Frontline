class_name StatsUnits
extends StatsPage
## The stats panel's Units tab: every squad and vehicle.

const COLS := [
	["owner", "COMMANDER", 150, ""],
	["kills", "KILLS", 54, "Enemy soldiers killed."],
	["downs", "WOUNDED", 74, "Enemy soldiers put down wounded."],
	["veh", "VEHICLES", 72, "Enemy vehicles destroyed."],
	["lost", "LOSSES", 62, "Own men killed or captured."],
	["men", "STRENGTH", 96, "Men still standing, of the most it had."],
	["time", "IN ACTION", 80, "How long it has been in the field."],
	["status", "STATUS", 112, ""],
]
const MAX_ROWS := 60

func _draw() -> void:
	if not begin():
		return
	var w := size.x
	var cols := COLS.duplicate()
	var fixed := 0.0
	for col: Array in cols:
		fixed += float(col[2])
	if w - fixed < 200.0:
		cols.remove_at(0)  # no room for whose it is
		fixed -= 150.0
	var name_w := w - fixed
	ink = p.appear(0.0)
	columns("Unit", name_w, cols, ["owner"])
	settle()
	var y := 28.0
	var now := float(p.report.get("t", 0.0))
	var n := 0
	for t: int in p.sides_in_order():
		var us := _side_units(t)
		if us.is_empty():
			continue
		y += 6.0
		var alive := 0
		for u: Dictionary in us:
			if float(u.t1) < 0.0:
				alive += 1
		slide(p.appear(0.03 + mini(n, 12) * 0.02), -UiMotion.TRAVEL_MD)
		side_label(4, y, t, "%d FIELDED  ·  %d IN ACTION" % [us.size(), alive])
		settle()
		y += 30.0
		var names := _row_names(us)
		for i in mini(us.size(), MAX_ROWS):
			var u: Dictionary = us[i]
			var d := 0.05 + mini(n, 12) * 0.02
			n += 1
			slide(p.appear(d), UiMotion.TRAVEL_MD)
			var r := Rect2(0, y, w, 38)
			if hot(r):
				rect(r, UiKit.fa(UiKit.TEXT, 0.05))
			rule_under(0, r.end.y, w)
			var veh := String(u.kind) == "vehicle"
			var mine := int(u.owner) == p.me_id or p.me_team < 0  # (an observer's are all his to look at)
			mark(8, y + 9, t)
			var nm: String = names[String(u.key)]
			# your own units in full strength, the others' (a co-commander's, the enemy's) a step down
			cap(24, y + 17, nm, 14, UiKit.TEXT if mine else UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, name_w - 28.0)
			cap(24, y + 31, "Vehicle" if veh else String(u.kind), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_LEFT, name_w - 28.0)
			var x := name_w
			for col: Array in cols:
				var cw := float(col[2])
				_cell(col[0], x, y, cw, u, d, now)
				x += cw
			settle()
			y += 40.0
		if us.size() > MAX_ROWS:
			fig(24, y + 16, "+%d MORE" % (us.size() - MAX_ROWS), 12, UiKit.FAINT)
			y += 26.0
	fit(y + 8.0)


## A side's units, the most kills (a vehicle counts three) first.
func _side_units(t: int) -> Array:
	var us := []
	for u: Dictionary in p.report.get("units", []):
		if int(u.team) == t:
			us.append(u)
	us.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa := int(a.kills) + int(a.veh_kills) * 3
		var sb := int(b.kills) + int(b.veh_kills) * 3
		return sa > sb if sa != sb else float(a.t0) < float(b.t0))
	return us


## Each unit's name for its row, by its key: vehicles of one kind get a
## number each, in the order they arrived.
static func _row_names(us: Array) -> Dictionary:
	var seq := {}
	var vno := {}
	var by_t := us.duplicate()
	by_t.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.t0) < float(b.t0))
	for u: Dictionary in by_t:
		if String(u.kind) == "vehicle":
			seq[String(u.name)] = int(seq.get(String(u.name), 0)) + 1
			vno[String(u.key)] = int(seq[String(u.name)])
	var names := {}
	for u: Dictionary in us:
		var veh := String(u.kind) == "vehicle"
		names[String(u.key)] = String(u.name) + ((" %d" % int(vno.get(String(u.key), 1))) if veh and int(seq.get(String(u.name), 0)) > 1 else "")
	return names


## One column of a unit's row: `ck` from COLS, at x, cw wide; `d` its
## appearance delay, `now` the report's time.
func _cell(ck: String, x: float, y: float, cw: float, u: Dictionary, d: float, now: float) -> void:
	var veh := String(u.kind) == "vehicle"
	var gone := float(u.t1) >= 0.0
	match ck:
		"owner":
			cap(x, y + 24, String(p.names.get(int(u.owner), "-")), 12, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0)
		"kills", "downs", "veh", "lost":
			var field := "veh_kills" if ck == "veh" else ck
			var v := float(u.get(field, 0))
			var s := UiKit.fmt_num(p.num("u%s%s" % [String(u.key), ck], v, d + 0.05, 0.7))
			fig(x, y + 24, s, 15, UiKit.TEXT if v > 0.0 else UiKit.FAINT, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
		"men":
			if veh:
				fig(x, y + 24, "-", 13, UiKit.FAINT, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
			else:
				# a pip a man, lit while he stands
				var most := maxi(int(u.men), int(u.alive))
				var pw := most * 5.0 - 2.0
				UiKit.pips(self, Vector2(x + cw - 10.0 - pw, y + 14), int(u.alive), 0, most - int(u.alive), 11.0, ink)
		"time":
			fig(x, y + 24, UiKit.fmt_time((float(u.t1) if gone else now) - float(u.t0)), 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
		"status":
			# a state, as a code in its colour
			var st := ("Destroyed" if veh else "Wiped out") if gone else "In field"
			fig(x, y + 24, st.to_upper(), 12, UiKit.BAD if gone else UiKit.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
