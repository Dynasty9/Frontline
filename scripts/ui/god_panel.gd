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
## The card by the cursor: what the pick is, its figures, and whether it can
## go there (the Field Manual's page for it, cut down).
var _tip: PanelContainer
var _tip_name: Label
var _tip_side: Label
var _tip_sub: Label
var _tip_stats: GridContainer
var _tip_foot: Label
var _tip_of := ""
## The pick itself, lit and turning slowly at the top of the card (a stage of
## its own, as the Field Manual's turntable), drawn only while the card shows.
var _tip_view: SubViewport
var _tip_svc: SubViewportContainer
var _tip_turn: Node3D
var _tip_cam: Camera3D
const VIEW_H := 130.0
## The Field Manual's pages, by what god mode calls them ("squad/rifle_squad"):
## built once, the first time a pick needs one.
static var _pages := {}
## The most figures the card shows.
const TIP_ROWS := 5
const TIP_W := 250.0


func _ready() -> void:
	layer = 6
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var vb := _build_sheet()
	_build_head(vb)
	_build_list(vb)
	_build_pick(vb)
	_build_weather(vb)
	_build_side_buttons(vb)
	_build_controls(vb)
	_make_tip()
	god.changed.connect(_sync)
	_sync()


## The sheet down the right. Returns the column everything goes in.
func _build_sheet() -> VBoxContainer:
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
	return vb


## The title: GOD MODE, and whether the battle is held (PAUSED) or goes on
## (LIVE); then which side's units are listed, and of what kind.
func _build_head(vb: VBoxContainer) -> void:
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


## The scrolling list of units, with a hairline under it, so a row cut off by
## its edge reads as more to scroll, not as one under the pick's name.
func _build_list(vb: VBoxContainer) -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	var under := Control.new()
	under.custom_minimum_size = Vector2(0, 9)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	under.draw.connect(func() -> void: UiKit.rule(under, Vector2(0, 4.5), Vector2(under.size.x, 4.5)))
	vb.add_child(under)


## The pick: its name and heading, what it is, or why it can't go there.
func _build_pick(vb: VBoxContainer) -> void:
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


## The battle's weather, everyone's (the host's: World.set_mood).
func _build_weather(vb: VBoxContainer) -> void:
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


## The side's own: everything researched, supply in its FOBs.
func _build_side_buttons(vb: VBoxContainer) -> void:
	var side_row := HBoxContainer.new()
	side_row.add_theme_constant_override("separation", 6)
	var res := UiKit.button("Research all", "secondary", 0.0, 26.0)
	res.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res.tooltip_text = "Every step of this side's doctrine tree, done at once (console: research all)."
	res.pressed.connect(func() -> void: god.research_all())
	side_row.add_child(res)
	var sup := UiKit.button("+%d supply" % GodOrders.SUPPLY_DEFAULT, "secondary", 0.0, 26.0)
	sup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sup.tooltip_text = "Shared out among this side's FOBs (console: supply AMOUNT)."
	sup.pressed.connect(func() -> void: god.supply_side())
	side_row.add_child(sup)
	vb.add_child(side_row)


## Pause and close, and the keys.
func _build_controls(vb: VBoxContainer) -> void:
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
	vb.add_child(UiKit.mono_label("CLICK place   R-CLICK / %s remove\nDRAG walls, wire, trenches in a line\n%s / SHIFT+WHEEL turn   %s side   ESC drop" % [
		Keys.label("god_remove").to_upper(), Keys.label("god_turn").to_upper(), Keys.label("god_side").to_upper()], 10, UiKit.FAINT))


## The list for the side and kind chosen, under a heading for each group.
func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_btns.clear()
	# each group together, in the order the groups are listed above
	var keys := GodMode.catalog(god.team, god.cat)
	var order := GROUPS.keys()
	var sorted_keys := []
	for g: Variant in [""] + order:
		for k: Variant in keys:
			if GodMode.group_of(god.cat, k) == g or (g == "" and not GodMode.group_of(god.cat, k) in order):
				sorted_keys.append(k)
	var group := "-"
	for k: Variant in sorted_keys:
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
		var pg := page_of(god.cat, k)
		b.tooltip_text = "\n".join([String(pg.get("sub", "")), String(GodMode.def_of(god.cat, k).get("desc", ""))]).strip_edges()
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
	for k: Variant in _btns:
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
	_fill_tip()
	_status.text = "PAUSED" if god.held() else "LIVE"
	_pause.text = "RESUME" if god.held() else "PAUSE"
	# (a battle with others in it never stops for one player)
	_pause.disabled = god.world.director == null or not god.world.director.can_control_time()
	_pause.tooltip_text = "" if not _pause.disabled else "Only a battle you're playing alone can be paused."



# --- the card by the cursor ---------------------------------------------------------------------

## The Field Manual's page for a pick ({} if it has none).
static func page_of(kind: String, k: String) -> Dictionary:
	if _pages.is_empty():
		for e: Dictionary in FieldManual.build_entries():
			var c := String(e.cat)
			var as_kind := "vehicle"
			match c:
				"infantry":
					as_kind = "soldier"
				"squads":
					as_kind = "squad"
				"bases", "defences":
					as_kind = "building"
				"weapons", "support", "cover", "drills", "upgrades", "model":
					continue
			_pages["%s/%s" % [as_kind, String(e.key)]] = e
	return _pages.get("%s/%s" % [kind, k], {})


func _make_tip() -> void:
	_tip = PanelContainer.new()
	_tip.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 9.0))
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	root.add_child(_tip)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.custom_minimum_size = Vector2(TIP_W, 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_child(vb)
	_make_tip_view(vb)
	_tip_name = UiKit.caps("", 13, UiKit.ACCENT, 600, 1)
	vb.add_child(_tip_name)
	_tip_side = UiKit.caps("", 10, UiKit.DIM)
	vb.add_child(_tip_side)
	_tip_sub = UiKit.mono_label("", 11, UiKit.TEXT)
	_tip_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_tip_sub)
	_tip_stats = GridContainer.new()
	_tip_stats.columns = 2
	_tip_stats.add_theme_constant_override("h_separation", 10)
	_tip_stats.add_theme_constant_override("v_separation", 1)
	_tip_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_tip_stats)
	_tip_foot = UiKit.mono_label("", 10, UiKit.FAINT)
	_tip_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_tip_foot)


## Fills the card for the pick (its figures only when the pick changes; its
## heading, and whether it can go there, every time).
func _fill_tip() -> void:
	if god.key == "":
		_tip.visible = false
		return
	var of := "%s/%s/%d" % [god.cat, god.key, god.team]
	if of != _tip_of:
		_tip_of = of
		var pg := page_of(god.cat, god.key)
		_tip_name.text = GodMode.label_of(god.cat, god.key).to_upper()
		var role := String(pg.get("role", ""))
		_tip_side.text = Defs.TEAM_NAMES[god.team] + (("  ·  " + role) if role != "" else "")
		_tip_side.add_theme_color_override("font_color", (Defs.TEAM_COLORS[god.team] as Color).lerp(UiKit.TEXT, 0.35))
		_tip_sub.text = String(pg.get("sub", ""))
		_tip_sub.visible = _tip_sub.text != ""
		for c in _tip_stats.get_children():
			_tip_stats.remove_child(c)
			c.queue_free()
		var n := 0
		for st: Array in pg.get("stats", []):
			var val := String(st[1])
			if n >= TIP_ROWS or val == "-" or val == "":
				continue
			_tip_stats.add_child(UiKit.caps(String(st[0]), 10, UiKit.FAINT))
			var v := UiKit.mono_label(val, 11, UiKit.TEXT)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.custom_minimum_size = Vector2(TIP_W * 0.5, 0)
			_tip_stats.add_child(v)
			n += 1
		_tip_stats.visible = n > 0
		_show_tip_model()
	var bad := god.cat == "building" and god.blocked != ""
	# (a line being dragged: how many pieces, and how many of them fit)
	var face := god.line_note if god.line_note != "" else "FACING %03d°" % wrapi(roundi(-rad_to_deg(god.yaw)), 0, 360)
	_tip_foot.text = (god.blocked + "\n" + face) if bad else face
	_tip_foot.add_theme_color_override("font_color", UiKit.BAD if bad else UiKit.FAINT)
	# (it faces the way it will be put down, then turns slowly to show its sides)
	# (it may have grown or shrunk: the size is the contents' again)
	_tip.reset_size()


## Puts the card beside the cursor, kept on the screen; hides it at INF.
func follow(at: Vector2) -> void:
	if at == Vector2.INF or god.key == "":
		_tip.visible = false
		return
	_tip.visible = true
	if _tip_svc.visible:
		_turn_tip_model(get_process_delta_time())
	var vp := root.get_viewport_rect().size
	var sz := _tip.get_combined_minimum_size()
	_tip.size = sz
	var p := at + Vector2(22, 22)
	if p.x + sz.x > vp.x - 8.0:
		p.x = at.x - 22.0 - sz.x
	if p.y + sz.y > vp.y - 8.0:
		p.y = at.y - 22.0 - sz.y
	_tip.position = p.max(Vector2(8, 8))



## The card's little stage: its own world, a key and a fill light, a sky to
## light it by, and a camera that looks down on the model from a little above.
func _make_tip_view(vb: VBoxContainer) -> void:
	_tip_svc = SubViewportContainer.new()
	_tip_svc.stretch = true
	_tip_svc.custom_minimum_size = Vector2(TIP_W, VIEW_H)
	_tip_svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_tip_svc)
	_tip_view = SubViewport.new()
	_tip_view.own_world_3d = true
	_tip_view.transparent_bg = true
	_tip_view.msaa_3d = Viewport.MSAA_4X
	_tip_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_tip_svc.add_child(_tip_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.65, 0.62)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX  # as in the game
	env.tonemap_exposure = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	_tip_view.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-38), 0)
	key.light_energy = 1.4
	key.light_color = Color(1.0, 0.93, 0.82)
	_tip_view.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-14), deg_to_rad(150), 0)
	fill.light_energy = 0.9
	fill.light_color = Color(0.8, 0.87, 1.0)
	_tip_view.add_child(fill)
	_tip_turn = Node3D.new()
	_tip_view.add_child(_tip_turn)
	_tip_cam = Camera3D.new()
	_tip_cam.fov = 28.0
	_tip_view.add_child(_tip_cam)


## The pick's own model on the card's stage, in its own colours, framed whole.
func _show_tip_model() -> void:
	for c in _tip_turn.get_children():
		c.queue_free()
	var m := GodMode.preview_model(god.cat, god.key, god.team)
	_tip_svc.visible = m != null
	if m == null:
		return
	_tip_turn.add_child(m)
	_tip_turn.rotation = Vector3(0, god.yaw, 0)
	var ab := AABB()
	var first := true
	for vi in _visuals(m):
		var b: AABB = (m.global_transform.affine_inverse() * vi.global_transform) * vi.get_aabb()
		ab = b if first else ab.merge(b)
		first = false
	if first:
		ab = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	# fit the cylinder it turns through into the view, seen from a little above
	var rxz := Vector2(maxf(absf(ab.position.x), absf(ab.end.x)), maxf(absf(ab.position.z), absf(ab.end.z))).length()
	var r := maxf(Vector2(rxz, ab.size.y * 0.5).length(), 0.5)
	var half_v := deg_to_rad(_tip_cam.fov * 0.5)
	var dist := r / sin(minf(half_v, atan(tan(half_v) * TIP_W / VIEW_H))) * 0.62
	var focus := Vector3(0, ab.get_center().y, 0)
	_tip_cam.position = focus + Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, -0.38) * Vector3(0, 0, dist)
	_tip_cam.look_at(focus, Vector3.UP)


func _turn_tip_model(dt: float) -> void:
	if not Settings.v.reduce_motion:
		_tip_turn.rotation.y += dt * 0.5


static func _visuals(n: Node) -> Array[VisualInstance3D]:
	var out: Array[VisualInstance3D] = []
	for c in n.get_children():
		if c is VisualInstance3D and (c as VisualInstance3D).visible and not c is Light3D:
			out.append(c)
		out.append_array(_visuals(c))
	return out
