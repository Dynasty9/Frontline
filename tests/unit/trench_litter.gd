extends UnitTest
## What lies about the trench assault's line (TrenchMap._litter): it stays on
## the ground it was dropped on, out of the trenches men fight in.


func test_the_spoil_runs_from_the_cut_to_the_ground() -> void:
	for i: int in 40:
		var edge := Vector3(i * 1.7, 0, i * -0.9)
		check(TrenchNet.spoil_height(edge, 0.0) > 0.0, "the lip stands over the ground")
		check(TrenchNet.spoil_height(edge, 0.5) < 0.8, "the crest is knee high at most")
		eq(TrenchNet.spoil_height(edge, 3.0), 0.0, "and it's run out a few metres back")


func test_a_shell_hole_is_known_by_its_width() -> void:
	var hollows := {Vector2i(0, 0): [Vector3(4.0, 2.0, 4.0)]}
	check(TrenchMap._in_hole(Vector3(5.5, 0, 4.0), hollows), "inside a big hole")
	check(TrenchMap._in_hole(Vector3(4.0, 0, 2.0), hollows), "and across it")
	check(not TrenchMap._in_hole(Vector3(8.0, 0, 4.0), hollows), "but not beside it")


func test_a_clod_lies_on_the_bank_and_not_over_the_cut() -> void:
	check(TrenchMap._lies_on_bank(0.8, 0.8, 0.2), "a big clod well back on the bank")
	check(not TrenchMap._lies_on_bank(0.1, 0.1, 0.2), "a big one at the edge would hang over it")
	check(TrenchMap._lies_on_bank(0.2, 0.2, 0.06), "a crumb may lie close to it")
	check(not TrenchMap._lies_on_bank(0.5, 1.4, 0.1), "round a corner the bank has been dug away")


func test_the_cut_is_measured_from_its_edge() -> void:
	var segs := [[0, Vector3(4, 0, 0), 0.0, 6.0], [0, Vector3(4, 0, -1.0), PI * 0.5, 0.9]]
	check(TrenchMap._to_cut(Vector3(4, 0, 0.3), segs) < 0.0, "in the trench")
	near(TrenchMap._to_cut(Vector3(2, 0, 1.72), segs), 1.0, 0.01, "a metre in front of it")
	check(TrenchMap._to_cut(Vector3(4, 0, -1.6), segs) < 0.0, "in the recess dug into its back wall")
	check(TrenchMap._to_cut(Vector3(2, 0, -1.6), segs) > 0.8, "and beside the recess, on the bank")


func test_the_spoil_is_rounded_over_not_brought_to_an_edge() -> void:
	near(TrenchNet._through(TrenchNet.SPOIL_INNER, 0.0), 0.0, 0.001, "from the lip")
	near(TrenchNet._through(TrenchNet.SPOIL_INNER, 1.0), 1.0, 0.001, "up to the crest")
	check(TrenchNet._through(TrenchNet.SPOIL_INNER, 0.5) > 0.6, "most of the way up by half way in")
	near(TrenchNet._through(TrenchNet.SPOIL_OUTER, 0.0, 1.0, 0.0), 1.0, 0.001, "from the crest")
	near(TrenchNet._through(TrenchNet.SPOIL_OUTER, 1.0, 1.0, 0.0), 0.0, 0.001, "down to the ground")
	check(TrenchNet._through(TrenchNet.SPOIL_OUTER, 0.4, 1.0, 0.0) > 0.6, "still high a good way out")
	check(TrenchNet._through(TrenchNet.SPOIL_OUTER, 0.8, 1.0, 0.0) < 0.2, "and its foot runs out nearly flat")
