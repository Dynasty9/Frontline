extends UnitTest
## Start with the documented controls. Tests may rebind them in memory
## without overwriting the player's bindings or affecting the next test.

var _saved_binds: Dictionary


func before_each() -> void:
	super()
	_saved_binds = Keys.binds
	Keys.binds = {}
	Keys.reset_all(false)


func after_each() -> void:
	Keys.binds = _saved_binds
	super()


static func _key_ev(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code as Key
	e.physical_keycode = code as Key
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _mouse_ev(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.button_mask = (1 << (button - 1)) if down else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()
