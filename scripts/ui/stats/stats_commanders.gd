class_name StatsCommanders
extends StatsPage
## The stats panel's Commanders tab: the table and the selected commander's breakdown.

## [key, header, width, tooltip]
const COLS := [
	["rating", "RATING", 150, "How well they fought, 0-100: mostly what they destroyed against what they lost (by supply value), then marksmanship and their share of their side's fight."],
	["score", "SCORE", 66, "Value destroyed, plus 100 a FOB taken, 50 a town, 15 a prisoner, 5 a man saved, 2 a structure built."],
	["kills", "KILLS", 54, "Enemy soldiers killed."],
	["lost", "LOSSES", 62, "Own soldiers killed or captured."],
	["kd", "K/D", 48, "Kills for every man lost."],
	["veh", "VEHICLES", 76, "Enemy vehicles destroyed / own vehicles lost."],
	["acc", "ACCURACY", 78, "Rounds that hit what they were aimed at."],
	["ex", "EXCHANGE", 80, "Supply value destroyed against supply value lost."],
	["spent", "SPENT", 64, "Supply spent."],
	["fielded", "FIELDED", 66, "Squads and vehicles trained or built."],
]
const DROP := ["fielded", "spent", "kd", "score", "ex"]  # what goes first when it's narrow
const ROW_H := 54.0
var _rows: Array = []  # [Rect2, commander id]
var _n := 0  # rows drawn so far (their stagger)
var _d0 := 0.0  # when the breakdown last changed commander (it comes in again from then)

func _cols(w: float) -> Array:
	var cols := COLS.duplicate()
	var total := 0.0
	for col: Array in cols:
		total += float(col[2])
	for k: String in DROP:
		if w - total >= 190.0:
			break
		for i in cols.size():
			if cols[i][0] == k:
				total -= float(cols[i][2])
				cols.remove_at(i)
				break
	return cols

func _draw() -> void:
	_rows.clear()
	_n = 0
	if not begin():
		return
	var w := size.x
	var cols := _cols(w)
	var name_w := w
	for col: Array in cols:
		name_w -= float(col[2])
	ink = p.appear(0.0)
	columns("Commander", name_w, cols, ["rating"])
	settle()
	var y := 28.0
	var sds: Array = p.report.sides
	for t: int in p.sides_in_order():
		var pl := p.players_of(t)
		if pl.is_empty():
			continue
		y += 6.0
		slide(p.appear(0.03 + _n * 0.03), -UiMotion.TRAVEL_MD)
		side_label(4, y, t, result_tag(t))
		settle()
		y += 30.0
		for c2: Dictionary in pl:
			y = _row(c2, sds[t], y, w, name_w, cols, false)
		if pl.size() > 1 and p.known(t):
			var tot: Dictionary = (sds[t] as Dictionary).duplicate()
			tot["name"] = "Side total"
			tot["id"] = 0
			tot["team"] = t
			y = _row(tot, sds[t], y, w, name_w, cols, true)
	y += 16.0
	y = _detail(y, w)
	settle()
	fit(y + 8.0)

func _row(cm: Dictionary, side: Dictionary, y: float, w: float, name_w: float, cols: Array, total: bool) -> float:
	var id := int(cm.get("id", 0))
	var d := 0.06 + mini(_n, 10) * 0.03
	_n += 1
	var a := p.appear(d)
	slide(a, UiMotion.TRAVEL_MD)
	var r := Rect2(0, y, w, ROW_H - 6.0)
	var me := id == p.me_id
	var key := "c%d_%d" % [id, int(cm.get("team", 0))]
	if not total:
		# the one whose breakdown is open: washed with the accent behind a 2 px edge
		var on := id == p.pick
		if on:
			rect(r, UiKit.fa(UiKit.ACCENT, 0.08))
			rect(Rect2(0, y, 2, r.size.y), UiKit.ACCENT)
		elif hot(r):
			rect(r, UiKit.fa(UiKit.TEXT, 0.05))
		rule_under(0, r.end.y, w)
		_rows.append([r, id])
		mark(14, y + 12, int(cm.team))
		cap(30, y + 21, String(cm.name), 15, UiKit.ACCENT if me else UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, name_w - 38.0)
		fig(30, y + 38, p.who_tag(cm).to_upper(), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_LEFT, name_w - 38.0)
		tip(Rect2(0, y, name_w, ROW_H), "Click for the breakdown.")
	else:
		cap(30, y + 28, "Side total", 10, UiKit.FAINT)
		rule_under(0, r.end.y, w)
	var x := name_w
	var cy := y + 30.0
	for col: Array in cols:
		var cw := float(col[2])
		var ck: String = col[0]
		if ck == "rating":
			if not total:
				var rv := BattleStats.rating(cm, side)
				var shown := p.num(key + "r", rv, d + 0.1, 1.1)
				var rc := UiKit.rating_col(shown)
				UiFx.ring(self, Vector2(x + 14, cy - 5), 12.0, 2.0, shown / 100.0, rc, ink)
				big(x + 34, cy + 1, "%d" % int(round(shown)), 19, rc)
				cap(x + 62, cy - 1, UiKit.rating_word(rv), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_LEFT, cw - 64.0, 1)
			x += cw
			continue
		var s := _cell_text(ck, cm, key, d)
		if total:
			fig(x, cy, s, 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
		else:
			fig(x, cy, s, 15, UiKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, cw - 10.0)
		x += cw
	settle()
	return y + ROW_H

## A figure column's text for a commander's row (`d`: the row's appearance
## delay, for numbers that count up).
func _cell_text(ck: String, cm: Dictionary, key: String, d: float) -> String:
	match ck:
		"score":
			return UiKit.fmt_num(p.num(key + "s", float(BattleStats.score(cm)), d + 0.1))
		"kills":
			return UiKit.fmt_num(p.num(key + "k", float(cm.kills), d + 0.1))
		"lost":
			return UiKit.fmt_num(p.num(key + "l", float(cm.lost) + float(cm.captured), d + 0.1))
		"kd":
			return StatsPanel.kd(cm)
		"veh":
			return "%d / %d" % [int(cm.veh_kills), int(cm.veh_lost)]
		"acc":
			var ac := StatsPanel.accuracy(cm)
			return ("%d%%" % int(round(p.num(key + "a", ac * 100.0, d + 0.1)))) if ac >= 0.0 else "-"
		"ex":
			return StatsPanel.exchange(cm)
		"spent":
			return UiKit.fmt_num(p.num(key + "p", float(cm.spent), d + 0.1))
		"fielded":
			return UiKit.fmt_num(float(cm.squads) + float(cm.vehicles))
	return ""

## The picked commander: their rating taken apart, and everything they did.
func _detail(y0: float, w: float) -> float:
	var cm := _picked()
	if cm.is_empty():
		return y0
	var side: Dictionary = (p.report.sides as Array)[int(cm.team)]
	var d := maxf(0.12 + mini(_n, 10) * 0.03, _d0)
	var y := head(0, y0, "Breakdown  ·  " + String(cm.name), w, d)
	var a := p.appear(d + 0.03)
	slide(a, 0.0, UiMotion.TRAVEL_MD)
	# its region marked by corner ticks, on the sheet's own ink
	var box := Rect2(0, y, w, 214)
	UiKit.ticks(self, box.grow(-1.0), c(UiKit.RULE2), UiKit.TICK_ARM, 0.0)
	var key := "d%d" % int(cm.id)
	_rating_dial(cm, side, y, key, d)
	# what the rating is made of
	var mx := 200.0
	var mw := clampf(w * 0.32, 230.0, 330.0)
	_rating_parts(cm, side, y, key, d, mx, mw)
	# everything they did
	var gx := mx + mw + 36.0
	var gw := (w - gx - 16.0) / 3.0
	_tallies(cm, y, key, d, a, gx, gw)
	settle()
	return y + box.size.y


## The commander whose breakdown is open (empty if they're not in the report).
func _picked() -> Dictionary:
	var cm: Dictionary = {}
	for pc: Dictionary in p.report.get("players", []):
		if int(pc.id) == p.pick:
			cm = pc
	return cm


## The rating on a dial, its word, the score under it and whose they are.
func _rating_dial(cm: Dictionary, side: Dictionary, y: float, key: String, d: float) -> void:
	var rv := BattleStats.rating(cm, side)
	var shown := p.num(key + "r", rv, d + 0.15, 1.4)
	var rc := UiKit.rating_col(shown)
	var dc := Vector2(86, y + 100)
	UiFx.ring(self, dc, 54.0, 4.0, shown / 100.0, rc, ink)
	big(dc.x - 60, dc.y + 14, "%d" % int(round(shown)), 44, rc, HORIZONTAL_ALIGNMENT_CENTER, 120)
	cap(dc.x - 60, dc.y + 34, UiKit.rating_word(rv), 11, rc, HORIZONTAL_ALIGNMENT_CENTER, 120, 1)
	cap(dc.x - 60, y + 30, "Rating", 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, 120, 1)
	var sc := UiKit.fmt_num(p.num(key + "s", float(BattleStats.score(cm)), d + 0.2))
	var scw := UiFx.width(UiKit.mono(400), sc, 13)
	var sw := UiFx.width(UiKit.cond(600, 1), "SCORE", 11) + 8.0 + scw
	cap(dc.x - sw * 0.5, y + 186, "Score", 11, UiKit.FAINT)
	fig(dc.x + sw * 0.5 - scw, y + 186, sc, 13, UiKit.TEXT)
	var tag := p.who_tag(cm)
	cap(dc.x - 70, y + 203, String(Defs.TEAM_NAMES[int(cm.team)]) + (("  ·  " + tag) if tag != "" else ""), 10, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, 140, 1)


## What the rating weighs: exchange, marksmanship and share of the fight, a
## bar each with what it came from.
func _rating_parts(cm: Dictionary, side: Dictionary, y: float, key: String, d: float, mx: float, mw: float) -> void:
	cap(mx, y + 30, "What the rating weighs", 11, UiKit.DIM)
	var vk := float(cm.val_killed)
	var vl := float(cm.val_lost)
	var sh := float(cm.shots)
	var sk := float(side.get("val_killed", 0.0))
	var rp := BattleStats.rating_parts(cm, side)
	var parts := [
		["Exchange", "60%", rp[0], "%s destroyed : %s lost  (%s)" % [UiKit.fmt_num(vk), UiKit.fmt_num(vl), StatsPanel.exchange(cm)]],
		["Marksmanship", "20%", rp[1], ("%s of %s rounds hit" % [StatsPanel.fmt_acc(cm), UiKit.fmt_num(sh)]) if sh > 0.0 else "No rounds fired"],
		["Share of the fight", "20%", rp[2], ("%d%% of all their side destroyed" % int(round(vk / sk * 100.0))) if sk > 0.0 else "Nothing destroyed on this side yet"],
	]
	var py := y + 56.0
	for i in parts.size():
		var pt: Array = parts[i]
		var pd := d + 0.15 + i * 0.08
		var fk := p.num(key + "p%d" % i, float(pt[2]), pd, 0.9)
		cap(mx, py, String(pt[0]), 12, UiKit.TEXT)
		fig(mx, py, String(pt[1]), 11, UiKit.FAINT, HORIZONTAL_ALIGNMENT_RIGHT, mw)
		UiFx.bar(self, Rect2(mx, py + 8, mw, 7), fk, UiKit.rating_col(float(pt[2]) * 100.0), ink)
		fig(mx, py + 30, String(pt[3]).to_upper(), 11, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, mw)
		py += 50.0


## Everything they did, in three columns (combat, losses, logistics) when
## there's room for them.
func _tallies(cm: Dictionary, y: float, key: String, d: float, a: float, gx: float, gw: float) -> void:
	var groups := [
		["Combat", [["Killed", cm.kills], ["Wounded", cm.downs], ["Vehicles", cm.veh_kills], ["Buildings", cm.bld_kills], ["Prisoners", cm.prisoners], ["FOBs / towns", "%d / %d" % [int(cm.captures), int(cm.get("towns", 0))]]]],
		["Losses", [["Killed", cm.lost], ["Wounded", cm.wounded], ["Captured", cm.captured], ["Vehicles", cm.veh_lost], ["Buildings", cm.bld_lost], ["Saved", cm.revived]]],
		["Logistics", [["Spent", cm.spent], ["Squads", cm.squads], ["Vehicles", cm.vehicles], ["Research", cm.research], ["Built", cm.built], ["Fire missions", cm.support]]],
	]
	if gw >= 96.0:
		for gi in groups.size():
			var gxi := gx + gi * gw
			# a header: the group's name and a rule running on
			var gn := String(groups[gi][0])
			cap(gxi, y + 30, gn, 11, UiKit.DIM)
			var rx := gxi + UiFx.width(UiKit.cond(600, 1), gn.to_upper(), 11) + 8.0
			line(Vector2(rx, y + 26.5), Vector2(gxi + gw - 18.0, y + 26.5), UiKit.LINE)
			var ly := y + 58.0
			var rows: Array = groups[gi][1]
			for ri in rows.size():
				var kv: Array = rows[ri]
				var rd := d + 0.12 + gi * 0.04 + ri * 0.02
				ink = a * p.appear(rd)
				cap(gxi, ly, String(kv[0]), 11, UiKit.FAINT)
				var vs := String(kv[1]) if kv[1] is String else UiKit.fmt_num(p.num(key + "g%d%d" % [gi, ri], float(kv[1]), rd, 0.7))
				fig(gxi, ly, vs, 14, UiKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, gw - 18.0)
				ly += 24.0
			ink = a

func _gui_input(ev: InputEvent) -> void:
	super(ev)
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		for r: Array in _rows:
			if (r[0] as Rect2).has_point(ev.position) and p.pick != int(r[1]):
				p.pick = int(r[1])
				Sfx.ui("click", -10.0)
				Sfx.ui("ui_whoosh", -24.0, 1.5)
				# the breakdown comes in again for the new commander
				for k: String in p._vals.keys():
					if String(k).begins_with("d"):
						p._vals.erase(k)
				_d0 = p.page_t - 0.2
				p.moving = true
				queue_redraw()
				return
