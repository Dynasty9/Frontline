class_name SoldierCrewPosts
extends RefCounted
## A man at a post: on the gun of an emplacement (an MG nest, an AT post, a
## mortar pit), or up a tower or a mast where he climbs to look out. Taking it
## and leaving it, climbing up and down, and what he does there each tick.
## His state stays on the Soldier; these are static functions of him.


static func start_man(s: Soldier, st: Structure) -> void:
	s._clear_task()
	s.task = SoldierTask.MAN
	s.world.stat("manned")
	s.task_ent = st
	s.mounted = st
	s.task_phase = 0
	if Vantage.is_vantage(st):
		# up a tower: a place of his own up there, then to the foot of the way up
		s.task_t = 0.0
		s.perch = Vantage.free_spot(st, s.team)
		if s.perch < 0:
			SoldierCrewPosts.release_mount(s)
			return
		Vantage.claim(st, s, s.perch)
		s.go_to(Vantage.foot(st), "task", 1)
		return
	s.go_to(st.ladder_pos(0.0) if st.skind == StructureKind.WATCHTOWER else Vector3(st.mount_pos().x, 0, st.mount_pos().z), "task", 1)


static func release_mount(s: Soldier, fall := false) -> void:
	s.pit_aim = Vector3.INF
	s.mount_target = null
	s.mount_scan_t = 0.0
	var st := s.mounted
	s.mounted = null
	s.gun_override = {}
	var tower := st != null and st.skind in Vantage.KINDS
	if tower:
		Vantage.leave(st, s)
		if not fall and not st.gone and s.life == Soldier.Life.ALIVE and s.perch >= 0 and s.task_phase >= 1 and s.base_y > 0.4:
			# he comes down the way he went up, as long as that took (_descend_tick)
			s._down = st
			s.down_i = s.perch
			s.down_t = (Vantage.climb_time(st) if s.task_phase == 2 else s.task_t) / Vantage.DOWN_FASTER
		elif s.base_y > 0.0:
			s.position = s.world.nav.nearest_walkable(Vantage.foot(st))
			s.base_y = 0.0
		s.perch = -1
	elif s.base_y > 0.0 and st:
		s.position = s.world.nav.nearest_walkable(st.position + Vector3(2.0, 0, 0))
	if s._down == null:
		s.base_y = 0.0
		s.position.y = s.world.ground_y(s.position)
	s.task = ""
	s.task_ent = null
	s.at_cover = false
	s.cover_type = Soldier.Cov.NONE
	s._clear_cover()
	s.next_cover_eval = 0.0


static func man_tick(s: Soldier, dt: float) -> void:
	var st := s.task_ent as Structure
	if st == null or st.gone or not st.built:
		SoldierCrewPosts.release_mount(s)
		return
	if s.perch >= 0:
		SoldierCrewPosts.perch_tick(s, dt, st)
		return
	if st.skind == StructureKind.WATCHTOWER and s.task_phase < 2: s.posture = Soldier.Post.STAND
	match s.task_phase:
		0:
			if s.is_moving():
				s._move_tick(dt, s._speed())
				s._choose_act(true)
				return
			if st.skind == StructureKind.WATCHTOWER:
				s.task_phase = 1
				s.task_t = Soldier.LADDER_SECONDS + Soldier.LADDER_EXIT_SECONDS
				s.position = st.ladder_pos(0.0)
				s.rotation.y = st.yaw
			else:
				s.task_phase = 2
				s.position = st.mount_pos()
				s.gun_override = st.mount_weapon()
				match st.skind:
					StructureKind.MORTAR_PIT:
						s.say("On the mortar!", true)
						s.rotation.y = st.yaw  # (he takes the tube as it stands, laid on the pit's front)
					StructureKind.AT_POST:
						s.say("AT post manned!", true)
					_:
						s.say("Manning the gun!", true)
		1:
			s.task_t -= dt
			var elapsed := Soldier.LADDER_SECONDS + Soldier.LADDER_EXIT_SECONDS - s.task_t
			s.act = Soldier.Act.CLIMB if elapsed < Soldier.LADDER_SECONDS + Soldier.LADDER_TRANSFER_SECONDS else Soldier.Act.WALK
			s.position = st.ladder_pos(elapsed / Soldier.LADDER_SECONDS)
			if elapsed >= Soldier.LADDER_SECONDS:
				var exit_time := elapsed - Soldier.LADDER_SECONDS
				var landing := st.position + Basis(Vector3.UP, st.yaw) * Vector3(0, 4.25, 1.0)
				if exit_time < Soldier.LADDER_TRANSFER_SECONDS:
					s.position = s.position.lerp(landing, smoothstep(0.0, Soldier.LADDER_TRANSFER_SECONDS, exit_time))
				else:
					s.position = landing.lerp(st.mount_pos(), clampf((exit_time - Soldier.LADDER_TRANSFER_SECONDS) / (Soldier.LADDER_EXIT_SECONDS - Soldier.LADDER_TRANSFER_SECONDS), 0.0, 1.0))
			if s.task_t <= 0.0:
				s.task_phase = 2
				s.base_y = 4.25
				s.position = st.mount_pos()
	if s.task_phase != 2:
		return
	s.position = st.mount_pos()
	match st.skind:
		StructureKind.MORTAR_PIT:
			SoldierCrewPosts.mortar_pit_tick(s, dt, st)
			return
		StructureKind.AT_POST:
			SoldierCrewPosts.at_post_tick(s, dt, st)
			return
		StructureKind.MG_NEST, StructureKind.HMG_NEST:
			s.at_cover = true
			s.cover_type = Soldier.Cov.LOW
			s.cover_threat = s._threat_dir(s._threats())
			s._weapon_tick(dt, false, Soldier.FireMode.CREW)
			s._choose_act(false)
			return
	s.at_cover = true
	s.cover_type = Soldier.Cov.LOW
	s.cover_threat = s._threat_dir(s._threats())
	s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
	s._choose_act(false)


## Up a tower (Vantage): to the foot of its stairs or its ladder, up it, and
## out to his place at the parapet, where he keeps watch over the country and
## fights from behind it as from a wall.
static func perch_tick(s: Soldier, dt: float, st: Structure) -> void:
	match s.task_phase:
		0:
			s.task_t += dt
			if s.is_moving():
				s._move_tick(dt, s._speed())
				s._choose_act(true)
				return
			var foot := Vantage.foot(st)
			if Defs.flat(foot - s.position).length() > 2.5:
				if s.task_t > 45.0:
					s.world.stat("vantage_no_way")
					SoldierCrewPosts.release_mount(s)
					return
				s.go_to(foot, "task", 1)
				return
			s.task_phase = 1
			s.task_t = 0.0
			s.say(s._pick(Barks.GOING_UP[1 if s.team == 1 else 0]), true)
		1:
			s.task_t += dt
			var k := minf(s.task_t / Vantage.climb_time(st), 1.0)
			SoldierCrewPosts.climb_pose(s, st, k, s.perch)
			if k >= 1.0:
				s.task_phase = 2
				s.world.stat("vantage_up")
				s.say(s._pick(Barks.UP_TOP[1 if s.team == 1 else 0]), true)
	if s.task_phase != 2:
		return
	s.position = Vantage.spot(st, s.perch)
	s.base_y = s.position.y - s.world.ground_y(s.position)
	s.at_cover = true
	s.cover_type = Soldier.Cov.LOW
	s.cover_threat = s._threat_dir(s._threats())
	if not s._target_valid(s.target):
		s._face(Vantage.facing(st, s.perch), dt, 3.0)
	s._weapon_tick(dt, false, Soldier.FireMode.NORMAL)
	s._choose_act(false)


## On the way up or down a tower (Vantage), `k` of the way up: up the ladder
## facing into it, or the stairs inside.
static func climb_pose(s: Soldier, st: Structure, k: float, i: int) -> void:
	s.posture = Soldier.Post.STAND
	s.position = Vantage.climb_point(st, k, i)
	s.base_y = s.position.y - s.world.ground_y(s.position)
	var on_ladder := Vantage.ladder(st) and k < 0.88
	s.act = Soldier.Act.CLIMB if on_ladder else Soldier.Act.WALK
	if on_ladder:
		var into := Defs.flat(st.position - s.position)
		if into.length_squared() > 0.01:
			s.rotation.y = Defs.yaw_of(into)


## Coming down a tower after being given something else to do (release_mount):
## true while he's still on the way down, his orders waiting.
static func descend_tick(s: Soldier, dt: float) -> bool:
	if s._down == null:
		return false
	var st := s._down
	if not is_instance_valid(st) or st.gone or s.life != Soldier.Life.ALIVE:
		s._down = null
		s.base_y = 0.0
		s.position = s.world.nav.nearest_walkable(s.position)
		s.position.y = s.world.ground_y(s.position)
		return false
	s.down_t -= dt
	var t_total := Vantage.climb_time(st) / Vantage.DOWN_FASTER
	if s.down_t > 0.0:
		SoldierCrewPosts.climb_pose(s, st, s.down_t / t_total, s.down_i)
		return true
	s._down = null
	s.base_y = 0.0
	s.position = s.world.nav.nearest_walkable(Vantage.foot(st))
	s.position.y = s.world.ground_y(s.position)
	s.world.stat("vantage_down")
	if s.is_moving():
		# (the way to where he's going was worked out from up top)
		if Defs.flat(s.goal - s.position).length() > 1.0:
			s.go_to(s.goal, s.goal_kind, s.move_mode)
	return false


static func mortar_pit_tick(s: Soldier, dt: float, st: Structure) -> void:
	s.posture = Soldier.Post.CROUCH
	s.act = Soldier.Act.LAUNCH if s.world.time - s.last_shot_t < 0.7 else Soldier.Act.IDLE
	if s.world.time < s.mortar_cd:
		if s.pit_aim == Vector3.INF and st.fire_queue.is_empty():
			s._face(st.front_dir(), dt, 3.0)  # (between missions the tube is laid back on the pit's front)
		return
	if s.pit_aim == Vector3.INF:
		s.pit_kind = "he"
		s.pit_delay = 2.2 if not st.fire_queue.is_empty() else 5.0
		s.pit_fm = []
		if not st.fire_queue.is_empty():
			var fm: Array = st.fire_queue.pop_front()
			s.pit_aim = fm[0]
			s.pit_kind = fm[1]
			s.pit_fm = fm.slice(2)
		else:
			s.pit_aim = s.world.rules.mortar_target(s.team, st.position, 30.0, 160.0)
		if s.pit_aim == Vector3.INF:
			s.mortar_cd = s.world.time + 2.0
			s._face(st.front_dir(), dt, 3.0)
			return
	var dir := Defs.flat(s.pit_aim - s.position)
	s._face(dir, dt)
	if absf(wrapf(Defs.yaw_of(dir) - s.rotation.y, -PI, PI)) > 0.035:
		return
	# (the second star shell waits till the first is well alight: one burns as the next comes)
	s.mortar_cd = s.world.time + (Soldier.ILLUM_GAP if s.pit_kind == "illum" and SoldierCrewPosts.next_illum(st.fire_queue) else s.pit_delay)
	s.last_shot_t = s.world.time
	s.world.combat.fire_mortar(s, st.position + Vector3(0, 1.0, 0), s.pit_aim, s.pit_kind, "pit", s.pit_fm)
	s.pit_aim = Vector3.INF


static func at_post_tick(s: Soldier, dt: float, st: Structure) -> void:
	s.posture = Soldier.Post.CROUCH
	s.act = Soldier.Act.LAUNCH if s.world.time - s.last_shot_t < 1.0 else Soldier.Act.IDLE
	var eye := st.position + Vector3(0, 1.3, 0)
	s.mount_scan_t -= dt
	if s.mount_scan_t <= 0.0:
		s.mount_scan_t = 0.7
		s.mount_target = null
		var bd := 130.0
		for v in s.world.vehicles:
			if v.team == s.team or v.team < 0 or not v.visible_to_team(s.team):
				continue
			var d: float = Defs.flat(v.position - st.position).length()
			if d > bd or not s.world.combat.can_see_from(eye, v, []):
				continue
			bd = d
			s.mount_target = v
	if not is_instance_valid(s.mount_target) or s.mount_target.gone:
		return
	var dir := Defs.flat(s.mount_target.position - st.position).normalized()
	s._face(dir, dt)
	if s.world.time < s.rocket_cd or absf(wrapf(Defs.yaw_of(dir) - s.rotation.y, -PI, PI)) > 0.035:
		return
	if not s.world.combat.can_see_from(eye, s.mount_target, []):
		return
	s.rocket_cd = s.world.time + 7.0
	s.last_shot_t = s.world.time
	s.world.combat.fire_at(s, eye + dir * 0.9, s.mount_target, s.team == Defs.ARMY)
	s.say("Missile away!" if s.team == Defs.ARMY else "Recoilless, fire!")


static func next_illum(queue: Array) -> bool:
	return not queue.is_empty() and String(queue[0][1]) == "illum"
