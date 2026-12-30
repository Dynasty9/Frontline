extends UnitTest
## How fires are drawn: which of them put ash in the air round the camera
## (AshFall), and which of a fire's flames are left when it's far off (FilmedFire).


func test_only_big_fires_near_by_drop_ash() -> void:
	var here := Vector3(10, 2, 10)
	var sources := [
		[here + Vector3(30, 0, 0), 2.0, 1.0, Vfx.SMOKE_WOOD],
		[here + Vector3(5, 0, 0), 2.0, 1.0, Vfx.SMOKE_WOOD],
		[here + Vector3(4, 0, 0), 0.2, 1.0, Vfx.SMOKE_WOOD],  # a small one
		[here + Vector3(4, 0, 0), 2.0, 0.05, Vfx.SMOKE_WOOD],  # a big one nearly out
		[here + Vector3(200, 0, 0), 2.6, 1.0, Vfx.SMOKE_WOOD],  # a big one far off
	]
	var found := AshFall.near_fires(sources, here)
	assert(found.size() == 2, "Two of these fires should drop ash here, not %d" % found.size())
	assert(found[0][1] == here + Vector3(5, 0, 0), "The nearest comes first")


func test_the_ash_of_many_fires_has_a_ceiling() -> void:
	var sources: Array = []
	for i: int in 40:
		sources.append([Vector3(i, 0, 0), 2.0, 1.0, Vfx.SMOKE_WOOD])
	assert(AshFall.near_fires(sources, Vector3.ZERO).size() == AshFall.FIRES, "However many burn, only the nearest few are reckoned with")


func test_burning_fuel_drops_less_ash_than_timber() -> void:
	var wood: Array = AshFall.near_fires([[Vector3.ZERO, 2.0, 1.0, Vfx.SMOKE_WOOD]], Vector3.ZERO)
	var fuel: Array = AshFall.near_fires([[Vector3.ZERO, 2.0, 1.0, Vfx.SMOKE_FUEL]], Vector3.ZERO)
	assert(fuel[0][3] < wood[0][3] * 0.5, "Fuel burns to soot, not flakes")


## Far off only the lowest ranks of a fire's flames are drawn: they must be
## spread over the whole of it, not all at one end.
func test_the_flames_left_far_off_are_spread_over_the_fire() -> void:
	for count: int in [6, 14, 40, 72]:
		var kept: Array[int] = []
		var ranks := {}
		for i: int in count:
			var rank := FilmedFire._rank(i, count)
			assert(rank >= 0.0 and rank <= 1.0, "A rank runs from 0 to 1")
			ranks[rank] = true
			if rank <= 0.3:
				kept.append(i)
		assert(ranks.size() == count, "No two flames share a rank")
		for n: int in range(1, kept.size()):
			assert(kept[n] - kept[n - 1] <= 4, "A gap of %d flames in a fire of %d" % [kept[n] - kept[n - 1], count])
