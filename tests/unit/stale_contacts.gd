extends UnitTest
## A squad goes through its contacts to forget the stale and the gone
## (Squad._forget_stale_contacts) only when one of them may be: none reported
## before the oldest it kept last time can be 20 s old yet, and none can have
## gone while the world's count of departed contacts stands still. It must
## forget exactly whom the old walk over every contact forgot, whenever it
## is asked, however contacts come, go, are seen again or leave the field.


## Who the squad knows after forgetting, worked out the old way: everyone in
## `known` not seen for 20 s, or gone, struck off, the order kept.
func _left_before(squad: Squad) -> Array:
	var out := []
	for id: Variant in squad.known:
		var k: Dictionary = squad.known[id]
		if squad.world.time - float(k.t) > 20.0 or (k.e as Entity).gone:
			continue
		out.append(id)
	return out


func test_forgets_whom_the_old_walk_forgot() -> void:
	var world := World.new()
	world.time = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var squad := Squad.new()
	squad.world = world
	var men: Array[Soldier] = []
	for i in 40:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.life = Soldier.Life.ALIVE
		men.append(man)
	var forgotten := 0
	var gone := 0
	for step in 600:
		# (half seconds mostly, with lulls long enough for everyone to go cold)
		world.time += 23.0 if step % 150 == 149 else (6.0 if step % 37 == 36 else 0.5)
		for n in rng.randi_range(0, 4):
			var man := men[rng.randi_range(0, men.size() - 1)]
			man.position = Vector3(rng.randf_range(-80.0, 80.0), 0.0, rng.randf_range(-80.0, 80.0))
			squad.report(man)
		# now and then one leaves the field, and one comes back as another man would
		if rng.randf() < 0.08:
			var man := men[rng.randi_range(0, men.size() - 1)]
			gone += int(not man.gone)
			man.gone = true
		if rng.randf() < 0.05:
			men[rng.randi_range(0, men.size() - 1)].gone = false
		# (and now and then `known` is said to have changed some other way)
		if rng.randf() < 0.03:
			squad.contacts_changed()
		var left := _left_before(squad)
		forgotten += squad.known.size() - left.size()
		squad._forget_stale_contacts()
		eq(squad.known.keys(), left, "step %d: who is still known" % step)
		var ids := []
		for id: int in squad._tp_id:
			ids.append(id)
		eq(ids, left, "step %d: the flat copy is the same men in the same order" % step)
	check(forgotten > 100 and gone > 20, "%d forgotten, %d left the field" % [forgotten, gone])
	for man in men:
		man.free()
	world.free()


func test_a_contact_that_leaves_the_field_is_forgotten_at_the_next_look() -> void:
	var world := World.new()
	world.time = 10.0
	var squad := Squad.new()
	squad.world = world
	var man := Soldier.new()
	man.world = world
	man.eid = 5
	squad.report(man)
	squad._forget_stale_contacts()
	eq(squad.known.keys(), [5], "a fresh contact is kept")
	world.time += 0.5
	man.gone = true
	squad._forget_stale_contacts()
	eq(squad.known.keys(), [], "gone: forgotten")
	man.gone = false
	world.time += 0.5
	squad.report(man)
	world.time += 20.5
	squad._forget_stale_contacts()
	eq(squad.known.keys(), [], "20 s unseen: forgotten")
	man.free()
	world.free()


## Contacts put into `known` some other way (contacts_changed) may have left
## the field before the squad last looked, when the world's count of departed
## contacts already stood where it stands now: those are still looked at.
func test_a_contact_copied_in_after_it_left_is_forgotten() -> void:
	var world := World.new()
	world.time = 10.0
	var squad := Squad.new()
	squad.world = world
	var man := Soldier.new()
	man.world = world
	man.eid = 5
	man.reported = true
	man.gone = true  # (gone before the squad ever heard of him)
	var other := Soldier.new()
	other.world = world
	other.eid = 6
	squad.report(other)
	squad._forget_stale_contacts()
	eq(squad.known.keys(), [6], "a fresh contact is kept")
	squad.known[5] = {"e": man, "pos": Vector3.ZERO, "t": world.time}
	squad.contacts_changed()
	world.time += 0.5
	squad._forget_stale_contacts()
	eq(squad.known.keys(), [6], "the one already gone: forgotten")
	man.free()
	other.free()
	world.free()
