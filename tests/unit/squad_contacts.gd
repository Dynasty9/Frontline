extends UnitTest
## A squad asks about its contacts through a flat copy of them, and a man's
## house is looked up in the one cell he stands on. Neither may change an
## answer: every ask here is put to the old way too, which went over `known`
## itself, and over every floor within 9 m.


## Squad.in_combat as it was, without its cache.
func _in_combat_before(squad: Squad) -> bool:
	var now := squad.world.time
	for k: Dictionary in squad.known.values():
		if now - float(k.t) < 8.0:
			return true
	return not squad.heard.is_empty() and now - float(squad.heard.back()[1]) < 6.0


## Squad.last_known_near as it was.
func _nearest_before(squad: Squad, p: Vector3, r: float, max_age: float) -> Dictionary:
	var best := {}
	var bd := r
	for k: Dictionary in squad.known.values():
		if squad.world.time - float(k.t) > max_age:
			continue
		var e: Entity = k.e
		if e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
			continue
		var d := Defs.flat(k.pos - p).length()
		if d < bd:
			bd = d
			best = k
	return best


## SoldierBrain.house_at as it was.
func _house_before(world: World, p: Vector3) -> Structure:
	for st: Structure in world.structures_near(p, 9.0, true):
		var l := Basis(Vector3.UP, -st.yaw) * (p - st.position)
		if not st.gone and absf(l.x) < st.size.x * 0.5 and absf(l.z) < st.size.z * 0.5:
			return st
	return null


func _buildings_before(squad: Squad) -> Array:
	var out := []
	for k: Dictionary in squad.known.values():
		var e: Entity = k.e
		if not (e is Soldier) or e.gone or e.life != Soldier.Life.ALIVE or squad.world.time - float(k.t) > 25.0:
			continue
		var house := _house_before(squad.world, e.position)
		if house:
			out.append([e, house])
	return out


## SoldierBrain._anyone_inside as it was.
func _inside_before(squad: Squad, house: Structure) -> Soldier:
	for k: Dictionary in squad.known.values():
		var e: Entity = k.e
		if e is Soldier and not e.gone and e.life == Soldier.Life.ALIVE and squad.world.time - float(k.t) < 30.0 and _house_before(squad.world, e.position) == house:
			return e
	return null


## Squad._forget_stale_contacts as it was: who is left, in order.
func _left_before(squad: Squad) -> Array:
	return squad.known.keys().filter(func(id: int) -> bool:
		var k: Dictionary = squad.known[id]
		return squad.world.time - float(k.t) <= 20.0 and not k.e.gone)


func _town(world: World, rng: RandomNumberGenerator) -> Array[Structure]:
	var floors: Array[Structure] = []
	for i in 60:
		var st := Structure.new()
		st.world = world
		st.eid = 100000 + i
		st.skind = StructureKind.FLOOR
		st.size = Vector3(rng.randf_range(4.0, 22.0), 0.1, rng.randf_range(4.0, 22.0))
		st.radius = Vector2(st.size.x * 0.5, st.size.z * 0.5).length() + 0.5
		st.yaw = rng.randf_range(-PI, PI)
		st.position = Vector3(rng.randf_range(-70.0, 70.0), 0.0, rng.randf_range(-70.0, 70.0))
		world._shash_add(st)
		floors.append(st)
	return floors


func test_a_man_is_found_in_the_same_house() -> void:
	_same_house(false)


func test_the_native_index_finds_a_man_in_the_same_house() -> void:
	if ClassDB.class_exists("StructureGrid"):
		_same_house(true)


func _same_house(natively: bool) -> void:
	var world := World.new()
	world.has_view = false
	if natively:
		world.combat = Combat.new(world)
		check(world.combat.standing != null, "A new battle's structures are listed natively")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var floors := _town(world, rng)
	floors[7].gone = true
	# (one taken off the index, and one put down again elsewhere, turned)
	world._shash_remove(floors[8])
	world._shash_remove(floors[9])
	floors[9].position += Vector3(9.0, 0.0, -6.0)
	floors[9].yaw += 0.7
	world._shash_add(floors[9])
	var inside := 0
	var overlapped := 0
	for i in 6000:
		var p := Vector3(rng.randf_range(-90.0, 90.0), rng.randf_range(0.0, 4.0), rng.randf_range(-90.0, 90.0))
		if i % 4 == 0:
			# right on the edge of a floor, or a hair to either side of it
			var st := floors[rng.randi_range(0, 59)]
			var off := Vector3(st.size.x * 0.5 + rng.randf_range(-0.02, 0.02) * (i % 3), 0.0, rng.randf_range(-0.5, 0.5) * st.size.z)
			p = st.position + Basis(Vector3.UP, st.yaw) * off
		elif i % 4 == 1:
			p = floors[rng.randi_range(0, 59)].position
		var got := SoldierBrain.house_at(world, p)
		check(got == _house_before(world, p), "the house at %s" % p)
		if got != null:
			inside += 1
		if floors.filter(func(st: Structure) -> bool: return not st.gone and not st.hash_cells.is_empty() and SoldierBrain._on_floor(st, p)).size() > 1:
			overlapped += 1
	# (this town is crowded on purpose: floors that overlap must give the same one)
	check(inside > 500 and inside < 6000 and overlapped > 50, "%d of 6000 spots in a house, %d in two" % [inside, overlapped])
	for st in floors:
		st.free()
	world.free()


func test_every_ask_about_contacts_gets_the_old_answer() -> void:
	var world := World.new()
	world.time = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var floors := _town(world, rng)
	var squad := Squad.new()
	squad.world = world
	var men: Array[Soldier] = []
	for i in 50:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.life = Soldier.Life.ALIVE
		men.append(man)
	var fighting := 0
	var nearest := 0
	var housed := 0
	var found := 0
	var forgotten := 0
	# (a man at the door of each house, who remembers whom he saw in there last)
	var breachers: Array[Soldier] = []
	for house in floors:
		var breacher := Soldier.new()
		breacher.world = world
		breacher.squad = squad
		breacher.bt_breach = [house, [], null]
		breachers.append(breacher)
	var kept := 0
	var quiet_held := 0
	for step in 400:
		# (a lull now and then, long enough for contacts to go cold and be forgotten)
		world.time += 26.0 if step % 90 == 89 else (9.0 if step % 40 == 39 else 0.4)
		for n in rng.randi_range(0, 3):
			var man := men[rng.randi_range(0, men.size() - 1)]
			man.position = Vector3(rng.randf_range(-80.0, 80.0), 0.0, rng.randf_range(-80.0, 80.0))
			man.life = Soldier.Life.ALIVE if rng.randf() < 0.8 else Soldier.Life.DOWNED
			man.gone = rng.randf() < 0.1
			squad.report(man)
		if rng.randf() < 0.1:
			squad.report_pos(Vector3(rng.randf_range(-80.0, 80.0), 0.0, 0.0))
		if step % 3 == 0:
			var left := _left_before(squad)
			forgotten += squad.known.size() - left.size()
			squad._forget_stale_contacts()
			eq(squad.known.keys(), left, "step %d: who is still known" % step)
		# (as it stands, out of contact held from an earlier ask: only a
		# report, a shot heard or a change of contacts may end that)
		eq(squad.in_combat(), _in_combat_before(squad), "step %d: in contact, as last worked out" % step)
		var held := squad._combat_cache_t == Squad.COMBAT_HOLDS
		squad._combat_cache_t = -1.0  # (asked afresh)
		eq(squad.in_combat(), _in_combat_before(squad), "step %d: in contact" % step)
		quiet_held += int(held and squad._combat_cache_t == Squad.COMBAT_HOLDS)
		fighting += int(squad.in_combat())
		var p := Vector3(rng.randf_range(-80.0, 80.0), 1.0, rng.randf_range(-80.0, 80.0))
		for age: float in [5.0, 10.0]:
			var got := squad.last_known_near(p, 60.0, age)
			check(is_same(got, _nearest_before(squad, p, 60.0, age)) or (got.is_empty() and _nearest_before(squad, p, 60.0, age).is_empty()), "step %d: the nearest within %d s" % [step, age])
			nearest += int(not got.is_empty())
		var fresh: Array = squad.known.values().filter(func(k: Dictionary) -> bool: return world.time - float(k.t) <= 6.0).map(func(k: Dictionary) -> Entity: return k.e)
		check(Array(squad.contacts_within(6.0)) == fresh, "step %d: reported in the last 6 s" % step)
		squad._buildings_t = -1.0  # (asked afresh)
		eq(squad.building_contacts(), _buildings_before(squad), "step %d: who is in a house" % step)
		housed += squad.building_contacts().size()
		for house: Structure in floors:
			var inside := squad.contact_in(house)
			check(inside == _inside_before(squad, house), "step %d: who is in house %d" % [step, house.eid])
			found += int(inside != null)
		for breacher in breachers:
			var last: Variant = breacher.bt_breach[2]
			var there := SoldierBrain._still_inside(breacher, breacher.bt_breach[0])
			check(there == (_inside_before(squad, breacher.bt_breach[0]) != null), "step %d: whether anyone is still in house %d" % [step, breacher.bt_breach[0].eid])
			kept += int(there and is_same(last, breacher.bt_breach[2]))
	check(fighting > 100 and fighting < 400, "in contact at %d of 400 steps" % fighting)
	check(quiet_held > 0, "out of contact held between asks at %d steps" % quiet_held)
	check(found > 100, "%d times someone in the house asked about" % found)
	check(kept > 100, "%d times the man seen in there last still was" % kept)
	check(nearest > 100 and housed > 100 and forgotten > 50, "%d nearest, %d in houses, %d forgotten" % [nearest, housed, forgotten])
	for man in men + breachers:
		man.free()
	for st in floors:
		st.free()
	world.free()


## The native index goes over all of a squad's contacts in one call. The
## houses it names must be the old search's, whoever has moved, fallen, left
## the field or been freed since the unit grid was built.
func test_the_native_grid_finds_the_same_men_in_houses() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var world := World.new()
	world.time = 100.0
	world.combat = Combat.new(world)
	world.grid = ClassDB.instantiate("UnitGrid")
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var floors := _town(world, rng)
	var squad := Squad.new()
	squad.world = world
	var units: Array[Entity] = []
	for i in 80:
		var unit: Entity = Soldier.new()
		if i % 10 == 9:
			unit.free()
			unit = Vehicle.new()
		unit.world = world
		unit.eid = i + 1
		units.append(unit)
	var housed := 0
	var freed := 0
	for step in 300:
		world.time += 9.0 if step % 40 == 39 else 0.4
		if step % 5 == 0:
			# (one in eight isn't in the grid: come since it was built)
			var ents: Array[Entity] = []
			var xz := PackedFloat64Array()
			var teams := PackedInt32Array()
			var men := PackedByteArray()
			for unit in units:
				if unit.eid % 8 != 0:
					ents.append(unit)
					xz.append_array([unit.position.x, unit.position.z])
					teams.append(1)
					men.append(int(unit is Soldier))
			check(world.grid.rebuild(World.HCELL, ents, xz, teams, men), "the grid is built")
		for n in 6:
			var unit := units[rng.randi_range(0, units.size() - 1)]
			unit.position = Vector3(rng.randf_range(-80.0, 80.0), 0.0, rng.randf_range(-80.0, 80.0))
			unit.gone = rng.randf() < 0.1
			if unit is Soldier:
				(unit as Soldier).life = Soldier.Life.ALIVE if rng.randf() < 0.8 else Soldier.Life.DOWNED
			squad.report(unit)
		if step % 20 == 13:
			# freed while the squad still lists him, his place in the grid too, and
			# a newcomer who may be given his row
			var at := rng.randi_range(0, units.size() - 1)
			var lost := units[at]
			squad.report(lost)
			if squad._tp_stale:
				squad._copy_contacts()
			squad.known.erase(lost.eid)
			lost.free()
			freed += 1
			units[at] = Soldier.new()
			units[at].world = world
			units[at].eid = 1000 + step
			units[at].position = floors[step % 60].position
		squad._buildings_t = -1.0  # (asked afresh)
		var got := squad.building_contacts()
		check(got == _buildings_before(squad), "step %d: who is in a house" % step)
		housed += got.size()
	check(housed > 300 and freed == 15, "%d in houses, %d freed" % [housed, freed])
	for unit in units:
		unit.free()
	for st in floors:
		st.free()
	world.free()


func test_reports_follow_a_man_who_moves_between_two_looks_in_a_tick() -> void:
	var world := World.new()
	world.time = 10.0
	var squad := Squad.new()
	squad.world = world
	var man := Soldier.new()
	man.world = world
	man.eid = 1
	squad.report(man)
	squad._copy_contacts()
	var first: Dictionary = squad.known[man.eid]
	squad.report_pos(Vector3.RIGHT)
	squad.report(man)
	check(is_same(first, squad.known[man.eid]), "no new record for an identical report")
	check(squad.in_combat(), "seeing him again confirms contact")
	man.position = Vector3(3, 0, 4)
	squad.report(man)
	eq(squad.known[man.eid].pos, man.position, "a move in the same tick is reported")
	check(is_same(first, squad.known[man.eid]), "in the entry he has")
	world.time += 1.0
	squad.report(man)
	eq(squad.last_known_near(man.position, 1.0, 0.1).t, world.time, "a later sighting renews the time")
	man.free()
	world.free()


## A shot tells every squad about of its firer in one call.
func test_one_call_tells_several_squads() -> void:
	var world := World.new()
	world.time = 10.0
	var squads: Array[Squad] = []
	for i in 6:
		var squad := Squad.new()
		squad.world = world
		squads.append(squad)
	var men: Array[Soldier] = []
	for i in 4:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		men.append(man)
	for step in 12:
		world.time += 0.3
		var man := men[step % 4]
		man.position = Vector3(step, 0, 0)
		man.gone = step == 7
		Squad.report_to(squads.slice(0, 3), man)
		for squad in squads.slice(3):
			squad.report(man)
		if step % 5 == 4:
			for squad in squads:
				squad._forget_stale_contacts()
	for squad in squads:
		eq(squad.known, squads[3].known, "the same contacts as squads told one by one")
	eq(squads[0].known.size(), 4, "every man known")
	eq(squads[0].known[4].pos, Vector3(11, 0, 0), "where he was last seen")
	Squad.report_to([], men[0])
	Squad.report_to(squads, null)
	for man in men:
		man.free()
	world.free()
