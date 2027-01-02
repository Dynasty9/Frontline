class_name Projectile
extends Entity
## Frag grenades (bounce, can be picked up and thrown back), smoke grenades
## (cloud blocks line of sight), rockets, mortar shells (high arc, whistle on
## the way down), guided anti-tank missiles and recoilless rounds - and the
## air support: bombing jets, A-10 gun runs, the AC-130 and its shells.

const GRAVITY := 18.0

var ptype := ProjectileKind.FRAG:
	set(value):
		ptype = value
		if world and world.entities.get(eid) == self:
			world.refresh_smoke_projectile(self)
var vel := Vector3.ZERO
var fuse := 3.4
var thrower_id := 0
var by := 0  # (server) who called it in, if it's fire support (the kills are theirs)
var held_by: Soldier = null
var smothered_by: Soldier = null  # a man lying on it (see SoldierBrain)
var handler: Soldier = null  # the one man dealing with it (throwing it back, kicking it, lying on it)
var flying := true
var thrown_back := 0
## How far its cloud reaches round it (m); sight lines ask Combat's copy of it,
## so a change is told to Combat (smoke_changed).
var smoke_r := 0.0:
	set(v):
		smoke_r = v
		if world != null and world.combat != null:
			world.combat.smoke_changed()
var smoke_t := 0.0
var life_t := 0.0
var origin := Vector3.ZERO
var target := Vector3.ZERO
var shell_t := 3.0
var tgt_id := 0
var aim_at := Vector3.INF  # an artillery round: the spot it was aimed at (its sheaf's), for the firing side's impact marks
var splash_call := false  # (host) the first round of a fire mission: the radio calls "splash" as it comes down
var shot_down := false  # (server) broken up in the air by a defence (MissileDefence), not by what it hit
var _whistled := false
# aircraft
var _fire_el := -1.0
var a10_hits: Array = []  # A-10: [arrive_time, pos]
var gun_next := {}  # AC-130: gun -> next shot time
var _gun_sound_delay := -1.0
var _gun_smoke: GeometryInstance3D  # (GPU or CPU particles: see Vfx.part)
var _drone: AudioStreamPlayer
var _vm: VehicleModels
var mk := ""  # support aircraft: which model flies it
var _bombs0 := -1.0  # a bomb run: how many it started with
var guns := ""  # an orbiting gunship's weapons (GUNSETS)
var sight := 0.0  # a recon flight: how far either side of its track its camera sees (0: an ordinary sortie)
var fire_at := -1.0  # a gun run: when its burst began (world time; -1 not yet)
var stay := 0.0  # a recon pass: how far on it flies; an orbit: how long it stays on station (0: the default)
var _mark_t := 0.0
var drop := ""  # a transport on a drop run: the squad it carries (see Paradrop; "" any other aircraft)
var aboard := 0  # (server) how many of them haven't jumped yet
var drop_sid := 0  # (server) their squad, once the first man is out
var land := Vector3.ZERO  # (server) the spot the stick is meant to come down on
# air defence (see AirDefence)
var air_hp := 0.0  # (host) a support aircraft the air defence may engage: what it can still take (0: it isn't one)
var air_max := 0.0
var air_abort := 0.5  # (host) below this share of it the pilot breaks off
var flares_left := 0  # (host) salvoes of flares it has left
var flare_t := -99.0  # (host) when it last fired one
var claim := 0  # (host, a SAM) the aircraft it's counted against (AirDefence.missile_away)
var _lure := Vector3.INF  # (host, a SAM) the flares it has gone for instead
var _lure_t := 0.0
var _aborted := false  # (host, a sortie) hit too hard to go on: heading home
var _visual_launch_offset := Vector3.ZERO
var _visual_launch_bound := false

var model: Node3D
var smoke_fx: Node3D
## What its smoke screen was last set to (radius, effects level, volumetric
## fog on), so an unchanged cloud is left alone (smoke_screen_due).
var _smoke_shown := Vector3(-1.0, -1.0, -1.0)
var trail: GeometryInstance3D


func ekind() -> String:
	return "projectile"


func apply_props(d: Dictionary) -> void:
	if d.has("ptype"):
		ptype = d.ptype
	if d.has("team"):
		team = d.team
	if d.has("pos"):
		position = d.pos
		net_pos = d.pos
	if d.has("vel"):
		vel = d.vel
	if d.has("thrower"):
		thrower_id = d.thrower
	if d.has("by"):
		by = d.by
	if d.has("fuse"):
		fuse = d.fuse
	if d.has("origin"):
		origin = d.origin
	if d.has("target"):
		target = d.target
	if d.has("T"):
		shell_t = d.T
	if d.has("tgt"):
		tgt_id = d.tgt
	if d.has("mk"):
		mk = d.mk
	if d.has("guns"):
		guns = d.guns
	if d.has("sight"):
		sight = d.sight
	if d.has("stay"):
		stay = d.stay
	if d.has("fire"):
		fire_at = d.fire
	if d.has("drop"):
		drop = d.drop
	if d.has("land"):
		land = d.land
	if d.has("aim"):
		aim_at = d.aim
	if d.has("splash"):
		splash_call = d.splash


func get_props() -> Dictionary:
	var d := {"ptype": ptype, "team": team, "pos": position, "vel": vel, "thrower": thrower_id, "fuse": fuse,
		"origin": origin, "target": target, "T": shell_t, "tgt": tgt_id, "mk": mk, "guns": guns, "sight": sight, "stay": stay, "fire": fire_at, "drop": drop}
	if aim_at != Vector3.INF:
		d["aim"] = aim_at  # (only an artillery round has one: replays can't keep an infinite vector)
	return d


func on_spawned() -> void:
	if srv and is_shell():
		target.y = maxf(target.y, world.ground_y(target))
	if ptype in [ProjectileKind.GRAD, ProjectileKind.ARTY, ProjectileKind.NAVAL, ProjectileKind.AC105, ProjectileKind.AC40, ProjectileKind.AC25, ProjectileKind.NUKE]:
		position = origin
	if ptype == ProjectileKind.AC130:
		position = SupportRuns.orbit_pos(self, life_t)  # where its run-in starts
	net_pos = position
	net_init = true
	if ptype == ProjectileKind.JET or ptype == ProjectileKind.A10:
		# launched on the line: start out on its track instead, heading along it
		_run = Defs.flat(vel).normalized()
		# (so each flies its bends at about 55 degrees of bank)
		_bend = 250.0 * clampf(vel.length_squared() / (70.0 * 70.0), 0.5, 2.0)
		var along := Defs.flat(position - target).dot(_run)
		var on := _track_point(along)
		position = Vector3(on.x, position.y, on.z)
		vel = _track_dir(along) * vel.length()
		net_pos = position
	if srv and drop != "":
		aboard = Paradrop.stick_of(drop)
		max_hp = float(Defs.PARA.hp)
		hp = max_hp
	if srv and ptype in [ProjectileKind.ROCKET, ProjectileKind.ATGM, ProjectileKind.RECOILLESS]:
		_warn_target()
	if srv and world.defence != null:
		world.defence.watch(self)
	if srv and ptype == ProjectileKind.SAM:
		AirDefence.of(world).missile_away(self)
	elif srv and team >= 0 and ptype in [ProjectileKind.JET, ProjectileKind.A10, ProjectileKind.AC130]:
		# every sortie is an aircraft to the other side's air defence
		if drop != "":
			# a transport is committed to its run: it takes what Defs.PARA says and never breaks off
			mark_air_target(float(Defs.PARA.hp), 0, 0.0)
		else:
			var sortie := AirDefence.sortie_def(mk, ptype)
			mark_air_target(float(sortie.hp), int(sortie.flares), float(sortie.abort))
		AirDefence.of(world).flown[team] += 1
	if world.has_view:
		_build_model()
		if ptype == ProjectileKind.SAM and float(AirDefence.missile(mk).ignite) > 0.0:
			_unlit = true  # (thrown out before its motor lights: heard, and seen, when it does)
		elif ptype in [ProjectileKind.ROCKET, ProjectileKind.ATGM, ProjectileKind.RECOILLESS, ProjectileKind.SAM]:
			if _shouldered():
				Sfx.play("rpg_fire", position, 4.0)
			else:
				Sfx.play("launch", position, -2.0)
			_unlit = _ignite_after() > 0.0  # (kicked out of its tube dark: see _burning)
		elif ptype == ProjectileKind.FRAG and thrower_id != 0:
			_spoon_off()


func sim(dt: float) -> void:
	life_t += dt
	match ptype:
		ProjectileKind.FRAG, ProjectileKind.SMOKE:
			_ballistic(dt)
		ProjectileKind.ROCKET, ProjectileKind.RECOILLESS:
			_rocket(dt)
		ProjectileKind.ATGM:
			_atgm(dt)
		ProjectileKind.SAM:
			_sam(dt)
		ProjectileKind.MORTAR, ProjectileKind.MORTAR_SMOKE, ProjectileKind.MORTAR_ILLUM, ProjectileKind.GRAD, ProjectileKind.ARTY, ProjectileKind.NAVAL, ProjectileKind.AC105, ProjectileKind.AC40, ProjectileKind.AC25, ProjectileKind.NUKE:
			_shell()
		ProjectileKind.TORPEDO:
			_torpedo(dt)
		ProjectileKind.JET:
			_jet(dt)
		ProjectileKind.A10:
			SupportRuns.a10_tick(self, dt)
		ProjectileKind.AC130:
			SupportRuns.ac130_tick(self, dt)
		ProjectileKind.BOMB:
			_bomb(dt)


# --- Flight ----------------------------------------------------------------------------
# Support aircraft fly as aeroplanes do (FlightModel): a pilot on the stick and
# throttle, rolling to turn, pulling g to climb or turn, the speed his throttle
# and the flight path leave him. These pilots fly by autopilot, toward a heading
# and a climb; they hold their height over the ground ahead of them rather than
# the ground underneath, so a ridge is one smooth climb.

const G := 9.81
const AOA := 0.045  # rad: the nose rides about 2.5 degrees above the flight path at 1 g

var bank := 0.0  # roll, + left wing down (a turn to the left)
var _fm: FlightModel  # (server) the aircraft as it flies
var _spd := 0.0  # (server) the speed it was launched at, which it keeps to
var _run := Vector3.ZERO  # the run's axis (the heading it was launched on)
var _alt := 0.0  # (server) run-in height over the ground
var _side := 1.0  # (server) which way it breaks off: + left
var _phase := 0  # (server) where it is in its attack
var _vbank := 0.0  # (view) the bank drawn, eased toward the replicated one
var _bend := 250.0  # how long the track's bends are: longer the faster it flies


## Fixes the run on the first tick: its airframe, its height over the target's
## ground and (from its id, so a seed repeats it) which way it will break.
func _start_run() -> void:
	if _fm:
		return
	if _run == Vector3.ZERO:
		_run = Defs.flat(vel).normalized()
	_spd = maxf(vel.length(), 1.0)
	# a fighter rolls and pulls harder than an A-10 or a light plane
	var fast := ptype == ProjectileKind.JET and _spd >= 80.0
	_fm = FlightModel.new().setup(_spd, 7.0 if fast else 5.0, 3.0 if fast else 1.8, 0.13 if fast else 0.095)
	_fm.place(position, vel, _spd)
	# (launched that high over the target or over its own start, whichever is higher)
	_alt = position.y - maxf(world.terrain.landform.height(target), world.terrain.landform.height(position))
	_side = 1.0 if eid % 2 == 0 else -1.0


## One tick of flight toward the ground heading `want`, the flight path climbing
## toward `gamma_want` (rad, + up). `max_bank` caps the roll, `g_pull` the pull,
## `roll_rate` (rad/s) how briskly he rolls.
func _fly(dt: float, want: Vector3, gamma_want: float, max_bank: float, g_pull: float, roll_rate := 1.6) -> void:
	_fm.autopilot(want, gamma_want, _spd, max_bank, 0.2, g_pull, minf(1.0, roll_rate / _fm.roll_rate))
	_fm.step(dt)
	# (never through the ground, whatever he was told)
	var floor_y := world.terrain.landform.height(_fm.pos) + 6.0
	if _fm.pos.y < floor_y:
		_fm.pos.y = floor_y
	position = _fm.pos
	vel = _fm.velocity()
	bank = _fm.bank()


## The flight path angle that brings it to height `want_y` in about `secs` seconds.
func _hold_y(want_y: float, secs := 3.0, dive := 0.3, climb := 0.45) -> float:
	return clampf(atan2(want_y - position.y, _spd * secs), -dive, climb)


## The climb that clears the ground along `dir` over the next few seconds by
## `clear` metres: for every rise ahead, the angle up to `clear` over it, and
## the steepest of them. What a pilot hugging the ground flies by.
func _clear_gamma(dir: Vector3, clear: float, secs := 4.0) -> float:
	var g := -PI * 0.5
	for i in range(1, 9):
		var d := _spd * secs * float(i) / 8.0
		g = maxf(g, atan2(world.terrain.landform.height(position + dir * d) + clear - position.y, d))
	return g


## The run's track: straight for 110 m either side of the target, bending off
## to one side beyond that, so the aircraft swings in onto the line rather
## than appearing on it, and (a recon pass) swings away again. The bend
## eases in, so the heading and the bank change smoothly at both joins.
static func _pass_offset(along: float, straight := 110.0, bend := 250.0) -> float:
	var leg := maxf(absf(along) - straight, 0.0)
	var u := minf(leg / bend, 1.0)
	return signf(along) * 0.48 * (bend * u * u * u * (1.0 - 0.5 * u) + maxf(leg - bend, 0.0))


## The point on the track `along` metres past the target (flat).
func _track_point(along: float) -> Vector3:
	return target + _run * along + _run.cross(Vector3.UP) * _pass_offset(along, _straight(), _bend)


## Which way the track runs `along` metres past the target (flat, unit).
func _track_dir(along: float) -> Vector3:
	var u := clampf((absf(along) - _straight()) / _bend, 0.0, 1.0)
	return (_run + _run.cross(Vector3.UP) * (0.48 * smoothstep(0.0, 1.0, u))).normalized()


## How far either side of the target the track runs straight: a gun run
## lines up before it rolls in, so its straight stretch holds the whole dive.
func _straight() -> float:
	return 280.0 if ptype == ProjectileKind.A10 else 110.0


## The aircraft's attitude: its nose along the flight path, rolled by its bank
## and raised by the angle of attack its wings need, more of it in a hard turn.
static func flight_basis(fw: Vector3, roll: float) -> Basis:
	var up := Vector3.UP if absf(fw.normalized().y) < 0.98 else Vector3.BACK
	var aoa := AOA / maxf(cos(roll), 0.3)
	return Basis.looking_at(fw, up) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, aoa)


## (view) Draws a flying aircraft: on the host its own attitude, nose raised by
## the g its wing carries; on a client, along its flight path at its bank.
func _pose_model(dt: float, fw: Vector3, roll: float) -> void:
	if _fm:
		model.global_basis = _fm.basis * Basis(Vector3.RIGHT, AOA * _fm.n)
		return
	_vbank = lerpf(_vbank, roll, 1.0 - exp(-dt * 8.0))
	if fw.length() > 0.01:
		model.global_basis = flight_basis(fw, _vbank)


## Ground-attack jet: runs in level along the line, releases a stick of
## high-drag bombs timed to land across the target, then hauls round in a hard
## climbing break away from the bursts. A recon pass flies straight through.
func _jet(dt: float) -> void:
	if drop != "":
		_drop_run(dt)
		return
	_start_run()
	var along := Defs.flat(position - target).dot(_run)
	if _bombs0 < 0.0:
		_bombs0 = fuse
	var run_y := world.terrain.landform.height(target) + _alt
	if sight <= 0.0 and fuse <= 0.0 and (along > 15.0 or _aborted):
		# the stick is gone (or he's been hit and has given it up): break away, climbing
		_phase = 1
		var out := _run.rotated(Vector3.UP, _side * JET_BREAK)
		var climb := minf(0.42, maxf(_hold_y(run_y + 150.0, 2.0, 0.3, 0.42), _clear_gamma(Defs.flat(vel).normalized(), 60.0)))
		_fly(dt, out, climb, deg_to_rad(65.0), 5.0, 2.2)
	else:
		# swing in along the track onto the line through the target, level at the run-in height
		var ahead := _track_point(along + _spd * 0.9)
		_fly(dt, ahead - position, minf(0.45, maxf(_hold_y(run_y), _clear_gamma(_run, 35.0))), 1.2, 3.0)
	if fuse > 0.0:
		# a stick 10 m apart, centred on the target
		var i := _bombs0 - fuse
		if along > -BOMB_THROW - 5.0 * (_bombs0 - 1.0) + i * 10.0:
			fuse -= 1.0
			world.spawn("projectile", {"ptype": ProjectileKind.BOMB, "team": team, "pos": position + Vector3(0, -1.4, 0), "vel": vel * 0.95, "thrower": thrower_id, "by": by})
	if sight > 0.0:
		_photograph(dt)
		if along > (stay if stay > 0.0 else 340.0):
			world.despawn(self)
	elif Defs.flat(position - target).length() > 560.0 or life_t > 45.0:
		world.despawn(self)


## How far round a bomb run hauls after the drop (rad).
## A transport's drop run: in level along the line at drop height, straight and
## steady through the release point while the stick goes out of the door
## (Paradrop.plane_tick), then a gentle climbing turn for home. It can be shot
## at the whole way (aircraft_hit).
func _drop_run(dt: float) -> void:
	_start_run()
	var along := Defs.flat(position - target).dot(_run)
	var run_y := world.terrain.landform.height(target) + _alt
	if aboard <= 0 and along > Paradrop.exit_along(Paradrop.stick_of(drop), Paradrop.stick_of(drop)) + 25.0:
		_phase = 1
		var out := _run.rotated(Vector3.UP, _side * 0.9)
		var climb := minf(0.3, maxf(_hold_y(run_y + 110.0, 4.0, 0.2, 0.3), _clear_gamma(Defs.flat(vel).normalized(), 60.0)))
		_fly(dt, out, climb, deg_to_rad(35.0), 2.5, 1.0)
	else:
		var ahead := _track_point(along + _spd * 0.9)
		_fly(dt, ahead - position, minf(0.45, maxf(_hold_y(run_y), _clear_gamma(_run, 35.0))), 1.2, 3.0)
	Paradrop.plane_tick(self, along)
	if not gone and (Defs.flat(position - target).length() > 540.0 or life_t > 40.0):
		world.despawn(self)


## (server) Anti-aircraft fire finding a transport: it is a marked aircraft
## like any sortie (air_hit), and Paradrop counts what went down with it.
func aircraft_hit(dmg: float, src: Variant) -> void:
	air_hit(dmg, src if src is Entity else null)


## A transport is a big, slow target; anything else is what Entity says.
func hit_factor() -> float:
	return 1.3 if drop != "" else 1.0


func center_point() -> Vector3:
	return position if drop != "" else super()


func exposed_points() -> Array:
	return [position] if drop != "" else super()


const JET_BREAK := 2.2
## A bomb run's height over the target (BOMB_THROW is worked out for it).
const JET_ALT := 60.0


const BOMB_DRAG := 1.25
## Where a bomb released at the jet's speed and height ends up (metres ahead).
const BOMB_THROW := 70.0


func _bomb(dt: float) -> void:
	vel = _bomb_step(vel, dt)
	var np := position + vel * dt
	var ground := world.terrain.ray_ground(position, np)
	if not ground.is_empty():
		np = ground.position
	if not ground.is_empty() or np.y <= world.ground_y(np) + 0.3:
		var src: Entity = world.entity(thrower_id) if thrower_id != 0 else null
		world.combat.explode(Vector3(np.x, world.ground_y(np) + 0.3, np.z), {"dmg": 220.0, "radius": 10.0, "fling": 15.0, "at": 300.0, "top": true, "src": src, "team": team, "by": by, "size": 2.6, "track": 0.6, "struct_mult": 3.0})
		world.despawn(self)
		return
	position = np


static func _bomb_step(v: Vector3, dt: float) -> Vector3:
	v.y -= 9.8 * dt
	var k := exp(-BOMB_DRAG * dt)
	v.x *= k
	v.z *= k
	return v


func _ballistic(dt: float) -> void:
	if held_by:
		if held_by.gone or held_by.life != Soldier.Life.ALIVE:
			held_by = null
			flying = true
			vel = Vector3.ZERO
		else:
			position = held_by.position + Vector3(0, 1.3, 0) + Defs.dir_of(held_by.rotation.y) * 0.3
	elif flying:
		var np := position + vel * dt
		vel.y -= GRAVITY * dt
		var r := world.combat.ray(position, np)
		if not r.is_empty():
			var n: Vector3 = r.normal
			vel = vel.bounce(n) * 0.35
			np = r.position + n * 0.06
		if np.y <= world.ground_y(np) + 0.06:
			np.y = world.ground_y(np) + 0.06
			if vel.y < 0.0:
				vel.y = -vel.y * 0.25
				vel.x *= 0.5
				vel.z *= 0.5
			if absf(vel.y) < 1.2 and Vector2(vel.x, vel.z).length() < 0.7:
				flying = false
				vel = Vector3.ZERO
		position = np
	if ptype == ProjectileKind.FRAG:
		fuse -= dt
		if fuse <= 0.0:
			if not SoldierBrain.smothered(self):
				world.combat.explode(position, {"dmg": 150.0, "radius": 6.0, "fling": 9.0, "at": 0.0, "src": world.entity(thrower_id), "team": team, "by": by, "size": 1.0, "vfx": "frag"})
			world.despawn(self)
	else:
		if not flying or life_t > 1.6:
			smoke_t += dt
			if smoke_t < 22.0:
				smoke_r = minf(6.5, smoke_t * 2.6)
			else:
				smoke_r = maxf(0.0, smoke_r - dt * 1.5)
			if smoke_t > 27.0:
				world.despawn(self)


func _rocket(dt: float) -> void:
	vel.y -= 1.5 * dt
	var np := position + vel * dt
	var src: Entity = world.entity(thrower_id)
	var ex: Array = src.get_exclude() if src else []
	var r := world.combat.ray(position, np, ex)
	var boom := Vector3.INF
	if not r.is_empty():
		boom = r.position
	elif np.y <= world.ground_y(np) + 0.05:
		boom = Vector3(np.x, world.ground_y(np) + 0.1, np.z)
	elif life_t > 2.5:
		boom = np
	if boom != Vector3.INF:
		var at := 450.0 if ptype == ProjectileKind.RECOILLESS else 380.0
		world.combat.explode(boom, {"dmg": 110.0, "radius": 4.0, "fling": 8.0, "at": at, "dir": vel.normalized(), "track": 0.25 if ptype == ProjectileKind.RECOILLESS else 0.2, "src": src, "team": team, "by": by, "size": 1.0, "struct_mult": 2.0})
		if ptype == ProjectileKind.RECOILLESS or not src is Vehicle:
			world.fx_event([Fx.ROCKET_HIT, boom, vel.normalized()])
		world.despawn(self)
		return
	position = np


func shell_pos(k: float) -> Vector3:
	if ptype in [ProjectileKind.AC105, ProjectileKind.AC40, ProjectileKind.AC25]:
		return origin.lerp(target, k)  # straight down from the gunship
	# a shell flies under gravity alone, so how long it's up says how high it
	# went (FireMission: a naval gun's flat fire stays low); a rocket's motor and a missile fly their own arcs
	var apex := 10.0 + Defs.flat(target - origin).length() * 0.25 if ptype == ProjectileKind.GRAD or ptype == ProjectileKind.NUKE else FireMission.apex_of(shell_t)
	return origin.lerp(target, k) + Vector3(0, apex * 4.0 * k * (1.0 - k), 0)


func is_shell() -> bool:
	return ptype in [ProjectileKind.MORTAR, ProjectileKind.MORTAR_SMOKE, ProjectileKind.MORTAR_ILLUM, ProjectileKind.GRAD, ProjectileKind.ARTY, ProjectileKind.NAVAL, ProjectileKind.AC105, ProjectileKind.AC40, ProjectileKind.AC25, ProjectileKind.NUKE]


## Mortar shells follow a fixed high arc to their (already scattered) impact point.
func _shell() -> void:
	var k := life_t / maxf(0.1, shell_t)
	if splash_call and shell_t - life_t <= FireMission.SPLASH_LEAD:
		# the fire direction centre's warning to the observer: watch for it now
		splash_call = false
		world.send_msg(team, "info", "Splash, over.", aim_at if aim_at != Vector3.INF else target)
		world.stat("fm_splash")
	if k < 1.0:
		var next := shell_pos(k)
		var ground := world.terrain.ray_ground(position, next)
		if ground.is_empty():
			position = next
			return
		target = ground.position
	if ptype == ProjectileKind.MORTAR_ILLUM:
		# the time fuze bursts it over the target: out comes the flare on its chute
		# (`target` is the burst point; struck short, it bursts where it hit)
		world.flares.burst(target, team)
		world.despawn(self)
		return
	if ptype == ProjectileKind.NUKE:
		world.rules.nuke.detonate(target, team, by)
		world.despawn(self)
		return
	var src: Entity = world.entity(thrower_id) if thrower_id != 0 else null
	match ptype:
		ProjectileKind.GRAD:
			world.combat.explode(target, {"dmg": 150.0, "radius": 7.0, "fling": 10.0, "at": 120.0, "top": true, "src": src, "team": team, "by": by, "size": 1.6, "struct_mult": 2.0})
			world.despawn(self)
			return
		ProjectileKind.ARTY:
			world.combat.explode(target, {"dmg": 230.0, "radius": 10.0, "fling": 14.0, "at": 220.0, "top": true, "src": src, "team": team, "by": by, "size": 2.3, "struct_mult": 3.0})
			world.despawn(self)
			return
		ProjectileKind.NAVAL:
			# a 16-inch shell: nearly a tonne, most of it steel - a crater you
			# could hide a truck in, houses flattened round it
			world.combat.explode(target, {"dmg": 380.0, "radius": 13.0, "fling": 18.0, "at": 420.0, "top": true, "src": src, "team": team, "by": by, "size": 2.6, "struct_mult": 4.0})
			world.despawn(self)
			return
		ProjectileKind.AC105:
			world.combat.explode(target, {"dmg": 220.0, "radius": 8.5, "fling": 13.0, "at": 300.0, "top": true, "src": src, "team": team, "by": by, "size": 2.0, "struct_mult": 2.5})
			world.despawn(self)
			return
		ProjectileKind.AC40:
			world.combat.explode(target, {"dmg": 95.0, "radius": 3.8, "fling": 6.0, "at": 140.0, "top": true, "src": src, "team": team, "by": by, "size": 0.85, "struct_mult": 1.5})
			world.despawn(self)
			return
		ProjectileKind.AC25:
			world.combat.explode(target, {"dmg": 50.0, "radius": 1.8, "fling": 0.0, "at": 70.0, "top": true, "src": src, "team": team, "by": by, "size": 0.38, "struct_mult": 1.0})
			world.despawn(self)
			return
	if ptype == ProjectileKind.MORTAR:
		world.combat.explode(target, {"dmg": 130.0, "radius": 6.5, "fling": 9.0, "at": 80.0, "top": true, "src": src, "team": team, "by": by, "size": 1.2, "struct_mult": 2.0})
	else:
		# (a white phosphorus round: its burst, then the smoke it leaves)
		world.fx_event([Fx.WP, target])
		world.spawn("projectile", {"ptype": ProjectileKind.SMOKE, "team": team, "pos": target + Vector3(0, 0.2, 0), "vel": Vector3.ZERO, "thrower": thrower_id, "fuse": 0.0, "by": by})
	world.despawn(self)


## Guided missile: lofts for a top attack and steers onto the target.
func _atgm(dt: float) -> void:
	var tgt: Entity = world.entity(tgt_id)
	if tgt and not tgt.gone:
		# the operator steers it onto what he can see: smoke in between and it
		# flies on blind to where he last had it
		if fmod(life_t, 0.25) < dt:
			var op: Entity = world.entity(thrower_id)
			if op != null and not op.gone and world.combat.smoke_blocks(op.position + Vector3(0, 1.5, 0), tgt.center_point()):
				tgt_id = 0
				world.stat("atgm_lost_in_smoke")
		if tgt_id != 0:
			target = tgt.center_point()
	var to := target - position
	var aim := target
	if Defs.flat(to).length() > 16.0:
		aim += Vector3(0, minf(9.0, Defs.flat(to).length() * 0.18), 0)
	var want := (aim - position).normalized()
	var cur := vel.normalized()
	var ang := cur.angle_to(want)
	if ang > 0.001:
		cur = cur.slerp(want, clampf(2.2 * dt / ang, 0.0, 1.0))
	var spd := minf(48.0, vel.length() + 20.0 * dt)
	vel = cur * spd
	var np := position + vel * dt
	var src: Entity = world.entity(thrower_id)
	var r := world.combat.ray(position, np, src.get_exclude() if src else [])
	var boom := Vector3.INF
	if not r.is_empty():
		boom = r.position
	elif np.y <= world.ground_y(np) + 0.05:
		boom = Vector3(np.x, world.ground_y(np) + 0.1, np.z)
	elif life_t > 7.0 or position.distance_to(target) < 0.8:
		boom = np
	if boom != Vector3.INF:
		var blast := {"dmg": 90.0, "radius": 3.5, "fling": 7.0, "at": 520.0, "dir": vel.normalized(), "top": vel.y < -0.3, "track": 0.25, "src": src, "team": team, "by": by, "size": 1.1, "struct_mult": 2.0}
		var hull := world.combat.ent_of(r.get("collider")) as Vehicle
		if hull != null and hull.is_tracked() and hull.weight() >= 2:
			blast["hull_normal"] = r.normal  # (it bursts on her plate: no earth is thrown up)
		world.combat.explode(boom, blast)
		world.despawn(self)
		return
	position = np


## Torpedo. Fired from a tube on deck it drops into the sea with a splash,
## settles a couple of metres down and runs out on the course it was set
## (a gyro angle: the tube needn't point at the target), out to where it was
## aimed to meet its target - the point he'll have steamed to by then. From
## there its seeker is awake: it turns, slowly, onto the nearest hull it hears
## ahead of it. It runs until it strikes a hull (it bursts under her keel:
## see Warship.torpedo_hit), runs into the shallows, or runs out of fuel and
## sinks. It strikes whatever hull is in its way, a friend's too, once it's
## clear of the ship that fired it.
## (host, torpedo) The hull the seeker last heard, and whether a decoy has
## drawn it off: it runs on blind, straight, till it hits or runs out.
var _heard_id := -1
var _decoyed := false


func _torpedo(dt: float) -> void:
	var lv := WaterMap.LEVEL
	if position.y > lv - 0.1:
		# still falling from the tube
		vel.y -= 9.8 * dt
		position += vel * dt
		if position.y <= lv:
			position.y = lv - 0.2
			vel = Defs.flat(vel).normalized() * Warship.TORPEDO_SPEED * 0.5
			world.fx_event([Fx.SOUND, "splash", position])
		return
	var run := Defs.flat(position - origin).length()
	var fwd := Defs.flat(vel).normalized()
	var spd := minf(Warship.TORPEDO_SPEED, vel.length() + 8.0 * dt)
	# the seeker: awake past the point it was set to run to, it homes on a
	# hull in its cone - the one it was fired at, if it can still hear her
	if run > Defs.flat(target - origin).length() - 30.0 or run > 160.0:
		var tgt: Vehicle = null if _decoyed else Warship.torpedo_seek(self, fwd)
		if tgt != null and _heard_id != tgt.eid:
			# a new hull in the seeker's ear: a warship that tows a noisemaker
			# (Warship.decoyed) may pull it off for good
			_heard_id = tgt.eid
			if Warship.decoyed(self, tgt):
				_decoyed = true
				tgt = null
		if tgt != null:
			var want := Defs.flat(tgt.position - position).normalized()
			var turn := clampf(fwd.signed_angle_to(want, Vector3.UP), -0.45 * dt, 0.45 * dt)
			fwd = fwd.rotated(Vector3.UP, turn)
	vel = fwd * spd
	var np := position + vel * dt
	np.y = move_toward(position.y, lv - Warship.TORPEDO_DEPTH, 1.5 * dt)
	var hit := Warship.torpedo_strikes(self, position, np)
	if hit != null:
		Warship.torpedo_hit(self, hit, np)
		world.despawn(self)
		return
	if not world.nav.boat_ok(np) or run > Warship.TORPEDO_RANGE:
		# into the shallows (it buries itself in the bank and goes off) or out
		# of fuel (it sinks, as a spent torpedo is made to)
		if not world.nav.boat_ok(np):
			world.combat.explode(Vector3(np.x, lv, np.z), {"dmg": 90.0, "radius": 5.0, "fling": 6.0, "at": 0.0, "src": world.entity(thrower_id), "team": team, "by": by, "size": 1.6})
		world.stat("torpedo_miss")
		world.despawn(self)
		return
	position = np


## Surface-to-air missile: fast, it turns hard onto the aircraft and bursts
## beside it on a proximity fuse. What kind it is (its `mk`: a gun vehicle's,
## a shoulder-fired one, a SAM truck's) decides how it flies and what it
## carries (AirDefence.MISSILES). One that flares have drawn off flies at the
## flares as they fall and bursts among them.
func _sam(dt: float) -> void:
	var md := AirDefence.missile(mk)
	var tgt: Entity = world.entity(tgt_id)
	if _lure != Vector3.INF:
		tgt = null
		target = _lure + Vector3(0, -4.0 * (life_t - _lure_t), 0)
	elif tgt and not tgt.gone:
		target = tgt.center_point()
	var lit := life_t - float(md.ignite)
	if lit < 0.0:
		# thrown clear and not yet alight: it goes where it was thrown, and starts to fall
		vel.y -= 9.8 * dt
	else:
		var want := (target - position).normalized()
		var cur := vel.normalized()
		var ang := cur.angle_to(want)
		# (its fins steer it by the air going past them: barely at all as it leaves
		# the tube, fully once it is going at half its speed, so it flies straight
		# out and then comes round onto the target)
		var bite := clampf(vel.length() / (float(md.speed) * 0.5), 0.12, 1.0)
		if ang > 0.001:
			cur = cur.slerp(want, clampf(float(md.turn) * bite * dt / ang, 0.0, 1.0))
		# (the motor comes up to full thrust over its first moments alight)
		var thrust := clampf(lit / maxf(float(md.ramp), 0.01), 0.25, 1.0)
		vel = cur * minf(float(md.speed), vel.length() + float(md.accel) * thrust * dt)
	var np := position + vel * dt
	var ground := world.terrain.ray_ground(position, np)
	if not ground.is_empty():
		np = ground.position
	# (it covers metres a tick: the fuse goes by how near this tick's flight passes)
	var pass_d := Defs.dist_point_segment(target, position, np)
	if ground.is_empty() and _lure != Vector3.INF and pass_d < 3.5:
		# among the flares: the fuse fires on nothing
		world.fx_event([Fx.EXPLODE, np, float(md.size), "he"])
		world.despawn(self)
		return
	var near := ground.is_empty() and tgt != null and not tgt.gone and pass_d < (5.0 if tgt is Projectile else 3.2)
	if near:
		AirDefence.of(world).warhead(self, tgt, target)
		world.despawn(self)
		return
	if not ground.is_empty() or life_t > float(md.life) or np.y < world.ground_y(np) + 0.1:
		var src: Entity = world.entity(thrower_id)
		world.combat.explode(np, {"dmg": float(md.dmg), "radius": float(md.radius), "fling": 2.0, "at": 0.0, "src": src, "team": team, "by": by, "size": float(md.size), "struct_mult": 0.5})
		world.despawn(self)
		return
	position = np


## (host, a SAM) Flares have its seeker: it steers for them from here on.
func lure(at: Vector3) -> void:
	_lure = at
	_lure_t = life_t


# --- support aircraft under fire -------------------------------------------------------
# A sortie is a Projectile, and nothing shot at those until air defence was
# told which of them are aircraft. mark_air_target is that telling: anything
# that flies a run (the strike jets, the gun runs, the orbiting gunships, and
# whatever else is added: a transport, a drop) calls it once on the host and
# is from then on a target for missiles and anti-aircraft guns. What happens
# when it's hit is here too.

## (host) Makes this aircraft a target for air defence: `hp_` is what it takes
## to bring it down (a gun vehicle's missile does 260, a shoulder-fired one
## 200, a SAM truck's 420: AirDefence.MISSILES), `flares` how many salvoes of
## decoy flares it carries, `abort` the share of its hp below which it breaks
## off its run and goes home (0: it presses on until it's shot down).
func mark_air_target(hp_frac: float, flares := 0, abort := 0.5) -> void:
	if not srv or hp_frac <= 0.0:
		return
	air_hp = hp_frac
	air_max = hp_frac
	air_abort = abort
	flares_left = flares
	var ad := AirDefence.of(world)
	if not self in ad.sorties:
		ad.sorties.append(self)


## (host) A warhead or a burst of cannon shells has hit it. True if that
## brought it down.
func air_hit(dmg: float, src: Entity = null) -> bool:
	if not srv or gone or air_hp <= 0.0:
		return false
	air_hp -= dmg
	world.stat("sortie_hit")
	if drop != "":
		world.stat("para_plane_hit")
	if air_hp <= 0.0:
		if drop != "":
			Paradrop.plane_down(self, src)  # (the men still aboard go with it)
		else:
			_shot_down()
		return true
	if not _aborted and air_hp < air_max * air_abort:
		_aborted = true
		_break_off()
	return false


## What the radio calls it: the aircraft's name from the support it flies.
func air_name() -> String:
	for k: Variant in Defs.SUPPORT:
		var sd: Dictionary = Defs.SUPPORT[k]
		if mk != "" and String(sd.get("model", "")) == mk:
			return String(sd.name).get_slice(" ", 0) + " " + String(sd.name).get_slice(" ", 1)
	return "Aircraft"


## Hit hard, the pilot gives it up: a jet jettisons what it hasn't dropped
## and breaks away, a gun run pulls off, an orbiting gunship rolls out and
## leaves its station. (aborted(): for a run of another kind to ask.)
func _break_off() -> void:
	world.stat("sortie_driven_off")
	world.send_msg(team, "alert", "%s hit by air defence - breaking off!" % air_name(), position)
	world.send_msg(1 - team, "info", "Enemy %s hit - it's breaking off." % air_name(), position)
	match ptype:
		ProjectileKind.JET:
			if sight <= 0.0:
				fuse = 0.0
		ProjectileKind.A10:
			if _phase < 3:
				_phase = 3
		ProjectileKind.AC130:
			# (its orbit ends here; every player's copy flies it out from the same moment)
			stay = clampf(life_t - AC_IN, 0.1, on_station())
			world.push_props(self, {"stay": stay})


## (host) Has air defence driven this aircraft off its run.
func aborted() -> bool:
	return _aborted


## It comes apart in the air: the fireball, the word on both radios, and
## nothing more from it (bombs already falling fall on).
func _shot_down() -> void:
	world.stat("sortie_shot_down")
	world.fx_event([Fx.EXPLODE, position, 2.6, "fuel"])
	world.fx_event([Fx.DEBRIS, position, Color(0.2, 0.2, 0.2), 14])
	world.send_msg(team, "alert", "%s shot down at %s!" % [air_name(), Defs.grid_ref(position)], position)
	world.send_msg(1 - team, "info", "Enemy %s shot down!" % air_name(), position)
	world.despawn(self)


## Whatever armour it's coming at sees the launch (and pops smoke).
func _warn_target() -> void:
	var tgt: Entity = world.entity(tgt_id) if tgt_id != 0 else null
	if tgt is Vehicle:
		(tgt as Vehicle).threatened(position)
		return
	var dir := vel.normalized()
	for v in world.vehicles_near(position + dir * 40.0, 45.0):
		if v.team == team or v.gone:
			continue
		var to: Vector3 = v.position - position
		if to.length() < 100.0 and to.normalized().dot(dir) > 0.97:
			v.threatened(position)
			return


func pick_up(s: Soldier) -> void:
	held_by = s
	flying = false
	vel = Vector3.ZERO


## Kicked away along the ground.
func kick(_s: Soldier, v: Vector3) -> void:
	flying = true
	vel = v
	thrown_back += 1
	position.y = maxf(position.y, world.ground_y(position) + 0.15)
	smothered_by = null


func release_throw(s: Soldier, pos: Vector3) -> void:
	held_by = null
	flying = true
	team = s.team
	thrower_id = s.eid
	thrown_back += 1
	var from := s.position + Vector3(0, 1.7, 0)
	position = from
	world.grenades.changed()
	vel = world.combat.ballistic_vel(from, pos)


func write_state(b: StreamPeerBuffer) -> void:
	put_v3(b, position)
	b.put_u8(int(clampf(smoke_r * 20.0, 0.0, 255.0)))
	b.put_u8(1 if flying else 0)


func read_state(b: StreamPeerBuffer) -> void:
	net_pos = get_v3(b)
	smoke_r = b.get_u8() / 20.0
	flying = b.get_u8() == 1
	if ptype == ProjectileKind.JET or ptype == ProjectileKind.A10:
		_read_flight()


var _snap_t := -1.0  # (client) the last snapshot of a manoeuvring aircraft: when,
var _snap_p := Vector3.ZERO  # where,
var _snap_v := Vector3.ZERO  # and how fast it had been going


## (client) A manoeuvring aircraft's velocity and bank aren't sent: they follow
## from where it was in the last two snapshots (taken on the host's clock), and
## the bank from how fast it's turning, tan(bank) = V omega / g.
func _read_flight() -> void:
	var t: float = world.time
	var dt := t - _snap_t
	if _snap_t >= 0.0 and dt > 0.005 and dt < 1.0:
		var v := (net_pos - _snap_p) / dt
		if v.length() < 400.0:
			if _snap_v.length() > 1.0 and Defs.flat(v).length() > 1.0:
				var omega := Defs.flat(_snap_v).signed_angle_to(Defs.flat(v), Vector3.UP) / dt
				bank = lerpf(bank, clampf(atan(omega * v.length() / G), -1.4, 1.4), 0.35)
			vel = v
			_snap_v = v
	_snap_t = t
	_snap_p = net_pos


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("projectiles", t0)


func _view_process(dt: float) -> void:
	if not world.has_view or model == null:
		return
	if ptype == ProjectileKind.JET or ptype == ProjectileKind.BOMB:
		if not srv:
			if ptype == ProjectileKind.BOMB:
				vel = _bomb_step(vel, dt)
			net_pos += vel * dt
			position = position.lerp(net_pos, 1.0 - exp(-dt * 10.0)) if position.distance_to(net_pos) < 25.0 else net_pos
		if ptype == ProjectileKind.JET:
			_pose_model(dt, vel, bank)
		else:
			var fw := vel.normalized()
			if absf(fw.y) < 0.98:
				model.look_at(model.global_position + fw, Vector3.UP)
			if _ballute:
				_ballute_view(dt)
		if _vm:
			for pv: Variant in _vm.wheels:
				(pv as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * 40.0)  # the propeller
		return
	if ptype == ProjectileKind.A10:
		_a10_view(dt)
		return
	if ptype == ProjectileKind.AC130:
		_ac130_view(dt)
		return
	if ptype == ProjectileKind.TORPEDO:
		_torpedo_view(dt)
		return
	if is_shell():
		if ptype in [ProjectileKind.AC105, ProjectileKind.AC40, ProjectileKind.AC25] and not _visual_launch_bound:
			_visual_launch_bound = true
			var aircraft := world.entity(thrower_id) as Projectile
			if aircraft != null:
				var muzzle: Vector3 = aircraft.muzzle_world(ptype)
				if muzzle != Vector3.INF:
					_visual_launch_offset = muzzle - origin
		if not srv:
			life_t += dt
			position = shell_pos(clampf(life_t / maxf(0.1, shell_t), 0.0, 1.0))
		if not _whistled and shell_t - life_t < (2.0 if ptype in [ProjectileKind.ARTY, ProjectileKind.NAVAL] else (4.0 if ptype == ProjectileKind.NUKE else 1.4)) and ptype in [ProjectileKind.MORTAR, ProjectileKind.GRAD, ProjectileKind.ARTY, ProjectileKind.NAVAL, ProjectileKind.NUKE]:
			_whistled = true
			if ptype == ProjectileKind.NAVAL:
				Sfx.play("arty_whistle", target, 9.0, 0.72)  # (a heavier shell, a deeper rush: "like a freight train")
			elif ptype == ProjectileKind.NUKE:
				Sfx.play("arty_whistle", target, 14.0, 0.55)  # (the warhead's shriek coming down, deeper and longer)
			elif ptype == ProjectileKind.ARTY:
				Sfx.play("arty_whistle", target, 6.0, 1.0)
			else:
				Sfx.play("whistle", target, 2.0 if ptype == ProjectileKind.MORTAR else 4.0, 1.0 if ptype == ProjectileKind.MORTAR else 0.8)
		var k := clampf(life_t / maxf(0.1, shell_t), 0.0, 1.0)
		model.position = _visual_launch_offset * (1.0 - k)
		if srv:
			# (drawn where it is between ticks, not stepping down the sky)
			var kv := clampf((life_t - (1.0 - world.simulation_fraction()) * World.SIMULATION_STEP * Engine.time_scale) / maxf(0.1, shell_t), 0.0, 1.0)
			model.position += shell_pos(kv) - position
		var nxt := shell_pos(minf(1.0, k + 0.02))
		if nxt.distance_to(position) > 0.01:
			model.look_at(model.global_position + (nxt - position), Vector3.UP if absf((nxt - position).normalized().y) < 0.98 else Vector3.RIGHT)
		if _streak:
			_streak_view(nxt.distance_to(shell_pos(k)) / maxf(0.02 * shell_t, 0.001))
		if ptype == ProjectileKind.GRAD:
			_grad_view()
		elif trail:
			_trail_along(0.3)
		return
	if not srv:
		position = position.lerp(net_pos, 1.0 - exp(-dt * 20.0)) if position.distance_to(net_pos) < 15.0 else net_pos
	if _tumbler:
		_grenade_view(dt)
	if ptype in [ProjectileKind.ROCKET, ProjectileKind.ATGM, ProjectileKind.RECOILLESS, ProjectileKind.SAM] and vel.length() > 0.1:
		var fwd := vel.normalized()
		if absf(fwd.dot(Vector3.UP)) < 0.98:
			model.look_at(model.global_position + fwd, Vector3.UP)
		if _flame:
			if srv:
				# (drawn where it is between ticks, not jumping 2-3 m a tick)
				model.position = vel * ((world.simulation_fraction() - 1.0) * World.SIMULATION_STEP * Engine.time_scale)
			if ptype == ProjectileKind.ATGM:
				_atgm_view(dt)
			if not _fins.is_empty():
				_fin_view(dt)
			var burning := _burning(dt)
			if _shouldered():
				_corkscrew_view()
				_pass_by()
			if burning:
				_motor_view()
			elif _unlit and world.fx.gunfx:
				_lay_smoke()  # (the booster's last smoke, from the tube to where the motor lights)
		if _beacon:
			_beacon.scale = Vector3.ONE * _beacon_r * (0.8 + 0.4 * randf())
		if is_instance_valid(_wire):
			_wire.pay_out(_beacon.global_position if _beacon else model.global_position)
		if not srv:
			net_pos += vel * dt
	if smoke_fx and smoke_screen_due():
		world.fx.vfx.projectiles.set_smoke_screen(smoke_fx, smoke_r)


## (view) Whether its smoke screen must be set again: only when the cloud has
## grown or thinned, or the effects settings it's drawn by have changed. For
## most of its burn it holds its full size, and setting the same size on the
## emitter and the fog every frame still had them brought up to date for the
## renderer, at some 35 us a cloud a frame on Low.
func smoke_screen_due() -> bool:
	var shown := Vector3(smoke_r, Settings.fx_mult(), 1.0 if Settings.get_v("vol_fog") else 0.0)
	if shown == _smoke_shown:
		return false
	_smoke_shown = shown
	return true


func on_despawn() -> void:
	if is_instance_valid(_wire):
		_wire.cut(_beacon.global_position if _beacon and model and model.is_inside_tree() else position)
		_wire = null
	if srv and ptype == ProjectileKind.SAM and world.air_defence:
		world.air_defence.missile_gone(self)
	if is_instance_valid(_gun_smoke):
		Vfx.set_emitting(_gun_smoke, false)
		var gs := _gun_smoke
		get_tree().create_timer(3.0).timeout.connect(gs.queue_free)
		_gun_smoke = null
	# let the exhaust trail drift away instead of vanishing with the rocket
	if is_instance_valid(trail) and world.fx and world.fx.vfx:
		var gp := trail.global_position
		trail.reparent(world.fx.vfx)
		trail.global_position = gp
		Vfx.set_emitting(trail, false)
		get_tree().create_timer(float(trail.get(&"lifetime")) + 0.2).timeout.connect(trail.queue_free)
		trail = null


func _build_model() -> void:
	ProjectileModels.build(self)


# --- grenades in the air and on the ground ------------------------------------------------
# A thrown grenade is a small dark thing turning over in the air, hard to see
# and worth seeing: it is drawn a little over life size, it tumbles as it
# flies, its burning fuze leaves the thinnest thread of smoke along its arc,
# and each time it comes down it knocks up a little dust (and is heard). A
# smoke grenade lands, pops, and spins on the ground with the smoke forced
# out of its vents in a jet before the cloud has built.

## Drawn this much over life size (as the shells are: see _build_model).
const GRENADE_DRAWN := 1.7
var _tumbler: Node3D  # the grenade itself, turning inside `model`
var _tumble_axis := Vector3.RIGHT
var _seen_at := Vector3.INF  # (view) where it was drawn last frame,
var _seen_vel := Vector3.ZERO  # how fast it was seen to be going,
var _bounce_wait := 0.0  # and how long since it was last heard to land
var _wisp_t := 0.0
var _hiss := -1.0  # (view) a smoke grenade: seconds since it began to burn


## (view) The safety lever springs off as it leaves his hand.
func _spoon_off() -> void:
	if not (world.fx and world.fx.gunfx) or world.fx._cam_d(position) > 70.0:
		return
	var fw := Defs.flat(vel).normalized()
	var side := fw.cross(Vector3.UP)
	var v := vel * 0.35 + side * randf_range(1.2, 2.2) * (1.0 if randf() < 0.5 else -1.0) + Vector3(0, randf_range(1.5, 2.5), 0)
	world.fx.gunfx.chunk(position, v, Vector3(0.016, 0.004, 0.085), randf_range(14.0, 22.0), Color(0.24, 0.25, 0.22), world.ground_y(position), 30.0, 0.6, 0.0, true)
	Sfx.play("spoon", position, -14.0, randf_range(0.92, 1.1))


## (view) A grenade or smoke grenade drawn where it is between ticks, turning
## over while it flies, and what it does to the ground when it lands on it.
func _grenade_view(dt: float) -> void:
	var airborne := flying and held_by == null
	if srv and airborne:
		# (drawn where it is between ticks, as the rockets are)
		model.position = vel * ((world.simulation_fraction() - 1.0) * World.SIMULATION_STEP * Engine.time_scale)
	else:
		model.position = Vector3.ZERO
	var at := model.global_position
	var gy := world.ground_y(at)
	var seen := Vector3.ZERO
	if _seen_at != Vector3.INF and dt > 0.0001:
		seen = (at - _seen_at) / dt
	var came := at - _seen_at if _seen_at != Vector3.INF else Vector3.ZERO
	_seen_at = at
	_bounce_wait += dt
	var near := world.fx != null and world.fx.gunfx != null and world.fx._cam_d(at) < 110.0
	# it struck something: it was coming down (or at a wall) and now it isn't
	var lost := _seen_vel - seen
	if _bounce_wait > 0.14 and _seen_vel.length() > 2.0 and seen.length() < 40.0 and (lost.y < -2.0 or Defs.flat(lost).length() > 3.5) and lost.length() > 0.45 * _seen_vel.length():
		_bounce_wait = 0.0
		if near:
			_grenade_knock(at, gy, _seen_vel)
	_seen_vel = _seen_vel.lerp(seen, 1.0 - exp(-dt * 30.0)) if seen.length() < 40.0 else Vector3.ZERO
	var speed := _seen_vel.length()
	if airborne and speed > 0.6:
		# end over end, faster the harder it was thrown; slower once it's rolling
		_tumbler.rotate(_tumble_axis, dt * clampf(speed * 1.3, 3.0, 17.0))
	if ptype == ProjectileKind.FRAG:
		_wisp_t -= dt
		if near and held_by == null and came.length() < 3.0:
			# the delay fuze burning down: a thread of smoke laid along the way it
			# came this frame (not a string of beads), a slow curl once it lies still
			var n := clampi(int(came.length() / 0.1), 0, 12)
			if n == 0 and _wisp_t <= 0.0:
				n = 1
				_wisp_t = 0.1
			for i in n:
				var on := at - came * (float(i) / float(maxi(n, 1))) + Vector3(0, 0.05, 0)
				world.fx.gunfx.puff(on, GunFx._jit(0.06), 0.03, randf_range(0.08, 0.12), randf_range(0.55, 0.9), Color(0.82, 0.82, 0.8, 0.28), 3.0, 0.22, 0.0, 0.7)
	elif smoke_r > 0.0 and smoke_r < 6.4:
		# a smoke grenade burning: the pop, then the jet from its vents, the can
		# skittering round on the ground from the thrust of it
		if _hiss < 0.0:
			_hiss = 0.0
			Sfx.play("smoke_pop", at, -3.0, randf_range(0.94, 1.06))
			if near:
				world.fx.gunfx.flash(at + Vector3(0, 0.08, 0), 0.22, 0.05, Color(1.0, 0.9, 0.75, 0.8))
		_hiss += dt
		if _hiss < 4.5:
			_tumbler.rotate(Vector3.UP, dt * 9.0 * exp(-_hiss * 0.5))
			_wisp_t -= dt
			if near and _wisp_t <= 0.0:
				_wisp_t = 0.035
				var jet := (_tumbler.global_basis.y.normalized() * Vector3(1, 0.3, 1) + Vector3(0, 0.55, 0)).normalized()
				world.fx.gunfx.puff(at + jet * 0.12, jet * randf_range(3.0, 6.5) + GunFx._jit(0.5), 0.05, randf_range(0.45, 0.8), randf_range(0.9, 1.5), Color(0.76, 0.76, 0.74, 0.36), 4.0, 0.5, 0.0, 0.9)


## (view) It lands: a knock, a spurt of dust and a few grains off the ground.
func _grenade_knock(at: Vector3, gy: float, v: Vector3) -> void:
	var hard := clampf(v.length() / 9.0, 0.15, 1.0)
	Sfx.play("grenade_bounce", at, lerpf(-16.0, -5.0, hard), randf_range(0.9, 1.12))
	if at.y - gy > 0.6:
		return  # (off a wall: the knock, no dust)
	var g := world.fx.gunfx
	var on := Vector3(at.x, gy + 0.03, at.z)
	var along := Defs.flat(v) * 0.12
	for i in 2:
		g.puff(on, along + Vector3(0, 0.5, 0) + GunFx._jit(0.4), 0.05, randf_range(0.2, 0.34) * (0.6 + hard), randf_range(0.7, 1.1), Color(GunFx.SOIL.r, GunFx.SOIL.g, GunFx.SOIL.b, 0.34 * (0.5 + hard)), 3.5, 0.08, 0.0, 0.6)
	for i in int(2.0 + 4.0 * hard):
		g.grit(on, (along * 1.5 + Vector3(0, randf_range(1.2, 2.6), 0) + GunFx._jit(1.2)) * (0.5 + hard), randf_range(0.3, 0.5), Color(GunFx.SOIL_GRIT.r, GunFx.SOIL_GRIT.g, GunFx.SOIL_GRIT.b, 0.85), 0.01, 0.02, 1.6, gy)


# --- shells coming down -------------------------------------------------------------------
# A shell in the air is a dark blur: on film a mortar bomb's last second is a
# smear a few metres long, not a shape. So each has its true form for when it
# is caught close or slow at the top of its arc, and a streak behind it as
# long as the eye would smear it at the speed it is going.

const STREAK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 col : source_color = vec4(0.1, 0.1, 0.095, 0.5);
void fragment() {
	// thick and dark at the shell, thinning away to nothing behind it
	float x = UV.x * 2.0 - 1.0;
	ALBEDO = col.rgb;
	ALPHA = col.a * (1.0 - x * x) * pow(UV.y, 1.8);
}
"""
var _streak: Node3D


## (view) The streak as long as the shell goes in a thirtieth of a second.
func _streak_view(speed: float) -> void:
	_streak.visible = speed > 12.0
	_streak.scale = Vector3(1.0, 1.0, clampf(speed / 30.0, 0.3, 6.0))


## (view) The torpedo's track on the surface: the exhaust and the churn of its
## screws come up as a line of bubbles, white water drawn out behind it for a
## hundred metres - what a lookout sees coming, too late to turn.
func _torpedo_view(dt: float) -> void:
	if not srv:
		position = position.lerp(net_pos, 1.0 - exp(-dt * 12.0)) if position.distance_to(net_pos) < 15.0 else net_pos
		net_pos += vel * dt
	var fwd := Defs.flat(vel)
	if fwd.length() > 0.5:
		model.look_at(model.global_position + fwd.normalized(), Vector3.UP)
	var wv: WaterView = world.fx.vfx.water_view() if world.fx and world.fx.vfx else null
	if wv == null or position.y > WaterMap.LEVEL - 0.1:
		return
	var lv := Vector3(position.x, WaterMap.LEVEL, position.z)
	var f := fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	# (the bubbles rise a little astern of where the torpedo is by the time they
	# surface; running under the water, she throws no bow wave)
	wv.wake(eid, lv - f * 7.0, lv - f * 1.0, 0.35, maxf(fwd.length(), 1.0), 0.8, visible, true)


# --- rockets in flight -----------------------------------------------------------------
# What a rocket at night looks like on film: not the rocket, which is a dark
# stick, but its motor - a small white-hot flame at the nozzle, flickering - and
# the dense white smoke it pours out, lit orange for a few metres behind the
# motor and fading to grey (and by night into the dark) behind that. The motor
# lights the ground only just under it. So: a flame, a trail that grows thick
# and lies along the flight path, the flame's light on that smoke (AirLights,
# in the browser too), and, after dark, a small harsh light that moves with
# the flame and reaches only a few metres.

## How big each one is (an RPG round about a metre; a missile larger).
const ROCKET_SIZE := {"rocket": 1.0, "recoilless": 0.9, "atgm": 1.15, "sam": 1.6}
## How fast each flies once its motor's up to speed (m/s; see _rocket, _atgm, _sam).
const ROCKET_TOP := {"rocket": 60.0, "recoilless": 90.0, "atgm": 48.0, "sam": 95.0}
const MOTOR_LIGHT := Color(1.0, 0.66, 0.34)
## The motor's light on the ground: reach (m) and strength at night.
const MOTOR_REACH := 3.0
const MOTOR_ENERGY := 2.4
const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.55, 0.2);
uniform float intensity = 4.0;
void fragment() {
	// a soft-edged glow: brightest through the thick of the flame, white at its heart
	float k = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	k = k * k;
	ALBEDO = mix(col, vec3(1.0, 0.96, 0.88), k * k) * intensity * k;
}
"""
var _flame: Node3D
var _motor_sz := 1.0  # (view) how big its flame and smoke are drawn
var _unlit := false  # (view) a missile thrown out of its tube, its flight motor not yet alight
var _air_t := 0.0  # (view) how long it has been seen flying
var _ramp := 1.0  # (view) how far its motor has come up to full thrust
var _motor_light: OmniLight3D
var _motor_e := 0.0
var _motor_was := Vector3.INF
var _body: Node3D  # (view) the round itself, inside `model`: an anti-tank missile rolls in it
var _beacon: MeshInstance3D  # (view) a missile's tracking flare, a recoilless round's tracer
var _beacon_r := 0.0  # (view) its size, flickering about this
var _wire: GuideWire  # (view) a guided missile's control wires, paid out behind it
var _motor_hiss: AudioStreamPlayer3D  # (view) a shoulder-fired rocket's motor, heard from where it is
var _flame_len := 1.0  # (view) its flame drawn this much longer: an RPG's streams back over its tail
var _fins: Array[Node3D] = []  # (view) an RPG's folding fins, on their hinges
var _rail := false  # (view) a helicopter's rocket: lit on the rail, not kicked out of a tube


## Drawn this much over life size, as the shells are: a hand's-breadth round
## at a hundred metres is otherwise a speck.
const ROCKET_DRAWN := 1.35
const ATGM_DRAWN := 1.25


var _ballute: Node3D  # (view) a bomb's air bag, behind it on its tether


## (view) The bag fills as it streams out behind, and then shakes in the air.
func _ballute_view(dt: float) -> void:
	_air_t += dt
	var k := clampf(_air_t / 0.35, 0.0, 1.0)
	var fill := k * k * (3.0 - 2.0 * k)
	var t := _air_t + float(eid) * 0.37
	var breathe := 1.0 + 0.04 * sin(t * 23.0)
	_ballute.scale = Vector3(lerpf(0.2, 1.0, fill) * breathe, lerpf(0.2, 1.0, fill) * breathe, lerpf(0.3, 1.0, fill))
	_ballute.rotation = Vector3(sin(t * 13.0) * 0.05 + sin(t * 31.0) * 0.02, cos(t * 11.0) * 0.05 + sin(t * 27.0) * 0.02, 0.0) * fill


## How long a Grad's motor burns (s): it is all used in the first part of the
## climb, and the rocket flies the rest of its arc on what it was given.
const GRAD_BURN := 1.8


## (view) A Grad in flight: its motor alight while it burns, then out.
func _grad_view() -> void:
	if _flame == null or not _flame.visible:
		return
	if life_t < GRAD_BURN:
		_motor_view()
		return
	_flame.visible = false
	if trail:
		Vfx.set_emitting(trail, false)


## (view) How long after it leaves the tube its motor lights (s). A missile
## thrown out of its tube (AirDefence "ignite"); an RPG grenade, kicked out
## by its booster charge, coasts a dozen metres before its sustainer lights,
## so the firer isn't in the blast; a recoilless gun's round, rocket-
## assisted, lights some twenty metres out; an anti-tank missile's launch
## motor burns out in the tube and its flight motor lights a few metres on.
## A helicopter's rocket is lit on the rail.
func _ignite_after() -> float:
	match ptype:
		ProjectileKind.SAM:
			return float(AirDefence.missile(mk).ignite)
		ProjectileKind.ROCKET:
			return 0.0 if _rail else 0.2
		ProjectileKind.RECOILLESS:
			return 0.22
		ProjectileKind.ATGM:
			return 0.25
	return 0.0


## (view) Fired from a man's shoulder or a crew's tube and flying on its own
## fins, with nothing steering it: an RPG, an AT4, a recoilless round.
func _shouldered() -> bool:
	return ptype in [ProjectileKind.ROCKET, ProjectileKind.RECOILLESS] and not _rail


## (view) Nothing holds such a rocket quite straight. Its motor pushes a hair
## off its middle while the canted fins turn it, so once it lights it screws
## its way through the air round the line it was aimed along, and its smoke
## hangs there afterwards drawn out in a loose spiral. How far off that line
## it is `on` seconds after lighting (m, across and up), no two alike: a hand's
## breadth or two, so it still goes in where it was fired at.
const SCREW := 0.42
static func corkscrew(on: float, salt: float) -> Vector2:
	if on <= 0.0:
		return Vector2.ZERO
	var wide := SCREW * smoothstep(0.0, 0.3, on) * (0.72 + 0.28 * sin(on * 5.3 + salt * 2.1))
	var a := salt + on * 27.0 + 0.8 * sin(on * 7.0 + salt)
	return Vector2(cos(a), sin(a)) * wide


func _corkscrew_view() -> void:
	var off := corkscrew(_air_t - _ignite_after(), float(eid % 29) * 0.7)
	_body.position = Vector3(off.x, off.y, 0.0)


const PASS_PEAK := 0.42  # s into "rpg_by" that it is loudest: when the rocket is level with him
const PASS_REACH := 16.0  # m: wider of him than this it's only heard going by
var _pass_heard := false


## (view) One going past close by: the rush of it, timed to be loudest as it
## draws level, and a shudder in the view if it's very near. Not for the
## man beside the tube, who has just heard it go.
func _pass_by() -> void:
	if _pass_heard or vel.length() < 1.0:
		return
	var ear := Sfx.ear_at()
	if ear == Vector3.INF:
		return
	var due := (ear - model.global_position).dot(vel) / vel.length_squared()
	if due > PASS_PEAK:
		return  # (still coming)
	_pass_heard = true
	if due <= 0.0 or (_air_t < 0.05 and due < 0.15):
		return
	var at := model.global_position + vel * due
	var miss := at.distance_to(ear)
	if miss < PASS_REACH:
		Sfx.rush(at, miss / PASS_REACH, PASS_PEAK - due)
		if world.pilot and world.pilot.cview and world.pilot.cview.s != null:
			world.pilot.cview.rocket_past(at, 1.0 - miss / PASS_REACH)
		elif world.cam and Settings.get_v("shake"):
			world.cam.shake(0.3 * pow(1.0 - miss / PASS_REACH, 2.0), due)


## (view) How long its motor burns once lit (s), 0 for the whole flight. An
## RPG's sustainer and a recoilless round's assist are spent in a second or
## so, and it flies the rest of the way dark on what they gave it; a pod
## rocket's motor burns a little longer; a small heat-seeker's a couple of
## seconds (AirDefence "burn"), so a long shot coasts the last of the way at
## the end of its trail. An anti-tank missile burns until it's there.
func _burn_for() -> float:
	match ptype:
		ProjectileKind.SAM:
			return float(AirDefence.missile(mk).get("burn", 0.0))
		ProjectileKind.ROCKET:
			return 1.4 if _rail else 1.0
		ProjectileKind.RECOILLESS:
			return 0.8
	return 0.0


## (view) Is its motor alight this frame. Until it lights it is seen leaving
## dark, in a puff of the gas that threw it if it's a missile out of a
## canister; then the motor lights with a flash (a missile's with a bang as
## well), and its flame grows from a lick at the nozzle to the full plume as
## the thrust comes up (AirDefence "ramp"); when it is spent the flame gutters
## and goes out.
func _burning(dt: float) -> bool:
	var ign := _ignite_after()
	if _air_t == 0.0 and _unlit and world and world.fx:
		_flame.visible = false
		if trail:
			Vfx.set_emitting(trail, false)
		if ptype == ProjectileKind.SAM:
			world.fx._puff("smoke", global_position)
	_air_t += dt
	if _air_t < ign:
		return false
	if _unlit:
		_unlit = false
		_flame.visible = true
		if trail:
			Vfx.set_emitting(trail, true)
		_motor_was = Vector3.INF
		var g: GunFx = world.fx.gunfx if world and world.fx else null
		if ptype == ProjectileKind.SAM:
			if is_inside_tree():  # (a round in a unit test has no world to be heard in)
				Sfx.play("launch", global_position, -2.0)
			if g and vel.length() > 0.1:
				g.launch_blast(_flame.global_position, vel.normalized(), world.fx._cam_d(global_position))
		elif g:
			_light_up(g)
	var on := _air_t - ign
	var burn := _burn_for()
	if burn > 0.0 and on > burn:
		if _flame.visible:
			_flame.visible = false
			if trail:
				Vfx.set_emitting(trail, false)
			if _motor_hiss:
				_motor_hiss.stop()
		return false
	if ptype == ProjectileKind.SAM:
		_ramp = clampf(on / maxf(float(AirDefence.missile(mk).ramp), 0.01), 0.2, 1.0)
	else:
		_ramp = clampf(on / 0.06, 0.3, 1.0)  # (it catches in a twentieth of a second)
	if burn > 0.0:
		_ramp *= clampf((burn - on) / 0.2, 0.25, 1.0)  # (and a spent one gutters out)
	return true


## (view) The motor catching: a spurt of flame and a little smoke at the
## nozzle, and a flash, a few metres out from where it was fired; and the
## roar of it, after the bang of the launch.
func _light_up(g: GunFx) -> void:
	var p := _flame.global_position
	if _shouldered():
		# (the motor's own hiss goes with it, rising as it comes and falling as it goes)
		_motor_hiss = Sfx.make_loop_player("rpg_burn", 9.0, 0.0)
		_motor_hiss.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		_flame.add_child(_motor_hiss)
	else:
		Sfx.play("launch", p, -7.0, 1.2)
	var d := vel.normalized() if vel.length() > 0.1 else Vector3.FORWARD
	g.flash(p, 0.35 * _motor_sz, 0.05, GunFx.HOT)
	g.flame(p, -d * 0.6, 0.18 * _motor_sz, 0.06, GunFx.HOT)
	g.light(p, 2.0, 6.0)
	if world.fx._cam_d(p) < 160.0:
		for i in 3:
			g.puff(p, -d * randf_range(2.0, 5.0) + GunFx._jit(1.2), 0.15, randf_range(0.5, 0.8), randf_range(1.0, 1.6), Color(0.66, 0.64, 0.6, 0.35), 3.0, 0.2)


## (view) An RPG's fins, held folded by the tube, flick out on their springs
## in the first couple of metres, a touch past square before they settle; with
## them out it starts its slow spin (they're canted).
const FIN_FOLD := 1.4
func _fin_view(dt: float) -> void:
	var u := clampf((_air_t - 0.015) / 0.06, 0.0, 1.0)
	var fold := FIN_FOLD * (1.0 - u) * (1.0 - u) - (0.12 * sin(u * PI) if u < 1.0 else 0.0)
	for i in _fins.size():
		_fins[i].rotation.z = PI * 0.25 + PI * 0.5 * i + fold
	if u >= 1.0:
		_body.rotate_object_local(Vector3.BACK, dt * 9.0)


## (view) An anti-tank missile rolls slowly as it flies (its wings are canted
## to make it), and weaves a little about the line to the target as the
## guidance nudges it back: its tail flare and its smoke trace the weave.
func _atgm_view(dt: float) -> void:
	_body.rotate_object_local(Vector3.BACK, dt * 5.5)
	var t := _air_t + float(eid % 17) * 0.61
	var w := 0.16 * clampf(_air_t / 0.6, 0.0, 1.0)
	_body.position = Vector3(sin(t * 4.1) * w, sin(t * 3.3 + 1.0) * w * 0.7, 0.0)


## (view) The flame flickers and the light with it; the smoke of a frame
## lies along the whole way the motor flew in it (the trail's emitter, a box
## that long behind the nozzle), so it's a line and not a string of beads
## however far a frame carries the rocket.
func _motor_view() -> void:
	var f := (0.8 + 0.35 * randf()) * lerpf(0.5, 1.0, _ramp)
	_flame.scale = Vector3(f, f, (0.7 + 0.6 * randf()) * _ramp * _flame_len)
	if _motor_light:
		_motor_light.light_energy = _motor_e * (0.7 + 0.5 * f * f)
	if world.fx.gunfx:
		_lay_smoke()
		if _shouldered():
			_shed_fire()
	elif trail:
		_trail_along(_flame.position.z + 0.15)


## (view) Its trail's emitter, a box down the model's Z from `z0` aft, made as
## long as the way the model came this frame, so the smoke of a frame lies
## along the whole of it: a line and not a string of beads.
func _trail_along(z0: float) -> void:
	var at := model.global_position
	var step := minf(at.distance_to(_motor_was), 12.0) if _motor_was != Vector3.INF else 0.0
	_motor_was = at
	Vfx.pm_set(trail, &"emission_box_extents", Vector3(0.03, 0.03, step * 0.5))
	# (GPU particles start from where the emitter was last frame: there the
	# box reaches forward to where it is now; CPU ones, from now)
	trail.position.z = z0 + step * (-0.5 if trail is GPUParticles3D else 0.5)


## (view) The motor's smoke, laid along the way the nozzle came this frame: a
## puff every foot or so however far a frame carries the rocket, so the trail
## is one unbroken line. Each is thrown a little off the line by the jet's own
## turbulence, glows for an instant where it leaves the nozzle, and swells and
## thins as the wind takes it - a rope at the rocket, a ragged drifting band
## a second behind it.
func _lay_smoke() -> void:
	var sz: float = minf(_motor_sz, 2.2) * lerpf(0.6, 1.0, _ramp)
	var at: Vector3 = _flame.global_position
	if _motor_was == Vector3.INF or at.distance_to(_motor_was) > 14.0:
		_motor_was = at
		return
	var came := at - _motor_was
	var step := came.length()
	if step < 0.2:
		return
	if world.fx._cam_d(at) > 260.0:
		_motor_was = at
		return
	var g: GunFx = world.fx.gunfx
	var back := -came / step
	if _shouldered():
		_lay_rocket_smoke(g, came, step, back)
		_motor_was = at
		return
	# (a Grad's thicker smoke takes fewer: a salvo has several burning at once,
	# and the puffs are shared out of one ring. An anti-tank round's is a
	# thin rope at the nozzle, so it takes finer puffs closer together; it
	# burns for a second or two, a missile longer but slower)
	var fine := ptype in [ProjectileKind.ROCKET, ProjectileKind.RECOILLESS, ProjectileKind.ATGM]
	var gap := 0.75 if ptype == ProjectileKind.GRAD else (0.16 if fine else 0.3)
	var r0 := (0.11 if fine else 0.26) * sz
	var n := clampi(int(step / gap), 1, 40)
	for i in n:
		var on := _motor_was + came * ((float(i) + randf()) / float(n))
		g.puff(on, back * randf_range(1.0, 3.0) + GunFx._jit(0.45), r0, randf_range(0.7, 1.1) * sz, randf_range(1.7, 2.9), Color(0.72, 0.72, 0.7, 0.4), 2.6, 0.22, 0.0, 0.85, 0.0, 0.05 if not fine else 0.025)
	_motor_was = at


## (view) A shoulder-fired rocket's smoke is what the eye remembers of it: a
## thick white rope right behind the motor, and out of it a band that stays in
## the air for seconds after the rocket has hit, slowly opening and sagging
## off down the wind, tying the man who fired to what he fired at. Before the
## motor lights there is only the booster's thin grey wisp. Skimming the
## ground, it drags the dust up after it.
func _lay_rocket_smoke(g: GunFx, came: Vector3, step: float, back: Vector3) -> void:
	var lit := not _unlit
	var thick := lerpf(0.7, 1.0, _ramp) if lit else 0.45
	if lit:
		var n := clampi(int(step / 0.17), 1, 40)
		for i in n:
			var on := _motor_was + came * ((float(i) + randf()) / float(n))
			g.puff(on, back * randf_range(1.0, 4.0) + GunFx._jit(0.5), 0.11, randf_range(0.34, 0.6) * thick, randf_range(1.0, 1.8), Color(0.82, 0.81, 0.79, 0.42), 2.6, 0.2, 0.0, 0.85, 0.0, 0.035)
	# (the band that stays: fewer, each its own slow drift, so it frays. Laid by
	# the metre flown, not the frame, or a fast machine would lay it thicker)
	_band += step / (0.34 if lit else 0.5)
	var bands := mini(int(_band), 40)
	_band -= float(int(_band))
	for i in bands:
		var on := _motor_was + came * ((float(i) + randf()) / float(bands))
		g.trail_puff(on, back * randf_range(0.5, 2.5) + GunFx._jit(0.55), 0.14 * thick, randf_range(0.5, 1.2) * thick, randf_range(4.0, 9.5), Color(0.8, 0.79, 0.77, randf_range(0.2, 0.38) * thick), 1.7, 0.05)
	var gy := g.ground_y(_motor_was)
	if _motor_was.y - gy < 2.2 and world.fx._cam_d(_motor_was) < 120.0:
		_dust += step / 1.5
		while _dust >= 1.0:
			_dust -= 1.0
			var on := _motor_was + came * randf()
			g._pick_ground(Vector3(on.x, gy, on.z))
			g.trail_puff(Vector3(on.x, gy + 0.1, on.z), -back * randf_range(1.0, 4.0) + GunFx._jit(0.8), 0.25, randf_range(0.7, 1.2), randf_range(1.8, 3.2), Color(g._soil.r, g._soil.g, g._soil.b, 0.22), 2.2, 0.15)


var _band := 0.0  # (view) lasting smoke still owed for the way it has flown
var _dust := 0.0  # (view) and dust off the ground under it


## (view) Its motor spits: burning grains blown out of the nozzles and left
## behind, and a glare round the flame that makes it a light and not a spark.
func _shed_fire() -> void:
	var at := _flame.global_position
	if world.fx._cam_d(at) > 160.0:
		return
	var g: GunFx = world.fx.gunfx
	var d := vel.normalized()
	g.flash(at - d * 0.1, 0.34 * _ramp, 0.02, GunFx.HOT)
	g.flash(at, 0.95 * _ramp, 0.02, Color(1.0, 0.66, 0.34, 0.16))
	_spit += get_process_delta_time() * 70.0
	while _spit >= 1.0:
		_spit -= 1.0
		g.spark(at, d * randf_range(8.0, 34.0) + GunFx._jit(4.0), randf_range(0.15, 0.5), Color(1.0, 0.56, 0.2, 0.85), 0.013, 0.012, 2.4, 6.0, g.ground_y(at))


var _spit := 0.0  # (view) grains still owed for the time since the last


# --- eyes in the sky -------------------------------------------------------------------

const JET_SIGHT := 70.0  # a strike jet: the pilot and his targeting pod, a broad swath under him
const GUNRUN_SIGHT := 55.0  # low and busy on a gun run, he sees less of it
const ORBIT_SIGHT := 70.0  # an orbiting gunship or drone: its sensor turret, staring at the circle
const BELOW_SIGHT := 40.0  # and the ground it's flying over
const PHOTO_EVERY := 0.45
const PHOTO_LINGER := 6.0  # how long a recon pass's pictures go on showing what was there


## Support aircraft spot for their side as they fly (see Vision): a fast jet
## the ground round it, a gun run less, an orbiting gunship the circle its
## sensor turret watches while it's on station, and the ground below it. A
## recon flight's camera sees a broad strip either side of its track.
func add_eyes(out: PackedVector3Array) -> void:
	match ptype:
		ProjectileKind.JET:
			if Defs.in_map(position, -40.0):
				out.append(Vector3(position.x, position.z, sight if sight > 0.0 else JET_SIGHT))
		ProjectileKind.A10:
			if Defs.in_map(position, -40.0):
				out.append(Vector3(position.x, position.z, GUNRUN_SIGHT))
		ProjectileKind.AC130:
			if life_t > AC_IN and life_t < AC_IN + on_station():
				out.append(Vector3(target.x, target.z, sight if sight > 0.0 else ORBIT_SIGHT))
			out.append(Vector3(position.x, position.z, BELOW_SIGHT))


## Which way an aircraft is flying, on the ground (an orbit's comes from its
## circle: clients aren't sent its velocity).
func heading() -> Vector3:
	if ptype == ProjectileKind.AC130:
		return Defs.flat(SupportRuns.orbit_pos(self, life_t + 0.1) - SupportRuns.orbit_pos(self, life_t)).normalized()
	return Defs.flat(vel).normalized()


## A recon pass leaves its pictures behind: the strip it has flown over goes
## on showing for a few seconds while they're read (Rules.add_mark).
func _photograph(dt: float) -> void:
	_mark_t -= dt
	if _mark_t > 0.0 or team < 0 or not Defs.in_map(position, -sight):
		return
	_mark_t = PHOTO_EVERY
	world.rules.add_mark(team, position, sight, PHOTO_LINGER)


# --- A-10 gun run (the run itself: SupportRuns) -------------------------------------------
# The gun is fixed in the nose, so the pilot aims it with the whole aircraft: he
# runs in at height, pushes over into a shallow dive with the target in his
# sight, opens fire at slant range and walks the burst through it by easing
# the nose up, then pulls off in a climbing turn before he's low over the
# bursts.

const A10_SPEED := 58.0
const A10_START := -420.0
const A10_ALT := 70.0  # run-in height over the target
const A10_ROLL_IN := 0.21  # rad (12 degrees): the sight line down to the target where he pushes over
const A10_RANGE := 165.0  # slant range at which the burst starts
const A10_BURST := 1.0
const A10_STRIP := 18.0  # the rounds walk +-18 m through the target
const A10_CLIMB := 0.42  # rad: the pull-off climb
const A10_BREAK := 1.7  # rad: how far round he turns coming off


## The run-in heading (the client has only the heading it was launched on).
func heading_run() -> Vector3:
	return _run if _run != Vector3.ZERO else Defs.flat(vel).normalized()


func _a10_view(dt: float) -> void:
	if not srv:
		net_pos += vel * dt
		position = position.lerp(net_pos, 1.0 - exp(-dt * 10.0)) if position.distance_to(net_pos) < 25.0 else net_pos
	_pose_model(dt, vel, bank)
	var el := _fire_el if srv else (world.time - fire_at if fire_at >= 0.0 else -1.0)
	var firing := el >= 0.0 and el < A10_BURST
	var fw := model.global_basis * Vector3.FORWARD
	var nose := position + fw * 7.6 + Vector3(0, -0.3, 0)
	if _vm and is_instance_valid(_vm.mg_tip) and _vm.mg_tip.is_inside_tree():
		nose = _vm.mg_tip.global_position  # the model's own gun muzzle
	if _gun_smoke:
		Vfx.set_emitting(_gun_smoke, firing)
		_gun_smoke.global_position = nose
	if firing:
		if _gun_sound_delay == -1.0:
			# the shells (950 m/s) arrive well before the sound (343 m/s)
			_gun_sound_delay = 0.55
		if randf() < 0.7 and world.fx:
			var side := Defs.flat(fw).normalized().cross(Vector3.UP)
			var aim := SupportRuns.a10_pip(self, clampf(el / A10_BURST, 0.0, 1.0)) + side * randf_range(-3.0, 3.0)
			world.fx._tracer(nose, aim, 3.5, 1.4)
			world.fx._flash(nose, 0.04, 2.2)
	if _gun_sound_delay > 0.0:
		_gun_sound_delay = maxf(0.0, _gun_sound_delay - dt)
		if _gun_sound_delay == 0.0:
			Sfx.play_far("brrt", 2.0, 1.0, maxf(0.0, (world.cam.focus_pos.distance_to(target) if world.cam else 0.0) - 40.0))


# --- AC-130 (its orbit and guns: SupportRuns) ---------------------------------------------

const AC_R := 165.0
const AC_ALT := 88.0
const AC_SPEED := 40.0  # slow enough that the pylon turn round AC_R is banked about 45 degrees
const AC_ON_STATION := 26.0
const AC_IN := 5.0  # s: the straight run-in before it rolls into the orbit
const AC_ROLL := 2.0  # s: rolling into the turn, and out of it
const AC_OUT := 10.0  # s: flying off before it's gone
const AC_GUNS := {
	"ac105": {"every": 3.4, "burst": 1, "gap": 0.0, "T": 2.6, "spread": 2.5, "snd": "ac105", "vol": 5.0},
	"ac40": {"every": 2.3, "burst": 3, "gap": 0.38, "T": 1.8, "spread": 2.2, "snd": "ac40", "vol": 0.0},
	"ac25": {"every": 3.8, "burst": 14, "gap": 0.07, "T": 1.35, "spread": 3.2, "snd": "", "vol": 0.0},
}


## How long an orbit stays over the target (a drone keeping watch, longer).
func on_station() -> float:
	return stay if stay > 0.0 else AC_ON_STATION


## Other orbiting aircraft's weapons: a VTOL gunship's 30 mm and rockets, an
## armed drone's guided missiles (they come down like shells, steeply).
const GUNSETS := {
	"blackfish": {
		"ac105": {"every": 5.2, "burst": 1, "gap": 0.0, "T": 2.4, "spread": 2.8, "snd": "ac105", "vol": 4.0},
		"ac40": {"every": 2.6, "burst": 3, "gap": 0.4, "T": 1.7, "spread": 2.4, "snd": "ac40", "vol": 0.0},
		"ac25": {"every": 3.2, "burst": 16, "gap": 0.06, "T": 1.3, "spread": 3.4, "snd": "", "vol": 0.0},
	},
	"xian": {
		"ac25": {"every": 2.6, "burst": 10, "gap": 0.09, "T": 1.3, "spread": 3.0, "snd": "", "vol": 0.0},
		"grad": {"every": 5.0, "burst": 4, "gap": 0.25, "T": 1.6, "spread": 4.5, "snd": "", "vol": 0.0},
	},
	"greyhawk": {
		"ac40": {"every": 4.2, "burst": 1, "gap": 0.0, "T": 2.0, "spread": 1.2, "snd": "", "vol": 0.0},
	},
	"none": {},  # an unarmed drone keeping watch
}


## The same bank and heading as the rendered airframe, also available headless.
func aircraft_pose() -> Transform3D:
	var fw := heading()
	return Transform3D(flight_basis(fw, SupportRuns.orbit_bank(self, life_t)), position)


func aircraft_muzzle(weapon: String) -> Vector3:
	var kind := mk if mk != "" else "ac130"
	var local := VehicleSockets.point(kind, weapon)
	if local == Vector3.INF:
		local = VehicleSockets.point(kind, "mg" if weapon == "ac25" else "gun")
	return aircraft_pose() * local if local != Vector3.INF else position


func muzzle_world(weapon: String) -> Vector3:
	if _vm == null or model == null or not model.is_visible_in_tree():
		return Vector3.INF
	var tip: Node3D = _vm.weapon_tips.get(weapon, _vm.mg_tip if weapon == "ac25" else _vm.gun_tip)
	return tip.global_position if tip else Vector3.INF


func _ac130_view(dt: float) -> void:
	if not srv:
		life_t += dt
		position = SupportRuns.orbit_pos(self, life_t)
	# banked left into the turn, the guns on the target
	model.global_basis = flight_basis(SupportRuns.orbit_pos(self, life_t + 0.1) - SupportRuns.orbit_pos(self, life_t), SupportRuns.orbit_bank(self, life_t))
	if _vm:
		for w: Variant in _vm.wheels:
			(w as Node3D).rotate_object_local(Vector3(0, 0, 1), dt * 40.0)
	if _drone:
		var d := world.cam.cam.global_position.distance_to(position) if world.cam else 200.0
		var fade := clampf(minf(life_t / 3.0, (AC_IN + on_station() + AC_OUT - life_t) / 4.0), 0.0, 1.0)
		_drone.volume_db = linear_to_db(maxf(0.0005, fade * clampf(1.0 - (d - 60.0) / 400.0, 0.15, 1.0) * 0.35))
