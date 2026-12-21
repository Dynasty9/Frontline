extends UnitTest
## Squad.threat_points passes over a contact too far off, or no nearer than
## the ones it already has, before it looks at the man himself. That must not
## change what it gives: the same points, in the same order, as checking the
## man first (the way it was written before), whatever mix of fresh, stale,
## fallen and gone contacts and heard shots the squad holds.


## threat_points as it was before: every contact's man checked first.
func _as_before(squad: Squad, origin: Vector3, n: int) -> Array:
	var arr := []
	if n <= 0:
		return arr
	for k: Dictionary in squad.known.values():
		if squad.world.time - float(k.t) > 15.0:
			continue
		var e: Entity = k.e
		if e.gone:
			continue
		if e is Soldier and e.life != Soldier.Life.ALIVE:
			continue
		var p: Vector3 = k.pos
		var diff := p - origin
		squad._insert_threat(arr, n, diff.x * diff.x + diff.z * diff.z, p)
	for h: Variant in squad.heard:
		if squad.world.time - float(h[1]) < 8.0:
			var diff: Vector3 = h[0] - origin
			squad._insert_threat(arr, n, diff.x * diff.x + diff.z * diff.z + 400.0, h[0])
	var out := []
	for i in mini(n, arr.size()):
		if arr[i][0] > 120.0 * 120.0:
			break
		out.append(arr[i][1] + Vector3(0, 1.5, 0))
	return out


func test_the_same_threats_in_the_same_order_as_checking_each_man_first() -> void:
	var world := World.new()
	world.time = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var asked := 0
	var found := 0
	for trial in 40:
		var squad := Squad.new()
		squad.world = world
		for i in rng.randi_range(0, 80):
			var man := Soldier.new()
			man.world = world
			man.eid = trial * 1000 + i + 1
			man.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD][rng.randi_range(0, 4)]
			man.gone = rng.randf() < 0.1
			# (whole metres now and then, so some lie exactly as far as others)
			var at := Vector3(rng.randf_range(-150.0, 150.0), 0.0, rng.randf_range(-150.0, 150.0))
			if rng.randf() < 0.3:
				at = at.round()
			man.position = at
			squad.known[man.eid] = {"e": man, "pos": at, "t": world.time - rng.randf_range(0.0, 20.0)}
		for i in rng.randi_range(0, 6):
			squad.heard.append([Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0)), world.time - rng.randf_range(0.0, 12.0)])
		for o in 5:
			var origin := Vector3(rng.randf_range(-60.0, 60.0), 0.0, rng.randf_range(-60.0, 60.0))
			if o == 0:
				origin = Vector3.ZERO
			for n: int in [0, 1, 3, 5]:
				var got := squad.threat_points(origin, n)
				eq(got, _as_before(squad, origin, n), "trial %d, from %s, the nearest %d" % [trial, origin, n])
				asked += 1
				found += got.size()
	# (most asks found something to compare)
	check(found > asked, "threats found: %d over %d asks" % [found, asked])


## The squad keeps its own copy of what it knows for this; a man seen again
## where he now stands, a new contact and a forgotten one must all show in the
## very next ask, as they do in `known` itself.
func test_a_contact_seen_again_a_new_one_and_a_forgotten_one_count_at_once() -> void:
	var world := World.new()
	world.time = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var squad := Squad.new()
	squad.world = world
	var men: Array[Soldier] = []
	for i in 30:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.life = Soldier.Life.ALIVE
		man.position = Vector3(rng.randf_range(-100.0, 100.0), 0.0, rng.randf_range(-100.0, 100.0))
		men.append(man)
		if i < 20:
			squad.report(man)
	for step in 60:
		world.time += 0.5
		var man := men[rng.randi_range(0, men.size() - 1)]
		man.position = Vector3(rng.randf_range(-100.0, 100.0), 0.0, rng.randf_range(-100.0, 100.0))
		squad.report(man)
		if step % 15 == 14:
			squad._forget_stale_contacts()
		for o in 3:
			var origin := Vector3(rng.randf_range(-60.0, 60.0), 0.0, rng.randf_range(-60.0, 60.0))
			eq(squad.threat_points(origin, 3), _as_before(squad, origin, 3), "step %d, from %s" % [step, origin])
	# (the man last seen must be among the nearest from where he stands)
	var last := men[0]
	last.position = Vector3(5.0, 0.0, 5.0)
	squad.report(last)
	check(squad.threat_points(Vector3(5.0, 0.0, 5.0), 1) == [Vector3(5.0, 1.5, 5.0)], "a man seen again counts where he was seen last")
	check(squad.known.size() < 30, "some contacts were forgotten (%d known)" % squad.known.size())


func test_fallen_contacts_do_not_hide_the_rest_of_a_sector() -> void:
	var world := World.new()
	world.time = 20.0
	var squad := Squad.new()
	squad.world = world
	# All six are the same distance away. Their reporting order decides
	# which side he watches, even when he must look beyond the first four.
	var men: Array[Soldier] = []
	for p: Vector3 in [Vector3(5, 0, 0), Vector3(3, 0, 4), Vector3(0, 0, 5),
			Vector3(-3, 0, 4), Vector3(-5, 0, 0), Vector3(-3, 0, -4)]:
		var man := Soldier.new()
		man.world = world
		man.eid = men.size() + 1
		man.position = p
		men.append(man)
		squad.report(man)
	eq(squad.threat_points(Vector3.ZERO, 3), _as_before(squad, Vector3.ZERO, 3), "ties in the first three")
	men[0].life = Soldier.Life.DOWNED
	men[2].gone = true
	men[3].life = Soldier.Life.DEAD
	for n: int in [1, 3, 4, 5]:
		eq(squad.threat_points(Vector3.ZERO, n), _as_before(squad, Vector3.ZERO, n), "ties with casualties")
	squad.report_pos(Vector3.ZERO)
	eq(squad.threat_points(Vector3.ZERO, 4), _as_before(squad, Vector3.ZERO, 4), "include the heard shot")
	# Just four within reach, even though the squad knows about six.
	for i in [4, 5]:
		men[i].position.x = 130.0
		squad.report(men[i])
	eq(squad.threat_points(Vector3.ZERO, 3), _as_before(squad, Vector3.ZERO, 3), "no more within reach")
	for man in men:
		man.free()
	world.free()
