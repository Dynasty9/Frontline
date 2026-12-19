extends UnitTest
## Crews that reach the battle together don't all look round on the same tick.

const DT := 1.0 / 30.0


## How many of the fleet look round on each of 160 ticks, each vehicle's own
## count checked on the way.
func _looks(world: World, fleet: Array[Vehicle]) -> PackedInt32Array:
	var looks := PackedInt32Array()
	var each := PackedInt32Array()
	each.resize(fleet.size())
	for tick in 160:
		world.time += DT
		var now := 0
		for i in fleet.size():
			if fleet[i].look_due(DT):
				now += 1
				each[i] += 1
		looks.append(now)
	for i in fleet.size():
		# (160 ticks at one look in every 16 or so, and the first)
		assert(each[i] >= 10 and each[i] <= 12, "each still looks twice a second (%d looks)" % each[i])
	return looks


func _fleet(world: World, n: int) -> Array[Vehicle]:
	var fleet: Array[Vehicle] = []
	for i in n:
		var v := Vehicle.new()
		v.world = world
		v.eid = 900 + i * 3
		fleet.append(v)
		world.vehicles.append(v)
	return fleet


func test_vehicles_that_arrive_together_look_round_in_turn() -> void:
	var world := World.new()
	var fleet := _fleet(world, 20)
	var looks := _looks(world, fleet)
	assert(looks[0] == fleet.size(), "a new crew looks round at once")
	for tick in range(1, looks.size()):
		assert(looks[tick] <= 4, "%d of %d crews looked round on tick %d" % [looks[tick], fleet.size(), tick])
	for v in fleet:
		v.free()
	world.free()


func test_a_vehicle_that_arrives_alone_looks_when_it_always_did() -> void:
	var world := World.new()
	var fleet := _fleet(world, 1)
	var looks := _looks(world, fleet)
	var plain := 0.0
	for tick in looks.size():
		plain -= DT
		var due := plain <= 0.0
		if due:
			plain = 0.5
		assert((looks[tick] == 1) == due, "tick %d" % tick)
	fleet[0].free()
	world.free()
