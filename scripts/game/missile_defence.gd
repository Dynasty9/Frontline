class_name MissileDefence
extends RefCounted
## Shooting down what's on its way in (server): the active protection systems
## on the heaviest tanks, and the counter-rocket, artillery and mortar gun
## trucks.
##
## A tank's active protection is a radar on each face of the turret and a few
## explosive charges: it sees a rocket or a guided missile in its last metres
## and breaks it up with a blast just off the hull. It has only so many
## charges, takes a moment to bring the next to bear (so the second rocket of
## a volley gets through), may not cover every side or a missile diving on the
## roof, and can do nothing about a gun's solid shot, a shell or a bomb. The
## burst is no friend to anyone standing by the tank.
##
## A gun truck is a radar-laid rotary cannon that guards the ground round it:
## halted, it fires a burst at each enemy shell, rocket, mortar bomb or missile
## coming into its dome. One burst a second or so and not every burst a kill,
## so a battery's salvo saturates it; and its drums run down.
##
## Neither looks for its targets among everything on the map: rounds worth
## watching sign in here as they're fired (`watch`), the vehicles that can
## shoot them down as they're built (`guard`), and a tick with none of either
## costs nothing.

## What an active protection system can stop: a shaped charge on a slow rocket.
const APS_KINDS := ["rocket", "recoilless", "atgm"]
## What a gun truck fires at. (Smoke and star shells are let through: nobody
## spends the drums on them. A gunship's shells come straight down too fast,
## and a bomb is too heavy to break up.)
const CRAM_KINDS := ["mortar", "grad", "arty", "rocket", "recoilless", "atgm"]
## Indirect fire: the rounds whose fall the gun truck's radar predicts.
const SHELL_KINDS := ["mortar", "grad", "arty"]
## A flat, fast rocket crosses the dome in a second and is the harder shot.
const CRAM_ODDS := {"rocket": 0.6, "recoilless": 0.5, "atgm": 0.85}

## How far out (m, from the middle of the hull) the charge meets the round...
const APS_REACH := 11.0
## ...and inside what it can no longer be fired (the round is already on the armour).
const APS_MIN := 3.2
## The burst's fragments: who is hurt how far from it.
const APS_FRAG_R := 5.0
const APS_FRAG_DMG := 60.0
## A gun truck with nothing in its dome looks again this often (s).
const CRAM_POLL := 0.2
## Nothing nearer than this (m): the mount can't depress onto its own truck.
const CRAM_MIN := 8.0

var world: World
var threats: Array[Projectile] = []
var guards: Array[Vehicle] = []
## How many indirect rounds have been fired at each side (what a commander
## looks at to decide a gun truck is worth its supply), and when the last was.
var shelled: Array[int] = [0, 0]
var shelled_t: Array[float] = [-999.0, -999.0]
var _noted := {}  # eid -> true: rounds whose getting through an active protection system has been counted
var _tracked := {}  # eid -> true: rounds a gun truck has had in its dome


func _init(w: World) -> void:
	world = w


## A round has been fired (Projectile.on_spawned, server).
func watch(p: Projectile) -> void:
	if not (p.ptype in CRAM_KINDS):
		return
	threats.append(p)
	if p.ptype in SHELL_KINDS and (p.team == 0 or p.team == 1):
		shelled[1 - p.team] += 1
		shelled_t[1 - p.team] = world.time


## A vehicle with something to shoot rounds down with has taken the field.
func guard(v: Vehicle) -> void:
	if (v.vdef.has("aps") or v.vdef.has("cram")) and not (v in guards):
		guards.append(v)


## A side has been under indirect fire lately.
func under_fire(team: int, within := 240.0) -> bool:
	return team >= 0 and team < 2 and world.time - shelled_t[team] < within


func tick() -> void:
	if threats.is_empty():
		return
	for i in range(threats.size() - 1, -1, -1):
		var p := threats[i]
		if not is_instance_valid(p) or p.gone:
			if is_instance_valid(p) and _tracked.has(p.eid) and not p.shot_down:
				world.stat("cram_leak")  # (it came down inside a guarded dome)
			threats.remove_at(i)
	if threats.is_empty():
		_noted.clear()
		_tracked.clear()
		return
	for i in range(guards.size() - 1, -1, -1):
		var v := guards[i]
		if not is_instance_valid(v) or v.gone:
			guards.remove_at(i)
			continue
		if v.hp <= 0.0 or v.slung_by != null:
			continue
		if v.vdef.has("aps"):
			_aps(v)
		if v.vdef.has("cram") and world.time >= v.cram_t:
			_cram(v)


# --- active protection ------------------------------------------------------------------

## What a tank's system makes of one round this instant: "" (no business of
## its: not coming at it, or not yet near), "fire", or why it can't - "empty",
## "reload" (the last charge went a moment ago), "arc" (from a side it doesn't
## cover), "top" (diving too steeply) or "close" (already on the armour).
## `a` is the vehicle's "aps" entry; `facing` the way its turret points.
static func aps_verdict(a: Dictionary, centre: Vector3, facing: Vector3, hull_r: float, p: Vector3, vel: Vector3, charges: int, ready: bool) -> String:
	var rel := centre - p
	var d := rel.length()
	if d > APS_REACH or vel.length_squared() < 1.0:
		return ""
	var dir := vel.normalized()
	var along := rel.dot(dir)
	if along <= 0.0:
		return ""  # going away
	# where it'll pass: a round going by the hull is left alone
	if (rel - dir * along).length() > hull_r:
		return ""
	if charges <= 0:
		return "empty"
	if d < APS_MIN:
		return "close"
	if -dir.y > sin(float(a.get("elev", 0.5))):
		return "top"
	var arc := float(a.get("arc", PI))
	var from := Defs.flat(-rel)
	if arc < PI - 0.01 and from.length() > 0.5 and Defs.flat(facing).angle_to(from) > arc:
		return "arc"
	return "fire" if ready else "reload"


func _aps(v: Vehicle) -> void:
	var a: Dictionary = v.vdef.aps
	var centre := v.center_point()
	var facing := Defs.dir_of(v.rotation.y + v.turret_yaw)
	var size: Vector3 = v.vdef.size
	var hull_r := size.z * 0.5 + 0.6
	for p in threats:
		if p.gone or p.team == v.team or p.life_t < 0.1 or not (p.ptype in APS_KINDS):
			continue
		if absf(p.position.x - centre.x) > APS_REACH or absf(p.position.z - centre.z) > APS_REACH:
			continue
		var verdict := aps_verdict(a, centre, facing, hull_r, p.position, p.vel, v.aps_left, world.time >= v.aps_t)
		if verdict == "":
			continue
		if OS.has_environment("FL_DEBUG_APS"):
			print("APS %s %s t=%.2f %s d=%.1f dive=%.2f left=%d" % [v.vkind, p.ptype, world.time, verdict, centre.distance_to(p.position), -p.vel.normalized().y, v.aps_left])
		if verdict != "fire":
			if not _noted.has(p.eid):
				_noted[p.eid] = true
				world.stat("aps_leak_" + verdict)
			continue
		v.set_aps(v.aps_left - 1)
		v.aps_t = world.time + float(a.get("cd", 1.5))
		world.stat("aps_shot")
		var at := p.position
		world.fx_event([Fx.SOUND, "cannon", centre])
		if world.rng.randf() >= float(a.get("p", 0.9)):
			# the charge went wide: the round comes on
			_noted[p.eid] = true
			world.stat("aps_miss")
			world.fx_event([Fx.EXPLODE, at.lerp(centre, 0.2) + Vector3(0, 0.6, 0), 0.5, "frag", true])
			continue
		world.stat("aps_intercept")
		_burst(at, p.vel.normalized(), v)
		p.shot_down = true
		world.despawn(p)
		if v.aps_left <= 0:
			world.send_msg(v.team, "alert", "%s: active protection has fired its last charge - it needs an ammo truck." % v.display_name(), v.position)
		elif world.time > float(v.bt_cd.get("aps_msg", 0.0)):
			v.bt_cd["aps_msg"] = world.time + 12.0
			world.send_msg(v.team, "info", "%s shot down a missile - %d charge%s left." % [v.display_name(), v.aps_left, "" if v.aps_left == 1 else "s"], v.position)


## The charge and the round it broke up go off together just off the hull: a
## flash, a spray of fragments - and anyone on foot within a few metres of it
## is cut down as surely as by a grenade (which is why infantry keep clear of
## a tank that has its system switched on).
func _burst(at: Vector3, dir: Vector3, v: Vehicle) -> void:
	world.fx_event([Fx.EXPLODE, at, 0.75, "frag", true])
	world.fx_event([Fx.DEBRIS, at, Color(0.16, 0.15, 0.13), 7])
	world.fx_event([Fx.RICOCHET, at, (dir + Vector3(0, 0.6, 0)).normalized()])
	for s in world.soldiers_near(at, APS_FRAG_R + 1.0):
		if s.life == Soldier.Life.HIDDEN or s.riding != null:
			continue
		var c: Vector3 = s.center_point()
		var d := at.distance_to(c)
		if d >= APS_FRAG_R:
			continue
		var dd := APS_FRAG_DMG * (1.0 - d / APS_FRAG_R)
		if s.posture == Soldier.Post.PRONE and s.life == Soldier.Life.ALIVE:
			dd *= 0.55
		if world.terrain.in_trench(s.position):
			dd *= 0.25
		if dd > 3.0:
			s.take_damage(dd, null, (c - at).normalized(), "explosion")
			world.stat("aps_frag_hit")
		s.flinch_from(at, d, APS_FRAG_R * 2.0)
	v.fired_on_t = world.time


# --- gun trucks -------------------------------------------------------------------------

## Whether a round is the gun truck's to fire at: inside the dome (r metres
## from the truck at `at`), not on top of it, and coming to it - a shell that
## will fall inside the dome, a rocket or missile closing on it or aimed at
## something inside it. Rounds passing over to land elsewhere are let go.
static func cram_wants(at: Vector3, r: float, kind: String, p: Vector3, vel: Vector3, target: Vector3) -> bool:
	var d := p.distance_to(at)
	if d > r or d < CRAM_MIN:
		return false
	if kind in SHELL_KINDS:
		return Defs.flat(target - at).length() <= r
	if (at - p).dot(vel) > 0.0:
		return true
	return target != Vector3.ZERO and Defs.flat(target - at).length() <= r


## Seconds until a round lands, near enough to tell which is the most urgent.
static func cram_eta(kind: String, p: Vector3, vel: Vector3, target: Vector3, life: float, flight: float) -> float:
	if kind in SHELL_KINDS:
		return maxf(0.0, flight - life)
	return p.distance_to(target) / maxf(1.0, vel.length()) if target != Vector3.ZERO else 1.0


func _cram(v: Vehicle) -> void:
	var c: Dictionary = v.vdef.cram
	if v.cram_left <= 0 or absf(v.speed) > 1.0:
		v.cram_t = world.time + CRAM_POLL  # empty, or on the move: the mount is stowed
		return
	var r := float(c.get("r", 60.0))
	var at := v.position + Vector3(0, float(v.vdef.get("gun_h", 3.0)), 0)
	var best: Projectile = null
	var soonest := INF
	for p in threats:
		if p.gone or p.team == v.team or p.life_t < 0.15:
			continue
		if absf(p.position.x - at.x) > r or absf(p.position.z - at.z) > r:
			continue
		if not cram_wants(at, r, p.ptype, p.position, p.vel, p.target):
			continue
		_tracked[p.eid] = true
		var eta := cram_eta(p.ptype, p.position, p.vel, p.target, p.life_t, p.shell_t)
		if eta < soonest:
			soonest = eta
			best = p
	if best == null:
		v.cram_t = world.time + CRAM_POLL
		return
	v.cram_t = world.time + float(c.get("cd", 1.1))
	v.set_cram(v.cram_left - 1)
	world.stat("cram_burst")
	# the mount slews onto it and fires: a burst of tracer up to the round
	var to := best.position
	v.turret_yaw = wrapf(Defs.yaw_of(Defs.flat(to - v.position)) - v.rotation.y, -PI, PI)
	v.last_fire_t = world.time
	var muzzle := v.weapon_muzzle("mg")
	var snd := String(Defs.WEAPONS.get(String(v.vdef.mg), {}).get("snd", "hmg"))
	var across := (to - muzzle).cross(Vector3.UP).normalized()
	for i in 4:
		world.fx_event([Fx.SHOT, muzzle, to + across * (i - 1.5) * 0.5 + Vector3(0, (i % 2) * 0.5 - 0.25, 0), 0, snd, v.eid])
	var odds := float(c.get("p", 0.6)) * float(CRAM_ODDS.get(best.ptype, 1.0))
	if world.rng.randf() < odds:
		world.stat("cram_intercept")
		# the round goes off where it was caught: an airburst, nothing on the ground
		world.fx_event([Fx.EXPLODE, to, 1.0 if best.ptype in SHELL_KINDS else 0.7, "he", true])
		best.shot_down = true
		world.despawn(best)
	else:
		world.stat("cram_miss")
	if v.cram_left <= 0:
		world.send_msg(v.team, "alert", "%s is out of ammunition at %s - it needs an ammo truck." % [v.display_name(), Defs.grid_ref(v.position)], v.position)
