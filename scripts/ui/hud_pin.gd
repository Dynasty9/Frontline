class_name HudPin
extends Control
## The one thing always on screen while the side panels are out of sight
## (Hud.reveal): the battle clock and a PANELS switch, top centre. Pressing it
## (or its key, if one is bound) pins every panel up until it's pressed again,
## so nobody has to hunt for an interface that has gone; it shows, lit, while
## the panels are pinned. It never hides itself.

const H := 26.0

var hud: Hud
var _hover := false
var _w := 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "Show the side panels (status, order of battle, fire missions, minimap, log) all the time, or let them hide until the cursor goes to their edge. Tab to focus; Enter or Space to switch."


## Whether the panels are pinned up (Hide side panels off).
static func pinned() -> bool:
	return not bool(Settings.get_v("hud_hide"))


func toggle() -> void:
	Settings.set_v("hud_hide", pinned())
	Sfx.ui("click")
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		# Pointer use must not capture the next ordinary Space/Enter press.
		# Keyboard activation is available after deliberate Tab navigation.
		release_focus()
		toggle()
		accept_event()

	elif ev.is_action_pressed("ui_accept") and not ev.is_echo():
		toggle()
		accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER or what == NOTIFICATION_MOUSE_EXIT:
		_hover = what == NOTIFICATION_MOUSE_ENTER
		queue_redraw()

	elif what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()


## Its width, for centring: the clock, a dot, the key if bound, the word.
func need_w() -> float:
	return _w


func _draw() -> void:
	var on := pinned()
	var t := hud.world.time if hud and hud.world else 0.0
	var clock := "T+%02d:%02d" % [int(t / 60.0), int(t) % 60]
	var x := 10.0
	draw_rect(Rect2(Vector2.ZERO, size), UiKit.fa(UiKit.INK, 0.55))
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), UiKit.ACCENT, false, 1.0)
	if not on:
		# the clock while the status line is out of sight (pinned, it's there)
		x += UiKit.mono_at(self, Vector2(x, 17), clock, 12, UiKit.DIM) + 8.0
		draw_circle(Vector2(x, 13), 1.5, UiKit.FAINT)
		x += 8.0
	var k := Keys.label("panels")
	if k != "":
		x += UiKit.key(self, Vector2(x, 5.0), k.to_upper(), on, 10) + 6.0
	var col := UiKit.ACCENT if on else (UiKit.TEXT if _hover else UiKit.DIM)
	var wx := x
	x += UiKit.caps_at(self, Vector2(x, 17), "Panels", 12, col)
	if on:
		draw_rect(Rect2(wx, H - 3.0, x - wx, 2.0), UiKit.ACCENT)
	elif _hover:
		UiKit.rule(self, Vector2(wx, H - 2.5), Vector2(x, H - 2.5), UiKit.RULE2)
	if absf(_w - (x + 10.0)) > 0.5:
		_w = x + 10.0
		update_minimum_size()
