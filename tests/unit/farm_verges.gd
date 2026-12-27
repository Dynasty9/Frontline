extends UnitTest
## What a farm sets along the road (TownGen.frontage, verge_spot) stays off it
## where the road bends away from the farm's straight front.

const FRONT := Vector3(1.0, 0.0, 7.0)


## A road along x that turns across the farm's front past x = 6.
static func _bend(p: Vector3) -> float:
	var q := Vector3(p.x, 0.0, p.z)
	return minf(Defs.dist_point_segment(q, Vector3(-40, 0, 0), Vector3(6, 0, 0)), Defs.dist_point_segment(q, Vector3(6, 0, 0), Vector3(36, 0, 16)))


func test_the_fence_stops_short_of_the_road() -> void:
	var run := TownGen.frontage(FRONT, Vector3.RIGHT, 30.0, _bend)
	check(run.x == -15.0, "its whole length on the straight side (%.1f)" % run.x)
	check(run.y > 0.0 and run.y < 15.0, "cut short at the bend (%.1f)" % run.y)
	for i in 61:
		var at := lerpf(run.x, run.y, i / 60.0)
		check(_bend(FRONT + Vector3.RIGHT * at) >= TownGen.VERGE - 0.01, "off the road at %.1f" % at)


func test_the_pole_stands_on_the_verge() -> void:
	var straight := Vector3(-9.0, 0.0, 4.6)
	check(TownGen.verge_spot(straight, Vector3.BACK, _bend) == straight, "left where it was beside a straight road")
	var moved := TownGen.verge_spot(Vector3(10.0, 0.0, 4.6), Vector3.BACK, _bend)
	check(moved != Vector3.INF and _bend(moved) >= TownGen.VERGE, "moved back off the bend")
	check(TownGen.verge_spot(Vector3(10.0, 0.0, 4.6), Vector3.BACK, func(_p: Vector3) -> float: return 0.0) == Vector3.INF, "none where it is all road")


func test_fences_leave_the_road_open() -> void:
	var decor := []
	for i in 6:
		decor.append(["fence", Vector3(-6.0 + i * 2.2, 0.0, 0.0), 0.0, Vector3(2.2, 1.1, BuildingFences.LINKED if i < 5 else 0)])
	decor.append(["bench", Vector3.ZERO, 0.0, null])
	var kept := TownGen.fences_off_roads(decor, func(p: Vector3) -> float: return absf(p.x))
	eq(kept.size(), 4, "the bays on the road are gone, the bench is not a fence")
	check(int((kept[1][3] as Vector3).z) & BuildingFences.LINKED == 0, "the bay before the gap ends in its own post")
	check(int((kept[0][3] as Vector3).z) & BuildingFences.LINKED != 0, "the ones before share theirs")
