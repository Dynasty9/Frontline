class_name HudHoldout
extends Control
## The wave defence (Holdout) on the HUD, drawn as the rest of Signal is
## (docs/UI.md): readouts on the scene, rules and corner ticks, two voices,
## counted meters, and motion that cuts, types on and flickers.
##
## Top centre, the wave plate: the wave as a figure, what's going on as a
## code (NEXT WAVE 0:55, CONTACT 28 HOS), the waves held as counted steps and,
## between waves, the break draining as a bar. Under it, between waves, the
## INTEL on the next one (its lanes lit, how many on foot and in vehicles,
## who leads it); during one, the named enemy out and his strength counted
## down. Between waves the offers (OfferCard), with a redraw where the perk
## gives one and the button that brings the next wave on now.
##
## A wave coming on is a moment: the siren winds up and a plate flickers on
## over the battlefield, its title typed on (INCOMING, WAVE 03, its lanes and
## leader), held while it's read and cut; a wave broken gets a short one.
##
## At the end of a run the command points it earned are banked here
## (HoldoutPerks), once, and the end report shows them (award).

const TITLE_S := 3.4  # how long a wave's plate holds
const HELD_S := 2.4  # and a wave-held one
const PLATE_W := 360.0

var hud: Hud
var _cards: Array[OfferCard] = []
var _shown := ""  # the offers on show, as one string (rebuilt when they change)
var _now_btn: Button
var _redraw_btn: Button
var _train_btn: Button
var _hide_btn: Button
var _open_btn: Button
var _row: Control  # the offers, in one row across the band (placed here, not by a container)
var _seen_wave := -1  # the wave last announced
var _seen_phase := ""
var _title := ""  # the plate on show: its label, its title, its codes, when it began
var _label := ""
var _sub := ""
var _sub_bad := ""
var _title_t := -99.0
var _title_big := true
var _award: Dictionary = {}
var _draft_t := -99.0  # when these offers came in (ticks, s)
var _tucked := false  # the player has put the offers away for now
var _band := Rect2()  # the draft's band, as laid out
var _picked: Dictionary = {}  # the offer just taken: {"title", "code", "glyph", "t"}


func _ready() -> void:
	_row = Control.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_train_btn = UiKit.button("Train at the Barracks", "secondary", 0, 32)
	_train_btn.tooltip_text = "Go to the Barracks beside the HQ: spend supply on squads there."
	_train_btn.pressed.connect(_to_barracks)
	add_child(_train_btn)
	_redraw_btn = UiKit.button("Redraw", "secondary", 0, 32)
	_redraw_btn.tooltip_text = "Turn these offers down and draw new ones (once a break)."
	_redraw_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "redraw": true}))
	add_child(_redraw_btn)
	_now_btn = UiKit.button("Next wave now", "secondary", 0, 32)
	_now_btn.tooltip_text = "Bring the next wave on now, without waiting out the break."
	_now_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "ready": true}))
	add_child(_now_btn)
	_hide_btn = UiKit.button("Later  ›", "quiet", 0, 26)
	_hide_btn.tooltip_text = "Put the offers away to see the field. They wait under the wave plate."
	_hide_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		_tucked = true)
	add_child(_hide_btn)
	_open_btn = UiKit.button("Offers waiting", "secondary", 0, 28)
	_open_btn.tooltip_text = "Bring the offers back."
	_open_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		_tucked = false
		_draft_t = _now_ticks() - 1.0)
	add_child(_open_btn)


func _hold() -> Dictionary:
	var info: Dictionary = hud.world.mission_info
	return info.get("hold", {}) if not info.is_empty() else {}


## The plates run on battle time, so they hold as long in a recording or a
## paused game as in play.
func _now() -> float:
	return hud.world.time


## The draft's motion runs on the interface's clock, not the battle's.
func _now_ticks() -> float:
	return OfferCard.clock


## Selects the side's Barracks and takes the camera there, with the offers put away.
func _to_barracks() -> void:
	Sfx.ui("click")
	var w := hud.world
	for st: Structure in w.structures:
		if is_instance_valid(st) and st.skind == "barracks" and st.team == w.local_team:
			if w.input != null:
				w.input.clear_selection()
				w.input.sel_structure = st.eid
			w.cam.glide_to(st.position)
			_tucked = true
			return


func _process(dt: float) -> void:
	OfferCard.clock += dt / maxf(Engine.time_scale, 0.001)
	var h := _hold()
	if not h.is_empty() and int(hud.world.mission_info.get("over", 0)) != 0:
		award()
	visible = not h.is_empty() and int(hud.world.mission_info.get("over", 0)) == 0
	if not visible:
		return
	_announce(h)
	var cards: Array = h.get("cards", [])
	var key := str(cards)
	if key != _shown:
		_shown = key
		_build(cards)
	var brk := String(h.get("phase", "")) == "break"
	# (all of it down as the break runs out: the wave is coming, the pick is
	# made for them, and the plate and the wave's title have the screen)
	var closing := brk and _left(h) <= 0.6
	var drafting := not cards.is_empty() and not _tucked and not closing
	# the band: centred on the screen, the offers in one row across it
	var n := maxi(1, cards.size())
	# clear of the squad list on the left, and as far in from the right
	var gutter := 400.0
	if hud.orbat != null and hud.orbat.visible:
		gutter = maxf(gutter, hud.orbat.get_global_rect().position.x - get_global_rect().position.x + HudOrbat.W + 60.0)
	var cw := clampf((size.x - gutter * 2.0 - 16.0 * (n - 1)) / n, 172.0, 236.0)
	var row_w := n * cw + 16.0 * (n - 1)
	for i: int in _cards.size():
		var c: OfferCard = _cards[i]
		c.custom_minimum_size = Vector2(cw, OfferCard.H)
		c.size = Vector2(cw, OfferCard.H)
		c.position = Vector2(i * (cw + 16.0), 0.0)
	var top := roundf(size.y * 0.5 - 210.0)
	_band = Rect2(0, top, size.x, 450.0)
	_row.visible = drafting
	_row.size = Vector2(row_w, OfferCard.H)
	_row.position = Vector2(roundf((size.x - row_w) * 0.5), top + 124.0)
	_hide_btn.visible = drafting
	_hide_btn.position = Vector2(_row.position.x + row_w - _hide_btn.size.x, top + 124.0 + OfferCard.H + 30.0)
	_open_btn.visible = not cards.is_empty() and _tucked and not closing
	_open_btn.text = "%d OFFERS WAITING  ›" % cards.size()
	_open_btn.position = Vector2(roundf((size.x - _open_btn.size.x) * 0.5), 140.0)
	# the buttons: under the offers in the band, or under the plate's intel
	_train_btn.visible = brk and not closing
	_redraw_btn.visible = drafting and bool(h.get("redraw", false))
	_now_btn.visible = brk and _left(h) > 5.0
	var by := (top + 124.0 + OfferCard.H + 26.0) if drafting else (178.0 if _open_btn.visible else 140.0)
	var btns: Array[Button] = [_train_btn, _redraw_btn, _now_btn]
	var bw := 0.0
	for b: Button in btns:
		if b.visible:
			bw += b.size.x + 12.0
	var bx := roundf((size.x - (bw - 12.0)) * 0.5)
	for b: Button in btns:
		if b.visible:
			b.position = Vector2(bx, by)
			bx += b.size.x + 12.0
	queue_redraw()


## A wave starting (the siren, and its plate over the screen), or broken.
func _announce(h: Dictionary) -> void:
	var wave := int(h.get("wave", 0))
	var ph := String(h.get("phase", ""))
	if _seen_wave < 0:
		# (joined mid-run: nothing to announce that's already under way)
		_seen_wave = wave
		_seen_phase = ph
		return
	if ph == "fight" and (wave != _seen_wave or _seen_phase != "fight"):
		var of := int(h.get("of", 0))
		_label = "Incoming"
		_title = "Final wave" if of > 0 and wave >= of else "Wave %02d" % wave
		_sub = _lanes_code(h.get("lanes", []) as Array)
		var boss: Variant = h.get("boss")
		_sub_bad = ("LEAD " + String((boss as Array)[0]).to_upper()) if boss is Array else ""
		_title_t = _now()
		_title_big = true
		Sfx.ui("siren", -6.0)
	elif ph == "break" and _seen_phase == "fight" and wave > 0:
		_label = "Held"
		_title = "Wave %02d" % wave
		_sub = "%d KIA · REINFORCEMENTS UP" % int(h.get("kills", 0))
		_sub_bad = ""
		_title_t = _now()
		_title_big = false
		Sfx.ui("objective_done", -8.0)
	_seen_wave = wave
	_seen_phase = ph


## Lanes as a code: W + C LANES, ALL LANES.
static func _lanes_code(lanes: Array) -> String:
	if lanes.size() >= 3:
		return "ALL LANES"
	var ls: PackedStringArray = []
	for l: Variant in lanes:
		ls.append(String(l).substr(0, 1).to_upper())
	return " + ".join(ls) + (" LANE" if ls.size() == 1 else " LANES")


func _left(h: Dictionary) -> float:
	return maxf(0.0, float(h.get("end", 0.0)) - hud.world.time)


func _build(cards: Array) -> void:
	for c: OfferCard in _cards:
		c.queue_free()
	_cards.clear()
	if cards.is_empty():
		return
	_tucked = false
	_draft_t = _now_ticks()
	var i := 0
	for cd: Array in cards:
		var b := OfferCard.new()
		# dealt one after another once the band is down
		var delay := 0.32 + i * 0.11
		b.set_offer(cd, delay)
		var id := String(cd[0])
		b.pressed.connect(func() -> void:
			b.picked = true
			_picked = {"title": b.title, "code": b.code, "glyph": b.glyph, "t": _now_ticks()}
			Sfx.ui("objective_done", -6.0)
			hud.world.send_cmd({"t": "holdout", "pick": id}))
		_row.add_child(b)
		_cards.append(b)
		if not UiMotion.reduced():
			get_tree().create_timer(delay, true, false, true).timeout.connect(func() -> void: Sfx.ui("click", -12.0, 0.7))
		i += 1
	Sfx.ui("objective")


func _draw() -> void:
	var h := _hold()
	if h.is_empty():
		return
	var cx := roundf(size.x * 0.5)
	var brk := String(h.get("phase", "")) == "break"
	var cards: Array = h.get("cards", [])
	var drafting := not cards.is_empty() and not _tucked and not (brk and _left(h) <= 0.6)
	if drafting:
		_draw_draft(h, cards)
	_draw_plate(h, cx, brk)
	var intel: Variant = h.get("intel") if brk else null
	var boss: Variant = h.get("boss") if not brk else null
	if intel is Array and not drafting and _left(h) > 0.6:
		_draw_intel(cx, 98.0, intel as Array)
	elif boss is Array:
		_draw_boss(cx, 98.0, boss as Array)
	if cards.is_empty():
		_draw_picked()
	_draw_title()


## The draft: the field darkened in a band across the middle, a rule cut
## across it from the centre out, REINFORCEMENTS and CHOOSE ONE typed on over
## the offers, the clock to the next wave large on the right, and the intel on
## that wave under it all in one line, so the choice is made knowing what's
## coming.
func _draw_draft(h: Dictionary, cards: Array) -> void:
	var age := _now_ticks() - _draft_t
	var calm := UiMotion.reduced()
	var r := _band
	# the scrim, deepest in the middle and stepped off at its edges
	var steps := [0.18, 0.34, 0.5]
	for i: int in steps.size():
		var e := 14.0 * (steps.size() - i)
		draw_rect(Rect2(r.position.x, r.position.y - e, r.size.x, e), UiKit.fa(UiKit.INK, float(steps[i]) * 0.6))
		draw_rect(Rect2(r.position.x, r.end.y, r.size.x, e), UiKit.fa(UiKit.INK, float(steps[i]) * 0.6))
	draw_rect(r, UiKit.fa(UiKit.INK, 0.62))
	# the rule cut across the offers from the centre, in four steps
	var left := _row.position.x
	var right := _row.position.x + maxf(_row.size.x, 400.0)
	var k := 1.0 if calm else clampf(floorf(age / 0.05) / 4.0, 0.0, 1.0)
	var cx := (left + right) * 0.5
	var half := ((right - left) * 0.5 + 24.0) * k
	draw_rect(Rect2(cx - half, r.position.y + 6.0, half * 2.0, 2.0), UiKit.ACCENT)
	draw_rect(Rect2(cx - half, r.end.y - 6.0, half * 2.0, 1.0), UiKit.RULE2)
	if age < 0.16 and not calm:
		return
	var y := r.position.y + 36.0
	var lw := UiKit.caps_at(self, Vector2(left, y), "REINFORCEMENTS", 12, UiKit.ACCENT, false)
	UiKit.mono_at(self, Vector2(left + lw + 12.0, y), "PICK 1 OF %d" % cards.size(), 12, UiKit.DIM, false)
	var head := "CHOOSE ONE"
	var typed := 1.0 if calm else clampf((age - 0.16) / minf(UiMotion.TYPE_MAX, head.length() * UiMotion.TYPE), 0.0, 1.0)
	UiKit.text_f(self, UiKit.cond(700, 2), Vector2(left, y + 40.0), head.substr(0, ceili(head.length() * typed)), 38, UiKit.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	# the clock to contact, large, on the right
	var t := _left(h)
	var clock := "%d:%02d" % [int(t) / 60, int(t) % 60]
	var ccol := UiKit.WARN if t < 10.0 else UiKit.TEXT
	var cw := UiKit.mono_w(clock, 34)
	var cxr := right - cw
	UiKit.text_f(self, UiKit.mono(700), Vector2(cxr, y + 40.0), clock, 34, ccol, HORIZONTAL_ALIGNMENT_LEFT, -1, false)
	var tl := "WAVE %02d IN" % (int(h.get("wave", 0)) + 1)
	UiKit.caps_at(self, Vector2(right - UiKit.caps_w(tl, 11), y), tl, 11, UiKit.FAINT, false)
	# the intel, in one line under the heading
	var it: Variant = h.get("intel")
	if it is Array:
		_intel_line(Vector2(left, y + 54.0), it as Array)


## The next wave in one line: NEXT WAVE [W][C][E]  INF 4  VEH 1  LEAD REAPER · E.
func _intel_line(p: Vector2, it: Array) -> void:
	var lanes: Array = it[0]
	var x := p.x
	x += UiKit.caps_at(self, Vector2(x, p.y + 12.0), "NEXT WAVE", 11, UiKit.INTEL, false) + 12.0
	for l: String in ["West", "Centre", "East"]:
		var on := l in lanes
		var c := Rect2(x, p.y, 20.0, 15.0)
		if on:
			draw_rect(c, UiKit.fa(UiKit.INTEL, 0.22))
		draw_rect(c, UiKit.INTEL if on else UiKit.RULE2, false, 1.0)
		var tt := l.substr(0, 1)
		UiKit.mono_at(self, Vector2(c.position.x + (20.0 - UiKit.mono_w(tt, 11)) * 0.5, p.y + 12.0), tt, 11, UiKit.INTEL if on else UiKit.FAINT, false)
		x += 24.0
	x += 10.0
	x += UiKit.mono_at(self, Vector2(x, p.y + 12.0), "INF %d   VEH %d" % [int(it[1]), int(it[2])], 12, UiKit.TEXT, false) + 16.0
	if String(it[3]) != "":
		UiKit.caps_at(self, Vector2(x, p.y + 12.0), "LEAD " + String(it[3]).to_upper() + " · " + String(it[4]).substr(0, 1).to_upper(), 12, UiKit.BAD, false)


## The offer just taken, stamped across the band for a moment: TAKEN, its name
## and what it brings, in the GOOD colour.
func _draw_picked() -> void:
	if _picked.is_empty():
		return
	var age := _now_ticks() - float(_picked.t)
	if age > 1.5:
		_picked = {}
		return
	if not UiMotion.reduced() and age > 0.05 and age < 0.1:
		return
	var nm := String(_picked.title).to_upper()
	var tw := UiKit.caps_w(nm, 34)
	var w := maxf(tw + 140.0, 440.0)
	var r := Rect2(roundf(size.x * 0.5 - w * 0.5), roundf(size.y * 0.5 - 70.0), w, 120.0)
	draw_rect(r, UiKit.panel_shade(1.0, 0.86))
	UiKit.ticks(self, r, UiKit.GOOD, 12.0, 6.0, 2.0)
	_header(r.get_center().x, r.position.y + 28.0, "Reinforcements committed", "", UiKit.GOOD, w * 0.5 - 24.0)
	UiKit.caps_at(self, Vector2(r.get_center().x - tw * 0.5, r.position.y + 72.0), nm, 34, UiKit.TEXT, false)
	var code := String(_picked.code)
	UiKit.mono_at(self, Vector2(r.get_center().x - UiKit.mono_w(code, 13) * 0.5, r.end.y - 18.0), code, 13, UiKit.GOOD, false)


## The wave plate: WAVE 03 /12 and the level, the state as a code, the waves
## held as steps, and in a break the time left as a bar.
func _draw_plate(h: Dictionary, cx: float, brk: bool) -> void:
	var wave := int(h.get("wave", 0))
	var of := int(h.get("of", 0))
	var shown := maxi(1, wave + (1 if brk else 0))
	var lvl := String((HoldoutPerks.LEVELS[clampi(int(h.get("level", 1)), 0, HoldoutPerks.LEVELS.size() - 1)] as Dictionary).name).to_upper()
	# WAVE  03 /12   VETERAN, the figure the biggest thing on the plate
	var fig := "%02d" % shown
	var tail := ("/%d" % of) if of > 0 else ""
	var lw := UiKit.caps_w("WAVE", 11)
	var fw := UiKit.mono_w(fig, 30)
	var tw := UiKit.mono_w(tail, 14)
	var vw := UiKit.caps_w(lvl, 10)
	var total := lw + 8.0 + fw + 4.0 + tw + 14.0 + vw
	var x := roundf(cx - total * 0.5)
	UiKit.caps_at(self, Vector2(x, 34.0), "WAVE", 11, UiKit.FAINT)
	x += lw + 8.0
	UiKit.mono_at(self, Vector2(x, 40.0), fig, 30, UiKit.TEXT)
	x += fw + 4.0
	UiKit.mono_at(self, Vector2(x, 40.0), tail, 14, UiKit.FAINT)
	x += tw + 14.0
	UiKit.caps_at(self, Vector2(x, 34.0), lvl, 10, UiKit.WARN if int(h.get("level", 1)) >= 3 else UiKit.DIM)
	# the state: NEXT WAVE 0:55 / CONTACT 28 HOS · 29 KIA
	var code := ""
	var val := ""
	var col := UiKit.ACCENT
	if brk:
		var left := _left(h)
		code = "GET READY" if wave == 0 else "NEXT WAVE"
		val = "%d:%02d" % [int(left) / 60, int(left) % 60]
		col = UiKit.WARN if left < 10.0 else UiKit.ACCENT
	else:
		code = "CONTACT"
		val = "%d HOS" % int(h.get("left", 0))
		col = UiKit.BAD
	val += "  ·  %d KIA" % int(h.get("kills", 0))
	var cw := UiKit.caps_w(code, 12)
	var mw := UiKit.mono_w(val, 12)
	var x2 := roundf(cx - (cw + 10.0 + mw) * 0.5)
	UiKit.caps_at(self, Vector2(x2, 60.0), code, 12, col)
	UiKit.mono_at(self, Vector2(x2 + cw + 10.0, 60.0), val, 12, UiKit.TEXT)
	# the waves held, counted; the one being fought marked
	if of > 0:
		var held := float(wave - (0 if brk else 1))
		var sw := 16.0
		var bw := of * (sw + 2.0) - 2.0
		var p := Vector2(roundf(cx - bw * 0.5), 68.0)
		UiKit.steps(self, p, held, of, UiKit.GOOD, sw, 3.0)
		var cur := shown - 1
		if cur < of:
			draw_rect(Rect2(p.x + cur * (sw + 2.0), p.y, sw, 3.0), col)
	# the break draining
	if brk:
		var frac := _left(h) / maxf(1.0, float(h.get("brk", 50.0)))
		var r := Rect2(cx - PLATE_W * 0.5, 76.0, PLATE_W, 2.0)
		draw_rect(r, UiKit.RULE2)
		draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)


## A header across the middle: a rule, the label in capitals, a count in mono, a rule.
func _header(cx: float, y: float, label: String, count: String, col: Color, half: float) -> void:
	var t := label.to_upper()
	var tw := UiKit.caps_w(t, 11)
	var cw := UiKit.mono_w(count, 11) if count != "" else 0.0
	var w := tw + (10.0 + cw if count != "" else 0.0)
	var x := roundf(cx - w * 0.5)
	UiKit.rule(self, Vector2(cx - half, y - 4.0), Vector2(x - 12.0, y - 4.0), UiKit.RULE2)
	UiKit.rule(self, Vector2(x + w + 12.0, y - 4.0), Vector2(cx + half, y - 4.0), UiKit.RULE2)
	UiKit.caps_at(self, Vector2(x, y), t, 11, col)
	if count != "":
		UiKit.mono_at(self, Vector2(x + tw + 10.0, y), count, 11, UiKit.DIM)


## The intel on the next wave: [lanes, groups on foot, vehicles, leader, his lane].
func _draw_intel(cx: float, y: float, it: Array) -> void:
	_header(cx, y, "Intel", "NEXT WAVE", UiKit.INTEL, PLATE_W * 0.5)
	var lanes: Array = it[0]
	var foot := int(it[1])
	var veh := int(it[2])
	var lead := String(it[3])
	# the three lanes, west to east, the ones it's coming down lit
	var cells := ["West", "Centre", "East"]
	var cell := 22.0
	var lane_w := cells.size() * (cell + 4.0) - 4.0
	var figs := "INF %d   VEH %d" % [foot, veh]
	var fw := UiKit.mono_w(figs, 12)
	var lead_t := ("LEAD " + lead.to_upper() + " · " + String(it[4]).substr(0, 1).to_upper()) if lead != "" else ""
	var lw := UiKit.caps_w(lead_t, 12) if lead != "" else 0.0
	var total := lane_w + 18.0 + fw + (18.0 + lw if lead != "" else 0.0)
	var x := roundf(cx - total * 0.5)
	var cy := y + 10.0
	for i: int in cells.size():
		var on := String(cells[i]) in lanes
		var r := Rect2(x + i * (cell + 4.0), cy, cell, 16.0)
		if on:
			draw_rect(r, UiKit.fa(UiKit.INTEL, 0.22))
		draw_rect(r, UiKit.INTEL if on else UiKit.RULE2, false, 1.0)
		var t := String(cells[i]).substr(0, 1)
		UiKit.mono_at(self, Vector2(r.position.x + (cell - UiKit.mono_w(t, 11)) * 0.5, cy + 12.0), t, 11, UiKit.INTEL if on else UiKit.FAINT, false)
	x += lane_w + 18.0
	UiKit.mono_at(self, Vector2(x, cy + 12.0), figs, 12, UiKit.TEXT)
	if lead != "":
		x += fw + 18.0
		UiKit.caps_at(self, Vector2(x, cy + 12.0), lead_t, 12, UiKit.BAD)


## The named enemy out now: his name, and his strength counted down.
func _draw_boss(cx: float, y: float, b: Array) -> void:
	var nm := String(b[0]).to_upper()
	var frac := clampf(float(b[1]), 0.0, 1.0)
	_header(cx, y, "Named enemy", "", UiKit.BAD, PLATE_W * 0.5)
	var pct := "%d%%" % roundi(frac * 100.0)
	var nw := UiKit.caps_w(nm, 15)
	var bar_w := 200.0
	var pw := UiKit.mono_w(pct, 12)
	var total := nw + 14.0 + bar_w + 10.0 + pw
	var x := roundf(cx - total * 0.5)
	UiKit.caps_at(self, Vector2(x, y + 24.0), nm, 15, UiKit.TEXT)
	x += nw + 14.0
	UiFx.bar(self, Rect2(x, y + 13.0, bar_w, 9.0), frac, UiKit.BAD)
	x += bar_w + 10.0
	UiKit.mono_at(self, Vector2(x, y + 23.0), pct, 12, UiKit.BAD)


## The wave's plate over the battlefield while it's new: flickered on, its
## title typed on, held while it's read, and cut.
func _draw_title() -> void:
	var age := _now() - _title_t
	var dur := TITLE_S if _title_big else HELD_S
	if age < 0.0 or age > dur:
		return
	var calm := UiMotion.reduced()
	if not calm and ((age > 0.06 and age < 0.12) or (_title_big and age > 0.18 and age < 0.24)):
		return  # (the flicker: on, off, on)
	var col := UiKit.BAD if _title_big else UiKit.GOOD
	var big := 56 if _title_big else 34
	var t := _title.to_upper()
	var typed := 1.0 if calm else clampf((age - 0.12) / minf(0.3, t.length() * 0.018), 0.0, 1.0)
	var shown := t.substr(0, ceili(t.length() * typed))
	var tw := UiKit.caps_w(t, big)
	var cy := roundf(size.y * (0.3 if _title_big else 0.27))
	var w := maxf(tw + 120.0, 420.0)
	var hgt := big + 70.0
	var r := Rect2(roundf(size.x * 0.5 - w * 0.5), cy - 30.0, w, hgt)
	draw_rect(r, UiKit.panel_shade(1.0, 0.78))
	UiKit.ticks(self, r, col, 12.0, 6.0, 2.0)
	# the label between two rules: INCOMING / HELD
	var lab := _label.to_upper()
	var lw := UiKit.caps_w(lab, 12)
	var mid := size.x * 0.5
	UiKit.rule(self, Vector2(r.position.x + 24.0, cy - 4.0), Vector2(mid - lw * 0.5 - 12.0, cy - 4.0), UiKit.fa(col, 0.7))
	UiKit.rule(self, Vector2(mid + lw * 0.5 + 12.0, cy - 4.0), Vector2(r.end.x - 24.0, cy - 4.0), UiKit.fa(col, 0.7))
	UiKit.caps_at(self, Vector2(mid - lw * 0.5, cy), lab, 12, col, false)
	UiKit.caps_at(self, Vector2(mid - tw * 0.5, cy + big * 0.95), shown, big, UiKit.TEXT, false)
	# the codes under it: its lanes, and who leads it
	var sw := UiKit.mono_w(_sub, 13)
	var bw := UiKit.caps_w(_sub_bad, 13) if _sub_bad != "" else 0.0
	var total := sw + (16.0 + bw if _sub_bad != "" else 0.0)
	var x := mid - total * 0.5
	var sy := r.end.y - 16.0
	if typed >= 1.0:
		UiKit.mono_at(self, Vector2(x, sy), _sub, 13, UiKit.DIM, false)
		if _sub_bad != "":
			UiKit.caps_at(self, Vector2(x + sw + 16.0, sy), _sub_bad, 13, UiKit.BAD, false)


## The run's command points, banked once when it ends (not for a run the
## autopilot played, nor for a spectator): {"points", "total", "held", "of",
## "bosses", "level", "best", "side", "endless"}.
func award() -> Dictionary:
	if not _award.is_empty():
		return _award
	var w := hud.world
	var h := _hold()
	if h.is_empty() or int(w.mission_info.get("over", 0)) == 0:
		return {}
	var side := int(h.get("side", 0))
	var won := int(w.mission_info.get("over", 0)) == 1
	var held := int(h.get("held", 0)) + (1 if won and int(h.get("held", 0)) < int(h.get("of", 0)) else 0)
	var level := int(h.get("level", 1))
	var endless := bool(h.get("endless", false))
	var pts := HoldoutPerks.earned(held, int(h.get("bosses", 0)), won, level)
	var played := w.local_team == side and not bool(w.settings.get("mission_autoplay", false))
	var best := false
	if played:
		best = HoldoutPerks.bank(side, pts, held, level, endless)
	_award = {"points": pts if played else 0, "total": HoldoutPerks.points(side), "held": held, "of": int(h.get("of", 0)),
		"bosses": int(h.get("bosses", 0)), "level": level, "best": best, "side": side, "endless": endless, "played": played}
	return _award
