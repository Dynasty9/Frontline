class_name SoldierWounds
extends RefCounted
## A man hit: hurt, going down, dying, thrown by a blast, flinching, dazed,
## and lying wounded (bleeding out, crawling, firing his pistol) until
## he's patched up or dies. The state stays on the Soldier; it keeps
## take_damage, revive, fling_from, flinch_from, _die, _go_down and
## _release_all as one-line calls (others call them, some deferred).


static func take(s: Soldier, amount: float, src: Variant, _dir: Vector3, kind := "bullet") -> void:
	if s.life == Soldier.Life.DEAD or s.life == Soldier.Life.HIDDEN:
		return
	if s.world.battle:
		s.world.battle.soldier_hit(s, amount, src)
	s._hit_dir = _dir
	s._hit_kind = kind
	if s.life == Soldier.Life.ALIVE and amount > 0.0 and kind in Soldier._HITS_THAT_HURT:
		var hit := [Fx.UNIT_HIT, s.eid, _dir, clampf(amount / 70.0, 0.12, 1.0)]
		if kind == "melee":
			hit.append(true)
		s.world.fx_event(hit)
		s.world.stat("soldier_hit_reaction")
	if s.life == Soldier.Life.DOWNED:
		s.bleed -= amount * 0.3
		if (kind == "explosion" and amount > 45.0) or s.bleed <= 0.0 or s.world.rng.randf() < amount / 300.0:
			die(s)
		return
	s.hp -= amount
	# a side being spared (the tutorial's, while its player learns) is hurt and
	# pinned like anyone, but nobody on it goes down
	if s.team == s.world.spare_team:
		s.hp = maxf(s.hp, minf(s.world.spare_floor, s.hp + amount))
	s.body.suppression = minf(100.0, s.body.suppression + 22.0)
	if src is Entity and src.team != s.team and src.team >= 0:
		s._fired_on()
	if src is Entity and s.squad and not src.gone:
		s.squad.report(src)
	if s.hp <= 0.0 and OS.has_environment("FL_DEBUG_DEATH"):
		print("DEATH %s team=%d kind=%s src=%s pos=%s in_trench=%s terrain_trench=%s posture=%d cover=%d at_cover=%s" % [s.sname, s.team, kind, (src.ekind() if src is Entity else "?"), str(s.position.snapped(Vector3.ONE * 0.1)), str(s.world.in_trench(s.position)), str(s.world.terrain.in_trench(s.position)), s.posture, s.cover_type, str(s.at_cover)])
	if s.world.settings.get("debug", false) and s.life == Soldier.Life.ALIVE:
		# what he was doing when it hit him (tuning the cover game)
		var st := "moving" if s.is_moving() else ("up" if s.peek_up else ("cover" if s.at_cover and s.cover_type != Soldier.Cov.NONE else "open"))
		s.world.stat("t%d_hitwhile_%s%s_%s" % [s.team, st, ("_" + s.task) if s.task != "" else "", Soldier.Post.keys()[s.posture]])
	if s.hp <= 0.0 and s.world.settings.get("debug", false):
		var who := "unknown"
		if src is Vehicle:
			who = src.vkind
		elif src is Soldier:
			who = src.utype + ("@" + src.mounted.skind if src.mounted else "")
		s.world.stat("t%d_hit_by_%s_%s" % [s.team, who, kind])
	if s.hp <= 0.0 and src is Soldier and src.squad and src.team != s.team and s.life == Soldier.Life.ALIVE:
		src.squad.morale = minf(100.0, src.squad.morale + 3.0)  # winning the firefight
		Veterancy.gain(src.squad, Veterancy.XP_DOWN)
		SoldierTemperament.on_kill(src)
	if s.life == Soldier.Life.ALIVE and amount > 0.0:
		s.strain = minf(1.0, s.strain + 0.12)  # being hit stays with a man
		s._fought = true
	if s.hp <= 0.0:
		if s.life == Soldier.Life.SURRENDER or s.life == Soldier.Life.CAPTIVE or s.is_bearer() and s.world.rng.randf() < 0.3:
			die(s)
			return
		var over := -s.hp
		var p_die := 0.14 + over / 150.0 + (0.25 if kind == "explosion" else 0.0)
		if s.times_downed >= 3:
			p_die = 1.0
		if s.world.rng.randf() < p_die:
			die(s)
		else:
			go_down(s)
	elif s.world.rng.randf() < 0.3:
		s.say(s.line(Personality.HIT, Barks.HIT))


static func go_down(s: Soldier) -> void:
	s._hit_kind = ""
	s.life = Soldier.Life.DOWNED
	s.act = Soldier.Act.IDLE
	s.hp = 0.0
	s.bleed_max = [50.0, 38.0, 26.0, 16.0][mini(s.times_downed, 3)]
	s.bleed = s.bleed_max
	s.posture = Soldier.Post.PRONE
	s.peek_up = false
	s.blind = false
	release_all(s)
	s.stop_moving()
	s.scream_t = 0.4
	s.pistol_t = 2.5
	s.crawl_t = 1.5
	s.downed_t = s.world.time
	s.world.stat("downed")
	if s.world.battle:
		s.world.battle.soldier_down(s)
	s.stretcher_claimed = false
	s.rescue_claimed = null
	if s.squad:
		s.squad.on_member_down(s)


static func die(s: Soldier) -> void:
	if s.life == Soldier.Life.DEAD:
		return
	s._death_velocity = s.motion_velocity
	if s.world.battle:
		s.world.battle.soldier_died(s)
	s.life = Soldier.Life.DEAD
	s.act = Soldier.Act.IDLE
	s.hp = 0.0
	s.dead_t = s.world.time
	s.loot = 0
	s.world.stat("killed")
	if not s.wdef.is_empty() and int(s.wdef.ammo) < 9000:
		s.loot = maxi(30, s.total_ammo())
	s.mag = 0
	s.reserve = 0
	s.dragged_by = null
	s.rescue_claimed = null
	release_all(s)
	s.stop_moving()
	if s.squad:
		s.squad.on_member_down(s)
	# once this tick's blast (if any) has thrown him: send how he goes down
	s.call_deferred("_death_fx")


static func release_all(s: Soldier) -> void:
	if s.task == SoldierTask.RESCUE and s.task_ent is Soldier:
		if s.task_ent.dragged_by == s:
			s.task_ent.dragged_by = null
		if s.task_ent.rescue_claimed == s:
			s.task_ent.rescue_claimed = null
	if s.task == SoldierTask.STRETCHER and s.task_ent is Soldier:
		s.task_ent.carried_by.erase(s)
	if s.mounted:
		if s.perch >= 0:
			Vantage.leave(s.mounted, s)
			s.perch = -1
		s.mounted = null
		s.gun_override = {}
		s.base_y = 0.0
	if s._down != null:
		s._down = null
		s.base_y = 0.0
	if s.drone_ctrl and not s.drone_ctrl.gone:
		s.drone_ctrl.lose_control()
	s.drone_ctrl = null
	if s.task == SoldierTask.BREACH and s.squad and s.squad.breach_by == s:
		s.squad.breach_by = null
	s._queued_throw = {}
	s.task = ""
	s.task_ent = null
	s.task_ent2 = null
	s.backwards = false
	s.act_t = 0.0
	s.act_kind = ""


static func revive(s: Soldier, full := false) -> void:
	s.times_downed += 1
	s.world.stat("revived")
	if s.world.battle:
		s.world.battle.revived(s)
	s.life = Soldier.Life.ALIVE
	var mult: float = [1.0, 0.8, 0.62, 0.45, 0.35][mini(s.times_downed, 4)]
	s.max_hp = s.base_hp * mult
	s.hp = s.max_hp * (1.0 if full else 0.85)
	s.act = Soldier.Act.IDLE
	s.posture = Soldier.Post.CROUCH
	s.body.suppression = 25.0
	s.dragged_by = null
	s.rescue_claimed = null
	s.carried_by.clear()
	s.stretcher_claimed = false
	s.at_cover = false
	s.next_cover_eval = 0.0
	if s.position.y < s.world.ground_y(s.position):
		s.position.y = s.world.ground_y(s.position)
	if s.wdef.is_empty() and Defs.WEAPONS.has(s.udef.weapon):
		Sidearm.put_by(s)
		s.wdef = s.own_weapon()
		s.mag = int(s.wdef.mag)
		s.reserve = 0
	s.world.push_props(s, {"max_hp": s.max_hp})
	s.say(s.line(Personality.HEALED, Barks.HEALED), true)


static func fling_from(s: Soldier, c: Vector3, power: float) -> void:
	if s.life == Soldier.Life.HIDDEN or power <= 0.8 or not s.carried_by.is_empty() or s.flinging or s.chute >= 0.0:
		return
	var d := Defs.flat(s.position - c)
	var dir := d.normalized() if d.length() > 0.05 else Defs.dir_of(s.world.rng.randf() * TAU)
	s.fling_v = dir * power + Vector3.UP * (2.5 + power * 0.45)
	s.world.stat("flung")
	s.flinging = true
	s.act = Soldier.Act.FLUNG
	if s.dragged_by:
		s.dragged_by = null
	if s.life == Soldier.Life.ALIVE:
		release_all(s)
	s.stop_moving()


static func fling_tick(s: Soldier, dt: float) -> void:
	s.act = Soldier.Act.FLUNG
	var np := s.position + s.fling_v * dt
	if (s.world.water and s.world.water.too_deep(np)) or (not s.world.nav.can_step(s.position, np) and np.y < s.world.ground_y(np) + 1.5):
		s.fling_v.x = -s.fling_v.x * 0.2
		s.fling_v.z = -s.fling_v.z * 0.2
		np = s.position + Vector3(0, s.fling_v.y * dt, 0)
	s.position = np
	s.fling_v.y -= 20.0 * dt
	if s.position.y <= s.world.ground_y(s.position) and s.fling_v.y < 0.0:
		s.position.y = s.world.ground_y(s.position)
		s.flinging = false
		s.act = Soldier.Act.IDLE
		if s.life == Soldier.Life.ALIVE:
			s.dazed_t = s.world.rng.randf_range(2.5, 5.0)
			if s.ctl_peer != 0:
				s.dazed_t = BlastThrow.UP  # (he's in a player's hands: down for as long as his player sees, then his own man again)
			s.world.stat("dazed")
			s.posture = Soldier.Post.STAND
			s.task_t = 0.0
			if s.world.rng.randf() < 0.5:
				s.say(s._pick(Barks.DAZED), true)


static func flinch_from(s: Soldier, _c: Vector3, dist: float, max_r: float) -> void:
	if s.life != Soldier.Life.ALIVE or s.flinging or s.dazed_t > 0.0:
		return
	s.body.suppression = minf(100.0, s.body.suppression + 45.0 * (1.0 - dist / max_r))
	if dist < max_r * 0.75 and s.act_t <= 0.0 and s.dive_t <= 0.0 and s.task != SoldierTask.STRETCHER and not (s.task == SoldierTask.RESCUE and s.task_phase >= 1):
		s.flinch_t = 0.5
		s.act = Soldier.Act.FLINCH


static func dazed_tick(s: Soldier, dt: float) -> void:
	s.dazed_t -= dt
	s.act = Soldier.Act.DAZED
	s.posture = Soldier.Post.STAND
	s.task_t -= dt
	if s.task_t <= 0.0:
		s.task_t = s.world.rng.randf_range(0.6, 1.3)
		s.dive_dir = Defs.dir_of(s.world.rng.randf() * TAU)
	var np := s.position + s.dive_dir * 0.8 * dt
	if s.world.nav.can_step(s.position, np) and (not s.world.in_trench(s.position) or s.world.in_trench(np)):
		s.position = np
	s._face(s.dive_dir, dt, 2.0)
	if s.dazed_t <= 0.0:
		s.act = Soldier.Act.IDLE
		s.at_cover = false
		s.next_cover_eval = 0.0


static func downed_tick(s: Soldier, dt: float) -> void:
	var rate := 1.0
	if s.dragged_by or not s.carried_by.is_empty():
		rate = 0.35
	if s.world.rules.has_upgrade(s.team, "medicine"):
		rate *= 0.67
	var aided := s.aid_by != null and is_instance_valid(s.aid_by) and not s.aid_by.gone
	if aided and s.aid_by.task != SoldierTask.AID:
		rate *= 0.3  # patched up by the other side's medic
	s.bleed -= dt * rate
	if s.bleed <= 0.0:
		die(s)
		return
	if s.dragged_by and (s.dragged_by.gone or s.dragged_by.life != Soldier.Life.ALIVE or s.dragged_by.task != SoldierTask.RESCUE):
		s.dragged_by = null
	if not s.carried_by.is_empty():
		var ok := false
		for b: Variant in s.carried_by:
			if is_instance_valid(b) and not b.gone and b.life == Soldier.Life.ALIVE:
				ok = true
		if not ok:
			s.carried_by.clear()
	s.scream_t -= dt
	if s.scream_t <= 0.0:
		s.scream_t = s.world.rng.randf_range(4.0, 8.0)
		s.say(s.line(Personality.DOWNED, Barks.DOWNED), true)
	if not s.carried_by.is_empty():
		s.act = Soldier.Act.CARRIED
		return
	s.pistol_t -= dt
	if s.pistol_t <= 0.0:
		s.pistol_t = s.world.rng.randf_range(0.9, 1.7)
		if not aided:  # an enemy medic's hands on him: he's done fighting
			pistol_fire(s)
	if s.dragged_by:
		s.act = Soldier.Act.DRAGGED
		return
	s.position.y = lerpf(s.position.y, s._ground(), 1.0 - exp(-dt * 8.0))
	if s.goal_kind == MoveGoal.CRAWL and s.is_moving():
		s.act = Soldier.Act.CRAWL
		s._move_tick(dt, 0.55)
		return
	s.act = Soldier.Act.PISTOL if s.world.time - s.last_shot_t < 0.6 else Soldier.Act.IDLE
	s.crawl_t -= dt
	if s.crawl_t <= 0.0:
		s.crawl_t = 3.0
		if s.bleed > s.bleed_max * 0.5:
			var threats := s._threats()
			if s.world.combat.prot_at(s.position, threats, 0.3) < 0.99:
				var res: Dictionary = s.world.combat.find_cover(s, s.position, 8.0, threats, true)
				if not res.is_empty() and Defs.flat(res.pos - s.position).length() > 0.8:
					s.go_to(res.pos, "crawl", 0)
					s.world.stat("crawl_to_cover")


static func pistol_fire(s: Soldier) -> void:
	var eye := s.position + Vector3(0, 0.45, 0)
	var best: Entity = null
	var bd := 22.0
	for e in s.world.soldiers_near(s.position, 22.0):
		if e.team == s.team or e.team < 0 or e.life != Soldier.Life.ALIVE:
			continue
		var d := Defs.flat(e.position - s.position).length()
		if d < bd and s.world.combat.can_see_from(eye, e, []):
			bd = d
			best = e
	if best == null:
		return
	if s.dragged_by == null:
		s._face_now(Defs.flat(best.position - s.position))
	s.world.stat("pistol_while_down")
	s.last_shot_t = s.world.time
	s.world.combat.fire_bullet(s, eye + Defs.flat(best.position - s.position).normalized() * 0.4, s._aim_point(best), best, Soldier.PISTOL, 0.75)
