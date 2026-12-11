extends UnitTest

## The same burst cracking past rattles a man more the less he has between
## him and the gun: standing in the open worst, flat on the ground or behind
## a hedge a little less, behind sandbags or a stone wall much less - and a wall
## does nothing for him once the gun is round on his flank.
func test_suppression_depends_on_the_cover_between_him_and_the_gun() -> void:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var world := World.new()
	world.has_view = false
	world.nav = Nav.new()
	var gun := Vector3(0, 0, 60)
	var men := {}
	var i := 0
	for k: String in ["open", "prone", "soft", "hard", "flanked"]:
		var s := Soldier.new()
		s.world = world
		s.eid = 10 + i
		s.hp = 100.0
		s.position = Vector3(-8 + i * 4, 0, 0)
		world.add_child(s)
		world._hadd(s)
		men[k] = s
		i += 1
	(men.prone as Soldier).posture = Soldier.Post.PRONE
	for k: String in ["soft", "hard", "flanked"]:
		var s: Soldier = men[k]
		s.at_cover = true
		s.cover_type = Soldier.Cov.LOW
		s.cover_h = 1.0
		s.cover_mat = Cover.SOFT if k == "soft" else Cover.HARD
		s.cover_n = Vector3(0, 0, 1)  # facing the gun
	var flank: Soldier = men.flanked
	flank.cover_n = Vector3(1, 0, 0)  # his wall faces east: the gun is off to his left
	for s: Soldier in men.values():
		s.add_suppression(30.0, gun)
	var v := {}
	for k: String in men:
		v[k] = (men[k] as Soldier).suppression
	assert(v.open > v.prone, "flat on the ground helps a little: %s" % str(v))
	assert(v.open > v.soft, "a hedge or a fence helps a little (it hides him, it doesn't stop rounds): %s" % str(v))
	assert(v.soft > v.hard and v.prone > v.hard, "sandbags or a stone wall help most: %s" % str(v))
	assert(is_equal_approx(v.flanked, v.open), "a wall the gun is round the side of is no help: %s" % str(v))
	world.free()
