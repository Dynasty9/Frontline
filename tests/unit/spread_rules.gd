extends UnitTest
## The rules' heavy work (who sees whom, the danger maps, the supply roads) is
## done a step a tick (Rules.tick), so no one tick carries all of it.


## Rules that note which step ran on which tick, and do nothing else.
class Paced extends Rules:
	var now := 0
	var looks := {}  # tick -> how many steps of a look ran in it
	var dangers := {}

	func _look() -> void:
		looks[now] = int(looks.get(now, 0)) + 1
		_vis_step = _vis_step + 1 if _vis_step < VIS_LAST else 0

	func _danger_maps() -> void:
		dangers[now] = int(dangers.get(now, 0)) + 1
		_danger_step = _danger_step + 1 if _danger_step < 8 else 0


func _paced(ticks: int, dt: float) -> Paced:
	var w := World.new()
	var r := Paced.new(w)
	for i in ticks:
		r.now = i
		w.time += dt
		r.tick(dt)
	w.free()
	return r


func _sum(steps: Dictionary) -> int:
	var n := 0
	for k: int in steps:
		n += int(steps[k])
	return n


func test_one_step_a_tick_and_never_both() -> void:
	var r := _paced(300, World.SIMULATION_STEP)
	eq(r.looks[0], Rules.VIS_LAST, "the battle's first look is made whole")
	for i: int in r.looks:
		check(i == 0 or r.looks[i] == 1, "tick %d: one step of a look" % i)
		check(not r.dangers.has(i), "tick %d: the danger maps wait for a tick with no look in it" % i)
	for i: int in r.dangers:
		eq(r.dangers[i], 1, "tick %d: one step of the danger maps" % i)
	# ten seconds: a look every 0.4 s or so, the danger maps every second
	check(_sum(r.looks) >= Rules.VIS_LAST * 22, "looks as often as before: %d steps" % _sum(r.looks))
	check(_sum(r.dangers) >= 8 * 9, "danger maps as often as before: %d steps" % _sum(r.dangers))


func test_longer_ticks_do_more_steps() -> void:
	# (--timescale=10: a third of a second a tick)
	var dt := World.SIMULATION_STEP * 10.0
	eq(Rules.steps_in(dt), 10, "ten ticks' steps in one that covers ten")
	eq(Rules.steps_in(World.SIMULATION_STEP), 1, "one as the game is played")
	eq(Rules.steps_in(World.SIMULATION_STEP * 0.5), 1, "and never none")
	var r := _paced(30, dt)
	for i: int in r.looks:
		eq(r.looks[i], Rules.VIS_LAST, "tick %d: a whole look" % i)
	for i: int in r.dangers:
		eq(r.dangers[i], 8, "tick %d: both sides' danger maps" % i)


class Reports extends Rules:
	func _seen_by(_t: int, _eyes: PackedVector4Array, _nights: PackedFloat64Array, from := 0, to := 1 << 30) -> PackedByteArray:
		var out := PackedByteArray()
		out.resize(mini(to, _vis_at.size()) - from)
		out.fill(1)
		return out


func test_who_goes_or_changes_sides_during_a_look_is_left_alone() -> void:
	var w := World.new()
	w.has_view = false
	w.flares = Flares.new(w)
	var men: Array[Soldier] = []
	for i in 4:
		var s := Soldier.new()
		s.world = w
		s.team = i % 2
		s.eid = i + 1
		s.vis_mask = 1 << s.team
		w.add_child(s)
		w.soldiers.append(s)
		men.append(s)
	var r := Reports.new(w)
	r._vis_step = 1
	for i in Rules.VIS_LAST - 1:
		r._look()
	# between the look and the handing out: one goes over, one is off the map,
	# one is freed, and a fifth man arrives
	men[1].team = 0
	men[2].gone = true
	w.soldiers.erase(men[3])
	men[3].free()
	var late := Soldier.new()
	late.world = w
	late.team = 1
	late.eid = 5
	w.add_child(late)
	w.soldiers.append(late)
	r._look()
	eq(r._vis_step, 0, "the look is done")
	eq(men[0].vis_mask, 3, "seen by the other side")
	eq(men[1].vis_mask, 2, "changed sides: as he was")
	eq(men[2].vis_mask, 1, "gone: as he was")
	eq(late.vis_mask, 0, "came after: the next look's")
	eq((r.sighted[1] as Dictionary).keys(), [1], "only the first man is on the enemy's map")
	w.free()
