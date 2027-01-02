class_name MissionScript
extends RefCounted
## One mission's content (see Missions): who is where, what the objectives are
## and what happens as they're met. setup() builds it, drive() plays the
## players' side when nobody commands it; the helpers below are shared by
## every mission.

var ctx := {}  # the mission's own state: its places and units
var _staged := {}  # (autopilot) squad / vehicle -> [the stage it was last ordered for, when]
var _now := 0.0  # world time, for the above
var _scene := {}  # the film showing (MissionScene): {"n", "t", "shots", "title", "seat"}
var _light: Array = []  # [the mood the light turns to, when it starts to, when it has]


## Places the forces and sets the objectives.
func setup(_d: MissionDirector) -> void:
	pass


## Gives the players' force its orders when nobody is commanding it (tests,
## or everyone has left): roughly what a player would do.
func drive(_d: MissionDirector) -> void:
	pass


## Every tick, whoever commands: what the mission watches for that no
## objective does.
func tick(_d: MissionDirector) -> void:
	pass


## What the players' games need of this mission beyond its objectives: its
## film and its light.
func info(_d: MissionDirector) -> Dictionary:
	var out := {}
	if not _scene.is_empty():
		out["scene"] = _scene
	if not _light.is_empty():
		out["light"] = _light
	return out


## Shows every player a scene. Each shot is {"secs", "path" (a CameraPath, its
## x and z measured from the shot's subject), and "on" (a vehicle's id) or "at"
## (a place); "up" (from the ground, or with "air" from the aircraft), "fov"}. Or it goes with a round (RoundRide): {"secs",
## "round" (the tank that fires it) or "missile" (the vehicle that launches a
## real one), "into" (what it's for), "at" (where that is), "lead" (when it's
## fired), "fly" (how long a tank's round is shown in the air)}. `seat`: the vehicle its player is at the controls
## of when it's over.
func scene(d: MissionDirector, shots: Array, title := [], seat := 0) -> void:
	_scene = {"n": int(_scene.get("n", 0)) + 1, "t": d.world.time, "shots": shots, "title": title, "seat": seat}
	d.dirty = true


## The light goes from the battle's own to `mood` over the next `secs` seconds.
func turn_light(d: MissionDirector, mood: String, secs: float) -> void:
	_light = [mood, d.world.time, d.world.time + secs]
	d.dirty = true


func _active(d: MissionDirector, id: String) -> bool:
	var o := d.obj(id)
	return not o.is_empty() and int(o.state) == MissionDirector.ACTIVE


func _done(d: MissionDirector, id: String) -> bool:
	var o := d.obj(id)
	return not o.is_empty() and int(o.state) == MissionDirector.DONE


## The point of a list nearest p (that passes ok, if given).
func _nearest(pts: Array, p: Vector3, ok := Callable()) -> Vector3:
	var best := Vector3.INF
	var bd := 1e9
	for q: Variant in pts:
		if ok.is_valid() and not ok.call(q):
			continue
		var dd := Defs.flat(q - p).length()
		if dd < bd:
			bd = dd
			best = q
	return best


## The river bridge furthest towards one end of the map (zs = 1: the south,
## the Coalition's end; -1: the north), leaving out the one in the middle.
func _lane_bridge(f: Dictionary, zs: float) -> Dictionary:
	var best: Dictionary = f.bridges[0] if not f.bridges.is_empty() else {}
	var bs := -1e9
	for b: Variant in f.bridges:
		var c: Vector3 = b.c
		var score := c.z * zs - (0.0 if absf(c.z) > 60.0 else 1000.0)
		if score > bs:
			bs = score
			best = b
	return best


## The houses (their floors) near a point, nearest first; whole ones only
## (a roof still on) if roofed.
func _houses(w: World, c: Vector3, r: float, roofed := true) -> Array:
	var roofs := {}
	if roofed:
		for st in w.structures:
			if st.skind == StructureKind.ROOF and Defs.flat(st.position - c).length() < r + 2.0:
				roofs[Vector2i(roundi(st.position.x * 4.0), roundi(st.position.z * 4.0))] = true
	var out := []
	for st in w.structures:
		if st.skind == StructureKind.FLOOR and Defs.flat(st.position - c).length() < r:
			if roofed and not roofs.has(Vector2i(roundi(st.position.x * 4.0), roundi(st.position.z * 4.0))):
				continue
			out.append(st)
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return Defs.flat(a.position - c).length() < Defs.flat(b.position - c).length())
	return out


## The map road that passes nearest p (other than one to leave out).
func _road_near(w: World, p: Vector3, skip := PackedVector3Array()) -> PackedVector3Array:
	var best := PackedVector3Array()
	var bd := 1e9
	for pl: Variant in w.roads[2]:
		if not skip.is_empty() and pl == skip:
			continue
		for q in (pl as PackedVector3Array):
			var dd := Defs.flat(q - p).length()
			if dd < bd:
				bd = dd
				best = pl
	return best


## Points every step metres along a polyline, from its start.
func _resample(pl: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	if pl.is_empty():
		return out
	out.append(pl[0])
	var carry := 0.0
	for i in pl.size() - 1:
		var a := pl[i]
		var b := pl[i + 1]
		var seg := Defs.flat(b - a).length()
		var t := step - carry
		while t <= seg:
			out.append(a.lerp(b, t / maxf(seg, 0.001)))
			t += step
		carry = seg - (t - step)
	if Defs.flat(out[out.size() - 1] - pl[pl.size() - 1]).length() > step * 0.4:
		out.append(pl[pl.size() - 1])
	return out


func _walk(d: MissionDirector, p: Vector3) -> Vector3:
	return d.world.nav.nearest_walkable(p)


## Squads of the players' force that can take an order (not all riding).
func _my_squads(d: MissionDirector) -> Array:
	var out := []
	for sq: Variant in d.world.squads.values():
		if sq.team != d.side or not (sq.owner in d.owners):
			continue
		var up := false
		for m: Variant in sq.alive_members():
			if m.riding == null:
				up = true
		if up:
			out.append(sq)
	return out


## (autopilot) Orders a squad or vehicle once per stage: a fresh order every
## few seconds would keep restarting its plans. Once a stage has gone on a
## while it orders them again (a squad that went firm, or ran, gets going).
func _once(key: String, stage: String, again := 45.0) -> bool:
	var was: Array = _staged.get(key, ["", 0.0])
	if was[0] == stage and (again <= 0.0 or _now - float(was[1]) < again):
		return false
	_staged[key] = [stage, _now]
	return true


## (autopilot) Calls in support where a player would, once it's ready.
func _call(d: MissionDirector, kind: String, pos: Vector3) -> void:
	if kind in d.support and d.world.rules.support_left(d.side, kind) <= 0.0:
		d.world.rules.call_support(d.owners[0], d.side, kind, pos)


func _live(v: Variant) -> bool:
	return is_instance_valid(v) and not v.gone and v.hp > 0.0


## The enemy's support, called in by the mission (it has no commander to).
func _enemy_support(d: MissionDirector, kind: String, pos: Vector3) -> void:
	d.world.rules.support_ready[d.foe][kind] = 0.0
	for fb: Variant in d.feat.fobs:
		if fb.team == d.foe:
			fb.supply = maxf(fb.supply, 400.0)
	d.world.rules.call_support(d.ai_owner(d.foe), d.foe, kind, pos)


## Off-map support for the players: on call now, paid from this much supply.
func _support(d: MissionDirector, kinds: Array, supply: float) -> void:
	d.support = kinds
	for k: Variant in kinds:
		d.world.rules.support_ready[d.side][k] = 0.0
	for fb: Variant in d.feat.fobs:
		if fb.team == d.side:
			fb.supply = supply
			fb.net_dirty = true
			break
