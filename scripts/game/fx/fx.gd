class_name Fx
extends Node3D
## Client-side effects driven by server events: gunfire (GunFx), explosions,
## speech bubbles, dropped rifles, debris and falling trees.

const SHOT := 0
const EXPLODE := 1
const SAY := 2
const RIFLE_DROP := 3
const DEBRIS := 4
const CANNON := 5
const RICOCHET := 6
const SOUND := 7
const LAUNCH := 8
const MELEE := 9
const TREE_FALL := 10
const DELIVER := 11
const MORTAR := 12
const SUPPORT := 13
const FAR_SOUND := 14
const DIE := 15
const FIRE := 16  # a grass fire: [FIRE, pos, radius, seconds]
const BURNT_OUT := 17  # something burnt through falls in: [BURNT_OUT, pos, half extents, yaw]
const SINK := 18  # a boat founders: [SINK, eid, pos]
const UNIT_HIT := 19  # [UNIT_HIT, eid, world direction, normalized strength]
const FLARE := 20  # an illumination flare bursts: [FLARE, id, burst point, burst time, burn, swing phase, team] (Flares)
const DECOYS := 27  # an aircraft fires a salvo of decoy flares: [DECOYS, eid, where it is, its velocity] (AirDefence)
const FIREBRAND := 29  # a burning ember carried off a fire on the wind: [FIREBRAND, from, where it lands] (Fires._brands)
const COOK_OFF := 30  # a round cooking off in a burning wreck: [COOK_OFF, pos, strength 0..1, seconds of flame jet (0 none)] (Fires.cook)
const COLLAPSE := 28  # masonry comes down in a cloud of its own dust: [COLLAPSE, pos, half extents, yaw, colour]
const WP := 31  # a white phosphorus round bursts on the ground: [WP, where] (a mortar's smoke round, Projectile)
const QUARRY := 32  # a bored man takes a shot at an animal: [QUARRY, eid, his random number, who tells him off (-1 nobody)] (SoldierTemperament.incident)
const NUKE := 34  # a nuclear burst: [NUKE, ground zero] (Nuke, NukeFx)
const NAVAL_GUN := 35  # a warship's gun fires: [NAVAL_GUN, muzzle, direction, size (1 a cruiser's 5-inch, 2 a battleship's 16-inch)] (Warship)
const EMOTE := 33  # a feeling shows over someone's head for a few seconds: [EMOTE, eid, Personality.MOOD_*] (World.emote)

const CANNON_TRACER_SPEED := 950.0
## A burst's flash in the volumetric fog, by day and by night (its
## light_volumetric_fog_energy): enough after dark for a soft glow in the damp
## air round it, too little by day to make a ball of the haze.
const BURST_FOG := Vector2(0.5, 4.0)

static func cannon_flight(from: Vector3, to: Vector3) -> float:
	return from.distance_to(to) / CANNON_TRACER_SPEED


## What a round struck, as a SHOT event carries it: it decides what flies off.
const HIT_DIRT := 1
const HIT_FLESH := 2
const HIT_METAL := 3
const HIT_WOOD := 4
const HIT_STONE := 5
const HIT_SAND := 6  # sandbags, earthworks
const HIT_LEAVES := 7  # a hedge, a tree's crown

var world: World
var gunfx: GunFx
var talk: Array = []  # what's being said right now: [eid, text, born msec, seconds]; the HUD draws it
var moods: Array = []  # feelings showing right now: [eid, Personality.MOOD_*, born msec]; the HUD draws them
var _movers: Array = []  # [node, vel, spin, t, life, rest]
var _lights: Array = []
var _light_i := 0
var vfx: Vfx
## Frames drawn with every effect lit before the loading screen may go, and
## frames gone at most.
const WARM_DRAWN := 3
const WARM_FRAMES := 240
var _warm_drawn := -1  # frames drawn, and gone, when the effects were lit (-1: not yet)
var _warm_frame := 0


func _ready() -> void:
	if not world.has_view:
		return
	vfx = Vfx.new()
	vfx.name = "Vfx"
	vfx.world = world
	add_child(vfx)
	gunfx = GunFx.new()
	gunfx.name = "GunFx"
	gunfx.world = world
	gunfx.vfx = vfx
	add_child(gunfx)
	var ahead := VehiclesAhead.new()
	ahead.name = "VehiclesAhead"
	ahead.world = world
	add_child(ahead)
	_prewarm.call_deferred()
	# (none in the browser build: the first time a light falls on something, the
	# browser compiles that thing's shaders again for it, a hitch mid-battle)
	for i in (0 if Vfx.gl else 8):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.35)
		l.omni_range = 14.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = BURST_FOG.y  # (a burst's flash blooms in mist, haze and smoke: set by the light, see _light)
		l.add_to_group(&"fx_light")  # (Atmosphere may lend it a shadow: Shadows from fire and flares)
		l.set_meta(&"air_flash", true)  # (AirLights hears of its flashes as they happen)
		add_child(l)
		_lights.append(l)


## (loading) Whether the loading screen still waits for the effects to be drawn
## their first time, which it sets going: their pipelines compile in the frame
## that draws them (five seconds of it on a Mac's first start). Drawn once the
## battle was under way, its clock ran on meanwhile, and the player came to it
## six seconds late.
func warming() -> bool:
	if vfx == null or Vfx.gl:
		return false  # (the browser shows its battle only once it's loaded: _prewarm)
	if _warm_drawn < 0:
		_warm_drawn = Engine.get_frames_drawn()
		_warm_frame = Engine.get_process_frames()
		_light_all()
		return true
	# (a covered window draws nothing: it isn't waited for long)
	return Engine.get_frames_drawn() - _warm_drawn < WARM_DRAWN and Engine.get_process_frames() - _warm_frame < WARM_FRAMES


## Whether every effect has been lit once by now.
func lit() -> bool:
	return _warm_drawn >= 0


func _prewarm() -> void:
	await get_tree().process_frame
	# (once the view is built: lit while the battle was still being built, the
	# effects were hidden again before a frame drew them, and their pipelines
	# compiled as the battle began, on a Mac's first start one frame of six to
	# eight seconds. A battle still loading does it itself: warming)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(world) and not world.loaded and _warm_drawn < 0 and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	if is_instance_valid(world) and _warm_drawn < 0:
		_warm_drawn = Engine.get_frames_drawn()
		_light_all()


## Every effect lit once, close in front of the eye behind the loading screen.
func _light_all() -> void:
	vfx.apply_lighting()
	var at := world.cam.focus_pos if world.cam else Vector3.ZERO
	var ahead := at
	if world.cam and world.cam.cam:
		# (on the eye's own line, close in front of it, behind the loading
		# screen: under the ground at the focus, they fell outside the view
		# when it looks down steeply, were culled and never compiled)
		var eye := world.cam.cam.global_transform
		ahead = eye.origin - eye.basis.z * 10.0
	vfx.prewarm(ahead + Vector3(0, 30.0, 0))  # (it lights them 30 m under where it's told)
	gunfx.prewarm(ahead + Vector3(0, 40.0, 0))  # (and the gun effects 40 m under)


func _puff(kind: String, pos: Vector3, dir := Vector3.UP) -> void:
	vfx.puff(kind, pos, dir)


func stats_text() -> String:
	return "%s  talk %d  movers %d  decals %d" % [gunfx.stats_text() if gunfx else "", talk.size(), _movers.size(), vfx._decals.size() if vfx else 0]


func _visible_at(p: Vector3) -> bool:
	return world.cam == null or world.cam.cam.global_position.distance_to(p) < 230.0


## The tank vents above the running gear. The optional fifth field of EXPLODE
## keeps that point on the hull when it is close to the ground (the sixth is
## the hull's normal, the seventh how long after the event the burst is shown).
static func tank_knockout(at: Vector3) -> Array:
	return [EXPLODE, at, 1.35, "fuel", true]


func play(ev: Array, blast_bus := &"Effects") -> void:
	if not world.has_view:
		return
	if int(ev[0]) == EXPLODE and ev.size() > 6 and float(ev[6]) > 0.0:
		# a round the eye is still following out to it: the burst when it lands
		_later.append([_clock + float(ev[6]), ev.slice(0, 4), blast_bus])
		return
	if world.director:
		match int(ev[0]):
			SHOT:
				world.director.note(ev[2], 0.15)
			EXPLODE:
				world.director.note(ev[1], 2.5 * float(ev[2]))
			CANNON, MORTAR:
				world.director.note(ev[1], 1.5)
			LAUNCH:
				world.director.note(ev[1], 1.0)
	var wl: Wildlife = world.atmo.wildlife if world.atmo else null
	if wl and wl.level > 0:
		# the birds go up at gunfire, and everything runs from a shell; what a
		# round or a blast catches dies (for the eye only: the round flies on)
		match int(ev[0]):
			SHOT:
				wl.shot(ev[1], ev[2])
				wl.startle(ev[1], 40.0)
			EXPLODE:
				wl.blast(ev[1], float(ev[2]))
				wl.startle(ev[1], 55.0 + 30.0 * float(ev[2]))
			CANNON, MORTAR:
				wl.startle(ev[1], 75.0)
			LAUNCH:
				wl.startle(ev[1], 45.0)
			FIRE:
				wl.fire(ev[1], float(ev[2]), float(ev[3]))
			TREE_FALL:
				wl.startle(ev[1], 25.0)
	match int(ev[0]):
		SHOT:
			_shot(_muzzle_of(ev, 5, ev[1], false), ev[2], int(ev[3]), String(ev[4]), world.entity(int(ev[5])) if ev.size() > 5 else null)
		EXPLODE:
			if ev.size() > 5 and bool(ev[4]):
				hull_strike(ev[1], ev[5], blast_bus)
			_explode(ev[1], float(ev[2]), String(ev[3]) if ev.size() > 3 else "he", blast_bus, ev.size() > 4 and bool(ev[4]))
		SAY:
			_say(int(ev[1]), String(ev[2]))
		QUARRY:
			_quarry(world.entity(int(ev[1])), int(ev[2]), int(ev[3]))
		EMOTE:
			_emote(int(ev[1]), int(ev[2]))
		DIE:
			var ds := world.entity(int(ev[1])) as Soldier
			if ds and world.phys:
				world.phys.ragdoll(ds, ev[2], int(ev[3]), ev[4] if ev.size() > 4 else Vector3.ZERO)
		UNIT_HIT:
			var victim := world.entity(int(ev[1]))
			var man := victim as Soldier
			if man and man.model and man.visible:
				man.model.motion.react(man.global_basis.inverse() * (ev[2] as Vector3), float(ev[3]))
				if man.model.skinned:
					man.model.skinned.hit(ev[2], float(ev[3]))
					world.stat("skinned_hit")
			elif victim is Vehicle and victim.visible:
				(victim as Vehicle).impact_react(ev[2], float(ev[3]))
		RIFLE_DROP:
			_rifle_drop(ev[1], ev[2])
		DEBRIS:
			_debris(ev[1], ev[2], int(ev[3]))
		CANNON:
			_cannon(_muzzle_of(ev, 3, ev[1], true), ev[2], world.entity(int(ev[3])) if ev.size() > 3 else null)
		RICOCHET:
			_ricochet(ev[1], ev[2])
		SOUND:
			Sfx.play(String(ev[1]), ev[2], -6.0)
		LAUNCH:
			_launch(ev[1], ev[2], world.entity(int(ev[3])) if ev.size() > 3 else null)
		MELEE:
			Sfx.play("thud", ev[1])
			_puff("dust", ev[1])
		TREE_FALL:
			_tree_fall(ev[1], float(ev[2]), int(ev[3]) if ev.size() > 3 else 0, int(ev[4]) if ev.size() > 4 else 0)
		FLARE:
			world.flares.add(int(ev[1]), ev[2], float(ev[3]), float(ev[4]), float(ev[5]), int(ev[6]))
			# the burst charge's dull crack high up, the canister thrown out
			Sfx.play("thud", ev[2], -6.0, 1.7)
		DECOYS:
			_decoys(ev[2], ev[3])
		WP:
			var cd := _cam_d(ev[1])
			Sfx.play("thud", ev[1], 0.0, 0.8)
			if cd < 380.0:
				gunfx.wp_burst(ev[1], cd)
		MORTAR:
			Sfx.play("mortar", ev[1], -2.0)
			gunfx.mortar_blast(ev[1], _cam_d(ev[1]))
		NAVAL_GUN:
			Sfx.play("cannon", ev[1], 4.0 * float(ev[3]), 0.75 if float(ev[3]) > 1.5 else 0.95)
			gunfx.naval_blast(ev[1], ev[2], float(ev[3]), _cam_d(ev[1]))
			var nd := _cam_d(ev[1])
			if world.cam and Settings.get_v("shake") and nd < 60.0 * float(ev[3]):
				# (the concussion of a heavy gun is felt as much as heard)
				world.cam.shake(0.09 * float(ev[3]) * (1.0 - nd / (60.0 * float(ev[3]))), Sfx.travel_time(ev[1]))
		SUPPORT:
			if world.director:
				world.director.cue(ev[1], float(ev[2]))
			Sfx.ui("click")
		NUKE:
			NukeFx.burst(world, ev[1])
			if world.director:
				world.director.note(ev[1], 40.0)
			if wl and wl.level > 0:
				wl.startle(ev[1], 400.0)
		DELIVER:
			_float_text(ev[1], "+%d SUP" % int(ev[2]), UiKit.GOOD if int(ev[3]) == world.local_team or world.local_team < 0 else Color(1, 1, 1, 0))
		FAR_SOUND:
			var dist := world.cam.focus_pos.distance_to(ev[3]) if world.cam and ev.size() > 3 else 0.0
			Sfx.play_far(String(ev[1]), float(ev[2]), 1.0, dist)
		FIRE:
			vfx.ground_fires.start(ev[1], float(ev[2]), float(ev[3]), float(ev[4]) if ev.size() > 4 else 0.5)
		COOK_OFF:
			_cook_off(ev[1], float(ev[2]), float(ev[3]))
		FIREBRAND:
			if _visible_at(ev[2]):
				vfx.fire_views.firebrand(ev[1], ev[2])
		COLLAPSE:
			_collapse(ev[1], ev[2], float(ev[3]), ev[4])
		BURNT_OUT:
			Sfx.play("thud", ev[1], -2.0, 0.7)
			if _visible_at(ev[1]):
				vfx.collapses.fall_in(ev[1], ev[2])
		SINK:
			# (on a client the boat's already been cleared away by now)
			var sv: Variant = world.entity(int(ev[1]))
			if sv == null:
				sv = world.gone_entity(int(ev[1]))
			if sv is Vehicle and _visible_at(ev[2]):
				sv.sink_view()


## The muzzle as the shooter's model has it on this screen (the barrel tip of
## the rifle in his hands, the mounted gun he's on, the vehicle's gun), falling
## back to where the server fired from.
func _muzzle_of(ev: Array, idx: int, fallback: Vector3, main_gun: bool) -> Vector3:
	if ev.size() <= idx:
		return fallback
	var src := world.entity(int(ev[idx]))
	if src == null:
		return fallback
	var mp := Vector3.INF
	if src is Vehicle:
		mp = (src as Vehicle).muzzle_world(main_gun)
	elif src is Soldier:
		mp = (src as Soldier).muzzle_world()
	if mp == Vector3.INF:
		return fallback
	return mp


## How far each kind of mounted gun runs back on its cradle per round, metres:
## a machine gun's receiver barely moves, a .50's buffer a couple of
## centimetres, an autocannon's barrel and recoil sleeve several.
const MOUNT_KICK := {"mg": 0.012, "minigun": 0.004, "hmg": 0.026, "gmg": 0.032, "ac": 0.07}


## How heavy a round each gun fires, for what it does where it lands.
const CAL := {"pistol": 0.6, "quiet": 1.0, "smg": 0.75, "rifle": 1.0, "minigun": 0.9, "mg": 1.1, "sniper": 1.4, "hmg": 1.8, "gmg": 1.3, "ac": 2.4}


## What a round that stopped in `st` at hp looks like going in.
static func surface_of(st: Structure, hp: Vector3) -> int:
	match String(st.skind):
		"crates", "watchtower", "fence", "dock":
			return HIT_WOOD
		"tree":
			return HIT_LEAVES if hp.y > 2.3 else HIT_WOOD
		"low_wall":
			return HIT_LEAVES if st.variant % 3 == 1 else HIT_STONE  # (a hedge)
		"sandbags", "mg_nest", "hmg_nest", "mortar_pit", "at_post", "trench", "fob", "tunnel", "medic_tent":
			return HIT_SAND
		"car", "wreck", "tank_trap", "wire":
			return HIT_METAL
	return HIT_STONE


func _cam_d(p: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position.distance_to(p) if camera else 0.0


## A round fired from `from` (the muzzle on this screen) to `to`, where it
## struck `impact` (HIT_*): its recoil on whoever fired it, the flash and
## smoke at the gun, the round in flight, and what it does when it gets there.
func _shot(from: Vector3, to: Vector3, impact: int, sound: String, src: Variant) -> void:
	# A vehicle's gun may look and sound heavier than the class it fires as:
	# a 25 or 30 mm cannon barks and flashes like a cannon (its weapon's "look").
	var snd := sound
	var breech := Vector3.INF
	var brass := true
	if src is Vehicle:
		var v: Vehicle = src
		snd = String(Defs.WEAPONS.get(String(v.vdef.mg), {}).get("look", sound))
		breech = v.breech_world()
		brass = String(v.vdef.mg) != "coax"  # (a coax spits its cases inside the turret)
	_kick(src, snd)
	var cd_from := _cam_d(from)
	var cd_to := _cam_d(to)
	if cd_from > 230.0 and cd_to > 230.0:
		return
	# (the player's own rifle is heard as he pulls the trigger, not when the
	# host's word of the round gets back: CommanderView._fired)
	if world.pilot == null or world.pilot.cview == null or world.pilot.cview.s == null or world.pilot.cview.s != src:
		Sfx.play(snd, from, {"mg": -2.0, "sniper": 1.0, "quiet": -14.0}.get(snd, -4.0))
	var span := to - from
	if span.length() < 0.05:
		return
	var dir := span.normalized()
	if SNAPS.has(snd):
		_near_miss(from, span)
	var own := src is Soldier and (src as Soldier).hide_model
	if cd_from <= 230.0 and not own:
		gunfx.muzzle(from, dir, snd, cd_from, breech, brass)
		if (snd == "hmg" or snd == "ac") and world.cam and Settings.get_v("shake"):
			# a heavy gun hammering away right by the camera: you feel it
			var fd := world.cam.focus_pos.distance_to(from)
			if fd < 12.0:
				world.cam.shake((0.025 if snd == "hmg" else 0.05) * (1.0 - fd / 12.0))
	var team: int = src.team if src is Entity else -1
	# Through a man's own eyes his rifle draws its own flash (the world's blast
	# and smoke would fill the lens), and a tracer is seen from a few metres out,
	# going away, as a shooter sees his: lit from the muzzle it would be a bar
	# of light across the glass.
	var t := gunfx.round_flight(from + dir * minf(4.0, span.length() * 0.5) if own else from, to, snd, team, minf(cd_from, cd_to), own)
	if impact <= 0 or cd_to > 230.0:
		return
	if impact == HIT_DIRT and to.y < 0.3 and world.water and not world.water.is_empty() and world.water.wet_at(to):
		# into the water: a spout, not dust
		var at := Vector3(to.x, WaterMap.LEVEL, to.z)
		_puff("water_spurt", at)
		if randf() < 0.3 and vfx.water_view():
			vfx.water_view().foam(at, randf_range(0.6, 0.9), 2.0, WaterView.BOIL)
		return
	gunfx.impact(impact, to, -dir, float(CAL.get(snd, 1.0)), cd_to, t)
	if cd_to < HIT_HEARD:
		_hit_sound(impact, to, float(CAL.get(snd, 1.0)), cd_to, t)
	# now and then a round skips off: off steel or stone, or off the ground
	# when it came in low (not a grenade, which bursts where it strikes)
	var rk := 0.0 if snd == "gmg" else (0.14 if impact == HIT_METAL or impact == HIT_STONE else (0.04 if impact == HIT_DIRT and dir.y > -0.3 else 0.0))
	if rk > 0.0 and randf() < rk:
		var n := Vector3.UP if impact == HIT_DIRT else Defs.flat(-dir).normalized()
		var r := (dir.bounce(n) + GunFx._jit(0.35) + Vector3(0, 0.25, 0)).normalized()
		gunfx.ricochet(to, r, gunfx.last_tracer, t)


## How close (m from the camera) a round's strike is heard, and felt when heavy.
const HIT_HEARD := 60.0
const HIT_SOUNDS := {
	HIT_DIRT: ["hit_dirt_0", "hit_dirt_1"], HIT_SAND: ["hit_dirt_0", "hit_dirt_1"],
	HIT_STONE: ["hit_stone_0", "hit_stone_1"], HIT_METAL: ["hit_metal_0", "hit_metal_1"],
	HIT_WOOD: ["hit_wood"], HIT_LEAVES: ["hit_wood"], HIT_FLESH: ["hit_flesh"],
}


## What a round sounds like going in, close by: the punch of earth, the crack
## of stone, the clang of steel, louder and deeper for a heavy round; and a
## heavy one (a .50, a cannon round) striking right by the camera jolts it.
func _hit_sound(impact: int, p: Vector3, cal: float, cam_d: float, delay: float) -> void:
	var names: Array = HIT_SOUNDS.get(impact, [])
	if names.is_empty():
		return
	var near := 1.0 - cam_d / HIT_HEARD
	var vol := -16.0 + 10.0 * near + 6.0 * clampf(cal - 1.0, 0.0, 1.5)
	if impact == HIT_LEAVES:
		vol -= 8.0
	Sfx.play(String(names[randi() % names.size()]), p, vol, randf_range(0.9, 1.1) / sqrt(maxf(cal, 0.6)), &"Effects", true, delay)
	if cal >= 1.7 and world.cam and Settings.get_v("shake"):
		var d := world.cam.focus_pos.distance_to(p)
		if d < 10.0:
			world.cam.shake(0.05 * (cal - 1.0) * (1.0 - d / 10.0), delay)


## The weapon that fired kicks: the rifle back into his shoulder and its
## muzzle up, the mounted gun on its pintle, the turret on its ring.
func _kick(src: Variant, snd: String) -> void:
	if src is Soldier:
		var s: Soldier = src
		if s.model == null:
			return
		var m: Array = GunFx.MUZZLE.get(snd, GunFx.MUZZLE.rifle)
		var cm := s.crew_mount()
		if cm:
			cm.crew_kick(float(m[7]))
			s.model.fire_kick(0.3)
		else:
			s.model.fire_kick(float(m[7]))
	elif src is Vehicle:
		# the gun runs back on its cradle; an autocannon with no cradle of its
		# own still jolts its turret
		if not (src as Vehicle).mg_kick(float(MOUNT_KICK.get(snd, 0.012))) and snd == "ac":
			(src as Vehicle).gun_kick(0.035)


## Other code's tracers and flashes (aircraft guns).
func _tracer(from: Vector3, to: Vector3, length: float, width: float) -> void:
	gunfx.tracer(from, to, GunFx.TRACER_HOT, length * 1.8, 0.035 * width, 700.0)


func _flash(p: Vector3, life: float, size: float) -> void:
	gunfx.flash(p, size * 0.45 * randf_range(0.8, 1.2), life, GunFx.HOT)


## `up`: how far over p the light is. It comes from the fire itself, which
## for a burst on the ground is a ball sitting on it: its smoke is lit from
## below and inside, and what stands near it throws its shadow outward.
func _light(p: Vector3, energy: float, rng_m: float, up := 1.5) -> void:
	# (the smoke and the air round it light up with it, in the browser too)
	var air: AirLights = world.atmo.air.lights if world.atmo and world.atmo.air else null
	if air:
		air.flash(p + Vector3(0, up, 0), Color(1.0, 0.8, 0.55), energy, rng_m, 9.0)
	if _lights.is_empty():
		return
	var l: OmniLight3D = _lights[_light_i]
	_light_i = (_light_i + 1) % _lights.size()
	l.global_position = p + Vector3(0, up, 0)
	l.light_energy = energy
	l.omni_range = rng_m
	# (its bloom in the air: by day a burst's flash is a blink the daylight
	# swamps, not a glowing ball of haze; after dark a soft glow round it)
	l.light_volumetric_fog_energy = lerpf(BURST_FOG.x, BURST_FOG.y, gunfx.darkness() if gunfx else 1.0)


func _explode(p: Vector3, size: float, kind := "he", sound_bus := &"Effects", on_hull := false) -> void:
	var above_ground := p.y - world.ground_y(p)
	if not on_hull and not world.srv and world.terrain:
		world.terrain.add_crater(p, size)
	var wet: bool = not on_hull and world.water and not world.water.is_empty() and p.y < 3.0 and world.water.wet_at(p)
	if world.atmo and world.atmo.air:
		world.atmo.air.blast(p, size, wet, above_ground)  # (the pall it leaves, drifting off)
	if wet and p.y < 1.2 and not _on_boat(p):
		# in the water: a column of spray, a ring of foam, no crater
		Sfx.play("explosion" if size >= 0.8 else "small_boom", p, 0.0, 1.0, sound_bus)
		_light(p, 3.0 * size, 10.0 + 6.0 * size)
		if _visible_at(p):
			vfx.splash(Vector3(p.x, WaterMap.LEVEL, p.z), size)
		return
	if kind == "gau8":
		if not on_hull:
			_cannon_strike(p, above_ground, sound_bus)
			return
		kind = "he"  # (on armour, the plate strike: hull_strike has had it)
	if kind == "ac":
		if not on_hull:
			_autocannon_burst(p, above_ground, sound_bus)
			return
		kind = "he"
	Sfx.play("small_boom" if kind == "frag" else ("big_boom" if size >= 2.2 else ("explosion" if size >= 0.8 else "small_boom")), p, 4.0 if size >= 2.2 else (2.0 if size >= 1.3 else 0.0), 1.0, sound_bus)
	if kind != "frag":
		Sfx.blast_layers(p, size, sound_bus)
	if world.pilot and world.pilot.cview and world.pilot.cview.s != null and not on_hull:
		world.pilot.cview.blast_near(p, size)  # (the commander on foot, close to it: stunned)
	elif world.pilot and world.pilot.view and world.pilot.view.v != null:
		world.pilot.view.blast_near(p, size)
	_light(p, 4.5 * size, 12.0 + 9.0 * size, clampf(0.6 * sqrt(size), 0.35, 1.2) if above_ground < 1.6 else 0.0)
	if world.atmo:
		world.atmo.heat.blast(p, size)  # (the air shimmers round it for a moment)
	if _visible_at(p):
		var t0 := Time.get_ticks_usec()
		vfx.explode(p, size, kind, on_hull)
		if OS.has_environment("FL_DEBUG_FXCOST"):
			print("FXCOST %s %.1f %d us" % [kind, size, Time.get_ticks_usec() - t0])
		if wet:
			vfx.splash(Vector3(p.x, WaterMap.LEVEL, p.z), size * 0.45)  # (against a hull: spray round her)
		elif not on_hull and world.phys and above_ground < 1.6 and size >= 1.2:
			world.phys.blast_chunks(p, size)
	if world._decor_node and above_ground < 3.0 and size >= 0.8:
		world._decor_node.blast(p, size)
	# the blast rocks vehicles on their suspension
	for v in world.vehicles:
		if v.model and Defs.flat(v.position - p).length() < 5.0 + size * 5.0:
			v.blast_jolt(p, size)
	if not wet and not on_hull and above_ground < 1.6 and size >= 0.3 and world.atmo and world.atmo.grass:
		# the earth it throws and the soot it leaves, adding to what's there
		BattleScars.blast(world.atmo.grass, p, size, kind)
	if wet or on_hull:
		pass  # Neither burst opens the soil.
	elif above_ground < 1.6 and size >= 0.9 and kind != "frag":
		vfx.craters.add(p, size)  # permanent, wherever it lands: the ground remembers
	elif above_ground < 1.6 and size >= 0.35 and world.atmo and world.atmo.grass:
		world.atmo.grass.scar(p, 0.8 + size * 1.5, 0.5)
	if world.cam and Settings.get_v("shake"):
		# the ground wave: a heavy shell is felt further off than a grenade,
		# and it arrives with the bang, not the flash
		var d := world.cam.focus_pos.distance_to(p)
		var reach := 40.0 + 30.0 * size
		if d < reach:
			world.cam.shake(size * 0.6 * pow(1.0 - d / reach, 1.5), Sfx.travel_time(p))
		# and close in, the blast wave's one hard knock before the rocking
		var near := 18.0 + 16.0 * size
		if d < near and kind != "frag" and not on_hull:
			world.cam.kick(p, minf(0.6, 0.28 * size) * pow(1.0 - d / near, 1.6), Sfx.travel_time(p))


## One 30 mm round from an attack plane's gun into the ground, one of seventy
## a second: no bang of its own worth the name (the plane's gun is what's
## heard, after), a crack, a white spark and a spike of earth (GunFx.cannon_strike),
## a scar in the grass.
func _cannon_strike(p: Vector3, above_ground: float, sound_bus: StringName) -> void:
	if randf() < 0.4:
		Sfx.play("small_boom", p, -10.0, randf_range(1.35, 1.7), sound_bus)
	if randf() < 0.35:
		_light(p, 1.8, 7.0, 0.5)
	if _visible_at(p):
		gunfx.cannon_strike(p, _cam_d(p))
	if above_ground < 1.6 and world.atmo and world.atmo.grass:
		world.atmo.grass.scar(p, 0.9, 0.35)
		# (a strafing run's line of them leaves a furrow of thrown earth)
		BattleScars.blast(world.atmo.grass, p, 0.3, "ac")


## An IFV's 25 or 30 mm high-explosive round: a sharp crack, not a boom, a
## flash too brief to light much, the black puff and its fragments
## (GunFx.autocannon_burst), and on the ground a scorched scrape in the grass.
func _autocannon_burst(p: Vector3, above_ground: float, sound_bus: StringName) -> void:
	Sfx.play("small_boom", p, -4.0, randf_range(1.2, 1.45), sound_bus)
	if randf() < 0.5:
		_light(p, 2.2, 8.0, 0.5 if above_ground < 1.6 else 0.0)
	var in_air := above_ground > 0.8
	if _visible_at(p):
		gunfx.autocannon_burst(p, _cam_d(p), in_air)
	if not in_air and world.atmo and world.atmo.grass:
		world.atmo.grass.scar(p, 1.1, 0.5)
		BattleScars.blast(world.atmo.grass, p, 0.35, "ac")
	if world.cam:
		var d := world.cam.focus_pos.distance_to(p)
		if d < 20.0 and Settings.get_v("shake"):
			world.cam.shake(0.06 * (1.0 - d / 20.0))


## A wall, a storey or a building coming down: the rumble of it, the ground
## shaking under the camera if it's close, and its dust (CollapseFx.raise_dust),
## which also drifts off into the battle's air as a blast's does.
func _collapse(p: Vector3, ext: Vector3, yaw: float, col: Color) -> void:
	var k := CollapseFx.size_of(ext)
	Sfx.play("collapse", p, -4.0 + 3.0 * k, 1.15 - 0.1 * k)
	if world.atmo and world.atmo.air:
		world.atmo.air.grid.blast(p, 0.6 * k, false, 0.0)
	if _visible_at(p):
		vfx.collapses.raise_dust(p, ext, yaw, col)
	if world.cam:
		var d := world.cam.focus_pos.distance_to(p)
		if d < 35.0 and Settings.get_v("shake"):
			world.cam.shake(0.12 * k * (1.0 - d / 35.0), Sfx.travel_time(p))


## A round cooking off in a burning hull: the crack and a flash, and close
## to, the sparks and the flame (CookOffFx.start).
func _cook_off(p: Vector3, k: float, jet: float) -> void:
	Sfx.play("cook_off", p, -4.0 + 6.0 * k, randf_range(0.85, 1.15))
	if jet > 0.0:
		Sfx.play("launch", p, 2.0, 0.55)
	_light(p, 2.0 + 3.0 * k, 6.0 + 6.0 * k, 0.3)
	if _visible_at(p):
		vfx.cook_offs.start(p, k, jet)


## A blast against a boat's hull (it burns, it doesn't splash).
func _on_boat(p: Vector3) -> bool:
	for v in world.vehicles:
		if v.is_boat() and not v.gone and Defs.flat(v.position - p).length() < v._hull_size().z * 0.5 + 1.0:
			return true
	return false


## A tank or gun firing its main armament: the hull rocks back and the
## turret jolts, the muzzle blast, and the round's tracer.
## (view) Is there a vehicle where a gun's round ends: then it was fired with
## armour-piercing shot, a dart in a sabot (against anything else, high
## explosive, which has none).
func armour_at(p: Vector3, reach := 6.0) -> bool:
	for x in world.vehicles:
		if is_instance_valid(x) and x.position.distance_squared_to(p) < reach * reach:
			return true
	# (what it hit is often a wreck by the time its burst is drawn)
	for st: Structure in world.structures_near(p, 2.0):
		if st.skind == StructureKind.WRECK and st.position.distance_squared_to(p) < reach * reach:
			return true
	return false


## (view) An armour-piercing round sheds its sabot: the three alloy petals
## that held the dart in the bore are torn off by the air a few metres out
## of the muzzle, and go tumbling away in a cone, slowing fast and falling
## short while the dart flies on.
func _sabot(from: Vector3, dir: Vector3) -> void:
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.1 else Vector3.RIGHT
	var up := side.cross(dir).normalized()
	var a0 := randf() * TAU
	var gy := world.ground_y(from)
	for i in 3:
		var a := a0 + TAU * float(i) / 3.0
		var out := side * cos(a) + up * sin(a)
		var v := dir * randf_range(80.0, 130.0) + out * randf_range(16.0, 28.0)
		gunfx.chunk(from + dir * 3.0 + out * 0.05, v, Vector3(0.06, 0.025, 0.4), randf_range(5.0, 8.0), Color(0.58, 0.59, 0.6), gy, randf_range(25.0, 40.0), 2.4, 0.0, true)


## (`filmed`: a film is following this round and draws it itself, RoundRide.)
func _cannon(from: Vector3, to: Vector3, src: Variant, report_bus := &"Effects", filmed := false) -> void:
	var dir := (to - from).normalized()
	var v: Vehicle = src if src is Vehicle else null
	if v == null:
		for x in world.vehicles:
			if x.model and x.position.distance_to(from) < 7.0:
				v = x
				break
	if v and v.model:
		v.recoil(dir)
		v.gun_kick(0.26)
		if world.pilot and world.pilot.view and world.pilot.view.v == v:
			world.pilot.view.gun_fired(dir)
	var cd := _cam_d(from)
	var sound := "tank_report" if v and v._vm and v._vm.gun_mount else "cannon"
	if sound == "tank_report":
		_tank_sound(sound, from, cd, report_bus)
	else:
		Sfx.play(sound, from, 3.0, 1.0, report_bus)
	if cd < 260.0:
		gunfx.cannon_blast(from, dir, cd)
	if not filmed and cd < 160.0 and armour_at(to):
		_sabot(from, dir)
	if world.atmo:
		# the muzzle blast's hot gas, for a moment out in front of the barrel
		world.atmo.heat.pulse(from + dir * 1.6, 0.8, dir, 1.8, 1.0, 0.4, 2.0, 0.35)
	# (its tracer: a long streak at night; by day, against the bright ground,
	# a short orange dash, as the small arms' are - see GunFx.round_flight)
	var dk := gunfx.darkness()
	if not filmed:
		gunfx.tracer(from, to, Color(1.0, 0.5, 0.18, lerpf(3.2, 7.0, dk)), lerpf(8.0, 14.0, dk), lerpf(0.09, 0.12, dk), CANNON_TRACER_SPEED)
	if world.cam and Settings.get_v("shake"):
		var d := world.cam.focus_pos.distance_to(from)
		if d < 40.0:
			world.cam.shake(0.3 * (1.0 - d / 40.0))


## A rocket or missile fired: its launcher's back-blast, and the man who
## fired it rocked by it.
func _launch(from: Vector3, dir: Vector3, src: Variant) -> void:
	if src is Soldier and (src as Soldier).model:
		(src as Soldier).model.fire_kick(1.6)
	var cd := _cam_d(from)
	if cd < 230.0:
		gunfx.launch_blast(from, dir, cd)
	if world.atmo:
		world.atmo.heat.pulse(from - dir * 1.8, 0.7, -dir, 1.8, 0.9, 0.45, 2.0, 0.35)  # (the back-blast's)


## An aircraft's decoy flares: two sticks of burning pellets kicked out below
## it, far brighter (and hotter, which is the point) than the engines they're
## there to hide, each leaving a drooping trail of white smoke that hangs in
## the sky (GunFx.decoys).
func _decoys(at: Vector3, vel: Vector3) -> void:
	var cd := _cam_d(at)
	if cd > 700.0:
		return
	Sfx.play("thud", at, -8.0, 2.2)
	gunfx.decoys(at, vel, cd)
	gunfx.light(at + Vector3(0, -2.5, 0), 3.0, 16.0)


func hull_strike(p: Vector3, normal: Vector3, bus := &"Effects") -> void:
	var distance := _cam_d(p)
	if distance < 230.0:
		gunfx.impact(HIT_METAL, p, normal, 1.35, distance)
		gunfx.light(p + normal * 0.12, 0.75, 0.85)
		gunfx.plate_strike(p, normal, distance)
	_tank_sound("hull_strike", p, distance, bus)


func _tank_sound(sound: String, at: Vector3, distance: float, bus: StringName) -> void:
	if not Sfx.enabled or distance >= Sfx.EFFECT_RANGE * (3.0 if sound == "tank_report" else 1.0):
		return
	# The film mixes its own microphone delays. Ordinary listeners hear the same
	# travel time as every other bang (Sfx.travel_time: from where they stand).
	var wait := Sfx.travel_time(at) if bus == &"Effects" else 0.0
	if wait > 0.0:
		get_tree().create_timer(wait, false).timeout.connect(
			_play_tank_sound.bind(sound, at, distance, bus))
	else:
		_play_tank_sound(sound, at, distance, bus)


func _play_tank_sound(sound: String, at: Vector3, distance: float, bus: StringName) -> void:
	if distance < Sfx.EFFECT_RANGE:
		Sfx.play(sound, at, 3.0, 1.0, bus, false)
	var range_fraction := distance / Sfx.EFFECT_RANGE
	if sound == "tank_report" and range_fraction > 0.75:
		var level := -11.0 - 12.0 * maxf(0.0, range_fraction - 1.0)
		level += linear_to_db(smoothstep(0.75, 1.0, range_fraction))
		Sfx.play_far(sound, level, 1.0, distance, bus)


## Rounds fast enough to crack as they go past (pistols and sub-machine guns
## fire slower than sound, and only hiss).
const SNAPS := {"rifle": true, "quiet": true, "mg": true, "hmg": true, "minigun": true, "ac": true, "sniper": true}


## (view) A round passing close to where the player stands cracks overhead
## before its shot is heard: the surest sign of being under fire. Only near the
## ground (zoomed in closer than the usual view, or through someone's eyes), and not for a round
## fired from beside the player, whose muzzle blast drowns it.
func _near_miss(from: Vector3, span: Vector3) -> void:
	if not world.cam or not Sfx.enabled:
		return
	if world.cam.mount_label == &"" and world.cam.dist > 50.0:
		return
	var ear := Sfx.ear_at()
	if ear == Vector3.INF or from.distance_to(ear) < 20.0:
		return
	var t := (ear - from).dot(span) / span.length_squared()
	if t <= 0.0 or t >= 1.0:
		return  # (it struck short of him: no crack goes past)
	var past := from + span * t
	var miss := past.distance_to(ear)
	if miss < 6.0:
		Sfx.snap(past, miss)


func _ricochet(p: Vector3, dir: Vector3) -> void:
	Sfx.play("ricochet", p, -6.0)
	if _cam_d(p) < 230.0:
		gunfx.ricochet(p, dir, false)


var _said := {}  # text -> [pos, msec]: one bubble per shout per area


## The animals are each player's own (Wildlife), so it's here that the man
## finds one in front of him, or holds his fire: the nearest in his arc a
## hunter would shoot (game) or anything at all (anyone else), one round, a
## word about it, and his sergeant's a moment later.
func _quarry(s: Variant, r: int, rebuker: int) -> void:
	var wl: Wildlife = world.atmo.wildlife if world.atmo else null
	if not (s is Soldier) or wl == null or wl.level <= 0 or s.life != Soldier.Life.ALIVE or not s.is_visible_in_tree():
		return
	var sd: Soldier = s
	var hunter := Personality.hunter(sd.bg, sd.heart, sd.disc)
	var fwd := Defs.dir_of(sd.rotation.y)
	var q := wl.quarry(sd.position, fwd, 70.0, hunter)
	if q.is_empty():
		return
	var at: Vector3 = q[0]
	var kind: int = q[1]
	var muzzle := sd.muzzle_world()
	if muzzle == Vector3.INF:
		muzzle = sd.position + Vector3(0, 1.45, 0) + fwd * 0.5
	var end := muzzle + (at - muzzle) * 1.12
	_shot(muzzle, end, HIT_FLESH, String(sd.wdef.get("snd", "rifle")), sd)
	wl.shot(muzzle, end)
	wl.startle(muzzle, 40.0)
	var who := 0 if hunter else (1 if sd.temper == Personality.COLD else 2)
	var lines: Array = Personality.QUARRY_LINES[kind][who]
	_say(sd.eid, String(lines[Personality.below(r, lines.size())]))
	if rebuker >= 0:
		var rb: Array = Personality.QUARRY_REBUKES
		_later.append([_clock + 1.8, [SAY, rebuker, String(rb[Personality.below(r >> 16, rb.size())])], &"Effects"])
	world.stat("quarry_hit")


## A small mark over a man's head: a tear, a start of fear, a heart. One per
## man; a new feeling takes the old one's place.
func _emote(id: int, kind: int) -> void:
	var e: Entity = world.entity(id)
	if e == null or not e.seen_by_local():
		return
	var now := Time.get_ticks_msec()
	for m: Variant in moods:
		if m[0] == id:
			m[1] = kind
			m[2] = now
			return
	moods.append([id, kind, now])
	world.stat("emote")


func _say(id: int, text: String) -> void:
	if not Settings.get_v("bubbles"):
		return
	var e: Entity = world.entity(id)
	if e == null or not e.seen_by_local():
		return
	var now := Time.get_ticks_msec()
	var prev: Array = _said.get(text, [])
	if not prev.is_empty() and now - int(prev[1]) < 2500 and (prev[0] as Vector3).distance_to(e.position) < 18.0:
		return
	_said[text] = [e.position, now]
	if world.cam and world.cam.cam.global_position.distance_to(e.position) > 160.0:
		return
	# long lines stay up long enough to read
	var dur := clampf(1.4 + text.length() * 0.055, 2.0, 5.0)
	for b: Variant in talk:
		if b[0] == id:
			b[1] = text
			b[2] = now
			b[3] = dur
			return
	talk.append([id, text, now, dur])


func _float_text(p: Vector3, text: String, col: Color) -> void:
	if col.a <= 0.0:
		return
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0013
	l.font = UiKit.mono(500)  # a figure, so mono (docs/UI.md, Two voices)
	l.font_size = 20
	l.outline_size = 8
	l.no_depth_test = true
	l.render_priority = 127  # over roads and other see-through ground layers
	l.modulate = col
	add_child(l)
	l.global_position = p
	_movers.append([l, Vector3(0, 1.5, 0), Vector3.ZERO, 0.0, 2.5, false])


func _rifle_drop(p: Vector3, dir: Vector3) -> void:
	var n := Node3D.new()
	add_child(n)
	Res.mi(n, Res.box(Vector3(0.06, 0.09, 0.85)), Res.mat(Color(0.12, 0.12, 0.12)), Vector3.ZERO, Vector3.ZERO, false)
	n.global_position = p
	_movers.append([n, dir * 3.5 + Vector3(0, 3.0, 0), Vector3(6, 3, 2), 0.0, 40.0, true])


func _debris(p: Vector3, col: Color, n: int) -> void:
	if not _visible_at(p):
		return
	if world.phys:
		world.phys.debris(p, col, n)
		_puff("dust", p)
		return
	for i in n:
		var b := MeshInstance3D.new()
		var s := world.rng.randf_range(0.12, 0.4)
		b.mesh = Res.box(Vector3(s, s * 0.6, s * 0.8))
		b.material_override = Res.mat(col.darkened(world.rng.randf_range(0.0, 0.3)))
		add_child(b)
		b.global_position = p + Vector3(world.rng.randf_range(-0.5, 0.5), world.rng.randf_range(0, 0.8), world.rng.randf_range(-0.5, 0.5))
		var v := Vector3(world.rng.randf_range(-5, 5), world.rng.randf_range(3, 9), world.rng.randf_range(-5, 5))
		_movers.append([b, v, Vector3(world.rng.randf_range(-8, 8), world.rng.randf_range(-8, 8), 0), 0.0, world.rng.randf_range(4.0, 9.0), true])
	_puff("dust", p)


## A felled tree: the same tree, toppling away from what hit it and staying
## where it falls (under physics when there is any).
func _tree_fall(p: Vector3, yaw: float, id: int, v: int) -> void:
	var n := Node3D.new()
	add_child(n)
	TreeModels.tree_model(n, id, v)
	var dir := Defs.dir_of(yaw)
	if world.phys:
		var k := 0.62 if (v & 15) == 1 else 1.0
		world.phys.prop(n, Transform3D(Basis.IDENTITY, p), dir * 1.0, Vector3.UP.cross(dir) * 0.9, Vector3(1.6, 7.0, 1.6) * k, 900.0 * k)
		return
	n.global_position = p
	n.rotation.y = yaw
	_movers.append([n, Vector3.ZERO, Vector3(-1.2, 0, 0), 0.0, 12.0, false, "tree"])


var _clock := 0.0  # (view) seconds of effects played
var _later: Array = []  # [when, event, bus]: bursts still waiting for their round to arrive


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("fx", t0)


func _view_process(dt: float) -> void:
	if not world.has_view:
		return
	_clock += dt
	for i in range(_later.size() - 1, -1, -1):
		var l: Array = _later[i]
		if _clock >= float(l[0]):
			_later.remove_at(i)
			play(l[1], l[2])
	for l: Variant in _lights:
		if l.light_energy > 0.0:
			l.light_energy = maxf(0.0, l.light_energy * exp(-dt * 7.0) - dt * 2.0)
	var now_ms := Time.get_ticks_msec()
	for i in range(talk.size() - 1, -1, -1):
		var b: Array = talk[i]
		if world.entity(int(b[0])) == null or now_ms - int(b[2]) > float(b[3]) * 1000.0:
			talk.remove_at(i)
	for i in range(moods.size() - 1, -1, -1):
		var md: Array = moods[i]
		if world.entity(int(md[0])) == null or now_ms - int(md[2]) > int(Personality.MOOD_SECS * 1000.0):
			moods.remove_at(i)
	for i in range(_movers.size() - 1, -1, -1):
		var m: Array = _movers[i]
		var n: Node3D = m[0]
		m[3] += dt
		if m.size() > 6 and m[6] == "tree":
			n.rotation.x = maxf(-PI * 0.5, n.rotation.x - dt * (0.5 + m[3] * 2.0))
		else:
			var v: Vector3 = m[1]
			if m[5]:
				v.y -= 18.0 * dt
			n.global_position += v * dt
			n.rotation += m[2] * dt
			if m[5] and n.global_position.y < 0.05:
				n.global_position.y = 0.05
				v = Vector3.ZERO
				m[2] = Vector3.ZERO
			m[1] = v
		if n is Label3D:
			(n as Label3D).modulate.a = clampf(float(m[4]) - m[3], 0.0, 1.0)
		if m[3] > m[4]:
			n.queue_free()
			_movers.remove_at(i)
