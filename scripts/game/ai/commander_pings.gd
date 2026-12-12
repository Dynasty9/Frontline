class_name CommanderPings
extends RefCounted
## An AI commander fighting beside human commanders answers their pings,
## sending free squads where they point and saying so on the net, and gives
## the squads back to the company after a while. Everything here is orders
## through the commander's command net (CommanderAI._cmd).

const PING_ANSWER := ["attack", "enemy", "defend", "help"]

var ai: CommanderAI
var world: World
var team := 0
var _ping_t := -99.0  # when it last answered a ping


func _init(commander: CommanderAI) -> void:
	ai = commander
	world = commander.world
	team = commander.team


## An AI ally fighting beside human commanders answers their pings: "attack
## here" (or an enemy marked) gets up to two of its free squads sent in, with a
## deliberate attack if there are two; "defend here" gets them dug in there;
## "need support" sends them to the one asking. It says so on the net - or that
## it has nobody free. Squads it sends keep that task a few minutes (role
## "ping"), then go back to the company.
func answer(from: int, kind: String, pos: Vector3) -> void:
	if not kind in PING_ANSWER or world.winner >= 0 or world.time - _ping_t < 12.0:
		return
	_ping_t = world.time
	var free := []
	for sq: Variant in ai._by_distance(ai._my_squads(), pos):
		if free.size() >= 2 or Defs.flat(sq.centroid() - pos).length() > 380.0:
			break
		var role := String(ai.roles.get(sq.sid, {}).get("role", "idle"))
		if role in ["idle", "attack", "outpost", "town"] and sq.plan == null and sq.drill == "" and sq.ambush_plan == null \
				and sq.alive_members().size() >= 3 and not ai._is_engineer_squad(sq) and not sq.kind in ["crew", "r_crew"]:
			free.append(sq)
	var hq := "Six" if team == 0 else "Command"
	if free.is_empty():
		world.send_msg_to(from, "radio", "%s: nobody free to send to %s right now." % [hq, Defs.grid_ref(pos)])
		world.stat("ai_ping_unanswered")
		return
	var ids := []
	for sq: Variant in free:
		ai.roles[sq.sid] = {"role": "ping", "t": world.time, "pos": pos, "kind": kind}
		ids.append(sq.sid)
	var face := Defs.flat(pos - ai._centroid(free)).normalized()
	if face.length() < 0.5:
		face = ai._enemy_dir()
	var at := world.nav.nearest_walkable(pos)
	if kind in ["attack", "enemy"]:
		ai._cmd({"t": "assault", "squads": ids, "pos": at, "face": face})
	elif kind == "defend":
		ai._cmd({"t": "defend", "squads": ids, "pos": at, "face": ai._enemy_dir()})
	else:
		ai._cmd({"t": "assault", "squads": ids, "pos": world.nav.nearest_walkable(pos - face * 12.0), "face": face})
	var names := []
	for id: Variant in ids:
		names.append(Squad.callsign_of(team, int(id)))
	var what := {"attack": "attacking", "enemy": "going after them at", "defend": "digging in at", "help": "on the way to you at"}
	world.send_msg(team, "radio", "%s: %s %s %s." % [hq, ", ".join(names), what[kind], Defs.grid_ref(pos)], pos)
	world.stat("ai_ping_" + kind)


## Squads sent to a ping go back to the company after a while, or once they've
## been knocked about.
func release_squads() -> void:
	var t := world.time
	for sid: Variant in ai.roles.keys():
		var r: Dictionary = ai.roles[sid]
		if String(r.get("role", "")) != "ping":
			continue
		var sq: Squad = world.squads.get(sid)
		var stay := 240.0 if String(r.get("kind", "")) == "defend" else 150.0
		if sq == null or t - float(r.t) > stay or sq.alive_members().size() * 2 < sq.members.size():
			ai.roles[sid] = {"role": "idle", "t": t}
