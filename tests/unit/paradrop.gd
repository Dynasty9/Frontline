extends UnitTest
## Parachute drops (Paradrop): the tables behind them, and the arithmetic of
## where a stick is let go so that it comes down on the spot.


func test_each_side_has_a_drop_and_its_squad_comes_only_by_parachute() -> void:
	var sides := {}
	for k: String in Defs.SUPPORT:
		var sd: Dictionary = Defs.SUPPORT[k]
		if not sd.has("drop"):
			continue
		check(Paradrop.is_drop(k), "%s is a drop" % k)
		eq(String(sd.fly), "drop", "%s is flown as a drop" % k)
		eq(String(sd.shape), "line", "%s is aimed by dragging a line" % k)
		var squad := String(sd.drop)
		check(Defs.SQUADS.has(squad), "%s drops a squad that exists (%s)" % [k, squad])
		eq(int(Defs.SQUADS[squad].team), int(sd.team), "%s belongs to the side that drops it" % squad)
		check(Paradrop.stick_of(squad) >= 4, "%s is a squad's worth of men" % squad)
		for b: String in Defs.BUILDINGS:
			for list: Array in Defs.BUILDINGS[b].get("produces", []):
				check(not squad in list, "%s isn't trained at the %s" % [squad, b])
		sides[int(sd.team)] = true
	check(sides.has(0) and sides.has(1), "both sides have one")
	check(not Paradrop.is_drop("airstrike"), "an airstrike drops nobody")


func test_the_stick_leaves_the_door_evenly_about_the_release_point() -> void:
	var n := 6
	var gap := float(Defs.PARA.gap)
	near(Paradrop.exit_along(0, n) + Paradrop.exit_along(n - 1, n), 0.0, 0.001, "first and last are as far before it as after")
	for i in range(1, n):
		near(Paradrop.exit_along(i, n) - Paradrop.exit_along(i - 1, n), gap, 0.001, "man %d follows %d by the gap" % [i, i - 1])


func test_the_release_point_allows_for_the_throw_and_the_wind() -> void:
	var spot := Vector3(40, 0, -25)
	var alt := float(Defs.PARA.alt)
	var secs := Paradrop.fall_time(alt)
	check(secs > 10.0 and secs < 20.0, "about a quarter of a minute in the air (%.1f s)" % secs)
	var carry := Paradrop.wind_carry(alt)
	check(carry.length() > 5.0 and carry.normalized().dot(Fires.WIND.normalized()) > 0.99, "carried downwind (%.1f m)" % carry.length())
	for dir: Vector3 in [Vector3.RIGHT, Vector3.FORWARD, Vector3(-0.6, 0, 0.8)]:
		var rel := Paradrop.release_point(spot, dir)
		var back := spot - rel
		# what is left once the wind is taken out is the forward throw, along the run
		var throw := back - carry
		near(throw.normalized().dot(dir), 1.0, 0.001, "let go short of the spot along the run")
		near(throw.length(), float(Defs.PARA.speed) * Paradrop.THROW_TAU, 0.01, "by the throw of the aircraft's speed")


## A man let go at the release point's height with the aircraft's speed, flown
## by the same rules the host flies him by (wind and no steering): he comes
## down within a few metres of where the arithmetic says.
func test_a_man_let_go_at_the_release_point_comes_down_on_the_spot() -> void:
	var pd: Dictionary = Defs.PARA
	var spot := Vector3(10, 0, 20)
	var dir := Vector3.RIGHT
	var p := Paradrop.release_point(spot, dir) + Vector3(0, float(pd.alt), 0)
	var v := dir * float(pd.speed)
	var dt := 1.0 / 30.0
	var t := 0.0
	while p.y > 0.0 and t < 60.0:
		t += dt
		if t < float(pd.open):
			v.y -= 9.8 * dt
			v.x *= exp(-dt / Paradrop.THROW_TAU)
			v.z *= exp(-dt / Paradrop.THROW_TAU)
		else:
			v.y = lerpf(v.y, -float(pd.fall), 1.0 - exp(-dt * 3.0))
			var wind := Fires.WIND * float(pd.drift)
			v.x = lerpf(v.x, wind.x, 1.0 - exp(-dt * 2.5))
			v.z = lerpf(v.z, wind.z, 1.0 - exp(-dt * 2.5))
		p += v * dt
	var miss := Vector2(p.x - spot.x, p.z - spot.z).length()
	check(miss < 6.0, "within a few metres of the spot without steering (%.1f m off after %.1f s)" % [miss, t])


## A canopy on the ground is silk in folds, as wide as it was in the air but
## for what the folds take up, its cords running back upwind of it.
func test_a_landed_canopy_lies_in_folds() -> void:
	var box := Paradrop.heaped().get_aabb()
	check(box.size.y > 0.15 and box.size.y < 0.9, "It has some height to it, and not much: %s" % box.size)
	check(box.size.x > Paradrop.CANOPY_R * 1.2 and box.size.x < Paradrop.CANOPY_R * 2.0, "and its own width")
	check(box.position.y > -0.05 and box.position.y < 0.05, "down on the ground")
	check(Paradrop.heaped_cords().get_aabb().position.x < box.position.x - 1.5, "with its cords out to where he let go of them")
	var normals: PackedVector3Array = Paradrop.heaped().surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var tilted := 0
	for n: Vector3 in normals:
		if n.y < 0.9:
			tilted += 1
	check(tilted > normals.size() / 4, "Its folds catch the light: %d of %d" % [tilted, normals.size()])
	# (spilled_silk.gdshader reads each bit's place on the open canopy off its UV)
	var rim := 0.0
	var mid := INF
	for uv: Vector2 in (Paradrop.heaped().surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] as PackedVector2Array):
		rim = maxf(rim, (uv - Vector2.ONE * 0.5).length() / 0.495)
		mid = minf(mid, (uv - Vector2.ONE * 0.5).length())
	near(rim, 1.0, 0.01, "the cloth is the whole round of it")
	check(mid < 0.01, "crown and all")
