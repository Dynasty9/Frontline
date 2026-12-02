extends Node
## Light out of lit windows, without a battle: a lit window records its lamp
## as it's built (an unlit one doesn't), the nearest lit windows of houses
## still lived in are picked first, and each light hangs in the room behind
## its glass and shines out and down through it.


func _ready() -> void:
	call_deferred("check")


func check() -> void:
	var lamps := _check_recorded()
	_check_pick(lamps)
	_check_rooms(lamps)
	_check_hearths()
	print("WINDOW LIGHTS passed: recorded, picked, aimed, rooms, hearths")
	get_tree().quit()


## A wall facing +z 2 m out from the model's middle, one window lit and one not.
func _check_recorded() -> Array:
	var root := Node3D.new()
	add_child(root)
	var k := BuildingKit.nodes(root)
	var lamps: Array = []
	k.sink.lamps = lamps
	var face := k.on_face(Vector3(0, 0, 2), Vector3(0, 0, 1))
	BuildingOpenings.window(face, Vector3(-1.5, 1.5, 0), Vector2(1.2, 1.4), {"lit": true, "mullions": 2})
	BuildingOpenings.window(face, Vector3(1.5, 1.5, 0), Vector2(1.2, 1.4), {})
	assert(lamps.size() == 1, "an unlit window was recorded, or the lit one wasn't (%d)" % lamps.size())
	var lamp: Array = lamps[0]
	var c: Vector3 = lamp[0]
	assert(c.distance_to(Vector3(-1.5, 1.5, 1.9)) < 0.01, "the glass is set back in the reveal at (-1.5, 1.5, 1.9), not %s" % c)
	assert((lamp[1] as Vector3).distance_to(Vector3(0, 0, 1)) < 0.001, "the window faces out of the wall")
	assert(lamp[2] == Vector2(1.2, 1.4) and int(lamp[3]) == 2)
	root.queue_free()
	return lamps


func _check_pick(lamps: Array) -> void:
	# two houses: the near one turned a quarter round, the far one further off
	var near := _house(1, Vector3(10, 0, 0), PI * 0.5, lamps)
	var far := _house(2, Vector3(40, 0, 0), 0.0, lamps)
	var picked := WindowLights.pick([far, near], Vector3.ZERO, 8)
	assert(picked.keys() == ["1:0", "2:0"], "the nearest window comes first: %s" % [picked.keys()])
	assert(WindowLights.pick([far, near], Vector3.ZERO, 1).keys() == ["1:0"])
	# a house gone dark (hit, or a ruin) lights nothing
	near.dark = true
	assert(WindowLights.pick([far, near], Vector3.ZERO, 8).keys() == ["2:0"])
	near.dark = false
	# the light hangs behind the glass and shines out of the room and down
	var wl := WindowLights.new()
	add_child(wl)
	wl._grow(2)
	wl._fade[0] = 1.0
	wl._aim(0, picked["1:0"], 1.0, true)
	var l: SpotLight3D = wl._pool[0]
	var xf: Transform3D = picked["1:0"][0]
	var c: Vector3 = xf * (lamps[0][0] as Vector3)
	var out: Vector3 = xf.basis * (lamps[0][1] as Vector3)
	assert(out.distance_to(Vector3(1, 0, 0)) < 0.001, "the turned house's window faces +x")
	assert((l.global_position - c).dot(out) < -1.0, "the lamp is in the room, behind the glass")
	assert(l.global_position.y > c.y, "the lamp hangs above the window's middle")
	var beam := -l.global_basis.z
	assert(beam.dot(out) > 0.5 and beam.y < -0.2, "the light shines out through the window and down: %s" % beam)
	assert(l.shadow_enabled and l.light_energy > 0.0 and l.visible)
	wl._aim(1, picked["2:0"], 1.0, false)
	assert(not wl._pool[1].shadow_enabled, "a light past the nearest few is soft, with no shadow map")
	assert(wl._pool[1].spot_angle < l.spot_angle, "a soft light keeps to the window's size; a shadowed one spills and the wall cuts it")


## A roof lifted away (men inside) over a house with a lamp lit is a room to
## light; one still on, or over a house with no lamp lit, or gone dark, isn't.
func _check_rooms(lamps: Array) -> void:
	var wall := _house(10, Vector3(100, 0, 0), 0.0, lamps)  # (its lit window at (98.5, 1.5, 1.9))
	var roof := _roof(11, Vector3(100, 0, 0))
	var far_roof := _roof(12, Vector3(140, 0, 0))  # (nobody's lamp under it)
	var shut := _roof(13, Vector3(100, 0, 0))
	shut.model.visible = true
	var open := WindowLights.open_rooms([far_roof, shut, wall, roof], Vector3(100, 0, 0), 4)
	assert(open == [roof], "only the lifted roof over a lit window: %s" % [open])
	wall.dark = true
	assert(WindowLights.open_rooms([wall, roof], Vector3.ZERO, 4).is_empty(), "a house gone dark lights no room")


## About one house in seven has a fire in the grate: the same answer for the
## same 4 m cell every time (the glass's shader hashes it the same way), a
## phase within a turn, and the flicker never dark nor brighter than the lamp.
func _check_hearths() -> void:
	var fires := 0
	for x in 40:
		for z in 40:
			var ph := WindowLights.hearth(Vector3(x * 4.0 - 80.0, 1.5, z * 4.0 - 80.0))
			assert(ph == WindowLights.hearth(Vector3(x * 4.0 - 79.0, 3.0, z * 4.0 - 78.5)), "one cell, one answer")
			if ph >= 0.0:
				fires += 1
				assert(ph <= TAU)
	assert(fires > 160 and fires < 290, "about one in seven: %d of 1600" % fires)
	for i in 200:
		var f := WindowLights.flicker(i * 0.037, 1.3)
		assert(f >= 0.6 and f <= 1.0)


func _roof(eid: int, at: Vector3) -> Structure:
	var s := Structure.new()
	s.eid = eid
	s.skind = "roof"
	s.size = Vector3(8, 2.6, 6)
	s.position = at
	s.model = Node3D.new()
	s.model.visible = false
	add_child(s.model)
	return s


func _house(eid: int, at: Vector3, yaw: float, lamps: Array) -> Structure:
	var s := Structure.new()
	s.eid = eid
	s.lamps = lamps
	s.model = Node3D.new()
	add_child(s.model)
	s.model.global_transform = Transform3D(Basis(Vector3.UP, yaw), at)
	return s
