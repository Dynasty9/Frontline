extends Node
## godot scripts/test/cancel_deploy_test.tscn -- --local-server --team=0 --curtain --prewarm=10
## Press Escape once the client's ground worker has started.

var pressed_at := -1


func _process(_dt: float) -> void:
	var main := get_parent()
	var now := Time.get_ticks_msec()
	if pressed_at < 0 and main.world and main.world._load_step >= 1:
		pressed_at = now
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		get_viewport().push_input(escape)
	if pressed_at >= 0 and not main.world and main.menu.visible and LocalServer.pid <= 0 and get_tree().multiplayer_poll:
		print("CANCEL PASS ms=", now - pressed_at)
		get_tree().quit()
	elif now > 180000:
		push_error("Deployment did not return to the menu")
		get_tree().quit(1)
