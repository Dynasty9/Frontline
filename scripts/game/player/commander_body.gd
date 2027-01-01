class_name CommanderBody
extends RefCounted
## A player's commander: the one soldier on the field a player moves with his
## own hands. He comes down by parachute where the player points (as the
## paratroopers do: `Paradrop` flies him, and lets the player slip his canopy),
## is walked, aimed and fired by the player's keys and mouse (the same `PilotInput` a
## vehicle's controls cross the wire as), and can climb into any vehicle of
## his side and take its controls (`Pilot`).
##
## The host moves him, as it moves every soldier; this is what it does with
## him each tick instead of asking his brain. He is still a soldier: rounds
## pin, wound and kill him, a blast throws him, and with the player's hands
## off him he holds his ground under his own head like any lone man.

const COOLDOWN := 60.0  # after one is lost, before the next can drop (s)
const REACH := 4.0  # how near a vehicle's hull he must stand to climb in (m)
const BAIL_HEIGHT := 15.0  # leaving a helicopter above this, he jumps with a canopy
const STARVE := 0.5  # nothing heard from the player for this long: his hands are off
const CROUCH_SPEED := 0.55  # bent double, of a walk
const PRONE_SPEED := 0.28  # crawling, of a walk
const AIM_SPEED := 0.6  # rifle up at his shoulder, of a walk
const HOP := 3.6  # a jump's speed off the ground (m/s): up over a fence or a low wall, not much more
const GRAVITY := 9.8
## Crouching out of a sprint he drops onto his hip and slides: off at a little
## over his running speed, slowing to a crouched walk over SLIDE_TIME, the way
## he was running whatever his keys say.
const SLIDE_TIME := 0.9
const SLIDE_START := 1.15  # of a sprint
## How high his eyes are for each `Soldier.Post`: where his player looks from
## (`CommanderView`), and so where his rounds are laid from.
const EYE := {Soldier.Post.STAND: 1.62, Soldier.Post.CROUCH: 1.05, Soldier.Post.PRONE: 0.36}
const MELEE_REACH := 2.0  # how near a man must be for the butt of his rifle to reach him (m)
const MELEE_CONE := 0.5  # and how square in front of him (the cosine off his look)
const SIGHT_ASSIST := 0.55  # a man this near the sight line is what the sight is on (m)
const TAPS := PilotInput.FIRE | PilotInput.MISSILE | PilotInput.SMOKE | PilotInput.JUMP | PilotInput.MELEE  # presses that count however short


## Which way his hands push him, flat on the map, no longer than 1: forward
## and sideways of where he is looking.
static func wish(inp: PilotInput) -> Vector3:
	return (Basis(Vector3.UP, inp.aim_yaw) * Vector3(inp.strafe, 0.0, -inp.throttle)).limit_length(1.0)


## The way he is looking.
static func aim_dir(inp: PilotInput) -> Vector3:
	return Basis(Vector3.UP, inp.aim_yaw) * Vector3(0.0, sin(inp.aim_pitch), -cos(inp.aim_pitch))


## Is he in the air under his canopy? The host knows it of itself; any other
## computer by what it is sent of him, as it knows to draw the canopy over him.
static func in_air(s: Soldier) -> bool:
	return s.chute >= 0.0 if s.srv else s.act == Soldier.Act.CHUTE


## Where he comes down if he holds his line: from `pos`, `height` above the
## ground, going across it at `drift` and down at `fall` (m/s, as he is seen
## to move: no slower than half a canopy's rate, so the mark doesn't fly off
## while the reading settles).
static func landing(pos: Vector3, drift: Vector3, fall: float, height: float) -> Vector3:
	return pos + Defs.flat(drift) * (maxf(height, 0.0) / maxf(fall, float(Defs.PARA.fall) * 0.5))


## Where his player looks from: his own eyes as he's standing now, which is
## where the sights are, and so where his rounds are laid from.
static func eye(s: Soldier) -> Vector3:
	return s.position + Vector3.UP * float(EYE.get(s.posture, EYE[Soldier.Post.STAND]))


## How he holds himself as his hands have it (`PilotInput.lift`): standing
## (a sprint above half), crouched (below minus a quarter), flat on the
## ground (minus three quarters and lower).
static func stance(inp: PilotInput) -> int:
	if inp.lift <= -0.75:
		return Soldier.Post.PRONE
	return Soldier.Post.CROUCH if inp.lift < -0.25 else Soldier.Post.STAND


## Is he sprinting: the key held, going forward, and neither aiming nor
## firing (a man runs with his rifle across him, not at his shoulder).
static func sprinting(inp: PilotInput) -> bool:
	return inp.lift > 0.5 and inp.throttle > 0.0 and not inp.has(PilotInput.AIM) and not inp.has(PilotInput.FIRE)


## How fast his feet carry him as his hands have it: a walk, a sprint,
## slower with his rifle up, bent double or crawling.
static func foot_speed(inp: PilotInput) -> float:
	match stance(inp):
		Soldier.Post.PRONE:
			return Soldier.SPEEDS[0] * PRONE_SPEED
		Soldier.Post.CROUCH:
			return Soldier.SPEEDS[0] * CROUCH_SPEED * (0.8 if inp.has(PilotInput.AIM) else 1.0)
	if sprinting(inp):
		return Soldier.SPEEDS[2]
	return Soldier.SPEEDS[0] * (AIM_SPEED if inp.has(PilotInput.AIM) else 1.0)


## Where one tick on foot takes him at `speed`. `can_step(from, to)` says
## whether the ground lets him: where it doesn't, he slides along whatever is
## in his way rather than stopping dead against it. `walls(from, step)` gives
## the step the walls leave him (`beside_walls`), if there are any to ask.
static func foot_step(pos: Vector3, inp: PilotInput, speed: float, dt: float, can_step: Callable, walls := Callable()) -> Vector3:
	var step := wish(inp) * speed * dt
	return step_along(pos, walls.call(pos, step) if walls.is_valid() else step, can_step)


## `pos` moved by `step` where the ground allows, sliding along what's in the way.
static func step_along(pos: Vector3, step: Vector3, can_step: Callable) -> Vector3:
	if step.length_squared() < 0.0000001:
		return pos
	if can_step.call(pos, pos + step):
		return pos + step
	for part: Vector3 in [Vector3(step.x, 0.0, 0.0), Vector3(0.0, 0.0, step.z)]:
		if part.length_squared() > 0.0000001 and can_step.call(pos, pos + part):
			return pos + part
	return pos


const ROOM := 0.46  # how near a wall the middle of him gets (m): his eyes are 0.1 further on, and window frames stand out from it
const CHEST := 1.35  # how high he meets it: what's lower he sees over, and the map says whether he climbs it


## `step` as the walls about him let him take it. The ground's squares, which
## the map says are open or not, are too coarse for a man seen from inside his
## own head: he'd put his face through a wall that stops short in the next one.
## So the wall itself stops him, and he slides along it. One he's already
## inside (he came down on it, it was put up round him) lets him out.
## A room's furniture stops him in the same way (`RoomStands`).
static func beside_walls(pos: Vector3, step: Vector3, world: World) -> Vector3:
	step = RoomStands.beside(pos, step, world)
	var at := pos + Vector3.UP * CHEST
	# (twice: along one wall into the corner of the next)
	for i in 2:
		var far := step.length()
		if far < 0.0001:
			return Vector3.ZERO
		var hit: Dictionary = world.combat.ray(at, at + step * ((ROOM * 2.0 + far) / far))
		if not hit.get("collider") is Structure:
			return step
		var out := Defs.flat(hit.normal).normalized()
		var into := -step.dot(out)
		var room := (at - (hit.position as Vector3)).dot(out) - ROOM
		if into <= 0.0 or room >= into:
			return step
		step += out * (into - maxf(room, 0.0))
	return Vector3.ZERO if world.combat.line_blocked(at, at + step.normalized() * ROOM) else step


## What his hands are doing this tick: nothing, if the player has him no
## longer or hasn't been heard from (he keeps looking where he was).
static func hands(s: Soldier) -> PilotInput:
	if s.ctl_in == null:
		s.ctl_in = PilotInput.new()
		s.ctl_in.aim_yaw = s.rotation.y
	if s.ctl_peer != 0 and s.life == Soldier.Life.ALIVE and s.ctl_starve <= STARVE:
		return s.ctl_in
	var still := PilotInput.new()
	still.aim_yaw = s.ctl_in.aim_yaw
	still.aim_pitch = s.ctl_in.aim_pitch
	return still


## (host) What his player's computer says his hands are doing. A press of the
## trigger that came and went between two of the host's ticks is kept for the
## next one (`tick`): two packets arriving together must not swallow a shot.
static func take_hands(s: Soldier, inp: PilotInput) -> void:
	s.ctl_taps |= inp.buttons & TAPS
	if not inp.has(PilotInput.FIRE):
		s.ctl_held = false  # (let go between two ticks: the next press is another)
	s.ctl_in = inp
	s.ctl_starve = 0.0


## (host) A tick on his feet in the player's hands: he looks where the sight
## is, goes where the keys push him, and the triggers work his weapon.
static func tick(s: Soldier, dt: float) -> void:
	var world := s.world
	s.ctl_starve += dt
	var inp := hands(s)
	if s.ctl_taps & ~inp.buttons != 0 and s.ctl_starve <= STARVE and s.ctl_peer != 0:
		inp = inp.copy()
		inp.buttons |= s.ctl_taps
	s.ctl_taps = 0
	# up a tower (Vantage): on the stairs or the ladder the climb has him;
	# up top he stays at his place, and looks, aims and fires from it
	var up := false
	if s.perch >= 0 and s.task == SoldierTask.MAN:
		up = _perched(s, dt)
		if not up:
			return
	s.fire_t -= dt
	if s.reload_t > 0.0:
		s.reload_t -= dt
		if s.reload_t <= 0.0:
			s._finish_reload()
	var full := HandGrenade.tick(s, inp, dt)  # (his hands: a grenade in them, or a blow being struck)
	full = ButtStroke.tick(s, inp, dt, not full) or full
	if not full:
		Sidearm.wanted(s, inp.has(PilotInput.SIDEARM) and s.life == Soldier.Life.ALIVE)
	s.ctl_pull_t = Sidearm.PULL_KEPT if inp.has(PilotInput.FIRE) and not s.ctl_held else s.ctl_pull_t - dt
	s.ctl_held = s.ctl_in != null and s.ctl_in.has(PilotInput.FIRE)
	s.rotation.y = inp.aim_yaw
	s.peek_up = false
	s.blind = false
	var wading: bool = world.water != null and world.water.depth_at(s.position) > 0.15
	s.posture = Soldier.Post.STAND if wading or s.hop_h > 0.0 else stance(inp)
	if s.posture == Soldier.Post.CROUCH and s.ctl_ran and s.ctl_slide_t <= 0.0 and s.life == Soldier.Life.ALIVE:
		s.ctl_slide_t = SLIDE_TIME
		s.ctl_slide_dir = s._last_dir
		world.stat("commander_slide")
	elif s.posture != Soldier.Post.CROUCH:
		s.ctl_slide_t = 0.0  # (up, or flat: the slide's over)
	if up and s.posture == Soldier.Post.PRONE:
		s.posture = Soldier.Post.CROUCH  # (no room to lie down behind a parapet)
	var moved := false if up else _walk(s, inp, dt)
	s.ctl_ran = moved and sprinting(inp) and s.hop_h <= 0.0
	# his rifle coming up to his eye and going down again, as his player sees it
	var up_time := Gunplay.aim_time(s.cur_weapon())
	s.ctl_ads = move_toward(s.ctl_ads, 1.0 if inp.has(PilotInput.AIM) and s.reload_t <= 0.0 and not full else 0.0, dt / up_time)
	s.ctl_bloom = maxf(0.0, s.ctl_bloom - dt * Gunplay.BLOOM_SETTLE)
	if s.ctl_ran:
		s.fire_t = maxf(s.fire_t, Gunplay.SPRINT_OUT)  # (the rifle's across him: round to fire first)
	s.act = _act(s, inp, moved)
	if not full:
		_use_weapon(s, inp, moved)


## What he's seen doing this tick, from how he moved.
static func _act(s: Soldier, inp: PilotInput, moved: bool) -> Soldier.Act:
	if s.ctl_slide_t > 0.0:
		return Soldier.Act.SLIDE
	if s.vaulting or s.hop_h > 0.0:
		return Soldier.Act.VAULT
	if moved and s.posture == Soldier.Post.PRONE:
		# flat on his belly he crawls (a man walking prone is stood back up)
		return Soldier.Act.CRAWL
	if s.ctl_frag != null and s.ctl_frag.step >= HandGrenade.Step.ARM:
		return Soldier.Act.THROW
	if s.ctl_strike != null and s.ctl_strike.busy():
		return Soldier.Act.MELEE
	if moved:
		return Soldier.Act.RUN if sprinting(inp) else Soldier.Act.WALK
	if s.ctl_frag != null and s.ctl_frag.busy():
		return Soldier.Act.COOK
	if s.reload_t > 0.0:
		return Soldier.Act.RELOAD
	return Soldier.Act.IDLE


## His weapon: reload, or the trigger.
static func _use_weapon(s: Soldier, inp: PilotInput, moved: bool) -> void:
	var world := s.world
	var w := s.cur_weapon()
	if w.is_empty():
		return
	if s.reload_t > 0.0 and s.load_step != ShellLoad.Step.NONE and s.mag > 0 and (inp.has(PilotInput.FIRE) or sprinting(inp)):
		s.load_stop = true  # (that shell and no more)
	if inp.has(PilotInput.MISSILE) and s.reload_t <= 0.0 and s.mag < int(w.mag):
		s._start_reload()
		if s.reload_t > 0.0 and s.load_step == ShellLoad.Step.NONE:
			s.reload_t = RifleReload.time(w, s.mag <= 0)  # (quicker with one still up the spout: no bolt to work)
	var pulled := s.ctl_pull_t > 0.0 if w.has("semi") else inp.has(PilotInput.FIRE)
	if pulled and s.fire_t <= 0.0 and s.reload_t <= 0.0:
		s.ctl_pull_t = 0.0
		var late := s.fire_t
		var c := Gunplay.cone(s.posture, s.ctl_ads, 1.0 if moved else 0.0, s.hop_h > 0.0, s.ctl_bloom, float(w.get("hip", 1.0)))
		var dir := Gunplay.scatter(aim_dir(inp), c, world.rng.randf(), world.rng.randf())
		var before := s.ctl_hits
		var headed := _charge(s, dir, w, moved) if w.has("pellets") else false
		if not w.has("pellets"):
			var seen := fire_sight(s, dir, w)
			s._shoot(seen[0], seen[1], moved, false, 1.0, seen[2])
			headed = float(seen[2]) > 1.0
		if s.ctl_hits > before and headed:
			s.ctl_heads += 1
			world.stat("commander_headshot")
		s.ctl_bloom = minf(1.0, s.ctl_bloom + Gunplay.BLOOM_ROUND)
		s.ctl_news = true
		# (his finger, not a rifleman's habit of bursts and pauses: the
		# weapon's own rate for as long as the trigger is held. What a round
		# was late by, for falling between two ticks, comes off the next)
		s.burst_left = 0
		s.fire_t = maxf(late, -World.SIMULATION_STEP) + Gunplay.interval(w)
		world.stat("commander_shot")


## (host) One shell of a shotgun along `dir`: each pellet goes its own way inside
## the pattern and does its share of the harm to whoever it finds. The first of
## them is the shot, as any other is; the rest go with it. True if any went to a head.
static func _charge(s: Soldier, dir: Vector3, w: Dictionary, moved: bool) -> bool:
	var world := s.world
	var n := int(w.pellets)
	var headed := false
	var rest := w.duplicate()
	rest["snd"] = "pellet"
	rest["supp"] = float(w.supp) * 0.15
	for i in n:
		# (spread evenly over the pattern, not heaped in its middle: the square root)
		var one := Gunplay.scatter(dir, float(w.spread), sqrt(world.rng.randf()), world.rng.randf())
		var seen := fire_sight(s, one, w)
		var share := (Gunplay.HEAD_PELLET if n > 1 else 2.0) if float(seen[2]) > 1.0 else 1.0
		headed = headed or share > 1.0 and seen[1] is Soldier
		if i == 0:
			s._shoot(seen[0], seen[1], moved, false, 1.0, share / n)
			continue
		var from := eye(s)
		world.combat.fire_bullet(s, from + one * 0.3 - Vector3(0, 0.05, 0), seen[0], seen[1], rest, 1.0, share / n)
	return headed


## (host) Something of his hurt the man `o` (who `was` alive, or down
## already): counted for the mark on his player's glass, once for each blow,
## and as a kill if it's what put him down.
static func struck(s: Soldier, o: Soldier, was: int) -> void:
	if o.team == s.team or was == Soldier.Life.DEAD or was == Soldier.Life.HIDDEN:
		return
	s.ctl_hits += 1
	s.ctl_news = true
	s.world.stat("commander_hit")
	if was == Soldier.Life.ALIVE and o.life != Soldier.Life.ALIVE:
		s.ctl_kills += 1
		s.world.stat("commander_kill")


## (host) His tick on a tower: up the stairs or ladder (false while he's
## climbing), or at his place up top (true). His keys don't walk him there.
static func _perched(s: Soldier, dt: float) -> bool:
	var st := s.mounted
	if st == null or st.gone:
		s.release_mount(true)
		return false
	if s.task_phase < 2:
		s.task_phase = 1
		s.task_t += dt
		var k := minf(s.task_t / Vantage.climb_time(st), 1.0)
		SoldierCrewPosts.climb_pose(s, st, k, s.perch)
		if k >= 1.0:
			s.task_phase = 2
			s.world.stat("vantage_up")
		return false
	s.position = Vantage.spot(st, s.perch)
	s.base_y = s.position.y - s.world.ground_y(s.position)
	return true


## Who of `near` the butt of a rifle swung from `pos`, looking along `yaw`,
## would strike: the nearest living enemy of `team` within arm's reach and in
## front of him.
static func melee_mark(pos: Vector3, yaw: float, team: int, near: Array) -> Soldier:
	var ahead := Defs.dir_of(yaw)
	var best: Soldier = null
	var best_d := MELEE_REACH
	for e: Soldier in near:
		if e == null or e.team == team or e.team < 0 or e.life != Soldier.Life.ALIVE:
			continue
		var off := Defs.flat(e.position - pos)
		var d := off.length()
		if d > best_d or (d > 0.3 and off.normalized().dot(ahead) < MELEE_CONE):
			continue
		best = e
		best_d = d
	return best


## One tick's walking. True if he went anywhere.
static func _walk(s: Soldier, inp: PilotInput, dt: float) -> bool:
	var world := s.world
	var dir := wish(inp)
	var before := s.position
	s.vaulting = false
	if s.ctl_slide_t > 0.0:
		# on his hip, carried the way he was running, slowing
		s.ctl_slide_t -= dt
		var k := clampf(s.ctl_slide_t / SLIDE_TIME, 0.0, 1.0)
		var speed := lerpf(Soldier.SPEEDS[0] * CROUCH_SPEED, Soldier.SPEEDS[2] * SLIDE_START, k)
		var can := func(a: Vector3, b: Vector3) -> bool:
			return world.nav.can_step(a, b) and (world.water == null or not world.water.too_deep(b))
		var along := beside_walls(s.position, s.ctl_slide_dir * speed * dt * world.terrain.speed_mul(s.position, false), world)
		s.position = step_along(s.position, along, can)
	elif dir.length_squared() > 0.0001:
		var kind: int = world.nav.kind_at(s.position)
		var mul: float = world.terrain.speed_mul(s.position, false)
		if kind == Nav.SLOW:
			mul *= 0.3
		elif kind == Nav.LOW and s.hop_h <= 0.0 and s._barrier_ahead(dir.normalized()):
			s.vaulting = true
			mul *= 0.7
		# a shut door in his way he opens as he comes to it
		if not world.door_cells.is_empty() and world.time > s._door_t:
			s._door_t = world.time + Soldier.DOOR_LOOK
			var door: Structure = world.door_in_way(s.position, dir.normalized())
			if door != null and not door.gone and door.door_shut:
				door.open_door(s, sprinting(inp))  # (at a run he bursts through it)
		var ok := func(a: Vector3, b: Vector3) -> bool:
			return world.nav.can_step(a, b) and (world.water == null or not world.water.too_deep(b))
		s.position = foot_step(s.position, inp, foot_speed(inp) * mul * s.kit_pace, dt, ok, beside_walls.bind(world))
		s._last_dir = dir.normalized()
	# a jump: up off his feet, over what's low in front of him, and down again
	if inp.has(PilotInput.JUMP) and s.hop_h <= 0.0 and s.posture == Soldier.Post.STAND and s.life == Soldier.Life.ALIVE:
		s.hop_v = HOP
		s.hop_h = 0.001
		world.stat("commander_jump")
	if s.hop_h > 0.0:
		s.hop_v -= GRAVITY * dt
		s.hop_h += s.hop_v * dt
		if s.hop_h <= 0.0:
			s.hop_h = 0.0
			s.hop_v = 0.0
	var floor_y := s.base_y + (0.5 if s.vaulting else 0.0) + s._ground()
	var settled := s.position
	if s.hop_h > 0.0:
		settled.y = floor_y + s.hop_h
	else:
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
	var man: Array = world.combat.man_on_line(from, dir, from.distance_to(end), s.team, SIGHT_ASSIST, 0.0, s)
	if not man.is_empty():
		what = man[1]
		end = what.center_point()
	return [end, what]


## Where a round he fires along `dir` goes, and who it finds: not straight down
## his sight line but along the curve a round really flies with the sights at
## their zero (Ballistics.arc) - a touch high short of the zero, dropping away
## past it - out as far as the cartridge carries. Held on a man at 500 m it
## goes under him; held over him, it comes down on him. Traced a chord at a
## time (ARC_STEP apart): the first wall, hull or ground along it, or the
## body of an enemy standing nearer than that (Gunplay.strike).
## [where, what (an Entity or null), what it does there (Gunplay.HEAD: his head)]
const ARC_STEP := 150.0
static func fire_sight(s: Soldier, dir: Vector3, w: Dictionary) -> Array:
	var world := s.world
	var cart := Ballistics.of(w)
	var from := eye(s)
	var pts := PackedVector3Array([from, from + dir * float(w.range)])
	if not cart.is_empty():
		pts = Ballistics.arc(cart, from, dir, float(cart[5]), ARC_STEP)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var along := (b - a).normalized()
		var r: Dictionary = world.combat.ray(a, b)
		var end: Vector3 = b if r.is_empty() else r.position
		var man := man_struck(world, s, a, along, a.distance_to(end))
		if not man.is_empty():
			return man
		if not r.is_empty():
			var what: Entity = world.combat.ent_of(r.get("collider"))
			if what != null and (what.gone or not what.is_hostile_to(s.team)):
				what = null
			# (a little into it, so the round from his muzzle meets it too)
			return [end + along * 0.2, what, 1.0]
	return [pts[pts.size() - 1], null, 1.0]


## The nearest enemy of `s` whose body a round from `from` along `dir` meets
## inside `far` metres, as `fire_sight` answers; [] for nobody.
static func man_struck(world: World, s: Soldier, from: Vector3, dir: Vector3, far: float) -> Array:
	var best := far
	var out := []
	for o: Soldier in world.soldiers_near(from + dir * (far * 0.5), far * 0.5 + 2.0):
		if o == s or o.gone or not o.is_hostile_to(s.team) or o.life == Soldier.Life.DEAD or o.life == Soldier.Life.HIDDEN:
			continue
		if is_instance_valid(o.riding):
			continue  # (a man aboard is behind his vehicle's plates: the hull is what's hit)
		var hit := Gunplay.strike(o, from, dir)
		if hit.is_empty() or float(hit[0]) >= best:
			continue
		best = hit[0]
		out = [from + dir * (best + 0.1), o, hit[1]]
	return out
