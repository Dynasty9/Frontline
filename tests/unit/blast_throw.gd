extends UnitTest
## Thrown off his feet by a blast, as he sees it (BlastThrow): over in the air,
## down hard, and up again with no jump in between, and by his own ears.

const DT := 1.0 / 60.0


func test_he_goes_down_and_gets_up() -> void:
	for aloft: float in [0.1, 0.4, 0.8]:
		for side: float in [-1.0, 1.0]:
			var it := BlastThrow.new()
			it.side = side
			var low := 0.0
			var landed := 0
			var last := 0.0
			var last_tip := Vector3.ZERO
			var most := 0.0
			var turned := 0.0
			var t := 0.0
			while t < aloft + BlastThrow.UP + 0.1:
				if it.run(DT, t < aloft):
					landed += 1
				low = maxf(low, it.sunk())
				most = maxf(most, absf(it.sunk() - last))
				turned = maxf(turned, (it.tipped() - last_tip).length())
				last = it.sunk()
				last_tip = it.tipped()
				t += DT
			eq(landed, 1, "he hits the ground once")
			check(low > 1.0, "down on it (%.2f m)" % low)
			check(most < 0.5, "%.2f m in a frame at most" % most)
			check(turned < 0.2, "%.2f rad in a frame at most" % turned)
			check(not it.busy() and it.sunk() == 0.0 and it.tipped() == Vector3.ZERO, "and up again as he was")


func test_he_rolls_the_way_hes_thrown() -> void:
	var it := BlastThrow.new()
	it.side = -1.0
	it.run(0.2, true)
	check(it.tipped().z < 0.0 and it.tipped().x > 0.0, "over to his right, and back")
	check(it.disarmed(), "his weapon knocked out of the way")


## The commander's ears are on the ground he's looking at. On foot, or in a
## seat, the ears are at the eyes: each of those views says so as it places the
## camera, or a thud at arm's length comes as late as one a hundred metres off.
func test_he_hears_from_where_he_is() -> void:
	for path: String in ["res://scripts/game/player/commander_view.gd", "res://scripts/game/player/pilot_view.gd"]:
		check("Sfx.ear = Vector3.INF" in FileAccess.get_file_as_string(path), path)


## Getting up is one heave: no stopping half way.
func test_he_gets_up_in_one() -> void:
	var it := BlastThrow.new()
	it.run(0.4, true)
	it.run(DT, false)
	var last := it.sunk()
	while it.down_t < BlastThrow.UP - 0.12:
		it.run(DT, false)
		if it.down_t > 0.56:
			check(last - it.sunk() > 0.008, "still rising at %.2f s (%.3f m)" % [it.down_t, last - it.sunk()])
		last = it.sunk()
