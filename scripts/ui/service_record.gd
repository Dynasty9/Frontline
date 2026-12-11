class_name ServiceRecord
extends PanelContainer
## The service record, opened from the menu's account: every battle fought
## signed in, the career's totals over the top, the battles newest first; open
## one for its after-action report. It sits on the right of the menu, where the
## menu's other side panels do (Menu._attach_side_panel places it).

var title_label: Label
var career: GridContainer  # the career at a glance
var list: VBoxContainer
var msg: Label
var more: Button
var report: Control  # one battle's after-action report (StatsPanel), opened from the record
var _before := ""  # the oldest battle shown (the next page starts after it)
var _n := 0  # the latest load (an answer to an older one is dropped)


func _init() -> void:
	add_theme_stylebox_override("panel", UiKit.frame_hot(26.0, 0.9))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	add_child(v)
	v.add_child(UiKit.caps("Service record", 12, UiKit.ACCENT))
	v.add_child(UiKit.spacer(6))
	title_label = UiKit.caps("", 22, UiKit.TEXT, 600, 2)
	v.add_child(title_label)
	v.add_child(UiKit.spacer(16))
	# the career: a label over its figure, no boxes
	career = GridContainer.new()
	career.columns = 3
	career.add_theme_constant_override("h_separation", 24)
	career.add_theme_constant_override("v_separation", 14)
	v.add_child(career)
	v.add_child(UiKit.spacer(22))
	v.add_child(UiKit.header("Battles"))
	v.add_child(UiKit.spacer(4))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var lv := VBoxContainer.new()
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_theme_constant_override("separation", 6)
	sc.add_child(lv)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	lv.add_child(list)
	more = UiKit.button("Older battles", "quiet")
	more.pressed.connect(func() -> void: Sfx.ui("click"); load_battles(false))
	more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lv.add_child(more)
	msg = UiKit.label("", 13, UiKit.DIM)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(msg)
	v.add_child(UiKit.spacer(10))
	var close := UiKit.button("Close", "quiet")
	close.pressed.connect(func() -> void: visible = false)
	v.add_child(UiKit.actions(close, []))


## Fill it for whoever is signed in: the callsign, the career, the latest battles.
func open() -> void:
	title_label.text = Online.callsign.to_upper()
	_fill_tiles({})
	load_battles(true)
	var n := _n
	var r: Dictionary = await Online.career()
	if n != _n or not visible:
		return
	if r.ok:
		_fill_tiles(r.data.get("career", {}))


## The career at a glance: battles, won, kills, K/D, average rating, time.
func _fill_tiles(c: Dictionary) -> void:
	for ch in career.get_children():
		ch.queue_free()
	var n := int(c.get("battles", 0))
	var won := int(c.get("victories", 0))
	var lost := float(c.get("lost", 0))
	var kills := float(c.get("kills", 0))
	var rv := float(c.get("rating", 0))
	# [label, value (-1: none yet), how to write it, a word under it]
	var tiles := [
		["BATTLES", float(n), func(v: float) -> String: return "%d" % int(round(v)), ""],
		["WON", float(won), func(v: float) -> String: return "%d \u00b7 %d%%" % [int(round(v)), int(round(100.0 * v / maxf(1.0, n)))], ""],
		["KILLS", kills, func(v: float) -> String: return UiKit.fmt_num(v), ""],
		["K/D", kills / maxf(1.0, lost), func(v: float) -> String: return "%.1f" % v, ""],
		["AVG RATING", rv, func(v: float) -> String: return "%d" % int(round(v)), UiKit.rating_word(rv) if n > 0 else ""],
		["TIME IN BATTLE", float(c.get("seconds", 0)), func(v: float) -> String: return UiKit.fmt_time(v), ""],
	]
	for i in tiles.size():
		var t: Array = tiles[i]
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lh := HBoxContainer.new()
		lh.add_theme_constant_override("separation", 8)
		tv.add_child(lh)
		lh.add_child(UiKit.caps(String(t[0]), 11, UiKit.FAINT))
		if String(t[3]) != "":
			lh.add_child(UiKit.caps(String(t[3]), 11, UiKit.rating_col(rv)))
		var val := UiKit.mono_label("", 24, UiKit.rating_col(rv) if t[0] == "AVG RATING" and n > 0 else UiKit.TEXT)
		tv.add_child(val)
		if c.is_empty() or n == 0:
			val.text = "-"
		else:
			UiFx.count(val, float(t[1]), t[2], 1.0, 0.1 + i * 0.07)
		career.add_child(tv)


func load_battles(fresh: bool) -> void:
	if fresh:
		_n += 1
		_before = ""
		for ch in list.get_children():
			ch.queue_free()
	var n := _n
	more.visible = false
	msg.add_theme_color_override("font_color", UiKit.DIM)
	msg.text = "Loading your battles..."
	var r: Dictionary = await Online.battles(_before)
	if n != _n or not visible:
		return
	if not r.ok:
		msg.add_theme_color_override("font_color", UiKit.BAD)
		msg.text = String(r.error)
		return
	var bs: Array = r.data.get("battles", [])
	for i in bs.size():
		var row := _record_row(bs[i])
		list.add_child(row)
		UiMotion.arrive(row, Vector2(0, 1), mini(i, 7) * UiMotion.STAGGER, UiMotion.TRAVEL_SM)
	if not bs.is_empty():
		_before = String(bs.back().get("played_at", ""))
	more.visible = bool(r.data.get("more", false))
	var waiting := Online.pending.size()
	msg.text = ""
	if list.get_child_count() == 0 and bs.is_empty():
		msg.text = "No battles on your record yet. Every battle you fight while signed in goes on it."
	if waiting > 0:
		msg.text += ("  " if msg.text != "" else "") + "%d more waiting to go up (they will when the matchmaker can be reached)." % waiting


## One battle on the record, a ruled row: the side it was fought on (its
## marker), how it ended, what it was and when, and how you did in figures.
## Open it for its after-action report.
func _record_row(b: Dictionary) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 48)
	btn.focus_mode = Control.FOCUS_NONE
	var won := String(b.get("result", "")) == "victory"
	var side := clampi(int(b.get("side", 0)), 0, 1)
	var side_col: Color = Defs.TEAM_COLORS[side]
	var hv := UiKit.box(UiKit.fa(UiKit.TEXT, 0.05), 0, Color(0, 0, 0, 0), 0, 0.0)
	for st: String in ["normal", "disabled", "focus"]:
		btn.add_theme_stylebox_override(st, UiKit.bare())
	for st: String in ["hover", "pressed", "hover_pressed"]:
		btn.add_theme_stylebox_override(st, hv)
	btn.draw.connect(func() -> void:
		var y := btn.size.y
		btn.draw_rect(Rect2(0, y - 1.0, btn.size.x, 1.0), UiKit.LINE)
		btn.draw_rect(Rect2(8, roundf(y * 0.5) - 4.0, 9, 9), side_col))
	btn.tooltip_text = "Open the after-action report"
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 30
	h.offset_right = -10
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(h)
	var res := UiKit.caps("Victory" if won else "Defeat", 11, UiKit.GOOD if won else UiKit.BAD)
	res.custom_minimum_size = Vector2(62, 0)
	res.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(res)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	left.add_child(UiKit.caps(String(b.get("title", "Battle")), 14, UiKit.TEXT, 600, 1))
	left.add_child(UiKit.mono_label("%s  \u00b7  %s  \u00b7  %s" % [when(String(b.get("played_at", ""))).to_upper().replace(",", ""),
		Defs.TEAM_NAMES[side].to_upper(), UiKit.fmt_time(float(b.get("duration_s", 0)))], 11, UiKit.FAINT))
	var kv := VBoxContainer.new()
	kv.alignment = BoxContainer.ALIGNMENT_CENTER
	kv.add_theme_constant_override("separation", 1)
	h.add_child(kv)
	var kl := UiKit.mono_label("%d KILLED \u00b7 %d LOST" % [int(b.get("kills", 0)), int(b.get("lost", 0))], 12, UiKit.TEXT)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kv.add_child(kl)
	var vk := int(b.get("veh_kills", 0))
	var sub := UiKit.mono_label(("%d VEHICLES" % vk) if vk > 0 else ("SCORE %s" % UiKit.fmt_num(float(b.get("score", 0)))), 11, UiKit.FAINT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kv.add_child(sub)
	var rv := float(b.get("rating", 0))
	var rt := VBoxContainer.new()
	rt.alignment = BoxContainer.ALIGNMENT_CENTER
	rt.add_theme_constant_override("separation", 0)
	rt.custom_minimum_size = Vector2(70, 0)
	h.add_child(rt)
	var rl := UiKit.mono_label("%d" % int(round(rv)), 20, UiKit.rating_col(rv))
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rt.add_child(rl)
	var rw := UiKit.caps(UiKit.rating_word(rv), 10, UiKit.FAINT)
	rw.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rt.add_child(rw)
	for c in h.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var id := String(b.get("id", ""))
	var heading := "%s  \u00b7  %s  \u00b7  %s" % [String(b.get("title", "Battle")), when(String(b.get("played_at", ""))), "Victory" if won else "Defeat"]
	btn.pressed.connect(func() -> void: Sfx.ui("click"); _open_battle(id, heading))
	return btn


func _open_battle(id: String, heading: String) -> void:
	msg.add_theme_color_override("font_color", UiKit.DIM)
	msg.text = "Opening the report..."
	var r: Dictionary = await Online.battle(id)
	if not r.ok:
		msg.add_theme_color_override("font_color", UiKit.BAD)
		msg.text = String(r.error)
		return
	msg.text = ""
	var b: Dictionary = r.data.get("battle", {})
	var rep: Dictionary = b.get("report", {})
	if rep.is_empty() or (rep.get("players", []) as Array).is_empty():
		msg.text = "That battle's report wasn't kept."
		return
	if report == null:
		_make_report()
	report.fixed_sub = heading
	report.show_tab("summary")
	report.set_report(rep)
	report.visible = true


## A battle's report opens over everything, the menu dimmed behind it (just
## above the record it's opened from). It's the battle's own after-action report
## (StatsPanel), so it's built the first time one's opened: GameScripts.
func _make_report() -> void:
	var dim := ColorRect.new()
	dim.color = UiKit.fa(UiKit.INK, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	var host := get_parent()
	host.add_child(dim)
	host.move_child(dim, get_index() + 1)
	report = GameScripts.load_script(GameScripts.STATS_PANEL).new()
	report.title = "AFTER-ACTION REPORT"
	report.visible = false
	report.closed.connect(func() -> void: report.visible = false)
	report.visibility_changed.connect(func() -> void: dim.visible = report.visible)
	host.add_child(report)
	host.move_child(report, dim.get_index() + 1)
	UiKit.fit_center(report, Vector2(1180, 820), 30.0)


## "16 Oct 2026, 21:04" in this computer's time, from the matchmaker's UTC.
static func when(iso: String) -> String:
	if iso.length() < 19:
		return iso
	var t := Time.get_unix_time_from_datetime_string(iso.substr(0, 19)) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(t)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d, %02d:%02d" % [int(d.day), months[clampi(int(d.month) - 1, 0, 11)], int(d.year), int(d.hour), int(d.minute)]


