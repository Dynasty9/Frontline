class_name GodPanel
extends CanvasLayer
## God mode's panel (docs/UI.md): a sheet of flat ink with corner ticks at the
## right edge of the screen, clear of the order of battle and the map. The side, what kind of unit, then the list to pick
## from; under it the heading, whether the battle is held, and the keys. Every
## value is GodMode's: the panel only shows them and passes clicks on.

const W := 260.0

var god: GodMode
var root: Control
var _side: UiSeg
var _cat: UiSeg
var _list: VBoxContainer
var _status: Label
var _heading: Label
var _pause: Button
var _btns := {}  # key -> its button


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
	sheet.offset_bottom = -120.0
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
	_side.changed.connect(func(i: int): god.set_team(i))
	vb.add_child(_side)
	_cat = UiSeg.make(GodMode.CAT_NAMES, GodMode.CATS.find(god.cat))
	_cat.changed.connect(func(i: int): god.set_cat(GodMode.CATS[i]))
	vb.add_child(_cat)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	_heading = UiKit.mono_label("", 11, UiKit.DIM)
	vb.add_child(_heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_pause = UiKit.button("Pause", "secondary", 0.0, 28.0)
	_pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause.pressed.connect(func(): god.toggle_pause())
	row.add_child(_pause)
	var close := UiKit.button("Close", "quiet", 0.0, 28.0)
	close.pressed.connect(func(): god.exit())
	row.add_child(close)
	vb.add_child(row)
	var keys := UiKit.mono_label("CLICK  place   R-CLICK  remove\n%s / SHIFT+WHEEL  turn   %s  side\n%s  remove   ESC  drop / leave" % [
		Keys.label("god_turn"), Keys.label("god_side"), Keys.label("god_remove")], 10, UiKit.FAINT)
	vb.add_child(keys)
	god.changed.connect(_sync)
	_fill()
	_sync()


## The list for the side and kind chosen.
func _fill() -> void:
	for c in _list.get_children():
		c.queue_free()
	_btns.clear()
	for k in GodMode.catalog(god.team, god.cat):
		var b := UiKit.button(GodMode.label_of(god.cat, k), "quiet", 0.0, 24.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.tooltip_text = String(_def(k).get("desc", ""))
		b.pressed.connect(func(): god.pick(k))
		_list.add_child(b)
		_btns[k] = b


func _def(k: String) -> Dictionary:
	var table: Dictionary = {"soldier": Defs.UNITS, "squad": Defs.SQUADS, "vehicle": Defs.VEHICLES}.get(god.cat, {})
	return table.get(k, {})


var _shown := ""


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
	var deg := wrapi(roundi(-rad_to_deg(god.yaw)), 0, 360)
	_heading.text = ("HEADING %03d°" % deg) if god.key != "" else "NOTHING PICKED: A CLICK REMOVES"
	_status.text = "PAUSED" if god.held() else "LIVE"
	_pause.text = "RESUME" if god.held() else "PAUSE"
	# (a battle with others in it never stops for one player)
	_pause.disabled = god.world.director == null or not god.world.director.can_control_time()
	_pause.tooltip_text = "" if not _pause.disabled else "Only a battle you're playing alone can be paused."
