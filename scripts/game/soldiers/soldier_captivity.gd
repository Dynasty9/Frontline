class_name SoldierCaptivity
extends RefCounted
## Giving up and being taken: a beaten man throws down his rifle and puts his
## hands up, a captor walks over, takes him prisoner (Rules.take_prisoner) and
## marches him back; a captive just keeps his hands up and walks where he's
## told. The state lives on the Soldier (life, captor, task...).


static func surrender(s: Soldier) -> void:
	if s.life != Soldier.Life.ALIVE:
		return
	s._release_all()
	s.life = Soldier.Life.SURRENDER
	s.world.stat("surrender")
	s.act = Soldier.Act.HANDSUP
	s.posture = Soldier.Post.STAND
	s.stop_moving()
	s.world.fx_event([Fx.RIFLE_DROP, s.position + Vector3(0, 1.2, 0), Defs.dir_of(s.rotation.y + PI * 0.5)])
	s.say(s.line(Personality.SURRENDER, Barks.SURRENDER), true)
	if s.squad:
		s.squad.remove(s)
	s.wdef = {}
	s.mag = 0
	s.reserve = 0
	s.world.send_msg(s.team, "alert", "%s has surrendered at %s." % [s.sname, Defs.grid_ref(s.position)], s.position)
	s.world.send_msg(1 - s.team, "info", "An enemy soldier is surrendering at %s." % Defs.grid_ref(s.position), s.position)


static func captive_tick(s: Soldier, dt: float) -> void:
	s.act = Soldier.Act.HANDSUP
	s.posture = Soldier.Post.STAND
	if s.life == Soldier.Life.CAPTIVE and s.is_moving():
		s._move_tick(dt, 1.7)


static func start_captor(s: Soldier, p: Soldier) -> void:
	s._clear_task()
	s.task = SoldierTask.CAPTOR
	s.world.stat("captor")
	s.task_ent = p
	s.task_phase = 0
	s.go_to(p.position, "task", 1)


static func captor_tick(s: Soldier, dt: float) -> void:
	var p := s.task_ent as Soldier
	if p == null or p.gone or (p.life != Soldier.Life.SURRENDER and p.life != Soldier.Life.CAPTIVE) or p.captor != s:
		s._return_to_hold()
		return
	s.posture = Soldier.Post.STAND
	match s.task_phase:
		0:
			if Defs.flat(p.position - s.position).length() < 2.6:
				s.task_phase = 1
				s.world.rules.take_prisoner(p, s)
				s.say(s._pick(Barks.ESCORT), true)
				return
			if not s.is_moving():
				s.go_to(p.position, "task", 1)
			s._move_tick(dt, 4.0)
			s.act = Soldier.Act.RUN
		1:
			var d := Defs.flat(p.position - s.position)
			if d.length() > 2.3:
				var np := s.position + d.normalized() * minf(d.length() - 2.0, 1.9 * dt)
				if s.world.nav.can_step(s.position, np):
					s.position = np
				else:
					var next := s.position.lerp(p.position, 0.02)
					if s.world.nav.can_step(s.position, next):
						s.position = next
				s.act = Soldier.Act.WALK
			else:
				s.act = Soldier.Act.SHOOT if s.world.rng.randf() < 0.0 else Soldier.Act.IDLE
			s._face(d, dt, 8.0)
