class_name HudPauseMenu
extends PanelContainer
## The pause dialog (Esc in a battle): the battle's clock and what battle it
## is, then a list (docs/UI.md, Dialog): Resume, Battle statistics, Settings,
## Field manual, Controls, Leave battle. Hud.toggle_menu opens and shuts it.

var hud: Hud
var _vb: VBoxContainer
var _clock: Label  # the battle's clock
var _ctx: Label  # ...and what battle this is


func build() -> void:
	var vb := VBoxContainer.new()
	_vb = vb
	vb.add_theme_constant_override("separation", 0)
	UiKit.scroll_content(self, vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var t := UiKit.caps("Paused" if hud.world.director and hud.world.director.can_control_time() else "Menu", 12, UiKit.ACCENT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_clock = UiKit.mono_label("", 12, UiKit.DIM)
	head.add_child(_clock)
	_ctx = UiKit.mono_label("", 12, UiKit.FAINT)
	_ctx.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # one line, so the dialog fits its rows
	_ctx.custom_minimum_size.x = 1.0
	vb.add_child(_ctx)
	vb.add_child(UiKit.spacer(14))
	var top_rule := ColorRect.new()
	top_rule.color = UiKit.LINE
	top_rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(top_rule)
	for it: Variant in [["Resume", "Esc", func() -> void: visible = false, false],
			["Battle statistics", Keys.label("tactical"), func() -> void: visible = false; hud.open_stats(), false],
			["Settings", "", func() -> void: visible = false; hud.open_settings(), false],
			["Field manual", Keys.label("manual"), func() -> void: visible = false; hud.open_manual(), false],
			["Controls", Keys.label("help"), func() -> void: visible = false; hud.toggle_help(), false],
			["Leave battle", "", hud._leave, true]]:
		vb.add_child(list_item(String(it[0]), String(it[1]), it[2], bool(it[3])))
	fit()




## The pause dialog's context: the battle's clock and what battle it is.
func show_context() -> void:
	if _clock == null:
		return
	_clock.text = "T+" + UiKit.clock(hud.world.time)
	var what: String = String(hud.world.mission_info.get("op", hud.world.mission_info.get("title", ""))) if not hud.world.mission_info.is_empty() else "Battle"
	var side: String = Defs.TEAM_NAMES[hud.world.local_team] if hud.world.local_team >= 0 else "Observer"
	_ctx.text = ("%s · %s" % [what, side]).to_upper()


## The pause dialog fits its rows exactly: the last one ends at the bottom edge,
## with no empty ink under it.
func fit() -> void:
	if _vb == null:
		return
	var sb := get_theme_stylebox("panel")
	var h := _vb.get_combined_minimum_size().y + (sb.get_minimum_size().y if sb else 0.0)
	UiKit.fit_center(self, Vector2(340, ceilf(h)))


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
