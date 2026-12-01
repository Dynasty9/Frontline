extends "res://scripts/main.gd"
## A rifle squad marches 90 m past a line of low walls a few metres off its
## way. Men now and then veer to the walls as they pass (soft leapfrogging,
## as Company of Heroes squads move) without stopping, and the squad still
## arrives together.

var squad
var start_time := 0.0
var dest := Vector3(-310, 0, -40)
var near_wall := {}  # eid -> came within 1.6 m of a wall


func _process(dt: float) -> void:
	super._process(dt)
	if not world or not world.rules or world.time < 0.05:
		return
	if squad == null:
		_setup()
		start_time = world.time
	var t: float = world.time - start_time
	for m in squad.members:
		for st in world.structures_near(m.position, 2.0):
			if st.skind == "low_wall" and Defs.flat(st.position - m.position).length() < 2.0:
				near_wall[m.eid] = true
	if t < 45.0:
		return
	set_process(false)
	var leaps := int(world.stats.get("march_leapfrog", 0))
	var spread := 0.0
	for a in squad.members:
		assert(Defs.flat(a.position - dest).length() < 12.0, "every man gets there")
		for b in squad.members:
			spread = maxf(spread, Defs.flat(a.position - b.position).length())
	print("  %d leapfrogs, %d men went up to a wall, squad spread %.1f m at the end" % [leaps, near_wall.size(), spread])
	assert(leaps >= 2, "men veered to the walls on the march")
	assert(near_wall.size() >= 1, "and got to them")
	assert(spread < 16.0, "and the squad still arrived together")
	print("SQUAD_LEAPFROG passed")
	get_tree().quit()


func _setup() -> void:
	# low walls 5 m to either side of the line of march, every 15 m
	for k in 5:
		var z := 30.0 - k * 15.0
		for sx in [-5.5, 5.5]:
			world.spawn("structure", {"skind": "low_wall", "pos": Vector3(-310 + sx, 0, z), "yaw": 0.0, "size": Vector3(3, 1, 0.5)})
	squad = world.rules.spawn_squad("rifle_squad", 0, 1, Vector3(-310, 0, 50))
	world.get_tree().create_timer(0.5, true, true).timeout.connect(func():
		squad.order_move(dest, Vector3.FORWARD, 0, false))
