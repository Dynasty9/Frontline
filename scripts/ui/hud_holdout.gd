class_name HudHoldout
extends Control
## The wave defence (Holdout) on the HUD, top centre: which wave, how many
## of it are still out there or how long till the next, the waves held as a
## counted bar; while a named enemy is out, its name and what's left of it;
## between waves the intel on the next one (its lanes, how many on foot and
## in vehicles, who leads it), the offers to pick from (any player on the
## side may pick; the first pick counts), a redraw with the perk for it, and
## a button to bring the next wave on now.
##
## A wave coming on is a moment: the siren winds up and its number fills the
## screen for a few seconds over the lanes it's on (and the name of whoever
## leads it); a wave broken gets a smaller card of its own.
##
## At the end of a run, the command points it earned are banked here
## (HoldoutPerks), once, and the end report shows them (award).

const CARD := Vector2(236, 112)
const KIND_TEXT := {"unit": "Men", "kit": "Kit", "fires": "Fire support", "supply": "Supply"}
const TITLE_S := 4.2  # how long a wave's title card shows

var hud: Hud
var _cards: Array[Button] = []
var _shown := ""  # the offers on show, as one string (rebuilt when they change)
var _now_btn: Button
var _redraw_btn: Button
var _row: GridContainer  # the offers: three in a row, four as two pairs (clear of the panels at the sides)
var _seen_wave := -1  # the wave last announced
var _seen_phase := ""
var _title := ""  # the card on show: its big line, its small line, when it began
var _sub := ""
var _title_t := -99.0
var _title_big := true
var _award: Dictionary = {}


func _ready() -> void:
	_row = GridContainer.new()
	_row.add_theme_constant_override("h_separation", 14)
	_row.add_theme_constant_override("v_separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_now_btn = UiKit.button("Next wave now", "secondary", 0, 28)
	_now_btn.tooltip_text = "Bring the next wave on now, without waiting out the break."
	_now_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "ready": true}))
	add_child(_now_btn)
	_redraw_btn = UiKit.button("Redraw offers", "secondary", 0, 28)
	_redraw_btn.tooltip_text = "Turn these offers down and draw new ones (once a break)."
	_redraw_btn.pressed.connect(func() -> void:
		Sfx.ui("click")
		hud.world.send_cmd({"t": "holdout", "redraw": true}))
	add_child(_redraw_btn)


func _hold() -> Dictionary:
	var info: Dictionary = hud.world.mission_info
	return info.get("hold", {}) if not info.is_empty() else {}


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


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
	# the buttons under the offers (or where they were), clear of the
	# objective cards that drop in under the strip
	_row.visible = not cards.is_empty()
	_row.columns = 2 if cards.size() == 4 else maxi(1, cards.size())
	_row.size = Vector2.ZERO
	_row.position = Vector2((size.x - _row.size.x) * 0.5, 232.0)
	_now_btn.visible = brk and _left(h) > 5.0
	_redraw_btn.visible = _row.visible and bool(h.get("redraw", false))
	var by := (_row.position.y + _row.size.y + 14.0) if _row.visible else 232.0
	var bw := (_now_btn.size.x if _now_btn.visible else 0.0) + (_redraw_btn.size.x if _redraw_btn.visible else 0.0)
	var gap := 10.0 if _now_btn.visible and _redraw_btn.visible else 0.0
	var bx := (size.x - bw - gap) * 0.5
	_redraw_btn.position = Vector2(bx, by)
	_now_btn.position = Vector2(bx + (_redraw_btn.size.x + gap if _redraw_btn.visible else 0.0), by)
	queue_redraw()


## A wave starting (the siren, and its title over the screen), or broken.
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
		_title = ("Final wave" if of > 0 and wave >= of else "Wave %d" % wave)
		var lanes: Array = h.get("lanes", [])
		var where := (" + ".join(lanes) + " lane" + ("s" if lanes.size() > 1 else "")) if lanes.size() < 3 else "All three lanes"
		var boss: Variant = h.get("boss")
		_sub = ("Led by %s  ·  %s" % [String((boss as Array)[0]), where]) if boss is Array else where
		_title_t = _now()
		_title_big = true
		Sfx.ui("siren", -6.0)
	elif ph == "break" and _seen_phase == "fight" and wave > 0:
		_title = "Wave %d held" % wave
		_sub = "Reinforcements are coming up"
		_title_t = _now()
		_title_big = false
		Sfx.ui("objective_done", -8.0)
	_seen_wave = wave
	_seen_phase = ph


func _left(h: Dictionary) -> float:
	return maxf(0.0, float(h.get("end", 0.0)) - hud.world.time)


func _build(cards: Array) -> void:
	for c: Button in _cards:
		c.queue_free()
	_cards.clear()
	var n := 0
	for cd: Array in cards:
		var b := Button.new()
		b.custom_minimum_size = CARD
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL, 0, UiKit.LINE, 1, 12.0))
		var hot := UiKit.box(UiKit.PANEL, 0, UiKit.ACCENT, 1, 12.0)
		for st: String in ["hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, hot)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_theme_constant_override("separation", 4)
		v.position = Vector2(14, 10)
		v.size = CARD - Vector2(28, 20)
		var kind := UiKit.caps(String(KIND_TEXT.get(String(cd[1]), cd[1])), 11, UiKit.ACCENT)
		var title := UiKit.caps(String(cd[2]), 16, UiKit.TEXT, 700)
		var body := UiKit.label(String(cd[3]), 12, UiKit.DIM)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(CARD.x - 28, 0)
		for l: Control in [kind, title, body]:
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		b.add_child(v)
		var id := String(cd[0])
		b.pressed.connect(func() -> void:
			Sfx.ui("click")
			hud.world.send_cmd({"t": "holdout", "pick": id}))
		_row.add_child(b)
		_cards.append(b)
		# dealt one after another, rising into place
		UiMotion.arrive(b, Vector2(0, 1), 0.06 * n)
		n += 1
	if not cards.is_empty():
		Sfx.ui("objective")


## The wave, top centre: capitals over a mono line and the bar, on a soft
## shade so it reads over any ground; under it what's next or who leads.
func _draw() -> void:
	var h := _hold()
	if h.is_empty():
		return
	var cx := size.x * 0.5
	var wave := int(h.get("wave", 0))
	var of := int(h.get("of", 0))
	var brk := String(h.get("phase", "")) == "break"
	var intel: Variant = h.get("intel") if brk else null
	var boss: Variant = h.get("boss") if not brk else null
	# the shade: darkest under the text, gone at its edges
	var bottom := 112.0 if intel is Array else (96.0 if boss is Array else 72.0)
	_shade(Rect2(cx - 230.0, 10.0, 460.0, bottom - 10.0))
	var title := "Wave %d" % maxi(1, wave + (1 if brk else 0))
	if of > 0:
		title += " / %d" % of
	UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(title, 20) * 0.5, 34), title, 20, UiKit.TEXT)
	var lvl := String((HoldoutPerks.LEVELS[clampi(int(h.get("level", 1)), 0, HoldoutPerks.LEVELS.size() - 1)] as Dictionary).name)
	UiKit.caps_at(self, Vector2(cx + UiKit.caps_w(title, 20) * 0.5 + 10.0, 31), lvl, 10, UiKit.FAINT)
	var line := ""
	var col := UiKit.ACCENT
	if brk:
		var left := _left(h)
		line = ("GET READY  %d:%02d" if wave == 0 else "NEXT WAVE  %d:%02d") % [int(left) / 60, int(left) % 60]
		col = UiKit.WARN if left < 10.0 else UiKit.ACCENT
	else:
		var n := int(h.get("left", 0))
		line = "%d HOSTILE%s" % [n, "" if n == 1 else "S"]
	line += "  ·  %d DOWN" % int(h.get("kills", 0))
	UiKit.mono_at(self, Vector2(cx - UiKit.mono_w(line, 12) * 0.5, 53), line, 12, col)
	if of > 0:
		var held := wave - (0 if brk else 1)
		var bw := of * 9.0 - 2.0
		UiKit.steps(self, Vector2(cx - bw * 0.5, 60), float(held), of, UiKit.GOOD, 7.0, 5.0)
	if intel is Array:
		_draw_intel(cx, intel as Array)
	if boss is Array:
		_draw_boss(cx, boss as Array)
	if not (h.get("cards", []) as Array).is_empty():
		var cap := "Reinforcements: pick one"
		UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(cap, 12) * 0.5, 222), cap, 12, UiKit.ACCENT)
	_draw_title()


## The intel on the next wave: [lanes, groups on foot, vehicles, leader, his lane].
func _draw_intel(cx: float, it: Array) -> void:
	var lanes: Array = it[0]
	var foot := int(it[1])
	var veh := int(it[2])
	var lead := String(it[3])
	UiKit.rule(self, Vector2(cx - 150.0, 72.0), Vector2(cx + 150.0, 72.0), UiKit.fa(UiKit.LINE, 0.6))
	var a := "NEXT  ·  " + " + ".join(lanes.map(func(l: String) -> String: return l.to_upper())) + ("  LANE" if lanes.size() == 1 else "  LANES")
	UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(a, 11) * 0.5, 88.0), a, 11, UiKit.INTEL)
	var b := "%d GROUP%s ON FOOT  ·  %d VEHICLE%s" % [foot, "" if foot == 1 else "S", veh, "" if veh == 1 else "S"]
	if lead != "":
		b += "  ·  LED BY %s (%s)" % [lead.to_upper(), String(it[4]).to_upper()]
	UiKit.mono_at(self, Vector2(cx - UiKit.mono_w(b, 11) * 0.5, 102.0), b, 11, UiKit.WARN if lead != "" else UiKit.DIM)


## The named enemy out now: its name over what's left of it.
func _draw_boss(cx: float, b: Array) -> void:
	var nm := String(b[0]).to_upper()
	var frac := clampf(float(b[1]), 0.0, 1.0)
	var w := 260.0
	UiKit.caps_at(self, Vector2(cx - UiKit.caps_w(nm, 12) * 0.5, 80.0), nm, 12, UiKit.BAD)
	var r := Rect2(cx - w * 0.5, 86.0, w, 5.0)
	draw_rect(r, Color(0, 0, 0, 0.5))
	draw_rect(Rect2(r.position, Vector2(w * frac, r.size.y)), UiKit.BAD)
	UiKit.ticks(self, r.grow(2.0), UiKit.fa(UiKit.BAD, 0.6), 4.0, 0.0)


## A soft dark band behind the strip.
func _shade(r: Rect2) -> void:
	var steps := 8
	for i: int in steps:
		var k := float(i) / steps
		var g := r.grow_individual(-r.size.x * 0.5 * k, 0.0, -r.size.x * 0.5 * k, 0.0)
		draw_rect(g, Color(0, 0, 0, 0.055))


## The wave's title, over the middle of the screen while it's new: in,
## held, and out again.
func _draw_title() -> void:
	var age := _now() - _title_t
	var dur := TITLE_S if _title_big else 2.6
	if age < 0.0 or age > dur:
		return
	var a := clampf(age / 0.35, 0.0, 1.0) * clampf((dur - age) / 0.8, 0.0, 1.0)
	var cy := size.y * (0.34 if _title_big else 0.3)
	var big := 54 if _title_big else 30
	var t := _title.to_upper()
	# a little drift as it shows, the way a title settles
	var drift := (1.0 - clampf(age / 0.6, 0.0, 1.0)) * 10.0
	var tw := UiKit.caps_w(t, big)
	var band := Rect2(0, cy - big * 1.1, size.x, big * 1.9 + 26.0)
	draw_rect(band, Color(0, 0, 0, 0.32 * a))
	UiKit.rule(self, Vector2(size.x * 0.5 - tw * 0.7, band.position.y), Vector2(size.x * 0.5 + tw * 0.7, band.position.y), UiKit.fa(UiKit.ACCENT, 0.6 * a))
	UiKit.rule(self, Vector2(size.x * 0.5 - tw * 0.7, band.end.y), Vector2(size.x * 0.5 + tw * 0.7, band.end.y), UiKit.fa(UiKit.ACCENT, 0.6 * a))
	var col := UiKit.fa(UiKit.TEXT if _title_big else UiKit.GOOD, a)
	UiKit.caps_at(self, Vector2(size.x * 0.5 - tw * 0.5, cy + drift), t, big, col)
	var s := _sub.to_upper()
	UiKit.caps_at(self, Vector2(size.x * 0.5 - UiKit.caps_w(s, 14) * 0.5, cy + big * 0.55 + 14.0 + drift), s, 14, UiKit.fa(UiKit.ACCENT, a))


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
