extends UnitTest
## A vehicle on order has its model built before it's delivered
## (VehiclesAhead): one spare for each kind on order, for the side that
## ordered it, and nothing for the squads, the research and the neutral
## buildings.

var _world: World


func before_each() -> void:
	VehicleModels.clear_spares()
	_world = World.new()
	# (a world without a view, but for the scenery view that builds the spares)
	_world.has_view = false
	_world.structure_view = StructureView.new()


func after_each() -> void:
	VehicleModels.clear_spares()
	for st in _world.structures:
		st.free()
	_world.structure_view.free()
	_world.free()


func _building(kind: String, team: int, on_order: Array) -> Structure:
	var st := Structure.new()
	st.skind = kind
	st.team = team
	st.queue_items = on_order
	_world.structures.append(st)
	return st


func _ahead() -> VehiclesAhead:
	var ahead := VehiclesAhead.new()
	ahead.world = _world
	add_child(ahead)
	return ahead


## The spares being built, by kind and side.
func _asked_for() -> Array:
	return VehicleModels._spare_jobs.map(func(job: Array) -> String: return job[0])


func test_each_vehicle_on_order_has_a_spare_built() -> void:
	_building("factory", 0, ["humvee", "tank", "tank"])
	_building("factory", 1, ["technical"])
	_building("barracks", 0, ["rifle_squad"])
	_building("research", 0, ["not_a_vehicle"])
	_building("factory", -1, ["btr"])
	_building("factory", 1, [])
	var ahead := _ahead()
	ahead.look()
	eq(_asked_for(), ["humvee/0", "tank/0", "technical/1"], "spares asked for")
	ahead.look()
	eq(_asked_for().size(), 3, "spares after looking again")


func test_the_vehicle_delivered_takes_the_model_built_for_it() -> void:
	var factory := _building("factory", 0, ["humvee"])
	var ahead := _ahead()
	ahead.look()
	VehicleModels.finish_spares()
	ahead.look()
	check(VehicleModels.spares_ready(), "no second spare while the first is waiting")
	factory.queue_items = []
	var k := VehicleModels.take_spare("humvee", 0)
	if k == null:
		return check(false, "no model was ready for the vehicle on order")
	check(k.root.get_child_count() > 0, "it's a whole model")
	k.root.free()


## Nothing is looked for while the battle loads: the loading screen has its own.
func test_it_waits_for_the_battle_to_begin() -> void:
	_building("factory", 0, ["humvee"])
	var ahead := _ahead()
	_world.loaded = false
	ahead._process(5.0)
	eq(_asked_for(), [], "spares while loading")
	_world.loaded = true
	ahead._process(0.1)
	eq(_asked_for(), ["humvee/0"], "spares once it's on")
