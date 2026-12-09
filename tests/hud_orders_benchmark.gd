extends Node
## Measures the command card and squad order tracking between simulation updates.
## Run headless with tests/hud_orders_benchmark.tscn.

func _ready() -> void:
	var world := World.new()
	var hud := Hud.new()
	var inp := PlayerInput.new()
	hud.world = world
	inp.world = world
	world.input = inp
	hud.card = GridContainer.new()
	hud.card_title = Label.new()
	hud.standing = VBoxContainer.new()
	var orders := {}
	for i in 500:
		var soldier := Soldier.new()
		soldier.eid = i + 1
		soldier.sid = floori(i / 5.0) + 1
		soldier.team = 0
		world.soldiers.append(soldier)
		world.entities[soldier.eid] = soldier
		orders[soldier.sid] = ["hold", Vector3.ZERO, Vector3.FORWARD, 0]
	inp.sel_squads = [1]
	hud._update_card()
	var samples: Array[float] = []
	for frame in 1800:
		if frame % 30 == 0:
			world.team_info = [{"sq": orders}, {}]
		var start := Time.get_ticks_usec()
		hud._track_orders()
		hud._update_card()
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
	samples.sort()
	print("HUD_ORDERS frames=1800 p50_ms=%.3f p99_ms=%.3f" % [samples[900], samples[1781]])
	var ok := hud.orders.size() == 100
	world.team_info = [{"sq": {2: ["move", Vector3.RIGHT, Vector3.FORWARD, 1]}}, {}]
	hud._track_orders()
	ok = ok and hud.orders.size() == 1 and hud.orders[2][0] == "move" and hud.orders[2][5] >= 0
	inp.select_unit(world.soldiers[0])
	ok = ok and inp.selected_soldiers() == [world.soldiers[0]]
	world.local_team = -1
	ok = ok and inp.selected_soldiers().is_empty()
	for soldier in world.soldiers:
		soldier.free()
	hud.card.free()
	hud.card_title.free()
	hud.standing.free()
	hud.free()
	inp.free()
	world.free()
	if not ok:
		push_error("HUD order or selection state did not follow the new summary and selection")
	get_tree().quit(0 if ok else 1)
