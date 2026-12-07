extends UnitTest
## Ammunition cooking off in a burning wreck (Fires.cook): what's aboard
## decides how much, and the fragments hurt whoever's close, not who's clear.


func _world() -> World:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var world := World.new()
	world.has_view = false
	world.nav = Nav.new()
	world.rng.seed = 11
	return world


func _wreck(world: World, vk: String, blown := false) -> Structure:
	var st := Structure.new()
	st.world = world
	st.eid = world.entities.size() + 1
	st.skind = "wreck"
	st.variant = 6
	st.vk = vk
	st.turret_off = blown
	st.size = Vector3(3.4, 2.2, 6.4)
	st.foot = Vector2(1.7, 3.2)
	st.radius = st.foot.length() + 0.5
	world.entities[st.eid] = st
	return st


func test_what_is_aboard_decides_what_cooks_off() -> void:
	var world := _world()
	var fires := Fires.new(world)
	var tank := _wreck(world, "tank")
	fires._load_rounds(tank)
	check(tank.cook_left >= 8 and tank.cook_big > 0.0, "a knocked-out tank has its rounds to cook off (%d)" % tank.cook_left)
	var blown := _wreck(world, "tank", true)
	fires._load_rounds(blown)
	eq(blown.cook_left, 0, "a tank whose magazine blew the turret off has nothing left")
	var ifv := _wreck(world, "ifv")
	fires._load_rounds(ifv)
	check(ifv.cook_left > 0 and ifv.cook_left < 12, "an IFV's autocannon rounds cook off (%d)" % ifv.cook_left)
	var tech := _wreck(world, "technical")
	fires._load_rounds(tech)
	check(tech.cook_left > 0 and tech.cook_big == 0.0, "a technical's belts only crackle")
	for vk: String in Defs.VEHICLES:
		var vd: Dictionary = Defs.VEHICLES[vk]
		if String(vd.get("mg", "")) == "" and not bool(vd.get("cannon", false)) and String(vd.get("service", "")) != "ammo":
			var unarmed := _wreck(world, vk)
			fires._load_rounds(unarmed)
			eq(unarmed.cook_left, 0, "an unarmed %s has nothing to cook off" % vk)
			break
	world.free()


func test_the_fragments_hurt_who_is_close() -> void:
	var world := _world()
	var fires := Fires.new(world)
	var wreck := _wreck(world, "technical")
	wreck.cook_left = 40
	var close := Soldier.new()
	close.world = world
	close.eid = 100
	close.hp = 100.0
	close.position = Vector3(1.0, 0, 0)
	var clear := Soldier.new()
	clear.world = world
	clear.eid = 101
	clear.hp = 100.0
	clear.position = Vector3(9.0, 0, 0)
	for man in [close, clear]:
		world.add_child(man)
		world._hadd(man)
	for i in 30:
		fires.cook(wreck)
	eq(wreck.cook_left, 10, "each one cooked off is gone")
	check(close.hp < 100.0, "the man beside the wreck wasn't touched")
	eq(clear.hp, 100.0, "the man well clear was hurt")
	eq(world.stats.get("wreck_cook_off", 0), 30, "every one is counted")
	world.free()
