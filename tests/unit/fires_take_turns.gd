extends UnitTest
## Fires each burn on in their own turn: however many are lit at once, their
## heat is spread over the second, and each gives it off as often as ever.


class Counted extends Fires:
	var beats: Array[int] = []  # the tick of each one
	var now := 0

	func _patch_beat(_pt: Array) -> void:
		beats.append(now)


func test_a_burning_street_does_not_do_its_work_all_at_once() -> void:
	var w := World.new()
	w.settings = {"seed": 7}
	var fires := Counted.new(w)
	for i in 32:
		fires.patches.append([Vector3(i, 0, 0), 2.0, 1000.0, 2, fires._turn()])
	for n in 320:
		fires.now = n
		fires.tick(1.0 / 30.0)
	# (every eighth tick it burns on, and every fourth of those it's hot)
	check(fires.beats.size() >= 32 * 9 and fires.beats.size() <= 32 * 11, "each gives off its heat about once a second")
	var most := 0
	for n in 320:
		most = maxi(most, fires.beats.count(n))
	check(most <= 3, "no more than a few in one tick (%d)" % most)
	for pt: Array in fires.patches:
		near(pt[2], 1000.0 - 320.0 / 30.0, 0.3, "it has burned as long as it has been lit")
	w.free()


## The routes hear of a fire a few cells a tick, and of its going out as well.
func test_the_routes_forget_a_fire_that_is_out() -> void:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := World.new()
	w.settings = {"seed": 7}
	w.nav = Nav.new()
	var fires := Fires.new(w)
	fires._stamp(Vector3(3, 0, 3), 6.0, 1)
	fires.tick(0.03)
	eq(w.nav.heat.count(1), Fires.HEAT_CELLS, "only so many in a tick")
	for n in 5:
		fires.tick(0.03)
	eq(w.nav.heat.count(1), w.nav.cells_within(Vector3(3, 0, 3), 5.5).size(), "then all of it")
	fires._stamp(Vector3(3, 0, 3), 6.0, -1)
	for n in 6:
		fires.tick(0.03)
	eq(w.nav.heat.count(0), w.nav.heat.size(), "and none once it's out")
	w.free()
