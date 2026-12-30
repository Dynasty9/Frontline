class_name VehicleHits
extends RefCounted
## Rounds and blasts striking a vehicle: where a bullet lands and whether
## it gets through, a blast's shove and damage, an anti-tank hit against
## her armour and its skirts, damage taken, being threatened, and her smoke
## dischargers. The state stays on the Vehicle; it keeps the public calls
## as one-line calls.


## `spent`: the share of its punch the round still has (Ballistics.dmg_k).
static func bullet_hit(veh: Vehicle, p: Vector3, dir: Vector3, w: Dictionary, _shooter: Variant, spent := 1.0) -> int:
	if _shooter is Entity and is_instance_valid(_shooter) and _shooter.team != veh.team:
		veh.fired_on_t = veh.world.time
	var armor := int(veh.vdef.armor)
	var ap: bool = w.get("ap", false)
	if armor >= 2:
		if ap:
			take_damage(veh, 3.0, null)
		if veh.world.rng.randf() < 0.3:
			var n := Defs.flat(p - veh.position).normalized()
			veh.world.fx_event([Fx.RICOCHET, p, dir.bounce(n) if n.length() > 0.1 else -dir])
			veh.world.stat("ricochet")
		return 3
	# armor 0: soft skin (pickups, trucks); 1: light armour, rifles barely scratch it
	var mult := 1.0
	if armor == 0:
		mult = 1.0 if ap else 0.35
	else:
		mult = 0.45 if ap else 0.05
	if w.get("aa", false) and veh.is_air():
		mult = 1.6
	take_damage(veh, float(w.dmg) * mult * spent, _shooter)
	return 3


static func explosion_hit(veh: Vehicle, pos: Vector3, d: Dictionary) -> void:
	var dist := Warship.blast_dist(veh, pos)
	var bsize := float(d.get("size", 1.0))
	veh.last_blast = [pos, bsize, veh.world.time]
	# a big blast close by shoves it bodily - a pickup a lot, a tank hardly at all
	if not veh.is_air() and bsize >= 1.2:
		blast_shove(veh, pos, dist, bsize)
	var at: float = d.get("at", 0.0)
	var armor := int(veh.vdef.armor)
	var dmg := 0.0
	if at > 0.0 and dist < 4.5:
		dmg = at_hit(veh, pos, d, at)
		if dmg < 0.0:
			return  # (it bounced)
	else:
		var r: float = float(d.get("radius", 5.0)) + 2.0
		dmg = float(d.get("dmg", 100.0)) * maxf(0.0, 1.0 - dist / r) * (0.12 if armor >= 2 else 0.8) * float(d.get("veh_mult", 1.0))
	if dmg > 0.0:
		# The damage has already been resolved. A hard hit folds the outer
		# skirt on the side it struck, and engineers straighten it on repair.
		if veh.has_tank_model() and dmg >= veh.max_hp * 0.25:
			var side := 2 if veh.to_local(pos).x > 0.0 else 1
			set_bent_skirts(veh, veh.bent_skirts | side)
		take_damage(veh, dmg, d.get("src"))


## A big blast `dist` m off shoves it bodily away.
static func blast_shove(veh: Vehicle, pos: Vector3, dist: float, bsize: float) -> void:
	var pw := bsize * clampf(1.0 - dist / (4.0 + bsize * 3.0), 0.0, 1.0)
	if pw > 0.0:
		var away := Defs.flat(veh.position - pos)
		away = away.normalized() if away.length() > 0.1 else Defs.dir_of(veh.world.rng.randf() * TAU)
		veh.knock_v += away * pw * float(veh.knockout.toss_class()[0])


## An anti-tank round (`at` damage) striking it: thick frontal armour may
## turn it (and a lucky glancing hit bounces off: -1), the sides and the
## rear are weaker, light armour weaker still; and it may break a track.
## Returns the damage done.
static func at_hit(veh: Vehicle, pos: Vector3, d: Dictionary, at: float) -> float:
	var armor := int(veh.vdef.armor)
	var dir: Vector3 = d.get("dir", Defs.flat(veh.position - pos).normalized())
	var fwd := Defs.dir_of(veh.rotation.y)
	var facing := -Defs.flat(dir).normalized().dot(fwd)
	var mult := 1.0
	var top: bool = d.get("top", false)
	veh.world.stat("at_hit")
	if armor >= 2 and not top:
		if facing > 0.7:
			mult = 0.6
			if not d.get("pierce", false) and veh.world.rng.randf() < 0.25:
				veh.world.stat("at_bounce")
				veh.world.fx_event([Fx.RICOCHET, pos, Vector3.UP])
				veh.world.send_msg(veh.team, "info", "Round bounced off the %s's armour!" % veh.display_name().to_lower())
				return -1.0
		elif facing < -0.6:
			mult = 1.35
	elif armor < 2:
		mult = 1.5
	var side_hit := absf(facing) < 0.6
	if veh.base() != "supply" and not veh.is_heli() and not veh.is_boat() and not veh.track_broken and veh.world.rng.randf() < float(d.get("track", 0.3)) * (1.5 if side_hit else 1.0):
		veh.track_broken = true
		veh.world.stat("track_broken")
		veh.world.fx_event([Fx.DEBRIS, veh.position + Vector3(0, 0.5, 0), Color(0.1, 0.1, 0.1), 8])
		veh.world.send_msg(veh.team, "alert", "Our %s %s at %s! It's stuck until engineers repair it." % [veh.display_name().to_lower(), "threw a track" if veh.is_tracked() else "lost a wheel", Defs.grid_ref(veh.position)], veh.position)
	return at * mult


static func set_bent_skirts(veh: Vehicle, mask: int) -> void:
	if mask != veh.bent_skirts:
		var change := {"bent_skirts": mask}
		veh.apply_props(change)
		veh.world.push_props(veh, change)


## A missile or rocket coming at it: armour fires its smoke dischargers - a
## wall of smoke between it and the shooter - and the crew calls it.
static func threatened(veh: Vehicle, from: Vector3) -> void:
	veh.fired_on_t = veh.world.time
	if not veh.srv or veh.gone or not has_smoke(veh) or veh.world.time < veh.smoke_cd:
		return
	veh.smoke_cd = veh.world.time + 25.0
	discharge(veh, Defs.flat(from - veh.position).normalized())
	veh.world.stat("veh_smoke")
	if not veh.is_auto():
		veh.world.send_msg(veh.team, "info", "%s popped smoke - missile inbound!" % veh.display_name(), veh.position)
	VehicleBrain.on_threat(veh, from)


## It has smoke dischargers with a salvo left in them.
static func has_smoke(veh: Vehicle) -> bool:
	return int(veh.vdef.get("armor", 0)) >= 1 and not veh.is_air() and veh.smoke_left > 0


## The player's call: smoke now, between it and the nearest threat it can see
## (or the way the turret points). A few seconds after the last salvo at least.
static func pop_smoke(veh: Vehicle) -> bool:
	if not veh.srv or veh.gone or not has_smoke(veh) or veh.world.time - veh.smoke_t < 4.0:
		return false
	var th: Entity = VehicleBrain._threat_near(veh, 150.0)
	if th == null and veh._target_ok():
		th = veh.target
	var to := Defs.flat(th.position - veh.position).normalized() if th else Defs.dir_of(veh.rotation.y + veh.turret_yaw)
	veh.smoke_cd = maxf(veh.smoke_cd, veh.world.time + 6.0)
	discharge(veh, to)
	veh.world.stat("veh_smoke_ordered")
	return true


## Fire a salvo from the dischargers: a wall of smoke 11-16 m out that way.
static func discharge(veh: Vehicle, to: Vector3) -> void:
	veh.smoke_left -= 1
	veh.smoke_t = veh.world.time
	veh.world.push_props(veh, {"smoke": veh.smoke_left})
	var top := veh.position + Vector3(0, float(veh.vdef.get("gun_h", 2.0)) + 0.3, 0)
	for i in 4:
		var dir := to.rotated(Vector3.UP, (i - 1.5) * 0.32)
		var land := veh.position + dir * veh.world.rng.randf_range(11.0, 16.0)
		veh.world.spawn("projectile", {"ptype": ProjectileKind.SMOKE, "team": veh.team, "pos": top, "vel": veh.world.combat.ballistic_vel(top, land), "thrower": veh.eid, "fuse": 0.0})
	veh.world.fx_event([Fx.SOUND, "launch", veh.position])


static func take_damage(veh: Vehicle, amount: float, _src: Variant) -> void:
	if veh.gone or not veh.srv or veh.hp <= 0.0:
		return
	if _src == null or (_src is Entity and is_instance_valid(_src) and _src.team != veh.team):
		veh.fired_on_t = veh.world.time
	if veh.world.battle:
		veh.world.battle.vehicle_hit(veh, amount, _src)
	if amount > 0.0 and _src is Node3D and is_instance_valid(_src):
		veh.world.fx_event([Fx.UNIT_HIT, veh.eid, (veh.position - _src.global_position).normalized(), clampf(amount / 250.0, 0.01, 1.0)])
		veh.world.stat("vehicle_hit_reaction")
	if OS.has_environment("FL_DEBUG_DMG"):
		print("DMG %s hp=%.0f -%.1f from %s t=%.1f" % [veh.vkind, veh.hp, amount, _src.display_name() if _src else "?", veh.world.time])
	veh.hp -= amount
	if veh.hp > 0.0 and not veh.on_fire and amount > 0.0:
		veh.fire.maybe_catch(amount)
	if veh.world.time > veh.alert_t and not veh.is_auto() and amount > 50.0:
		veh.alert_t = veh.world.time + 20.0
		veh.world.send_msg(veh.team, "alert", "%s under fire at %s!" % [veh.display_name(), Defs.grid_ref(veh.position)], veh.position)
	if veh.hp <= 0.0:
		veh.knockout.destroyed()
