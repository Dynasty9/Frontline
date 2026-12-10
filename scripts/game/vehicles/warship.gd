class_name Warship
extends RefCounted
## The big ships' own weapons and ways, beside what every boat does
## (Vehicle._boat_drive, the guns it shares with the army's vehicles):
##   - torpedoes, from a torpedo boat's or a cruiser's tubes: the crew wait
##     for a hull in reach, work out where she'll be when a torpedo gets
##     there, and fire a spread of two at that point (_launch_tick); each
##     runs out on its gyro, wakes its seeker near the end of its set run and
##     homes on what it hears (Projectile._torpedo); a hit bursts under her
##     keel and breaks her back (torpedo_hit);
##   - a gun battery that bombards the shore (vdef "art", Vehicle._arty_tick:
##     a ship fires on the move, unlike a howitzer), its salvo coming from
##     each turret in turn (vdef art.mounts), and a battleship's turrets all
##     training round together on the one bearing (lay_turrets);
##   - a hull far longer than a shell burst: what a blast does to her depends
##     on how close it came to her side, not to her middle (blast_dist);
##   - lying off her own dock she's rearmed and patched up (_dock_tick), as a
##     warship is alongside her base.

## A heavyweight torpedo's speed (m/s: about 47 knots), how far down it runs,
## how far it can go, and the reach the crew fire it at: inside about two
## thirds of its run, so it still has fuel to chase a target that turns.
const TORPEDO_SPEED := 24.0
const TORPEDO_DEPTH := 2.2
const TORPEDO_RANGE := 560.0
const TORPEDO_REACH := 360.0
const TORPEDO_MIN := 35.0  # (closer, it can't arm and settle before it's there)
## What a torpedo does to the hull it strikes. Not a hole in her side but a
## burst under her keel: the gas bubble lifts her and drops her, and she
## breaks her back. A torpedo boat or a patrol ship goes down to one; a
## cruiser takes three; a battleship, behind her bulges, five or six.
const TORPEDO_DMG := 1700.0
## How far either side of a torpedo's run the crew want it clear of their own boats.
const FRIEND_CLEAR := 12.0
## How close to her own dock she has to lie to be served from it (m from its front).
const DOCK_REACH := 60.0


## (host) Each tick, for a boat with tubes or a gun battery.
static func tick(v: Vehicle, _dt: float) -> void:
	if v.torp_left > 0 and v.world.time >= v.torp_t:
		_launch_tick(v)
	if v.world.time >= float(v.bt_cd.get("dock", 0.0)):
		v.bt_cd["dock"] = v.world.time + 3.0
		_dock_tick(v)


## The torpedo officer: a target in reach and in the open water, a solution,
## and the tubes on that side fired.
static func _launch_tick(v: Vehicle) -> void:
	var w := v.world
	v.torp_t = w.time + 1.0  # (he looks again in a second)
	var best: Vehicle = null
	var aim := Vector3.INF
	var bd := TORPEDO_REACH
	for e: Entity in w.units_near(v.position, TORPEDO_REACH):
		if not e is Vehicle:
			continue
		var t := e as Vehicle
		if t.gone or t.team == v.team or t.team < 0 or not t.is_boat() or not t.visible_to_team(v.team):
			continue
		var d := Defs.flat(t.position - v.position).length()
		if d < TORPEDO_MIN or d >= bd:
			continue
		var at := intercept(v.position, t)
		if at == Vector3.INF or not w.nav.boat_line(v.position, at) or _friend_in_way(v, at):
			continue
		bd = d
		best = t
		aim = at
	if best == null:
		return
	var n := mini(v.torp_left, int((v.vdef.torpedo as Array)[2]) if (v.vdef.torpedo as Array).size() > 2 else 2)
	var to := Defs.flat(aim - v.position)
	var side := signf(Defs.dir_of(v.rotation.y).cross(to).y)
	if side == 0.0:
		side = 1.0
	var hs: Vector3 = v.vdef.size
	var fwd := Defs.dir_of(v.rotation.y)
	var right := Vector3.UP.cross(fwd) * -1.0  # (the boat's starboard)
	for i in n:
		# a spread: the fish fanned a few degrees apart, so a target that sees
		# them coming and turns still runs into one of them
		var spread := (float(i) - (n - 1) * 0.5) * deg_to_rad(4.0)
		var dir := to.normalized().rotated(Vector3.UP, spread)
		var from := v.position + right * -side * (hs.x * 0.42) + fwd * (float(i) - (n - 1) * 0.5) * 1.6 + Vector3(0, float(v.vdef.get("tube_h", 1.6)), 0)
		var run_to := v.position + dir * to.length()
		v.world.spawn("projectile", {"ptype": ProjectileKind.TORPEDO, "team": v.team, "pos": from, "origin": from, "target": run_to,
			"vel": dir * 9.0 + Vector3(0, -1.5, 0), "thrower": v.eid, "tgt": best.eid})
		w.fx_event([Fx.SOUND, "thud", from])
	v.torp_left -= n
	v.torp_t = w.time + float((v.vdef.torpedo as Array)[1])
	v.last_fire_t = w.time
	for i in n:
		w.stat("torpedo_away")
	w.send_msg(best.team, "alert", "Torpedoes in the water! %s at %s." % [best.display_name(), Defs.grid_ref(best.position)], best.position)


## Where a torpedo fired now from `from` meets `t` if she holds her course
## and speed (the lead the crew lay off), or INF past its reach.
static func intercept(from: Vector3, t: Vehicle) -> Vector3:
	var rel := Defs.flat(t.position - from)
	var tv := Defs.flat(t.velocity)
	var s := TORPEDO_SPEED * 0.92  # (it takes a moment to get up to speed)
	# |rel + tv * T| = s * T
	var a := tv.length_squared() - s * s
	var b := 2.0 * rel.dot(tv)
	var c := rel.length_squared()
	var tt := 0.0
	if absf(a) < 0.001:
		tt = -c / b if absf(b) > 0.001 else -1.0
	else:
		var disc := b * b - 4.0 * a * c
		if disc < 0.0:
			return Vector3.INF
		var r1 := (-b - sqrt(disc)) / (2.0 * a)
		var r2 := (-b + sqrt(disc)) / (2.0 * a)
		tt = minf(r1, r2) if minf(r1, r2) > 0.0 else maxf(r1, r2)
	if tt <= 0.0 or s * tt > TORPEDO_RANGE * 0.8:
		return Vector3.INF
	var p := t.position + tv * tt
	return Vector3(p.x, WaterMap.LEVEL, p.z)


## One of our own boats close along the run (a torpedo hits any hull).
static func _friend_in_way(v: Vehicle, to: Vector3) -> bool:
	var a := Defs.flat(v.position)
	var ab := Defs.flat(to) - a
	var l2 := ab.length_squared()
	for o: Vehicle in v.world.vehicles_near((v.position + to) * 0.5, a.distance_to(Defs.flat(to)) * 0.5 + FRIEND_CLEAR):
		if o == v or o.gone or o.team != v.team or not o.is_boat():
			continue
		var p := Defs.flat(o.position)
		var k := clampf((p - a).dot(ab) / maxf(l2, 0.01), 0.0, 1.0)
		if p.distance_to(a + ab * k) < FRIEND_CLEAR + float((o.vdef.size as Vector3).x) * 0.5:
			return true
	return false


## (host) The hull a running torpedo's seeker hears ahead of it: an enemy's,
## in a cone 40 degrees either side of its nose and within 110 m - the one it
## was fired at if she's there.
static func torpedo_seek(p: Projectile, fwd: Vector3) -> Vehicle:
	var w := p.world
	var best: Vehicle = null
	var bd := 110.0
	for v: Vehicle in w.vehicles_near(p.position, 110.0):
		if v.gone or not v.is_boat() or v.team == p.team or v.team < 0:
			continue
		var to := Defs.flat(v.position - p.position)
		var d := to.length()
		if d < 0.5 or fwd.angle_to(to / d) > deg_to_rad(40.0):
			continue
		if v.eid == p.tgt_id:
			d *= 0.6
		if d < bd:
			bd = d
			best = v
	return best


## (host) Whether the noisemaker a warship streams astern (a towed acoustic
## decoy, the Nixie on a US cruiser) draws off a torpedo whose seeker has just
## found her: vdef "decoy" is the chance. A homing fish that's been
## seduced runs on blind: only a straight run under her keel hits now.
static func decoyed(p: Projectile, v: Vehicle) -> bool:
	var ch: float = v.vdef.get("decoy", 0.0)
	if ch <= 0.0 or p.world.rng.randf() >= ch:
		return false
	p.world.stat("torpedo_decoyed")
	return true


## (host) The hull a torpedo running from a to b strikes (null: none) - any
## boat's, friend or foe, but the one that fired it for its first 40 m.
static func torpedo_strikes(p: Projectile, _a: Vector3, b: Vector3) -> Vehicle:
	for v: Vehicle in p.world.vehicles_near(b, 60.0):
		if v.gone or not v.is_boat():
			continue
		if v.eid == p.thrower_id and Defs.flat(b - p.origin).length() < 40.0:
			continue
		var hs: Vector3 = v.vdef.size
		var local := Basis(Vector3.UP, v.rotation.y).inverse() * Defs.flat(b - v.position)
		if absf(local.x) < hs.x * 0.5 + 0.3 and absf(local.z) < hs.z * 0.5 + 0.3:
			return v
	return null


## (host) A torpedo bursts under `v`: the column of water thrown up her side
## higher than her mast, the hull lifted and broken.
static func torpedo_hit(p: Projectile, v: Vehicle, at: Vector3) -> void:
	var w := p.world
	var src: Entity = w.entity(p.thrower_id)
	# (its burst at her waterline, on the side it struck: the blast's spray,
	# and what it does to anyone on deck or in the water near it)
	var side := Defs.flat(at - v.position)
	var hs: Vector3 = v.vdef.size
	var local := Basis(Vector3.UP, v.rotation.y).inverse() * side
	local.x = signf(local.x if local.x != 0.0 else 1.0) * (hs.x * 0.5 + 0.6)
	var burst := v.position + Basis(Vector3.UP, v.rotation.y) * local
	burst.y = WaterMap.LEVEL
	w.combat.explode(burst, {"dmg": 140.0, "radius": 8.0, "fling": 12.0, "at": 0.0, "veh_mult": 0.0, "src": src, "team": p.team, "by": p.by, "size": 2.6})
	v.take_damage(TORPEDO_DMG, src)
	w.stat("torpedo_hit")
	if not v.gone and v.hp > 0.0:
		w.send_msg(v.team, "alert", "%s torpedoed at %s!" % [v.display_name(), Defs.grid_ref(v.position)], v.position)


## How far a blast at `pos` was from her - from the nearest point of her hull
## for a ship longer than a burst is wide (a shell on her bow is a hit, not a
## near miss 40 m from her middle); from her middle for anything smaller.
static func blast_dist(v: Vehicle, pos: Vector3) -> float:
	var hs: Vector3 = v.vdef.get("size", Vector3(2.3, 2.6, 6.0))
	var flat := Defs.flat(pos - v.position)
	if not v.is_boat() or hs.z < 20.0:
		return flat.length()
	var local := Basis(Vector3.UP, v.rotation.y).inverse() * flat
	var dx := maxf(0.0, absf(local.x) - hs.x * 0.5)
	var dz := maxf(0.0, absf(local.z) - hs.z * 0.5)
	# (inside the hull's outline counts as two metres off: a burst on deck
	# hits her square, but not as if it went off in her engine room)
	return maxf(Vector2(dx, dz).length(), 2.0 if dx == 0.0 and dz == 0.0 else 0.0)


## Alongside her own dock: torpedoes, missiles and shells struck down into
## her magazines again, and the dockyard's men patch what they can.
static func _dock_tick(v: Vehicle) -> void:
	var w := v.world
	for st: Structure in w.structures_near(v.position, DOCK_REACH + float((v.vdef.size as Vector3).z) * 0.5):
		if st.gone or st.team != v.team or st.skind != StructureKind.DOCK or not st.built:
			continue
		if Defs.flat(st.position + st.front_dir() * st.size.z * 0.5 - v.position).length() > DOCK_REACH + float((v.vdef.size as Vector3).z) * 0.5:
			continue
		if v.torp_left < torpedoes(v) or v.sam_left < int((v.vdef.get("sam", [0, 0.0]) as Array)[0]):
			v.rearm()
			w.stat("ship_rearmed")
		if v.hp < v.max_hp:
			v.hp = minf(v.max_hp, v.hp + v.max_hp * 0.01)
		return


## How many torpedoes she carries when full.
static func torpedoes(v: Vehicle) -> int:
	return int((v.vdef.get("torpedo", [0, 0.0]) as Array)[0])


## (view) A ship with more than one main-gun turret: the others train round
## onto the bearing the first is laid on, each as far as its own arc lets it
## (an after turret looks aft at rest and can't fire through the bridge),
## and every gun's barrels rise with the first's.
static func lay_turrets(v: Vehicle, vm: VehicleModels, elev: float) -> void:
	for t: Node3D in vm.turrets:
		var rest := float(t.get_meta("rest", 0.0))
		var arc := float(t.get_meta("arc", PI))
		var off := wrapf(v.turret_yaw - rest, -PI, PI)
		t.rotation.y = rest + clampf(off, -arc, arc)
		var e: Node3D = t.get_meta("elev", null)
		if e:
			e.rotation.x = elev
