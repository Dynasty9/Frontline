class_name SoldierShelter
extends RefCounted
## A man getting in under something and coming out again: garrisoning a
## building, boarding a vehicle, going down a tunnel or into a dugout, a
## wounded man laid in a field hospital's tent, and hidden out of the world
## while he's inside (hide_in / unhide). His state stays on the Soldier;
## these are static functions of him.


static func hide_in(s: Soldier, reason: String, t: float, where: Structure) -> void:
	s.life = Soldier.Life.HIDDEN
	s.hidden_reason = reason
	s.hidden_t = t
	s.hidden_in = where
	s.stop_moving()
	s.carried_by.clear()
	s.dragged_by = null
	if where:
		s.position = where.position


static func unhide(s: Soldier, p: Vector3) -> void:
	s.life = Soldier.Life.ALIVE
	s.hidden_reason = ""
	s.hidden_in = null
	s.position = s.world.nav.nearest_walkable(p)
	s.position.y = s.world.ground_y(s.position)
	s.act = Soldier.Act.IDLE
	s.at_cover = false
	s.next_cover_eval = 0.0
	s.hold_pos = s.position


static func hidden_tick(s: Soldier, dt: float) -> void:
	if s.hidden_reason == "vehicle":
		if s.riding != null and is_instance_valid(s.riding) and not s.riding.gone:
			s.position = s.riding.position
			return
		# the vehicle's gone: bail out wherever it was
		s.riding = null
		SoldierShelter.unhide(s, s.position)
		return
	if s.hidden_reason == "dugout":
		# below until the squad stands to, or the stairs come in
		var st := s.hidden_in
		if st == null or not is_instance_valid(st) or not TrenchNet.has_dugout(st) or s.squad == null or s.squad.drill != SquadDrill.DUGOUT:
			SoldierShelter.leave_dugout(s)
		return
	s.hidden_t -= dt
	if s.hidden_t > 0.0:
		return
	match s.hidden_reason:
		"tent":
			SoldierShelter.leave_tent(s)
		"tunnel_travel":
			if s.hidden_in and is_instance_valid(s.hidden_in):
				s.hidden_in.inside.erase(s)
			SoldierShelter.unhide(s, s.task_pos)
		"interrogation", "held":
			s.world.rules.prisoner_done(s)
		_:
			s.hidden_t = 9999.0


static func enter_tent(s: Soldier, tent: Structure) -> void:
	s.tent_dead = s.life == Soldier.Life.DEAD
	s.world.stat("into_tent")
	if s.squad:
		s.squad.remove(s)
	SoldierShelter.hide_in(s, "tent", 35.0 if s.tent_dead else 20.0, tent)


static func leave_tent(s: Soldier) -> void:
	var tent := s.hidden_in
	s.world.stat("out_of_tent")
	s.life = Soldier.Life.ALIVE
	s.revive(true)
	var p: Vector3 = tent.exit_pos() if tent and not tent.gone else s.position
	SoldierShelter.unhide(s, p)
	var f: Structure = s.world.rules.nearest_fob(s.team, s.position)
	s.task = SoldierTask.LIMP
	s.go_to(f.position + Vector3(s.world.rng.randf_range(-5, 5), 0, s.world.rng.randf_range(-5, 5)) if f else s.position, "task", 0)
	s.world.send_msg(s.team, "info", "%s is patched up and limping back to base." % s.sname)


static func cmd_garrison(s: Soldier, st: Structure) -> void:
	if not s.can_take_orders():
		return
	s.cmd_move(st.position, 1, st.front_dir())
	s.leash = 2.6


## Go and climb into a friendly vehicle.
static func order_board(s: Soldier, v: Vehicle) -> void:
	if not s.can_take_orders():
		return
	s._clear_task()
	s.task = SoldierTask.BOARD
	s.task_ent = v
	s.go_to(v.position, "task", 1)


static func board_tick(s: Soldier, dt: float) -> void:
	var v := s.task_ent as Vehicle
	if v == null or v.gone or v.seats_free() <= 0 or (v.is_heli() and v.position.y - s.world.ground_y(v.position) > 1.0):
		s.task = ""
		return
	var d := Defs.flat(v.position - s.position).length()
	var boat := v.is_boat()
	if d < 3.6 or (boat and (d < 8.0 or (d < 18.0 and not s.is_moving()))):
		s.task = ""
		v.board(s)
		return
	var moving := s._move_tick(dt, s._speed())
	if boat and not moving and Defs.flat(v.position - s.position).length() < 18.0:
		# waded out as far as he can: hauled over the side
		s.task = ""
		v.board(s)
		return
	if not moving or Defs.flat(s.goal - v.position).length() > 3.0:
		s.go_to(v.position, "task", 1)
	s._choose_act(true)


static func order_tunnel(s: Soldier, st: Structure) -> void:
	if not s.can_take_orders():
		return
	s._clear_task()
	s.task = SoldierTask.TUNNEL
	s.task_ent = st
	s.go_to(st.position, "task", 1)


static func tunnel_tick(s: Soldier, dt: float) -> void:
	var st := s.task_ent as Structure
	if st == null or st.gone or not st.built:
		s.task = ""
		return
	if s._move_tick(dt, s._speed()):
		s._choose_act(true)
		return
	if Defs.flat(st.position - s.position).length() > 2.5:
		s.go_to(st.position, "task", 1)
		return
	s.task = ""
	SoldierShelter.hide_in(s, "tunnel_wait", 9999.0, st)
	s.world.stat("tunnel_in")
	st.inside.append(s)
	st.net_dirty = true


## Down the dugout stairs while the shells come over (see SquadBrain.shelter).
static func order_dugout(s: Soldier, st: Structure) -> void:
	if not s.can_take_orders():
		return
	s._clear_task()
	s.task = SoldierTask.DUGOUT
	s.task_ent = st
	s.go_to(TrenchNet.dugout_door(st), "task", 2)


static func dugout_tick(s: Soldier, dt: float) -> void:
	var st := s.task_ent as Structure
	if st == null or not TrenchNet.has_dugout(st) or TrenchNet.dugout_room(st) <= 0 or s.squad == null or s.squad.drill != SquadDrill.DUGOUT:
		s.task = ""
		return
	var door := TrenchNet.dugout_door(st)
	if s._move_tick(dt, s._speed()):
		s._choose_act(true)
		return
	if Defs.flat(door - s.position).length() > 1.8:
		s.go_to(door, "task", 2)
		return
	s.task = ""
	SoldierShelter.hide_in(s, "dugout", 9999.0, st)
	s.position = door
	st.inside.append(s)
	st.net_dirty = true
	s.world.stat("dugout_in")


## Up the stairs and out into the trench. A section brought in on top of the
## dugout buries its entrance: the men dig themselves out, bruised and cut.
static func leave_dugout(s: Soldier) -> void:
	var st := s.hidden_in
	var door := s.position
	var along := Vector3.RIGHT
	var buried := false
	if st != null and is_instance_valid(st):
		st.inside.erase(s)
		st.net_dirty = true
		door = TrenchNet.dugout_door(st)
		along = Basis(Vector3.UP, st.yaw) * Vector3.RIGHT
		buried = st.gone or (st.built and st.trench_depth() < 0.85)
	SoldierShelter.unhide(s, door + along * s.world.rng.randf_range(-1.2, 1.2))
	if buried:
		s.world.stat("dugout_buried")
		s.take_damage(s.world.rng.randf_range(12.0, 35.0), null, Vector3.UP, "explosion")
