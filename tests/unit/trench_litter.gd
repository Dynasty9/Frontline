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
