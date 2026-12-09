extends UnitTest
## A gun laid by hand (PilotView.lay): laid from its own muzzle onto the point
## the player's line of sight meets, it passes through that point, where a gun
## laid parallel to his sight passes under it by however far his eye is above
## the barrel.


func _dir(laid: Vector2) -> Vector3:
	return Basis(Vector3.UP, laid.x) * Vector3(0.0, sin(laid.y), -cos(laid.y))


func test_the_bearing_is_the_way_the_sight_looks() -> void:
	for to: Vector3 in [Vector3(0, 0, -1), Vector3(-3, 0.4, -20), Vector3(12, -1.5, 30), Vector3(5, 2, 0.5)]:
		var back := _dir(PilotView.bearing(to))
		check(back.is_equal_approx(to.normalized()), "%s comes back as %s" % [to, back])


func test_laid_from_the_muzzle_the_gun_meets_the_sight() -> void:
	# from the hatch: his eye a metre above the barrel, looking down at a man
	# lying 40 m off (his middle a quarter metre off the ground)
	var eye := Vector3(0, 3.0, 0)
	var muzzle := Vector3(0.4, 1.9, -4.5)
	var man := Vector3(-8.0, 0.25, -39.0)
	var sight := (man - eye).normalized()
	var at := eye + sight * eye.distance_to(man)
	var gun := _dir(PilotView.bearing(at - muzzle))
	var along := (man - muzzle).dot(gun)
	near((muzzle + gun * along).distance_to(man), 0.0, 0.01, "the gun's line passes through him")
	# laid parallel to his sight instead, it meets the ground short of him
	var t := muzzle.y / -sight.y
	check(Defs.flat(sight * t).length() < Defs.flat(man - muzzle).length() - 5.0, "parallel to the sight, the round lands well short (%.1f m of %.1f)" % [Defs.flat(sight * t).length(), Defs.flat(man - muzzle).length()])
