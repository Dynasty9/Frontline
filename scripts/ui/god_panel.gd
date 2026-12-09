class_name GodPanel
extends CanvasLayer
## God mode's panel (docs/UI.md): a sheet of flat ink with corner ticks at the
## right edge of the screen, clear of the order of battle and the map. The side
## and what kind of thing to put down, then the list to pick from (vehicles by
## their production page, buildings bases first, then defences); under it what
## the pick is and which way it will face, the battle's weather, the side's
## research and supply, the battle held or not, and the keys. Every value is GodMode's: the panel only
## shows them and passes clicks on.

const W := 280.0
## The list's section headings.
const GROUPS := {"light": "Light vehicles", "armour": "Armour", "support": "Support", "logistics": "Logistics",
	"air": "Aircraft", "naval": "Boats", "base": "Bases", "defence": "Defences"}

var god: GodMode
var root: Control
var _side: UiSeg
var _cat: UiSeg
var _scroll: ScrollContainer
var _list: VBoxContainer
var _status: Label
var _pick: Label
var _desc: Label
var _heading: Label
var _pause: Button
var _weather: OptionButton
var _btns := {}  # key -> its button
var _shown := ""


func _ready() -> void:
	layer = 6
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 12.0))
	sheet.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	sheet.anchor_left = 1.0
	sheet.anchor_right = 1.0
	sheet.offset_left = -W - 46.0  # (the list, and the frame's padding either side)
	sheet.offset_right = -22.0
	sheet.offset_top = 80.0
	sheet.anchor_bottom = 1.0
	sheet.offset_bottom = -40.0
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(sheet)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	vb.custom_minimum_size = Vector2(W, 0)
	sheet.add_child(vb)
	# the title: GOD MODE, and whether the battle is held (PAUSED) or goes on (LIVE)
	var head := HBoxContainer.new()
	var tl := UiKit.caps("God mode", 15, UiKit.TEXT, 600, 2)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tl)
	_status = UiKit.mono_label("", 11, UiKit.DIM)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_status)
	vb.add_child(head)
	_side = UiSeg.make(Defs.TEAM_NAMES, god.team)
	_side.set_tooltip("Whose units are listed (%s switches)." % Keys.label("god_side"))
	_side.changed.connect(func(i: int) -> void: god.set_team(i))
	vb.add_child(_side)
	_cat = UiSeg.make(GodMode.CAT_NAMES, GodMode.CATS.find(god.cat), 10)
	_cat.changed.connect(func(i: int) -> void: god.set_cat(GodMode.CATS[i]))
	vb.add_child(_cat)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	# the pick: its name and heading, what it is, or why it can't go there
	var pick_row := HBoxContainer.new()
	_pick = UiKit.caps("", 12, UiKit.ACCENT, 600)
	_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick.clip_text = true
	pick_row.add_child(_pick)
	_heading = UiKit.mono_label("", 11, UiKit.DIM)
	pick_row.add_child(_heading)
	vb.add_child(pick_row)
	_desc = UiKit.label("", 11, UiKit.DIM)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(W, 30)
	vb.add_child(_desc)
	# the battle's weather, everyone's (the host's: World.set_mood)
	var wx_row := HBoxContainer.new()
	wx_row.add_theme_constant_override("separation", 6)
	var wl := UiKit.caps("Weather", 10, UiKit.FAINT, 600, 1)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wx_row.add_child(wl)
	_weather = OptionButton.new()
	_weather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weather.custom_minimum_size = Vector2(0, 26)
	_weather.tooltip_text = "The time of day and weather, for everyone in the battle: night shortens sight, rain damps fires (console: weather NAME)."
	for m: String in SettingsPanel.weathers():
		_weather.add_item(SettingsPanel.weather_name(m))
	_weather.item_selected.connect(func(i: int) -> void: god.set_weather(String(SettingsPanel.weathers()[i])))
	wx_row.add_child(_weather)
	vb.add_child(wx_row)
	god.world.mood_changed.connect(_sync_weather)
	_sync_weather()
	# the side's own: everything researched, supply in its FOBs
	var side_row := HBoxContainer.new()
	side_row.add_theme_constant_override("separation", 6)
	var res := UiKit.button("Research all", "secondary", 0.0, 26.0)
	res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res.tooltip_text = "Every step of this side's doctrine tree, done at once (console: research all)."
	res.pressed.connect(func() -> void: god.research_all())
	side_row.add_child(res)
	var sup := UiKit.button("+%d supply" % GodMode.SUPPLY_DEFAULT, "secondary", 0.0, 26.0)
	sup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sup.tooltip_text = "Shared out among this side's FOBs (console: supply AMOUNT)."
	sup.pressed.connect(func() -> void: god.supply_side())
	side_row.add_child(sup)
	vb.add_child(side_row)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_pause = UiKit.button("Pause", "secondary", 0.0, 26.0)
	_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause.pressed.connect(func() -> void: god.toggle_pause())
	row.add_child(_pause)
	var close := UiKit.button("Close", "quiet", 0.0, 26.0)
	close.tooltip_text = "Esc, or god in the console, closes it too."
	close.pressed.connect(func() -> void: god.exit())
	row.add_child(close)
	vb.add_child(row)
	vb.add_child(UiKit.mono_label("CLICK place   R-CLICK / %s remove\n%s / SHIFT+WHEEL turn   %s side   ESC drop" % [
		Keys.label("god_remove").to_upper(), Keys.label("god_turn").to_upper(), Keys.label("god_side").to_upper()], 10, UiKit.FAINT))
	god.changed.connect(_sync)
	_sync()


## The list for the side and kind chosen, under a heading for each group.
func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_btns.clear()
	# each group together, in the order the groups are listed above
	var keys := GodMode.catalog(god.team, god.cat)
	var order := GROUPS.keys()
	var sorted_keys := []
	for g in [""] + order:
		for k in keys:
			if GodMode.group_of(god.cat, k) == g or (g == "" and not GodMode.group_of(god.cat, k) in order):
				sorted_keys.append(k)
	var group := "-"
	for k in sorted_keys:
		var g := GodMode.group_of(god.cat, k)
		if g != group:
			group = g
			if g != "":
				var h := UiKit.caps(String(GROUPS.get(g, g)), 10, UiKit.FAINT, 600, 1)
				h.custom_minimum_size = Vector2(0, 22)
				h.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
				_list.add_child(h)
		var b := UiKit.button(GodMode.label_of(god.cat, k), "quiet", 0.0, 24.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.tooltip_text = String(GodMode.def_of(god.cat, k).get("desc", ""))
		b.pressed.connect(func() -> void: god.pick(k))
		_list.add_child(b)
		_btns[k] = b
	_scroll.scroll_vertical = 0


## The weather list shows the battle's own (changed here, by another player, or
## not at all).
func _sync_weather() -> void:
	var i := SettingsPanel.weathers().find(god.world.mood)
	if i >= 0 and _weather.selected != i:
		_weather.select(i)


func _sync() -> void:
	var shown := "%d/%s" % [god.team, god.cat]
	if shown != _shown:
		_shown = shown
		_fill()
	if _side.selected != god.team:
		_side.select(god.team)
	if _cat.selected != GodMode.CATS.find(god.cat):
		_cat.select(GodMode.CATS.find(god.cat))
	for k in _btns:
		(_btns[k] as Button).set_pressed_no_signal(k == god.key)
	if god.key == "":
		_pick.text = "NOTHING PICKED"
		_pick.add_theme_color_override("font_color", UiKit.DIM)
		_heading.text = ""
		_desc.text = "Pick something to put down. Meanwhile a click on a soldier or vehicle removes it."
		_desc.add_theme_color_override("font_color", UiKit.DIM)
	else:
		_pick.text = GodMode.label_of(god.cat, god.key).to_upper()
		_pick.add_theme_color_override("font_color", UiKit.ACCENT)
		_heading.text = "%03d°" % wrapi(roundi(-rad_to_deg(god.yaw)), 0, 360)
		var bad := god.cat == "building" and god.blocked != ""
		_desc.text = god.blocked if bad else String(GodMode.def_of(god.cat, god.key).get("desc", ""))
		_desc.add_theme_color_override("font_color", UiKit.BAD if bad else UiKit.DIM)
	_status.text = "PAUSED" if god.held() else "LIVE"
	_pause.text = "RESUME" if god.held() else "PAUSE"
	# (a battle with others in it never stops for one player)
	_pause.disabled = god.world.director == null or not god.world.director.can_control_time()
	_pause.tooltip_text = "" if not _pause.disabled else "Only a battle you're playing alone can be paused."
