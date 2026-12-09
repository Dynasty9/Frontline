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
var _row: GridContainer  # the offers: three in a row, four as two pairs (clear of the panels at the sides)
var _seen_wave := -1  # the wave last announced
var _seen_phase := ""
var _title := ""  # the plate on show: its label, its title, its codes, when it began
var _label := ""
var _sub := ""
var _sub_bad := ""
var _title_t := -99.0
var _title_big := true
var _award: Dictionary = {}


func _ready() -> void:
	_row = GridContainer.new()
	_row.add_theme_constant_override("h_separation", 14)
	_row.add_theme_constant_override("v_separation", 14)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_now_btn = UiKit.button("Next wave now", "secondary", 0, 30)
	_now_btn.tooltip_text = "Bring the next wave on now, without waiting out the break."
	_now_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "ready": true}))
	add_child(_now_btn)
	_redraw_btn = UiKit.button("Redraw offers", "secondary", 0, 30)
	_redraw_btn.tooltip_text = "Turn these offers down and draw new ones (once a break)."
	_redraw_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "redraw": true}))
	add_child(_redraw_btn)


func _hold() -> Dictionary:
	var info: Dictionary = hud.world.mission_info
	return info.get("hold", {}) if not info.is_empty() else {}


## The plates run on battle time, so they hold as long in a recording or a
## paused game as in play.
func _now() -> float:
	return hud.world.time


func _process(_dt: float) -> void:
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
	# the offers under the plate and its intel; the buttons under them (or
	# where they were), clear of the objective cards that drop in under the strip
	_row.visible = not cards.is_empty()
	_row.columns = 2 if cards.size() == 4 else maxi(1, cards.size())
	_row.size = Vector2.ZERO
	_row.position = Vector2(roundf((size.x - _row.size.x) * 0.5), 246.0)
	_now_btn.visible = brk and _left(h) > 5.0
	_redraw_btn.visible = _row.visible and bool(h.get("redraw", false))
	var by := (_row.position.y + _row.size.y + 22.0) if _row.visible else 246.0
	var bw := (_now_btn.size.x if _now_btn.visible else 0.0) + (_redraw_btn.size.x if _redraw_btn.visible else 0.0)
	var gap := 12.0 if _now_btn.visible and _redraw_btn.visible else 0.0
	var bx := roundf((size.x - bw - gap) * 0.5)
	_redraw_btn.position = Vector2(bx, by)
	_now_btn.position = Vector2(bx + (_redraw_btn.size.x + gap if _redraw_btn.visible else 0.0), by)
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
	for cd: Array in cards:
		var b := OfferCard.new()
		b.set_offer(cd)
		var id := String(cd[0])
		b.pressed.connect(func() -> void:
			Sfx.ui("click")
			hud.world.send_cmd({"t": "holdout", "pick": id}))
		_row.add_child(b)
		_cards.append(b)
	UiMotion.stagger(_cards, Vector2(0, 1))
	if not cards.is_empty():
		Sfx.ui("objective")


func _draw() -> void:
	var h := _hold()
	if h.is_empty():
		return
	var cx := roundf(size.x * 0.5)
	var brk := String(h.get("phase", "")) == "break"
	_draw_plate(h, cx, brk)
	var intel: Variant = h.get("intel") if brk else null
	var boss: Variant = h.get("boss") if not brk else null
	if intel is Array:
		_draw_intel(cx, 98.0, intel as Array)
	elif boss is Array:
		_draw_boss(cx, 98.0, boss as Array)
	var cards: Array = h.get("cards", [])
	if not cards.is_empty():
		_header(cx, 226.0, "Reinforcements", "PICK 1 OF %d" % cards.size(), UiKit.ACCENT, 260.0)
	_draw_title()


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
