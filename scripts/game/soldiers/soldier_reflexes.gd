class_name SoldierReflexes
extends RefCounted
## What a man does without thinking: a grenade lands by him and he throws
## himself clear (or picks it up to throw back), a drone dives on him and he
## dives away, a fire gets too close and he backs out of the heat. They come
## before anything he's been told (SoldierBrain.think), whatever his standing
## orders.


static func react_grenade(s: Soldier, dive_only: bool) -> bool:
	for g: Projectile in s.world.grenades.about(s.position):
		if g.held_by != null or g.gone:
			continue
		var d := Defs.flat(g.position - s.position).length()
		if d > 7.5:
			continue
		if s.seen_grenades.has(g.eid):
			continue
		if g.flying and g.fuse > 2.2 and d > 4.0:
			continue
		if s.seen_grenades.size() > 24:
			s.seen_grenades.clear()  # old rounds are long gone
		s.seen_grenades[g.eid] = true
		s.say(s.line(Personality.GRENADE, Barks.GRENADE), true)
		if not dive_only and d < 3.8 and g.fuse > 1.8 and g.thrown_back < 1 and s.suppression < 75.0 and s.world.rng.randf() < 0.25 and not s.wdef.is_empty():
			s.task = SoldierTask.GRENADE_PICKUP
			s.world.stat("grenade_pickup")
			s.task_ent = g
			s.stop_moving()
			return true
		dive_from(s, g.position)
		return true
	return false


static func dive_from(s: Soldier, p: Vector3) -> void:
	var d := Defs.flat(s.position - p)
	s.dive_dir = d.normalized() if d.length() > 0.1 else Defs.dir_of(s.world.rng.randf() * TAU)
	s._face_now(s.dive_dir)
	s.dive_t = Soldier.DIVE_SECONDS
	s.act = Soldier.Act.DIVE
	s.world.stat("dive")
	s.stop_moving()
	s.at_cover = false
	s.peek_up = false


## Too close to a fire: he gets back out of the heat, shouting about it, and
## finds somewhere else to fight from.
static func flee_fire(s: Soldier, from: Vector3) -> void:
	if s.life != Soldier.Life.ALIVE or s.mounted != null or s.riding != null or s.task in Soldier._TASKS_CANT_FLEE or s.act == Soldier.Act.DIVE:
		return
	if s.world.time < s.fire_flee_t:
		return
	s.fire_flee_t = s.world.time + 2.5
	var away := Defs.flat(s.position - from)
	away = away.normalized() if away.length() > 0.1 else Defs.dir_of(s.world.rng.randf() * TAU)
	var dest := s.world.nav.nearest_walkable(s.position + away * 7.0)
	s.at_cover = false
	s.peek_up = false
	s._clear_cover()
	s.next_cover_eval = s.world.time + 2.0
	s.go_to(dest, "slot", 2)
	s.world.stat("fire_flee")
	if s.world.rng.randf() < 0.4:
		s.say(s._pick(Barks.FIRE), true)


static func react_drones(s: Soldier) -> void:
	for d: Variant in s.world.drones:
		if d.team == s.team or d.dead:
			continue
		var dist := s.position.distance_to(d.position)
		if dist > 45.0:
			continue
		if not s.heard_drones.has(d.eid):
			if s.heard_drones.size() > 16:
				s.heard_drones.clear()
			s.heard_drones[d.eid] = true
			s.say(s._pick(Barks.DRONE), true)
		if d.diving and dist < 9.0 and Defs.flat(d.target_pos - s.position).length() < 5.5 and s.world.rng.randf() < 0.8:
			dive_from(s, d.position)
			return


static func grenade_pickup_tick(s: Soldier, dt: float) -> void:
	var g := s.task_ent as Projectile
	if g == null or g.gone or (g.held_by != null and g.held_by != s):
		s.task = ""
		return
	if g.fuse < 0.7:
		s.task = ""
		dive_from(s, g.position)
		return
	var to := Defs.flat(g.position - s.position)
	s.act = Soldier.Act.RUN
	s.posture = Soldier.Post.STAND
	if to.length() < 0.9:
		g.pick_up(s)
		s.task = ""
		s._begin_action("pickup", 0.2, {"g": g})
		return
	var np := s.position + to.normalized() * minf(to.length(), 5.0 * dt)
	if s.world.nav.can_step(s.position, np):
		s.position = np
	s._face(to, dt, 14.0)
