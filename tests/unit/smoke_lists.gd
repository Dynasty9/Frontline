extends UnitTest
## Combat.smoke_blocks works from flat lists of the clouds, copied out of the
## smoke rounds and the fires' smoke the first time a line is asked about
## after one of them changed. A line must be closed exactly when some cloud
## of a round thick enough to hide a man (over 0.8 m) or of a fire crosses it,
## and a cloud that has grown, thinned, come or gone must count at once.


func _world() -> World:
	var w := World.new()
	w.combat = Combat.new(w)
	w.fires = Fires.new(w)
	return w


func _round(w: World, at: Vector3, r: float) -> Projectile:
	var p := Projectile.new()
	p.world = w
	p.position = at
	p.smoke_r = r
	w.smoke_projectiles.append(p)
	return p


func _by_each_cloud(w: World, a: Vector3, b: Vector3) -> bool:
	for p: Projectile in w.smoke_projectiles:
		if p.smoke_r > 0.8 and Defs.seg_sphere(a, b, p.position + Vector3(0, 1.4, 0), p.smoke_r):
			return true
	for sm: Array in w.fires.smokes:
		if Defs.seg_sphere(a, b, sm[0], sm[1]):
			return true
	return false


func test_a_line_is_closed_as_by_each_cloud_alone() -> void:
	var w := _world()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 12:
		_round(w, Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60)), rng.randf_range(0.0, 6.5))
	for i in 6:
		w.fires.smokes.append([Vector3(rng.randf_range(-60, 60), 1.3, rng.randf_range(-60, 60)), rng.randf_range(1.2, 8.0)])
	var closed := 0
	for i in 2000:
		var a := Vector3(rng.randf_range(-70, 70), rng.randf_range(0.3, 2.0), rng.randf_range(-70, 70))
		var b := a + Vector3(rng.randf_range(-60, 60), rng.randf_range(-1, 1), rng.randf_range(-60, 60)) if i % 5 else a
		var want := _by_each_cloud(w, a, b)
		eq(w.combat.smoke_blocks(a, b), want, "line %d" % i)
		closed += int(want)
	check(closed > 200 and closed < 1800, "the lines are a mix of closed and open (%d closed)" % closed)
	for p: Projectile in w.smoke_projectiles:
		p.free()
	w.free()


func test_a_changed_cloud_counts_at_once() -> void:
	var w := _world()
	var a := Vector3(-10, 1.5, 0)
	var b := Vector3(10, 1.5, 0)
	var p := _round(w, Vector3.ZERO, 0.0)
	check(not w.combat.smoke_blocks(a, b), "a round not yet smoking hides nothing")
	p.smoke_r = 4.0
	w.combat.smoke_changed()
	check(w.combat.smoke_blocks(a, b), "its cloud, once grown, closes the line")
	p.smoke_r = 0.5
	w.combat.smoke_changed()
	check(not w.combat.smoke_blocks(a, b), "thinned out, it no longer does")
	w.fires.smokes.append([Vector3(0, 1.5, 0), 3.0])
	w.combat.smoke_changed()
	check(w.combat.smoke_blocks(a, b), "a fire's smoke closes it")
	w.fires.smokes.clear()
	w.sim_ticks += 1  # (a new tick copies the clouds out afresh whatever changed)
	check(not w.combat.smoke_blocks(a, b), "and the next tick it's gone")
	w.smoke_projectiles.clear()
	p.free()
	w.free()


## With the native library the clouds go to a SmokeSet, which puts each line
## to them with the script's own sums in the same widths: it must give the
## script's answer for every line, the ones that only graze a cloud included.
func test_the_native_test_gives_the_scripts_answer() -> void:
	var w := _world()
	if w.combat._smoke_set == null:
		w.free()
		return  # (no native library here: the script is all there is)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 10:
		_round(w, Vector3(rng.randf_range(-60, 60), rng.randf_range(-1, 2), rng.randf_range(-60, 60)), rng.randf_range(0.5, 6.5))
	for i in 5:
		w.fires.smokes.append([Vector3(rng.randf_range(-60, 60), 1.3, rng.randf_range(-60, 60)), rng.randf_range(1.2, 8.0)])
	w.combat.smoke_blocks(Vector3.ZERO, Vector3.ONE)  # (the lists made)
	var clouds: PackedVector3Array = w.combat._smoke_c
	var radii: PackedFloat32Array = w.combat._smoke_r
	var closed := 0
	for i in 4000:
		var a := Vector3(rng.randf_range(-70, 70), rng.randf_range(0.3, 2.0), rng.randf_range(-70, 70))
		var b := a + Vector3(rng.randf_range(-60, 60), rng.randf_range(-1, 1), rng.randf_range(-60, 60))
		match i % 4:
			0:
				b = a + Vector3(rng.randf_range(-0.005, 0.005), 0, rng.randf_range(-0.005, 0.005))  # next to no length
			1:
				# just grazing a cloud: across it at its radius, give or take a hair
				var k := rng.randi() % clouds.size()
				var side := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				var mid := clouds[k] + side * (radii[k] + rng.randf_range(-0.0005, 0.0005))
				var along := side.cross(Vector3.UP) * rng.randf_range(2.0, 30.0)
				a = mid - along
				b = mid + along
		var want: bool = w.combat._smoke_blocks_script(a, b)
		eq(w.combat._smoke_set.blocks(a, b), want, "line %d" % i)
		closed += int(want)
	check(closed > 500 and closed < 3500, "the lines are a mix of closed and open (%d closed)" % closed)
	for p: Projectile in w.smoke_projectiles:
		p.free()
	w.free()
