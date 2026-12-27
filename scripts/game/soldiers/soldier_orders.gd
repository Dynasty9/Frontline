class_name SoldierOrders
extends RefCounted
## A man given an order: to move, halt, attack, fall back, throw a grenade or
## stop, by his squad or by the player for him alone; his standing orders; and
## what he was doing let go of. Soldier keeps these as one-line calls. Keeping
## station in the squad (follow_to) runs every tick and stays on Soldier.


static func move(s: Soldier, slot: Vector3, mode: int, face: Vector3) -> void:
	if not s.can_take_orders():
		return
	if s.task == SoldierTask.BREACH and s.task_phase >= 1:
		# stacked on the door with the pin out: the grenade goes in first, then
		# he comes on to wherever the squad is going (see SoldierBrain)
		s.hold_pos = slot
		s.hold_face = face if face.length() > 0.1 else s.hold_face
		s.leash = 9.0
		s.bt_reordered = true
		return
	clear_task(s)
	s.hold_pos = slot
	s.hold_face = face if face.length() > 0.1 else s.hold_face
	s.leash = 9.0
	s.at_cover = false
	s.cover_type = Soldier.Cov.NONE
	s._clear_cover()
	s.peek_up = false
	s.forced_target = null
	s.go_to(slot, "slot", mode)


## Contact: down where he is - the best cover a few metres round him - facing
## the enemy, and return fire; the squad moves on when it has the upper hand.
static func halt(s: Soldier, face: Vector3) -> void:
	if not s.can_take_orders() or s.task != "":
		return
	s.stop_moving()
	s.hold_pos = s.world.nav.nearest_walkable(s.position)
	s.hold_face = face if face.length() > 0.1 else s.hold_face
	s.leash = 8.0
	s.at_cover = false
	s.cover_type = Soldier.Cov.NONE
	s._clear_cover()
	s.peek_up = false
	s.next_cover_eval = 0.0


static func attack(s: Soldier, t: Entity, slot: Vector3) -> void:
	if not s.can_take_orders():
		return
	clear_task(s)
	s.forced_target = t
	s.hold_pos = slot
	s.hold_face = Defs.flat(t.position - slot).normalized()
	s.leash = 10.0
	s.at_cover = false
	s.go_to(slot, "slot", 0)


static func retreat(s: Soldier, p: Vector3) -> void:
	if s.life != Soldier.Life.ALIVE or s.task in Soldier._TASKS_NO_ORDERS:
		return
	clear_task(s)
	s.task = SoldierTask.RETREAT
	s.forced_target = null
	s.hold_pos = p
	s.at_cover = false
	s.go_to(p, "task", 2)


static func throw_at(s: Soldier, p: Vector3, kind: String) -> void:
	if not s.can_take_orders():
		return
	clear_task(s)
	s.task = SoldierTask.THROW
	s.task_pos = p
	s.throw_kind = kind
	if Defs.flat(p - s.position).length() > 24.0:
		s.go_to(s.position + Defs.flat(p - s.position).normalized() * (Defs.flat(p - s.position).length() - 22.0), "task", 1)


## A standing order to him alone (o "stance"/"roe") or to his squad: it sticks
## until changed, through every other order. Nothing else changes: he doesn't
## leave his squad's formation for it.
static func set_standing(s: Soldier, kind: String, value: int) -> void:
	if kind == "stance":
		s.stance = clampi(value, 0, Soldier.Stance.size() - 1)
		s.next_cover_eval = 0.0
	else:
		s.roe = clampi(value, 0, Soldier.Roe.size() - 1)
	s.world.push_props(s, {kind: s.stance if kind == "stance" else s.roe})


## A direct order from the player to this one soldier. He leaves the squad's
## formation (still shares what it knows) until the squad is given an order.
static func unit_order(s: Soldier, d: Dictionary) -> void:
	if not s.can_take_orders():
		return
	var o := String(d.get("o", "move"))
	match o:
		"move":
			var p: Vector3 = d.pos
			var face: Vector3 = d.get("face", Vector3.ZERO)
			if face.length() < 0.1:
				face = Defs.flat(p - s.position).normalized()
			var q := s.world.terrain.best_cover_near(p, 2.0, p + face * 40.0, [])
			move(s, s.world.nav.nearest_walkable(q), int(d.get("mode", 0)), face)
			s.leash = 5.0
		"attack":
			var t: Variant = s.world.entities.get(int(d.get("target", 0)))
			if not (t is Entity) or not t.is_hostile_to(s.team):
				return
			var w := s.cur_weapon()
			var rng := float(w.get("range", 40.0)) * 0.8 if not w.is_empty() else 25.0
			var dd: Vector3 = Defs.flat(t.position - s.position)
			var slot: Vector3 = s.position if dd.length() <= rng else t.position - dd.normalized() * rng
			attack(s, t, s.world.nav.nearest_walkable(slot))
		"throw":
			var kind := String(d.get("kind", "frag"))
			if kind == "smoke" and s.smokes <= 0 or kind == "frag" and s.frags <= 0:
				s.say("I'm out!", true)
				return
			throw_at(s, d.pos, kind)
		"stop":
			stop(s)
		"retreat":
			var f: Structure = s.world.rules.nearest_fob(s.team, s.position)
			if f:
				retreat(s, s.world.nav.nearest_walkable(f.position + Vector3(s.world.rng.randf_range(-4, 4), 0, s.world.rng.randf_range(-4, 4))))
		"man":
			var st: Variant = s.world.entities.get(int(d.get("target", 0)))
			if st is Structure and st.team == s.team and st.built and st.is_mount() and (st.gunner == null or st.gunner.gone or st.gunner.mounted != st):
				s.start_man(st)
				st.gunner = s
			elif Vantage.is_vantage(st) and Vantage.free_spot(st, s.team) >= 0 and s.mounted != st:
				s.start_man(st)
	s.detached = true
	s.say(s._pick(Barks.ORDER_ACK), true)


static func stop(s: Soldier) -> void:
	if not s.can_take_orders():
		return
	clear_task(s)
	s.forced_target = null
	s.stop_moving()
	s.hold_pos = s.position
	s.at_cover = false
	s.next_cover_eval = 0.0


static func clear_task(s: Soldier) -> void:
	s._cancel_prone_backstep()
	match s.task:
		SoldierTask.RESCUE:
			if s.task_ent is Soldier:
				if s.task_ent.dragged_by == s:
					s.task_ent.dragged_by = null
				if s.task_ent.rescue_claimed == s:
					s.task_ent.rescue_claimed = null
		SoldierTask.MAN:
			if s.mounted:
				s.release_mount()
				return
		SoldierTask.PILOT:
			pass
		SoldierTask.BUILD:
			pass
		SoldierTask.BREACH:
			if s.squad and s.squad.breach_by == s:
				s.squad.breach_by = null
		SoldierTask.AID:
			if s.task_ent is Soldier and s.task_ent.aid_by == s and s.task_phase < 2:
				s.task_ent.aid_by = null
	s.task = ""
	s.task_ent = null
	s.task_ent2 = null
	s.backwards = false


static func throw_tick(s: Soldier, dt: float) -> void:
	if Defs.flat(s.task_pos - s.position).length() <= 25.0:
		var kind := s.throw_kind
		if kind == "smoke" and s.smokes <= 0 or kind == "frag" and s.frags <= 0:
			s.task = ""
			return
		if kind == "smoke":
			s.smokes -= 1
			s.world.stat("smoke")
		else:
			s.frags -= 1
		s.task = ""
		s._begin_action("throw", 0.6, {"pos": s.task_pos, "kind": kind})
		s.say("Smoke out!" if kind == "smoke" else "Frag out!", true)
		return
	if not s._move_tick(dt, s._speed()):
		s.task = ""
	s._choose_act(true)


static func retreat_tick(s: Soldier, dt: float) -> void:
	s.posture = Soldier.Post.STAND
	if s._move_tick(dt, Soldier.SPEEDS[2]):
		s.act = Soldier.Act.RUN
		return
	s.task = ""
	s.act = Soldier.Act.IDLE
	s.hold_pos = s.position
	s.at_cover = false
	s.next_cover_eval = 0.0
