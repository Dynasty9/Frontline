class_name SquadCare
extends RefCounted
## The squad looking after its own, every half second (Squad.tick): someone
## runs for a man who's down while the others cover him (SoldierCasualtyCare
## does the running and dragging), its medic sees to the walking wounded, and
## a routed squad's men give themselves up (SoldierCaptivity).


static func rescue_tick(sq: Squad) -> void:
	for w in sq.members:
		if w.life != Soldier.Life.DOWNED or not w.carried_by.is_empty():
			continue
		if w.rescue_claimed and not w.rescue_claimed.gone and w.rescue_claimed.life == Soldier.Life.ALIVE and w.rescue_claimed.task == SoldierTask.RESCUE and w.rescue_claimed.task_ent == w:
			_keep_covering(sq, w)
			continue
		w.rescue_claimed = null
		var cands := _willing(sq, w)
		if cands.is_empty():
			continue
		var danger := sq._nearest_threat(w.position, 55.0)
		if not danger.is_empty():
			var newly := sq.cover_fire_until < sq.world.time
			sq.cover_fire_until = sq.world.time + 7.0
			sq.cover_fire_pos = danger.pos
			if newly:
				cands[0].say(sq._pick(Barks.COVER_FIRE), true)
				for m in sq.alive_members():
					m.next_cover_eval = sq.world.time + 2.0
			if not sq.smoked.has(w.eid) or sq.world.time - float(sq.smoked[w.eid]) > 30.0:
				_smoke_screen(sq, w, danger, cands)
				if cands.is_empty():
					continue
			if newly:
				continue  # give the covering fire a moment before running out
		var rescuer := _rescuer(cands, w, danger)
		SoldierCasualtyCare.start_rescue(rescuer, w)
		if not danger.is_empty():
			sq.world.remember(sq.team, Personality.M_RESCUE, rescuer, w.sname)
		cands.erase(rescuer)
		if not danger.is_empty() and not cands.is_empty():
			_send_escort(cands, w, rescuer)


## Someone's already on his way to `w`: the rest keep the enemy's heads down
## while he gets there.
static func _keep_covering(sq: Squad, w: Soldier) -> void:
	if sq.cover_fire_until < sq.world.time + 1.0:
		var d2 := sq._nearest_threat(w.position, 55.0)
		if not d2.is_empty():
			sq.cover_fire_until = sq.world.time + 3.0
			sq.cover_fire_pos = d2.pos


## The men near enough and free enough to run out for `w`, and willing to
## under the fire they're under.
static func _willing(sq: Squad, w: Soldier) -> Array:
	var cands := []
	for m in sq.alive_members():
		# how much fire a man will run out through for a wounded friend is
		# his own: more if he cares and dares, less if he doesn't
		if m == w or m.is_bearer() or m.suppression > 78.0 + 10.0 * (m.drive + m.heart) + (15.0 if m.buddy_id == w.eid else 0.0) or not (m.task == "" or m.task == SoldierTask.ESCORT or m.task == SoldierTask.BUILD):
			continue
		if Defs.flat(m.position - w.position).length() > 55.0:
			continue
		cands.append(m)
	return cands


## The nearest of `cands` with a smoke grenade throws it between `w` and the
## `danger` (and is taken off `cands`).
static func _smoke_screen(sq: Squad, w: Soldier, danger: Dictionary, cands: Array) -> void:
	var thrower: Soldier = null
	var td := 35.0
	for m: Variant in cands:
		var d: float = Defs.flat(m.position - w.position).length()
		if m.smokes > 0 and d < td:
			td = d
			thrower = m
	if thrower:
		sq.smoked[w.eid] = sq.world.time
		var to_enemy := Defs.flat(danger.pos - w.position)
		var sp: Vector3 = w.position + to_enemy.normalized() * minf(5.0, to_enemy.length() * 0.4)
		thrower.cmd_throw(sp, "smoke")
		cands.erase(thrower)


## Who runs out for `w`: a medic close by, else the nearest willing man -
## under fire a few metres further off, the one who cares is up first.
static func _rescuer(cands: Array, w: Soldier, danger: Dictionary) -> Soldier:
	for m: Variant in cands:
		if m.udef.get("medic", false) and Defs.flat(m.position - w.position).length() < 45.0:
			return m
	var rescuer: Soldier = null
	var bd := 1e9
	for m: Variant in cands:
		var d: float = Defs.flat(m.position - w.position).length()
		if not danger.is_empty():
			d -= 6.0 * (m.heart + 0.5 * m.drive)
		if m.buddy_id == w.eid:
			d -= 12.0  # his mate: he's up and running before anyone else
		if d < bd:
			bd = d
			rescuer = m
	return rescuer


## Under fire, the nearest idle man of `cands` goes out with the `rescuer`.
static func _send_escort(cands: Array, w: Soldier, rescuer: Soldier) -> void:
	var esc: Soldier = null
	var ed := 1e9
	for m: Variant in cands:
		if m.task != "":
			continue
		var d: float = Defs.flat(m.position - rescuer.position).length()
		if d < ed:
			ed = d
			esc = m
	if esc:
		SoldierCasualtyCare.start_escort(esc, w, rescuer)


static func surrender_tick(sq: Squad) -> void:
	var alive := sq.alive_members()
	if alive.size() != 1 or sq.members.size() < 2:
		return
	var s: Soldier = alive[0]
	# a steady man holds on longer alone; a nervous one sooner puts his hands up
	if s.task != "" or s.suppression < 45.0 + 20.0 * s.nerve_now() or s.is_bearer():
		return
	for o in sq.world.soldiers_near(s.position, 25.0):
		if o != s and o.team == sq.team and o.life == Soldier.Life.ALIVE:
			return
	var enemy_close := false
	for o in sq.world.soldiers_near(s.position, 40.0):
		if o.team != sq.team and o.team >= 0 and o.life == Soldier.Life.ALIVE:
			enemy_close = true
			break
	if not enemy_close:
		return
	if sq.world.rng.randf() < 0.035 * clampf(1.0 - 0.6 * s.nerve_now() - 0.3 * s.disc, 0.25, 2.0):
		SoldierCaptivity.surrender(s)


static func medic_tick(sq: Squad) -> void:
	if sq.in_combat():
		return
	for medic in sq.alive_members():
		if not medic.udef.get("medic", false) or medic.task != "":
			continue
		for m in sq.alive_members():
			if m != medic and m.hp < m.max_hp * 0.7 and m.task == "":
				SoldierCasualtyCare.start_heal(medic, m)
				return
