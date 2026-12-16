class_name StatsSummary
extends StatsPage
## The stats panel's Summary tab: the sides head to head, honours and the
## soldiers who stood out.

## [field, label, which way is better (1 more, -1 fewer, 0 neither), tooltip]
const ROWS := [
	["kills", "Enemy killed", 1, "Enemy soldiers killed."],
	["downs", "Enemy wounded", 1, "Times an enemy soldier was put down wounded (some were saved, some bled out)."],
	["lost", "Men lost", -1, "Own soldiers killed."],
	["captured", "Men captured", -1, "Own soldiers taken prisoner."],
	["veh_kills", "Vehicles destroyed", 1, "Enemy vehicles knocked out."],
	["veh_lost", "Vehicles lost", -1, "Own vehicles knocked out."],
	["bld_kills", "Buildings destroyed", 1, "Enemy buildings and defences knocked down (wrecked FOBs too)."],
	["val_killed", "Value destroyed", 1, "What everything destroyed or captured cost the enemy, in supply."],
	["acc", "Accuracy", 1, "Rounds that hit what they were aimed at."],
	["prisoners", "Prisoners taken", 1, "Enemy soldiers who surrendered and were taken."],
	["captures", "FOBs captured", 1, "Enemy FOBs taken over."],
	["towns", "Towns taken", 1, "Towns and villages taken (each one's supply dump and trucks come with it)."],
	["revived", "Wounded saved", 1, "Times a medic or a medevac brought a wounded man back."],
	["delivered", "Supply delivered", 1, "Supply the trucks and helicopters brought to the FOBs."],
	["spent", "Supply spent", 0, "Supply spent on troops, vehicles, buildings, research and fire support."],
	["fielded", "Units fielded", 0, "Squads and vehicles trained or built."],
	["built", "Structures built", 0, "Buildings and defences completed."],
	["support", "Fire missions", 0, "Air and artillery support called in."],
]
const ROW_H := 38.0
const STEP := 8.0  # the split bar: a step and the gap after it
const KINDS := {"Most valuable": "star", "Most effective": "chevrons", "Marksman": "reticle", "Tank hunter": "tank",
	"Ground taken": "flag", "Lifesaver": "cross", "Engineer": "spade", "Captor": "lock"}

func _draw() -> void:
	if not begin():
		return
	var w := size.x
	var two := w >= 780.0
	var lw := floorf(w * 0.54) if two else w
	var y1 := _h2h(0.0, lw)
	var y2 := 0.0
	# (kept off the edges by the honours' corner ticks)
	if two:
		y2 = _right(lw + 36.0, 4.0, w - lw - 40.0)
	else:
		y2 = _right(4.0, y1 + 22.0, w - 8.0)
	settle()
	fit(maxf(y1, y2) + 10.0)

func _val(sd: Dictionary, key: String) -> float:
	match key:
		"acc":
			var a := StatsPanel.accuracy(sd)
			return a * 100.0 if a >= 0.0 else 0.0
		"fielded":
			return float(sd.get("squads", 0.0)) + float(sd.get("vehicles", 0.0))
	return float(sd.get(key, 0.0))

func _fmt(sd: Dictionary, key: String, v: float) -> String:
	if key == "acc":
		return ("%d%%" % int(round(v))) if StatsPanel.accuracy(sd) >= 0.0 else "-"
	return UiKit.fmt_num(v)

func _h2h(x0: float, w: float) -> float:
	var order := p.sides_in_order()
	var a: int = order[0]
	var b: int = order[1]
	var sds: Array = p.report.sides
	var sa: Dictionary = sds[a]
	var sb: Dictionary = sds[b]
	_h2h_heads(x0, w, a, b)
	var y := 36.0
	var ca := StatsPanel.side_col(a)
	var cb := StatsPanel.side_col(b)
	# the split bar's steps: as many as fit, 6 px with a 2 px gap
	var n := maxi(10, int((w + 2.0) / STEP))
	var bx := x0 + floorf((w - (n * STEP - 2.0)) * 0.5)
	for i in ROWS.size():
		_h2h_row(i, sa, sb, x0, y, w, n, bx, ca, cb)
		y += ROW_H
	return y


## Each side's name and how it ended for them, coming in from either side.
func _h2h_heads(x0: float, w: float, a: int, b: int) -> void:
	var ha := p.appear(0.0)
	slide(ha, -8.0)
	side_label(x0, 0.0, a, result_tag(a))
	slide(ha, 8.0)
	side_label(x0, 0.0, b, result_tag(b), true, w)
	settle()


## One figure, side against side: both numbers, its label, and the split bar.
func _h2h_row(i: int, sa: Dictionary, sb: Dictionary, x0: float, y: float, w: float, n: int, bx: float, ca: Color, cb: Color) -> void:
	var kb := not sb.is_empty()
	var row: Array = ROWS[i]
	var key: String = row[0]
	var d := 0.05 + mini(i, 12) * 0.02
	var ra := p.appear(d)
	slide(ra, 0.0, UiMotion.TRAVEL_SM)
	var tva := _val(sa, key)
	var tvb := _val(sb, key) if kb else 0.0
	var va := p.num("a:" + key, tva, d, 0.9)
	var vb := p.num("b:" + key, tvb, d, 0.9) if kb else 0.0
	var better: int = row[2]
	var col_a := UiKit.TEXT
	var col_b := UiKit.TEXT if kb else UiKit.FAINT
	var a_wins := false
	var b_wins := false
	if kb and better != 0 and tva != tvb:
		a_wins = (tva > tvb) == (better > 0)
		b_wins = not a_wins
		col_a = UiKit.TEXT if a_wins else UiKit.DIM
		col_b = UiKit.DIM if a_wins else UiKit.TEXT
	var r := Rect2(x0, y, w, ROW_H - 4.0)
	if hot(r):
		rect(r.grow_individual(6, 0, 6, 0), UiKit.fa(UiKit.TEXT, 0.05))
	big(x0, y + 18, _fmt(sa, key, va), 19, col_a)
	cap(x0, y + 15, String(row[1]), 11, UiKit.FAINT, HORIZONTAL_ALIGNMENT_CENTER, w, 1)
	big(x0, y + 18, _fmt(sb, key, vb) if kb else "-", 19, col_b, HORIZONTAL_ALIGNMENT_RIGHT, w)
	_split_bar(y + 25.0, n, bx, d, tva, tvb, kb, ca, cb, a_wins, b_wins)
	tip(Rect2(x0, y, w, ROW_H - 4.0), String(row[3]))
	settle()


## The split, in counted steps: each side's share lights outward from where
## they meet, the side that did better at full strength; where nothing's lit
## (yet, or at all) the row's rule runs on.
func _split_bar(by: float, n: int, bx: float, d: float, tva: float, tvb: float, kb: bool, ca: Color, cb: Color, a_wins: bool, b_wins: bool) -> void:
	var na := 0
	var lo := 0  # the steps lit, [lo, hi)
	var hi := 0
	if kb and tva + tvb > 0.0:
		na = roundi(n * tva / (tva + tvb))
		var lit := ceili(p.appear(d + 0.06, 0.5) * n)
		lo = maxi(0, na - lit)
		hi = mini(n, na + lit)
	elif tva > 0.0:
		na = int(n * 0.5)  # (the enemy's figure classified: ours, on its own)
		lo = maxi(0, na - ceili(p.appear(d + 0.06, 0.5) * n))
		hi = na
	for k in range(lo, hi):
		var sc: Color
		if not kb:
			sc = UiFx.fade(ca, 0.5)
		elif k < na:
			sc = UiFx.fade(ca, 0.55 if b_wins else 0.95)
		else:
			sc = UiFx.fade(cb, 0.55 if a_wins else 0.95)
		rect(Rect2(bx + k * STEP, by, STEP - 2.0, 5.0), sc)
	if lo > 0:
		line(Vector2(bx, by + 2.5), Vector2(bx + lo * STEP - 2.0, by + 2.5), UiKit.LINE)
	if hi < n:
		line(Vector2(bx + hi * STEP, by + 2.5), Vector2(bx + n * STEP - 2.0, by + 2.5), UiKit.LINE)

func _right(x0: float, y0: float, w: float) -> float:
	var hs := _honours()
	var y := head(x0, y0, "Honours", w, 0.1, ("%d" % hs.size()) if not hs.is_empty() else "")
	if hs.is_empty():
		ink = p.appear(0.15)
		txt(x0, y + 14, "Nobody has distinguished themselves yet.", 13, UiKit.FAINT)
		settle()
		y += 28.0
	var cw := floorf((w - 10.0) * 0.5)
	for i in hs.size():
		var mvp := i == 0
		var r: Rect2
		if mvp:
			r = Rect2(x0, y, w, 86.0)
		else:
			var j := i - 1
			r = Rect2(x0 + (j % 2) * (cw + 10.0), y + 96.0 + (j / 2) * 72.0, cw, 64.0)
		_honour_card(i, hs[i], r)
	if not hs.is_empty():
		y += 96.0 + ceilf((hs.size() - 1) / 2.0) * 72.0 + 6.0
	return _distinguished(x0, y, w)


## One honour's card, the highest the full width. One at a time: each lands a
## few pixels from its place, with its sound.
func _honour_card(i: int, h: Array, r: Rect2) -> void:
	var who: Dictionary = h[1]
	var mvp := i == 0
	var d := 0.2 + i * 0.12
	var a := p.appear(d)
	if a <= 0.0:
		return
	if a > 0.02:
		p.cue("medal%d" % i, "ui_medal", -15.0 if mvp else -19.0, 1.0 + i * 0.05)
	slide(a, 0.0, UiMotion.TRAVEL_SM)
	var tc := StatsPanel.side_col(int(who.team))
	# a card on the sheet; the highest honour's ticks in the accent
	UiFx.card(self, r, ink, 1.0 if mvp else 0.0)
	if hot(r):
		rect(r, UiKit.fa(UiKit.TEXT, 0.05))
	var ic := r.position + Vector2(38.0 if mvp else 30.0, r.size.y * 0.5)
	UiFx.insignia(self, String(KINDS.get(String(h[0]), "star")), ic, 26.0 if mvp else 19.0, UiKit.ACCENT if mvp else tc, ink)
	var tx := r.position.x + (78.0 if mvp else 60.0)
	var tw2 := r.size.x - (tx - r.position.x) - 10.0
	cap(tx, r.position.y + (24.0 if mvp else 20.0), String(h[0]), 11, UiKit.ACCENT if mvp else UiKit.FAINT, HORIZONTAL_ALIGNMENT_LEFT, tw2, 1)
	cap(tx, r.position.y + (50.0 if mvp else 39.0), String(who.name), 20 if mvp else 15, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, tw2, 1)
	fig(tx, r.position.y + (70.0 if mvp else 56.0), String(h[2]).to_upper(), 12, UiKit.DIM, HORIZONTAL_ALIGNMENT_LEFT, tw2)
	settle()
	tip(r, String(h[3]))


## The soldiers who stood out, best first: a row each (eight at most).
func _distinguished(x0: float, y0: float, w: float) -> float:
	var he: Array = (p.report.get("heroes", []) as Array).duplicate()
	he.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.kills) + int(a.veh) * 3 > int(b.kills) + int(b.veh) * 3)
	var y := head(x0, y0, "Distinguished soldiers", w, 0.3, ("%d" % mini(he.size(), 8)) if not he.is_empty() else "")
	if he.is_empty():
		ink = p.appear(0.35)
		txt(x0, y + 14, "No kills recorded yet.", 13, UiKit.FAINT)
		settle()
		return y + 28.0
	for i in mini(he.size(), 8):
		_hero_row(i, he[i], x0, y, w)
		y += 38.0
	return y


## A soldier's row: his place, his side's square, his name, role and unit,
## his kills and whether he lived.
func _hero_row(i: int, h2: Dictionary, x0: float, y: float, w: float) -> void:
	var ra := p.appear(0.35 + i * 0.02)
	slide(ra, UiMotion.TRAVEL_MD)
	var rr := Rect2(x0, y, w, 36.0)
	if hot(rr):
		rect(rr, UiKit.fa(UiKit.TEXT, 0.05))
	rule_under(x0, y + 36.0, w)
	fig(x0 + 4, y + 23, "%d" % (i + 1), 13, UiKit.FAINT, HORIZONTAL_ALIGNMENT_RIGHT, 16)
	mark(x0 + 30, y + 8, int(h2.team))
	cap(x0 + 46, y + 16, String(h2.name), 14, UiKit.TEXT)
	var unit := String(p.unit_names.get(String(h2.unit), ""))
	cap(x0 + 46, y + 31, String(h2.role) + ("  ·  " + unit if unit != "" else ""), 10, UiKit.FAINT)
	var kills := StatsPanel.plural(float(h2.kills), "kill")
	if int(h2.veh) > 0:
		kills += ", " + StatsPanel.plural(float(h2.veh), "vehicle")
	fig(x0, y + 16, kills.to_upper(), 12, UiKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT, w - 8.0)
	if bool(h2.alive):
		fig(x0, y + 31, "ALIVE", 10, UiKit.GOOD, HORIZONTAL_ALIGNMENT_RIGHT, w - 8.0)
	else:
		fig(x0, y + 31, "KIA", 10, UiKit.BAD, HORIZONTAL_ALIGNMENT_RIGHT, w - 8.0)
	settle()

## [title, commander, figure, what it is for]
func _honours() -> Array:
	var pl: Array = p.report.get("players", [])
	var out := []
	var b := _best(pl, func(c2: Dictionary) -> float: return float(BattleStats.score(c2)), 1.0)
	if not b.is_empty():
		out.append(["Most valuable", b, "%s points" % UiKit.fmt_num(BattleStats.score(b)), "The highest score: value destroyed, plus 100 a FOB taken, 50 a town, 15 a prisoner, 5 a man saved, 2 a structure built."])
	if pl.size() >= 2:
		var sds: Array = p.report.sides
		var e := _best(pl, func(c2: Dictionary) -> float: return BattleStats.rating(c2, sds[int(c2.team)]) if float(c2.val_killed) + float(c2.val_lost) >= 60.0 else -1.0, 0.0)
		if not e.is_empty():
			var rv := BattleStats.rating(e, sds[int(e.team)])
			out.append(["Most effective", e, "%s  ·  %d" % [UiKit.rating_word(rv), int(round(rv))], "The best rating: what they destroyed against what they lost, their marksmanship and their share of the fight."])
	var m := _best(pl, func(c2: Dictionary) -> float: return StatsPanel.accuracy(c2) if float(c2.shots) >= 100.0 else -1.0, 0.0)
	if not m.is_empty():
		out.append(["Marksman", m, "%s of %s rounds hit" % [StatsPanel.fmt_acc(m), UiKit.fmt_num(float(m.shots))], "The best accuracy (at least 100 rounds fired)."])
	var t := _best(pl, func(c2: Dictionary) -> float: return float(c2.veh_kills), 1.0)
	if not t.is_empty():
		out.append(["Tank hunter", t, StatsPanel.plural(float(t.veh_kills), "vehicle") + " destroyed", "The most enemy vehicles knocked out."])
	var g := _best(pl, func(c2: Dictionary) -> float: return float(c2.captures) + float(c2.get("towns", 0)), 1.0)
	if not g.is_empty():
		var gt := []
		if float(g.captures) > 0.0:
			gt.append(StatsPanel.plural(float(g.captures), "FOB"))
		if float(g.get("towns", 0)) > 0.0:
			gt.append(StatsPanel.plural(float(g.towns), "town"))
		out.append(["Ground taken", g, " and ".join(gt) + " taken", "The most FOBs and towns taken."])
	var l := _best(pl, func(c2: Dictionary) -> float: return float(c2.revived), 1.0)
	if not l.is_empty():
		out.append(["Lifesaver", l, StatsPanel.plural(float(l.revived), "wounded man", "wounded men") + " saved", "The most wounded brought back by medics and medevacs."])
	var en := _best(pl, func(c2: Dictionary) -> float: return float(c2.built), 3.0)
	if not en.is_empty():
		out.append(["Engineer", en, StatsPanel.plural(float(en.built), "structure") + " built", "The most buildings and defences completed."])
	var pr := _best(pl, func(c2: Dictionary) -> float: return float(c2.prisoners), 1.0)
	if not pr.is_empty():
		out.append(["Captor", pr, StatsPanel.plural(float(pr.prisoners), "prisoner") + " taken", "The most enemy soldiers taken prisoner."])
	return out.slice(0, 7)

func _best(pl: Array, f: Callable, least: float) -> Dictionary:
	var best: Dictionary = {}
	var bv := least - 0.0001
	for c2: Dictionary in pl:
		var v: float = f.call(c2)
		if v > bv:
			bv = v
			best = c2
	return best
