class_name HudTrackpad
extends Control
## The trackpad tools: a column of buttons beside the map layers for a Mac
## played with its trackpad alone, no keyboard. Each stands in for a key the
## trackpad hasn't got: Esc (back out, then the menu), a middle-mouse drag
## (the view dial: drag to turn and tilt, click to square up), Shift and
## Option (latched on until clicked off, so clicks read as if they were held),
## and the panels' keys. Settings > Interface > Trackpad tools shows it (on
## by default on a Mac). The control groups have a strip of their own
## (HudGroups).

const S := 30.0
const GAP := 4.0
## Eight at most: a taller column runs up into the fire support above the minimap.
## [id, tooltip, icon]. "follow" turns into "turn" while a building is being placed.
const ITEMS := [
	["back", "Back / menu  (Esc)\nCancels the order or building you're placing, then lets go of the selection; with nothing left, opens the menu (settings, controls, field manual).", "back"],
	["view", "View dial\nDrag up, down or sideways to tilt and turn the camera; click to square the view up.", "view"],
	["shift", "Add  (Shift)\nWhile lit, clicks add to the selection and men sent somewhere run, as with Shift held. Two fingers turn a building being placed, or set a fire mission's rounds.", "shift"],
	["alt", "One man and pings  (Option)\nWhile lit, a click on one of your men picks him out alone, a click on the ground pings it for your side, and a right-drag draws on the map.", "alt"],
	["follow", "Follow the selection\nThe camera keeps the selected units in view until you pan away.", "follow"],
	["drop", "Your soldier\nThen click the ground where he should come down: the barracks opens to kit him out and send him in. With him on the field already, the click puts you back in him.", "drop"],
	["orbat", "Order of battle\nEvery squad and vehicle on your side, and what each is doing.", "orbat"],
	["doctrine", "Doctrine tree\nResearch: what each step costs, needs and unlocks.", "doctrine"],
]
const TURN_TIP := "Turn the building 90°\nTwo fingers with Add lit turn it 45° at a time."

var hud: Hud
var _hover := -1
var _dial := false  # dragging the view dial
var _dial_moved := 0.0  # how far it's been dragged (a click doesn't turn)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(S, height())


static func height() -> float:
	return S * ITEMS.size() + GAP * (ITEMS.size() - 1)


## Whether the column is wanted: the setting, in a battle with a commander's camera.
static func wanted() -> bool:
	return bool(Settings.get_v("trackpad_tools"))


func _inp() -> PlayerInput:
	return hud.world.input if hud != null and hud.world != null else null


func _placing() -> bool:
	var inp := _inp()
	return inp != null and inp.place_kind != ""


func _index(p: Vector2) -> int:
	for i in ITEMS.size():
		if Rect2(0, i * (S + GAP), S, S).has_point(p):
			return i
	return -1


func _tip(i: int) -> String:
	if ITEMS[i][0] == "follow" and _placing():
		return TURN_TIP
	return String(ITEMS[i][1])


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _dial:
			_dial_moved += mm.relative.length()
			if _dial_moved > 3.0 and hud.world.cam != null:
				hud.world.cam.turn_tilt(mm.relative * 1.6)
			accept_event()
			return
		var h := _index(mm.position)
		if h != _hover:
			_hover = h
			tooltip_text = _tip(h) if h >= 0 else ""
			queue_redraw()
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		var i := _index(mb.position)
		if not mb.pressed:
			if _dial and _dial_moved <= 3.0 and hud.world.cam != null:
				hud.world.cam.reset_view()
			_dial = false
			accept_event()
			queue_redraw()
			return
		if i < 0:
			return
		accept_event()
		var id := String(ITEMS[i][0])
		if id == "view":
			_dial = true
			_dial_moved = 0.0
		else:
			press(id)
		queue_redraw()


## Does what a button does (the tests press them by id).
func press(id: String) -> void:
	var inp := _inp()
	match id:
		"back":
			if inp != null:
				inp.escape()
			else:
				hud.toggle_menu()
		"view":
			if hud.world.cam != null:
				hud.world.cam.reset_view()
		"shift":
			if inp != null:
				inp.shift_latch = not inp.shift_latch
		"alt":
			if inp != null:
				inp.alt_latch = not inp.alt_latch
		"follow":
			if inp != null and inp.place_kind != "":
				inp.place_yaw += PI * 0.5
			elif hud.world.cam != null:
				hud.world.cam.toggle_follow()
		"drop":
			if inp != null:
				inp.aim_drop()
		"orbat":
			hud.toggle_orbat()
		"doctrine":
			hud.toggle_doctrine()
	Sfx.ui("click")


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and not _dial:
		_hover = -1
		queue_redraw()


func _lit(id: String) -> bool:
	var inp := _inp()
	match id:
		"shift":
			return inp != null and inp.shift_latch
		"alt":
			return inp != null and inp.alt_latch
		"follow":
			return hud.world.cam != null and hud.world.cam.follow and not _placing()
		"drop":
			return inp != null and inp.ability == "drop"
		"orbat":
			return hud.orbat != null and hud.orbat.visible
		"doctrine":
			return hud.doctrine != null and hud.doctrine.visible
		"view":
			return _dial
	return false


## As the layer column: plain line icons, faint when off, the accent when on,
## lit under the cursor. No boxes.
func _draw() -> void:
	for i in ITEMS.size():
		var id := String(ITEMS[i][0])
		var r := Rect2(0, i * (S + GAP), S, S)
		if i == _hover:
			draw_rect(r, UiKit.fa(UiKit.TEXT, 0.06))
		var col := UiKit.ACCENT if _lit(id) else (UiKit.TEXT if i == _hover else UiKit.FAINT)
		var kind := "turn" if id == "follow" and _placing() else String(ITEMS[i][2])
		_icon(kind, r.get_center(), col)


func _icon(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"back":
			# a hooked arrow, back the way it came
			draw_arc(c + Vector2(1, 1), 6.0, -PI * 0.5, PI * 0.5, 12, col, 1.5, true)
			draw_line(c + Vector2(1, -5), c + Vector2(-7, -5), col, 1.5, true)
			MapSymbols.poly(self, PackedVector2Array([c + Vector2(-9, -5), c + Vector2(-4, -9), c + Vector2(-4, -1)]), col)
			draw_line(c + Vector2(1, 7), c + Vector2(-5, 7), col, 1.5, true)
		"view":
			# a compass ring with its north needle: the dial that turns the view
			draw_arc(c, 8.5, 0, TAU, 24, col, 1.3, true)
			var yaw: float = hud.world.cam.yaw if hud.world.cam != null else 0.0
			var n := Vector2(sin(yaw), -cos(yaw))
			var sd := Vector2(-n.y, n.x)
			MapSymbols.poly(self, PackedVector2Array([c + n * 7.0, c + sd * 2.6, c - sd * 2.6]), col)
			draw_line(c - n * 6.0, c, col, 1.2, true)
		"shift":
			# the Shift key's arrow
			draw_polyline(PackedVector2Array([c + Vector2(0, -9), c + Vector2(8, -1), c + Vector2(4, -1), c + Vector2(4, 7),
				c + Vector2(-4, 7), c + Vector2(-4, -1), c + Vector2(-8, -1), c + Vector2(0, -9)]), col, 1.5, true)
		"alt":
			# the Option key's sign
			draw_polyline(PackedVector2Array([c + Vector2(-9, -5), c + Vector2(-4, -5), c + Vector2(3, 6), c + Vector2(9, 6)]), col, 1.5, true)
			draw_line(c + Vector2(2, -5), c + Vector2(9, -5), col, 1.5, true)
		"follow":
			# a target in the crosshair
			draw_arc(c, 6.5, 0, TAU, 20, col, 1.4, true)
			draw_circle(c, 2.0, col)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * 7.0, c + d * 10.0, col, 1.4)
		"turn":
			# a quarter turn
			draw_arc(c, 7.0, -PI * 0.5, PI, 18, col, 1.5, true)
			MapSymbols.poly(self, PackedVector2Array([c + Vector2(-7, -4), c + Vector2(-11, 2), c + Vector2(-3, 2)]), col)
		"drop":
			# a parachute and its lines
			draw_arc(c + Vector2(0, -1), 8.0, PI, TAU, 16, col, 1.5, true)
			draw_line(c + Vector2(-8, -1), c + Vector2(8, -1), col, 1.4)
			draw_line(c + Vector2(-8, -1), c + Vector2(0, 8), col, 1.2, true)
			draw_line(c + Vector2(8, -1), c + Vector2(0, 8), col, 1.2, true)
			draw_circle(c + Vector2(0, 8), 2.0, col)
		"orbat":
			for k in 3:
				var y := c.y - 6.0 + k * 6.0
				draw_rect(Rect2(c.x - 8.0, y - 1.5, 3.0, 3.0), col)
				draw_line(Vector2(c.x - 3.0, y), Vector2(c.x + 8.0, y), col, 1.4)
		"doctrine":
			# a branching tree
			draw_line(c + Vector2(0, 8), c + Vector2(0, -1), col, 1.4)
			draw_line(c + Vector2(0, -1), c + Vector2(-6, -7), col, 1.4, true)
			draw_line(c + Vector2(0, -1), c + Vector2(6, -7), col, 1.4, true)
			for p: Vector2 in [c + Vector2(-6, -7), c + Vector2(6, -7), c + Vector2(0, 8)]:
				draw_circle(p, 2.0, col)
