class_name SoldierSpecialWeapons
extends RefCounted
## The weapons a man reaches for besides his rifle, when SoldierBrain gives him
## the moment: a grenade over a wall at men he can't hit (cooked first if they
## might throw it back), a rocket at a vehicle he or his mates can see, the
## anti-aircraft launcher at an aircraft, a drone at what the squad knows
## about, and hand to hand with a man at arm's length. Each says whether he
## used it; the throw or the shot itself plays out as his action
## (Soldier._begin_action / _action_done).


static func rethrow_target(s: Soldier, g: Projectile) -> Vector3:
	var src: Entity = s.world.entity(g.thrower_id)
	if src and not src.gone and src.team != s.team:
		return src.position
	if s.squad:
		var lk: Dictionary = s.squad.last_known_near(s.position, 30.0, 10.0)
		if not lk.is_empty():
			return lk.pos
	return s.position + Defs.dir_of(s.rotation.y) * 18.0


static func try_grenade(s: Soldier) -> bool:
	# (nothing_on counts on these being all that stands between a ready
	# grenade and the look for somewhere to throw it)
	if s.frags <= 0 or s.world.time < s.grenade_cd or not s.may_throw_now():
		return false
	s.grenade_cd = s.world.time + 2.5
	var best: Soldier = null
	var best_n := 0
	for e: Variant in s.squad.contacts_within(6.0):
		if not (e is Soldier) or e.gone or e.life != Soldier.Life.ALIVE:
			continue
		var d := Defs.flat(e.position - s.position).length()
		if d < 9.0 or d > 27.0:
			continue
		var hidden: bool = not (e in s.vis_targets) or e.posture == Soldier.Post.CROUCH or e.posture == Soldier.Post.PRONE
		if not hidden:
			continue
		var n := 1
		if e.at_cover and e.cover_mat >= Cover.HARD:
			n += 1  # behind sandbags or stone a rifle won't shift him: a grenade will
		for o: Soldier in s.world.soldiers_near(e.position, 4.0):
			if o != e and o.team == e.team and o.life == Soldier.Life.ALIVE:
				n += 1
		if n > best_n:
			best_n = n
			best = e
	if best == null or s.world.rng.randf() > 0.3 + 0.12 * best_n:
		return false
	var d2 := Defs.flat(best.position - s.position).length()
	var tp := best.position + Vector3(s.world.rng.randf_range(-1, 1), 0, s.world.rng.randf_range(-1, 1)) * d2 * 0.07
	s.frags -= 1
	s.grenade_cd = s.world.time + s.world.rng.randf_range(12.0, 20.0)
	s.world.stat("frag_auto")
	var ck := SoldierBrain.cook_time(s, best, d2)
	if ck > 0.0:
		# held after the spoon flies, so it goes off before they can throw it back
		s.world.stat("frag_cooked")
		s._begin_action("cook", ck, {})
		s._queued_throw = {"pos": tp, "kind": "frag", "fuse": 3.4 - ck - 0.6}
		if s.world.rng.randf() < 0.4:
			s.say(s._pick(Barks.COOK), true)
		return true
	s._begin_action("throw", 0.6, {"pos": tp, "kind": "frag"})
	s.say(s.line(Personality.FRAG, Barks.FRAG), true)
	return true


static func try_rocket(s: Soldier) -> bool:
	if s.rockets <= 0 or s.world.time < s.rocket_cd:
		return false
	if s.squad and s.squad.ambush:
		return false
	var tgt: Entity = null
	for e: Variant in s.vis_targets:
		if e is Vehicle and Defs.flat(e.position - s.position).length() < 75.0 and s.may_engage(e):
			tgt = e
			break
	if tgt == null and s.squad:
		# down in a trench or behind a wall he can't see it himself, but his mates
		# have called it: he pops up, takes aim and fires
		var eye := s.position + Vector3(0, 1.6 + s._ground(), 0)
		for k: Variant in s.squad.known.values():
			var ke: Variant = k.e
			if ke is Vehicle and not ke.gone and s.world.time - float(k.t) < 6.0 and Defs.flat(ke.position - s.position).length() < 70.0 and s.may_engage(ke):
				if s.world.combat.clear_line(eye, ke.center_point(), s.get_exclude() + ke.get_exclude()):
					tgt = ke
					break
	if tgt == null and s.forced_target is Structure and not s.forced_target.gone and Defs.flat(s.forced_target.position - s.position).length() < 60.0:
		tgt = s.forced_target
	if tgt == null:
		return false
	s.rockets -= 1
	s.rocket_cd = s.world.time + 4.5
	s.world.stat("rocket")
	s._begin_action("launch", 0.8, {"target": tgt})
	s.say("RPG!" if s.team == 1 else "Rocket out! Backblast clear!", true)
	return true


## The man with the anti-aircraft launcher: an aircraft in reach, and he
## shoulders it, waits for the seeker's tone and fires. One tube, a long
## reload, a few missiles; never at anything on the ground.
static func try_manpads(s: Soldier) -> bool:
	if s.manpads <= 0 or s.world.time < s.manpads_cd:
		return false
	s.manpads_cd = s.world.time + 0.5  # (he looks up again in half a second)
	if s.squad and s.squad.ambush:
		return false
	var tgt: Entity = AirDefence.of(s.world).gunner_target(s)
	if tgt == null or not s.may_engage(tgt):
		return false
	s.manpads -= 1
	s.manpads_cd = s.world.time + AirDefence.MANPADS_RELOAD
	s._begin_action("launch", AirDefence.MANPADS_AIM, {"target": tgt, "aa": true})
	s.say(s._pick(Barks.MANPADS[1 if s.team == 1 else 0]), true)
	return true


static func try_drone(s: Soldier) -> bool:
	if s.drones_left <= 0 or s.world.time < s.drone_cd or s.drone_ctrl != null or not s.may_fire():
		return false
	s.drone_cd = s.world.time + 3.0
	var tgt: Entity = s.world.rules.fpv_target(s.team, s.position, 230.0)
	if tgt == null:
		return false
	s.drones_left -= 1
	s.drone_cd = s.world.time + s.world.rng.randf_range(18.0, 26.0)
	s.world.stat("drone_launch")
	s._begin_action("launch_drone", 1.4, {"target": tgt})
	s.say("Drone up.", true)
	return true


static func try_melee(s: Soldier) -> bool:
	if s.world.time < s.melee_cd or s.wdef.is_empty():
		return false
	var victim: Soldier
	if s.world.grid:
		victim = s.world.grid.melee_candidate(s.position, s.team, 1.9)
		if victim == null:
			return false
	# If the first man is tumbling through the air, look beyond him.
	if victim == null or victim.flinging or victim.team == s.team or victim.team < 0 or victim.life != Soldier.Life.ALIVE:
		victim = null
		for e: Soldier in s.world.soldiers_near(s.position, 1.9):
			if e.team != s.team and e.team >= 0 and e.life == Soldier.Life.ALIVE and not e.flinging:
				victim = e
				break
		if victim == null:
			return false
	s.melee_cd = s.world.time + 1.4
	s.world.stat("melee")
	s._begin_action("melee", 0.55, {"target": victim})
	return true
