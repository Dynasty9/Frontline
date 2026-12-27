extends UnitTest
## A village dog or cat hands the shader its pose (stride, leg swing, head)
## only when the pose has changed: one lying or standing still isn't sent the
## same numbers again every frame. The pose itself is what it always was.


## The pose as it was worked out before: every frame, from scratch.
static func _old_pose(ph: float, head: float, spd: float, st: int, species: int, dt: float) -> Array:
	var gait := 0 if spd < 1.8 else (1 if spd < 4.5 else 2)
	var stride: float = [0.9, 1.5, 3.0][gait] * Pet.SIZE[species]
	ph = fposmod(ph + spd * dt / stride, 1.0)
	var amp: float = [0.34, 0.45, 0.72][gait] * clampf(spd / 0.5, 0.0, 1.0)
	var down := 0.95 if st == Pet.ST_EAT or st == Pet.ST_MOURN else (0.35 if st == Pet.ST_IDLE else 0.0)
	head = move_toward(head, down, dt * 1.5)
	return [ph, head, Color(ph, (3.0 + species) / 8.0, amp, gait * 2.0 + minf(head, 0.99))]


func _pet(species: int) -> Pet:
	var p := Pet.new()
	p.species = species
	p._build_model()
	return p


func test_the_pose_is_the_same_as_before() -> void:
	for species: int in [Pet.DOG, Pet.CAT]:
		var p := _pet(species)
		var ph := 0.0
		var head := 0.0
		var dt := 1.0 / 60.0
		# standing about, walking, trotting, running, eating, slowing to a stop
		for step: Array in [[0.0, Pet.ST_IDLE], [1.2, Pet.ST_IDLE], [3.0, Pet.ST_IDLE], [6.5, Pet.ST_IDLE], [0.0, Pet.ST_EAT], [0.3, Pet.ST_IDLE], [0.0, Pet.ST_IDLE]]:
			p.spd = step[0]
			p.st = step[1]
			for i in 40:
				var old := _old_pose(ph, head, p.spd, p.st, species, dt)
				ph = old[0]
				head = old[1]
				p._pose(dt)
				eq(p._shown, old[2], "pose of a %s at %.1f m/s" % [Pet.NAMES[species], p.spd])
		p.free()


func test_a_still_animal_is_not_sent_its_pose_again() -> void:
	var p := _pet(Pet.DOG)
	p.spd = 0.0
	p.st = Pet.ST_IDLE
	# its head comes down to sniff about, and then it stands still
	for i in 120:
		p._pose(1.0 / 30.0)
	var sent := p._sent
	for i in 30:
		p._pose(1.0 / 30.0)
	eq(p._sent, sent, "nothing new is sent while it stands still")
	p.spd = 1.0
	p._pose(1.0 / 30.0)
	eq(p._sent, sent + 1, "it is sent its pose once it moves")
	p.free()


## Once its pose has come to rest it stops being drawn anew every frame, and
## starts again as soon as it would change: on the host when it moves or
## lifts its head, on a client when the host sends it anything new.
func test_a_still_animal_rests_until_it_moves() -> void:
	var p := _pet(Pet.CAT)
	p.srv = true
	p.spd = 0.0
	p.st = Pet.ST_IDLE
	p.set_process(true)
	for i in 120:
		p._pose(1.0 / 30.0)
	check(p._settled(), "standing still with its head down, it has settled")
	p.st = Pet.ST_WANDER
	check(not p._settled(), "it has not, once it means to lift its head and walk")
	p.st = Pet.ST_IDLE
	p.spd = 0.4
	check(not p._settled(), "nor while it is moving")
	# a client's copy settles only once it has arrived where the host put it
	var c := _pet(Pet.DOG)
	c.srv = false
	c.st = Pet.ST_EAT
	c._head = 0.95  # (eating: its head right down)
	c.net_pos = Vector3(2, 0, 0)
	c.net_yaw = 1.0
	check(not c._settled(), "a client's copy still on its way has not settled")
	c.position = Vector3(2, 0, 0.000001)
	c.rotation.y = 1.00001
	check(c._settled(), "within a hair of it, it has")
	eq(c.position, Vector3(2, 0, 0), "and is put exactly there")
	eq(c.rotation.y, 1.0, "facing exactly the host's way")
	p.free()
	c.free()
