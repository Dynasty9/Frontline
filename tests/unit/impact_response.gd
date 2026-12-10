extends UnitTest
func test_hits_push_the_body_away_the_same_at_any_frame_rate_and_stay() -> void:
	for direction in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var motion := HumanoidMotion.new()
		motion.react(direction, 0.5)
		var tilt := motion.hit.step(0.08)
		var displaced := Basis.from_euler(tilt) * Vector3.UP - Vector3.UP
		if displaced.dot(direction) <= 0.0:
			fail("A hit bends the body toward the shooter instead of away")
			return
	# A distant unit updated once must recover like a nearby unit updated at 60 Hz.
	var nearby := ImpactResponse.new()
	var far := ImpactResponse.new()
	nearby.kick(Vector3(2, -1, 0.5))
	far.kick(Vector3(2, -1, 0.5))
	for i in 30:
		nearby.step(1.0 / 60.0)
	far.step(0.5)
	if nearby.offset.distance_to(far.offset) > 0.00001 or nearby.velocity.distance_to(far.velocity) > 0.00001:
		fail("Impact recovery depends on rendering frequency")
		return
	for i in 100:
		nearby.kick(Vector3(100, 0, 0))
	if nearby.velocity.length() > 3.001:
		fail("Repeated hits exceed the bounded reaction")
		return
	nearby.step(10.0)
	if not nearby.offset.is_finite() or nearby.offset.length() > 0.001:
		fail("A long frame leaves an unstable reaction")
		return
	var travel := Vector3(0, 0, -4)
	for part in HumanoidRig.ORDER:
		if not ImpactResponse.death_velocity(travel, Vector3.ZERO, 2, part).is_equal_approx(travel):
			fail("A collapsing limb loses the soldier's movement")
			return


func fail(message: String) -> void:
	push_error(message)
