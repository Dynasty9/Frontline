extends UnitTest
## A badly hit vehicle may catch fire (Vehicle._maybe_catch_fire): the fire
## eats it unless the crew, its automatic extinguisher or the engineers put it
## out.


func _world() -> World:
	var world := World.new()
	world.has_view = false
	world.rng.seed = 5
	return world


func _vehicle(world: World, kind: String) -> Vehicle:
	var v := Vehicle.new()
	v.world = world
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.max_hp = float(v.vdef.hp)
	v.hp = v.max_hp
	return v


## Of `n` hulls of `kind` hit down to a fifth of their strength, how many
## caught fire.
func _caught(world: World, kind: String, n: int) -> int:
	var lit := 0
	for i in n:
		var v := _vehicle(world, kind)
		v.hp = v.max_hp * 0.2
		v._maybe_catch_fire(v.max_hp * 0.1)
		if v.on_fire:
			lit += 1
		v.free()
	return lit


func test_soft_skins_go_up_more_readily_than_tanks() -> void:
	var world := _world()
	var trucks := _caught(world, "technical", 200)
	var tanks := _caught(world, "tank", 200)
	check(trucks > 50, "technicals hardly ever caught (%d of 200)" % trucks)
	check(tanks * 2 < trucks, "tanks caught as readily as technicals (%d to %d)" % [tanks, trucks])
	var whole := _vehicle(world, "technical")
	for i in 50:
		whole._maybe_catch_fire(10.0)
	check(not whole.on_fire, "a vehicle barely scratched caught fire")
	whole.free()
	world.free()


func test_the_fire_eats_a_hull_unless_put_out() -> void:
	var world := _world()
	var out := [0, 0]
	var kinds := ["technical", "tank"]
	for k in 2:
		for i in 40:
			var v := _vehicle(world, kinds[k])
			v.hp = v.max_hp * 0.2
			v.on_fire = true
			var was := v.hp
			for t in 60:  # two seconds
				if not v.on_fire:
					break
				v._engine_fire(1.0 / 30.0)
			if not v.on_fire:
				out[k] += 1
			else:
				check(v.hp < was, "a burning %s lost nothing to the fire" % kinds[k])
			v.free()
	check(out[1] > 20, "a modern tank's extinguisher seldom put its fire out (%d of 40 within 2 s)" % out[1])
	check(out[0] < out[1], "a technical's fire went out as readily as a tank's (%d to %d)" % [out[0], out[1]])
	world.free()


func test_engineers_put_the_fire_out_first() -> void:
	var world := _world()
	var v := _vehicle(world, "technical")
	v.hp = v.max_hp * 0.15
	v.on_fire = true
	var was := v.hp
	v.repair(5.0)
	check(not v.on_fire, "the repair didn't put the fire out")
	eq(v.hp, was, "the repair mended it before the fire was out")
	v.repair(5.0)
	check(v.hp > was, "and after that the repair mends it")
	v.free()
	world.free()


## Standing in a fire (Vehicle.scorch, from Fires): a soft skin in burning
## grass soon catches; a tank never does.
func test_a_truck_in_burning_grass_catches_and_a_tank_does_not() -> void:
	var world := _world()
	var lit := {"technical": 0, "tank": 0}
	for kind: String in lit:
		for i in 40:
			var v := _vehicle(world, kind)
			for t in 20:  # twenty seconds in the flames
				v.scorch(1.0)
			if v.on_fire:
				lit[kind] += 1
			elif kind == "tank":
				eq(v.hp, v.max_hp, "the grass fire hurt a tank")
			v.free()
	check(lit["technical"] > 25, "technicals in burning grass seldom caught (%d of 40)" % lit["technical"])
	eq(lit["tank"], 0, "a tank caught fire from burning grass")
	world.free()
