class_name SoldierEngineer
extends RefCounted
## A man set to work by his squad: digging, building and repairing (a trench,
## a bridge, sandbags, a damaged vehicle) or knocking something down. He finds
## a place to work from that no mate has taken, walks there and works until
## it's done. His task, ticked from Soldier.sim; the state lives on the
## Soldier (task, task_ent, task_pos...).


static func start_build(s: Soldier, st: Entity) -> void:
	s._clear_task()
	s.task = SoldierTask.BUILD
	s.task_ent = st
	s.task_phase = 0
	s.task_pos = work_spot(s, st)
	if s.task_pos != Vector3.INF:
		s.go_to(s.task_pos, "task", 1)


## Where to stand to work on it: a free spot along a trench, a bridge's own
## work spots, near cover points, or anywhere round its edge (INF: nowhere).
static func work_spot(s: Soldier, st: Entity) -> Vector3:
	var structure := st as Structure  # (null for a vehicle to mend)
	if structure and structure.skind == StructureKind.TRENCH:
		var orient := Basis(Vector3.UP, structure.yaw)
		var count := maxi(1, floori(structure.size.x / 1.5))
		var best := Vector3.INF
		var best_dist := INF
		var workers := s.world.soldiers  # reservations include crews still walking to the site
		for i: int in count:
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = structure.position + orient * Vector3((i + 0.5) * structure.size.x / count - structure.size.x * 0.5, 0, side * (0.55 if structure.trench_depth() >= 0.6 else 1.1))
				if not s.world.nav.walkable(p):
					continue
				var occupied := false
				for other in workers:
					if other != s and other.task == SoldierTask.BUILD and other.task_ent == st and Defs.flat(other.task_pos - p).length() < 0.9:
						occupied = true
						break
				var distance := Defs.flat(s.position - p).length_squared()
				if not occupied and distance < best_dist:
					best = p
					best_dist = distance
		return best
	if structure and structure.skind == StructureKind.BRIDGE:
		return structure.bridge_work_spot(s.position, s.world.rng)
	if structure and not structure.cover_pts.is_empty():
		var arr := []
		for p in structure.cover_pts:
			arr.append([Defs.flat(p - s.position).length(), p])
		arr.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
		var n := mini(5, arr.size())
		return arr[s.world.rng.randi() % n][1]
	var r := structure.radius + 0.8 if structure else 2.6
	var d := Defs.flat(s.position - st.position)
	if d.length() < 0.1:
		d = Vector3.FORWARD
	return s.world.nav.nearest_walkable(st.position + d.normalized().rotated(Vector3.UP, s.world.rng.randf_range(-0.8, 0.8)) * r)


static func build_tick(s: Soldier, dt: float) -> void:
	var st := s.task_ent
	if _work_finished(st):
		s.task = ""
		if s.squad:
			s.squad.on_build_done(st)
		return
	var trench := _trench_of(st)
	if trench and trench.trench_depth() >= 0.6 and s.task_pos != Vector3.INF:
		var local := Basis(Vector3.UP, trench.yaw).inverse() * (s.task_pos - trench.position)
		if absf(local.z) > 0.8:
			s.task_pos = work_spot(s, st)
	if s.task_pos == Vector3.INF:
		s.task_t -= dt
		if s.task_t <= 0.0:
			s.task_t = 1.0
			s.task_pos = work_spot(s, st)
		s.act = Soldier.Act.IDLE
		return
	if s.suppression > 55.0:
		s.posture = Soldier.Post.CROUCH
		s.act = Soldier.Act.IDLE
		s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
		return
	if s.is_moving():
		s._move_tick(dt, s._speed())
		s._choose_act(true)
		return
	if Defs.flat(s.position - s.task_pos).length() > (0.55 if trench else 1.6):
		s.go_to(s.task_pos, "task", 1)
		return
	if s._target_valid(s.target) and Defs.flat(s.target.position - s.position).length() < 18.0:
		s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
		s._choose_act(false)
		return
	_do_work(s, st, dt)


## The job's over: the work gone, or nothing left to do on it (built,
## or mended).
static func _work_finished(st: Entity) -> bool:
	var done := not is_instance_valid(st) or st.gone
	if not done:
		if st is Structure:
			done = not (st as Structure).needs_work()
		elif st is Vehicle:
			done = not (st as Vehicle).needs_repair()
	return done


## At the work: face it (along a trench, square to it) and dig, build or
## mend, with the sound of it now and then.
static func _do_work(s: Soldier, st: Entity, dt: float) -> void:
	s._settle_y(dt)
	var work_face := Defs.flat(st.position - s.position)
	var trench := _trench_of(st)
	if trench:
		var axis := Basis(Vector3.UP, trench.yaw) * Vector3.RIGHT
		work_face -= axis * work_face.dot(axis)
	s._face(work_face, dt, 8.0)
	s.act = Soldier.Act.BUILD
	s.posture = Soldier.Post.STAND if trench else Soldier.Post.CROUCH
	var rate := float(s.udef.get("build", 1.0))
	if st is Structure:
		(st as Structure).add_work(rate * dt)
	elif st is Vehicle:
		(st as Vehicle).repair(rate * dt)
	s.build_snd_t -= dt
	if s.build_snd_t <= 0.0:
		s.build_snd_t = s.world.rng.randf_range(0.5, 0.9)
		s.world.fx_event([Fx.SOUND, "build", s.position])


## The work as a trench being dug, or null (a bridge, sandbags, a vehicle).
## Typed, so its fields are read directly rather than looked up by name.
static func _trench_of(st: Entity) -> Structure:
	var structure := st as Structure
	return structure if structure and structure.skind == StructureKind.TRENCH else null


## Out onto a bridge to lay charges under its middle spans (Squad.order_demolish).
static func start_demolish(s: Soldier, st: Structure) -> void:
	s._clear_task()
	s.task = SoldierTask.DEMOLISH
	s.task_ent = st
	s.task_phase = 0
	s.task_pos = s.world.nav.nearest_walkable(st.charge_spot(s.position, s.world.rng))
	s.go_to(s.task_pos, "task", 1)


static func demolish_tick(s: Soldier, dt: float) -> void:
	var st := s.task_ent as Structure
	if st == null or not is_instance_valid(st) or not st.can_demolish() or st.fuse_t >= 0.0 or (st.armed and st.charge_team == s.team):
		s.task = ""
		if s.squad:
			s.squad.on_charges_set(st)
		return
	if s.suppression > 55.0:
		s.posture = Soldier.Post.CROUCH
		s.act = Soldier.Act.IDLE
		s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
		return
	if s.is_moving():
		s._move_tick(dt, s._speed())
		s._choose_act(true)
		return
	if Defs.flat(s.position - s.task_pos).length() > 1.6:
		s.go_to(s.task_pos, "task", 1)
		return
	if s._target_valid(s.target) and Defs.flat(s.target.position - s.position).length() < 18.0:
		s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
		s._choose_act(false)
		return
	s._settle_y(dt)
	# (kneeling at the rail, lowering the charges onto the pier below)
	s._face(Basis(Vector3.UP, st.yaw) * Vector3.RIGHT * signf((Basis(Vector3.UP, st.yaw).inverse() * (s.position - st.position)).x + 0.001), dt, 8.0)
	s.act = Soldier.Act.BUILD
	s.posture = Soldier.Post.CROUCH
	if not st.add_charge(float(s.udef.get("build", 1.0)) * dt, s.team, s.squad != null and s.squad.demolish_hold):
		s.task = ""
		if s.squad:
			s.squad.on_charges_set(st)
		return
	s.build_snd_t -= dt
	if s.build_snd_t <= 0.0:
		s.build_snd_t = s.world.rng.randf_range(0.6, 1.0)
		s.world.fx_event([Fx.SOUND, "build", s.position])
