class_name Hud
extends CanvasLayer
## In-game interface. Deliberately quiet: resources top-left, fading toasts
## top-right, a floating minimap, and selection / command panels that only
## appear when something is selected. Zooming in reveals what each soldier is
## doing; hovering one shows a small card. Spectators get an observer bar
## (pause, speed, director camera, whose eyes to watch through).

const MSG_COLORS := {"chat": Color(0.95, 0.95, 0.92), "info": Color(0.62, 0.92, 0.6), "alert": Color(1.0, 0.55, 0.43),
	"warn": Color(1.0, 0.84, 0.45), "intel": Color(0.5, 0.88, 1.0), "system": Color(0.75, 0.76, 0.7), "radio": Color(0.72, 0.84, 0.95),
	"ping": Color(0.7, 0.96, 0.86)}
const BASE_KINDS := ["fob", "barracks", "factory", "medic_tent", "research", "helipad", "tunnel"]
const CAT_COLORS := {"fight": Color(1.0, 0.82, 0.52), "stress": Color(1.0, 0.58, 0.42), "medic": Color(1.0, 0.62, 0.66),
	"hurt": Color(1.0, 0.42, 0.4), "work": Color(0.62, 0.84, 1.0), "move": Color(0.86, 0.9, 0.84), "idle": Color(0.8, 0.8, 0.75)}


## The minimap's backdrop needs baking again (the water has arrived, say).
func refresh_minimap() -> void:
	if minimap:
		minimap.rebake(true)


## The minimap's side in pixels for each size setting, and the panel's margin round it.
const MINIMAP_PX := [200.0, 250.0, 320.0]
const MINIMAP_PAD := 2.0  # a hairline of ink round the map: the ticks mark the region, not a thick border


func minimap_side() -> float:
	var s: float = MINIMAP_PX[clampi(int(Settings.get_v("minimap_size")), 0, MINIMAP_PX.size() - 1)]
	# a short screen (a big interface scale) keeps room above it for the support buttons
	return minf(s, maxf(160.0, root.size.y * 0.4)) if root and root.size.y > 0.0 else s


## Lays out the bottom-left corner round the minimap's size: the map, its
## layer column to the right, the support buttons and the chat line above.
func layout_minimap() -> void:
	var s := minimap_side()
	var outer := s + MINIMAP_PAD * 2.0
	minimap.custom_minimum_size = Vector2(s, s)
	minimap_panel.offset_left = 14
	minimap_panel.offset_right = 14 + outer
	minimap_panel.offset_bottom = -14
	minimap_panel.offset_top = -14 - outer
	minimap_panel.size = Vector2(outer, outer)
	var lh := HudLayers.S * HudLayers.ITEMS.size() + 4.0 * (HudLayers.ITEMS.size() - 1)
	layers_ui.offset_left = 14 + outer + 6
	layers_ui.offset_right = layers_ui.offset_left + HudLayers.S
	layers_ui.offset_bottom = -14
	layers_ui.offset_top = -14 - lh
	var above := -14 - outer - 16
	support_box.offset_right = 14 + maxf(outer, 300.0)
	support_box.offset_bottom = above
	support_box.offset_top = above
	chat_edit.offset_bottom = above
	chat_edit.offset_top = above - 34


## The narrowest the selection panel gets, and an order in the orders grid.
const SEL_MIN_W := 300.0
const CARD_BTN := Vector2(136, 26)


## Where the bottom-left cluster (minimap and layer column) ends on the right.
func minimap_right() -> float:
	return 14 + minimap_side() + MINIMAP_PAD * 2.0 + 6 + HudLayers.S


## How the map is drawn (each toggled from the layer column by the minimap).
const LAYER_KEYS := {"units": "lyr_units", "orders": "lyr_orders", "intel": "lyr_intel", "vision": "lyr_vision", "ranges": "lyr_ranges", "labels": "labels"}
## Command by intent (Delegation): [name, its key, what the XO does with it].
const INTENTS := {
	"hold": ["Hold sector", "intent_hold", "Click the middle of the sector and drag toward the enemy. The XO spreads the squads across it, digs them in, and puts each back on its piece of the line when it's knocked off it."],
	"take": ["Take objective", "intent_take", "Click the objective (a town: its square). A deliberate attack - one squad fixes, the others flank - then they consolidate and hold it. A failed attack is re-formed and sent in again, a few times."],
	"screen": ["Screen", "intent_screen", "Click the line and drag toward the enemy. Thin and wide, out in front: they report what's coming and fall back a bound at a time when they're pressed."],
	"reserve": ["Reserve", "intent_reserve", "Click where to wait. They stay out of it until a squad of yours near by is pinned or bleeding, go in to help it (joining its attack), then come back."],
	"ambush": ["Ambush", "intent_ambush", "Click the road and drag from your side toward it. Each squad lays an ambush along it, springs it, slips away, and lays it again."],
}
const INTENT_CODES := {"hold": "HOLD", "take": "TAKE", "screen": "SCREEN", "reserve": "RESERVE", "ambush": "AMBUSH"}
const PHASE_NAMES := {"plan": "Planning", "move": "Moving into position", "fix": "Fixing the enemy", "assault": "Assault", "fallback": "Falling back"}

var world: World
var typing := false
var tactical := false
var _order_summary: Array = []
## sid -> [order, where, facing, order number, team, msec the order came in (-1: already standing), attack plan or null]
var orders := {}
## What the commander's hand is over: a squad or a vehicle, under the cursor on
## the battlefield, its symbol or its row in the order of battle. Its orders
## show on the ground and its card by the cursor while the hand stays there;
## everyone else's orders stay out of sight once they have been acknowledged.
var focus_sid := 0
var focus_veh := 0
const ACK_SECS := 2.5  # how long a new order stays drawn after it is given
## What a commander needs at a glance stays up all the time: the minimap, the
## status line (side, supply, units, the clock) and a mission's objectives.
## The long lists are out of sight while his attention is on the battlefield,
## and come up as his hand goes to their edge (docs/UI.md, Quiet by default):
## the order of battle and fire missions (left), the log and the co-commanders
## (right). The picture is the battle, not the lists. Urgent news still gets
## through: a warning in the log, a squad newly pinned or broken (HudAlarms).
## With "Hide side lists" off, the left column only steps back to half
## strength ("Quiet side panels"), or stays up.
var calm := 0.0  # how far the left column has stepped back (1 - reveal.left)
const CALM_ALPHA := 0.5
const REVEAL_HOLD := 6.0  # seconds everything stays up as a battle opens, to see what is there
var reveal := {"left": 1.0, "right": 1.0}  # 1 up, 0 out of sight
var _reveal_t := 0.0
var alarms: HudAlarms
var orbat: HudOrbat
var _slow_t := 0.0
var layers_ui: HudLayers
var tint: ColorRect
var root: Control
var top: HudTopInfo
var obs_bar: PanelContainer
var obs_speed: Label
var obs_pause: Button
var obs_dir: Button
var obs_view: Button
var obs_slower: Button
var obs_faster: Button
var _log_head: Label  # the log's header text
var _log_key: Label  # and, after it, the key that closes it
var toasts: HudToasts
var radio: HudRadio  # the command net, low in the middle
var objectives: HudObjectives
var holdout: HudHoldout
var coach: HudCoach
var log_panel: PanelContainer
var log_box: RichTextLabel
var chat_edit: LineEdit
var chat_team := false
var card_panel: PanelContainer
var card: GridContainer
var card_title: Label
var standing: VBoxContainer  # standing orders under the grid: stance, fire discipline, target priority
var _card_key := ""
var _card_page := "main"
var _page_base := ""  # the card a production page was opened on
## Production categories: [label, tooltip].
const PROD_CATS := {
	"inf": ["Infantry", "Squads and teams."],
	"light": ["Light", "MRAPs, scout cars, light strike vehicles, technicals."],
	"armour": ["Armour", "Tanks, infantry fighting vehicles and APCs."],
	"support": ["Fire support", "Self-propelled artillery, rocket launchers, anti-aircraft vehicles."],
	"logistics": ["Logistics", "Trucks: transport, ammunition, repair, medical; engineering vehicles; the UGV."],
	"air": ["Air", "Helicopters and drones."],
}
var sel_panel: PanelContainer
var sel_info: HudSelInfo
var minimap: HudMinimap
var minimap_panel: PanelContainer
var overlay: HudOverlay
var pointer_overlay: HudPointerOverlay
var coop: HudCoop  # the other commanders on our side, over the battlefield
var coop_roster: HudCoopRoster  # ...and listed top right
var alert_label: Label
var _alert_t := 0.0
var over_panel: PanelContainer
var _xp_box: VBoxContainer  # in the report's header: what the battle was worth to the rank
var help_panel: PanelContainer
var veil: TopoBackdrop  # the living map, see-through, behind the menus and the end of the battle
var _veil_wave := -1.0  # seconds since the battle ended (its wave wakes the map from the middle)
var _theme_rev := 0
var menu_panel: PanelContainer
var settings_panel: SettingsPanel
var manual: Control
var doctrine: HudDoctrine  # the research tree (its key, or the Research Post)
var stats_panel: Control  # the battle statistics (hold Tab, or Esc > Battle Statistics)
var aar_panel: Control  # the after-action report on the end-of-battle screen
var _stats_pinned := false  # opened from the menu (stays until closed), not just peeked at
var account_panel: AccountPanel  # signing in at the end of a battle, to keep it on the record
var _rec_note: Label  # the end screen: whether this battle went on the service record
var _rec_btn: Button
var _over_row: HBoxContainer  # the report's footer: its note and buttons come in last
var _stats_t := 0.0
var support_box: VBoxContainer
var _support_btns := {}  # kind -> Button
var _support_key := ""
var demo_panel: PanelContainer
var _inspect: Entity = null
var _inspect_t := 0.0
var _msgs: Array = []
var _scrims := {}  # edge -> UiScrim: the HUD sits on the scene with no boxes (docs/UI.md, Scrim)
var _fires_open := false  # the fire support list showing every mission, not just the ready ones
var _fires_more: Button  # its last row: how many more are cooling down (click to show them)
var _menu_clock: Label  # the pause dialog's battle clock
var _menu_ctx: Label  # ...and what battle this is


func _input(event: InputEvent) -> void:
	if overlay:
		overlay._input(event)


func _ready() -> void:
	layer = 5
	Online.battle_reported.connect(_on_battle_reported)
	MapSymbols.build_atlas(self, MapSymbols.atlas_k_for(Settings.ui_factor()))
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)

	# the tactical map: the battlefield dims under the symbols
	tint = ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.02, 0.035, 0.04, 0.62)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.visible = false
	root.add_child(tint)

	overlay = HudOverlay.new()
	overlay.hud = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Reuse the tactical drawing between updates instead of replaying every stroke.
	var overlay_view := SubViewport.new()
	overlay_view.disable_3d = true
	overlay_view.transparent_bg = true
	overlay_view.gui_disable_input = true
	overlay_view.size = Vector2i(get_viewport().get_visible_rect().size)
	overlay_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(overlay_view)
	overlay.raster = overlay_view
	overlay.theme = root.theme
	overlay_view.add_child(overlay)
	var overlay_image := TextureRect.new()
	overlay_image.texture = overlay_view.get_texture()
	overlay_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay_image)
	pointer_overlay = HudPointerOverlay.new()
	pointer_overlay.hud = self
	pointer_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pointer_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pointer_overlay)

	# co-commanders: their views, cursors, selections, plans and pings
	coop = HudCoop.new()
	coop.hud = self
	coop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(coop)

	# the edge scrims: the ink fading in from the screen's edges, so the HUD
	# reads over the battlefield without a box round anything
	for e in [["top", 96.0, 0.0], ["left", 400.0, 640.0], ["right", 560.0, 320.0], ["bottom", 250.0, 0.0]]:
		var sc := UiScrim.make(e[0], e[1], e[2])
		_scrims[e[0]] = sc
		root.add_child(sc)

	top = HudTopInfo.new()
	top.hud = self
	top.position = Vector2(14, 12)
	top.size = Vector2(520, 160)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	_build_observer_bar()

	toasts = HudToasts.new()
	toasts.hud = self
	toasts.anchor_left = 1.0
	toasts.anchor_right = 1.0
	toasts.offset_left = -440
	toasts.offset_right = -14
	toasts.offset_top = 36
	toasts.offset_bottom = 290
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

	radio = HudRadio.new()
	radio.hud = self
	radio.anchor_left = 0.5
	radio.anchor_right = 0.5
	radio.anchor_top = 1.0
	radio.anchor_bottom = 1.0
	radio.offset_left = -HudRadio.WIDTH * 0.5
	radio.offset_right = HudRadio.WIDTH * 0.5
	radio.offset_top = -300
	radio.offset_bottom = -230
	radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(radio)

	# a mission's objectives, top right (the notifications move down under them)
	objectives = HudObjectives.new()
	objectives.hud = self
	objectives.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	objectives.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives.visible = false
	root.add_child(objectives)

	# the wave defence's wave, top centre, and its offers between waves
	holdout = HudHoldout.new()
	holdout.hud = self
	holdout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holdout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holdout.visible = false
	root.add_child(holdout)

	# the coach: a mission step's prompt, and what it points at (over everything)
	coach = HudCoach.new()
	coach.hud = self
	coach.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coach.z_index = 5
	root.add_child(coach)

	# the command net: the other commanders on our side, under the objectives
	coop_roster = HudCoopRoster.new()
	coop_roster.hud = self
	coop_roster.size = Vector2(HudCoopRoster.W, 40)
	root.add_child(coop_roster)

	alert_label = Label.new()
	alert_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	alert_label.offset_top = 92
	alert_label.offset_left = -360
	alert_label.offset_right = 360
	alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alert_label.add_theme_font_override("font", UiKit.cond(600, 2))
	alert_label.add_theme_font_size_override("font_size", 15)
	alert_label.add_theme_color_override("font_color", UiKit.TEXT)
	alert_label.add_theme_constant_override("outline_size", 5)
	alert_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	alert_label.uppercase = true
	alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(alert_label)

	# minimap, bottom-left (sized by the settings: see layout_minimap)
	minimap_panel = PanelContainer.new()
	minimap_panel.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), MINIMAP_PAD))
	minimap_panel.anchor_top = 1.0
	minimap_panel.anchor_bottom = 1.0
	root.add_child(minimap_panel)
	minimap = HudMinimap.new()
	minimap.hud = self
	minimap.prepare_layers()
	minimap_panel.add_child(minimap)

	# map layers: a column of toggles beside the minimap
	layers_ui = HudLayers.new()
	layers_ui.hud = self
	layers_ui.anchor_top = 1.0
	layers_ui.anchor_bottom = 1.0
	root.add_child(layers_ui)

	# order of battle, down the left
	orbat = HudOrbat.new()
	orbat.hud = self
	orbat.position = Vector2(14, 100)
	orbat.size = Vector2(HudOrbat.W, 300)
	root.add_child(orbat)
	# ...and while it's out of sight, the squads that just came to need you
	alarms = HudAlarms.new()
	alarms.hud = self
	alarms.size = Vector2(HudOrbat.W, (HudOrbat.ROW_H + 2.0) * HudAlarms.MAX_ROWS)
	root.add_child(alarms)

	# off-map support: one button per power, stacked above the minimap
	support_box = VBoxContainer.new()
	support_box.anchor_top = 1.0
	support_box.anchor_bottom = 1.0
	support_box.offset_left = 14
	support_box.offset_right = 224
	support_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	support_box.add_theme_constant_override("separation", 0)
	root.add_child(support_box)

	chat_edit = LineEdit.new()
	chat_edit.anchor_top = 1.0
	chat_edit.anchor_bottom = 1.0
	chat_edit.offset_left = 14
	chat_edit.offset_right = 430
	chat_edit.visible = false
	var cn := UiKit.underline(UiKit.ACCENT, 8.0, 6.0)
	cn.bg_color = UiKit.PANEL
	chat_edit.add_theme_stylebox_override("normal", cn)
	chat_edit.add_theme_stylebox_override("focus", cn)
	chat_edit.text_submitted.connect(_on_chat)
	chat_edit.focus_exited.connect(func() -> void: _close_chat())
	root.add_child(chat_edit)
	layout_minimap()
	Settings.changed.connect(layout_minimap)
	_theme_rev = UiKit.theme_rev
	Settings.changed.connect(func() -> void:
		if _theme_rev != UiKit.theme_rev:
			_theme_rev = UiKit.theme_rev
			if help_panel and help_panel.get_child_count() > 0:
				_build_help())  # its headings are in the theme's accent
	root.resized.connect(layout_minimap)  # the window, or the interface scale, changed
	root.resized.connect(func() -> void:
		var k := MapSymbols.atlas_k_for(Settings.ui_factor())
		if k != MapSymbols.atlas_k:
			MapSymbols.build_atlas(self, k))

	# selection details, bottom-centre (hidden when nothing is selected)
	sel_panel = PanelContainer.new()
	sel_panel.anchor_left = 0.5
	sel_panel.anchor_right = 0.5
	sel_panel.anchor_top = 1.0
	sel_panel.anchor_bottom = 1.0
	sel_panel.offset_left = -330
	sel_panel.offset_right = 230
	sel_panel.offset_top = -196
	sel_panel.offset_bottom = -14
	sel_panel.add_theme_stylebox_override("panel", UiKit.bare(4.0))
	sel_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(sel_panel)
	sel_info = HudSelInfo.new()
	sel_info.hud = self
	sel_info.custom_minimum_size = Vector2(540, 120)
	sel_info.mouse_filter = Control.MOUSE_FILTER_STOP
	sel_panel.add_child(sel_info)

	# command card, bottom-right
	card_panel = PanelContainer.new()
	card_panel.anchor_left = 1.0
	card_panel.anchor_right = 1.0
	card_panel.anchor_top = 1.0
	card_panel.anchor_bottom = 1.0
	card_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	card_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card_panel.offset_right = -14
	card_panel.offset_bottom = -14
	card_panel.offset_left = -14
	card_panel.offset_top = -14
	card_panel.add_theme_stylebox_override("panel", UiKit.bare(0.0))
	root.add_child(card_panel)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card_panel.add_child(cv)
	var ch := UiKit.header("Orders")
	card_title = ch.get_node("Text") as Label
	card_title.clip_text = true  # the keys set the card's width, not the title
	card_title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cv.add_child(ch)
	card = GridContainer.new()
	card.columns = 3
	card.add_theme_constant_override("h_separation", 12)
	card.add_theme_constant_override("v_separation", 0)
	cv.add_child(card)
	standing = VBoxContainer.new()
	standing.add_theme_constant_override("separation", 3)
	cv.add_child(standing)

	# message history (L): it opens in place of the latest lines, top right,
	# on a lighter ink rather than in a box
	log_panel = PanelContainer.new()
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.offset_left = -440
	log_panel.offset_right = -14
	log_panel.offset_top = 36
	log_panel.offset_bottom = 420
	log_panel.visible = false
	log_panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_SOFT, 0, Color(0, 0, 0, 0), 0, 10.0))
	root.add_child(log_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	log_panel.add_child(lv)
	var lh := UiKit.header("Messages", "-")
	_log_head = lh.get_node("Text") as Label
	_log_key = lh.get_node("Count") as Label
	lv.add_child(lh)
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.add_theme_font_override("normal_font", UiKit.font(400))
	log_box.add_theme_font_override("mono_font", UiKit.mono(400))
	log_box.add_theme_font_size_override("normal_font_size", 13)
	log_box.add_theme_font_size_override("mono_font_size", 12)
	log_box.add_theme_constant_override("line_separation", 3)
	lv.add_child(log_box)

	veil = TopoBackdrop.new()
	veil.see_through = 0.5
	veil.visible = false
	root.add_child(veil)
	over_panel = _center_panel(Vector2(440, 220))
	help_panel = _center_panel(Vector2(1000, 640))
	menu_panel = _center_panel(Vector2(340, 316))  # sized to its rows when it opens (_fit_menu)
	Keys.changed.connect(_keys_changed)
	_build_menu()
	world.report_updated.connect(_on_report)
	doctrine = HudDoctrine.new()
	doctrine.hud = self
	doctrine.visible = false
	doctrine.theme = root.theme
	doctrine.closed.connect(func() -> void: doctrine.visible = false)
	root.add_child(doctrine)
	var hk := Keys.label("help")
	var how := ("%s for controls, " % hk) if hk != "" else ""
	if String(world.settings.get("mission", "")) != "":
		add_message("system", "Mission started. %sEsc for the menu." % how)
	else:
		add_message("system", "Battle started. You command the %s. %sEsc for the menu." % [Defs.TEAM_NAMES[world.local_team] if world.local_team >= 0 else "camera (observer)", how])
	_keys_changed()


func _build_observer_bar() -> void:
	obs_bar = PanelContainer.new()
	# a strip of controls on the top scrim, ruled underneath, with no box round it
	var strip := UiKit.underline(UiKit.LINE, 4.0, 0.0)
	strip.bg_color = UiKit.PANEL_SOFT
	obs_bar.add_theme_stylebox_override("panel", strip)
	obs_bar.anchor_left = 0.5
	obs_bar.anchor_right = 0.5
	obs_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	obs_bar.offset_top = 12
	obs_bar.visible = false
	root.add_child(obs_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	obs_bar.add_child(hb)
	var tag := UiKit.caps("Observer", 12, UiKit.ACCENT)
	tag.custom_minimum_size = Vector2(92, 0)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(tag)
	obs_pause = _small_button("Pause", "Pause / resume (P)", func() -> void: world.director.toggle_pause())
	hb.add_child(obs_pause)
	obs_slower = _small_button("-", "Slower", func() -> void: world.director.set_speed_index(world.director.speed_i - 1))
	hb.add_child(obs_slower)
	obs_speed = UiKit.mono_label("1X", 14, UiKit.TEXT)
	obs_speed.custom_minimum_size = Vector2(44, 0)
	obs_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obs_speed.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(obs_speed)
	obs_faster = _small_button("+", "Faster", func() -> void: world.director.set_speed_index(world.director.speed_i + 1))
	hb.add_child(obs_faster)
	var s1 := VSeparator.new()
	hb.add_child(s1)
	obs_dir = _small_button("Director", "Cinematic camera that follows the fighting (C)", func() -> void: world.director.active = not world.director.active)
	obs_dir.toggle_mode = true
	hb.add_child(obs_dir)
	obs_view = _small_button("View: Both", "Whose eyes to watch through: both sides, or one side's fog of war (V)", func() -> void: world.director.cycle_view())
	obs_view.custom_minimum_size = Vector2(150, 30)
	hb.add_child(obs_view)
	var s2 := VSeparator.new()
	hb.add_child(s2)
	var fs := _small_button("Fire support", "Call in any air or artillery support to watch it (observer demo)", func() -> void: demo_panel.visible = not demo_panel.visible)
	fs.toggle_mode = true
	hb.add_child(fs)
	_build_demo_panel()


var _obs_place := Vector2(-1, -1)  # (bottom?, slide right) as last laid out
var _obs_low := false


## The observer bar: top centre, slid right if it would cover the balance of
## forces top left. A narrow screen (a big interface scale) has no room for it
## between that and a mission's objectives, so there it goes bottom right
## (nothing else is there for an observer), the fire support list above it.
func _place_obs_bar() -> void:
	var bw := obs_bar.size.x
	var vw := root.size.x
	var x0 := maxf((vw - bw) * 0.5, top.position.x + HudTopInfo.OBS_W + 12.0)
	var right := vw - 14.0 - (HudObjectives.W + 12.0 if objectives.visible else 0.0)
	_obs_low = x0 + bw > right
	var dx := 0.0 if _obs_low else x0 - (vw - bw) * 0.5
	var key := Vector2(1.0 if _obs_low else 0.0, dx)
	if key == _obs_place:
		return
	_obs_place = key
	for p in [obs_bar, demo_panel]:
		var c: Control = p
		c.anchor_left = 1.0 if _obs_low else 0.5
		c.anchor_right = c.anchor_left
		c.anchor_top = 1.0 if _obs_low else 0.0
		c.anchor_bottom = c.anchor_top
		c.grow_horizontal = Control.GROW_DIRECTION_BEGIN if _obs_low else Control.GROW_DIRECTION_BOTH
		c.grow_vertical = Control.GROW_DIRECTION_BEGIN if _obs_low else Control.GROW_DIRECTION_END
		c.offset_left = -14.0 if _obs_low else dx
		c.offset_right = c.offset_left
	if _obs_low:
		obs_bar.offset_top = -14.0
		obs_bar.offset_bottom = -14.0
		demo_panel.offset_top = -14.0 - obs_bar.size.y - 8.0
		demo_panel.offset_bottom = demo_panel.offset_top
	else:
		obs_bar.offset_top = 12.0
		obs_bar.offset_bottom = 12.0
		demo_panel.offset_top = 62.0
		demo_panel.offset_bottom = 62.0


func _small_button(text: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(28 if text.length() <= 1 else 0, 30)
	b.add_theme_font_size_override("font_size", 12)
	# a control on the scrim, not a boxed button (docs/UI.md, Options: tabs):
	# DIM at rest, lit under the cursor, the accent and an underline when on
	var rest := UiKit.underline(Color(0, 0, 0, 0), 10.0, 6.0)
	var lit := UiKit.underline(UiKit.RULE2, 10.0, 6.0)
	lit.bg_color = UiKit.fa(UiKit.TEXT, 0.05)
	var on := UiKit.underline(UiKit.ACCENT, 10.0, 6.0)
	on.border_width_bottom = 2
	for st: String in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, rest)
	b.add_theme_stylebox_override("hover", lit)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_color", UiKit.DIM)
	b.add_theme_color_override("font_hover_color", UiKit.TEXT)
	b.add_theme_color_override("font_pressed_color", UiKit.ACCENT)
	b.add_theme_color_override("font_hover_pressed_color", UiKit.ACCENT)
	b.add_theme_color_override("font_disabled_color", UiKit.FAINT)
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call())
	return b


func _center_panel(sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.frame_hot(18.0, 0.95))
	p.visible = false
	root.add_child(p)
	UiKit.fit_center(p, sz)
	return p


## Where a part of the HUD, or a thing in the world, is on the screen now, for
## the coach to point at (HudCoach): "card:<a command-card button>",
## "fires:<a support kind>", "top:supply", "minimap", "objectives", "select"
## (the selection panel), "squad:<its id>", "struct:<an entity id>". An empty
## rect when it isn't there to be pointed at (a button whose panel isn't up, a
## squad that's gone or behind the camera).
func rect_of(target: String) -> Rect2:
	var arg := target.get_slice(":", 1)
	match target.get_slice(":", 0):
		"card":
			if card_panel.visible:
				for b in card.get_children():
					if b is Control and b.visible and String(b.get_meta("order", "")) == arg:
						return (b as Control).get_global_rect()
		"fires":
			var fb: Button = _support_btns.get(arg)
			if is_instance_valid(fb) and fb.is_visible_in_tree():
				return fb.get_global_rect()
		"top":
			# the supply figure, or ("top:bar") the whole line it's on
			return Rect2(top.global_position, Vector2(520.0, 46.0) if arg == "bar" else Vector2(250.0, 28.0))
		"orbat":
			return orbat.get_global_rect() if orbat.visible else Rect2()
		"minimap":
			return minimap_panel.get_global_rect() if minimap_panel.visible else Rect2()
		"objectives":
			return Rect2(root.size.x - 394.0, 8.0, 380.0, objectives.need_h) if objectives.visible else Rect2()
		"select":
			return sel_panel.get_global_rect() if sel_panel.visible else Rect2()
		"squad":
			var pts: Array[Vector3] = []
			var sid := int(arg)
			for s in world.soldiers:
				if s.sid == sid and s.life == Soldier.Life.ALIVE:
					pts.append(s.global_position + Vector3(0, 0.9, 0))
			return _screen_box(pts, 26.0)
		"struct":
			var st = world.entities.get(int(arg))
			if st is Structure and not st.gone:
				var at: Array[Vector3] = [st.global_position + Vector3(0, 1.5, 0)]
				return _screen_box(at, 54.0)
	return Rect2()


## A place on the ground, as the coach points at it: a box round where it
## shows on the screen.
func rect_at(pos: Vector3) -> Rect2:
	var at: Array[Vector3] = [Vector3(pos.x, world.ground_y(pos), pos.z)]
	return _screen_box(at, 34.0)


## The box on the screen round some points in the world, `pad` outside them
## (empty if none of them is in front of the camera).
func _screen_box(pts: Array[Vector3], pad: float) -> Rect2:
	var cam3: Camera3D = world.cam.cam
	var box := Rect2()
	var any := false
	for p in pts:
		if cam3.is_position_behind(p):
			continue
		var q := cam3.unproject_position(p)
		box = box.expand(q) if any else Rect2(q, Vector2.ZERO)
		any = true
	return box.grow(pad) if any else Rect2()


## A key for the help text, as it's bound now ("unbound" if it isn't).
func _k(id: String, both := false) -> String:
	var s := Keys.label(id, both)
	return "[b]%s[/b]" % (s.replace("[", "[lb]") if s != "" else "unbound")


## The controls (F1), with the keys as they're bound now: rebuilt when they
## change. A key reference (docs/UI.md): [KEY] and what it does, in groups;
## the how-it-works lives in the Field Manual, with a few lines of it here.
func _build_help() -> void:
	for c in help_panel.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	UiKit.scroll_content(help_panel, vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := UiKit.caps("Controls", 12, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UiKit.mono_label("CHANGE ANY KEY: SETTINGS › CONTROLS", 11, UiKit.FAINT))
	var cols := HFlowContainer.new()
	cols.add_theme_constant_override("h_separation", 28)
	cols.add_theme_constant_override("v_separation", 14)
	vb.add_child(cols)
	var groups := [
		[["Camera", [[_kk(["cam_up", "cam_left", "cam_down", "cam_right"]), "Pan (or the screen's edge)"], [_kk(["cam_fast"]), "Pan faster"],
			[_kk(["cam_zoom_in", "cam_zoom_out"]), "Zoom (or the wheel)"], [_kk(["cam_turn_left", "cam_turn_right"]), "Turn"], [_kk(["cam_tilt_up", "cam_tilt_down"]), "Tilt"],
			[["MMB"], "Turn and tilt (Alt: grab)"], [_kk(["cam_reset"]), "Square the view up"], [_kk(["cam_follow"]), "Follow the selection"], [_kk(["cam_mount"]), "Cycle object cameras"],
			[_kr("view_save_1", "view_save_4"), "Save a view"], [_kr("view_go_1", "view_go_4"), "Go to a view"], [_kk(["cycle_fob"]), "Cycle your FOBs"], [_kk(["jump_alert"]), "Last alert or ping"]]],
		 ["Command", [[["LMB"], "Select · drag a box"], [["2× LMB"], "Every squad of that type"], [["RMB"], "Move · attack · build · enter"], [["SHIFT+RMB"], "Run there"],
			[["ALT+LMB"], "Command one man"], [_kr("group_set_1", "group_set_9"), "Set a group"], [_kr("group_1", "group_9"), "Recall a group (twice: go there)"],
			[_kk(["tactical"]), "Tactical map (hold: statistics)"], [_kk(["orbat"]), "Order of battle"], [_kk(["doctrine"]), "Doctrine tree (research)"]]]],
		[["Orders", [[_kk(["attack_move"]), "Attack-move (Ctrl+RMB)"], [_kk(["defend"]), "Defend an area"], [_kk(["hold"]), "Hold"], [_kk(["retreat"]), "Retreat"],
			[_kk(["grenade"]), "Grenade"], [_kk(["smoke"]), "Smoke"], [_kk(["fire_mission"]), "Mortar fire mission"], [_kk(["support"]), "First ready fire support"],
			[_kk(["rotate_build"]), "Rotate a building (Shift+wheel: 45°)"], [_kk(["pilot_enter"]), "Take a vehicle's controls"],
			[_kk(["commander_drop"]), "Drop your commander at the cursor"]]],
		 ["Co-commanders", [[["ALT+LMB"] if Keys.label("ping") == "" else _kk(["ping"]), "Ping (hold: the wheel)"], [["ALT+RMB"], "Draw on the map"],
			[_kk(["coop_next"]), "Next commander's view"]]]],
		[["Other", [[_kk(["chat"]), "Chat"], [_kk(["chat_team"]), "Team chat"], [_kk(["log"]), "Message history"], [_kk(["hide_hud"]), "Hide the interface"],
			[_kk(["perf"]), "Performance overlay"], [_kk(["manual"]), "Field Manual"], [_kk(["console"]), "Console (type why)"], [["ESC"], "Menu and settings"]]],
		 ["Observer", [[_kk(["director"]), "Director camera"], [_kk(["view_side"]), "Whose eyes to watch through"], [_kk(["pause"]), "Pause"],
			[_kk(["slower", "faster"]), "Slower · faster"]]]],
	]
	for col in groups:
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.custom_minimum_size.x = 280
		cols.add_child(cv)
		for g in col:
			cv.add_child(UiKit.header(String(g[0])))
			for row in g[1]:
				var keys: Array = row[0]
				if keys.is_empty():
					continue
				var hb := HBoxContainer.new()
				hb.add_theme_constant_override("separation", 4)
				for k in keys:
					hb.add_child(_key_box(String(k)))
				var l := UiKit.label(String(row[1]), 13, UiKit.DIM)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				var sp := Control.new()
				sp.custom_minimum_size = Vector2(6, 0)
				hb.add_child(sp)
				hb.add_child(l)
				cv.add_child(hb)
			cv.add_child(UiKit.spacer(8))
	vb.add_child(UiKit.header("How it works"))
	for line in ["Cover pips under the cursor: green hard, lime medium, yellow soft, red open. The tick shows where he'll fire from.",
			"Supply runs by truck down each FOB's road. Cut the road and the FOBs beyond it starve.",
			"Towns: men in the ring with none of theirs take it. It fills its dump and trucks it to your nearest FOB.",
			"Minimap: click to look, right-click to send the selection. The wedge is your view; orange rings are firefights.",
			"Win: take or destroy every enemy FOB. The Field Manual (%s) has the rest." % (Keys.label("manual") if Keys.label("manual") != "" else "Esc › Field manual")]:
		var l2 := UiKit.label(line, 13, UiKit.DIM)
		l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l2)


## The keys bound to these actions ("" ones left out).
func _kk(ids: Array) -> Array:
	var out := []
	for id in ids:
		var k := Keys.label(String(id))
		if k != "":
			out.append(k.to_upper())
	return out


## A run of numbered keys as one, "F5–F8".
func _kr(first: String, last: String) -> Array:
	var a := Keys.label(first)
	var b := Keys.label(last)
	if a == "" or b == "":
		return _kk([first, last])
	return ["%s–%s" % [a.to_upper(), b.to_upper()]]


## A key in its box, for the key reference.
static func _key_box(k: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UiKit.box(Color(0, 0, 0, 0), 0, UiKit.RULE2, 1, 0.0)
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(UiKit.mono_label(k, 11, UiKit.TEXT))
	return p


## Everything on screen that names a key, again after a key has been changed.
func _keys_changed() -> void:
	if help_panel.get_child_count() > 0:
		_build_help()
	_card_key = ""
	_support_key = ""
	if obs_pause:
		obs_pause.tooltip_text = "Pause / resume%s" % _kt("pause")
		obs_slower.tooltip_text = "Slower%s" % _kt("slower")
		obs_faster.tooltip_text = "Faster%s" % _kt("faster")
		obs_dir.tooltip_text = "Cinematic camera that follows the fighting%s" % _kt("director")
		obs_view.tooltip_text = "Whose eyes to watch through: both sides, or one side's fog of war%s" % _kt("view_side")
	_log_head.text = "Messages"
	_log_key.text = ("%s CLOSES" % Keys.label("log").to_upper()) if Keys.label("log") != "" else ""


## " (key)" for a tooltip, or "" when nothing is bound.
func _kt(id: String) -> String:
	var s := Keys.label(id)
	return ("  (%s)" % s) if s != "" else ""


func _build_menu() -> void:
	var vb := VBoxContainer.new()
	_menu_vb = vb
	vb.add_theme_constant_override("separation", 0)
	UiKit.scroll_content(menu_panel, vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := UiKit.caps("Paused" if world.director and world.director.can_control_time() else "Menu", 12, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_menu_clock = UiKit.mono_label("", 12, UiKit.DIM)
	head.add_child(_menu_clock)
	_menu_ctx = UiKit.mono_label("", 12, UiKit.FAINT)
	_menu_ctx.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # one line, so the dialog fits its rows
	_menu_ctx.custom_minimum_size.x = 1.0
	vb.add_child(_menu_ctx)
	vb.add_child(UiKit.spacer(14))
	var top_rule := ColorRect.new()
	top_rule.color = UiKit.LINE
	top_rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(top_rule)
	for it in [["Resume", "Esc", func() -> void: menu_panel.visible = false, false],
			["Battle statistics", Keys.label("tactical"), func() -> void: menu_panel.visible = false; open_stats(), false],
			["Settings", "", func() -> void: menu_panel.visible = false; open_settings(), false],
			["Field manual", Keys.label("manual"), func() -> void: menu_panel.visible = false; open_manual(), false],
			["Controls", Keys.label("help"), func() -> void: menu_panel.visible = false; toggle_help(), false],
			["Leave battle", "", _leave, true]]:
		vb.add_child(list_item(String(it[0]), String(it[1]), it[2], bool(it[3])))
	_fit_menu()


## The pause dialog's context: the battle's clock and what battle it is.
func _menu_context() -> void:
	if _menu_clock == null:
		return
	_menu_clock.text = "T+" + UiKit.clock(world.time)
	var what: String = String(world.mission_info.get("op", world.mission_info.get("title", ""))) if not world.mission_info.is_empty() else "Battle"
	var side: String = Defs.TEAM_NAMES[world.local_team] if world.local_team >= 0 else "Observer"
	_menu_ctx.text = ("%s · %s" % [what, side]).to_upper()


## A line of a dialog's list (docs/UI.md, Dialog): capitals on a rule; under
## the cursor it fills with the accent. `key` shows at its end; `danger` is in red.
static func list_item(text: String, key: String, cb: Callable, danger := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 36)
	b.focus_mode = Control.FOCUS_ALL
	var n := UiKit.box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 0.0)
	n.border_color = UiKit.LINE
	n.border_width_bottom = 1
	n.content_margin_left = 10
	var h := UiKit.box(UiKit.ACCENT, 0, UiKit.ACCENT, 0, 0.0)
	h.content_margin_left = 10
	for st: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(st, n)
	for st: String in ["hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, h)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var l := UiKit.caps(text, 14, UiKit.BAD if danger else UiKit.TEXT, 600, 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	var k: Label = null
	if key != "":
		k = UiKit.mono_label(key.to_upper(), 11, UiKit.FAINT)
		k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(k)
	var lit := func(on: bool) -> void:
		l.add_theme_color_override("font_color", UiKit.ON_ACCENT if on else (UiKit.BAD if danger else UiKit.TEXT))
		if k:
			k.add_theme_color_override("font_color", UiKit.ON_ACCENT if on else UiKit.FAINT)
	b.mouse_entered.connect(lit.bind(true))
	b.mouse_exited.connect(lit.bind(false))
	b.focus_entered.connect(lit.bind(true))
	b.focus_exited.connect(lit.bind(false))
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call())
	return b


func _leave() -> void:
	var main := get_tree().root.get_node_or_null("Main")
	if main and main.has_method("return_to_menu"):
		main.return_to_menu("")


func toggle_manual() -> void:
	if manual and manual.visible:
		manual.hide()
	else:
		open_manual()


func open_manual(cat := "", key := "", side := -1) -> void:
	if manual == null:
		# Keep the manual above the HUD, including when F2 hides the HUD root.
		manual = GameScripts.load_script(GameScripts.FIELD_MANUAL).create_overlay(self)
	manual.open(cat, key, side)


## The doctrine tree, open or shut (observers have none of their own).
func toggle_doctrine() -> void:
	if doctrine.visible:
		doctrine.visible = false
	elif world.local_team >= 0:
		doctrine.open()


func toggle_menu() -> void:
	if doctrine != null and doctrine.visible:
		doctrine.visible = false
		return
	if stats_panel and stats_panel.visible:
		close_stats()
		return
	if manual and manual.visible:
		manual.visible = false
		return
	if settings_panel and settings_panel.visible:
		settings_panel.visible = false
		return
	if help_panel.visible:
		help_panel.visible = false
		return
	if log_panel.visible:
		toggle_log()
		return
	menu_panel.visible = not menu_panel.visible
	if menu_panel.visible:
		_menu_context()
		_fit_menu()
		UiMotion.arrive(menu_panel, Vector2(0, 1))


func open_settings() -> SettingsPanel:
	if settings_panel == null:
		settings_panel = SettingsPanel.create_overlay(root)
		root.move_child(settings_panel, stats_panel.get_index() if stats_panel else doctrine.get_index())
	settings_panel.show()
	return settings_panel


func open_help() -> void:
	if help_panel.get_child_count() == 0:
		_build_help()
	help_panel.show()


func toggle_help() -> void:
	if help_panel.visible:
		help_panel.hide()
	else:
		open_help()


# --- map layers & the tactical map -------------------------------------------------------

func map_layer(key: String) -> bool:
	if tactical and key in ["units", "orders", "intel"]:
		return true
	return bool(Settings.get_v(LAYER_KEYS[key]))


func set_map_layer(key: String, on: bool) -> void:
	Settings.v[LAYER_KEYS[key]] = on
	layers_ui.queue_redraw()
	Sfx.ui("click")
	flash("%s %s" % [{"units": "Unit symbols", "orders": "Orders", "intel": "Intelligence", "vision": "Fog of war", "ranges": "Weapon ranges", "labels": "Soldier labels"}[key], "on" if on else "off"])


func toggle_tactical() -> void:
	tactical = not tactical
	tint.visible = tactical
	layers_ui.queue_redraw()
	Sfx.ui("click")


func toggle_orbat() -> void:
	orbat.toggle()


## Tracks every squad's orders from the team summary; a new order number means
## the commander (you or the AI) has just sent that squad something.
func _track_orders() -> void:
	# Host, client and replay each replace the summary when new orders arrive.
	if is_same(_order_summary, world.team_info):
		return
	_order_summary = world.team_info
	var now := Time.get_ticks_msec()
	var seen := {}
	for t in mini(2, world.team_info.size()):
		var sq: Dictionary = (world.team_info[t] as Dictionary).get("sq", {})
		for sid in sq:
			var o: Array = sq[sid]
			var id := int(sid)
			seen[id] = true
			var prev: Array = orders.get(id, [])
			var came := -1
			if not prev.is_empty():
				came = int(prev[5])
				if int(prev[3]) != int(o[3]):
					came = now
					# a squad you have selected answers on the net
					var aw := ack_words(String(o[0]), o[1])
					if aw != "" and t == world.local_team and world.input and id in world.input.sel_squads:
						radio.ack(Squad.callsign_of(t, id), aw)
			orders[id] = [String(o[0]), o[1], o[2], int(o[3]), t, came, o[4] if o.size() > 4 else null, int(o[5]) if o.size() > 5 else -1, String(o[6]) if o.size() > 6 else "", int(o[7]) if o.size() > 7 else 0, int(o[8]) if o.size() > 8 else 0]
	for id in orders.keys():
		if not seen.has(id):
			orders.erase(id)


func _update_calm(rdt: float) -> void:
	_reveal_t += rdt
	var mp: Vector2 = world.input._mouse() if world.input else root.get_global_mouse_position()
	var vs := root.size
	var hidden := bool(Settings.get_v("hud_hide"))
	# everything up: as the battle opens, on the tactical map, behind a dialog
	var all_up := _reveal_t < REVEAL_HOLD or tactical or log_panel.visible or menu_panel.visible \
		or help_panel.visible or (settings_panel != null and settings_panel.visible) or over_panel.visible or (stats_panel != null and stats_panel.visible) or (manual != null and manual.visible)
	var mm_top := minimap_panel.global_position.y
	var obj_bottom := objectives.global_position.y + objectives.need_h + 8.0
	var card_top := card_panel.global_position.y - 10.0 if card_panel.visible else vs.y * 0.62
	var awake := {
		"left": (mp.x < orbat.global_position.x + HudOrbat.W + 60.0 and mp.y < mm_top - 4.0) 			or (_fires_open and support_box.get_child_count() > 0),
		"right": mp.x > vs.x - 480.0 and mp.y > obj_bottom - 40.0 and mp.y < card_top,
	}
	var changed := false
	for k: String in reveal:
		var want := 1.0
		if not (all_up or bool(awake[k])):
			if hidden:
				want = 0.0
			elif k == "left" and Settings.get_v("hud_calm"):
				want = CALM_ALPHA
		var r: float = reveal[k]
		if r != want:
			# up at once as the hand arrives, away gently
			reveal[k] = move_toward(r, want, rdt * (8.0 if want > r else 2.0))
			changed = true
	alarms.position = orbat.position
	alarms.alpha = (1.0 - float(reveal["left"])) if hidden else 0.0
	alarms.tick(rdt)
	toasts.reveal = float(reveal["right"])
	if not changed:
		return
	calm = 1.0 - float(reveal["left"])
	var up_left: float = reveal["left"]
	var up_right: float = reveal["right"]
	orbat.modulate.a = up_left
	support_box.modulate.a = up_left
	coop_roster.modulate.a = up_right
	# the edge's ink stays under what is always up (the minimap, objectives)
	(_scrims["right"] as UiScrim).modulate.a = maxf(up_right, 1.0 if objectives.need_h > 0.0 else 0.0)
	toasts.queue_redraw()


## How a squad answers an order on the net.
static func ack_words(kind: String, at: Vector3) -> String:
	var g := Defs.grid_ref(at)
	match kind:
		"move":
			return "Moving to %s, out." % g
		"bound":
			return "Bounding to %s, out." % g
		"assault":
			return "Assaulting %s. Moving now." % g
		"defend":
			return "Digging in at %s." % g
		"ambush":
			return "Setting the ambush at %s." % g
		"retreat":
			return "Falling back, out."
		"attack":
			return "Engaging, out."
		"build":
			return "On our way to build at %s." % g
		"tunnel":
			return "Into the tunnels."
		"hold":
			return "Holding here."
	return ""  # (contact, shellfire, routing: the squad's own doing, not an answer)


## Vehicles answering an order you've just sent them, in the words of their
## element: a crew drives, a helicopter flies, a boat gets under way.
func vehicle_ack(d: Dictionary) -> void:
	var vs: Array = d.get("vehicles", [])
	var v := world.entity(int(vs[0])) as Vehicle
	if v == null:
		return
	var who: String = v.display_name() + (" +%d" % (vs.size() - 1) if vs.size() > 1 else "")
	var dom := HudOrbat.domain_of(v.vkind)
	var at: Vector3 = d.get("pos", v.position)
	var g := Defs.grid_ref(at)
	var words := ""
	match String(d.get("t", "")):
		"move":
			words = {"air": "Inbound to %s." % g, "sea": "Under way to %s." % g}.get(dom, "Moving to %s, out." % g)
		"assault":
			words = {"air": "Attack run on %s." % g, "sea": "Closing on %s, guns free." % g}.get(dom, "Advancing on %s, guns free." % g)
		"defend":
			words = {"air": "Holding over %s." % g, "sea": "On station at %s." % g}.get(dom, "Taking up position at %s." % g)
		"retreat":
			words = {"air": "Returning to base."}.get(dom, "Pulling back, out.")
		"attack":
			words = "Target. Engaging."
		"stop":
			words = {"air": "Holding here."}.get(dom, "Halted.")
		"fire_mission":
			words = "Fire mission %s, shot, over." % g
	if words != "":
		radio.ack(who, words)


## Picks out what the cursor is over (see focus_sid): the order of battle's
## row first (the hand is on the panel), then a man or vehicle on the ground,
## then a squad's or vehicle's symbol on the map.
func _update_focus() -> void:
	focus_sid = 0
	focus_veh = 0
	var inp := world.input
	if inp == null or world.cam == null:
		return
	var hit: Array = orbat.hovered()
	if hit.is_empty() and is_instance_valid(inp.hover) and not inp.hover.gone:
		if inp.hover is Soldier and (inp.hover as Soldier).sid != 0:
			hit = ["sq", (inp.hover as Soldier).sid]
		elif inp.hover is Vehicle:
			hit = ["veh", inp.hover.eid]
	if hit.is_empty() and not root.get_viewport().gui_get_hovered_control():
		hit = overlay.marker_at(inp._mouse())
	if hit.is_empty():
		return
	if String(hit[0]) == "sq":
		focus_sid = int(hit[1])
	else:
		focus_veh = int(hit[1])


## The intent a squad (or with `veh`, a vehicle) of your side has been
## delegated with: its row of the team summary's "dg" ([id, kind, pos, face,
## squads, vehicles, phase, target]), or [] while it's under your own command.
func intent_of(id: int, veh := false) -> Array:
	var lt := world.local_team
	if lt < 0 or lt >= world.team_info.size():
		return []
	for it in (world.team_info[lt] as Dictionary).get("dg", []):
		if id in (it[5] if veh else it[4]):
			return it
	return []


## Is any of the selection carrying out an intent for the XO?
func selection_delegated() -> bool:
	var inp := world.input
	for sid in inp.sel_squads:
		if not intent_of(sid).is_empty():
			return true
	for eid in inp.sel_vehicles:
		if not intent_of(eid, true).is_empty():
			return true
	return false


## The Delegate page of the orders (its key opens it, and closes it again).
func show_intents() -> void:
	_card_page = "main" if _card_page == "intent" else "intent"


## What a squad is doing, in a few words, for the order of battle and the
## squad card: {text, code, col, glyph, contact, pinned, wounded, low_ammo}.
## `code` is the same said the Signal way (docs/UI.md, Voice): MOV D8,
## PINNED · DEF E4.
func squad_state(sid: int, mem: Array) -> Dictionary:
	var out := {"text": "Holding", "code": "HOLD", "col": UiKit.DIM, "glyph": "", "contact": false, "pinned": false, "wounded": 0, "low_ammo": false, "morale": -1, "mstate": 0, "vet": 0, "vet_p": -1.0}
	var alive := 0
	var pinned := 0
	var low := 0
	var riding := false
	for s in mem:
		if s.life == Soldier.Life.DOWNED:
			out.wounded += 1
		if s.life != Soldier.Life.ALIVE and s.life != Soldier.Life.HIDDEN:
			continue
		alive += 1
		if s.riding != null:
			riding = true
		if (s.flags & Soldier.F_SHOOTING) != 0:
			out.contact = true
		if (s.flags & Soldier.F_PINNED) != 0:
			pinned += 1
		if (s.flags & (Soldier.F_LOWAMMO | Soldier.F_NOAMMO)) != 0:
			low += 1
	out.pinned = alive > 0 and pinned * 2 >= alive
	out.low_ammo = alive > 0 and low * 2 >= alive
	var o: Array = orders.get(sid, [])
	if not o.is_empty():
		var g := Defs.grid_ref(o[1])
		out.code = {"move": "MOV ", "bound": "BOUND ", "ambush": "AMBUSH ", "assault": "ATK ", "defend": "DEF ", "build": "BUILD "}.get(String(o[0]), "") + g
		out.code = {"retreat": "FALL BACK", "attack": "ENGAGE", "tunnel": "TUNNELS", "contact": "CONTACT", "displace": "DISPLACE", "dugout": "DUGOUT", "rout": "ROUTING"}.get(String(o[0]), out.code)
		match String(o[0]):
			"move":
				out.text = "Moving to " + g
				out.glyph = "move"
				out.col = UiKit.TEXT
			"bound":
				out.text = "Bounding to " + g
				out.glyph = "move"
				out.col = UiKit.TEXT
			"ambush":
				out.text = "Ambush at " + g
				out.glyph = "defend"
				out.col = MapSymbols.ORDER_COLORS["defend"]
			"assault":
				out.text = "Attacking " + g
				out.glyph = "assault"
				out.col = MapSymbols.ORDER_COLORS["assault"]
			"defend":
				out.text = "Defending " + g
				out.glyph = "defend"
				out.col = MapSymbols.ORDER_COLORS["defend"]
			"retreat":
				out.text = "Falling back"
				out.glyph = "retreat"
				out.col = MapSymbols.ORDER_COLORS["retreat"]
			"attack":
				out.text = "Engaging target"
				out.glyph = "fire"
				out.col = MapSymbols.ORDER_COLORS["attack"]
			"build":
				out.text = "Building at " + g
				out.glyph = "build"
				out.col = MapSymbols.ORDER_COLORS["build"]
			"tunnel":
				out.text = "In the tunnels"
				out.glyph = "tunnel"
			"contact":
				out.text = "Contact! Returning fire"
				out.glyph = "fire"
				out.col = Color(1.0, 0.72, 0.42)
			"displace":
				out.text = "Moving out of the shellfire"
				out.glyph = "move"
				out.col = Color(1.0, 0.72, 0.42)
			"dugout":
				out.text = "Sheltering in a dugout"
				out.glyph = "defend"
				out.col = Color(1.0, 0.72, 0.42)
			"rout":
				out.text = "ROUTING"
				out.glyph = "retreat"
				out.col = UiKit.BAD
		if String(o[8]) == "withdraw":
			out.text = "Breaking contact"
			out.code = "BREAK CONTACT"
		var pl = o[6]
		if pl != null:
			out.text = plan_text(pl)
			out.code = plan_code(pl)
		out.morale = int(o[7])
		if o.size() > 10:
			out.vet = int(o[9])
			out.vet_p = float(o[10]) / 100.0
		out.mstate = SquadBrain.state(float(o[7]), String(o[8]) == "rout") if int(o[7]) >= 0 else 0
	var xo := intent_of(sid)
	out["xo"] = String(xo[1]) if not xo.is_empty() else ""
	if not xo.is_empty():
		out.text = "XO · %s %s  ·  %s" % [String(INTENTS[String(xo[1])][0]), Defs.grid_ref(xo[2]), out.text]
		out.code = "XO %s · %s" % [INTENT_CODES[String(xo[1])], out.code]
	if riding:
		out.text = "Mounted  ·  " + out.text
		out.code = "MOUNTED · " + out.code
	if out.pinned:
		out.text = "PINNED  ·  " + out.text
		out.code = "PINNED · " + out.code
		out.col = UiKit.WARN
	elif out.contact and not String(out.text).begins_with("Attacking"):
		out.text = "In contact  ·  " + out.text
		if not String(out.code).begins_with("CONTACT"):
			out.code = "CONTACT · " + out.code
		out.col = Color(1.0, 0.72, 0.42)
	return out


## A squad's part in an attack plan, as a code.
func plan_code(pl: Array) -> String:
	var role := String(pl[5]) if pl.size() > 5 else "assault"
	var obj := Defs.grid_ref(pl[1])
	match String(pl[0]):
		"plan":
			return "PLAN " + obj
		"move":
			return ("TO SPT " if role == "support" else "TO ASLT ") + obj
		"fix":
			return "FIX %s · NEED SPT" % obj
		"assault":
			return ("FIRE ON " + obj) if role == "support" else ("ASSAULT " + obj)
		"fallback":
			return "REGROUP " + obj
	return "ATK " + obj


## One line for a squad's part in an attack plan.
func plan_text(pl: Array) -> String:
	var phase := String(pl[0])
	var role := String(pl[5]) if pl.size() > 5 else "assault"
	var obj := Defs.grid_ref(pl[1])
	match phase:
		"plan":
			return "Planning the attack on " + obj
		"move":
			return ("Moving to support position" if role == "support" else "Moving to assault position") + " · " + obj
		"fix":
			return "Fixing the enemy at %s, needs support" % obj
		"assault":
			return ("Base of fire on " + obj) if role == "support" else ("Assaulting " + obj)
		"fallback":
			return "Falling back to regroup · " + obj
	return "Attacking " + obj


func toggle_log() -> void:
	log_panel.visible = not log_panel.visible
	toasts.visible = not log_panel.visible
	if log_panel.visible:
		_fit_log()
		UiMotion.arrive(log_panel, Vector2(0, -1))


## The history takes the latest lines' place while it's open, as tall as what
## it holds (a box round one line says nothing), up to the space above the orders.
func _fit_log() -> void:
	toasts.visible = false
	var h := clampf(log_box.get_content_height(), 18.0, 330.0)
	log_panel.offset_bottom = log_panel.offset_top + h + 52.0


func flash(text: String) -> void:
	alert_label.text = text
	_alert_t = 3.0


func inspect(e: Entity) -> void:
	_inspect = e
	_inspect_t = 4.0


## A line in the message log (L), and (`toast`) a notification top right.
func add_message(kind: String, text: String, toast := true) -> void:
	var col: Color = MSG_COLORS.get(kind, Color.WHITE)
	var clean := text.replace("[", "(").replace("]", ")") if kind == "chat" else text
	var line := "[color=#%s][code]%s[/code][/color]  [color=#%s]%s[/color]" % [UiKit.FAINT.to_html(false), UiKit.clock(world.time), col.to_html(false), clean]
	_msgs.append(line)
	if _msgs.size() > 120:
		_msgs.pop_front()
	log_box.append_text(line + "\n")
	if toast and kind == "radio":
		radio.push(text)
	elif toast:
		toasts.push(kind, text)
	if kind == "alert":
		Sfx.ui("click")


func open_chat(team_only: bool) -> void:
	chat_team = team_only
	chat_edit.visible = true
	chat_edit.placeholder_text = "Team chat..." if team_only else "Chat to everyone..."
	chat_edit.grab_focus()
	typing = true


func _close_chat() -> void:
	chat_edit.visible = false
	chat_edit.text = ""
	typing = false


func _on_chat(text: String) -> void:
	if text.strip_edges() != "":
		world.send_cmd({"t": "chat", "text": text, "team_only": chat_team})
	_close_chat()


## The living map fades in, see-through, under the Esc menu, the help and the
## settings, and under the end of the battle, where a wave from the middle of
## the screen wakes it.
func _update_veil(rdt: float) -> void:
	var on := menu_panel.visible or help_panel.visible or (settings_panel != null and settings_panel.visible) or over_panel.visible
	veil.modulate.a = move_toward(veil.modulate.a, 1.0 if on else 0.0, rdt * 4.0)
	veil.visible = veil.modulate.a > 0.0
	if _veil_wave >= 0.0 and over_panel.visible:
		_veil_wave += rdt
		veil.wake_t = _veil_wave - 0.15
	else:
		_veil_wave = -1.0
		veil.wake_t = 1000.0


## The end of the battle: who won, and the after-action report - the whole
## battle's figures, both sides', in the stats tabs.
func show_game_over(w: int) -> void:
	close_stats()
	_veil_wave = 0.0
	veil.wake_at = Vector2(0.5, 0.5)
	for c in over_panel.get_children():
		c.queue_free()
	UiKit.fit_center(over_panel, Vector2(1180, 840), 30.0)
	# the report sits on the same glass as the statistics
	var glass := StyleBoxEmpty.new()
	glass.set_content_margin_all(26.0)
	glass.content_margin_top = 22.0
	over_panel.add_theme_stylebox_override("panel", glass)
	if not over_panel.draw.is_connected(_draw_over):
		over_panel.draw.connect(_draw_over)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	over_panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	vb.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	var facts := ""
	if not world.mission_info.is_empty():
		facts = _mission_head(hv)
		if String(world.mission_info.get("key", "")) == "tutorial" and int(world.mission_info.get("over", 0)) == 1:
			# the tutorial, played to the end: remembered, and a word on what
			# it left out and where that's to be found
			if world.local_team >= 0:
				Settings.set_v("tutorial", Settings.TUTORIAL_DONE)
			var more := UiKit.label(Keys.fill("Not covered here: vehicles, engineers and building, your XO, doctrine, control groups and the tactical map. The Field Manual ({manual}) has them all, and Play vs AI is the place to try them."), 14, UiKit.DIM)
			more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			more.custom_minimum_size = Vector2(520, 0)
			hv.add_child(more)
	else:
		hv.add_child(UiKit.caps("After-action report", 11, UiKit.FAINT, 600, 2))
		var t := UiKit.caps("", 34, UiKit.TEXT, 600, 4)
		if world.local_team < 0:
			t.text = "%s VICTORY" % Defs.TEAM_NAMES[w].to_upper()
			t.add_theme_color_override("font_color", Defs.TEAM_COLORS[w].lightened(0.3))
		elif w == world.local_team:
			t.text = "VICTORY"
			t.add_theme_color_override("font_color", UiKit.GOOD)
		else:
			t.text = "DEFEAT"
			t.add_theme_color_override("font_color", UiKit.BAD)
		hv.add_child(t)
		hv.add_child(UiKit.label("%s have taken the battlefield." % Defs.TEAM_NAMES[w], 14, UiKit.DIM))
		facts = "T+%s" % UiKit.fmt_time(world.time)
		Music.sting("defeat" if world.local_team >= 0 and w != world.local_team else "victory")
	if world.local_team >= 0 and Online.signed_in():
		_xp_row(head)
	var fl := UiKit.mono_label(facts, 12, UiKit.DIM)
	fl.size_flags_vertical = Control.SIZE_SHRINK_END
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(fl)
	aar_panel = _new_stats_panel()
	aar_panel.embedded = true
	aar_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(aar_panel)
	aar_panel.set_report(world.report)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	# the service record: saved, or sign in to keep it
	_rec_note = UiKit.label("", 13, UiKit.FAINT)
	_rec_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rec_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rec_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# a width to wrap at from the start: laid out while the report is still
	# hidden, a wrapping label with none breaks at every letter and stretches it
	_rec_note.custom_minimum_size = Vector2(380, 0)
	row.add_child(_rec_note)
	_rec_btn = _cta("Sign in", false, _sign_in_for_record)
	_rec_btn.custom_minimum_size = Vector2(130, 42)
	row.add_child(_rec_btn)
	if not Online.record_changed.is_connected(_update_record_note):
		Online.record_changed.connect(_update_record_note)
	_update_record_note()
	if not world.mission_info.is_empty() and Net.is_host():
		row.add_child(_cta("Play Again" if int(world.mission_info.get("over", 0)) == 1 else "Try Again", false, func() -> void: over_panel.visible = false; Net.start_game()))
	row.add_child(_cta("Return to Menu", true, _leave))
	_over_row = row
	_end_sequence(w)


## The report's buttons: the one to press next is the primary (docs/UI.md).
func _cta(text: String, primary: bool, cb: Callable) -> Button:
	var b := UiKit.button(text, "primary" if primary else "secondary", 190, 40)
	b.mouse_entered.connect(func() -> void: Sfx.ui("ui_tick", -26.0, 1.4))
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call())
	return b


func _spaced_label(text: String, fs: int, col: Color, spacing: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiFx.spaced(700, spacing))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	return l


func _draw_over() -> void:
	UiFx.panel(over_panel, Rect2(Vector2.ZERO, over_panel.size), 1.0)


## The end of the battle as a moment: the battlefield greys out behind a
## banner with the result (and the player's rating filling its bar), then the
## after-action report rises into its place (EndBanner).
func _end_sequence(w: int) -> void:
	var won := world.local_team < 0 or w == world.local_team
	var ban := EndBanner.new()
	ban.world = world
	if not world.mission_info.is_empty():
		var ok := int(world.mission_info.get("over", 0)) == 1
		won = ok
		ban.headline = "MISSION ACCOMPLISHED" if ok else ("RUN OVER" if bool((world.mission_info.get("hold", {}) as Dictionary).get("endless", false)) else "MISSION FAILED")
		ban.sub = String(world.mission_info.get("op", ""))
	elif world.local_team < 0:
		ban.headline = "%s VICTORY" % String(Defs.TEAM_NAMES[w]).to_upper()
		ban.sub = "Battle lasted %s" % UiKit.fmt_time(world.time)
	else:
		ban.headline = "VICTORY" if won else "DEFEAT"
		ban.sub = "%s have taken the battlefield" % Defs.TEAM_NAMES[w]
	ban.won = won
	ban.accent = (Defs.TEAM_COLORS[w] as Color).lightened(0.25) if world.local_team < 0 and world.mission_info.is_empty() else (UiKit.GOOD if won else UiKit.BAD)
	# the player's own rating, if they fought
	var r: Dictionary = world.report
	if world.local_team >= 0 and not r.is_empty():
		for c in r.get("players", []):
			if int(c.id) == world.local_peer:
				var rv := BattleStats.rating(c, (r.sides as Array)[world.local_team])
				ban.rating = rv
				ban.rating_word = UiKit.rating_word(rv)
	var old := root.get_node_or_null("OverGrade")
	if old:
		old.queue_free()
	var grade := EndBanner.make_grade(won)
	root.add_child(grade)
	root.move_child(grade, over_panel.get_index())
	ban.grade = grade
	root.add_child(ban)
	over_panel.visible = false
	ban.finished.connect(_reveal_report)


## The report rises into place under where the banner was.
func _reveal_report() -> void:
	over_panel.visible = true
	UiKit.fit_center(over_panel, Vector2(1180, 840), 30.0)
	over_panel.modulate.a = 0.0
	var y := over_panel.position.y
	over_panel.position.y = y + 56.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_ignore_time_scale(true)
	tw.tween_property(over_panel, "modulate:a", 1.0, 0.35)
	tw.tween_property(over_panel, "position:y", y, 0.55)
	Sfx.ui("ui_whoosh", -12.0, 0.85)
	if is_instance_valid(_over_row):
		UiFx.slide_in(_over_row, 0.0, 0.4, 1.1)


## Under the after-action report: whether this battle went on the player's
## service record, and if they're signed out, a way to sign in and keep it.
func _update_record_note() -> void:
	if not is_instance_valid(_rec_note):
		return
	var st := String(Online.last_record.get("state", ""))
	_rec_btn.visible = false
	_rec_note.add_theme_color_override("font_color", UiKit.DIM)
	match st:
		"saving":
			_rec_note.text = "Saving this battle to your service record..."
		"saved":
			_rec_note.text = "This battle is on your service record (main menu > Service Record)."
			_rec_note.add_theme_color_override("font_color", UiKit.GOOD)
		"waiting":
			if Online.signed_in():
				_rec_note.text = "Couldn't reach the matchmaker: this battle goes on your service record next time it can."
				_rec_note.add_theme_color_override("font_color", UiKit.WARN)
			else:
				_rec_note.text = "Sign in to keep this battle, and every one after it, on a service record, and to earn ranks and insignia."
				_rec_btn.visible = true
		_:
			_rec_note.text = ""


func _sign_in_for_record() -> void:
	if account_panel == null:
		account_panel = AccountPanel.new()
		root.add_child(account_panel)
		UiKit.fit_center(account_panel, AccountPanel.SIZE)
	account_panel.open(false, Net.my_name)


## The rank's corner of the report's header. It waits for the matchmaker to
## say what the battle was worth (Online.battle_reported): the XP, how far
## through the rank, and a promotion with the patch that comes with it.
func _xp_row(parent: Control) -> void:
	_xp_box = VBoxContainer.new()
	_xp_box.add_theme_constant_override("separation", 4)
	_xp_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_box.custom_minimum_size = Vector2(320, 0)
	parent.add_child(_xp_box)
	_xp_box.add_child(UiKit.label("Counting your XP...", 13, UiKit.DIM))


func _on_battle_reported(rep: Dictionary) -> void:
	if not is_instance_valid(_xp_box):
		return
	for c in _xp_box.get_children():
		c.queue_free()
	if rep.has("error"):
		var e := UiKit.label("Couldn't count this battle towards your rank: %s" % String(rep.error), 13, UiKit.BAD)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(320, 0)
		_xp_box.add_child(e)
		return
	var gained: int = int(rep.get("gained", 0))
	var before: int = int(rep.get("rank_before", Online.rank))
	var promoted: bool = Online.rank > before
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_xp_box.add_child(row)
	# promoted: the new rank's patch is theirs to wear
	var id: String = ("r%02d" % Online.rank) if promoted else Online.icon
	var pic := TextureRect.new()
	pic.texture = Insignia.texture(id, 128)
	pic.custom_minimum_size = Vector2(52, 52)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	row.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var rname := Insignia.rank_name(Online.rank).to_upper()
	v.add_child(_spaced_label(("PROMOTED: " + rname) if promoted else rname, 12, UiKit.GOOD if promoted else UiKit.ACCENT, 2))
	var nxt := ("%s / %s XP" % [Insignia.thousands(Online.xp - Online.rank_xp), Insignia.thousands(Online.next_xp - Online.rank_xp)]) if Online.next_xp > 0 else "Top rank"
	v.add_child(UiKit.label(("+%d XP  \u00b7  %s" % [gained, nxt]) if gained > 0 else "No XP: battles under two minutes don't count", 14, UiKit.TEXT, 600))
	if promoted:
		var more: int = Online.rank - before - 1
		v.add_child(UiKit.label("New insignia: %s%s" % [String(Insignia.find(id).get("n", "")), (" and %d more" % more) if more > 0 else ""], 12, UiKit.DIM))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(320, 4)
	bar.max_value = maxf(1.0, Online.next_xp - Online.rank_xp) if Online.next_xp > 0 else 1.0
	bar.value = float(Online.xp - Online.rank_xp) if Online.next_xp > 0 else 1.0
	bar.add_theme_stylebox_override("background", UiKit.box(Color(1, 1, 1, 0.08), 2, Color(0, 0, 0, 0), 0, 0.0))
	bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.ACCENT, 2, Color(0, 0, 0, 0), 0, 0.0))
	_xp_box.add_child(bar)


## A Holdout run's own line in the report: how far it got, at what level,
## and the command points it earned to spend in the menu.
func _holdout_head(vb: VBoxContainer) -> void:
	var aw := holdout.award()
	if aw.is_empty():
		return
	var lv: Dictionary = HoldoutPerks.LEVELS[clampi(int(aw.level), 0, HoldoutPerks.LEVELS.size() - 1)]
	var held := "WAVES HELD %d" % int(aw.held) + ("/%d" % int(aw.of) if int(aw.of) > 0 else "")
	vb.add_child(UiKit.mono_label("%s  ·  NAMED ENEMIES DESTROYED %d  ·  %s" % [held, int(aw.bosses), String(lv.name).to_upper()], 12, UiKit.DIM))
	if bool(aw.played):
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 14)
		r.add_child(UiKit.caps("+%d command points" % int(aw.points), 16, UiKit.ACCENT, 700, 2))
		r.add_child(UiKit.mono_label("%d TO SPEND ON PERKS IN THE MENU" % int(aw.total), 12, UiKit.FAINT))
		if bool(aw.best):
			r.add_child(UiKit.caps("New best", 12, UiKit.GOOD, 700, 2))
		vb.add_child(r)


## The end of a mission: accomplished or failed and why, the headline of the
## after-action report. Returns what it cost, in a line.
func _mission_head(vb: VBoxContainer) -> String:
	var info: Dictionary = world.mission_info
	var ok := int(info.get("over", 0)) == 1
	Music.sting("victory" if ok else "defeat")
	vb.add_child(UiKit.caps(String(info.get("op", "")), 11, UiKit.FAINT, 600, 2))
	# (an endless Holdout run always ends with the HQ falling: it's over, not failed)
	var run_over := not ok and bool((info.get("hold", {}) as Dictionary).get("endless", false))
	vb.add_child(UiKit.caps("Run over" if run_over else ("Mission accomplished" if ok else "Mission failed"), 30, UiKit.GOOD if ok else (UiKit.WARN if run_over else UiKit.BAD), 600, 4))
	var s := UiKit.label(String(info.get("end", "")), 14, UiKit.TEXT)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size = Vector2(420, 0)
	vb.add_child(s)
	if info.has("hold") and holdout != null:
		_holdout_head(vb)
	var done := 0
	var all := 0
	var optional_done := 0
	var optional_all := 0
	var optional_lines := PackedStringArray()
	for o in info.get("objs", []):
		if bool(o[7]):
			optional_all += 1
			var completed := int(o[2]) == MissionDirector.DONE
			if completed:
				optional_done += 1
			optional_lines.append(("Complete: " if completed else "Not completed: ") + String(o[1]))
			continue
		all += 1
		if int(o[2]) == MissionDirector.DONE:
			done += 1
	if optional_all > 0:
		var bonus := UiKit.mono_label("OPTIONAL OBJECTIVES %d/%d" % [optional_done, optional_all], 12, UiKit.GOOD if optional_done == optional_all else UiKit.FAINT)
		bonus.mouse_filter = Control.MOUSE_FILTER_PASS
		bonus.tooltip_text = "\n".join(optional_lines)
		vb.add_child(bonus)
	var el := float(info.get("el", 0.0))
	var lost: Array = info.get("lost", [0, 0])
	return "T+%s · OBJECTIVES %d/%d · LOST %d/%d · KILLED %d" % [UiKit.fmt_time(el), done, all, int(lost[0]), int(lost[1]), int(info.get("kills", 0))]


# --- battle statistics -------------------------------------------------------------------

## Opens the battle statistics and keeps them open (Esc > Battle Statistics).
func open_stats(tab := "") -> void:
	if world.winner >= 0:
		return
	_stats_pinned = true
	_show_stats(tab)


## Holding Tab: shows them until it's let go (unless they were opened from the menu).
func peek_stats(on: bool) -> void:
	if world.winner >= 0 or _stats_pinned:
		return
	if on:
		_show_stats("")
	elif stats_panel:
		stats_panel.pop_out()


func close_stats() -> void:
	_stats_pinned = false
	if stats_panel:
		stats_panel.pop_out()


func _new_stats_panel() -> Control:
	var panel: Control = GameScripts.load_script(GameScripts.STATS_PANEL).new()
	panel.me_id = world.local_peer
	panel.me_team = world.local_team
	return panel


func _show_stats(tab: String) -> void:
	if stats_panel == null:
		stats_panel = _new_stats_panel()
		stats_panel.hide()
		stats_panel.closed.connect(close_stats)
		root.add_child(stats_panel)
		root.move_child(stats_panel, doctrine.get_index())
		UiKit.fit_center(stats_panel, Vector2(1140, 780), 40.0)
	stats_panel.peek = not _stats_pinned
	if tab != "":
		stats_panel.show_tab(tab)
	stats_panel.set_report(world.report)
	stats_panel.pop_in()
	if _stats_pinned:
		Sfx.ui("ui_whoosh", -16.0)
	_stats_t = 0.0
	world.request_report()


func _on_report() -> void:
	if stats_panel and stats_panel.visible:
		stats_panel.set_report(world.report)
	if is_instance_valid(aar_panel):
		aar_panel.set_report(world.report)


# --- per frame -------------------------------------------------------------------------

func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("hud", _t0)


func _view_process(dt: float) -> void:
	var rdt := dt / maxf(0.0001, Engine.time_scale) if Engine.time_scale > 0.001 else 0.016
	_alert_t -= rdt
	alert_label.modulate.a = clampf(_alert_t * 1.5, 0.0, 1.0)
	_inspect_t -= rdt
	if log_panel.visible:
		_fit_log()
	var spectator := world.local_team < 0
	obs_bar.visible = spectator and world.director != null and not world.settings.get("replay", false)
	if obs_bar.visible:
		var d := world.director
		var spd: float = d.speed()
		obs_speed.text = "PAUSED" if spd <= 0.0 else ("%sX" % (str(spd) if spd < 1.0 else str(int(spd))))
		obs_pause.text = "PLAY" if spd <= 0.0 else "PAUSE"
		obs_pause.disabled = not d.can_control_time()
		obs_dir.set_pressed_no_signal(d.active)
		obs_view.text = "VIEW: " + (["Both sides", Defs.TEAM_NAMES[0], Defs.TEAM_NAMES[1]][world.view_team + 1]).to_upper()
		_place_obs_bar()
	_track_orders()
	_update_focus()
	_update_calm(rdt)
	_update_support()
	_update_card()
	_update_veil(rdt)
	# the battle statistics stay current while they're up
	if stats_panel and stats_panel.visible:
		_stats_t += rdt
		if _stats_t >= 2.0:
			_stats_t = 0.0
			world.request_report()
	# the order of battle fits its contents, down to the support buttons at
	# most, below however many FOB and town lines there are
	orbat.position.y = maxf(100.0, top.position.y + top.content_h + 8.0) if world.local_team >= 0 else 100.0
	var limit := minimap_panel.position.y - 10.0
	if support_box.get_child_count() > 0:
		limit = support_box.global_position.y - 10.0
	var want := HudOrbat.HEAD_H if not orbat.open else orbat.content_h()
	orbat.size = Vector2(HudOrbat.W, clampf(want, HudOrbat.HEAD_H, maxf(HudOrbat.HEAD_H, limit - orbat.position.y)))
	# on a narrow screen (a big interface scale) the command card gives up
	# columns before the selection panel beside it is squeezed
	var room := root.size.x - minimap_right() - 10.0 - SEL_MIN_W - 12.0 - 14.0
	var cols := clampi(int((room - 15.0) / (CARD_BTN.x + 12.0)), 2, 3)
	if card.columns != cols:
		card.columns = cols
	var has_sel := world.input != null and (world.input.has_units() or world.input.sel_structure != 0 or (_inspect_t > 0.0 and _inspect != null and not _inspect.gone))
	sel_panel.visible = has_sel
	_slow_t -= rdt
	var slow := _slow_t <= 0.0
	if slow:
		_slow_t = 0.1
	if has_sel and slow:
		sel_info.queue_redraw()
		sel_info.custom_minimum_size.y = sel_info.need_h
		# (above the observer bar when that's down here)
		var sb := 14.0 + (obs_bar.size.y + 8.0 if obs_bar.visible and _obs_low else 0.0)
		sel_panel.offset_bottom = -sb
		sel_panel.offset_top = -sb - sel_info.need_h - 22.0
		# fit between the minimap and the command card, centred in the free space
		var vw := root.size.x
		var left := minimap_right() + 10.0
		var right := vw - 14.0 - (card_panel.size.x + 12.0 if card_panel.visible else 0.0)
		var w := clampf(right - left, SEL_MIN_W, 580.0)
		var x0 := left + maxf(0.0, (right - left - w) * 0.5)
		sel_panel.anchor_left = 0.0
		sel_panel.anchor_right = 0.0
		sel_panel.offset_left = x0
		sel_panel.offset_right = x0 + w
		sel_info.custom_minimum_size.x = w - 22.0
	card_panel.visible = card.get_child_count() > 0
	_card_active()
	if menu_panel.visible:
		_menu_context()
	var bs: UiScrim = _scrims["bottom"]
	var want_b := 1.0 if (sel_panel.visible or card_panel.visible) else 0.55
	if absf(bs.strength - want_b) > 0.01:
		bs.strength = move_toward(bs.strength, want_b, rdt * 4.0)
		bs.queue_redraw()
	if slow:
		top.queue_redraw()
		orbat.queue_redraw()
		layers_ui.queue_redraw()
		coop_roster.queue_redraw()
	# keep notifications clear of the performance overlay
	var perf_big := int(Settings.get_v("perf")) >= 2
	if perf_big != (toasts.anchor_left == 0.0):
		if perf_big:
			toasts.anchor_left = 0.0
			toasts.anchor_right = 0.0
			toasts.offset_left = 14
			toasts.offset_right = 440
			toasts.offset_top = 190
			toasts.offset_bottom = 430
		else:
			toasts.anchor_left = 1.0
			toasts.anchor_right = 1.0
			toasts.offset_left = -440
			toasts.offset_right = -14
			toasts.offset_top = 36
			toasts.offset_bottom = 290
	# the command net goes under the objectives (or the frame-rate readout),
	# and the notifications under that
	var perf_lvl := int(Settings.get_v("perf"))
	var ry := 12.0 if perf_lvl < 1 else 34.0
	if objectives.need_h > 0.0:
		ry = 12.0 + objectives.need_h + 10.0
	elif perf_big:
		ry = 22.0 + (184.0 if perf_lvl == 2 else 590.0) + 8.0  # (perf_overlay.gd's PANEL_H)
	coop_roster.position = Vector2(root.size.x - 14.0 - HudCoopRoster.W, ry)
	coop_roster.size = Vector2(HudCoopRoster.W, coop_roster.need_h)
	if not perf_big:
		# under the objectives, and above the command card on a short screen
		var ty := 36.0 if objectives.need_h <= 0.0 else 12.0 + objectives.need_h + 10.0
		if coop_roster.need_h > 0.0:
			ty = ry + coop_roster.need_h + 10.0
		# and under the observer's bar where it reaches across them
		if obs_bar.visible and not _obs_low and obs_bar.position.x + obs_bar.size.x > root.size.x + toasts.offset_left:
			ty = maxf(ty, obs_bar.position.y + obs_bar.size.y + 10.0)
		var tb := ty + 254.0
		if card_panel.visible:
			tb = clampf(card_panel.position.y - 10.0, ty + 40.0, tb)
		if toasts.offset_top != ty or toasts.offset_bottom != tb:
			toasts.offset_top = ty
			toasts.offset_bottom = tb
	toasts.tick(rdt)
	radio.tick(rdt)
	# the command net sits just above whatever is along the bottom
	var rb := -14.0
	if sel_panel.visible:
		rb = sel_panel.offset_top
	rb = minf(rb, -170.0)
	if radio.offset_bottom != rb - 8.0:
		radio.offset_bottom = rb - 8.0
		radio.offset_top = rb - 8.0 - 70.0
	minimap.refresh_layers()
	if world.cam:
		overlay.refresh_for_view(rdt, world.cam.cam)
	pointer_overlay.queue_redraw()
	coop.queue_redraw()


## A fire mission's name, short: its designation and what it does
## ("A-10C Thunderbolt II Gun Run" is A-10C GUN RUN); the full name is its tooltip.
const _FIRE_WORDS := ["Strike", "Gun", "Run", "Gunship", "Strafe", "Drone", "Recon", "Pass", "Precision", "Overwatch", "Artillery", "Barrage",
	"Mortars", "Smoke", "Airstrike", "Bombing", "Rockets", "Missile", "Salvo", "Cluster", "Napalm", "Strike.", "Rocket", "Helicopter"]


static func fire_short(nm: String) -> String:
	var tok := nm.split(" ")
	var out := [tok[0]]
	for i in range(1, tok.size()):
		var w := String(tok[i])
		if w in _FIRE_WORDS or w == w.to_lower() or w.contains("-"):
			out.append(w)
	return " ".join(out).to_upper()


## FIRES (docs/UI.md, Layout): the fire missions on call, a row each above the
## minimap. The ready ones are listed; the ones cooling down fold into a last
## row (+9 ON COOLDOWN · NEXT 81S) that opens them.
func _update_support() -> void:
	# (the ones the doctrine tree hasn't unlocked yet appear when it does)
	var kinds: Array = Defs.supports_open(world.local_team, world.team_info[world.local_team].get("up", [])) if world.local_team >= 0 else []
	if not world.mission_info.is_empty():
		# a mission has what's on call for it, and nothing else
		var on_call: Array = world.mission_info.get("sup", [])
		kinds = kinds.filter(func(k): return k in on_call)
	var key := ",".join(kinds)
	var rebuild := key != _support_key
	if rebuild:
		_support_key = key
		for c in support_box.get_children():
			c.queue_free()
		_support_btns.clear()
		if not kinds.is_empty():
			support_box.add_child(UiKit.header("Fires", "%02d" % kinds.size()))
		for k in kinds:
			var kk: String = k
			var b := _fire_row(fire_short(String(Defs.SUPPORT[k].name)), "%s\n%s" % [Defs.SUPPORT[k].name, Defs.SUPPORT[k].desc], func() -> void:
				world.input.cancel_modes()
				world.input.ability = "support:" + kk)
			support_box.add_child(b)
			_support_btns[k] = b
		_fires_more = _fire_row("", "Show every fire mission", func() -> void: _fires_open = not _fires_open)
		support_box.add_child(_fires_more)
	if kinds.is_empty():
		return
	var sup: Dictionary = world.team_info[world.local_team].get("sup", {}) if world.local_team >= 0 else {}
	var first := true
	var cooling := []
	for k in kinds:
		var b: Button = _support_btns.get(k)
		if b == null:
			continue
		var left := float(sup.get(k, Defs.support_from(k))) - world.time
		var on_cooldown := left > 0.0
		var state: Label = b.get_meta("state")
		if rebuild or b.disabled != on_cooldown:
			b.disabled = on_cooldown
			var nm: Label = b.get_meta("name")
			state.add_theme_color_override("font_color", UiKit.DIM if on_cooldown else UiKit.GOOD)
			nm.add_theme_color_override("font_color", UiKit.DIM if on_cooldown else UiKit.TEXT)
			if not on_cooldown:
				state.text = "RDY · %d" % int(Defs.SUPPORT[k].cost)
		if not on_cooldown:
			_fire_key(b, Keys.label("support").to_upper() if first else "")
			first = false
			b.visible = true
		else:
			state.text = "%dS" % int(ceil(left))
			_fire_key(b, "")
			cooling.append([left, b])
	# the ones cooling down: shown when opened, or a couple when few are ready
	cooling.sort_custom(func(a, c) -> bool: return float(a[0]) < float(c[0]))
	var show_n := cooling.size() if _fires_open else maxi(0, 2 - (kinds.size() - cooling.size()))
	for i in cooling.size():
		(cooling[i][1] as Button).visible = i < show_n
	var hidden := cooling.size() - show_n
	_fires_more.visible = hidden > 0 or (_fires_open and cooling.size() > 0)
	(_fires_more.get_meta("name") as Label).text = ("+%d on cooldown" % hidden) if hidden > 0 else "Fold the list"
	(_fires_more.get_meta("state") as Label).text = ("NEXT %dS" % int(ceil(float(cooling[show_n][0])))) if hidden > 0 else ""


## Shows a key in a fire row's key box, or hides the box ("").
func _fire_key(b: Button, k: String) -> void:
	var kb: PanelContainer = b.get_meta("key")
	kb.visible = k != ""
	if k != "":
		(kb.get_child(0) as Label).text = k


## A row of the fire support list: its name, and its state at the end.
func _fire_row(nm: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 24)
	b.tooltip_text = tip
	var n := UiKit.box(Color(0, 0, 0, 0), 0, UiKit.LINE, 0, 0.0)
	n.border_width_bottom = 1
	var h := UiKit.box(UiKit.fa(UiKit.TEXT, 0.05), 0, UiKit.LINE, 0, 0.0)
	h.border_width_bottom = 1
	var pr := UiKit.box(UiKit.fa(UiKit.ACCENT, 0.22), 0, UiKit.LINE, 0, 0.0)
	pr.border_width_bottom = 1
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", pr)
	b.add_theme_stylebox_override("hover_pressed", pr)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 2
	row.offset_right = -2
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var l := UiKit.caps(nm, 12, UiKit.TEXT, 600, 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	# the support key, boxed like every key on screen, on the first ready row
	var kb := _key_box("")
	kb.visible = false
	kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(kb)
	b.set_meta("key", kb)
	var st := UiKit.mono_label("", 12, UiKit.DIM)
	st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(st)
	# the list sits on the battlefield: outlined like the rest of its text
	for t: Label in [l, st]:
		t.add_theme_constant_override("outline_size", UiKit.OUTLINE_W)
		t.add_theme_color_override("font_outline_color", Color(0, 0, 0, UiKit.OUTLINE_A))
	b.set_meta("name", l)
	b.set_meta("state", st)
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call())
	return b


## Observer: every kind of support, free, anywhere - to see the effects.
func _build_demo_panel() -> void:
	demo_panel = PanelContainer.new()
	demo_panel.add_theme_stylebox_override("panel", UiKit.frame(Color(-1, 0, 0), 6.0, 0.6, 8.0))
	demo_panel.anchor_left = 0.5
	demo_panel.anchor_right = 0.5
	demo_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	demo_panel.offset_top = 62
	demo_panel.visible = false
	root.add_child(demo_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	demo_panel.add_child(vb)
	vb.add_child(UiKit.caps("Fire support demo · pick one, click the map, drag sets the run-in", 12, UiKit.ACCENT))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	vb.add_child(g)
	for k in Defs.DEMO_SUPPORT:
		var b := Button.new()
		b.text = String(Defs.SUPPORT[k].name)
		b.tooltip_text = String(Defs.SUPPORT[k].desc)
		b.custom_minimum_size = Vector2(150, 34)
		b.focus_mode = Control.FOCUS_NONE
		var kk: String = k
		b.pressed.connect(func() -> void:
			Sfx.ui("click")
			world.input.cancel_modes()
			world.input.ability = "demo:" + kk)
		g.add_child(b)


func mode_text() -> String:
	var inp := world.input
	if inp == null:
		return ""
	if inp.aiming_fire_mission():
		return fire_mission_text(inp)
	if inp.ability.begins_with("support:") or inp.ability.begins_with("demo:"):
		var k := inp.ability.get_slice(":", 1)
		var shp := String(Defs.SUPPORT.get(k, {}).get("shape", "circle"))
		return "%s: click the target%s  -  right-click cancels" % [String(Defs.SUPPORT.get(k, {}).get("name", k)), " and drag to set the direction it runs in" if shp in ["line", "strafe", "sweep"] else ""]
	if inp.place_kind != "":
		var rk := Keys.label("rotate_build")
		return "Placing %s  -  left-click to build, drag for a line, %sShift+wheel rotates, right-click cancels" % [Defs.BUILDINGS[inp.place_kind].name, (rk + " / ") if rk != "" else ""]
	if inp.order_mode == "assault":
		return "Attack-move: click where to push (drag to face)  -  they bound forward cover to cover and fight what they meet"
	if inp.order_mode == "defend":
		return "Defend: click the ground to hold, drag to set the facing  -  they spread out into the best cover there"
	if inp.order_mode == "rope":
		return "Fast-rope: click where the men go down the ropes  -  she hovers there until the last is off; right-click cancels"
	if inp.order_mode.begins_with("intent:"):
		var ik := inp.order_mode.trim_prefix("intent:")
		return "Delegate · %s: %s  -  right-click cancels" % [String(INTENTS[ik][0]), String(INTENTS[ik][2]).get_slice(".", 0)]
	if inp.ability != "":
		match inp.ability:
			"frag":
				return "Left-click to throw a grenade"
			"smoke":
				return "Left-click to throw smoke"
			"mortar_he", "pit_he":
				return "Left-click: mortar fire mission (HE)"
			"arty_he":
				return "Left-click: artillery fire mission"
			"blow_bridge":
				return "Blow a bridge: click the bridge  -  the engineers lay charges under its middle, then pull back up the road (one your side has rigged goes at once)"
			"rig_bridge":
				return "Rig a bridge: click the bridge  -  the engineers lay the charges and leave them ready to fire with Blow bridge"
			"mortar_illum", "pit_illum":
				return "Left-click: mortar fire mission (illumination)"
			_:
				return "Left-click: mortar fire mission (smoke)"
	return ""


## How a fire mission is aimed, in the mode line: what it is, its sheaf and
## rounds, and the keys that change them.
static func fire_mission_text(inp: PlayerInput) -> String:
	var what := ""
	var k := inp.ability.get_slice(":", 1) if inp.ability.contains(":") else ""
	if k != "":
		what = String(Defs.SUPPORT.get(k, {}).get("name", k))
	else:
		what = {"he": "Mortar fire mission (HE)", "smoke": "Mortar fire mission (smoke)", "illum": "Mortar fire mission (illumination)"}.get(inp.ability.get_slice("_", 1), "Fire mission")
		if inp.ability == "arty_he":
			what = "Artillery fire mission"
	var sheaf := String({FireMission.POINT: "converged", FireMission.AREA: "open", FireMission.LINE: "linear"}.get(inp.fm_sheaf_now(), ""))
	var keys := "drag for a linear sheaf"
	if not inp.ability.ends_with("_illum") and k != "barrage" and inp.fm_gun() != "rockets":
		keys += ", %s %s" % [Keys.label("fire_mission"), "screen / one spot" if k == "smoke" else "converged / open"]
	if k == "" and not inp.ability.ends_with("_illum"):
		keys += ", Shift+wheel rounds"
	return "%s · %d rounds, %s sheaf: click the target, %s  -  right-click cancels" % [what, inp.fm_rounds_now(), sheaf, keys]


func _update_card() -> void:
	var inp := world.input
	var key := ""
	var st: Structure = null
	var soldiers := inp.selected_soldiers() if inp.has_units() else []
	var stance := -2
	var roe := -2
	var prio := -2
	if inp.sel_unit != 0:
		key = "unit:%d" % inp.sel_unit
	elif inp.has_units():
		key = "units:%s" % ("inf" if not inp.sel_squads.is_empty() else "veh")
		if PlayerInput.has_mortar(soldiers):
			key += ":mortar"
		if selection_delegated():
			key += ":xo"
	elif inp.sel_structure != 0:
		st = world.entity(inp.sel_structure) as Structure
		if st:
			key = "st:%d:%s:%s:%d" % [st.eid, st.skind, str(st.built), st.team]
			if st.skind == "research":
				key += str(world.team_info[world.local_team].get("up", []) if world.local_team >= 0 else [])
			if st.skind == "tunnel":
				for t in world.structures:
					if t.skind == "tunnel" and t.team == st.team and t.built:
						key += ":%d" % t.eid
	if key.begins_with("unit:") or key.begins_with("units:"):
		stance = inp.standing_for("stance", soldiers)
		roe = inp.standing_for("roe", soldiers)
		prio = inp.standing_for("prio", soldiers)
		key += ":%d,%d,%d" % [stance, roe, prio]
		if key.begins_with("units:veh"):
			for id in inp.sel_vehicles:
				var sv := world.entity(int(id)) as Vehicle
				if sv:
					key += ":%d%s" % [sv.smoke_left if sv.has_smoke() else -1, str(sv.pax)]
					key += ":%d,%d" % [sv.aps_left, sv.cram_left]
	if st and Defs.BUILDINGS.get(st.skind, {}).has("produces") and world.local_team >= 0:
		key += str(world.team_info[world.local_team].get("up", []))  # research unlocks vehicle tiers
	if not key.begins_with("units:inf") and not (_card_page.begins_with("prod:") and key == _page_base) and not (_card_page == "intent" and key.begins_with("units:")):
		_card_page = "main"
	_page_base = key
	key += "|" + _card_page
	if key == _card_key:
		return
	_card_key = key
	for c in card.get_children():
		c.queue_free()
	for c in standing.get_children():
		c.queue_free()
	card_title.text = ""
	var lt := world.local_team
	if lt < 0:
		return
	if key.begins_with("unit:"):
		var su: Soldier = world.entity(inp.sel_unit) as Soldier
		card_title.text = "Orders · %s" % (su.sname if su else "")
		_button("Grenade", Keys.label("grenade"), "Throw a frag grenade at a spot.", func() -> void: inp.ability = "frag")
		_button("Smoke", Keys.label("smoke"), "Throw smoke to block line of sight.", func() -> void: inp.ability = "smoke")
		_button("Hold", Keys.label("hold"), "Stop right here.", func() -> void: inp.hold())
		_button("Fall back", Keys.label("retreat"), "Run back to the nearest FOB.", func() -> void: inp.retreat())
		_button("Squad", "", "Select his whole squad again (any squad order brings him back in).", func() -> void:
			var s2: Soldier = world.entity(inp.sel_unit) as Soldier
			if s2 and s2.sid != 0:
				inp.clear_selection()
				inp.sel_squads.append(s2.sid))
		_infantry_standing(inp, stance, roe)
	elif key.begins_with("units:") and _card_page == "intent":
		card_title.text = "Delegate · the XO carries it out"
		_button("Back", "‹", "Back to orders.", func() -> void: _card_page = "main")
		for ik in INTENTS:
			if ik == "ambush" and inp.sel_squads.is_empty():
				continue
			var row: Array = INTENTS[ik]
			var mode: String = "intent:" + ik
			_button(String(row[0]), Keys.label(String(row[1])), String(row[2]) + "\nAny order of your own to one of them takes it back.", func() -> void: inp.cancel_modes(); inp.order_mode = mode)
		if key.contains(":xo"):
			_button("Take back", Keys.label("take_back"), "Take the selected units back from the XO: they carry on with what they were last doing until you give them an order.", func() -> void: inp.take_back())
	elif key.begins_with("units:inf"):
		if _card_page == "main":
			card_title.text = "Orders"
			_button("Attack-move", Keys.label("attack_move"), "Push to a spot in bounds, one fire team moving while the other covers. They stop to fight anything they meet, then dig in at the objective. (Ctrl+right-click)", func() -> void: inp.cancel_modes(); inp.order_mode = "assault")
			_button("Defend", Keys.label("defend"), "Hold an area: the squad spreads into the best cover there facing the way you drag, and stays put.", func() -> void: inp.cancel_modes(); inp.order_mode = "defend")
			_button("Delegate", Keys.label("delegate"), "Command by intent: hand the selection to your XO to hold a sector, take an objective, screen, wait in reserve or ambush a road. He places them, orders them and reports.", func() -> void: _card_page = "intent")
			if key.contains(":xo"):
				_button("Take back", Keys.label("take_back"), "Take the selected units back from the XO: they carry on with what they were last doing until you give them an order.", func() -> void: inp.take_back())
			_button("Base", "Build", "FOBs, barracks, factory, medic tent, research...", func() -> void: _card_page = "base")
			_button("Defenses", "Build", "Trenches, sandbags, wire, mines, nests, mortar pits, bunkers...", func() -> void: _card_page = "def")
			if key.contains(":mortar"):
				_button("Mortar HE", Keys.label("fire_mission"), "Fire mission: 4 high-explosive rounds, 25-140 m. Click for one spot, drag for a line; while aiming, %s again spreads them over an area and Shift+wheel sets the rounds. The crew call the shot and, five seconds out, the splash." % Keys.label("fire_mission"), func() -> void: inp.ability = "mortar_he")
				_button("Mortar smoke", "", "Fire mission: 4 smoke rounds to screen an advance or a rescue.", func() -> void: inp.ability = "mortar_smoke")
				_button("Mortar illum", "", "Fire mission: 2 star shells, one after the other, over a spot: flares on parachutes that light the ground for most of a minute. At night whoever is in their light is seen as far as by day, on both sides.", func() -> void: inp.ability = "mortar_illum")
			if inp.selection_can_demolish():
				_button("Blow bridge", Keys.label("demolish"), "Engineers: click a bridge, anybody's. They go out onto it and lay charges under its middle spans (longer for stone), then everyone pulls back up the road before it goes. A bridge your side has rigged goes at once.", func() -> void: inp.ability = "blow_bridge")
				_button("Rig bridge", Keys.label("rig_bridge"), "Engineers: click a bridge. They lay the charges and pull back, leaving them ready: Blow bridge on it fires them in a moment, when the enemy comes.", func() -> void: inp.ability = "rig_bridge")
			_button("Grenade", Keys.label("grenade"), "Throw a frag grenade at a spot.", func() -> void: inp.ability = "frag")
			_button("Smoke", Keys.label("smoke"), "Throw smoke to block line of sight.", func() -> void: inp.ability = "smoke")
			_button("Retreat", Keys.label("retreat"), "Run back to the nearest FOB, keeping clear of known enemy fire. Retreating men shrug off half the suppression.", func() -> void: inp.retreat())
			_button("Hold", Keys.label("hold"), "Stop and hold position here.", func() -> void: inp.hold())
			_infantry_standing(inp, stance, roe)
		else:
			card_title.text = "Build %s" % ("base" if _card_page == "base" else "defences")
			_button("Back", "‹", "Back to orders.", func() -> void: _card_page = "main")
			for kind in Defs.BUILD_MENU[lt]:
				if (kind in BASE_KINDS) != (_card_page == "base"):
					continue
				var d: Dictionary = Defs.BUILDINGS[kind]
				var where := " Goes up anywhere: no FOB needed." if kind in Defs.FIELD_DEFENCES else ""
				_button(d.name, str(d.cost), "%s\nCost %d supply. Build time %ds (engineers are twice as fast).%s" % [d.desc, d.cost, int(d.time), where], func() -> void: inp.start_place(kind))
	elif key.begins_with("units:veh"):
		card_title.text = "Vehicle orders"
		_button("Attack-move", Keys.label("attack_move"), "Drive to a spot, halting for a steady shot at anything in range on the way. Troops inside dismount when the enemy is close.", func() -> void: inp.cancel_modes(); inp.order_mode = "assault")
		_button("Delegate", Keys.label("delegate"), "Command by intent: hand the selection to your XO to hold a sector, take an objective, screen or wait in reserve.", func() -> void: _card_page = "intent")
		if key.contains(":xo"):
			_button("Take back", Keys.label("take_back"), "Take the selected vehicles back from the XO.", func() -> void: inp.take_back())
		if inp.selection_has_arty():
			_button("Fire mission", Keys.label("fire_mission"), "Artillery: click a spot in range for a salvo there, or drag a line to spread it along one; while aiming, %s again opens the sheaf over an area and Shift+wheel sets the rounds. They also fire on their own at anything your side has spotted." % Keys.label("fire_mission"), func() -> void: inp.ability = "arty_he")
		_button("Hold", Keys.label("hold"), "Stop moving.", func() -> void: inp.hold())
		_button("Retreat", Keys.label("retreat"), "Drive back to the nearest FOB.", func() -> void: inp.retreat())
		_vehicle_orders(inp)
		_standing_row("Fire", "fire_discipline", ["Free", "Return", "Hold"], roe,
			"Fire at will; return fire only once shot at; or hold fire - not a round unless the enemy is on top of it (within 22 m) or is the target you gave. Smoke and getting out of a missile's way are the crew's own.",
			func(i: int) -> void: inp.set_standing("roe", i))
		_standing_row("Target", "target_priority", ["Auto", "Armour", "Infantry"], prio,
			"What the crew shoots at first: their own judgement; armour (the main gun saved for vehicles); or infantry (high explosive on men in the open).",
			func(i: int) -> void: inp.set_standing("prio", i))
	elif st and st.team == lt and st.built:
		var def: Dictionary = Defs.BUILDINGS.get(st.skind, {})
		if def.has("produces"):
			var items: Array = def.produces[lt]
			var have: Array = world.team_info[lt].get("up", [])
			var cats := []
			for item in items:
				var c := _prod_cat(item)
				if not c in cats:
					cats.append(c)
			var page := _card_page.trim_prefix("prod:") if _card_page.begins_with("prod:") else ""
			if cats.size() > 1 and items.size() > 9 and page == "":
				# a long list: pick a category first
				card_title.text = "Train · RMB sets the rally point"
				for c in cats:
					var n := 0
					var open_n := 0
					for item in items:
						if _prod_cat(item) == c:
							n += 1
							if Defs.locked_by(lt, item, have) == "":
								open_n += 1
					var cc: String = c
					_button(PROD_CATS[cc][0], "%d/%d" % [open_n, n], "%s\n%d of %d unlocked; the doctrine tree (%s) opens the rest." % [PROD_CATS[cc][1], open_n, n, Keys.label("doctrine")], func() -> void: _card_page = "prod:" + cc)
			else:
				card_title.text = ("Train %s · RMB sets the rally point" % String(PROD_CATS[page][0]).to_lower()) if page != "" else "Train · RMB sets the rally point"
				if page != "":
					_button("Back", "‹", "Back to the categories.", func() -> void: _card_page = "main")
				for item in items:
					if page != "" and _prod_cat(item) != page:
						continue
					var d2: Dictionary = Defs.SQUADS[item] if Defs.SQUADS.has(item) else Defs.VEHICLES[item]
					var sid := st.eid
					var research := Defs.locked_by(lt, item, have)
					if research != "":
						var lb := _button(d2.name, "locked", "%s\nLocked: research %s in the doctrine tree (%s)." % [d2.desc, research, Keys.label("doctrine")], func() -> void: toggle_doctrine())
						lb.disabled = true
					else:
						_button(d2.name, str(d2.cost), "%s\nCost %d, %ds." % [d2.desc, d2.cost, int(d2.time)], func() -> void: world.send_cmd({"t": "train", "building": sid, "item": item}))
			_button("Cancel", "", "Cancel the last item in the queue (refunded).", func() -> void: world.send_cmd({"t": "cancel", "building": st.eid}))
		elif st.skind == "research":
			card_title.text = "Research · the doctrine tree"
			_button("Doctrine", Keys.label("doctrine"), "The whole tree: land, air, sea and the infantry's kit, what each step needs and what it unlocks.", func() -> void: toggle_doctrine())
			var have: Array = world.team_info[lt].get("up", [])
			for k in Defs.UPGRADES:
				var u: Dictionary = Defs.UPGRADES[k]
				if not lt in u.teams or k in have:
					continue
				var is_ready := true
				for rq in Defs.requires_of(k):
					if not rq in have:
						is_ready = false
				if not is_ready:
					continue
				var sid2 := st.eid
				_button(u.name, str(u.cost), "%s\nCost %d, %ds." % [u.desc, u.cost, int(u.time)], func() -> void: world.send_cmd({"t": "research", "building": sid2, "item": k}))
		elif st.skind == "mortar_pit":
			card_title.text = "Mortar pit · fires on spotted enemies"
			_button("Fire HE", "", "Fire mission: 6 high-explosive rounds, 30-160 m. Click for one spot, drag for a line; while aiming, %s again spreads them over an area and Shift+wheel sets the rounds." % Keys.label("fire_mission"), func() -> void: inp.ability = "pit_he")
			_button("Fire smoke", "", "Fire mission: 6 smoke rounds. Drag a line to lay a screen along it.", func() -> void: inp.ability = "pit_smoke")
			_button("Fire illum", "", "Fire mission: 2 star shells over a spot, flares that light the ground for most of a minute. At night whoever is under them is seen as far as by day.", func() -> void: inp.ability = "pit_illum")
		elif st.skind == "tunnel":
			card_title.text = "Tunnel network"
			_button("Exit here", "", "Bring everyone inside back out at this entrance.", func() -> void: world.send_cmd({"t": "tunnel_exit", "building": st.eid, "exit": st.eid}))
			for t in world.structures:
				if t.skind == "tunnel" and t.team == lt and t.built and t != st:
					var ex: int = t.eid
					_button("Exit " + Defs.grid_ref(t.position), "", "Move everyone inside to the entrance at %s." % Defs.grid_ref(t.position), func() -> void: world.send_cmd({"t": "tunnel_exit", "building": st.eid, "exit": ex}))


## The standing orders for men (one picked out, or whole squads): stance and
## fire discipline, each a row of segments with the one in force filled (none
## filled when the selection differs).
func _infantry_standing(inp: PlayerInput, stance: int, roe: int) -> void:
	_standing_row("Stance", "stance", ["Auto", "Prone", "Crouch", "Stand"], stance,
		"Auto: their own judgement. Prone: down on the ground, crawling at a walk. Crouch: kept low. Stand: up, unless pinned. Hitting the dirt and deep water still win.",
		func(i: int) -> void: inp.set_standing("stance", i))
	_standing_row("Fire", "fire_discipline", ["Free", "Return", "Hold"], roe,
		"Free: fire at will. Return: only once they (or their squad) are shot at. Hold: not a shot, grenade or rocket - unless an enemy gets within 15 m, or is the one you told them to attack.",
		func(i: int) -> void: inp.set_standing("roe", i))


## Smoke and dismounting for the selected vehicles: the dischargers with the
## salvoes left; everyone out, half of them (a fire team), or one squad of
## several aboard.
func _vehicle_orders(inp: PlayerInput) -> void:
	var smokes := -1
	var aps := -1
	var aps_of := 0
	var cram := -1
	var cram_of := 0
	var pax: Array = []
	var men := 0
	var with_pax := 0
	for id in inp.sel_vehicles:
		var v := world.entity(int(id)) as Vehicle
		if v == null or v.gone:
			continue
		if int(v.vdef.get("armor", 0)) >= 1 and not v.is_air():
			smokes = maxi(smokes, v.smoke_left)
		if v.vdef.has("aps"):
			aps = maxi(aps, 0) + v.aps_left
			aps_of += int(v.vdef.aps.n)
		if v.vdef.has("cram"):
			cram = maxi(cram, 0) + v.cram_left
			cram_of += int(v.vdef.cram.n)
		if not v.pax.is_empty():
			with_pax += 1
			pax = v.pax
			for row in v.pax:
				men += int(row[1])
	if smokes >= 0:
		var sb := _button("Smoke", Keys.label("smoke"), "Fire the smoke dischargers now: a wall of smoke towards the nearest threat (or the way the turret points). %d salvo%s left; the crew also fire them on their own at a missile launch." % [smokes, "" if smokes == 1 else "es"], func() -> void: inp.pop_smoke())
		sb.disabled = smokes <= 0
		(sb.get_meta("name") as Label).text = "SMOKE %d" % smokes
	# what is left to shoot rounds down with: a readout, not an order (the
	# systems fire on their own)
	if aps >= 0:
		var ab := _button("APS", str(aps), "Active protection: %d of %d charges left. Each shoots down one rocket or guided missile a few metres off the hull, with a pause before the next - a volley, a missile diving on the roof or a tank gun gets through. Men standing by the tank are hurt by the burst. An ammo truck reloads it." % [aps, aps_of], func() -> void: pass)
		ab.disabled = true
	if cram >= 0:
		var cb := _button("C-RAM", str(cram), "Counter-rocket, artillery and mortar gun: %d of %d bursts left. Halted, it fires on enemy shells, rockets and missiles coming into the 60 m round it: it gets most of a mortar's or a gun's rounds, but a rocket salvo saturates it. An ammo truck refills it." % [cram, cram_of], func() -> void: pass)
		cb.disabled = true
	if men == 0:
		return
	_button("Dismount", Keys.label("dismount"), "Drop the ramp: all %d inside get out and dig in." % men, func() -> void: world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles}))
	if inp.selection_can_rope():
		_button("Fast-rope", Keys.label("fast_rope"), "Then click a spot: the helicopter hovers over it and the men slide down two ropes, a pair every second or so, and form up underneath. It needs no clear ground to land on - a street, a yard, a wood - but she is a still target until the last man is off. Order her away and whoever is still aboard stays aboard.", func() -> void: inp.cancel_modes(); inp.order_mode = "rope")
	if with_pax != 1:
		return
	if men >= 2:
		var half := (men + 1) / 2
		_button("Drop %d" % half, "", "Drop a fire team: %d of the %d get out and hold by the vehicle, the rest stay aboard until you dismount them or it moves on." % [half, men], func() -> void: world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles, "n": half}))
	if pax.size() >= 2:
		for row in pax:
			var sq_id := int(row[0])
			var nm := String(row[2]) if String(row[2]) != "" else "squad"
			_button("Drop " + nm, str(int(row[1])), "Only %s gets out (%d men); the others stay aboard." % [nm, int(row[1])], func() -> void: world.send_cmd({"t": "dismount", "vehicles": inp.sel_vehicles, "squad": sq_id}))


## A standing order under the grid: its key in a box, its name in capitals,
## and its choices as segments (UiSeg) with the one in force filled.
func _standing_row(label: String, action: String, items: Array, sel: int, tip: String, cb: Callable) -> void:
	if sel == -2:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.tooltip_text = tip
	if Keys.label(action) != "":
		var kb := _key_box(Keys.label(action).to_upper())
		kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(kb)
	var l := UiKit.caps(label, 12, UiKit.TEXT, 600, 1)
	l.custom_minimum_size.x = 58
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	var seg := UiSeg.make(items, sel, 10)
	seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seg.set_tooltip(tip)
	seg.changed.connect(func(i: int) -> void: cb.call(i); _card_key = "")
	row.add_child(seg)
	standing.add_child(row)


## Which production page an item is on.
func _prod_cat(item: String) -> String:
	if Defs.SQUADS.has(item):
		return "inf"
	var d: Dictionary = Defs.VEHICLES.get(item, {})
	if d.has("cat"):
		return String(d.cat)
	match String(d.get("base", "")):
		"tank", "afv":
			return "armour"
		"spaa", "arty":
			return "support"
		"supply", "util", "ugv":
			return "logistics"
		"attack_heli", "lift_heli", "uav":
			return "air"
	return "light"


## An order in the orders grid (docs/UI.md, Keys): its key in a box, its name
## in capitals, and (for a build, a train or a page) its cost or a mark at the
## end. A key fills with the accent while its order is the one in hand.
func _button(text: String, sub: String, tip: String, cb: Callable) -> Button:
	var b := Button.new()
	b.tooltip_text = tip
	b.custom_minimum_size = CARD_BTN
	b.focus_mode = Control.FOCUS_NONE
	var n := UiKit.box(Color(0, 0, 0, 0), 0, Color(0, 0, 0, 0), 0, 0.0)
	var h := UiKit.box(UiKit.fa(UiKit.TEXT, 0.05), 0, Color(0, 0, 0, 0), 0, 0.0)
	for st: String in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, n)
	for st: String in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, h)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var is_key := sub != "" and not sub.is_valid_int() and sub != "Build" and sub != "‹" and not sub.begins_with("tier ") and not sub.ends_with(" types")
	var kb: PanelContainer = null
	if is_key:
		kb = _key_box(sub.to_upper())
		kb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(kb)
	var danger := text in ["Retreat", "Fall back", "Cancel"]
	var l := UiKit.caps(text, 12, UiKit.BAD if danger else UiKit.TEXT, 600, 1)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	if sub != "" and not is_key:
		var tag := sub
		if sub == "Build":
			tag = "›"
		elif sub.begins_with("tier "):
			tag = "T" + sub.trim_prefix("tier ")
		elif sub.ends_with(" types"):
			tag = sub.trim_suffix(" types")
		var sl := UiKit.mono_label(tag, 11, UiKit.FAINT)
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sl)
	b.set_meta("name", l)
	if kb:
		b.set_meta("key", kb)
	b.set_meta("order", text)
	b.pressed.connect(func() -> void: Sfx.ui("click"); cb.call(); _card_key = "")
	card.add_child(b)
	return b


## Which order is in hand (attack-move, defend, a grenade, a fire mission):
## its key in the orders grid fills with the accent.
func _card_active() -> void:
	var inp := world.input
	if inp == null:
		return
	var hand := {"Attack-move": inp.order_mode == "assault", "Defend": inp.order_mode == "defend", "Grenade": inp.ability == "frag",
		"Fast-rope": inp.order_mode == "rope",
		"Hold sector": inp.order_mode == "intent:hold", "Take objective": inp.order_mode == "intent:take", "Screen": inp.order_mode == "intent:screen",
		"Reserve": inp.order_mode == "intent:reserve", "Ambush": inp.order_mode == "intent:ambush",
		"Smoke": inp.ability == "smoke", "Mortar HE": inp.ability == "mortar_he", "Mortar smoke": inp.ability == "mortar_smoke",
		"Mortar illum": inp.ability == "mortar_illum", "Fire illum": inp.ability == "pit_illum",
		"Fire mission": inp.ability == "arty_he", "Blow bridge": inp.ability == "blow_bridge", "Rig bridge": inp.ability == "rig_bridge", "Fire HE": inp.ability == "pit_he", "Fire smoke": inp.ability == "pit_smoke"}
	for b in card.get_children():
		if not b.has_meta("key"):
			continue
		var on: bool = hand.get(String(b.get_meta("order")), false)
		if on == b.get_meta("on", false):
			continue
		b.set_meta("on", on)
		var kb: PanelContainer = b.get_meta("key")
		var sb := UiKit.box(UiKit.ACCENT if on else Color(0, 0, 0, 0), 0, UiKit.ACCENT if on else UiKit.RULE2, 1, 0.0)
		sb.content_margin_left = 5
		sb.content_margin_right = 5
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		kb.add_theme_stylebox_override("panel", sb)
		(kb.get_child(0) as Label).add_theme_color_override("font_color", UiKit.ON_ACCENT if on else UiKit.TEXT)
		(b.get_meta("name") as Label).add_theme_color_override("font_color", UiKit.ACCENT if on else UiKit.TEXT)


var _menu_vb: VBoxContainer


## The pause dialog fits its rows exactly: the last one ends at the bottom edge,
## with no empty ink under it.
func _fit_menu() -> void:
	if _menu_vb == null:
		return
	var sb := menu_panel.get_theme_stylebox("panel")
	var h := _menu_vb.get_combined_minimum_size().y + (sb.get_minimum_size().y if sb else 0.0)
	UiKit.fit_center(menu_panel, Vector2(340, ceilf(h)))
