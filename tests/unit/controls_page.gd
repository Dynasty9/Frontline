extends "res://tests/lib/input_test.gd"


func test_waiting_for_a_key_leaves_the_other_rows_alone() -> void:
	var page := ControlsPage.new()
	add_child(page)
	page._search.text = "camera"
	page._filter()
	var up: Button = page._rows.cam_up.btns[0]
	var down: Button = page._rows.cam_down.btns[1]
	var other: Button = page._rows.cam_left.btns[0]
	var first := up.text
	var second := down.text
	var restyled := []
	other.theme_changed.connect(func() -> void: restyled.append(true))
	up.pressed.emit()
	eq(up.text, "PRESS A KEY")
	down.pressed.emit()
	eq(up.text, first)
	eq(down.text, "PRESS A KEY")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	page._input(escape)
	eq(down.text, second)
	check(not Keys.capturing, "Escape releases the keyboard")
	up.pressed.emit()
	page._assign(Keys.get_bind("cam_up", 0))
	eq(up.text, first)
	check(restyled.is_empty(), "waiting, cancelling and keeping the same key leave unrelated buttons alone")
	eq(page._search.text, "camera")
	page.free()


func test_changed_bindings_still_update_the_whole_filtered_list() -> void:
	var page := ControlsPage.new()
	add_child(page)
	page._search.text = "F12"
	page._filter()
	var up: Button = page._rows.cam_up.btns[0]
	var down: Button = page._rows.cam_down.btns[0]
	Keys.binds.cam_up = [KEY_F12, Keys.NONE]
	Keys.binds.cam_down = [Keys.NONE, Keys.NONE]
	Keys.changed.emit()
	eq(up.text, "F12")
	eq(down.text, "—")
	check(page._rows.cam_up.row.visible and not page._rows.cam_down.row.visible, "the filter follows the new binding")
	page.free()
