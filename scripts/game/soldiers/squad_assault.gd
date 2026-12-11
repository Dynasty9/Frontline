class_name SquadAssault
extends RefCounted
## A squad ordered to assault closes in by fire and movement: one fire team
## dashes to the next cover while the other keeps the enemy's heads down, and
## they swap. Squad.order_assault starts it; assault_tick keeps it going every
## half second; next_bound picks each rush.


static func next_bound(sq: Squad, leg_max := 14.0) -> void:
	var mems := []
	for m in sq.members:
		if m.can_take_orders() and not m.detached:
			mems.append(m)
	if mems.is_empty():
		return
	var c := sq.centroid()
	var to := Defs.flat(sq.order_pos - c)
	var leg := minf(to.length(), leg_max)
	var dest := c + to.normalized() * leg if to.length() > 0.5 else sq.order_pos
	var group := []
	for i in mems.size():
		if mems.size() <= 2 or i % 2 == sq.bound_team:
			group.append(mems[i])
	var slots := sq._assign(sq.formation(dest, sq.facing, group.size()), group)
	for i in group.size():
		group[i].cmd_move(slots[i], 1, sq.facing)
	sq.bound_team = 1 - sq.bound_team
	sq.bound_t = sq.world.time + 12.0
	if group.size() > 0 and mems.size() > 2 and sq.world.rng.randf() < 0.35:
		group[0].say(sq._pick(Barks.BOUND), false)


## Fire and movement: in contact the squad keeps closing in short rushes, one
## fire team dashing to the next cover while the other keeps the enemy's heads
## down. It only goes to ground when it's pinned or badly cut up.
static func assault_tick(sq: Squad) -> void:
	if sq.order != SquadOrder.ASSAULT:
		return
	if sq.plan != null:
		sq.plan.tick()
		return
	var alive := sq.alive_members()
	if alive.is_empty():
		return
	var contact := sq.in_combat()
	if contact:
		sq.contact_t = sq.world.time
	var supp := 0.0
	for m in alive:
		supp += m.supp_value()
	supp /= alive.size()
	if contact and (supp > 55.0 or alive.size() * 2 < sq.members.size()):
		# pinned or bleeding: hold here, return fire, wait for support
		if sq.world.time > sq.bound_t:
			sq.bound_t = sq.world.time + 5.0
			if sq.world.rng.randf() < 0.3:
				alive[0].say(sq._pick(Barks.SQUAD_PINNED), true)
		return
	var c := sq.centroid()
	if Defs.flat(sq.order_pos - c).length() < 7.0:
		sq.order_defend(sq.order_pos, sq.facing)
		return
	var moving := false
	for m in alive:
		if not m.detached and m.goal_kind == MoveGoal.SLOT and m.is_moving():
			moving = true
			break
	if moving and sq.world.time < sq.bound_t:
		return
	if contact:
		# the covering team lays down fire on what we know while the others rush
		sq.cover_fire_pos = sq.order_pos
		var near: Dictionary = sq._nearest_threat(c, 90.0)
		if not near.is_empty():
			sq.cover_fire_pos = near.pos
		sq.cover_fire_until = sq.world.time + 6.0
	next_bound(sq, 9.0 if contact else 14.0)
