class_name StatsPanel
extends PanelContainer
## The battle's figures in four tabs - Summary (the two sides head to head,
## honours, the soldiers who stood out), Commanders (each player's and AI's
## effectiveness, and what it is made of), Units (every squad and vehicle) and
## Timeline (strength, kills and supply over the battle). Hold Tab in a battle
## for your own side's so far (the enemy's figures are classified until it's
## over); the end-of-battle screen carries the whole after-action report, and
## the menu's Service Record opens it again for any battle on the record.
##
## Signal (docs/UI.md): flat ink with corner ticks, rules between rows, every
## figure in mono, counted bars, the sides marked by small squares in their
## colours. It moves like a display redrawing: each tab comes in row by row, a
## few pixels from where it belongs, numbers count up with a tick, bars and
## dials fill step by step, honours land one at a time, and the timeline's
## lines draw themselves across. All drawn; all real time, so a paused or
## fast-forwarded battle doesn't change how it feels; Reduce motion cuts it all.

signal closed

const TABS := [["summary", "Summary"], ["commanders", "Commanders"], ["units", "Units"], ["timeline", "Timeline"]]

var me_id := 0  # whose report it is: their commander id in that battle, and side
var me_team := -1
var title := "BATTLE STATISTICS"
var fixed_sub := ""  # a battle from the record says when it was, not how long it's been going
var embedded := false  # part of the end-of-battle screen: no frame, title or close button
var report: Dictionary = {}
var tab := "summary"
var pick := 0  # the commander whose detail card is open (0: you, or the best)
var peek := false  # shown while Tab is held (not pinned open)
var names := {}  # commander id -> name
var unit_names := {}  # unit key -> callsign
# motion
var page_t := 0.0  # seconds since the current tab came in
var moving := false  # set while a page draws: something on it is still moving
var dt := 0.0  # this frame's real seconds
var _vals := {}  # numbers counting: key -> [from, to, start, duration]
var _cues := {}  # the reveal's one-off sounds, already played
var _last_ms := 0
var _tick_ms := 0
var _title: Label
var _sub: Label
var _close: Button
var _hint: Label
var _bar: StatsTabBar
var _pages := {}


func _ready() -> void:
	theme = UiKit.theme()
	var sb := StyleBoxEmpty.new()
	var pad := 0.0 if embedded else 24.0
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad - 2.0 if pad > 0.0 else 0.0
	sb.content_margin_bottom = pad - 4.0 if pad > 0.0 else 0.0
	add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	add_child(vb)
	if not embedded:
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 14)
		vb.add_child(top)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 3)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(tv)
		_title = UiKit.caps(title, 18, UiKit.TEXT, 600, 2)
		tv.add_child(_title)
		# when, and whose figures: codes (T+04:31 · BOTH SIDES)
		_sub = UiKit.mono_label("", 12, UiKit.DIM)
		_sub.uppercase = true
		tv.add_child(_sub)
		_hint = UiKit.caps("Release Tab to return", 11, UiKit.FAINT)
		_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(_hint)
		_close = UiKit.button("Close   Esc", "secondary", 120, 32)
		_close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_close.pressed.connect(func() -> void: Sfx.ui("click"); closed.emit())
		top.add_child(_close)
	_bar = StatsTabBar.new()
	_bar.p = self
	_bar.custom_minimum_size = Vector2(0, 40)
	vb.add_child(_bar)
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	vb.add_child(body)
	for t: Array in TABS:
		var key: String = t[0]
		var pg: StatsPage
		match key:
			"summary":
				pg = StatsSummary.new()
			"commanders":
				pg = StatsCommanders.new()
			"units":
				pg = StatsUnits.new()
			_:
				pg = StatsTimeline.new()
		pg.p = self
		pg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pg.mouse_filter = Control.MOUSE_FILTER_PASS
		if key == "timeline":
			pg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pg.mouse_filter = Control.MOUSE_FILTER_STOP
			body.add_child(pg)
			_pages[key] = pg
			continue
		var sc := ScrollContainer.new()
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.add_child(pg)
		body.add_child(sc)
		_pages[key] = pg
	show_tab(tab)
	visibility_changed.connect(_on_visibility)
	_on_visibility()


func show_tab(key: String) -> void:
	if not _pages.has(key):
		key = "summary"
	tab = key
	for k: String in _pages:
		var pg: Control = _pages[k]
		var holder: Control = pg.get_parent() if pg.get_parent() is ScrollContainer else pg
		holder.visible = k == key
		if holder is ScrollContainer and k == key:
			(holder as ScrollContainer).scroll_vertical = 0
	reveal()


## The current tab comes in again from the start.
func reveal() -> void:
	page_t = 0.0
	_vals.clear()
	_cues.clear()
	moving = true
	if _pages.has(tab):
		(_pages[tab] as Control).queue_redraw()
	if _bar:
		_bar.queue_redraw()


func _on_visibility() -> void:
	if is_visible_in_tree():
		_last_ms = Time.get_ticks_msec()
		reveal()


## In (a peek, Tab held, or opened from the menu): it cuts in, and its tab
## comes in row by row.
func pop_in() -> void:
	modulate.a = 1.0
	scale = Vector2.ONE
	visible = true


## ...and cuts out.
func pop_out() -> void:
	visible = false


func _process(_d: float) -> void:
	var now := Time.get_ticks_msec()
	dt = clampf((now - _last_ms) / 1000.0, 0.0, 0.1)
	_last_ms = now
	if not is_visible_in_tree():
		return
	page_t += dt * (1.6 if peek else 1.0)
	if moving and _pages.has(tab):
		(_pages[tab] as Control).queue_redraw()


## The sheet: flat ink and its corner ticks.
func _draw() -> void:
	if embedded:
		return
	UiFx.panel(self, Rect2(Vector2.ZERO, size), 1.0)


# --- motion -----------------------------------------------------------------------------------

## How far in something is that starts `delay` seconds into the reveal (0-1):
## fast and exact, like a display redrawing (there at once with Reduce motion).
func appear(delay: float, dur := UiMotion.BASE) -> float:
	if UiMotion.reduced():
		return 1.0
	var k := UiFx.span(page_t, delay, dur)
	if k < 1.0:
		moving = true
	return UiFx.out_expo(k)


## A number counting up to `target` (from 0 when it first shows, from where it
## was when the figure changes), with a tick while it runs.
func num(key: String, target: float, delay := 0.0, dur := 0.9) -> float:
	if UiMotion.reduced():
		return target
	var v: Array = _vals.get(key, [])
	if v.is_empty():
		v = [0.0, target, delay, dur]
		_vals[key] = v
	elif absf(float(v[1]) - target) > 0.0001:
		var cur := _eval(v)
		v[0] = cur
		v[1] = target
		v[2] = page_t
		v[3] = 0.5
	var k := UiFx.span(page_t, float(v[2]), float(v[3]))
	if k < 1.0:
		moving = true
		if k > 0.0:
			_tick()
	return _eval(v)


func _eval(v: Array) -> float:
	return lerpf(float(v[0]), float(v[1]), UiFx.out_expo(UiFx.span(page_t, float(v[2]), float(v[3]))))


func _tick() -> void:
	var now := Time.get_ticks_msec()
	if peek or page_t > 2.4 or now - _tick_ms < 48:
		return
	_tick_ms = now
	Sfx.ui("ui_tick", -24.0, randf_range(0.94, 1.08))


## A sound that plays once per reveal (an honour landing).
func cue(key: String, sname: String, vol := -12.0, pitch := 1.0) -> void:
	if peek or _cues.has(key):
		return
	_cues[key] = true
	Sfx.ui(sname, vol, pitch)


# --- the report ---------------------------------------------------------------------------------

func set_report(r: Dictionary) -> void:
	var first := report.is_empty() and not r.is_empty()
	report = r
	# a report from the service record says whose it was
	if r.has("me"):
		me_id = int(r.me)
		me_team = int(r.get("me_team", me_team))
	if _title:
		_title.text = title
	names.clear()
	for c: Dictionary in r.get("players", []):
		names[int(c.id)] = String(c.name)
	unit_names.clear()
	for u: Dictionary in r.get("units", []):
		unit_names[String(u.key)] = String(u.name)
	if pick == 0 or not names.has(pick):
		pick = me_id if names.has(me_id) else _top_scorer()
	if _sub:
		if fixed_sub != "":
			_sub.text = fixed_sub
		elif r.is_empty():
			_sub.text = "Gathering reports from the field..."
		else:
			var whose: String = "Both sides" if bool(r.get("full", false)) else (String(Defs.TEAM_NAMES[int(r.get("view", 0))]) + " figures")
			_sub.text = "T+%s  ·  %s" % [_clock(float(r.get("t", 0.0))), whose]
	if _hint:
		_hint.visible = peek
		_close.visible = not peek
	_bar.note = "" if r.is_empty() or bool(r.get("full", false)) else "Enemy figures classified until the battle is over"
	_bar.queue_redraw()
	if first:
		reveal()
	for k: String in _pages:
		(_pages[k] as Control).queue_redraw()


func _top_scorer() -> int:
	var best := 0
	var bs := -1
	for c: Dictionary in report.get("players", []):
		var s := BattleStats.score(c)
		if s > bs:
			bs = s
			best = int(c.id)
	return best


## The side shown first (on the left): your own, or the Coalition for observers.
func first_side() -> int:
	return me_team if me_team >= 0 else 0


func sides_in_order() -> Array:
	return [first_side(), 1 - first_side()]


func known(t: int) -> bool:
	var sd: Array = report.get("sides", [{}, {}])
	return not (sd[t] as Dictionary).is_empty()


func players_of(t: int) -> Array:
	var out := []
	for c: Dictionary in report.get("players", []):
		if int(c.team) == t:
			out.append(c)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return BattleStats.score(a) > BattleStats.score(b))
	return out


# --- formatting ------------------------------------------------------------------------------
# (counts, times and the rating's word and colour: UiKit.fmt_num, fmt_time, rating_word, rating_col)

## The battle clock as the HUD writes it: 04:31, or 1:04:31.
static func _clock(t: float) -> String:
	var s := maxi(0, int(t))
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%02d:%02d" % [s / 60, s % 60]


static func accuracy(r: Dictionary) -> float:
	var sh := float(r.get("shots", 0.0))
	return float(r.get("hits", 0.0)) / sh if sh > 0.0 else -1.0


static func fmt_acc(r: Dictionary) -> String:
	var a := accuracy(r)
	return "%d%%" % int(round(a * 100.0)) if a >= 0.0 else "-"


static func kd(r: Dictionary) -> String:
	var k := float(r.get("kills", 0.0))
	var d := float(r.get("lost", 0.0)) + float(r.get("captured", 0.0))
	if k <= 0.0 and d <= 0.0:
		return "-"
	return "%.1f" % (k / maxf(1.0, d))


## Supply value destroyed against lost, as "2.4 : 1" (or "1 : 1.8").
static func exchange(r: Dictionary) -> String:
	var a := float(r.get("val_killed", 0.0))
	var b := float(r.get("val_lost", 0.0))
	if a <= 0.0 and b <= 0.0:
		return "-"
	if b <= 0.0:
		return "no losses"
	if a <= 0.0:
		return "0 : 1"
	return ("%.1f : 1" % (a / b)) if a >= b else ("1 : %.1f" % (b / a))


static func plural(n: float, one: String, many := "") -> String:
	var i := int(round(n))
	return "%s %s" % [UiKit.fmt_num(i), one if i == 1 else (many if many != "" else one + "s")]


static func side_col(t: int) -> Color:
	return Defs.TEAM_COLORS[clampi(t, 0, 1)]


## A commander's name and what kind of commander they are.
func who_tag(c: Dictionary) -> String:
	var bits := []
	if int(c.id) == me_id:
		bits.append("You")
	if bool(c.get("ai", false)):
		bits.append("AI")
	if bool(c.get("left", false)):
		bits.append("Left")
	return "  ·  ".join(bits)
