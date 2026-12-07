class_name CommanderBody
extends RefCounted
## A player's commander: the one soldier on the field a player moves with his
## own hands. He comes down by parachute where the player points, is walked,
## aimed and fired by the player's keys and mouse (the same `PilotInput` a
## vehicle's controls cross the wire as), and can climb into any vehicle of
## his side and take its controls (`Pilot`).
##
## The host moves him, as it moves every soldier; this is what it does with
## him each tick instead of asking his brain. He is still a soldier: rounds
## pin, wound and kill him, a blast throws him, and with the player's hands
## off him he holds his ground under his own head like any lone man.

const DROP_HEIGHT := 110.0  # how far above the ground his canopy opens (m)
const DESCENT := 6.0  # a round canopy's rate of fall (m/s)
const GLIDE := 5.0  # as fast as he can slip it across the ground (m/s)
const COOLDOWN := 60.0  # after one is lost, before the next can drop (s)
const REACH := 4.0  # how near a vehicle's hull he must stand to climb in (m)
const BAIL_HEIGHT := 15.0  # leaving a helicopter above this, he jumps with a canopy
const STARVE := 0.5  # nothing heard from the player for this long: his hands are off
const CROUCH_SPEED := 0.55  # bent double, of a walk
const THROW_NEAR := 8.0  # a grenade goes no nearer than this, and no further than THROW_FAR
const THROW_FAR := 26.0
const SIGHT_ASSIST := 0.55  # a man this near the sight line is what the sight is on (m)


## Which way his hands push him, flat on the map, no longer than 1: forward
## and sideways of where he is looking.
static func wish(inp: PilotInput) -> Vector3:
	return (Basis(Vector3.UP, inp.aim_yaw) * Vector3(inp.strafe, 0.0, -inp.throttle)).limit_length(1.0)


## The way he is looking.
static func aim_dir(inp: PilotInput) -> Vector3:
	return Basis(Vector3.UP, inp.aim_yaw) * Vector3(0.0, sin(inp.aim_pitch), -cos(inp.aim_pitch))


## Where one tick under the canopy takes him: down at its rate of fall, and
## across the ground as he slips it.
static func chute_step(pos: Vector3, inp: PilotInput, dt: float) -> Vector3:
	return pos + wish(inp) * GLIDE * dt + Vector3.DOWN * DESCENT * dt


## Where he comes down if he holds his line from `pos`, `height` above the ground.
static func landing(pos: Vector3, inp: PilotInput, height: float) -> Vector3:
	return pos + wish(inp) * GLIDE * (maxf(height, 0.0) / DESCENT)


## How fast his feet carry him as his hands have it: a walk, a sprint with
## the lift key held, bent double with it pushed down.
static func foot_speed(inp: PilotInput) -> float:
	if inp.lift < -0.5:
		return Soldier.SPEEDS[0] * CROUCH_SPEED
	return Soldier.SPEEDS[2] if inp.lift > 0.5 else Soldier.SPEEDS[0]


## Where one tick on foot takes him at `speed`. `can_step(from, to)` says
## whether the ground lets him: where it doesn't, he slides along whatever is
## in his way rather than stopping dead against it.
static func foot_step(pos: Vector3, inp: PilotInput, speed: float, dt: float, can_step: Callable) -> Vector3:
	var step := wish(inp) * speed * dt
	if step.length_squared() < 0.0000001:
		return pos
	if can_step.call(pos, pos + step):
		return pos + step
	for part: Vector3 in [Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
		if part.length_squared() > 0.0000001 and can_step.call(pos, pos + part):
			return pos + part
	return pos


## What his hands are doing this tick: nothing, if the player has him no
## longer or hasn't been heard from (he keeps looking where he was).
static func hands(s: Soldier) -> PilotInput:
	if s.ctl_in == null:
		s.ctl_in = PilotInput.new()
		s.ctl_in.aim_yaw = s.rotation.y
	if s.ctl_peer != 0 and s.life == Soldier.Life.ALIVE and s._ctl_starve <= STARVE:
		return s.ctl_in
	var still := PilotInput.new()
	still.aim_yaw = s.ctl_in.aim_yaw
	still.aim_pitch = s.ctl_in.aim_pitch
	return still


## (host) A tick under the canopy. Wounded he still comes down under it,
## unsteered; killed, it spills and he falls.
static func descend(s: Soldier, dt: float) -> void:
	var world := s.world
	if s.life == Soldier.Life.DEAD:
		s.chute = false
		world.push_props(s, {"chute": false})
		return
	s._ctl_starve += dt
	var inp := hands(s)
	var to := chute_step(s.position, inp, dt)
	var edge := MapDims.HALF - 3.0
	to.x = clampf(to.x, -edge, edge)
	to.z = clampf(to.z, -edge, edge)
	if s.life == Soldier.Life.ALIVE:
		s.rotation.y = inp.aim_yaw
		s.posture = Soldier.Post.STAND
		s.act = Soldier.Act.IDLE
	var ground := world.ground_y(to)
	if to.y > ground:
		s.position = to
		return
	# down: on the nearest ground a man can stand on (not a roof, not the river)
	to = world.nav.nearest_walkable(to)
	to.y = world.ground_y(to)
	s.position = to
	s._gy_t = -1.0
	s.chute = false
	s.hold_pos = to
	s.hold_face = Defs.dir_of(s.rotation.y)
	world.push_props(s, {"chute": false})
	world.stat("commander_landed")
	if s.life == Soldier.Life.ALIVE:
		# knees bent, a moment finding his feet
		s.posture = Soldier.Post.CROUCH
		s.flinch_t = 0.7


## (host) A tick on his feet in the player's hands: he looks where the sight
## is, goes where the keys push him, and the triggers work his weapon.
static func tick(s: Soldier, dt: float) -> void:
	var world := s.world
	s._ctl_starve += dt
	var inp := hands(s)
	s.fire_t -= dt
	if s.reload_t > 0.0:
		s.reload_t -= dt
		if s.reload_t <= 0.0:
			s._finish_reload()
	s.rotation.y = inp.aim_yaw
	s.peek_up = false
	s.blind = false
	var wading: bool = world.water != null and world.water.depth_at(s.position) > 0.15
	s.posture = Soldier.Post.CROUCH if inp.lift < -0.5 and not wading else Soldier.Post.STAND
	var moved := _walk(s, inp, dt)
	s.act = Soldier.Act.IDLE
	if s.vaulting:
		s.act = Soldier.Act.VAULT
	elif moved:
		s.act = Soldier.Act.RUN if inp.lift > 0.5 else Soldier.Act.WALK
	elif s.reload_t > 0.0:
		s.act = Soldier.Act.RELOAD
	var w := s.cur_weapon()
	if w.is_empty():
		return
	if inp.has(PilotInput.MISSILE) and s.reload_t <= 0.0 and s.mag < int(w.mag):
		s._start_reload()
	if inp.has(PilotInput.SMOKE) and s.frags > 0 and world.time >= s.grenade_cd:
		_throw(s, inp)
		return
	if inp.has(PilotInput.FIRE) and s.fire_t <= 0.0 and s.reload_t <= 0.0:
		var seen := sight(s, inp, float(w.range))
		s._shoot(seen[0], seen[1], moved, false)
		# (his finger, not a rifleman's habit of bursts and pauses: the
		# weapon's own rate for as long as the trigger is held)
		s.burst_left = 0
		s.fire_t = float(w.interval)
		world.stat("commander_shot")


## One tick's walking. True if he went anywhere.
static func _walk(s: Soldier, inp: PilotInput, dt: float) -> bool:
	var world := s.world
	var dir := wish(inp)
	var before := s.position
	s.vaulting = false
	if dir.length_squared() > 0.0001:
		var kind: int = world.nav.kind_at(s.position)
		var mul: float = world.terrain.speed_mul(s.position, false)
		if kind == Nav.SLOW:
			mul *= 0.3
		elif kind == Nav.LOW and s._barrier_ahead(dir.normalized()):
			s.vaulting = true
			mul *= 0.7
		# a shut door in his way he opens as he comes to it
		if not world.door_cells.is_empty() and world.time > s._door_t:
			s._door_t = world.time + 0.12
			var door: Structure = world.door_in_way(s.position, dir.normalized())
			if door != null and not door.gone and door.door_shut:
				door.open_door(s, false)
		var ok := func(a: Vector3, b: Vector3) -> bool:
			return world.nav.can_step(a, b) and (world.water == null or not world.water.too_deep(b))
		s.position = foot_step(s.position, inp, foot_speed(inp) * mul, dt, ok)
		s._last_dir = dir.normalized()
	var floor_y := s.base_y + (0.5 if s.vaulting else 0.0) + s._ground()
	var settled := s.position
	settled.y = lerpf(settled.y, floor_y, 1.0 - exp(-dt * 12.0))
	s.position = settled
	return Defs.flat(s.position - before).length_squared() > 0.000001


## What his sight is on, out to `reach`: the first wall, hull or ground along
## the line, or an enemy soldier standing in it nearer than that.
## [where, what (an Entity or null)]
static func sight(s: Soldier, inp: PilotInput, reach: float) -> Array:
	var world := s.world
	var from := s.eye_pos()
	var dir := aim_dir(inp)
	var end := from + dir * reach
	var what: Entity = null
	var r: Dictionary = world.combat.ray(from, end)
	if not r.is_empty():
		end = r.position
		what = world.combat.ent_of(r.get("collider"))
		if what != null and (what.gone or not what.is_hostile_to(s.team)):
			what = null
	var far := from.distance_to(end)
	var best := far
	for o: Soldier in world.soldiers_near(from + dir * (far * 0.5), far * 0.5 + 1.0):
		if o == s or o.gone or not o.is_hostile_to(s.team) or o.life == Soldier.Life.DEAD or o.life == Soldier.Life.HIDDEN:
			continue
		var c := o.center_point()
		var along := (c - from).dot(dir)
		if along < 0.5 or along >= best:
			continue
		if (from + dir * along).distance_to(c) <= SIGHT_ASSIST + (0.35 if o.posture == Soldier.Post.STAND else 0.0):
			best = along
			what = o
			end = c
	return [end, what]


## A grenade where he is looking, no nearer than is safe and no further than
## an arm can put one.
static func _throw(s: Soldier, inp: PilotInput) -> void:
	var world := s.world
	var at: Vector3 = sight(s, inp, THROW_FAR)[0]
	var flat := Defs.flat(at - s.position)
	var dist := clampf(flat.length(), THROW_NEAR, THROW_FAR)
	var dir := flat.normalized() if flat.length() > 0.1 else Defs.dir_of(inp.aim_yaw)
	at = s.position + dir * dist
	at.y = world.ground_y(at)
	s.frags -= 1
	s.grenade_cd = world.time + 1.5
	s._begin_action("throw", 0.6, {"pos": at, "kind": "frag"})
	world.stat("commander_frag")
