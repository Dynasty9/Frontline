class_name SoldierCasualtyCare
extends RefCounted
## Looking after the wounded, as the squad (or a medical tent) sets a man to
## it: a rescuer runs to a man who's down, drags him back out of the line of
## fire and patches him up; a medic tends a walking wounded; two bearers carry
## a casualty on a stretcher to the medical tent (one drags him alone if the
## other falls); a mate covers a rescuer as he drags a man back. Each is his task, ticked from Soldier.sim; the state lives on
## the Soldier (task, task_ent, task_phase, dragged_by, carried_by...).


static func start_rescue(s: Soldier, w: Soldier) -> void:
	s._clear_task()
	s.task = SoldierTask.RESCUE
	s.task_ent = w
	s.task_phase = 0
	w.rescue_claimed = s
	s.posture = Soldier.Post.STAND
	s.go_to(w.position, "task", 2)
	s.world.stat("rescue")


static func rescue_tick(s: Soldier, dt: float) -> void:
	var w := s.task_ent as Soldier
	if w == null or w.gone or w.life != Soldier.Life.DOWNED or (w.dragged_by != null and w.dragged_by != s) or not w.carried_by.is_empty():
		end_rescue(s)
		return
	match s.task_phase:
		0:
			s.posture = Soldier.Post.STAND
			if Defs.flat(w.position - s.position).length() < 1.2:
				s.task_phase = 1
				w.dragged_by = s
				s.task_pos = safe_spot(s, w)
				s.world.stat("drag")
				s.go_to(s.task_pos, "task", 0)
				if s.path.is_empty():
					s.task_phase = 2
					s.task_t = heal_time(s)
				s.say(s.line(Personality.RESCUE, Barks.RESCUE), true)
				return
			if not s.is_moving() or w.position.distance_to(s.goal) > 1.5:
				s.go_to(w.position, "task", 2)
			s._move_tick(dt, 4.8)
			s.act = Soldier.Act.RUN
		1:
			s.backwards = true
			s.posture = Soldier.Post.STAND
			var moved := s._move_tick(dt, 1.15)
			var f := -s._last_dir
			s._face(f, dt, 12.0)
			w.position = s.position + Defs.dir_of(s.rotation.y) * 1.05
			w.position.y = s.world.ground_y(w.position)
			w.rotation.y = s.rotation.y
			s.act = Soldier.Act.DRAG
			if not moved:
				s.task_phase = 2
				s.task_t = heal_time(s)
				s.backwards = false
		2:
			s.act = Soldier.Act.HEAL
			s.posture = Soldier.Post.CROUCH
			w.dragged_by = null
			s._face(Defs.flat(w.position - s.position), dt, 8.0)
			s.task_t -= dt
			if s.task_t <= 0.0:
				w.revive()
				s.world.stat("patched_up")
				end_rescue(s)


## How long his first aid takes: a medic is quicker, and the medicine upgrade quicker still.
static func heal_time(s: Soldier) -> float:
	var t := 8.0 / float(s.udef.get("heal", 1.0))
	if s.world.rules.has_upgrade(s.team, "medicine"):
		t *= 0.67
	return t


static func end_rescue(s: Soldier) -> void:
	var w := s.task_ent as Soldier
	if w:
		if w.dragged_by == s:
			w.dragged_by = null
		if w.rescue_claimed == s:
			w.rescue_claimed = null
	s.task = ""
	s.task_ent = null
	s.backwards = false
	s.at_cover = false
	s.next_cover_eval = 0.0


## Where to drag a man to: back from the enemy, towards the squad if it's that way, behind cover there.
static func safe_spot(s: Soldier, w: Soldier) -> Vector3:
	var threats := s._threats()
	var away := -s._threat_dir(threats)
	var anchor := w.position + away * 11.0
	if s.squad and s.squad.members.size() > 0:
		var c := s.squad.order_pos
		if Defs.flat(c - w.position).length() < 22.0 and Defs.flat(c - w.position).dot(away) > 0.0:
			anchor = c
	anchor = s.world.nav.nearest_walkable(anchor)
	var res: Dictionary = s.world.combat.find_cover(s, anchor, 8.0, threats, true)
	if not res.is_empty():
		return res.pos
	return anchor


static func start_heal(s: Soldier, w: Soldier) -> void:
	s._clear_task()
	s.task = SoldierTask.HEAL
	s.task_ent = w
	s.task_phase = 0
	s.go_to(w.position, "task", 0)


static func heal_tick(s: Soldier, dt: float) -> void:
	var w := s.task_ent as Soldier
	if w == null or w.gone or w.life != Soldier.Life.ALIVE or w.hp >= w.max_hp:
		s.task = ""
		return
	if s.task_phase == 0:
		if Defs.flat(w.position - s.position).length() < 1.4:
			s.task_phase = 1
			s.task_t = heal_time(s) * 0.6
			s.stop_moving()
		else:
			if not s.is_moving():
				s.go_to(w.position, "task", 0)
			s._move_tick(dt, s._speed())
			s._choose_act(true)
		return
	s.act = Soldier.Act.HEAL
	s.posture = Soldier.Post.CROUCH
	s._face(Defs.flat(w.position - s.position), dt, 8.0)
	s.task_t -= dt
	if s.task_t <= 0.0:
		w.hp = w.max_hp
		s.task = ""


static func start_stretcher(s: Soldier, cas: Soldier, partner: Soldier, tent: Structure, front: bool) -> void:
	s._clear_task()
	s.task = SoldierTask.STRETCHER
	s.task_ent = cas
	s.task_ent2 = partner
	s.task_phase = 0
	s.home = tent
	s.is_front = front
	s.world.stat("stretcher_job")
	var off := Vector3(1.1 if front else -1.1, 0, 0)
	s.go_to(cas.position + off, "task", 1)


static func stretcher_valid(cas: Soldier) -> bool:
	if cas == null or cas.gone or cas.life == Soldier.Life.HIDDEN:
		return false
	if cas.life != Soldier.Life.DOWNED and cas.life != Soldier.Life.DEAD:
		return false
	if cas.dragged_by != null:
		return false
	return true


static func stretcher_tick(s: Soldier, dt: float) -> void:
	var cas := s.task_ent as Soldier
	var partner := s.task_ent2 as Soldier
	var partner_ok := partner != null and not partner.gone and partner.life == Soldier.Life.ALIVE and partner.task == SoldierTask.STRETCHER and partner.task_ent == cas
	if s.home == null or s.home.gone or not stretcher_valid(cas):
		end_stretcher(s, false)
		return
	s.posture = Soldier.Post.STAND
	match s.task_phase:
		0:
			_stretcher_reach(s, cas, dt)
		1:
			_stretcher_lift(s, cas, partner, partner_ok, dt)
		2:
			_stretcher_carry(s, cas, partner, partner_ok, dt)
		3:
			_stretcher_follow(s, cas, partner, partner_ok, dt)


## Phase 0: off to the casualty; at him, start lifting.
static func _stretcher_reach(s: Soldier, cas: Soldier, dt: float) -> void:
	if s.is_moving():
		s._move_tick(dt, 4.4)
		s.act = Soldier.Act.RUN
		return
	if Defs.flat(cas.position - s.position).length() > 1.8:
		s.go_to(cas.position, "task", 1)
		return
	s.task_phase = 1
	s.task_t = 1.4


## Phase 1: lifting him, waiting a while for the partner to come; then the
## front bearer (or one alone) picks him up and sets off for the tent.
static func _stretcher_lift(s: Soldier, cas: Soldier, partner: Soldier, partner_ok: bool, dt: float) -> void:
	s.act = Soldier.Act.PICKUP
	s.task_t -= dt
	if partner_ok and partner.task_phase == 0 and s.task_t > -8.0:
		return
	if s.task_t > 0.0:
		return
	if s.is_front or not partner_ok:
		s.task_phase = 2
		cas.carried_by = [s]
		if partner_ok:
			cas.carried_by.append(partner)
			partner.task_phase = 3
		s.go_to(s.home.exit_pos(), "task", 0)
		s.say("Lift on three!" if partner_ok else "I've got him!", true)


## Phase 2: the front bearer carries him with the partner, or drags him
## alone, and hands him in at the tent when there.
static func _stretcher_carry(s: Soldier, cas: Soldier, partner: Soldier, partner_ok: bool, dt: float) -> void:
	var solo := not partner_ok
	var moved := s._move_tick(dt, 0.95 if solo else 1.9)
	if solo:
		s.backwards = true
		s.act = Soldier.Act.DRAG
		s._face(-s._last_dir, dt, 10.0)
		cas.position = s.position + Defs.dir_of(s.rotation.y) * 1.5 + Vector3(0, -0.55, 0)
		cas.rotation.y = s.rotation.y
		if cas.carried_by.size() > 1:
			cas.carried_by = [s]
			s.say("Bearer down! I'll drag him!", true)
	else:
		s.backwards = false
		s.act = Soldier.Act.CARRY
		cas.position = s.position - s._last_dir * 1.15
		cas.position.y = s.world.ground_y(cas.position)
		cas.rotation.y = Defs.yaw_of(-s._last_dir)
	if not moved:
		var c := cas
		end_stretcher(s, true)
		if partner_ok:
			end_stretcher(partner, true)
		c.enter_tent(s.home)


## Phase 3: the rear bearer keeps his end up behind the front one, and
## takes over as a drag if the front one is lost.
static func _stretcher_follow(s: Soldier, cas: Soldier, partner: Soldier, partner_ok: bool, dt: float) -> void:
	if not partner_ok or partner.task_phase != 2:
		s.task_phase = 2
		cas.carried_by = [s]
		s.go_to(s.home.exit_pos(), "task", 0)
		return
	var md := Defs.dir_of(partner.rotation.y)
	var want := partner.position - md * 2.3
	var next := s.position.lerp(want, 1.0 - exp(-dt * 10.0))
	if s.world.nav.can_step(s.position, next):
		s.position = next
	s.position.y = s.world.ground_y(s.position)
	s.rotation.y = partner.rotation.y
	s.act = Soldier.Act.CARRY


static func end_stretcher(s: Soldier, delivered: bool) -> void:
	var cas := s.task_ent as Soldier
	if cas and not cas.gone:
		cas.carried_by.erase(s)
		if cas.carried_by.is_empty() and not delivered:
			cas.stretcher_claimed = false
			cas.position.y = s.world.ground_y(cas.position)
	s.task = ""
	s.task_ent = null
	s.task_ent2 = null
	s.backwards = false
	if s.home and not s.home.gone:
		s.go_to(s.home.exit_pos() + Vector3(s.world.rng.randf_range(-2, 2), 0, s.world.rng.randf_range(-2, 2)), "slot", 0)


static func start_escort(s: Soldier, w: Soldier, rescuer: Soldier) -> void:
	s._clear_task()
	s.task = SoldierTask.ESCORT
	s.world.stat("escort")
	s.task_ent = w
	s.task_ent2 = rescuer


static func escort_tick(s: Soldier, dt: float) -> void:
	var r := s.task_ent2 as Soldier
	var w := s.task_ent as Soldier
	if r == null or r.gone or r.life != Soldier.Life.ALIVE or r.task != SoldierTask.RESCUE or r.task_phase == 2 or w == null or w.gone:
		s.task = ""
		s.backwards = false
		s.at_cover = false
		s.next_cover_eval = 0.0
		return
	var thr := s._threat_dir(s._threats())
	var side := thr.cross(Vector3.UP).normalized()
	if side.dot(Defs.flat(s.position - r.position)) < 0.0:
		side = -side
	var want := r.position + side * 1.6 + thr * 0.9
	var to := Defs.flat(want - s.position)
	var spd := 4.4 if to.length() > 3.0 else 1.3
	var np := s.position + to.normalized() * minf(to.length(), spd * dt)
	if to.length() > 0.2 and s.world.nav.can_step(s.position, np):
		s.position = np
	s.backwards = to.length() > 0.2 and to.normalized().dot(thr) < 0.0
	s._face(thr, dt, 8.0)
	s._weapon_tick(dt, false, Soldier.FireMode.ESCORT)
	if s.world.time - s.last_shot_t < 0.35:
		s.act = Soldier.Act.SHOOT
	else:
		s.act = Soldier.Act.WALK if to.length() > 0.2 else Soldier.Act.IDLE
