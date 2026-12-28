extends UnitTest
## Men who come close to the camera are given their own models a step a frame
## (SoldierViewBatch.may_make_model), standing in the plain distant figure until
## then: the man in front of the lens must not wait for a whole company.

const MEN := 40
const STEPS := 6
const STEP_US := 4000


## The frame each man's model is whole in, his place in the army being i and
## his distance `far[i]`.
func _whole_at(far: Array[float]) -> Array[int]:
	var army := SoldierViewBatch.new()
	var men: Array[Soldier] = []
	var steps: Array[int] = []
	var whole: Array[int] = []
	for i in MEN:
		men.append(Soldier.new())
		steps.append(0)
		whole.append(-1)
	for frame in MEN * STEPS + 10:
		await get_tree().process_frame
		for i in MEN:
			if whole[i] < 0 and army.may_make_model(men[i], far[i], steps[i] > 0):
				steps[i] += 1
				army.made_model(STEP_US, steps[i] == STEPS)
				if steps[i] == STEPS:
					whole[i] = frame
	for man in men:
		man.free()
	army.free()
	return whole


func test_the_nearest_man_is_made_first() -> void:
	var far: Array[float] = []
	for i in MEN:
		far.append(70.0 - i * 1.5)  # (the nearest is the last of the army)
	var whole: Array[int] = await _whole_at(far)
	check(whole[MEN - 1] <= STEPS * 2 + 2, "the nearest is whole in a few frames: %d" % whole[MEN - 1])
	check(whole[MEN / 2] < whole[0], "then the men behind him: %d, %d" % [whole[MEN / 2], whole[0]])
	check(whole.min() >= 0, "and everyone in the end")
	check(whole.max() <= MEN * STEPS + 5, "no later than before: %d" % whole.max())
