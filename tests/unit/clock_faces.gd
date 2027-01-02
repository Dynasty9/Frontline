extends UnitTest
## Public clocks: a tower's or a church's dial is round, and its two hands
## show a time a clock can show.


func test_the_hands_agree_on_the_time() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hours := {}
	for i in 200:
		var hands := BuildingKit.clock_hands(rng)
		# (each hour the minute hand goes round once as the hour hand goes a twelfth)
		var minutes := fposmod(hands.x * 12.0, TAU)
		var off := absf(angle_difference(minutes, hands.y))
		assert(off < 0.01, "The hour hand stands at %.3f, the minute hand at %.3f" % [hands.x, hands.y])
		hours[floori(hands.x / TAU * 12.0)] = true
	assert(hours.size() == 12, "Clocks should show every hour, not %d of them" % hours.size())


func test_a_wide_ring_is_round() -> void:
	# (a tower clock's rim, and a church's: how far its sides cut inside the circle)
	for outer: float in [0.82, 1.02]:
		var ring := BuildingKit.ring(outer - 0.12, outer)
		var flat := outer * (1.0 - cos(PI / ring.rings))
		assert(flat < 0.01, "A ring %.2f m wide is %.3f m off round" % [outer, flat])
	# (a handle stays as cheap as it was)
	assert(BuildingKit.ring(0.03, 0.05).rings == 12)
