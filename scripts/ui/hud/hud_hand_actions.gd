class_name HudHandActions
extends CanvasLayer
## What the keys do at a vehicle's controls or on foot, as buttons, for a Mac
## played with its trackpad alone. The pointer is the player's eyes there, so
## nothing on the glass can be clicked: a hard pinch in opens this and frees
## the pointer, a click on a button does its action and hands the pointer back
## to looking. Back to the map is the first of them.
##
## The rows are the controls card's own (`PilotHud.controls`), so a vehicle
## offers what it has and nothing else.

## Read as keys held: pressed for a moment, as a tap on the key would.
const TAPS := ["pilot_missile", "pilot_smoke", "foot_reload", "foot_grenade", "foot_jump", "foot_melee"]
const TAP_S := 0.15
## Keys that are held for as long as they're wanted: on until clicked again.
const LATCHES := ["drive_brake", "fly_up", "fly_down", "fly_free_look", "foot_sprint"]
## What the trackpad itself does (looking, two fingers, clicks), or that is
## the way out, which has the first button.
const BY_HAND := ["fly_fwd", "fly_back", "fly_left", "fly_right", "fly_turn_left", "fly_turn_right",
	"drive_fwd", "drive_back", "drive_left", "drive_right", "foot_fwd", "foot_back", "foot_left", "foot_right",
	"pilot_fire", "pilot_fire2", "foot_fire", "foot_aim", "foot_crouch_hold", "pilot_exit", "foot_map"]
const BTN := Vector2(190, 38)

var world: World
var act: Callable  # does an action by its key's id
var leave: Callable  # hands the controls back
var buttons := {}  # id -> its Button


## Opens it over `view`, whose glass is `glass`.
static func open(view: Node, w: World, glass: PilotHud, on_act: Callable, on_leave: Callable) -> HudHandActions:
	var m := HudHandActions.new()
	m.world = w
	m.act = on_act
	m.leave = on_leave
	m.layer = glass.layer + 1
	view.add_child(m)
	m._build(rows_for(glass))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return m


## The card's groups with what needs a button: [[title, [[id, words], ...]], ...].
static func rows_for(glass: PilotHud) -> Array:
	var out := []
	for group: Array in glass.controls():
		var rows := []
		for row: Array in group[1]:
			var id := String(row[0])
			if not id.begins_with("@") and not id in BY_HAND:
				rows.append(row)
		if not rows.is_empty():
			out.append([group[0], rows])
	return out


func _build(groups: Array) -> void:
	var root := UiKit.overlay(self)
	# (everything behind it waits: a click beside the buttons only closes it)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not ev.is_pressed():
			close())
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_SOFT, 0, UiKit.LINE, 1, 16.0))
	mid.add_child(panel)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18)
	panel.add_child(cols)
	var first := _column(cols, "Actions")
	_add(first, "leave", "Back to the map", "primary", func() -> void: leave.call())
	_add(first, "close", "Carry on", "secondary", func() -> void: pass)
	for group: Array in groups:
		var col := _column(cols, String(group[0]))
		for row: Array in group[1]:
			var id := String(row[0])
			var on := id in LATCHES and Keys.touched(id)
			# (a card's aside in brackets would only widen the button)
			var words := "controls card" if id == "help" else String(row[1]).get_slice(" (", 0)
			_add(col, id, words + (": let go" if on else ""), "primary" if on else "secondary", do_action.bind(id))
	var st := HudTrench.state(world)
	if not st.is_empty():
		var col := _column(cols, "Supply %d" % HudTrench.supply(world))
		for it: Array in st.shop:
			_add(col, "buy:" + String(it[0]), "%s  %d" % [it[1], int(it[3])], "secondary", HudTrench.buy.bind(world, it))


func _column(into: Control, title: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(UiKit.header(title))
	into.add_child(col)
	return col


func _add(col: VBoxContainer, id: String, words: String, kind: String, does: Callable) -> void:
	var b := UiKit.button(words, kind, BTN.x, BTN.y)
	b.pressed.connect(func() -> void:
		close()
		does.call())
	buttons[id] = b
	col.add_child(b)


## One of the actions: a tap or a latch on its key, or the view's own doing.
func do_action(id: String) -> void:
	if id in TAPS:
		Keys.touch(id, TAP_S)
	elif id in LATCHES:
		var on := not Keys.touched(id)
		if id == "fly_up" or id == "fly_down":
			Keys.untouch("fly_up")
			Keys.untouch("fly_down")
		if on:
			Keys.touch(id)
		else:
			Keys.untouch(id)
	else:
		act.call(id)


## Shut: the pointer goes back to being his eyes.
func close() -> void:
	if is_queued_for_deletion():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
