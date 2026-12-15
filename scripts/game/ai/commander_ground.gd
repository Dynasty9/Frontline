class_name CommanderGround
extends RefCounted
## The AI commander's hold on the ground between the bases: it answers an
## attack's call for help, sends squads to take and hold the towns (they're
## supply), and puts spare squads out at the villages and woods between the
## fronts to lie in wait. Everything here is orders through the commander's
## command net (CommanderAI._cmd).

var ai: CommanderAI
var world: World
var team := 0
var _helped := {}  # plan -> when we last answered its call for help
var _outpost_t := 0.0
var _town_t := 0.0


## Our squads out at outposts (the places they hold, with the towns sent to),
## and how many squads are idle with no plan.
class _Posts:
	var held := []
	var idle := 0


func _init(commander: CommanderAI) -> void:
	ai = commander
	world = commander.world
	team = commander.team


## A planned attack that has gone firm against a stronger enemy calls for
## help, and the company answers: fire onto the position (if our own men are
## clear of it), and the nearest uncommitted squads go and join the attack.
func reinforce(fighters: Array) -> void:
	if not ai.reinforces:
		return
	var t := world.time
	var plans := []
	for sq: Variant in fighters:
		if sq.plan != null and not sq.plan.done and sq.plan.phase == "fix" and not sq.plan in plans:
			plans.append(sq.plan)
	for p: Variant in plans:
		var key: int = p.get_instance_id()
		if t < float(_helped.get(key, -1e9)) + 40.0:
			continue
		_helped[key] = t
		_fire_for(p)
		_send_help(fighters, p, t)
	if _helped.size() > 32:
		_helped.clear()


## Fire onto the position an attack is held up by, if our own men are clear of it.
func _fire_for(p: Variant) -> void:
	var tgt: Vector3 = p.fire_at
	var clear := true
	for o in world.soldiers_near(tgt, 22.0):
		if o.team == team and o.life == Soldier.Life.ALIVE:
			clear = false
			break
	if clear:
		var kind := ai._support_kind()
		if kind != "":
			ai._cmd({"t": "support", "kind": kind, "pos": tgt, "dir": p.axis})


## Up to two of the nearest uncommitted squads join an attack that's held up.
func _send_help(fighters: Array, p: Variant, t: float) -> void:
	var sent := []
	for sq: Variant in ai._by_distance(fighters, p.objective):
		if sent.size() >= 2 or Defs.flat(sq.centroid() - p.objective).length() > 220.0:
			break
		if sq.plan != null or not ai.roles.get(sq.sid, {}).get("role", "idle") in ["idle", "attack"]:
			continue
		ai.roles[sq.sid] = {"role": "attack", "t": t}
		p.join(sq)
		sent.append(sq.sid)
	if not sent.is_empty():
		ai._radio({"t": "assault", "squads": sent, "pos": p.objective})


## Spare squads go forward to hold the villages, the town and the woods
## between our front and theirs, lying in wait - so the fighting is over the
## ground in between, not a march on the enemy's base.
func outposts(fighters: Array) -> void:
	var t := world.time
	if t < _outpost_t or world.key_points.is_empty():
		return
	_outpost_t = t + ai.outpost_gap
	var front := ai._front_fob()
	if front == null:
		return
	var ed := ai._enemy_dir()
	var posts := _relieve_posts(fighters, t)
	var wave := (3 if t < 600.0 else 4) + ai.wave_add
	var want := clampi(posts.idle - wave, 0, 1 + world.rules.fobs(team).size() / 2)
	if posts.held.is_empty() and posts.idle >= 2 and t > 90.0:
		want = maxi(want, 1)
	if posts.held.size() >= want:
		return
	var best := _outpost_spot(front, ed, posts.held)
	if best.is_empty():
		return
	for sq: Variant in ai._by_distance(fighters, best.pos):
		var role2 := String(ai.roles.get(sq.sid, {}).get("role", "idle"))
		if role2 != "idle" or sq.plan != null or sq.drill != "" or sq.alive_members().size() < 2:
			continue
		ai.roles[sq.sid] = {"role": "outpost", "t": t, "pos": best.pos}
		ai._cmd({"t": "defend", "squads": [sq.sid], "pos": world.nav.nearest_walkable(best.pos), "face": ed})
		world.stat("ai_outpost_%s" % best.kind)
		break


## Squads at outposts that have been there a while, or been knocked about,
## come back; the places the rest hold (and the towns), and the idle count.
func _relieve_posts(fighters: Array, t: float) -> _Posts:
	var posts := _Posts.new()
	for sq: Variant in fighters:
		var r: Dictionary = ai.roles.get(sq.sid, {})
		var role := String(r.get("role", "idle"))
		if role == "outpost":
			# relieved when it's been there a while, or it's been knocked about
			if t - float(r.t) > 300.0 or sq.alive_members().size() * 2 < sq.members.size() or sq.drill in [SquadDrill.ROUT, SquadDrill.WITHDRAW]:
				ai.roles[sq.sid] = {"role": "idle", "t": t}
			else:
				posts.held.append(r.pos)
		elif role == "town":
			posts.held.append(r.pos)
		elif role == "idle" and sq.plan == null:
			posts.idle += 1
	return posts


## The key point to hold next: ahead of our front FOB (not too far), off
## to neither side, not already held nor under their base; towns before
## villages before woods. Empty if none.
func _outpost_spot(front: Structure, ed: Vector3, held: Array) -> Dictionary:
	var best: Dictionary = {}
	var bs := -1e9
	for kp: Variant in world.key_points:
		var p: Vector3 = kp.pos
		var ahead := Defs.flat(p - front.position).dot(ed)
		if ahead < 25.0 or ahead > 190.0:
			continue
		var taken := false
		for h: Variant in held:
			if Defs.flat(h - p).length() < 40.0:
				taken = true
		for f: Variant in world.rules.fobs(1 - team):
			if Defs.flat(f.position - p).length() < 90.0:
				taken = true  # right under their base
		if taken:
			continue
		var side := absf(Defs.flat(p - front.position).dot(ed.cross(Vector3.UP)))
		var s := -ahead * 0.5 - side * 0.3 + float({"town": 40.0, "village": 30.0, "woods": 10.0}.get(kp.kind, 0.0))
		if s > bs:
			bs = s
			best = kp
	return best


## Towns and villages are supply: squads go out to take the ones within reach
## of our lines that nobody holds (or the enemy does) - the near villages
## first - stay a while to hold them, and go back to throw the enemy out of
## one of ours he's moving into.
func towns(fighters: Array) -> void:
	var t := world.time
	var all: Array = world.rules.towns()
	if t < _town_t or all.is_empty():
		return
	_town_t = t + ai.town_gap
	var on := _town_squads(fighters, t)
	var busy := 0
	for sqs: Array in on.values():
		busy += sqs.size()
	var best := _town_target(all, on)
	if best == null or (busy >= 1 + fighters.size() / 3 and best.team != team):
		return
	var enemy := 1 - team
	for sq: Variant in ai._by_distance(fighters, best.zone_c):
		var role := String(ai.roles.get(sq.sid, {}).get("role", "idle"))
		if not role in ["idle", "outpost"] or sq.plan != null or sq.drill != "" or sq.alive_members().size() < 2:
			continue
		ai.roles[sq.sid] = {"role": "town", "t": t, "town": best.eid, "pos": best.zone_c}
		var face := Defs.flat(best.zone_c - sq.centroid()).normalized()
		ai._cmd({"t": "assault" if best.team == enemy else "defend", "squads": [sq.sid], "pos": world.nav.nearest_walkable(best.zone_c), "face": face if face.length() > 0.5 else ai._enemy_dir()})
		world.stat("ai_town_" + ("defend" if best.team == team else ("retake" if best.team == enemy else "take")))
		break


## The squads out at towns, by town (eid -> squads), once those done there
## are called back: the town lost to us, the squad knocked about, held a
## good while and quiet, or not getting in.
func _town_squads(fighters: Array, t: float) -> Dictionary:
	var on := {}  # town eid -> squads sent to it
	for sq: Variant in fighters:
		var r: Dictionary = ai.roles.get(sq.sid, {})
		if String(r.get("role", "")) != "town":
			continue
		var tn := world.entity(int(r.town)) as Structure
		var done: bool = tn == null or sq.alive_members().size() * 2 < sq.members.size() or sq.drill in [SquadDrill.ROUT, SquadDrill.WITHDRAW]
		if not done and tn.team == team:
			if not r.has("held"):
				r["held"] = t
			# held a good while and quiet: back to the company
			done = tn.cap_team < 0 and t - float(r.held) > 180.0
		elif not done:
			done = t - float(r.t) > 300.0  # it isn't getting in: give it up for now
		if done:
			ai.roles[sq.sid] = {"role": "idle", "t": t}
			continue
		if not on.has(tn.eid):
			on[tn.eid] = []
		on[tn.eid].append(sq)
	return on


## The town to send a squad to next: one nobody holds or the enemy does,
## nearest our lines, or one of ours the enemy's taking. Null if none.
func _town_target(all: Array, on: Dictionary) -> Structure:
	var enemy := 1 - team
	var best: Structure = null
	var bs := -1e9
	for tn: Variant in all:
		var ours: bool = tn.team == team
		var threatened: bool = ours and tn.cap_team == enemy and tn.cap_prog > 0.0
		if ours and not threatened:
			continue
		if (on.get(tn.eid, []) as Array).size() >= (2 if tn.team == enemy else 1):
			continue
		var d := ai._dist_from(team, tn.zone_c)
		var de := ai._dist_from(enemy, tn.zone_c)
		if de < 90.0 or (d > 340.0 and not ours):
			continue  # right under their base, or a long way past our own
		var s := -d + (150.0 if threatened else 0.0) + (60.0 if tn.variant == 1 else 0.0) - (40.0 if tn.team == enemy else 0.0)
		if d > de + 60.0:
			s -= 150.0  # nearer theirs than ours
		if s > bs:
			bs = s
			best = tn
	return best
