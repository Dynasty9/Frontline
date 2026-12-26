class_name SeaPort
extends Control
## The shipyard draws the same moving mounts and armor polygons as a battle.

const LIST_WIDTH := 309.0
const LAYERS := [0, SeaArmor.EXTERIOR, SeaArmor.INSIDE, SeaArmor.MACHINERY, 0, 0]
const TITLES := ["Exterior", "Armor", "Inner", "Rooms", "Armament", "Section"]
const INK := Color(0.026,0.059,0.084,0.93)
const GRAY := Color("a6c3d2")

var section := SeaSection.new()
var mode: SeaMode
var scene: SeaScene
var camera: Camera3D
var ship: SeaShip
var model: SeaModel
var shown: Array[SeaModel] = []
var recent: Dictionary[String, SeaModel] = {}
var preparing: SeaExterior.Preview
var launching: Label
var progress: ProgressBar
var lineup: Array[String] = []
var assembled: Array[SeaExterior.Preview] = []
var selected := ""
var nearby := ""
var nearby_at := 0
var buttons: Dictionary[String, Button] = {}
var rows: Dictionary[String, Button] = {}
var groups := {}
var empty := VBoxContainer.new()
var count_label: Label
var clear: Button
var tabs: Array[Button] = []
var navy: OptionButton
var role: OptionButton
var roster: OptionButton
var search := LineEdit.new()
var scroll := ScrollContainer.new()
var items := VBoxContainer.new()
var list := VBoxContainer.new()
var toolbar := HBoxContainer.new()
var paint_bar := HBoxContainer.new()
var paint_picker: OptionButton
var bearing_bar := HBoxContainer.new()
var bearing: OptionButton
var full_view: Button
var expanded := false
var border := 1.0
var last_input := 0
var start_angle := PackedFloat32Array()
var traverse := 1.0
var finishes := ConfigFile.new()
var bottom := HBoxContainer.new()
var sources := HBoxContainer.new()
var mission: OptionButton
var enemy: Button
var rival_id := ""
var seats: OptionButton
var chosen_mission := 0
var chosen_seats := 0
var fleet: Button
var escorts: Array = ["","","",""]
var names: Array[String] = ["",""]
var primary: Button
var modal: ColorRect
var layer := 0
var orbit := SeaOrbit.new()
var landmark := ""
var canvas := Control.new()
var zoom_bar := HBoxContainer.new()
var views := MenuButton.new()
var landmarks: Dictionary[String,Array] = {}
var ratio: Button
var display: SeaInspection
var card := SeaMountCard.new()
var batteries := HBoxContainer.new()
var plating := HBoxContainer.new()
var opacity := HSlider.new()
var isolated := false
var message := ""
var hover: SeaArmor.Strike
var probe := Vector3.INF
var mount: SeaSpec.Mount
var mouse := Vector2.INF
var hot := Vector2.ZERO
var pending_at := 0


func _ready() -> void:
	_sharpen_dock()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.mouse_force_pass_scroll_events = false
	canvas.gui_input.connect(_navigate)
	canvas.mouse_exited.connect(func() -> void: mouse = Vector2.INF)
	get_window().focus_exited.connect(func() -> void: orbit.drag = MOUSE_BUTTON_NONE)
	add_child(list)
	list.add_theme_constant_override("separation", 7)
	var nav := HBoxContainer.new()
	list.add_child(nav)
	_button(nav, "Back", _back, 60)
	nav.add_child(UiKit.caps("   SEA BATTLES   /   PORT", 15, UiKit.ACCENT))
	list.add_child(UiKit.spacer(6))
	search.placeholder_text = "Find a ship or class"
	search.add_theme_color_override("font_placeholder_color",GRAY)
	search.add_theme_font_override("font",UiKit.font(500))
	search.add_theme_font_size_override("font_size",15)
	search.custom_minimum_size.y = 36
	search.text_submitted.connect(func(_t: String) -> void: search.release_focus())
	search.clear_button_enabled = true
	list.add_child(search)
	roster = _select(list, ["Frontline tier X  ·  WWII", "Flagships  ·  tier X only", "All ships  ·  incl. heritage"])
	roster.tooltip_text = "The WWII fleet includes ships of several tiers. The numeral beside each name is that ship’s tier. Select tier X only to narrow the list of flagships."
	var filters := HBoxContainer.new()
	list.add_child(filters)
	navy = _select(filters, ["All navies"] + SeaRegister.NAVIES.values(), 146)
	role = _select(filters, ["All types","Battleships","Cruisers","Destroyers"])
	role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster.item_selected.connect(_roster_changed)
	for field: OptionButton in [navy, role]:
		field.item_selected.connect(func(_i: int) -> void: _populate())
	search.text_changed.connect(func(_t: String) -> void: _populate())
	var strip := HBoxContainer.new()
	list.add_child(strip)
	count_label = UiKit.caps("",13,GRAY)
	strip.add_child(count_label)
	clear = _button(strip,"Clear",_clear_filters,62)
	clear.custom_minimum_size.y = 27
	clear.tooltip_text = "Clear the ship, nation and type filters"
	var codes := UiKit.caps("Type    Tier   ",12,GRAY)
	codes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	codes.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strip.add_child(codes)
	strip.custom_minimum_size.y = 28
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items.add_theme_constant_override("separation", 1)
	scroll.add_child(items)
	list.add_child(scroll)
	card.custom_minimum_size.y = 273
	card.hide()
	list.add_child(card)
	card.enlarge.connect(_show_mount)
	card.locate.connect(_locate_mount)
	var replay := _button(list,"Watch last battle",_watch)
	replay.visible = FileAccess.file_exists(SeaMode.RECORD)
	add_child(toolbar)
	toolbar.add_theme_constant_override("separation",1)
	for i: int in TITLES.size():
		tabs.append(tab(toolbar,TITLES[i],_inspect.bind(i),76))
	finishes.load(SeaPaint.PREFERENCES)
	for bar: HBoxContainer in [paint_bar,bearing_bar]:
		add_child(bar)
		bar.add_theme_constant_override("separation",1)
		var caption := UiKit.caps("Paint" if bar == paint_bar else "Train",13,GRAY)
		caption.add_theme_stylebox_override("normal",UiKit.box(UiKit.fa(INK,0.78),0,UiKit.LINE,0,8))
		caption.size_flags_vertical = Control.SIZE_FILL
		bar.add_child(caption)
	paint_picker = _select(paint_bar,[],297)
	paint_picker.add_theme_font_size_override("font_size",14)
	paint_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	paint_picker.tooltip_text = "Hover to preview. Click to keep a finish in Port and in battle. Esc restores your choice."
	paint_picker.item_selected.connect(_repaint)
	paint_picker.get_popup().popup_hide.connect(_preview_paint,CONNECT_DEFERRED)
	bearing = _select(bearing_bar,["Stowed","Port beam","Starboard beam"],160)
	bearing.add_theme_font_size_override("font_size",14)
	bearing.tooltip_text = "Turn guns and torpedo launchers that can bear on this side. For inspection only."
	bearing.item_selected.connect(func(_i: int) -> void:
		start_angle = ship.train.duplicate()
		traverse = 0.0)
	full_view = _button(self,"Full view",_expand,112)
	full_view.tooltip_text = "View the ship without panels. Move the pointer to reveal controls. Esc returns to Port."
	add_child(batteries)
	batteries.add_theme_constant_override("separation",2)
	for i: int in 5:
		var b := tab(batteries,["All","Main","Secondary","Tubes","AA"][i],_filter.bind(i-1),65)
		if i:
			for state: String in ["font_color","font_pressed_color","font_hover_pressed_color"]:
				b.add_theme_color_override(state,SeaInspection.hue(i-1))
	add_child(plating)
	plating.add_theme_constant_override("separation",2)
	tab(plating,"Overlay",_isolate.bind(false),84)
	tab(plating,"Isolate",_isolate.bind(true),84)
	plating.add_child(UiKit.spacer(10))
	plating.add_child(opacity)
	opacity.custom_minimum_size = Vector2(106,36)
	opacity.min_value = 10
	opacity.max_value = 100
	opacity.value = 65
	opacity.focus_mode = FOCUS_NONE
	opacity.tooltip_text = "Overlay opacity"
	var amount := UiKit.mono_label("65%",13,GRAY)
	amount.custom_minimum_size.x = 44
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	plating.add_child(amount)
	opacity.value_changed.connect(func(value: float) -> void: amount.text = "%d%%" % int(value))
	add_child(section)
	add_child(sources)
	_button(sources, "Ship data", _details)
	_button(sources, "Side", orbit.preset.bind(Vector2(-PI * 0.5,0.035)))
	_button(sources, "Top", orbit.preset.bind(Vector2(-PI * 0.5,SeaOrbit.TOP)))
	_button(sources, "Reset", orbit.preset.bind(SeaOrbit.HOME))
	add_child(zoom_bar)
	zoom_bar.add_theme_constant_override("separation",1)
	for site: String in SeaOrbit.CLOSEUPS:
		_button(zoom_bar,site,_frame.bind(site))
	zoom_bar.add_child(views)
	views.text = "MORE VIEWS  ▾"
	views.flat = false
	views.focus_mode = FOCUS_NONE
	views.add_theme_font_size_override("font_size",13)
	views.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	views.tooltip_text = "Frame the bow, stern or a fitting aboard this ship"
	views.get_popup().index_pressed.connect(func(i: int) -> void: _frame(landmarks.keys()[i]))
	zoom_bar.add_child(UiKit.spacer(8))
	_button(zoom_bar,"−",_zoom.bind(1.3),33).tooltip_text = "Zoom out"
	ratio = _button(zoom_bar,"1.0×",_fit_ship,72)
	ratio.tooltip_text = "Fit the whole ship at this angle"
	ratio.add_theme_font_override("font",UiKit.mono(550))
	_button(zoom_bar,"+",_zoom.bind(1.0/1.3),33).tooltip_text = "Zoom in"
	var looks := UiSeg.boxes(12)
	looks[0].bg_color = UiKit.fa(INK,0.77)
	looks[0].border_color = UiKit.RULE2
	looks[1].bg_color = INK
	looks[1].border_color = UiKit.ACCENT
	for button: Node in sources.get_children()+zoom_bar.get_children()+[paint_picker,bearing,full_view]:
		if button is Button:
			for state: String in ["normal","disabled","hover","pressed","hover_pressed"]:
				button.add_theme_stylebox_override(state,looks[2 if "pressed" in state else int(state=="hover")])
	add_child(bottom)
	bottom.sort_children.connect(queue_redraw)
	bottom.add_theme_constant_override("separation", 12)
	mission = _select(bottom, ["3 vs 3  ·  Sea control","1 vs 1  ·  Duel"], 178)
	enemy = _button(bottom,"",_rival_picker,200)
	enemy.clip_text = true
	enemy.alignment = HORIZONTAL_ALIGNMENT_LEFT
	enemy.expand_icon = true
	enemy.add_theme_constant_override("icon_max_width",32)
	enemy.add_theme_constant_override("h_separation",12)
	enemy.add_theme_font_size_override("font_size",14)
	enemy.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	enemy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy.resized.connect(_fit_rival)
	fleet = _button(bottom,"Escorts",_fleet_editor,105)
	seats = _select(bottom, ["Solo","Watch AI","LAN co-op","LAN versus"], 135)
	# Inspecting a duel-only ship can temporarily rule out a fleet or co-op.
	# Only the player's selections should change these preferences.
	mission.allow_reselect = true
	mission.item_selected.connect(func(i: int) -> void:
		chosen_mission = i
		_options())
	seats.allow_reselect = true
	seats.item_selected.connect(func(i: int) -> void:
		chosen_seats = i
		_options())
	primary = UiKit.primary_button("Battle stations", 200, 48, 17)
	primary.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	primary.pressed.connect(_start)
	bottom.add_child(primary)
	resized.connect(_layout)
	_layout()
	var start: String = mode.args.get("ship", mode.setup.get("ship", SeaRegister.DEFAULT))
	chosen_mission = int(mode.args.has("duel") or not mode.setup.get("fleet", true))
	if mode.setup.get("escorts",[]).size() == 4:
		escorts = mode.setup.escorts.duplicate()
	var rival: String = mode.args.get("opponent",mode.setup.get("opponent",""))
	for key: String in escorts + [start, rival]:
		if key in SeaRegister.SPECIAL:
			roster.select(2)
	if rival != SeaBattle.opponent(start) and SeaRegister.SHIPS.has(rival):
		rival_id = rival
	_preview(SeaSpec.of(start).id)
	ship.spec.hull()
	_build_roster()
	_populate()
	_inspect(clampi(int(mode.args.get("inspect", 0)), 0, LAYERS.size() - 1))


## High on Retina normally renders battles at half scale. A single ship
## can use more samples, especially on cables and radar grids. Bound the
## cost on larger displays and leave custom presets and battles alone.
func _sharpen_dock() -> void:
	var vp := get_window()
	if not OS.has_feature("macos") or Settings.preset != "high" or vp.scaling_3d_scale != 0.5 or GraphicsTuner.guess_here() != "high":
		return
	var aa := vp.msaa_3d
	var fit := func() -> void:
		if Settings.preset == "high":
			var pixels := maxi(1,vp.size.x * vp.size.y)
			Settings._set_scale(vp,clampf(sqrt(1920.0 * 1080.0 / pixels),0.5,1.0))
			vp.msaa_3d = Viewport.MSAA_4X
	fit.call()
	vp.size_changed.connect(fit)
	tree_exiting.connect(func() -> void:
		vp.size_changed.disconnect(fit)
		if Settings.preset == "high":
			Settings._set_scale(vp,float(Settings.get_v("scale")))
			vp.msaa_3d = aa)


static func _select(parent: Control, labels: Array, width := 0.0) -> OptionButton:
	var b := OptionButton.new()
	b.fit_to_longest_item = false
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(width, 36)
	for title: String in labels:
		b.add_item(title)
	parent.add_child(b)
	return b


static func _button(parent: Control, txt: String, callback: Callable, width := 0.0) -> Button:
	var b := UiKit.button(txt, "secondary", width, 33)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b


## The three styles share padding. A selected tab keeps its underline
## on hover, including while another tab is being pressed.
static func tab(parent: Control, title: String, callback: Callable, width: int) -> Button:
	var looks := UiSeg.boxes(11)
	looks[0].bg_color = UiKit.fa(INK,0.78)
	looks[1].bg_color = INK.lerp(UiKit.INTEL,0.13)
	looks[2].bg_color = INK.lerp(UiKit.ACCENT,0.16)
	for sb: StyleBoxFlat in looks:
		sb.set_border_width_all(0)
		sb.border_width_bottom = 2
	var button := UiSeg.button(title,looks,14)
	button.custom_minimum_size = Vector2(width,37)
	button.add_theme_stylebox_override("disabled",looks[0])
	button.add_theme_color_override("font_disabled_color",UiKit.fa(GRAY,0.55))
	button.add_theme_color_override("font_color",UiKit.TEXT)
	button.add_theme_color_override("font_pressed_color",UiKit.ACCENT)
	button.add_theme_color_override("font_hover_pressed_color",UiKit.ACCENT)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _layout() -> void:
	list.position = Vector2(16,20)
	list.size = Vector2(LIST_WIDTH-32,size.y-39)
	var x := LIST_WIDTH+28
	toolbar.position = Vector2(x,113)
	sources.position = Vector2(size.x-sources.get_combined_minimum_size().x-28,115)
	batteries.position = Vector2(x,158)
	paint_bar.position = batteries.position
	var bar := batteries if layer==4 else paint_bar
	bearing_bar.position = bar.position+Vector2(bar.get_combined_minimum_size().x+12,0)
	plating.position = Vector2(size.x-28-plating.get_combined_minimum_size().x,158)
	zoom_bar.reset_size()
	zoom_bar.position = Vector2(size.x-28-zoom_bar.size.x,size.y-195)
	var area := _window(0.0 if expanded else 1.0)
	canvas.position = area.position
	canvas.size = area.size
	full_view.position = Vector2(size.x-full_view.size.x-28,158)
	if expanded:
		full_view.position.y = 26
		bearing_bar.position = full_view.position-Vector2(bearing_bar.get_combined_minimum_size().x+12,0)
		paint_bar.position = bearing_bar.position-Vector2(paint_bar.get_combined_minimum_size().x+12,0)
		zoom_bar.position.y = size.y-58
	bottom.position = Vector2(x,size.y-69)
	section.position = Vector2(x,193)
	section.size = Vector2(size.x-x-28,size.y-343)
	bottom.size = Vector2(size.x-x-28,48)
	queue_redraw()


func _window(inset: float) -> Rect2:
	return Rect2(Vector2(LIST_WIDTH,153)*inset,size-Vector2(LIST_WIDTH,296)*inset)


func _expand() -> void:
	expanded = not expanded
	var perf := get_node_or_null("/root/Main/PerfOverlay") as CanvasLayer
	if perf and expanded and perf.visible:
		perf.hide()
		tree_exiting.connect(perf.show,CONNECT_ONE_SHOT)
	elif perf and not expanded and tree_exiting.is_connected(perf.show):
		tree_exiting.disconnect(perf.show)
		perf.show()
	for panel: Control in [list,toolbar,bottom,sources]:
		panel.visible = not expanded
	full_view.text = "PORT   ·   ESC" if expanded else "FULL VIEW"
	orbit.drag = MOUSE_BUTTON_NONE
	last_input = Time.get_ticks_msec()
	modulate.a = 1.0
	_layout()
	if not expanded:
		_show_selected.call_deferred()


func _input(_e: InputEvent) -> void:
	if expanded:
		last_input = Time.get_ticks_msec()
		modulate.a = 1.0


static func _sorted() -> Array:
	var ids := SeaRegister.SHIPS.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		var p := SeaSpec.of(a)
		var q := SeaSpec.of(b)
		return p.category() + p.family + p.title < q.category() + q.family + q.title)
	return ids


func _roster_changed(index: int) -> void:
	if index == 0:
		for i: int in escorts.size():
			if escorts[i] in SeaRegister.SPECIAL:
				escorts[i] = ""
		if rival_id in SeaRegister.SPECIAL:
			rival_id = ""
	_populate()
	_options()


func _rival_picker() -> void:
	var page := _page("Enemy flagship",Vector2(578,646))
	var auto := SeaSpec.of(SeaBattle.opponent(ship.spec.id))
	_button(page,"Auto   ·   %s   ·   Tier %s" % [auto.full_name(),SeaRegister.TIERS[auto.tier]],_choose_rival.bind(""))
	var field := LineEdit.new()
	field.placeholder_text = "Search ship, class or navy"
	field.clear_button_enabled = true
	field.add_theme_color_override("font_placeholder_color",GRAY)
	field.custom_minimum_size.y = 38
	page.add_child(field)
	var found := ItemList.new()
	found.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	found.size_flags_vertical = Control.SIZE_EXPAND_FILL
	found.fixed_icon_size = Vector2i(29,18)
	found.add_theme_font_override("font",UiKit.font(500))
	found.add_theme_font_size_override("font_size",15)
	found.add_theme_constant_override("v_separation",12)
	found.add_theme_constant_override("icon_margin",12)
	found.add_theme_stylebox_override("panel",UiKit.box(INK))
	for state: String in ["selected","selected_focus","hovered_selected","hovered_selected_focus"]:
		found.add_theme_stylebox_override(state,UiKit.box(UiKit.fa(UiKit.ACCENT,0.14)))
	page.add_child(found)
	var opponent := _opponent()
	var choose := func(index: int) -> void: _choose_rival(found.get_item_metadata(index))
	var hint := UiKit.label("",14,GRAY)
	page.add_child(hint)
	var filter := func(query: String) -> void:
		found.clear()
		var current := 0
		for id: String in rows:
			if roster.selected == 0 and id in SeaRegister.SPECIAL:
				continue
			var spec := SeaSpec.of(id)
			if not query.is_empty() and not spec.matches_name(query.strip_edges()) and str(SeaRegister.NAVIES[spec.navy]).findn(query.strip_edges()) == -1:
				continue
			var row := found.add_item("%s    ·    %s  %s    ·    %d" % [spec.full_name(),spec.role,SeaRegister.TIERS[spec.tier],spec.year],SeaColors.flag(spec.navy))
			found.set_item_metadata(row,id)
			if id == opponent:
				current = row
		if found.item_count:
			found.select(current)
			found.ensure_current_is_visible()
		hint.text = "Click a ship or press Enter to select it." if found.item_count else "No ships found. Clear the search to see the fleet."
	field.text_changed.connect(filter)
	field.text_submitted.connect(func(_t: String) -> void:
		if found.item_count:
			choose.call(found.get_selected_items()[0]))
	field.gui_input.connect(func(e: InputEvent) -> void:
		if found.item_count and e.is_action_pressed("ui_down"):
			found.grab_focus()
			field.accept_event())
	found.item_activated.connect(choose)
	found.item_clicked.connect(func(i: int, _pos: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			choose.call(i))
	filter.call("")
	field.grab_focus()


func _choose_rival(id: String) -> void:
	rival_id = id
	_options()
	dismiss()


func _matches(s: SeaSpec) -> bool:
	if roster.selected == 0 and SeaRegister.SPECIAL.has(s.id):
		return false
	if roster.selected == 1 and s.tier != 10:
		return false
	if navy.selected > 0 and SeaRegister.NAVIES[s.navy] != navy.text:
		return false
	if role.selected > 0 and s.category() != [SeaRegister.BB,SeaRegister.CA,SeaRegister.DD][role.selected-1]:
		return false
	var pattern := search.text.strip_edges()
	return pattern.is_empty() or s.matches_name(pattern)


func _build_roster() -> void:
	var ids := _sorted()
	var idle := _row_style(0)
	var over := _row_style(1)
	var active := _row_style(2)
	for key: String in SeaRegister.NAVIES:
		var group := HBoxContainer.new()
		var flag := TextureRect.new()
		flag.texture = SeaColors.flag(key)
		flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		flag.custom_minimum_size = Vector2(27,36)
		group.add_child(flag)
		group.add_child(UiKit.caps(" " + SeaRegister.NAVIES[key],14,GRAY))
		items.add_child(group)
		groups[key] = group
		for id: String in ids:
			var s := SeaSpec.of(id)
			if s.navy != key:
				continue
			var row := _button(items, "", _request.bind(id))
			row.mouse_entered.connect(func() -> void:
				nearby = id
				nearby_at = Time.get_ticks_msec())
			row.mouse_exited.connect(func() -> void: nearby = "")
			row.toggle_mode = true
			row.button_down.connect(func() -> void:
				search.release_focus()
				nearby_at = 0)
			row.custom_minimum_size.y = 36
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.add_theme_font_override("font", UiKit.font(500))
			row.add_theme_font_size_override("font_size",15)
			row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			row.text = s.title
			row.clip_text = true
			row.tooltip_text = "%s   ·   %s   ·   %d\nTier %s   ·   %s class" % [s.full_name(),s.role_text(),s.year,SeaRegister.TIERS[s.tier],s.family]
			var code := UiKit.mono_label("%s  %4s" % [s.role,SeaRegister.TIERS[s.tier]], 12, GRAY)
			row.add_child(code)
			code.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			code.offset_left = -68
			code.offset_right = -4
			row.add_theme_stylebox_override("normal",idle)
			row.add_theme_stylebox_override("hover",over)
			row.add_theme_stylebox_override("pressed",active)
			row.add_theme_stylebox_override("hover_pressed",active)
			row.add_theme_color_override("font_hover_color",UiKit.TEXT)
			row.add_theme_color_override("font_pressed_color",UiKit.ACCENT)
			row.add_theme_color_override("font_hover_pressed_color",UiKit.ACCENT)
			rows[id] = row
	items.add_child(empty)
	empty.add_child(UiKit.spacer(12))
	empty.add_child(UiKit.caps("No matching ships",17,UiKit.TEXT))
	empty.add_child(UiKit.label("Try another class or clear the filters.",14,GRAY))
	empty.add_child(UiKit.spacer(6))
	_button(empty,"Show WWII fleet",func() -> void:
		roster.select(0)
		_clear_filters()
		_roster_changed(0))


func _clear_filters() -> void:
	navy.select(0)
	role.select(0)
	search.release_focus()
	search.text = ""
	_populate()


func _populate() -> void:
	nearby = ""
	buttons.clear()
	for group: Control in groups.values():
		group.hide()
	for id: String in rows:
		var s := SeaSpec.of(id)
		var row := rows[id]
		row.visible = _matches(s)
		if row.visible:
			buttons[id] = row
			groups[s.navy].show()
	count_label.text = "%d SHIPS" % buttons.size() if buttons.size() != 1 else "1 SHIP"
	clear.visible = bool(navy.selected or role.selected or search.text)
	empty.visible = buttons.is_empty()
	if buttons.is_empty():
		_request(ship.spec.id)
	elif not buttons.has(selected):
		_request(buttons.keys()[0])
	else:
		_mark()
	_show_selected.call_deferred()


func _show_selected() -> void:
	await get_tree().process_frame
	if is_inside_tree() and buttons.has(selected):
		scroll.ensure_control_visible(buttons[selected])


func _row_style(state: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = [UiKit.fa(UiKit.INTEL,0.035),UiKit.fa(UiKit.INTEL,0.13),UiKit.fa(UiKit.ACCENT,0.14)][state]
	style.border_color = UiKit.ACCENT if state == 2 else UiKit.RULE2
	style.border_width_left = 3 if state == 2 else 0
	style.content_margin_left = 12.0
	style.content_margin_right = 74.0
	return style


func _mark() -> void:
	var pending := selected != ship.spec.id
	enemy.disabled = pending
	primary.disabled = pending or buttons.is_empty()
	(sources.get_child(0) as Button).disabled = pending
	fleet.disabled = pending or mission.selected == 1
	for id: String in buttons:
		buttons[id].set_pressed_no_signal(id == selected)
	queue_redraw()


static func docked(id: String) -> SeaShip:
	var vessel := SeaShip.new(id, 0, 0, Vector3.ZERO, 0.0)
	vessel.knots = 0
	for i: int in vessel.spec.mounts.size():
		var m := vessel.spec.mounts[i]
		if not m.limits_by_yaw.is_empty():
			vessel.raise_gun[i] = m.elevate(m.rest,0.0)
	return vessel


func _request(id: String) -> void:
	if selected != id:
		pending_at = Time.get_ticks_msec()
	selected = id
	if ship.spec.id == id:
		_mark()
	elif recent.has(id):
		_preview(id)
	else:
		_mark()
		_prepare()


func _exit_tree() -> void:
	if preparing:
		preparing.join()


## A rapid scroll or a new search replaces the request. Never install a
## stale model or start a battle for the ship that is still on its way out.
func _prepare() -> void:
	var next := selected if selected != ship.spec.id else ""
	if not next and nearby and not recent.has(nearby) and not modal and Time.get_ticks_msec()-nearby_at >= 48:
		next = nearby
	if preparing:
		if not preparing.advance(preparing.id == next, next == selected):
			return
		if preparing.id == next:
			if next == selected:
				_preview(selected)
				preparing = null
			return
		preparing = null
	if next:
		preparing = SeaExterior.Preview.new(SeaSpec.of(next),_finished_in(next),true)


func _finished_in(id: String) -> String:
	return str(finishes.get_value("paint",id,SeaPaint.STANDARD))


## Preview the focused swatch on the existing mesh. Only a click
## or Enter changes the choice that travels into battle.
func _preview_paint() -> void:
	var popup := paint_picker.get_popup()
	var index := popup.get_focused_item() if popup.visible else -1
	if index < 0:
		index = paint_picker.selected
	model.repaint(paint_picker.get_item_metadata(index))


func _repaint(index: int) -> void:
	var key: String = paint_picker.get_item_metadata(index)
	model.repaint(key)
	card.current = null
	finishes.set_value("paint",ship.spec.id,key)
	if finishes.save(SeaPaint.PREFERENCES) != OK:
		message = "Paint applied for this session. Could not save your choice."
	queue_redraw()


func _preview(id: String) -> void:
	var framed := false
	if model:
		paint_picker.get_popup().hide()
		_preview_paint()
		if landmark and not (orbit.pivot + _origin()).is_equal_approx(_centre(landmark)):
			landmark = ""
		if landmark in landmarks:
			framed = orbit.goal == landmarks[landmark][2] and is_equal_approx(orbit.scale_to,_view_zoom(landmark))
		var scale_by := SeaSpec.of(id).length / ship.spec.length
		orbit.pivot *= scale_by
		orbit.pan *= scale_by
		model.hide()
	selected = id
	if recent.has(id):
		model = recent[id]
		recent.erase(id)
		ship = model.ship
	else:
		ship = docked(id)
		model = SeaModel.new(ship,true,_finished_in(id))
		add_child(model)
	orbit.fit_length(ship.spec.length)
	paint_picker.clear()
	var coats := SeaPaint.choices(id)
	for key: String in coats:
		var coat: Dictionary = coats[key]
		var label := str(coat.name)+("   ·   Default" if key==SeaPaint.STANDARD else "")
		paint_picker.add_icon_item(SeaPaint.swatch(coat),label)
		paint_picker.set_item_metadata(paint_picker.item_count-1,key)
	paint_picker.select(coats.keys().find(model.paint.key))
	recent[id] = model
	if recent.size() > 3:
		var oldest: String = recent.keys()[0]
		# Don't retain the armor of the entire fleet after browsing it.
		recent[oldest].ship.spec.armor = null
		recent[oldest].queue_free()
		recent.erase(oldest)
	shown.assign([model])
	start_angle = ship.train.duplicate()
	_train(1.0)
	if model.mask and ship.train != start_angle:
		model.inspect(0)
	var pop := views.get_popup()
	pop.clear()
	for site: String in landmarks:
		pop.add_item(landmarks[site][0])
	if landmark and not (landmark in landmarks or landmark in SeaOrbit.CLOSEUPS):
		landmark = "deck"
		framed = true
	if framed:
		_frame(landmark)
		orbit.step(0,true)
	elif landmark:
		orbit.pivot = _centre(landmark) - _origin()
		orbit.pan = orbit.pivot
	_mark()
	_options()
	_inspect(layer)


func _opponent() -> String:
	return rival_id if rival_id else SeaBattle.opponent(ship.spec.id)


func _fit_rival() -> void:
	if not ship:
		return
	var s := SeaSpec.of(_opponent())
	var name_text := ("Auto   ·   " if not rival_id else "") + s.full_name()
	var full := "%s   ·   %s  %s" % [name_text,s.role,SeaRegister.TIERS[s.tier]]
	enemy.tooltip_text = full + "\nChoose an opponent or match automatically."
	var font := enemy.get_theme_font("font")
	for label: String in [full,name_text,s.title]:
		if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x < enemy.size.x-76 or label == s.title:
			enemy.text = label
			break


func _options() -> void:
	var id := ship.spec.id
	var rival := SeaSpec.of(_opponent())
	enemy.icon = SeaColors.flag(rival.navy)
	_fit_rival()
	var heritage := SeaRegister.HERITAGE in [id,rival.id]
	mission.set_item_disabled(0,heritage)
	mission.select(1 if heritage else chosen_mission)
	var duel := mission.selected == 1
	fleet.disabled = duel or selected != id
	names[0] = _group(id,0)
	names[1] = _group(rival.id,1)
	seats.set_item_disabled(2,duel or OS.has_feature("web"))
	seats.set_item_disabled(3,OS.has_feature("web"))
	seats.select(0 if seats.is_item_disabled(chosen_seats) else chosen_seats)
	primary.text = ["BATTLE STATIONS","WATCH BATTLE","HOST CO-OP","HOST VERSUS"][seats.selected]
	message = String(SeaRegister.SPECIAL.get(id,""))
	if seats.selected >= 2:
		message += "   Friends join via Server Browser on port %d." % Net.DEFAULT_PORT
	queue_redraw()


func _start() -> void:
	if modal or primary.disabled:
		return
	var page := _page("Preparing battle",Vector2(498,154))
	(page.get_child(0).get_child(-1) as Button).text = "CANCEL"
	launching = UiKit.label("",17,UiKit.TEXT,560)
	page.add_child(launching)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size.y = 6
	progress.add_theme_stylebox_override("fill",UiKit.box(UiKit.ACCENT))
	page.add_child(progress)
	lineup = SeaBattle.division(ship.spec.id,mission.selected == 0,escorts.slice(0,2))
	lineup.append_array(SeaBattle.division(_opponent(),mission.selected == 0,escorts.slice(2)))
	progress.max_value = lineup.size()
	launching.text = "Assembling fleets"


## Hold resources until both teams spawn. Cancel also drops the pending
## request, so a late worker completion cannot start a battle.
func _assemble() -> void:
	var i := assembled.size()
	if i == lineup.size():
		launching = null
		dismiss()
		_deploy()
		return
	if preparing and preparing.id != lineup[i]:
		if not preparing.advance(false):
			return
		preparing = null
	var spec := SeaSpec.of(lineup[i])
	launching.text = "%d  /  %d     %s" % [i+1,lineup.size(),spec.full_name()]
	if not preparing:
		preparing = SeaExterior.Preview.new(spec,_finished_in(spec.id))
	if not preparing.advance(true):
		return
	assembled.append(preparing)
	preparing = null
	progress.value = i+1


func _deploy() -> void:
	var a := {"ship":ship.spec.id, "opponent":_opponent(),"escorts":",".join(escorts),"record-sea":true}
	var colors := {}
	for id: String in lineup:
		var key := _finished_in(id)
		if key != SeaPaint.STANDARD and SeaPaint.choices(id).has(key):
			colors[id] = key
	a.finishes = colors
	if mode.args.has("seed"):
		a.seed = mode.args.seed
	if mission.selected == 1:
		a.duel = true
	if seats.selected != 1:
		a.play = true
	if seats.selected >= 2:
		a.listen = true
	if seats.selected == 2:
		a.coop = true
	var result := mode.start_local(a)
	assembled.clear()
	if result != OK:
		message = "Could not open the LAN port. " + error_string(result)
		queue_redraw()


func _watch() -> void:
	if not mode.watch_last():
		message = "Replay missing, damaged or recorded with a different game or layout version."
		queue_redraw()


func _back() -> void:
	mode.get_parent().return_to_menu("")


func _fit_ship() -> void:
	orbit.preset(orbit.angles)


func _zoom(factor: float) -> void:
	orbit.dolly(factor,orbit.pivot)


func _centre(site: String) -> Vector3:
	return landmarks[site][1] if site in landmarks else SeaOrbit.center(ship.spec,site)


func _view_zoom(site: String) -> float:
	return clampf(landmarks[site][3],orbit.closest,.32) if site in landmarks else .31


func _frame(site: String) -> void:
	landmark = site
	orbit.preset(landmarks[site][2] if site in landmarks else SeaOrbit.CLOSEUPS[site])
	orbit.scale_to = _view_zoom(site)
	orbit.pivot = _centre(site)-_origin()


func _inspect(i: int) -> void:
	if display and layer == i and model == display.model:
		tabs[i].set_pressed_no_signal(true)
		model.show()
		return
	var category := display.category if display else -1
	if display and i in [0,5]:
		display.queue_free()
		display = null
	var before := _origin()
	layer = i
	probe = Vector3.INF
	if orbit.scale_to < 0.8:
		# Keep the same fitting under the cursor when revealing its steel.
		orbit.pan += before - _origin()
		orbit.pivot += before - _origin()
	mount = null
	hover = null
	for j: int in tabs.size():
		tabs[j].set_pressed_no_signal(i == j)
	var mask: int = SeaArmor.EXTERIOR | SeaArmor.INSIDE if i == 1 else int(LAYERS[i])
	if traverse < 1.0 and (mask or i == 5):
		_train(1.0)
	if model.mask != mask:
		model.inspect(mask,false)
	plating.visible = mask != 0
	paint_bar.visible = i == 0
	full_view.visible = i == 0
	batteries.visible = i == 4
	bearing_bar.visible = i in [0,4]
	card.visible = batteries.visible
	if mask or i == 4:
		if display:
			display.fit(model)
		else:
			display = SeaInspection.new(model)
			add_child(display)
		if mask:
			_isolate(isolated)
		else:
			var types := {}
			for m: SeaSpec.Mount in display.parts:
				types[int(m.type)] = true
			for type: int in 4:
				(batteries.get_child(type+1) as Button).disabled = not types.has(type)
			_filter(category if types.has(category) else -1)
			_show_selected.call_deferred()
	orbit.floor_angle = -1.5 if mask else 0.018
	orbit.drag = MOUSE_BUTTON_NONE
	canvas.visible = i != 5
	zoom_bar.visible = i != 5
	for j: int in SeaOrbit.CLOSEUPS.size()+1:
		zoom_bar.get_child(j).visible = not mask
	section.visible = i == 5
	model.visible = not section.visible
	for j: int in range(1, sources.get_child_count()):
		(sources.get_child(j) as Button).disabled = section.visible
	if section.visible:
		section.select_hull(ship)
		hover = null
		mount = null
	scene.dry_dock(model.mask != 0 or section.visible)
	_layout()


## Use the ship's actual traverse and elevation limits. The broadside
## pose is local to Port and remains aligned with the armor and section.
func _train(t: float) -> void:
	var framed: bool = (traverse < 1.0 and t >= 1.0 and landmark in landmarks
		and orbit.goal == landmarks[landmark][2] and (orbit.pivot+_origin()).is_equal_approx(_centre(landmark)))
	traverse = t
	var beam := PI*.5 if bearing.selected == 1 else -PI*.5
	for i: int in ship.spec.mounts.size():
		var m := ship.spec.mounts[i]
		var to := beam if bearing.selected and m.covers(beam) and not m.hidden else m.rest
		var old := start_angle[i]
		var travel := absf(angle_difference(old,to))
		if m.arc.y-m.arc.x < TAU-.00001:
			travel = absf(m.source_angle(old,m.arc)-m.source_angle(to,m.arc))
		ship.train[i] = m.train(old,to,TAU if t>=1.0 else travel*smoothstep(0,1,t))
		ship.raise_gun[i] = 0.0 if m.type==SeaSpec.Battery.TORPEDO else m.elevate(ship.train[i],0.0)
	model.animate(0,ship.pose,mode.elapsed,0)
	if t>=1.0:
		landmarks = SeaOrbit.landmarks(model)
		if framed and landmark in landmarks:
			orbit.pivot = _centre(landmark)-_origin()
			orbit.goal = landmarks[landmark][2]


func _filter(category: int) -> void:
	display.filter(category)
	card.use(display)
	for i: int in batteries.get_child_count():
		(batteries.get_child(i) as Button).set_pressed_no_signal(i == category+1)


func _show_mount() -> void:
	if modal or not card.current or card.current.hidden or selected!=ship.spec.id:
		return
	display.select(card.current)
	display.pinned = true
	var page := _page(ship.spec.title+"   /   Armament",Vector2(1070,692))
	card.move_to(page,true)


func _locate_mount() -> void:
	var m := card.current
	if modal:
		dismiss()
	display.select(m)
	display.pinned = true
	if m.type == SeaSpec.Battery.TORPEDO and not m.hidden:
		_frame("tube%d" % (ship.spec.mounts.find(m)-ship.spec.torpedo_start+1))
		return
	landmark = ""
	var site := display.parts[m].transform
	var side := signf(m.pos.x) if absf(m.pos.x)>1.0 else signf(orbit.direction().x)
	orbit.preset(Vector2(side*1.91,.72))
	orbit.pivot = site*card.bounds.get_center()-_origin()
	orbit.scale_to = clampf(card.bounds.size.length()*1.47/ship.spec.length,orbit.closest,.24)


func _isolate(enabled: bool) -> void:
	isolated = enabled
	display.dirty = true
	model.cutaway.visible = enabled
	model.bare.visible = not enabled
	opacity.editable = not enabled
	(plating.get_child(-1) as Label).text = "100%" if enabled else "%d%%" % int(opacity.value)
	(plating.get_child(0) as Button).set_pressed_no_signal(not enabled)
	(plating.get_child(1) as Button).set_pressed_no_signal(enabled)


func _origin() -> Vector3:
	return Vector3.UP * ship.spec.freeboard * (0.81 if LAYERS[layer] else 1.76)


func _process(dt: float) -> void:
	if ship == null or size.y < 1.0:
		return
	if launching:
		_assemble()
		return
	_prepare()
	if section.visible:
		return
	if paint_picker.get_popup().visible:
		_preview_paint()
	var reduced := UiMotion.reduced()
	if expanded:
		if paint_picker.get_popup().visible or bearing.get_popup().visible or views.get_popup().visible:
			last_input = Time.get_ticks_msec()
		var idle := Time.get_ticks_msec()-last_input
		modulate.a = 1.0-smoothstep(2600,2900,idle)
	border = move_toward(border,0.0 if expanded else 1.0,1.0 if reduced else dt*5.0)
	var area := _window(smoothstep(0,1,border))
	var spec := ship.spec
	var reach := Vector3(spec.beam*0.61,spec.length*0.22,spec.length*0.52)
	orbit.pivot = orbit.pivot.clamp(-reach,reach)
	if not model.mask:
		orbit.pivot.y = maxf(1.0-_origin().y,orbit.pivot.y)
	orbit.step(dt,reduced)
	var dir := orbit.direction()
	var heading := orbit.angles.x
	# Keep the bow in frame on wide displays and in steep end-on views.
	var vertical := absf(cos(heading)*dir.y)*0.97 + 0.23
	var fit := maxf(2.32 * size.y / area.size.x,2.1*size.y/area.size.y*vertical)
	var metres := orbit.zoom * spec.length * maxf(1.18,fit)
	# Let the hull ride at anchor in the wide shot. Settle the roll in
	# close-ups and follow the picked deck point without tilting the horizon.
	if layer == 0 and not reduced:
		ship.update_pose(mode.elapsed)
		ship.pose.basis = Basis.IDENTITY.slerp(ship.pose.basis,smoothstep(.18,.45,orbit.zoom))
	else:
		ship.pose = Transform3D.IDENTITY
	var at := ship.pose * (orbit.pan + _origin())
	camera.fov = 28.0
	camera.h_offset = -metres * (0.2493 * area.position.x / size.y + 0.03 * sin(2.0*heading))
	camera.v_offset = 0.4986 * metres * (area.get_center().y / size.y - 0.5)
	camera.look_at_from_position(at + dir*metres,at)
	if model.mask == 0:
		scene.animate(Vector3.ZERO,shown,mode.elapsed)
	if traverse < 1.0:
		_train(1.0 if reduced else minf(1.0,traverse+dt/.72))
		if layer == 4:
			display.train()
	else:
		model.animate(dt,ship.pose,mode.elapsed,metres)
	ratio.text = "%.1f×" % (1.0/orbit.zoom)
	if display and (not isolated or layer == 4):
		var vp := get_viewport()
		var density := clampf(vp.get_stretch_transform().y.y * vp.scaling_3d_scale,1,1.6)
		display.sync(camera,Vector2i((size*density).round()),density)
	_hover()
	queue_redraw()


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		if modal:
			dismiss()
		elif expanded:
			_expand()
		elif display and display.pinned:
			display.pinned = false
			display.select(null)
		elif search.has_focus():
			search.release_focus()
		else:
			_back()
	elif modal:
		return
	elif e.is_action_pressed("ui_up",true) or e.is_action_pressed("ui_down",true):
		_browse(-1 if e.is_action_pressed("ui_up",true) else 1)
	elif not section.visible and (e.is_action_pressed("ui_home") or Keys.action_for(e,["cam_zoom_in","cam_zoom_out"]) != "") and e.is_pressed():
		if e.is_action_pressed("ui_home"):
			orbit.preset(SeaOrbit.HOME)
		else:
			_zoom(0.8 if Keys.action_for(e,["cam_zoom_in"]) != "" else 1.25)
	else:
		return
	get_viewport().set_input_as_handled()


func _browse(delta: int) -> void:
	if buttons.is_empty():
		return
	var ids := buttons.keys()
	var id: String = ids[clampi(ids.find(selected)+delta,0,ids.size()-1)]
	scroll.ensure_control_visible(buttons[id])
	_request(id)


func _navigate(e: InputEvent) -> void:
	if modal or not (e is InputEventMouse or e is InputEventGesture):
		return
	if e is InputEventMouseButton and e.pressed:
		search.release_focus()
	var at: Vector2 = canvas.position + e.position
	mouse = at
	if layer == 4:
		display.click(e,at,size)
	var distance := camera.position.distance_to(model.transform*(orbit.pan + _origin()))
	orbit.input(e,camera,0.4986*distance/size.y,_anchor.bind(at))
	canvas.mouse_default_cursor_shape = Control.CURSOR_MOVE if orbit.drag else Control.CURSOR_ARROW


## Guns, rangefinders and floats can reach far beyond the armor.
## Only a ray in empty space uses the centerline or deck plane.
func _anchor(at: Vector2) -> Vector3:
	var from := camera.project_ray_origin(at)
	var dir := camera.project_ray_normal(at)
	var local := model.transform.affine_inverse()
	var s := ship.spec
	var hits := s.hull().trace(s,local*from,local.basis*dir,ship.train,model.mask if model.mask else SeaArmor.EXTERIOR | SeaArmor.INSIDE)
	var t := INF if hits.is_empty() else hits[0].t
	if not model.mask:
		for base: Node3D in model.mount_nodes:
			for part: MeshInstance3D in base.get_children():
				t = SeaInspection.depth(part.mesh,part.global_transform,from,dir,t)
		for part: Node in model.detailed.get_children():
			if part is MeshInstance3D and part.mesh.resource_name in ["@scouts","@station","@equipment","@search"]:
				t = SeaInspection.depth(part.mesh,part.global_transform,from,dir,t)
		t = SeaInspection.depth(model.art.parts["@tops"],model.transform,from,dir,t)
		for site: Dictionary in s.layout.aa:
			if site.parent < 0:
				var frame := model.transform * SeaExterior.light_site(site)
				t = SeaInspection.depth(model.art.parts[site.model],frame,from,dir,t)
	from = local*from
	dir = local.basis*dir
	if not is_finite(t):
		t = (local*camera.position).distance_to(orbit.pan + _origin())
		# In close-ups, empty space between fittings should stay at the
		# current inspection depth. Never zoom through to the far deck.
		if orbit.zoom>.18:
			if absf(dir.y)>absf(dir.x) and absf(dir.y)>0.4:
				t = (s.freeboard-from.y)/dir.y
			elif absf(dir.x)>0.25:
				t = -from.x/dir.x
	return from + dir*t - _origin()


func _hover() -> void:
	mount = null
	var active := not (orbit.drag or modal or orbit.moving()) and canvas.get_rect().has_point(mouse)
	if layer == 4:
		display.hover(mouse if active else Vector2.INF,size)
		mount = display.selected
		if mount:
			hot = camera.unproject_position(display.parts[mount].position)
		canvas.mouse_default_cursor_shape = Control.CURSOR_MOVE if orbit.drag else (Control.CURSOR_POINTING_HAND if mount and active else Control.CURSOR_ARROW)
		return
	if not model.steel:
		return
	var previous := hover
	hover = null
	var s := ship.spec
	var at := Vector3.INF
	if active:
		var local := model.transform.affine_inverse()
		var ray := local * camera.project_ray_origin(mouse)
		var direction := local.basis * camera.project_ray_normal(mouse)
		var hits := s.hull().trace(s,ray,direction,ship.train,model.mask)
		if not hits.is_empty():
			hover = hits.front()
			at = ray + direction*hover.t
			if hover.plate.mount >= 0:
				mount = s.mounts[hover.plate.mount]
	if probe == at and (not hover or previous and previous.plate == hover.plate):
		return
	probe = at
	if hover:
		var p := hover.plate
		var n := model.mount_nodes[p.mount].basis*p.normal if p.group == SeaArmor.GUNS else p.normal
		model.steel.set_shader_parameter("probe",probe)
		model.steel.set_shader_parameter("facing",n)
		model.steel.set_shader_parameter("rating",Vector2(p.group,p.mm))
	else:
		model.steel.set_shader_parameter("rating",-Vector2.ONE)
	if not isolated:
		display.render_target_update_mode = SubViewport.UPDATE_ONCE


static func shade(ci: CanvasItem, x: float, width: float, y: float, depth: float) -> void:
	var fade := UiKit.fa(INK, 0)
	ci.draw_polygon([Vector2(x,y),Vector2(x+width,y),Vector2(x+width,y+depth),Vector2(x,y+depth)], [INK, INK, fade, fade])


func _draw() -> void:
	if ship == null:
		return
	var s := ship.spec
	if expanded:
		shade(self,0,size.x,0,138)
		shade(self,0,size.x,size.y,-112)
		draw_texture_rect(SeaColors.flag(s.navy),Rect2(28,26,64,37),false)
		UiKit.caps_at(self,Vector2(107,33),"%s   /   %d" % [s.role_text(),s.year],13,UiKit.ACCENT)
		UiKit.text_f(self,UiKit.cond(740,1),Vector2(107,62),s.full_name().to_upper(),27,UiKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,paint_bar.position.x-128)
		UiKit.text(self,Vector2(28,size.y-35),"Drag to orbit    ·    Scroll to zoom    ·    Double-click to focus    ·    ↑ ↓ Change ship",14,UiKit.TEXT)
		return
	if layer == 4:
		_sector()
		draw_texture_rect(display.get_texture(),Rect2(Vector2.ZERO,size),false)
	elif display and not isolated:
		draw_rect(Rect2(Vector2.ZERO,size),UiKit.fa(INK,opacity.value*0.003))
		draw_texture_rect(display.get_texture(),Rect2(Vector2.ZERO,size),false,Color(1,1,1,opacity.value*0.01))
	draw_rect(Rect2(0,0,LIST_WIDTH,size.y), INK)
	draw_line(Vector2(LIST_WIDTH,0), Vector2(LIST_WIDTH,size.y), UiKit.RULE2)
	var x := LIST_WIDTH + 28
	var width := size.x - x - 28
	draw_rect(Rect2(LIST_WIDTH,0,size.x-LIST_WIDTH,64),INK)
	shade(self,LIST_WIDTH,size.x-LIST_WIDTH,64,195)
	draw_rect(Rect2(LIST_WIDTH,size.y-140,size.x-LIST_WIDTH,140),INK)
	shade(self,LIST_WIDTH,size.x-LIST_WIDTH,size.y-140,-91)
	draw_texture_rect(SeaColors.flag(s.navy),Rect2(x,26,84,49),false)
	UiKit.caps_at(self,Vector2(x+100,34),"%s   /   %s   /   %d   /   Tier %s" % [
		SeaRegister.NAVIES[s.navy],s.role_text(),s.year,SeaRegister.TIERS[s.tier]],14,UiKit.ACCENT,false)
	var title := s.full_name().to_upper()
	var face := UiKit.cond(740,1)
	var title_px := face.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,37).x
	var fs := mini(37,int(37*(width-556)/maxf(1,title_px)))
	UiKit.text_f(self,face,Vector2(x+99,74),title,fs,UiKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,-1,false)
	var p := Vector2(size.x-446,37)
	for r: Array in [["Battery · mm","%d × %s" % [s.barrel_count(),s.caliber]],["Belt","%d mm" % s.belt],["Speed","%s kn" % s.speed],["Hit points",UiKit.fmt_num(s.hp)]]:
		UiKit.caps_at(self,p,r[0],13,GRAY,false)
		UiKit.text_f(self,UiKit.mono(550),p+Vector2(0,28),r[1],18,UiKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,-1,false)
		draw_line(p-Vector2(14,11),p+Vector2(-14,32),UiKit.RULE2)
		p.x += 111
	if selected != s.id and Time.get_ticks_msec()-pending_at >= 90:
		UiKit.caps_at(self,Vector2(x,97),"Loading   /   " + SeaSpec.of(selected).full_name(),14,UiKit.ACCENT,false)
	else:
		UiKit.text(self,Vector2(x,97),"%s class    ·    %.1f m long    /    %.1f m beam" % [s.family,s.length,s.beam],14,GRAY)
	_legend(x)
	var y := size.y-118.0
	for side: int in 2:
		var color := UiKit.INTEL if side == 0 else UiKit.BAD
		var left := x if side == 0 else x + width*0.5 + 14
		var key := "YOUR FLEET" if side == 0 else "ENEMY"
		var dx := UiKit.caps_at(self,Vector2(left,y),key,13,color,false) + 15
		var room := width*0.5 - dx - 18
		var fs_names := mini(15,int(15 * room / maxf(1,UiKit.caps_w(names[side],15))))
		UiKit.caps_at(self,Vector2(left+dx,y),names[side],fs_names,UiKit.TEXT,false)
	draw_line(Vector2(x,y+12),Vector2(x+width,y+12),UiKit.RULE2)
	for pair: Array in [[mission,"Battle"],[enemy,"Enemy flagship"],[seats,"Play mode"]]:
		UiKit.caps_at(self,Vector2(x+pair[0].position.x,size.y-80),pair[1],13,GRAY,false)
	if message != "":
		UiKit.text(self,Vector2(x,size.y-146),message,14,UiKit.WARN)
	if hover:
		_hint()


func _group(id: String, team: int) -> String:
	var crews := PackedStringArray()
	for key: String in SeaBattle.division(id, mission.selected == 0,escorts.slice(team*2,team*2+2)):
		crews.append(SeaSpec.of(key).title)
	return "   /   ".join(crews)


static func panel_page(shade_box: ColorRect, title: String, frame: Vector2, close: Callable) -> VBoxContainer:
	shade_box.color = UiKit.fa(INK,0.7)
	shade_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",UiKit.frame(INK,20))
	shade_box.add_child(panel)
	UiKit.fit_center(panel,frame)
	var page := VBoxContainer.new()
	panel.add_child(page)
	page.add_theme_constant_override("separation",10)
	var top := HBoxContainer.new()
	page.add_child(top)
	var text := UiKit.caps(title,21,UiKit.ACCENT)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(text)
	_button(top,"Close",close,72)
	return page


func dismiss() -> void:
	if card.expanded:
		card.move_to(list,false)
	if launching:
		launching = null
		assembled.clear()
	modal.hide()
	modal.queue_free()
	modal = null


func _page(title: String, frame: Vector2) -> VBoxContainer:
	search.release_focus()
	modal = ColorRect.new()
	add_child(modal)
	return panel_page(modal,title,frame,dismiss)


func _fleet_editor() -> void:
	var page := _page("Fleets   /   Select escorts",Vector2(620,328))
	var body := HBoxContainer.new()
	page.add_child(body)
	body.add_theme_constant_override("separation",24)
	for team: int in 2:
		var lead := ship.spec if team == 0 else SeaSpec.of(_opponent())
		var column := VBoxContainer.new()
		body.add_child(column)
		column.add_child(UiKit.header("Your flagship" if team == 0 else "Enemy flagship"))
		column.add_child(UiKit.label("%s  ·  %s" % [lead.full_name(),SeaRegister.TIERS[lead.tier]],18,UiKit.INTEL if team == 0 else UiKit.BAD,600))
		var group := SeaBattle.division(lead.id,true)
		for i: int in range(1,group.size()):
			var spec := SeaSpec.of(group[i])
			var slot := team*2+i-1
			column.add_child(UiKit.spacer(10))
			column.add_child(UiKit.caps("%s  ·  %s" % [SeaRegister.NAVIES[spec.navy],
				"Cruiser" if spec.category()==SeaRegister.CA else SeaRegister.ROLES[spec.role]],14,GRAY))
			var pick := _select(column,["Auto  %s    ·    %s" % [SeaRegister.TIERS[spec.tier],spec.title]],264)
			pick.set_item_metadata(0,"")
			for id: String in SeaRegister.SHIPS:
				var s := SeaSpec.of(id)
				if s.category()!=spec.category() or s.navy!=spec.navy or (roster.selected==0 and id in SeaRegister.SPECIAL):
					continue
				pick.add_item("%s   %s   ·   %s" % [s.role, SeaRegister.TIERS[s.tier],s.title])
				pick.set_item_metadata(-1,id)
				if id == escorts[slot]:
					pick.select(pick.item_count-1)
			pick.item_selected.connect(func(index: int) -> void:
				escorts[slot] = pick.get_item_metadata(index)
				_options())
	page.add_child(UiKit.label("One ship per role. The numerals show each ship’s tier.",14,GRAY))


func _legend(x: float) -> void:
	if section.visible:
		UiKit.text(self,Vector2(x,179),"Drag along the ship or scroll in 1 m steps. Room outlines are illustrative.",14,UiKit.TEXT)
		return
	var tips := "Drag to orbit    ·    Shift-drag to pan    ·    Scroll to zoom    ·    Double-click to focus"
	if zoom_bar.position.x-x < 546:
		tips = "Drag · Orbit    Shift · Pan    Scroll · Zoom    Double-click · Focus"
	if zoom_bar.position.x-x < 397:
		tips = "Drag to orbit   ·   Scroll to zoom"
	UiKit.text(self,Vector2(x,size.y-174),tips,14,UiKit.TEXT)
	if layer == 0:
		return
	var legend: Array = []
	match layer:
		1,2:
			for mm: int in [0,30,75,150,300]:
				legend.append([SeaColors.armor(mm),["1–29","30–74","75–149","150–299","300+ mm"][legend.size()]])
		3:
			legend = [[UiKit.BAD,"Magazines"],[UiKit.ACCENT,"Boilers"],[UiKit.INTEL,"Engines / rudder"]]
		4:
			var tip := "Hover a weapon   ·   Click to pin   ·   Drag preview to rotate"
			if display.pinned:
				tip = "Pinned   ·   Click another weapon to switch   ·   Esc to unpin"
			elif not ship.spec.unplaced.is_empty():
				tip = "Hover to inspect   ·   Click to pin   ·   Extra AA in Ship data"
			if bearing_bar.get_rect().end.x + 42 + UiKit.font(500).get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x > size.x:
				tip = "Pinned   ·   Esc to unpin" if display.pinned else "Hover to inspect   ·   Click to pin"
			UiKit.text_f(self,UiKit.font(500),Vector2(x,181),tip,14,UiKit.TEXT,HORIZONTAL_ALIGNMENT_RIGHT,size.x-x-28)
			return
	for item: Array in legend:
		draw_rect(Rect2(x,171,11,11),item[0])
		x += UiKit.caps_at(self,Vector2(x+18,182),item[1],13) + 36
	var help := "Illustrative rooms" if layer == 3 else "Hover to inspect"
	UiKit.text(self,Vector2(x,182),help,14,UiKit.TEXT)



func _sector() -> void:
	if not mount or mount.type == SeaSpec.Battery.AA or orbit.zoom<.18:
		return
	var origin := display.parts[mount].position
	if camera.is_position_behind(origin):
		return
	var color := UiKit.fa(SeaInspection.hue(mount.type),smoothstep(.18,.32,orbit.zoom))
	var arcs := PackedVector2Array()
	for seg: Vector2 in mount.sectors:
		var start := mount.rest - seg.y
		var end := mount.rest - seg.x
		if end - start >= TAU - 0.001:
			arcs.append(Vector2(start,start+PI))
			start += PI
		arcs.append(Vector2(start,end))
	if arcs.is_empty():
		for side: int in [-1,1]:
			if mount.pos.x * side <= 0.01:
				arcs.append(Vector2(mount.low,mount.high) * side)
	for seg: Vector2 in arcs:
		var points := PackedVector2Array([hot])
		for i: int in 64:
			var dir := Vector3.FORWARD.rotated(Vector3.UP,lerpf(seg.x,seg.y,i/63.0))
			var p := origin + minf(0.31 * ship.spec.length,camera.position.distance_to(origin)*0.48) * dir
			if camera.is_position_behind(p):
				return
			points.append(camera.unproject_position(p))
		if orbit.angles.y > 0.09:
			draw_colored_polygon(points,UiKit.fa(color,.09*color.a))
		points.append(hot)
		draw_polyline(points,color,1.5,true)


static func _battery_type(m: SeaSpec.Mount) -> String:
	if m.type == SeaSpec.Battery.AA and m.mm == 178:
		return "UP projector"
	return ["Main","Secondary","Torpedoes","Light AA"][m.type]


func _hint() -> void:
	var lines := PackedStringArray()
	var plate := hover.plate
	if plate.mm > 0:
		var layer_name := "Layer %d   ·   " % (plate.code >> 16) if plate.tag != "" else ""
		lines.append("%s%d° from normal" % [layer_name,roundi(hover.angle)])
	if mount:
		var type := _battery_type(mount)
		lines.append("%s   ·   %d × %s mm" % [type,mount.barrels,String.num(mount.mm,2)])
		if mount.type != SeaSpec.Battery.AA:
			lines.append("%d° – %d° off bow   ·   %s s" % [roundi(rad_to_deg(mount.low)),roundi(rad_to_deg(mount.high)),mount.reload])
		lines.append("Mount %d" % mount.number)
		if mount.source_note:
			lines.append(mount.source_note)
		lines.append("X %.4f   Y %.4f   Z %.4f m" % [mount.pos.x,mount.pos.y,mount.pos.z])
	var w := UiKit.caps_w(plate.title,15)+124
	for line: String in lines:
		w = maxf(w,28+UiKit.mono().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)
	var rect := Rect2(mouse + Vector2(26,38),Vector2(w,40+lines.size()*21))
	if rect.end.y > size.y-142:
		rect.position.y = mouse.y-rect.size.y-38
	if rect.end.x > size.x-14:
		rect.position.x = mouse.x-rect.size.x-26
	var end := mouse.clamp(rect.position,rect.end)
	draw_line(mouse,end,INK,3.0,true)
	draw_line(mouse,end,UiKit.TEXT,1.0,true)
	draw_rect(Rect2(mouse-Vector2.ONE*4,Vector2.ONE*8),INK)
	draw_rect(Rect2(mouse-Vector2.ONE*2,Vector2.ONE*4),UiKit.TEXT)
	draw_style_box(UiKit.frame(INK,8),rect)
	var pad := rect.position + Vector2(14,25)
	draw_rect(Rect2(pad+Vector2(0,-10),Vector2(10,10)),SeaColors.plate(plate))
	UiKit.caps_at(self,pad+Vector2(18,0),plate.title,15,UiKit.TEXT,false)
	if plate.mm > 0:
		UiKit.text_f(self,UiKit.mono(650),pad,"%d mm" % plate.mm,16,UiKit.ACCENT,HORIZONTAL_ALIGNMENT_RIGHT,w-28,false)
	for i: int in lines.size():
		UiKit.mono_at(self,pad+Vector2(0,23+i*21),lines[i],13,GRAY,false)


func _layout_data(page: VBoxContainer, s: SeaSpec) -> void:
	page.add_child(UiKit.header("Armor layout"))
	if s.layout.hull_year != s.year:
		page.add_child(UiKit.label("%d hull plan with %d equipment" % [s.layout.hull_year,s.year],13,UiKit.ACCENT))
	var fixed := 0
	var rotating := 0
	for p: SeaArmor.Plate in s.hull().fixed:
		fixed += int(p.mm > 0)
	for group: Array in s.hull().turrets:
		for p: SeaArmor.Plate in group:
			rotating += int(p.mm > 0)
	page.add_child(UiKit.label("%s fixed   ·   %s rotating   ·   rated armor panels" % [UiKit.fmt_num(fixed),UiKit.fmt_num(rotating)]))
	page.add_child(UiKit.label("Some secondary mounts have no rated armor.",13,GRAY))
	var notes := {
		"kongo": "Two 127 mm positions are approximate, based on Satō’s 1944 plan.",
		"gneisenau": "Wartime 283 mm triples on a longer hull plan.",
		"z_23": "Wartime 150 mm guns from Z-39 on Z-23’s own stations.",
		"oktyabrskaya_revolutsiya": "Late 1941 fit with ten 120 mm casemates and two 76 mm twins aft.",
		"mutsu": "The single funnel and sealed torpedo ports reflect the wartime fit.",
	}
	if notes.has(s.id):
		page.add_child(UiKit.label(notes[s.id],13,UiKit.ACCENT))
	if s.family == "Myōkō":
		page.add_child(UiKit.label("Atago supplies the wartime four-tube launchers on Myōkō stations.",13,UiKit.ACCENT))
	var shared := 0
	var changed := 0
	for aa: Dictionary in s.layout.aa:
		shared += int(aa.has("donor"))
		changed += int(aa.has("swap"))
	if shared or changed:
		page.add_child(UiKit.label("Light AA   ·   %d sister-ship sites   ·   %d weapon substitutions" % [shared,changed],13,UiKit.ACCENT))


func _details() -> void:
	var s := ship.spec
	var frame := _page(s.full_name() + "   /   Ship data", Vector2(660,616))
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	UiKit.scroll_content(frame,page)
	page.add_child(UiKit.header("%s class   ·   %d fit   ·   Tier %s" % [s.family,s.year,SeaRegister.TIERS[s.tier]]))
	page.add_child(UiKit.label("Paint   ·   " + str(model.paint.fit.name),14,UiKit.INTEL))
	page.add_child(UiKit.label("%.1f m length    %.1f m beam    %.1f m draft    %s HP" % [s.length,s.beam,s.draft,UiKit.fmt_num(s.hp)]))
	page.add_child(UiKit.label("%s kn    %d m turn    %.1f s rudder    %.2f km detection" % [s.speed,s.radius,s.shift,s.detect*0.001]))
	page.add_child(UiKit.label("%d mm belt    %d mm ends    %d mm outer deck    %d%% torpedo protection" % [s.belt,s.ends,s.deck,roundi(s.tds*100)]))
	var planes: Dictionary[String,int] = {}
	for row: Array in model.art.plan.gear:
		if SeaScout.NAMES.has(row[0]):
			var aircraft: String = SeaScout.NAMES[row[0]]
			planes[aircraft] = planes.get(aircraft,0)+1
	for aircraft: String in planes:
		page.add_child(UiKit.label("On deck   ·   %d × %s   ·   Visual only" % [planes[aircraft],aircraft],13,GRAY))
	_layout_data(page,s)
	page.add_child(UiKit.header("Main battery"))
	page.add_child(UiKit.label("%d × %d mm   [%s]     %.2f km    %.1f s reload    %.1f s to turn 180°" % [s.barrel_count(),s.caliber,s.gun_text(),s.reach * 0.001,s.reload, PI/s.traverse]))
	page.add_child(UiKit.label("%d × %d m spread at 12 km    %.2f sigma    %s kg reference shell" % [s.dispersion12.x,s.dispersion12.y,s.sigma,s.mass_kg]))
	for shell: SeaSpec.Shell in s.shells:
		var detail := "  ·  %.0f%% fire" % (shell.chance*100) if shell.kind == SeaSpec.HE else ("  ·  %d°–%d° ricochet" % [shell.glance,shell.bounce])
		page.add_child(UiKit.mono_label("%s  %d damage   %d m/s   %d mm at 12 km%s" % [shell.kind,shell.damage,shell.velocity,shell.pen12,detail],13,UiKit.INTEL))
	page.add_child(UiKit.header("Other mounts"))
	var grouped := {}
	for m: SeaSpec.Mount in s.mounts + model.aa:
		if m.type != SeaSpec.Battery.MAIN:
			var label := "%s   ·   %d × %s mm" % [_battery_type(m),m.barrels,String.num(m.mm,2)]
			if m.hidden:
				label += "   ·   Fixed internal tube"
			grouped[label] = int(grouped.get(label,0)) + 1
	for key: String in grouped:
		page.add_child(UiKit.mono_label("%2d mounts    %s" % [grouped[key],key],13,GRAY))
	for pair: Vector2i in s.unplaced:
		page.add_child(UiKit.mono_label("%2d mounts    Light AA   ·   %d × %d mm   ·   Inventory only" % [s.unplaced[pair],pair.y,pair.x],13,UiKit.WARN))
	if not s.unplaced.is_empty():
		page.add_child(UiKit.label("These AA guns have no verified position and are omitted in 3D.",13,UiKit.WARN))
	if s.secondary_count > 0:
		page.add_child(UiKit.label("Secondary range   %.1f km" % (s.secondary_range*0.001)))
	if not s.torpedo.is_empty():
		page.add_child(UiKit.label("Torpedoes   %d kn   %.1f km   %d damage   %.1f s reload" % s.torpedo.slice(2,6)))
	if SeaRegister.SPECIAL.has(s.id):
		page.add_child(UiKit.label(SeaRegister.SPECIAL[s.id],14,UiKit.WARN))
	page.add_child(UiKit.label("Room outlines are illustrative. Light AA and depth charges are visual only.",13,GRAY))
	var refs := HBoxContainer.new()
	frame.add_child(refs)
	_button(refs,"Historical record",func() -> void: OS.shell_open(SeaRegister.HISTORY.get(s.id,SeaRegister.HISTORY[s.family])))
