extends UnitTest
## The trackpad tools: a Mac played with no keyboard can still back out, hold
## Shift and Option, keep control groups, and drive with two fingers.

class CommandWorld extends World:
	var commands: Array[Dictionary] = []
	func _ready() -> void:
		pass
	func ground_y(_pos: Vector3) -> float:
		return 0.0
	func send_cmd(command: Dictionary) -> void:
		commands.append(command)


func _world() -> CommandWorld:
	var world := CommandWorld.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.local_team = 0
	add_child(world)
	var inp := PlayerInput.new()
	inp.world = world
	world.input = inp
	world.add_child(inp)
	return world


func test_the_latches_read_as_held_keys() -> void:
	var world := _world()
	var inp := world.input
	var click := InputEventMouseButton.new()
	check(not inp.with_shift(click) and not inp.with_alt(click), "Nothing latched: a plain click is plain")
	inp.shift_latch = true
	check(inp.with_shift(click) and inp.shift_held(), "The Shift latch must read as Shift held")
	inp.alt_latch = true
	check(inp.with_alt(click) and inp.alt_held(), "The Option latch must read as Option held")
	var pan := InputEventPanGesture.new()
	check(not inp.pan_is_mine(pan), "Two fingers with nothing being placed are the camera's")
	inp.place_kind = "sandbag"
	check(inp.pan_is_mine(pan), "Two fingers with Shift latched turn what's being placed")
	world.free()


func test_groups_set_pick_and_clear_without_keys() -> void:
	var world := _world()
	var inp := world.input
	check(inp.free_group() == 1, "The first free group is 1")
	inp.sel_squads = [11, 12]
	inp.set_group(1)
	check(inp.groups.has(1) and inp.free_group() == 2, "Setting group 1 takes it")
	inp.sel_squads = []
	inp.sel_vehicles = [40]
	inp.set_group(2)
	inp.pick_group(1)
	check(inp.sel_squads == [11, 12] and inp.sel_vehicles.is_empty(), "Picking group 1 selects what it holds")
	inp.sel_squads = []
	inp.set_group(2)
	check(not inp.groups.has(2), "Setting a group to an empty selection forgets it")
	var strip := HudGroups.new()
	var hud := Hud.new()
	hud.world = world
	strip.hud = hud
	var only: Array[int] = [1]
	check(strip.chips() == only, "With nothing selected the strip shows the groups alone")
	inp.sel_vehicles = [40]
	var offered: Array[int] = [1, -1]
	check(strip.chips() == offered, "With a selection it offers a new group")
	strip.press(-1)
	check(inp.groups.has(2) and inp.groups[2].v == [40], "The + makes the selection the next free group")
	strip.free()
	hud.free()
	world.free()


func test_back_backs_out_one_thing_at_a_time() -> void:
	var world := _world()
	var inp := world.input
	world.cam = RtsCamera.new()
	inp.place_kind = "sandbag"
	inp.sel_squads = [3]
	inp.escape()
	check(inp.place_kind == "" and inp.sel_squads == [3], "Back first cancels the placing")
	inp.escape()
	check(inp.sel_squads.is_empty(), "Then lets go of the selection")
	world.cam.free()
	world.free()


func test_the_commander_drops_where_the_next_click_lands() -> void:
	var world := _world()
	var inp := world.input
	inp.aim_drop()
	check(inp.ability == "drop", "The button waits for a click")
	inp.aim_drop()
	check(inp.ability == "", "Pressed again it's put away")
	inp.ability = "drop"
	PlayerOrders.use_ability_at(inp, Vector3(12, 0, -7), Vector3.INF)
	check(world.commands.size() == 1 and world.commands[0] == {"t": "drop", "pos": Vector3(12, 0, -7)}, "The click sends him down there")
	check(inp.ability == "", "and the order is spent")
	world.free()


func test_two_fingers_drive_and_a_hard_pinch_hands_back() -> void:
	var pad := TrackpadStick.new()
	pad.slide(Vector2(0, 20))
	check(pad.throttle > 0.5, "Two fingers slid up open the throttle")
	for i in 30:
		pad.tick(0.05)
	check(pad.throttle > 0.5, "The throttle stays open when the fingers rest")
	pad.slide(Vector2(-10, 0))
	check(pad.steer > 0.3, "Sideways they steer")
	for i in 30:
		pad.tick(0.05)
	check(pad.steer == 0.0, "The steering comes back once they rest")
	pad.slide(Vector2(0, -40))
	check(pad.throttle < 0.0, "Slid down through the stop, she reverses")
	pad.reset()
	check(not pad.pinching(), "No pinch yet")
	check(pad.pinch(1.3) > 0 and pad.pinching(), "Spread fingers magnify")
	for i in 10:
		pad.tick(0.05)
	check(pad.pinch(0.9) <= 0, "A gentle pinch in doesn't hand back")
	check(pad.pinch(0.6) == TrackpadStick.TOGETHER, "Fingers drawn hard together hand back the controls")


class Glass extends PilotHud:
	func controls() -> Array:
		return [["flying", [["@mouse", "look"], ["fly_fwd", "forward"], ["fly_up", "climb"], ["fly_down", "descend"]]],
			["weapons", [["pilot_fire", "fire"], ["pilot_missile", "missile"]]], ["view", [["pilot_view", "next view"], ["pilot_exit", "out"]]]]


func test_the_actions_stand_in_for_the_keys() -> void:
	var world := _world()
	var glass := Glass.new()
	var done: Array[String] = []
	var mouse := Input.mouse_mode
	var open := func() -> HudHandActions:
		return HudHandActions.open(self, world, glass, func(id: String) -> void: done.append(id), func() -> void: done.append("leave"))
	var m: HudHandActions = open.call()
	check(m.buttons.keys() == ["leave", "close", "fly_up", "fly_down", "pilot_missile", "pilot_view"], "A button for each key the trackpad can't stand in for")
	(m.buttons["fly_up"] as Button).pressed.emit()
	check(m.is_queued_for_deletion() and Keys.held("fly_up"), "Climb stays on, and the buttons go")
	m = open.call()
	(m.buttons["fly_down"] as Button).pressed.emit()
	check(Keys.held("fly_down") and not Keys.held("fly_up"), "Descend takes over from climb")
	m = open.call()
	(m.buttons["fly_down"] as Button).pressed.emit()
	check(not Keys.held("fly_down"), "A second click lets go")
	m = open.call()
	(m.buttons["pilot_missile"] as Button).pressed.emit()
	check(Keys.held("pilot_missile"), "A missile's key is tapped")
	OS.delay_msec(200)
	check(not Keys.held("pilot_missile"), "and let go by itself")
	m = open.call()
	(m.buttons["pilot_view"] as Button).pressed.emit()
	m = open.call()
	(m.buttons["leave"] as Button).pressed.emit()
	check(done == ["pilot_view", "leave"], "The rest go to the view, and the first goes back to the map")
	Keys.untouch_all()
	Input.mouse_mode = mouse
	glass.free()
	world.free()
