extends UnitTest
## A vehicle on order has its model built before it's delivered
## (VehiclesAhead): one spare for each kind on order, for the side that
## ordered it, and nothing for the squads, the research and the neutral
## buildings. So has an aircraft a side can soon call in, one at a time.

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


## The aircraft built ahead by looking until nothing more is asked for.
func _aircraft_built(ahead: VehiclesAhead) -> Array:
	var out: Array = []
	for i in 40:
		ahead.look()
		if VehicleModels.spares_ready():
			break
		out.append_array(_asked_for())
		VehicleModels.finish_spares()
	return out


func test_an_aircraft_is_built_before_it_can_be_called() -> void:
	var ahead := _ahead()
	# (each side's scout can be called at two minutes, the next at four)
	_world.time = 120.0 - VehiclesAhead.CALL_LEAD - 1.0
	ahead.look()
	eq(_asked_for(), [], "aircraft long before any can be called")
	_world.time = 120.0 - VehiclesAhead.CALL_LEAD + 1.0
	ahead.look()
	eq(_asked_for(), ["gryphon/0"], "one at a time")
	VehicleModels.finish_spares()
	ahead.look()
	eq(_asked_for(), ["caesar/1"], "then the other side's")
	VehicleModels.finish_spares()
	ahead.look()
	check(VehicleModels.spares_ready(), "and no more until the next is nearly due")


func test_the_aircraft_called_in_is_the_one_built_ahead() -> void:
	_world.team_info = [{"sup": {"sentinel": 400.0}}, {}]
	_world.mission_info = {"sup": ["sentinel"]}
	_world.time = 390.0
	var ahead := _ahead()
	eq(_aircraft_built(ahead), ["sentinel/0"], "a mission has only what's on call for it")
	var waiting: VehicleModels = VehicleModels._spares["sentinel/0"][0]
	var wreck := VehicleModels.build("sentinel", 0, 5, false, true)
	check(wreck != waiting, "a wreck is built as one")
	wreck.root.free()
	var flown := VehicleModels.build("sentinel", 0, 5)
	check(flown == waiting, "the one built ahead is flown")
	var next := VehicleModels.build("sentinel", 0, 5)
	check(next != flown, "and only once")
	flown.root.free()
	next.root.free()
	# called: another is wanted only as it comes round again
	_world.team_info[0]["sup"]["sentinel"] = 390.0 + VehiclesAhead.CALL_LEAD + 10.0
	eq(_aircraft_built(ahead), [], "aircraft just after the call")
	_world.time += 20.0
	eq(_aircraft_built(ahead), ["sentinel/0"], "aircraft as it's nearly ready again")


## A truck kept for the next convoy is the convoy's, not anyone's who builds one.
func test_a_spare_vehicle_is_not_handed_to_whoever_builds_one() -> void:
	_building("factory", 0, ["humvee"])
	_ahead().look()
	VehicleModels.finish_spares()
	var other := VehicleModels.build("humvee", 0, 5)
	var kept := VehicleModels.take_spare("humvee", 0)
	check(kept != null and kept != other, "the spare still waits for the vehicle on order")
	other.root.free()
	if kept != null:
		kept.root.free()


## Vehicles on order come first: their time is known, a call's isn't.
func test_a_vehicle_on_order_goes_before_the_aircraft() -> void:
	_world.time = 290.0
	_building("factory", 0, ["humvee"])
	_ahead().look()
	eq(_asked_for(), ["humvee/0"], "spares asked for")
