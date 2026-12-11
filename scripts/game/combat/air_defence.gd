class_name AirDefence
extends RefCounted
## Everything that shoots at what flies, and what the aircraft do about it.
##
## Three kinds of missile go up (a "sam" Projectile's `mk`):
##   - "" the short-range missile of the gun vehicles (Cheetah, Tigris, Nyx AA):
##     a heat-seeker, 160 m;
##   - "ir" a shoulder-fired one (a MANPADS team's Titan AA or Igla): a small
##     heat-seeker, 120 m, enough for a helicopter or a drone;
##   - "radar" (and "radar_cold", the same missile launched cold) a SAM truck's: fast, long-ranged (300 m), a warhead that brings
##     down anything, steered by the truck's radar and not by the target's heat.
##
## A radar sees aircraft, and only aircraft, as far as it reaches wherever the
## ground doesn't hide them (Vehicle "radar"): its side is shown them, and the
## launcher engages them without anyone having eyes on them. A man with a
## launcher on his shoulder needs only a clear sky between him and it.
##
## Aircraft that carry dispensers (Vehicle "flares", SORTIES below) pop a
## salvo of flares when a missile is launched at them. Each salvo may draw a
## heat-seeker off (DECOY): it flies at the flares and bursts there. Flares do
## nothing to a radar-guided missile, which is what the SAM truck is for.
##
## Fixed-wing support (the jets, the gun runs, the orbiting gunships and
## drones) flies as Projectiles. One that has been marked (Projectile
## .mark_air_target, done for every sortie here) is an aircraft like any
## other to the missiles and the anti-aircraft guns: hit hard enough it
## breaks off its run, and it can be shot down.
##
## All of it runs on the host, on world.rng.

## How each missile flies: top speed and how fast it gets there (m/s, m/s^2),
## how hard it turns (rad/s), how long its motor and battery last (s), its
## warhead against an aircraft's skin ("at": Vehicle.explosion_hit) and against
## a sortie (hp), the blast, and what a flare salvo does to its seeker.
##
## And how it leaves, after the real rounds. "len" and "dia" are the round's
## own (m: it is drawn that size). "eject" is how fast it comes out (m/s),
## "ignite" how long after that its flight motor lights (s), "ramp" how long
## the motor takes from lighting to full thrust (s), "burn" how long it is seen
## to burn before it's spent and the missile coasts on, dark, at the end of its
## trail (s; 0: the whole way - only how it looks, the flight is the same):
##   - "" a short-range heat-seeker off a vehicle's rail (Stinger-sized, 1.5 m
##     by 70 mm): the motor lights on the rail and it goes;
##   - "ir" from the shoulder (FIM-92 Stinger, 9K38 Igla): a small launch
##     motor throws it clear of the tube and burns out inside it, it coasts a
##     few metres so the flight motor doesn't light in the gunner's face, then
##     the motor lights;
##   - "radar" the Defender's (AIM-120 AMRAAM out of a NASAMS canister, 3.66 m
##     by 178 mm): a hot launch, the motor lit in the canister and blowing out
##     of its back, the missile slow out of the mouth and then gone;
##   - "radar_cold" the Rhea's (9M331 of the Tor, 2.9 m by 235 mm): a cold
##     launch, a gas charge throwing it out of its tube unlit, the motor
##     lighting when it is well clear of the vehicle.
## Until it lights a missile neither steers nor climbs: it goes where it was
## thrown, and begins to fall.
const MISSILES := {
	"": {"speed": 95.0, "accel": 50.0, "turn": 4.2, "life": 6.0, "at": 620.0, "dmg": 60.0, "radius": 4.0, "air": 260.0, "size": 0.9,
		"len": 1.52, "dia": 0.07, "eject": 30.0, "ignite": 0.0, "ramp": 0.15, "burn": 2.4},
	"ir": {"speed": 88.0, "accel": 55.0, "turn": 3.8, "life": 5.0, "at": 420.0, "dmg": 45.0, "radius": 3.5, "air": 200.0, "size": 0.75,
		"len": 1.52, "dia": 0.07, "eject": 28.0, "ignite": 0.3, "ramp": 0.12, "burn": 2.2},
	"radar": {"speed": 150.0, "accel": 90.0, "turn": 3.2, "life": 8.0, "at": 900.0, "dmg": 90.0, "radius": 5.0, "air": 420.0, "size": 1.2,
		"len": 3.66, "dia": 0.178, "eject": 14.0, "ignite": 0.0, "ramp": 0.35, "wings": true},
	"radar_cold": {"speed": 150.0, "accel": 90.0, "turn": 3.2, "life": 8.0, "at": 900.0, "dmg": 90.0, "radius": 5.0, "air": 420.0, "size": 1.2,
		"len": 2.9, "dia": 0.235, "eject": 24.0, "ignite": 0.55, "ramp": 0.2},
}
## The chance one salvo of flares draws a missile off, by its seeker.
const DECOY := {"": 0.5, "ir": 0.6, "radar": 0.0}
## A salvo goes on burning this long: a second missile launched meanwhile has
## the same flares to be fooled by, and no more are spent on it.
const FLARE_BURN := 2.5
## Shoulder-fired missiles: how near and how far the gunner can engage (m),
## how long shouldering, locking and firing takes, and reloading (s).
const MANPADS_MIN := 18.0
const MANPADS_RANGE := 120.0
const MANPADS_AIM := 1.5
const MANPADS_RELOAD := 13.0
## A SAM truck must have stood still this long before it can fire (s), unless
## its definition says otherwise ("sam_setup").
const SETUP := 5.0
## Too small and too cold for a seeker or a radar to hold (a quadcopter):
## Vehicle "hit" below this. The guns deal with those.
const TOO_SMALL := 0.3

## Support aircraft by the model that flies them: what it takes to bring one
## down (hp, against a missile's "air"), below what share of it the pilot
## breaks off and goes home, and how many flare salvoes it carries (those
## whose models have dispensers: the A-10s and the big gunships).
const SORTIES := {
	"jet": {"hp": 400.0, "abort": 0.6, "flares": 0},
	"a10": {"hp": 700.0, "abort": 0.4, "flares": 3},
	"wipeout": {"hp": 700.0, "abort": 0.4, "flares": 3},
	"buzzard": {"hp": 380.0, "abort": 0.6, "flares": 0},
	"neophron": {"hp": 420.0, "abort": 0.6, "flares": 0},
	"ac130": {"hp": 1000.0, "abort": 0.5, "flares": 4},
	"blackfish": {"hp": 900.0, "abort": 0.5, "flares": 4},
	"xian": {"hp": 800.0, "abort": 0.5, "flares": 0},
	"greyhawk": {"hp": 250.0, "abort": 0.0, "flares": 0},
	"sentinel": {"hp": 250.0, "abort": 0.0, "flares": 0},
	"fenghuang": {"hp": 220.0, "abort": 0.0, "flares": 0},
	"caesar": {"hp": 180.0, "abort": 0.0, "flares": 0},
}
## One the table doesn't know, by how it flies.
const SORTIE_DEFAULT := {"jet": {"hp": 400.0, "abort": 0.6, "flares": 0}, "a10": {"hp": 600.0, "abort": 0.45, "flares": 0}, "ac130": {"hp": 900.0, "abort": 0.5, "flares": 0}}

var world: World
## (host) Support aircraft in the air that air defence may engage (see
## Projectile.mark_air_target).
var sorties: Array[Projectile] = []
## How many sorties each side has flown this battle (what its enemy's
## commander buys air defence against).
var flown := [0, 0]
var _contacts: Array[Entity] = []
var _contacts_t := -1.0
var _claims := {}  # target eid -> missiles in the air for it


func _init(w: World) -> void:
	world = w


## The world's air defence picture (made the first time anything asks).
static func of(w: World) -> AirDefence:
	if w.air_defence == null:
		w.air_defence = AirDefence.new(w)
	return w.air_defence


## What a missile of this seeker is (MISSILES).
static func missile(mk: String) -> Dictionary:
	return MISSILES.get(mk, MISSILES[""])


## What guides it ("", "ir" or "radar"), whichever way it is launched.
static func seeker(mk: String) -> String:
	return mk.get_slice("_", 0)


## What a sortie flown by model `mk` as `ptype` can take (SORTIES).
static func sortie_def(mk: String, ptype: String) -> Dictionary:
	if SORTIES.has(mk):
		return SORTIES[mk]
	return SORTIE_DEFAULT.get(ptype, SORTIE_DEFAULT.jet)


## Is this something air defence shoots at: a helicopter or drone off the
## ground, or a marked support aircraft.
static func flies(e: Entity) -> bool:
	if e is Vehicle:
		return (e as Vehicle).is_air()
	return e is Projectile and (e as Projectile).air_hp > 0.0


## Everything flying that anyone might engage, looked up four times a second
## (the vehicles' and the gunners' searches all read this one short list).
func contacts() -> Array[Entity]:
	if world.time < _contacts_t:
		return _contacts
	_contacts_t = world.time + 0.25
	_contacts.clear()
	for v: Vehicle in world.vehicles:
		if v.team >= 0 and not v.gone and v.vdef.get("air", false) and v.crashing == 0 and v.is_air():
			_contacts.append(v)
	for i in range(sorties.size() - 1, -1, -1):
		var p := sorties[i]
		if not is_instance_valid(p) or p.gone or p.air_hp <= 0.0:
			sorties.remove_at(i)
		elif p.team >= 0:
			_contacts.append(p)
	return _contacts


## How many missiles a launcher may have in the air for one target: one, or
## two for something that will take two.
func _enough(e: Entity) -> int:
	if e is Vehicle:
		return 2 if (e as Vehicle).hp > 650.0 else 1
	return 2 if (e as Projectile).air_hp > 450.0 else 1


## The aircraft a launcher of `team` at `from` should engage: the nearest
## enemy one between r_min and r_max (on the ground) with nothing but air
## between them, that isn't already being dealt with. `keep`: what it's
## tracking now (it stays on it rather than swapping between two). `seen`: only
## one the side has eyes (or a radar) on. `drones`: quadcopters too.
func pick(team: int, from: Vector3, r_min: float, r_max: float, keep: Entity = null, seen := false, drones := false) -> Entity:
	var best: Entity = null
	var bs := -1e9
	for e in contacts():
		if e.team == team or e.gone:
			continue
		var d := Defs.flat(e.position - from).length()
		if d < r_min or d > r_max:
			continue
		if e is Vehicle:
			if not drones and float((e as Vehicle).vdef.get("hit", 1.0)) < TOO_SMALL:
				continue
			if seen and not e.visible_to_team(team):
				continue
		if e != keep and int(_claims.get(e.eid, 0)) >= _enough(e):
			continue
		var sc := -d + (25.0 if e == keep else 0.0)
		if sc <= bs:
			continue
		if not world.terrain.ray_ground(from, e.center_point()).is_empty():
			continue
		bs = sc
		best = e
	return best


# --- radar ---------------------------------------------------------------------------

## A radar vehicle's sweep (twice a second, from Vehicle._scan): every enemy
## aircraft inside its radar's reach and above its horizon is shown to its
## side for the next couple of seconds, and the one to engage comes back
## (null: nothing in the launcher's envelope).
func radar_scan(v: Vehicle) -> Entity:
	var reach := float(v.vdef.get("radar", 0.0))
	var mast := v.position + Vector3(0, float(v.vdef.get("gun_h", 2.5)) + 1.5, 0)
	for e in contacts():
		if e.team == v.team or not (e is Vehicle):
			continue
		if Defs.flat(e.position - v.position).length() > reach:
			continue
		if not world.terrain.ray_ground(mast, e.center_point()).is_empty():
			continue
		var a := e as Vehicle
		if world.time >= a.radar_t:
			a.radar_mask = 0
		a.radar_mask |= 1 << v.team
		a.radar_t = world.time + 2.0
	if v.sam_left <= 0:
		return null
	return pick(v.team, mast, float(v.vdef.get("sam_min", 0.0)), minf(reach, float(v.vdef.get("sam_range", 160.0))), v.target)


## A vehicle with missiles and no radar of its own (the gun vehicles) looks
## for a support aircraft overhead when it has nothing nearer to shoot at.
func sortie_for(v: Vehicle) -> Entity:
	if sorties.is_empty():
		return null
	var best: Entity = null
	var bd := float(v.vdef.get("sam_range", 160.0)) if v.sam_left > 0 else 105.0
	var i := 0
	while i < sorties.size():
		# (an aircraft shot down or flown home is freed between the 0.25 s
		# sweeps of contacts(): it goes from the list here as well)
		if not is_instance_valid(sorties[i]):
			sorties.remove_at(i)
			continue
		var p := sorties[i]
		i += 1
		if p.gone or p.team == v.team or p.team < 0 or p.air_hp <= 0.0:
			continue
		var d := Defs.flat(p.position - v.position).length()
		if d < bd and world.terrain.ray_ground(v.turret_pos(), p.position).is_empty():
			bd = d
			best = p
	return best


## May this vehicle launch at an aircraft `dist` away right now. A launcher
## that says so ("sam_setup", "sam_min") has to have been standing for a few
## seconds, has to have its rails round on the target, and can't engage one
## inside its minimum range: the missile is still boosting as it goes past.
static func may_launch(v: Vehicle, dist: float, err: float) -> bool:
	if dist >= float(v.vdef.get("sam_range", 160.0)):
		return false
	if not v.vdef.has("sam_setup"):
		return true
	if dist < float(v.vdef.get("sam_min", 0.0)) or err > 0.3:
		return false
	return v.world.time - v.halted_t >= float(v.vdef.get("sam_setup", SETUP))


# --- missiles ------------------------------------------------------------------------

## (host) A missile has left its rail (Projectile.on_spawned): the launch is
## counted, its target is spoken for, and whatever it's flying at gets its
## warning and pops flares if it has any left.
func missile_away(m: Projectile) -> void:
	world.stat({"ir": "manpads_launch", "radar": "sam_launch"}.get(seeker(m.mk), "aa_missile_launch"))
	var tgt: Entity = world.entity(m.tgt_id) if m.tgt_id != 0 else null
	if tgt == null or tgt.gone:
		return
	_debug("launch '%s' by %d at %s, %.0f m" % [m.mk, m.thrower_id, _name(tgt), Defs.flat(tgt.position - m.position).length()])
	_claims[tgt.eid] = int(_claims.get(tgt.eid, 0)) + 1
	m.claim = tgt.eid
	var chance := float(DECOY.get(seeker(m.mk), 0.5))
	if tgt is Vehicle:
		var v := tgt as Vehicle
		v.fired_on_t = world.time
		if _flares(v.eid, v.position, v.velocity, v.flares_left, v.flare_t):
			v.flares_left -= 1
			v.flare_t = world.time
		if world.time - v.flare_t < FLARE_BURN:
			_seduce(m, v.position, v.velocity, chance)
	elif tgt is Projectile:
		var p := tgt as Projectile
		if _flares(p.eid, p.position, p.vel, p.flares_left, p.flare_t):
			p.flares_left -= 1
			p.flare_t = world.time
		if world.time - p.flare_t < FLARE_BURN:
			_seduce(m, p.position, p.vel, chance)


## Fires a salvo of flares from the aircraft at `pos` if it has one and none
## are burning: true if it did (the caller takes it off the load).
func _flares(eid: int, pos: Vector3, vel: Vector3, left: int, last: float) -> bool:
	if left <= 0 or world.time - last < FLARE_BURN:
		return false
	world.stat("flares_popped")
	world.fx_event([Fx.DECOYS, eid, pos, vel])
	return true


## The flares are out: does this missile's seeker go for them. If it does it
## steers for the bright patch falling away behind and below the aircraft.
func _seduce(m: Projectile, pos: Vector3, vel: Vector3, chance: float) -> void:
	if chance <= 0.0 or world.rng.randf() >= chance:
		return
	var back := -Defs.flat(vel).normalized() if Defs.flat(vel).length() > 1.0 else Defs.dir_of(world.rng.randf() * TAU)
	m.lure(pos + back * world.rng.randf_range(5.0, 9.0) + Vector3(0, -3.0, 0))
	world.stat("flare_decoy")
	_debug("flares took the '%s' missile" % m.mk)


var _dbg := OS.has_environment("FL_DEBUG_AA")


## FL_DEBUG_AA: every launch, decoy and hit, as it happens.
func _debug(what: String) -> void:
	if _dbg:
		print("AA t=%.1f %s" % [world.time, what])


func _name(e: Entity) -> String:
	if e is Vehicle:
		return "%s (hp %.0f)" % [(e as Vehicle).vkind, e.hp]
	if e is Projectile:
		return "%s (air %.0f)" % [(e as Projectile).air_name(), (e as Projectile).air_hp]
	return str(e)


## (host) The missile is gone (hit, missed or burnt out): its target is free
## for the next one.
func missile_gone(m: Projectile) -> void:
	if m.claim == 0:
		return
	var n := int(_claims.get(m.claim, 0)) - 1
	if n > 0:
		_claims[m.claim] = n
	else:
		_claims.erase(m.claim)
	m.claim = 0


## (host) The missile's proximity fuze went off beside what it was flying at:
## the warhead's work on it, and whose kill it was.
func warhead(m: Projectile, tgt: Entity, at: Vector3) -> void:
	var md := missile(m.mk)
	var src: Entity = world.entity(m.thrower_id)
	var kill := {"ir": "manpads_kill", "radar": "sam_kill"}.get(seeker(m.mk), "aa_missile_kill") as String
	_debug("'%s' warhead on %s" % [m.mk, _name(tgt)])
	if tgt is Projectile:
		world.fx_event([Fx.EXPLODE, at, float(md.size), "he"])
		if (tgt as Projectile).air_hit(float(md.air), src):
			world.stat(kill)
		return
	var alive := tgt is Vehicle and (tgt as Vehicle).hp > 0.0
	world.combat.explode(at, {"dmg": float(md.dmg), "radius": float(md.radius), "fling": 2.0, "at": float(md.at), "src": src, "team": m.team, "by": m.by, "size": float(md.size), "struct_mult": 0.5})
	if alive and (tgt as Vehicle).hp <= 0.0:
		world.stat(kill)


# --- the man with the launcher -------------------------------------------------------

## (host) A MANPADS gunner looks for something to shoot down: an aircraft in
## reach with open sky between them. He never points it at the ground.
func gunner_target(s: Soldier) -> Entity:
	return pick(s.team, s.position + Vector3(0, 1.7, 0), MANPADS_MIN, MANPADS_RANGE)


## (host) He fires: the missile kicks out of the tube and its motor lights a
## few metres on, already turning for the aircraft.
func fire_manpads(s: Soldier, t: Entity) -> void:
	var from := s.eye_pos() + Defs.dir_of(s.rotation.y) * 0.7 + Vector3(0, 0.15, 0)
	var dir := ((t.center_point() - from).normalized() + Vector3(0, 0.25, 0)).normalized()
	world.spawn("projectile", {"ptype": ProjectileKind.SAM, "mk": "ir", "team": s.team, "pos": from, "vel": dir * float(missile("ir").eject), "thrower": s.eid, "tgt": t.eid, "target": t.center_point()})
	world.fx_event([Fx.LAUNCH, from, dir, s.eid])
	world.fx_event([Fx.SOUND, "thud", from])  # (the launch motor's kick: the flight motor is heard when it lights)
	if t is Vehicle:
		# everyone on his side sees what he shot at for a moment
		var v := t as Vehicle
		if world.time >= v.radar_t:
			v.radar_mask = 0
		v.radar_mask |= 1 << s.team
		v.radar_t = world.time + 2.0


# --- what the commanders ask ---------------------------------------------------------

## How much the enemy of `team` is using the air, as its commander can tell:
## every helicopter and armed drone of theirs it has eyes on, and the sorties
## they have flown (a half each, and no more than two helicopters' worth
## however many: those come and go).
func air_threat(team: int) -> float:
	var n := 0.0
	for v: Vehicle in world.vehicles:
		if v.team != team and v.team >= 0 and not v.gone and v.is_heli() and not v.is_auto() and v.visible_to_team(team) \
				and float(v.vdef.get("hit", 1.0)) >= TOO_SMALL:
			n += 1.0
	return n + minf(0.5 * float(flown[1 - team]), 2.0) if team >= 0 and team <= 1 else n


## Is there air defence of the other side's that `team` knows of covering
## `p`: a gun or missile vehicle it has seen (where it last saw it: Rules
## .sighted) with p inside its reach.
func covered(team: int, p: Vector3) -> bool:
	var seen: Dictionary = world.rules.sighted[team]
	for id: Variant in seen:
		var sg: Array = seen[id]
		var v := sg[0] as Vehicle
		if v == null or not is_instance_valid(v) or v.gone or v.team == team or v.is_heli():
			continue
		var reach := 0.0
		if v.vdef.has("sam"):
			reach = float(v.vdef.get("sam_range", 160.0))
		elif v.vdef.get("aa", false):
			reach = 110.0
		if reach > 0.0 and Defs.flat((sg[1] as Vector3) - p).length() < reach:
			return true
	return false
