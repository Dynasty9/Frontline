extends UnitTest
class CommandWorld extends World:
	var commands: Array[Dictionary] = []
	func _ready() -> void:
		pass
	func ground_y(_pos: Vector3) -> float:
		return 2.5
	func send_cmd(command: Dictionary) -> void:
		commands.append(command)

class MapCamera extends RtsCamera:
	func _ready() -> void:
		pass
	func ground_point(screen: Vector2) -> Vector3:
		return Vector3(screen.x, 0, screen.y)


func button(inp: PlayerInput, at: Vector2, pressed: bool, which := MOUSE_BUTTON_LEFT) -> void:
	inp.debug_mouse = at
	var event := InputEventMouseButton.new()
	event.button_index = which
	event.position = at
	event.pressed = pressed
	inp._unhandled_input(event)

func test_aiming_a_support_mission_follows_the_drag_and_sends_its_direction() -> void:
	var world := CommandWorld.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.local_team = 0
	add_child(world)
	world.cam = MapCamera.new()
	world.cam.target_dist = 200.0
	world.add_child(world.cam)
	var inp := PlayerInput.new()
	inp.world = world
	world.add_child(inp)
	var start := Vector2(100, 100)
	for prefix in ["support:", "demo:"]:
		# Demo fallback uses the camera's right vector.
		world.cam.cam = Camera3D.new()
		world.cam.add_child(world.cam.cam)
		for kind in Defs.SUPPORT:
			for offset in [Vector2(60, 30), Vector2(-30, 60), Vector2.ZERO]:
				inp.ability = prefix + kind
				button(inp, start, true)
				inp.debug_mouse = start + offset
				var expected := inp.support_dir()
				button(inp, start + offset, false)
				var command: Dictionary = world.commands.back()
				check(command.dir.is_equal_approx(expected), kind + " must send the preview direction on release")
				check(command.pos == Vector3(100, 0, 100), kind + " must keep the initial target")
				check(not inp.ab_drag and inp.ability == "", kind + " must finish targeting")
				if offset != Vector2.ZERO and Defs.SUPPORT[kind].shape in ["line", "strafe", "sweep"]:
					check(command.dir.is_equal_approx(Vector3(offset.x, 0, offset.y).normalized()), kind + " must follow the drag")
				else:
					check(command.dir == (Vector3.RIGHT if prefix == "demo:" else Vector3.FORWARD), kind + " must keep its default direction")
		world.cam.cam.free()
	inp.ability = "support:airstrike"
	button(inp, start, true)
	var count := world.commands.size()
	button(inp, start, true, MOUSE_BUTTON_RIGHT)
	button(inp, start, false)
	check(world.commands.size() == count and not inp.ab_drag, "Cancel must not call support")
	# Confirmation rings use the terrain height even when the clicked object is above it.
	inp._marker(Vector3(7, 12, 4), Color.WHITE, 2.4)
	var marker: MeshInstance3D = inp._markers.back()[0]
	check(marker.position.is_equal_approx(Vector3(7, 2.6, 4)), "The order ring must sit on the raised ground")
	check(is_equal_approx(marker.mesh.outer_radius, 2.4), "The ring must accommodate the cargo footprint")
	world.free()


func test_support_rows_follow_cooldowns_and_move_the_shortcut() -> void:
	var world := World.new()
	var hud := Hud.new()
	hud.world = world
	hud.support_box = VBoxContainer.new()
	add_child(hud.support_box)
	var kinds := Defs.supports_for(world.local_team).slice(0, 2)
	world.mission_info = {"sup": kinds}
	var cooldowns := {}
	cooldowns[kinds[0]] = 2.0
	cooldowns[kinds[1]] = 0.0
	world.team_info[world.local_team] = {"sup": cooldowns}
	hud._update_support()
	var first: Button = hud._support_btns[kinds[0]]
	var second: Button = hud._support_btns[kinds[1]]
	var state: Label = first.get_meta("state")
	check(first.disabled and state.text == "2S" and state.get_theme_color("font_color") == UiKit.DIM, "A new cooling row starts dim")
	check(not second.disabled and second.get_meta("key").visible, "The shortcut starts on the first ready row")
	world.time = 1.25
	hud._update_support()
	check(state.text == "1S", "The countdown advances between state changes")
	world.time = 2.0
	hud._update_support()
	check(not first.disabled and state.text.begins_with("RDY") and state.get_theme_color("font_color") == UiKit.GOOD, "An available mission shows its ready state")
	check(first.get_meta("key").visible and not second.get_meta("key").visible, "The earlier mission takes the shortcut when ready")
	cooldowns[kinds[0]] = 4.0
	hud._update_support()
	check(first.disabled and state.text == "2S" and first.get_meta("name").get_theme_color("font_color") == UiKit.DIM, "A used mission returns to cooldown styling")
	hud.free()
	world.free()
