class_name Vehicle
extends Entity
## Tanks, technicals and supply trucks. Tanks smash through walls, small arms
## ricochet off their armour, and a blown track leaves them stranded.

const F_TRACK := 1
const F_FIRE := 2
const F_BLOCKED := 4
const F_ELEV := 8  # gun laid up for indirect fire / launcher raised
const F_GROUND := 16  # a helicopter sitting on the ground (rotor idling)
const F_SPOOL := 32  # a helicopter's rotor at (or winding up to) flight speed
const F_CRASH := 64  # a helicopter shot down, on its way to the ground
const F_BURNING := 128  # on fire, not yet burnt out (on_fire)
const PACK_RISE := 2.2  # (s) how long before it is ready a missile truck starts raising its pack

var vkind := "tank"
var vdef: Dictionary = {}
var turret_yaw := 0.0
var _traverse := 0.0
var _motion_profile := {}
var _stabilization_rate := 0.0
var _aim_time := 0.0
var _aim_target := 0
var speed := 0.0
var velocity := Vector3.ZERO
var track_broken := false
var track_fix := 0.0
var path := PackedVector3Array()
var path_i := 0
var _foot_mode := -1  # foot pace on a shared travel order
var _path_revision := 0
var path_pending := false
var path_destination := Vector3.INF
var _path_care := 0.0  # (how wide the last route asked for gave known enemy fire)
## Driving in column (see order_column): the column's head, whose route it
## joins, the vehicle ahead of it in the order of march, and its own spot
## at the end of the move.
var col_head: Vehicle = null
var col_ahead: Vehicle = null
var col_dest := Vector3.INF
var col_end := Vector3.INF  # where the column's route ends (the middle of the spots)
var col_face := INF  # the facing its own spot was ordered with (INF: none)
var col_route := PackedVector3Array()  # the head's route, once it has one
var col_k := -1  # the head's route from here on is to be driven (-1: not joined yet)
var _col_cap := INF  # the speed that keeps its interval behind the one ahead
var target: Entity = null
var forced_target: Entity = null
var cannon_t := 2.0
var mg_t := 0.0
var mg_burst := 0
var scan_t := 0.0
var smash_t := 0.0
var body: StaticBody3D
var flags := 0
var hp_frac := 1.0
var last_fire_t := -9.0
var _alert_t := 0.0
var smoke_cd := 0.0
var smoke_left := 2  # salvoes in the dischargers
var smoke_t := -99.0  # the last salvo
# The player's standing orders for the crew. Fire discipline (Soldier.Roe):
# fire at will, return fire (only once it's been shot at), or hold fire (not
# a round unless the enemy is on top of it: within OVERRUN_R, or the target it
# was told to attack). Target priority: the crew's own judgement, or armour
# first (the main gun saved for vehicles), or infantry first (high explosive
# on men in the open). Smoke, backing out of a missile's path and pulling out
# badly damaged are the crew's own, whatever they're told.
enum Prio {AUTO, ARMOUR, INFANTRY}
const OVERRUN_R := 22.0
var roe: int = 0
var prio: int = Prio.AUTO
var fired_on_t := -99.0
var keep_aboard := false  # a partial dismount: the rest stay in until told (or it's badly hit)
# trucks
var route := PackedVector3Array()
var route_i := 0
var dest_fob: Structure = null
var src_town: Structure = null  # a town's truck: the town it carries supply from (else it runs from HQ)
var cargo := 0  # what it's carrying
var returning := false
## A lorry that had to find its own way round something on the way out: the
## road home it came by, to go back on (see _reroute_truck).
var _road_home := PackedVector3Array()
var blocked_t := 0.0
var _stuck_p := Vector3.ZERO
var _stuck_t := 0.0
var _prog_i := -1  # (_no_progress: the leg of the route it's on, the nearest it's been to that leg's end, and for how long not nearer)
var _prog_d := INF
var _prog_t := 0.0
var _stuck_yaw := 0.0
var _unstick_t := 0.0
var _unstick_dir := 1.0
var _unstick_from := Vector3.INF  # where it last backed off from
var _unstick_way := -1.0  # backing off (-1), or pulling forward out of it (1)
## Hung up again and again in one spot (see _note_stuck): what it last ran
## into, and how long it may squeeze past that one thing regardless.
var _stuck_n := 0
var _stuck_at := Vector3.INF
var _last_block := 0
var _squeeze_eid := 0
var _squeeze_t := 0.0
var _route_retry_t := 0.0
var _route_retries := 0
var assault := false  # attack-move: halt to shoot whenever there's a target
var passengers: Array = []  # soldiers riding inside
var assault_dest := Vector3.INF
var _dis_t := 0.0
# helicopters
var heli_home: Structure = null
var heli_dest: Structure = null
var heli_phase := 0
var heli_t := 0.0
var rotor: Node3D
var flight: HelicopterFlight
# a player at the controls (see Pilot): he drives, lays and fires; the crew's
# own judgement stands down until he lets go
var piloted := false  # (replicated)
var pilot_peer := 0  # who (host; replicated as a property)
var rider = null  # (host) his commander, aboard at her controls (untyped: may be freed)
var pilot_in := PilotInput.new()  # what his hands are doing this tick
var pilot_queue: Array[PilotInput] = []  # (host) his ticks as they arrive, not yet flown
var pilot_local := false  # (the pilot's own computer) moved here ahead of the host's word
var pilot_pitch := 0.0  # how high his sight is laid
var pilot_lock: Entity = null  # (host) what his missile sight has hold of
var _pilot_starve := 0.0
var _pilot_bank := 0.0  # (host) ticks of his it may still fly: one earned a tick, a few kept in hand
var _pred_off := Vector3.ZERO  # (pilot's computer) a correction from the host, still being eased in
var flight_pitch := 0.0
var flight_roll := 0.0
var _flight_hold := Vector3.INF

# view
# missiles: ATGMs at armour, SAMs at aircraft (counts refilled by ammo trucks)
var atgm_left := 0
var atgm_t := 0.0
var sam_left := 0
var torp_left := 0  # (host) torpedoes still in her tubes (Warship)
var torp_t := 0.0  # (host) when her tubes may next fire
var sam_t := 0.0
# missile defence (see MissileDefence): the charges of an active protection
# system and when the next can fire; a gun truck's bursts and when its next is due
var aps_left := 0
var aps_t := 0.0
var cram_left := 0
var cram_t := 0.0
var _ammo_told := false  # (client) the host has said what is left of them
# air defence (see AirDefence): an aircraft's decoy flares, who has it on
# radar, and since when a launcher has been standing still
var flares_left := 0  # (host) salvoes of flares left in the dispensers
var flare_t := -99.0  # (host) when the last salvo went
var radar_mask := 0  # (host) the sides whose radar (or missile gunner) has it, until radar_t
var radar_t := -1.0
var halted_t := 0.0  # (host) when it last moved
# artillery: fire missions queued by the player, the salvo in progress
var fire_queue: Array = []
var arty_t := 4.0
var _salvo := 0
var _salvo_t := 0.0
var _salvo_at := Vector3.INF
var _lay_yaw := INF  # where the gun is laid (turret yaw), INF: on the target
var _svc_t := 0.0
# troop-carrying helicopters and drones: where they've been sent
var lift_dest := Vector3.INF
var lift_phase := 0  # 0 ground, 1 climb, 2 cruise, 3 land, 4 unload, 5/6 sling, 7 hold, 8/9/10 fast-rope
var lift_t := 0.0
var uav_dest := Vector3.INF
var _orbit := 0.0
var _cradle_age := 1.0
var _cradle_rise := 0.0
var _barrel_pitch_rate := 0.0  # visible motion of the gun cradle
var _elev_v := 0.0  # (view) barrel / launcher elevation
var model: Node3D
var impact_response := ImpactResponse.new()
var knock_v := Vector3.ZERO  # shoved by a blast: slides it across the ground (server)
var _last_blast: Array = []  # [pos, size, time] of the last explosion that hit it
# sling loads (see _sling_tick): a lift helicopter carrying a vehicle on a cable
var sling_cargo: Vehicle = null  # (heli) what's hanging under it
var sling_target: Vehicle = null  # (heli) what it's going to pick up
var slung_by: Vehicle = null  # (cargo) the helicopter carrying it
var sling_eid := 0  # (heli, replicated) the load's entity, for the cables
var _sling_t := 0.0
var _swing := Vector3.ZERO  # (heli) where the load hangs, off plumb under the hook
var _swing_v := Vector3.ZERO
var _hook_v := Vector3.ZERO  # (heli) the hook's velocity last tick, for the swing
# the rotor (host): its speed as a share of flight rpm, and how long it's sat
# with nothing to do (see _spool)
var rotor_rpm := 0.35
var _rotor_idle := 20.0
var _rotor_want := false
# suspension (view): pitch, roll, heave and how fast each is changing
var _sus := Vector3.ZERO
var _sus_v := Vector3.ZERO
var _gun_kick := 0.0  # (view) how far the turret is jolted back by its own gun
var aim_offset := Vector3.INF  # (replicated) where the crew lay their guns, from the vehicle (INF: nowhere), so a client's view lays them too
var _mg_lay := PackedVector2Array()  # (view) each machine-gun mount's traverse and elevation
var _mg_rate := PackedVector2Array()  # (view) and how fast each is moving
var _mg_recoil := 0.0  # (view) how far the machine gun has run back on its cradle
var _mg_climb := 0.0  # (view) how far its muzzle has jumped with the last rounds
## A standing gunner: his grips at his chest, his body this far behind them.
const GUNNER_CHEST := 1.3
const GUNNER_REACH := 0.32
var _gunners: Array = []  # (view) the man on each crew-served mount (a SoldierModel; true: not made yet), null where none
var _gunner_fire := 0.0  # (view) seconds since the mounted gun last fired, for its gunner
var _gunner_skip := 0  # (view) frames since the gunners were last posed
var _mg_heat := 0.0  # (view) how hot the mounted gun's barrel is from its last bursts
var _smoke_t := 0.0  # (view) until its next wisp of barrel smoke
var _gunner_dt := 0.0
var _turret_rest := Vector3.INF
var _vel_s := Vector3.ZERO
var _vel_prev := Vector3.ZERO
var turret: Node3D
var tail_rotor: Node3D
var blades: Node3D
var blur: MeshInstance3D
var _tail_blades: Node3D  # the tail rotor's blades and the disc shown for them at flight speed
var _tail_blur: Node3D
var wheels: Array = []
var always_animate_tracks := false  # Long-lens footage also needs distant shoe contact.
var _belt_yaw := 0.0
var _belt_origin := Vector3.ZERO
var _engine_sound: AudioStreamPlayer3D
var _track_sound: AudioStreamPlayer3D
var _drive_load := 0.0
var _last_pos := Vector3.ZERO
## (view) How much snow it carries (see _snow_view), as last drawn, and its parts.
var _snow := -1.0
var _snow_drawn := Vector3(-1, -1, -1)  # (as last drawn: the hull's, the gun's, the engine's run)
var _snow_yaw := 0.0
var _barrel_snow := -1.0
var _barrel_hot := 0.0  # (view) 1 just fired, cooling to 0
var _engine_run := 0.0  # (view) s its engine has been running, for the warmth on its deck
var _snow_meshes: Array[MeshInstance3D] = []
var _rotor_spd := 0.0
var engine_exhaust: GeometryInstance3D
var _rotor_snd: AudioStreamPlayer3D
var _rotor_vol := 0.0
var _wash: Node3D  # (view) dust or spray thrown out from under a low helicopter
var _sway_t := 0.0  # (view) a hovering helicopter's gentle wander
var _model_rest := Vector3.INF
var burner: Node3D
var dust: GeometryInstance3D  # (GPU or CPU particles: see Vfx.part)
var bent_skirts := 0
var _burn_state := -1
var _vis := true
## The shape laid over her model where buildings and trees hide her from the
## camera (UnitSilhouette), null while there's none.
var _shape: ShaderMaterial = null
var _shape_t := 0.0
# the crew's behaviour tree (see VehicleBrain)
var bt_path := ""
var bt_cd := {}
var brain_state := ""  # "", "withdraw", "evade", "wait"
var brain_t := 0.0
var brain_resume: Dictionary = {}
var brain_hold := false  # waiting for the infantry: stop where it is
var face_yaw := INF  # at a halt: the way to turn the hull (front armour to the threat)
## The way the player told it to face at the end of its move (INF: none
## given): it gets there nose first or backs in, whichever keeps the front
## plate that way (see VehicleApproach), turns to it there, and its turret
## watches that way meanwhile. The crew's own moves keep it.
var order_face := INF
var _approach_face := INF  # (the facing the route being asked for is planned against)
var approach := ""  # VehicleApproach.FWD / REV / PIVOT for the move under way ("" without a facing)
var brain_overruled := false  # told to fight on though badly damaged
var _brain_order := false


func ekind() -> String:
	return "vehicle"


func display_name() -> String:
	return vdef.get("name", "Vehicle")


func apply_props(d: Dictionary) -> void:
	if d.has("vkind"):
		vkind = d.vkind
	if d.has("team"):
		team = d.team
	if d.has("owner"):
		owner_peer = d.owner
	if d.has("pos"):
		position = d.pos
		net_pos = d.pos
	if d.has("yaw"):
		rotation.y = d.yaw
		net_yaw = d.yaw
	if d.has("max_hp"):
		max_hp = d.max_hp
	if d.has("bent_skirts"):
		bent_skirts = d.bent_skirts
		if _vm:
			_vm.pose_skirts(bent_skirts)
	if d.has("roe"):
		roe = d.roe
	if d.has("prio"):
		prio = d.prio
	if d.has("smoke"):
		smoke_left = d.smoke
	if d.has("aps"):
		aps_left = d.aps
		_ammo_told = true
	if d.has("cram"):
		cram_left = d.cram
		_ammo_told = true
	if d.has("pax"):
		pax = d.pax
	if d.has("pilot"):
		pilot_peer = int(d.pilot)
		piloted = pilot_peer != 0
		if world and world.pilot:
			world.pilot.seat_changed(self)
	if d.has("ropes"):
		ropes = d.ropes
		if OS.has_environment("FL_DEBUG_ROPE") and not srv:
			print("ROPE client %s ropes=%d t=%.0f" % [vkind, ropes, world.time])


func get_props() -> Dictionary:
	var d := {"vkind": vkind, "team": team, "owner": owner_peer, "pos": position, "yaw": rotation.y, "max_hp": max_hp,
		"roe": roe, "prio": prio, "smoke": smoke_left, "pax": pax}
	if bent_skirts:
		d["bent_skirts"] = bent_skirts
	if piloted:
		d["pilot"] = pilot_peer
	if vdef.has("aps"):
		d["aps"] = aps_left
	if vdef.has("cram"):
		d["cram"] = cram_left
	if ropes > 0:
		d["ropes"] = ropes
	return d


var pax: Array = []  # (replicated) who's aboard: [squad id, men, squad name] for each squad


## Who's aboard changed: tell the clients (the command card's dismount orders).
func _pax_changed() -> void:
	if not srv:
		return
	var by := {}
	var order := []
	for s in passengers:
		if not is_instance_valid(s) or s.gone:
			continue
		if not by.has(s.sid):
			by[s.sid] = 0
			order.append(s.sid)
		by[s.sid] += 1
	var out := []
	for sid in order:
		var sq: Squad = world.squads.get(sid)
		out.append([sid, by[sid], sq.display_name() if sq else ""])
	if out == pax:
		return
	pax = out
	world.push_props(self, {"pax": pax})


## A standing order: fire discipline ("roe") or target priority ("prio").
func set_standing(kind: String, value: int) -> void:
	if kind == "prio":
		prio = clampi(value, 0, Prio.size() - 1)
	else:
		roe = clampi(value, 0, 2)
	world.push_props(self, {kind: prio if kind == "prio" else roe})


## Shot at lately: a "return fire" crew may answer.
func fired_on() -> bool:
	return world.time - fired_on_t < 10.0


## The crew may fire on this one under its fire discipline.
func may_engage(e: Entity) -> bool:
	if roe == 0 or e == forced_target or (roe == 1 and fired_on()):
		return true
	return e != null and not e.gone and Defs.flat(e.position - position).length() < OVERRUN_R


func on_spawned() -> void:
	vdef = Defs.VEHICLES[vkind]
	if base() in ["attack_heli", "lift_heli"]:
		flight = HelicopterFlight.new()
		if position.y - world.ground_y(position) > 0.3:
			rotor_rpm = 1.0  # (put in the air, as by a scenario: already flying)
			_rotor_idle = 0.0
	if srv:
		if base() == "supply":
			position = world.nav.nearest_walkable(position, true)
			position.y = world.ground_y(position)
		max_hp = float(vdef.hp)
		hp = max_hp
		body = StaticBody3D.new()
		body.collision_layer = Defs.L_VEHICLE
		body.collision_mask = 0
		body.set_meta("eid", eid)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = _hull_size()
		cs.shape = bs
		cs.position = Vector3(0, bs.size.y * 0.5, 0)
		body.add_child(cs)
		add_child(body)
	net_pos = position
	net_yaw = rotation.y
	net_init = true
	rearm()
	if srv and world.defence != null:  # (a bare world, as some tests build, has none)
		world.defence.guard(self)
	if base() in ["lift_heli", "uav"]:
		uav_dest = Vector3(position.x, 0.0, position.z)
	if world.has_view:
		var lt := Time.get_ticks_usec()
		_build_model()
		if World.load_prof:
			World.lacc("models: vehicles (units)", lt)


func _build_camera_mounts() -> void:
	if not model or not _vm:
		return
	var size := _hull_size()
	_add_exterior_cameras(model, size)
	if not _vm.belts.is_empty() or not _vm.wheels.is_empty():
		var label := &"Tracks" if not _vm.belts.is_empty() else &"Wheels"
		var side := Vector3(size.x * 0.46, size.y * 0.26, 0)
		_camera_mount(label, model, side + Vector3(size.x * 1.35, size.y * 0.33, size.z * 0.45), side)
	if _vm.rotor:
		_camera_mount(&"Cabin side", model, Vector3(size.x * 1.4, size.y * 0.75, size.z * 0.28), Vector3(0, size.y * 0.5, -size.z * 0.16))
		if int(vdef.get("sling", -1)) >= 0:
			# Frame the rotor against the sky and keep the load and its shadow below.
			_camera_mount(&"Sling load", model, Vector3(-size.z * 1.12, -size.z * 0.10, -size.z * 0.70), Vector3.DOWN * SLING_ROPE * 0.26, true)
			# Looking past the landing gear shows when the load clears its shadow.
			_camera_mount(&"Cargo door", model, Vector3(-size.x * 0.65, size.y * 0.44, size.z * 0.07), Vector3.DOWN * SLING_ROPE * 0.97)
	elif is_boat():
		_camera_mount(&"Bow", model, Vector3(size.x * 0.32, size.y * 1.15, -size.z * 0.68), Vector3(0, size.y * 0.55, 0))
		_camera_mount(&"Waterline", model, Vector3(size.z * 0.82, size.y * 2.4, size.z * 0.97), Vector3(0, size.y * 0.4, -size.z * 0.13), true)
		# Look past the port quarter to the water beyond the bow.
		_camera_mount(&"Stern quarter", model, Vector3(-size.z * 0.85, size.y * 1.35, size.z * 1.25), Vector3(size.z * 0.74, size.y * 1.2, -size.z * 0.18), true)
		if vkind == "patrol_ship":
			# Look down over the port rail so the bridge and passing boat share the frame.
			_camera_mount(&"Bridge roof", model, Vector3(-2.5, 6.85, 1.5), Vector3(-6.9, 1.15, -7.4))
		if vkind == "rhib":
			# Stand beside the RHIB console, looking over the starboard tube.
			_camera_mount(&"Starboard", model, Vector3(0.72, 2.44, -0.44), Vector3(2.55, 2.0, -8.5))
			_camera_mount(&"Helm", model, Vector3(1.12, 2.24, 1.58), Vector3(1.1, 1.4, -7.5))
	if _vm.gun_mount and _vm.gun_tip:
		# Look back along the moving tube so the turret stays in the picture.
		_camera_mount(&"Barrel", _vm.gun_tip, Vector3(2.9, 0.92, -1.9), Vector3(-0.1, 0.0, 1.8))
	if turret and _vm.periscope.is_finite():
		var eye := _vm.periscope
		_camera_mount(&"Periscope", turret, eye, eye + Vector3.FORWARD)
	if turret and _vm.roof_gun.is_finite():
		_camera_mount(&"Roof gun", turret, _vm.roof_gun + Vector3(-0.95, 0.62, 1.15), _vm.roof_gun + Vector3(0, 0, -0.7))
	if _vm.engine_deck.is_finite():
		_camera_mount(&"Engine deck", model, Vector3(size.x * 1.3, size.y * 2.55, size.z * 1.47), _vm.engine_deck + Vector3.UP * 0.65)


func has_tank_model() -> bool:
	return vdef.get("model", vkind) in ["tank", "old_tank"]


func _hull_size() -> Vector3:
	return vdef.get("size", Vector3(2.3, 2.6, 6.0))


## What it is (see Defs.VEHICLES): "tank", "afv", "car", "spaa", "attack_heli",
## "lift_heli", "supply", ...
func base() -> String:
	return String(vdef.get("base", "tank"))


## 0 light (a pickup, a jeep), 1 medium (an APC, a truck), 2 heavy (a tank).
func weight() -> int:
	return int(vdef.get("weight", 1))


## A light vehicle with a roof gun: it can't push through a house wall.
func is_light() -> bool:
	return base() in ["car", "spaa", "ugv"] and weight() == 0


## A helicopter (flying or not).
func is_heli() -> bool:
	return vdef.get("air", false)


## Runs itself (the supply convoy and supply helicopters): not yours to command.
func is_auto() -> bool:
	return vdef.get("auto", false)


func is_air() -> bool:
	return is_heli() and (position.y - world.ground_y(position)) > 3.0


func is_boat() -> bool:
	return vdef.get("base", "") == "boat"


func is_moving() -> bool:
	return path_pending or path_i < path.size() or (is_heli() and velocity.length() > 0.5)


## Missiles back to a full load (built with them; an ammo truck refills them).
func rearm() -> void:
	var a: Array = vdef.get("atgm", [0, 0.0])
	atgm_left = int(a[0])
	var s: Array = vdef.get("sam", [0, 0.0])
	sam_left = int(s[0])
	torp_left = Warship.torpedoes(self)
	flares_left = int(vdef.get("flares", 0))
	if srv or not _ammo_told:
		if vdef.has("aps"):
			set_aps(int(vdef.aps.get("n", 0)))
		if vdef.has("cram"):
			set_cram(int(vdef.cram.get("n", 0)))


## The charges left in its active protection system (players see the count).
func set_aps(n: int) -> void:
	if n == aps_left:
		return
	if srv and world.time > 0.0 and n > aps_left:
		world.stat("aps_rearmed")
	aps_left = n
	if srv:
		world.push_props(self, {"aps": aps_left})


## The bursts left in a gun truck's drums.
func set_cram(n: int) -> void:
	if n == cram_left:
		return
	if srv and world.time > 0.0 and n > cram_left:
		world.stat("cram_rearmed")
	cram_left = n
	if srv:
		world.push_props(self, {"cram": cram_left})


func get_exclude() -> Array:
	return [body.get_rid()] if body else []


func exposed_points() -> Array:
	return [position + Vector3(0, 1.2, 0), position + Vector3(0, 1.8, 0), position + Defs.dir_of(rotation.y) * 2.0 + Vector3(0, 1.0, 0)]


func center_point() -> Vector3:
	return position + Vector3(0, 1.1, 0)


## How easy it is to hit, against a man's 1.0: a truck or a tank is a barn
## door, a quad bike a man, a quadcopter drone a bird.
func hit_factor() -> float:
	return float(vdef.get("hit", 2.0))


func needs_repair() -> bool:
	return track_broken or hp < max_hp - 1.0


func repair(amount: float) -> void:
	if on_fire:
		# (the engineers put the fire out before they start on anything else)
		_fire_out("put out")
		return
	hp = minf(max_hp, hp + amount * max_hp / 40.0)
	if track_broken:
		track_fix += amount
		if track_fix >= 6.0:
			track_broken = false
			track_fix = 0.0
			world.send_msg(team, "info", "%s track repaired." % display_name(), position)
	if bent_skirts and not needs_repair():
		_set_bent_skirts(0)


func turret_pos() -> Vector3:
	if base() == "attack_heli":
		return position + Vector3(0, float(vdef.get("gun_h", 0.8)), 0) + Defs.dir_of(rotation.y) * 2.3
	return position + Vector3(0, float(vdef.get("gun_h", 2.2)), 0)


func weapon_muzzle(weapon: String) -> Vector3:
	var local := VehicleSockets.point(vkind, weapon, turret_yaw)
	if local == Vector3.INF:
		return turret_pos() + Defs.dir_of(rotation.y + turret_yaw) * (4.2 if weapon == "gun" else 1.0)
	var pose := Basis(Vector3.UP, rotation.y)
	if is_heli():
		pose *= Basis.from_euler(Vector3(flight_pitch, 0, flight_roll))
	return position + pose * local


func barrel_tip() -> Vector3:
	return weapon_muzzle("gun")


# --- orders --------------------------------------------------------------------------

## The crew's own move (see VehicleBrain): doesn't count as a new order.
func drive_to(p: Vector3) -> void:
	_brain_order = true
	order_move(p)
	_brain_order = false


## An AI commander's orders wait while the crew takes a wreck back for repairs
## (a player's go through: it's their call).
func _crew_busy() -> bool:
	return brain_state == "withdraw" and owner_peer < 0 and not _brain_order


func order_move(p: Vector3, foot_mode := -1, face := INF) -> void:
	if _crew_busy():
		return
	if not _brain_order:
		order_face = face
		face_yaw = face
	# (the crew's own moves - backing out of a missile's way - are driven
	# their own way, though it still turns to the facing when it stops)
	_approach_face = INF if _brain_order else order_face
	approach = ""
	_route_retries = 0
	col_head = null  # (any other order takes it out of a column)
	_col_cap = INF
	assault = false
	if base() == "supply":
		return
	if base() == "attack_heli":
		forced_target = null
		gs_dest = Vector3(p.x, 0.0, p.z)
		return
	if base() == "lift_heli":
		lift_dest = _landing_spot(p)
		_rope_wave_off()
		if lift_phase in [3, 4, 7]:
			lift_phase = 2 if (position.y - world.ground_y(position)) > 3.0 else 1
		return
	if base() == "uav":
		uav_dest = Vector3(p.x, 0.0, p.z)
		return
	forced_target = null
	if is_boat():
		path = world.nav.find_boat_path(position, p)
	else:
		_foot_mode = foot_mode
		_request_ground_path(p, 0.5)
	path_i = 0
	_stuck_t = 0.0
	_stuck_p = position
	if not _brain_order:
		keep_aboard = false  # moving on: they'll get out wherever it stops
		if brain_state == "withdraw":
			brain_overruled = true  # sent back in damaged: the crew does as it's told
		brain_state = ""
		brain_hold = false
		brain_resume = {}


## Falls in behind `ahead` in a column led by `head`, for its own spot
## `dest` at the end of the move: vehicles on the march as a column, the way
## they take a road. The head plans the route; each of the others drives
## (on a short route of its own) to where it meets that route, ahead of it,
## and on along it, a march interval behind the one in front; near the end
## each leaves the column for its spot. Nobody retraces another's way out of
## a vehicle park, nobody plans the long route again, and at a bridge or a
## gap in a wall they go through one after another, not side by side.
##
## The column's route runs to `end`, the middle of where they're all going,
## and each leaves it for its own spot (the head too) as it nears the end:
## the first there take the spots out at the edges, so the way down the
## middle stays clear for those still coming up. (The head is the one with
## no `ahead`.)
func order_column(ahead: Vehicle, head: Vehicle, dest: Vector3, end: Vector3, face := INF) -> void:
	order_move(end)
	if _crew_busy():
		return
	col_face = face
	col_head = head
	col_ahead = ahead
	col_dest = dest
	col_end = end
	col_route = PackedVector3Array()
	col_k = -1
	if ahead == null:
		return  # (the head drives its own route to the end)
	# (it holds where it is until the head's route is known)
	_path_revision += 1
	path_pending = false
	path = PackedVector3Array()
	path_i = 0


## Driving in column (see order_column).
func _column_tick() -> void:
	var h := col_head
	var near := Defs.flat(col_end - position).length() < 30.0 or Defs.flat(col_dest - position).length() < 30.0
	if not is_instance_valid(h) or h.gone or h.hp <= 0.0 or near:
		# the column's broken up (the head's knocked out), or it's near
		# enough: off to its own spot
		var d := col_dest
		col_head = null
		_col_cap = INF
		world.stat("convoy_peel")
		order_move(d, -1, col_face)
		return
	if h == self:
		return
	if col_k < 0:
		if h.path_pending or h.path.is_empty():
			return
		# join the head's route at its nearest point ahead of the head's
		# own place on it (or the last point, if it's further on already)
		col_route = h.path.duplicate()
		var best := col_route.size() - 1
		var bd := INF
		for k in range(mini(h.path_i, col_route.size() - 1), col_route.size()):
			var dq := Defs.flat(col_route[k] - position).length_squared()
			if dq < bd:
				bd = dq
				best = k
		col_k = best + 1
		_request_ground_path(col_route[best], 0.0)
		return
	if not path_pending and col_k < col_route.size():
		path.append_array(col_route.slice(col_k))
		col_k = col_route.size()
	# keep a march interval behind whichever of the column is in front of it
	# (not only the one it fell in behind: a quicker one may join the route
	# further on)
	_col_cap = INF
	var fwd := Defs.dir_of(rotation.y)
	for a: Vehicle in world.vehicles_near(position + fwd * 10.0, 14.0):
		if a == self or a.gone or a.hp <= 0.0 or a.col_head != h:
			continue
		var rel := Defs.flat(a.position - position)
		var dist := rel.length()
		if dist < 0.1 or rel.dot(fwd) < dist * 0.7:
			continue  # (not in front of it)
		var gap := (_hull_size().z + a._hull_size().z) * 0.5 + 6.0
		_col_cap = minf(_col_cap, maxf(0.0, dist - gap + maxf(0.0, a.speed)))


## Attack-move: drive on, but halt for a steady shot whenever there's something in range.
func order_assault(p: Vector3) -> void:
	if _crew_busy():
		return
	order_move(p)
	assault = true
	assault_dest = p


func is_tracked() -> bool:
	return vdef.get("tracked", false)


## How many men it can carry besides its crew (its own section's size unless
## the definition says otherwise).
func seats() -> int:
	if vdef.has("seats"):
		return int(vdef.seats)
	var key := String(vdef.get("carry", ""))
	if key != "" and Defs.SQUADS.has(key):
		return maxi(4, (Defs.SQUADS[key].members as Array).size())
	return 0


func seats_free() -> int:
	var n := 0
	for s in passengers:
		if is_instance_valid(s) and not s.gone:
			n += 1
	return seats() - n


## How far `p` is from her hull, along the ground (0 alongside or on her).
func hull_gap(p: Vector3) -> float:
	var size := _hull_size()
	var local := Basis(Vector3.UP, -rotation.y) * Defs.flat(p - position)
	return Vector2(maxf(absf(local.x) - size.x * 0.5, 0.0), maxf(absf(local.z) - size.z * 0.5, 0.0)).length()


## Everyone inside her: the men in the back, and a player's commander at her
## controls (who takes no seat of theirs).
func _aboard() -> Array:
	if rider != null and is_instance_valid(rider) and not rider in passengers:
		return passengers + [rider]
	return passengers


## A soldier climbs in (he's hidden inside until it dismounts him).
func board(s: Soldier) -> bool:
	if seats_free() <= 0 or (is_heli() and (position.y - world.ground_y(position)) > 1.0) or gone:
		return false
	passengers.append(s)
	s.riding = self
	s.hide_in("vehicle", 9999.0, null)
	world.stat("boarded")
	_pax_changed()
	return true


## Fill the troop compartment with a fresh squad (IFVs and APCs come with one).
func embark_new_squad() -> void:
	var key := String(vdef.get("carry", ""))
	if key == "" or not Defs.SQUADS.has(key):
		return
	var sq: Squad = world.rules.spawn_squad(key, team, owner_peer, position)
	for s in sq.members:
		passengers.append(s)
		s.riding = self
		s.hide_in("vehicle", 9999.0, null)
	_pax_changed()


## The bank or beach a boat is lying off (within reach of wading), or INF.
func _shore() -> Vector3:
	var s := world.nav.nearest_walkable(position)
	return s if Defs.flat(s - position).length() < 15.0 else Vector3.INF


## Ramp down: the section piles out behind the vehicle and goes to work.
## The player can drop only some of them: `n` men (the last in, so a squad's
## leader stays with the rest of it), or squad `sid`; the rest stay aboard
## until they're dismounted too, or it moves on and stops again.
func dismount(n := 0, sid := 0) -> void:
	if passengers.is_empty():
		return
	var out := []
	for s in passengers:
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN and (sid == 0 or s.sid == sid):
			out.append(s)
	if n > 0 and n < out.size():
		out = out.slice(out.size() - n)
	if out.is_empty():
		return
	var partial := out.size() < passengers.size()
	var back := -Defs.dir_of(rotation.y)
	var side := back.cross(Vector3.UP)
	if is_boat():
		# over the side and up the beach
		var shore := _shore()
		if shore == Vector3.INF:
			return
		var up := Defs.flat(shore - position).normalized()
		back = up
		side = up.cross(Vector3.UP)
	var sqs := []
	var i := 0
	for s in out:
		s.riding = null
		var at := position + back * 3.6 + side * (i - 1.5) * 1.3
		if is_boat():
			at = world.nav.nearest_walkable(_shore() + side * (i - 1.5) * 1.3)
		s.unhide(at)
		passengers.erase(s)
		if s.squad and not s.squad in sqs:
			sqs.append(s.squad)
		i += 1
	# (men who died aboard, or were freed, go from the list too)
	for s in passengers.duplicate():
		if not is_instance_valid(s) or s.gone or s.life != Soldier.Life.HIDDEN:
			passengers.erase(s)
	keep_aboard = partial and not passengers.is_empty()
	_pax_changed()
	world.stat("dismount_part" if partial else "dismount")
	var fwd := Defs.dir_of(rotation.y)
	for sq in sqs:
		var lead: Soldier = sq.get_leader()
		if lead:
			if partial:
				lead.say("Dismount! You lot, with me!" if team == 0 else "Out! You, you, with me!", true)
			else:
				lead.say("Dismount! Go, go, go!" if team == 0 else "Out! Everybody out!", true)
		if (assault or is_boat()) and assault_dest != Vector3.INF:
			sq.order_assault(assault_dest, fwd)
		else:
			sq.order_defend(position + fwd * 8.0, fwd)


func _dismount_check(dt: float) -> void:
	if passengers.is_empty() or base() == "lift_heli":
		return
	_dis_t -= dt
	if _dis_t > 0.0:
		return
	_dis_t = 0.5
	if is_boat():
		# boats put their men ashore where they stop by a bank or a beach -
		# at the end of a trip, not the moment they've climbed aboard
		if _landing and path_i >= path.size() and absf(speed) < 0.8 and _shore() != Vector3.INF:
			_landing = false
			dismount()
		return
	var arrived := path_i >= path.size() and speed < 0.6
	var close := false
	if assault:
		for e in world.units_near(position, 70.0):
			if e.team != team and e.team >= 0 and e.visible_to_team(team) and (not (e is Soldier) or e.life == Soldier.Life.ALIVE):
				close = true
				break
	if hp < max_hp * 0.4 or (not keep_aboard and (arrived or close)):
		dismount()


## Can this helicopter lift that vehicle on its sling?
func can_sling(v: Vehicle) -> bool:
	return base() == "lift_heli" and int(vdef.get("sling", -1)) >= 0 and v != null and v != self and not v.gone and v.team == team \
		and not v.is_heli() and not v.is_boat() and not v.is_auto() and v.weight() <= int(vdef.sling) and v.slung_by == null and sling_cargo == null


## Go and pick that vehicle up on the sling (it's hooked from the hover, then
## waits, hanging, for the order to take it somewhere).
func order_sling(v: Vehicle) -> void:
	if not can_sling(v) or lift_phase in [9, 10]:
		return
	rope_dest = Vector3.INF
	sling_target = v
	lift_dest = Vector3.INF
	_sling_t = 0.0
	lift_phase = 5 if (position.y - world.ground_y(position)) > 3.0 else 1
	world.stat("sling_order")


## (server) Plans the way to where it's going afresh, from here: the road it
## was on has been cut (Structure._reroute).
func reroute() -> void:
	if path.is_empty():
		return
	_request_ground_path(path[path.size() - 1], _path_care)


func _request_ground_path(destination: Vector3, care: float) -> void:
	_path_care = care
	_path_revision += 1
	_route_retry_t = 0.0
	path_pending = true
	path_destination = destination
	var revision := _path_revision
	path = PackedVector3Array()
	path_i = 0
	world.nav.request_path(self, destination, true, team, care, func(points: PackedVector3Array) -> void:
		if revision != _path_revision:
			return
		path_pending = false
		if gone or hp <= 0.0:
			return
		path = _fillet(_approach_route(points))
		path_i = 0
		if points.is_empty() and Defs.flat(destination - position).length() > 4.0:
			# no way there from here just now (hemmed in by wrecks, a wall
			# gone up, the grid still being re-linked round a crater): it
			# doesn't give the order up, it looks again shortly
			world.stat("veh_no_route")
			_route_retry_t = 3.0 if _route_retries < 10 else 0.0
			_route_retries += 1
		else:
			_route_retries = 0)


## A route with a facing to end on (order_face): whether to drive it nose
## first or back along it (VehicleApproach.choose), and for a hull that can't
## turn on the spot, the last stretch lined up so it arrives facing that way.
func _approach_route(points: PackedVector3Array) -> PackedVector3Array:
	approach = ""
	if _approach_face == INF or is_boat() or points.is_empty():
		return points
	var mp := motion_profile()
	var armour := clampf(float(vdef.get("armor", 0)) / 3.0, 0.25, 1.0)
	approach = VehicleApproach.choose(position, rotation.y, points, _approach_face, is_tracked(),
		float(mp.hull_turn) * 0.75, float(vdef.speed), float((mp.handling as Array)[3]), armour)
	world.stat("veh_face_" + approach)
	if approach == VehicleApproach.PIVOT or (approach == VehicleApproach.FWD and is_tracked()):
		return points  # (a tracked hull pivots to the facing when it gets there)
	var tracks := is_tracked()
	return VehicleApproach.lead_in(position, points, _approach_face, approach == VehicleApproach.REV,
		func(a: Vector3, b: Vector3) -> bool: return world.nav.can_step(a, b, true, tracks))


func order_attack(t: Entity) -> void:
	_foot_mode = -1
	order_face = INF
	_approach_face = INF
	col_head = null
	_col_cap = INF
	forced_target = t
	if base() == "attack_heli":
		gs_dest = Vector3(t.position.x, 0.0, t.position.z)
		return
	var d := Defs.flat(t.position - position)
	if d.length() > 45.0:
		if is_boat():
			path = world.nav.find_boat_path(position, t.position - d.normalized() * 40.0)
		else:
			_request_ground_path(t.position - d.normalized() * 40.0, 0.2)
		path_i = 0


func order_stop() -> void:
	_foot_mode = -1
	order_face = INF
	_approach_face = INF
	col_head = null
	_col_cap = INF
	_path_revision += 1
	path_pending = false
	path_destination = Vector3.INF
	_route_retry_t = 0.0
	world.nav.cancel_path(eid)
	if base() == "lift_heli" and not is_auto():
		sling_target = null
		lift_dest = Vector3.INF
		_flight_hold = position
		_rope_wave_off()
		if lift_phase != 10:
			lift_phase = 7 if (position.y - world.ground_y(position)) > 0.6 else 0
	if base() == "uav":
		uav_dest = Vector3(position.x, 0.0, position.z)
	if base() == "attack_heli":
		gs_dest = Vector3(position.x, 0.0, position.z)
	path = PackedVector3Array()
	path_i = 0
	forced_target = null


# --- simulation ----------------------------------------------------------------------

func sim(dt: float) -> void:
	if slung_by == null and not is_boat() and not is_heli() and base() != "uav":
		position.y = world.terrain.landform.height(position)
	if slung_by != null:
		if not is_instance_valid(slung_by) or slung_by.gone or slung_by.sling_cargo != self:
			_drop_from_sling()
		return  # hanging under a helicopter: it does nothing of its own
	if crashing != 0:
		_crash_tick(dt)
		return  # shot down: she's just falling
	cannon_t -= dt
	mg_t -= dt
	_squeeze_t -= dt
	if on_fire:
		_engine_fire(dt)
		if gone:
			return
	if vdef.has("sam_setup") and (absf(speed) > 0.3 or path_pending or path_i < path.size()):
		halted_t = world.time  # (a launcher on the move: it sets up again when it stops)
	if knock_v.length_squared() > 0.0025:
		var np := position + knock_v * dt
		if world.nav.walkable(np) and Defs.in_map(np, 4.0):
			position = np
		else:
			knock_v = Vector3.ZERO
		knock_v = knock_v.move_toward(Vector3.ZERO, 7.0 * dt)
	_stabilization_rate = 0.0
	var b := base()
	if piloted:
		_pilot_tick(dt)
	elif b == "supply":
		var truck_yaw := rotation.y
		var before_truck := position
		_truck_tick(dt)
		if before_truck != position or truck_yaw != rotation.y:
			_settle_hull(before_truck, truck_yaw, false)
		smash_t -= dt
		if smash_t <= 0.0:
			smash_t = 0.15
			_smash()
	elif b == "lift_heli":
		if vdef.get("supply", false):
			_heli_tick(dt)
		else:
			_lift_tick(dt)
	elif b == "attack_heli":
		_gunship_tick(dt)
	elif b == "uav":
		_uav_tick(dt)
	elif b == "boat":
		scan_t -= dt
		if scan_t <= 0.0:
			scan_t = 0.5
			_scan()
		_boat_drive(dt)
		_dismount_check(dt)
		# a warship's main battery bombards the shore as she steams (Warship)
		if vdef.has("art"):
			_arty_tick(dt)
		if _lay_yaw == INF or not vdef.has("art"):
			_turret_tick(dt)
		_fire_tick()
		if vdef.has("torpedo") or vdef.has("art"):
			Warship.tick(self, dt)
	else:
		scan_t -= dt
		if scan_t <= 0.0:
			scan_t = 0.5
			_scan()
			if VehicleBrain.applies(self):
				VehicleBrain.think(self)
		var hull_yaw := rotation.y
		var before_drive := position
		_drive(dt)
		var crushes := is_tracked() and not is_light()
		if before_drive != position or hull_yaw != rotation.y:
			_settle_hull(before_drive, hull_yaw, crushes)
		if b == "tank" and _target_ok():
			var available := maxf(0.0, float(motion_profile().traverse) - absf(_traverse)) * dt
			var correction := clampf(wrapf(rotation.y - hull_yaw, -PI, PI), -available, available)
			turret_yaw = wrapf(turret_yaw - correction, -PI, PI)
			_stabilization_rate = absf(correction) / maxf(dt, 0.00001)
		_dismount_check(dt)
		if vdef.has("art"):
			_arty_tick(dt)
		if _lay_yaw == INF or not vdef.has("art"):
			_turret_tick(dt)
		_fire_tick()
		if vdef.has("service"):
			_service_tick(dt)
		smash_t -= dt
		if not crushes and smash_t <= 0.0:
			smash_t = 0.15
			_smash()
	var laid := _salvo > 0 or (vdef.has("art") and world.time - last_fire_t < 4.0)
	if vdef.has("sam_setup"):
		# a missile battery raises its canisters as the last thing in setting up
		# (the pack takes a couple of seconds to come up), so it stands raised
		# by the time it may fire and the missile leaves the way it points
		laid = sam_left > 0 and world.time - halted_t >= float(vdef.sam_setup) - PACK_RISE
	var grounded := is_heli() and (position.y - world.ground_y(position)) < 0.6
	var spooled := is_heli() and (_rotor_want or not grounded)
	flags = (F_TRACK if track_broken else 0) | (F_FIRE if world.time - last_fire_t < 0.3 else 0) | (F_BLOCKED if blocked_t > 2.0 else 0) \
		| (F_ELEV if laid else 0) | (F_GROUND if grounded else 0) | (F_SPOOL if spooled else 0) | (F_BURNING if on_fire else 0)


# --- driving ----------------------------------------------------------------------------
#
# A vehicle follows its route the way a driver does: it steers for a point some
# way down the road (further the faster it goes), slows for the bends ahead and
# brakes to stop where it's going. Wheeled vehicles steer like cars - a real
# turning circle from their wheelbase and steering lock, no turning on the spot;
# tracked ones skid-steer - they can pivot where they stand, but turn wider the
# faster they go. Weight decides how hard they accelerate and brake and how
# fast they can take a bend. A spot close behind is backed into rather than
# reached by driving round in a circle, and a vehicle keeps its distance behind
# another on its line rather than driving into it.

var yaw_rate := 0.0  # how fast it's turning (rad/s, + to the left)
var _rev := false  # backing up to where it's going
## The turn plan: how it sets about the route it has (decided once a route,
## as Company of Heroes 3 does, rather than tick by tick, so it never flips
## between going forward and backing up). "fwd" drives off (a tracked hull
## pivots for a sharp turn), "rev" backs into a spot close behind it, and
## "kturn" turns a wheeled vehicle round where there isn't room for one
## sweep: back with the wheel over so the nose swings round, then forward
## on full lock, as many times as it takes.
var _plan := "fwd"
var _plan_sig := Vector4.INF  # (the route it was made for: its ends)
var _kt_back := false  # backing, in a turn
var _kt_d := 0.0  # how far this leg has backed
var _kt_legs := 0


## Resolve one handling/actuator profile per vehicle, outside the tick hot path.
func motion_profile() -> Dictionary:
	if _motion_profile.is_empty():
		_motion_profile = VehicleMotion.profile(vkind, vdef)
	return _motion_profile


## [acceleration, braking (m/s²), cornering grip (m/s² sideways), reverse fraction]
func _handling() -> Array:
	return motion_profile().handling


func _wheelbase() -> float:
	return maxf(2.2, _hull_size().z * 0.58)


## The front wheels' full lock (wheeled vehicles).
func _max_steer() -> float:
	return 0.62 if weight() == 0 else 0.5


## The point `ld` metres from the vehicle along pts (from index i on), or the last point.
func _lookahead(pts: PackedVector3Array, i: int, ld: float) -> Vector3:
	var prev := Defs.flat(position)
	for j in range(i, pts.size()):
		var q := Defs.flat(pts[j])
		var dq := q.distance_to(Defs.flat(position))
		if dq >= ld:
			var dp := prev.distance_to(Defs.flat(position))
			var k := clampf((ld - dp) / maxf(dq - dp, 0.001), 0.0, 1.0)
			return prev.lerp(q, k)
		prev = q
	return Defs.flat(pts[pts.size() - 1])


## How fast it may close on a vehicle ahead going the same way (m/s): it
## follows at a gap rather than run into the back of it.
func _traffic_limit(fwd: Vector3, vmax: float) -> float:
	var lim := vmax
	var look := 6.0 + absf(speed) * 1.8
	var side := fwd.cross(Vector3.UP)
	var me := _hull_size()
	for v in world.vehicles_near(position + fwd * look * 0.5, look):
		if v == self or v.gone or v.is_air() or (v.position.y - world.ground_y(v.position)) > 1.0:
			continue
		if Defs.dir_of(v.rotation.y).dot(fwd) < 0.3 or absf(v.speed) < 0.8:
			continue  # oncoming, or standing: steered round (see _avoid)
		var rel := Defs.flat(v.position - position)
		var ahead := rel.dot(fwd)
		if ahead <= 0.0:
			continue
		var oh: Vector3 = v._hull_size()
		if absf(rel.dot(side)) > (me.x + oh.x) * 0.5 + 0.8:
			continue
		var gap := ahead - (me.z + oh.z) * 0.5
		lim = minf(lim, maxf(absf(v.speed) * 0.9, (gap - 2.5) * 0.9))
	return lim


var _avoid_cap := INF
## (scratch for _scan, kept to spare an allocation each look round)
var _scan_cands: Array[Entity] = []
## What _scan found hidden, and until when it passes them over: eid -> time.
var _scan_blocked := {}
const SCAN_RAYS := 8
const SCAN_BLOCKED_HOLD := 1.0


## The turn plan for a route (see _plan): which way round it sets off.
func _plan_turn(pts: PackedVector3Array, i: int) -> String:
	if approach == VehicleApproach.REV:
		return "rev"  # backing in, front plate towards the facing it was given
	var off := wrapf(Defs.yaw_of(_lookahead(pts, i, 6.0) - Defs.flat(position)) - rotation.y, -PI, PI)
	if absf(off) < 1.4:
		return "fwd"
	# close behind (the whole route, not just the spot): back into it, as a
	# driver would, rather than drive round in a loop. Further off, it turns
	# round and drives there: backing a long way is slow and blind. (Told
	# which way to face, that's been weighed already: see _approach_route.)
	if absf(off) > 1.9 and _route_left(pts, i) <= 15.0 and approach == "":
		return "rev"
	if is_tracked() or _sweep_clear(signf(off), absf(off)):
		return "fwd"  # (a tracked hull pivots; a wheeled one has room to come round)
	if _room_across() < _ground_turn_radius():
		# a lane or a bridge too narrow to turn in at all: back along it
		# (until there's room: see _follow)
		return "rev"
	return "kturn"


## How much room it has across its heading (m): how far its centre could
## go to either side, added together (looked at out to 8 m each way).
func _room_across() -> float:
	var side := Defs.dir_of(rotation.y + PI * 0.5)
	var room := 0.0
	for hand: float in [-1.0, 1.0]:
		var d := 0.0
		while d < 8.0 and world.nav.can_step(position, position + side * hand * (d + 0.5), true, is_tracked()):
			d += 0.5
		room += d
	return room


## The legs of a turn: backing until the nose has swung round far enough,
## or it's backed a turning circle's worth, or there's no more room behind;
## then forward on full lock until it's facing the way it's going (the
## plan's done), or the way ahead is blocked (another leg). After a
## fifth, it gives the turn up and backs the way it's going.
func _turn_legs(err: float, dt: float) -> void:
	var fwd := Defs.dir_of(rotation.y)
	var half := _hull_size().z * 0.5
	if _kt_back:
		_kt_d += absf(speed) * dt
		if absf(err) < 0.7 or _kt_d > _ground_turn_radius() * 1.3 or not world.nav.can_step(position, position - fwd * (half + 0.5), true, is_tracked()):
			_kt_back = false
			_kt_d = 0.0
			_stuck_t = 0.0  # (each leg of a turn is the turn going on, not stuck)
	elif absf(err) < 0.8:
		_plan = "fwd"
	elif not world.nav.can_step(position, position + fwd * (half + 0.5), true, is_tracked()):
		_kt_legs += 1
		if _kt_legs > 4:
			_plan = "rev"
		else:
			world.stat("veh_kturn_leg")
			_kt_back = true
			_kt_d = 0.0
			_stuck_t = 0.0


## How tight it can turn (m): a wheeled vehicle on full lock; a tracked
## one turns on the spot, but at speed takes a bend at a few metres.
func _ground_turn_radius() -> float:
	if is_tracked():
		return 2.5
	return _wheelbase() / tan(_max_steer())


## Whether it has room to come round `angle` radians (towards `hand`: + to
## port) in one forward sweep on full lock.
func _sweep_clear(hand: float, angle: float) -> bool:
	var r := _ground_turn_radius()
	var yaw := rotation.y
	var p := position
	var gone_t := 0.0
	while gone_t < angle:
		var step := minf(1.0 / r, angle - gone_t)
		yaw += hand * step
		var q := p + Defs.dir_of(yaw) * step * r
		if not world.nav.can_step(p, q, true, is_tracked()):
			return false
		p = q
		gone_t += step
	return true


## How far along the route there is still to go.
func _route_left(pts: PackedVector3Array, i: int) -> float:
	var l := 0.0
	var p := Defs.flat(position)
	for j in range(i, pts.size()):
		l += p.distance_to(Defs.flat(pts[j]))
		p = Defs.flat(pts[j])
	return l


## The route with its corners rounded to the arc it can drive (a little
## wider than its tightest turn), wherever that arc is clear: a driver
## starts his turn before the corner and comes out of it on the new line,
## rather than drive to the corner, stop the turn short and swing wide. A
## corner with no room for the arc (or a hairpin) stays a corner, where it
## slows and turns as it can.
func _fillet(pts: PackedVector3Array) -> PackedVector3Array:
	if pts.size() < 2 or is_boat():
		return pts
	var r := _ground_turn_radius() * 1.1
	var tracks := is_tracked()
	var out := PackedVector3Array()
	var a := Defs.flat(position)
	for k in pts.size():
		var b := Defs.flat(pts[k])
		if k == pts.size() - 1:
			out.append(pts[k])
			break
		var c := Defs.flat(pts[k + 1])
		var lab := a.distance_to(b)
		var lbc := b.distance_to(c)
		var keep := true
		if lab > 0.5 and lbc > 0.5:
			var u1 := (b - a) / lab
			var u2 := (c - b) / lbc
			var th := acos(clampf(u1.dot(u2), -1.0, 1.0))
			if th > 0.2 and th < 2.6:
				var tn := tan(th * 0.5)
				var rr := minf(r, 0.45 * minf(lab, lbc) / tn)
				if rr >= r * 0.6:
					var p1 := b - u1 * rr * tn
					var p2 := b + u2 * rr * tn
					var cen := b + (u2 - u1).normalized() * (rr / cos(th * 0.5))
					var a1 := atan2(p1.z - cen.z, p1.x - cen.x)
					var sweep := wrapf(atan2(p2.z - cen.z, p2.x - cen.x) - a1, -PI, PI)
					var steps := maxi(2, ceili(absf(sweep) * rr / 2.0))
					var arc := PackedVector3Array([p1])
					for s in range(1, steps):
						var ang := a1 + sweep * float(s) / steps
						arc.append(cen + Vector3(cos(ang), 0.0, sin(ang)) * rr)
					arc.append(p2)
					var clear := true
					for j in range(1, arc.size()):
						if not world.nav.can_step(arc[j - 1], arc[j], true, tracks):
							clear = false
							break
					if clear:
						out.append_array(arc)
						keep = false
		if keep:
			out.append(pts[k])
		a = b
	return out


## The furthest point along the route, short of ld, it can drive straight
## at. Rounding a building or the shoulder of a hill, the point well down the
## road is round the corner: steering for it puts the hull across the
## corner, where it scrapes along until it's wedged with the route on the far
## side. A driver steers for the corner first, and turns at it.
func _clear_lookahead(pts: PackedVector3Array, i: int, ld: float) -> Vector3:
	var d := ld
	while d > 2.5:
		d *= 0.6
		var p := _lookahead(pts, i, d)
		if world.nav.can_step(position, p, true, is_tracked()):
			return p
	return Defs.flat(pts[i])


## A vehicle standing in the way, or coming the other way, is driven round:
## the point it steers for moves off to the side - right of an oncoming one,
## the roomier side of a standing one - far enough to clear it, and it slows
## while it passes.
func _avoid(la: Vector3, fwd: Vector3) -> Vector3:
	_avoid_cap = INF
	var side := fwd.cross(Vector3.UP)  # (to the right)
	var me := _hull_size()
	var look := 8.0 + absf(speed) * 1.5
	var best := INF
	var out := la
	for v in world.vehicles_near(position + fwd * look * 0.5, look):
		if v == self or v.gone or v.is_air() or (v.position.y - world.ground_y(v.position)) > 1.0:
			continue
		var rel := Defs.flat(v.position - position)
		var ahead := rel.dot(fwd)
		if ahead <= 0.5 or ahead > look or ahead > best:
			continue
		var standing: bool = absf(v.speed) < 0.8
		if not standing and Defs.dir_of(v.rotation.y).dot(fwd) > 0.3:
			continue  # going our way: followed instead
		var lat := rel.dot(side)
		var clear: float = (me.x + v._hull_size().x) * 0.5 + 1.0
		if absf(lat) > clear:
			continue
		var go := 1.0
		if standing:
			go = -signf(lat) if absf(lat) > 0.3 else 1.0
			var past := position + fwd * ahead + side * go * clear
			# (a boat's room is open water - which is no way at all for anything on wheels)
			if (not world.nav.boat_ok(past)) if is_boat() else world.nav.vkind_at(past, is_tracked()) == Nav.SOLID:
				go = -go
			_avoid_cap = 3.0
		best = ahead
		out = Defs.flat(position) + fwd * maxf(ahead, 4.0) + side * (lat + go * clear)
	return out


## Drives along pts from index i (see above); returns the index it has got to,
## pts.size() once it's there.
func _follow(pts: PackedVector3Array, i: int, dt: float, vmax: float, may_reverse := true, lane := 0.0) -> int:
	var n := pts.size()
	var h: Array = _handling()
	if i >= n:
		_coast(dt)
		return i
	# past the points it has reached (or driven by)
	while i < n - 1:
		var pi := Defs.flat(pts[i])
		var seg := Defs.flat(pts[i + 1]) - pi
		if Defs.flat(position).distance_to(pi) < 2.5:
			i += 1
		elif seg.length() > 0.01 and (Defs.flat(position) - pi).dot(seg) > 0.0 and world.nav.can_step(position, pts[i + 1], true, is_tracked()):
			# (by it, and the next is in plain view: drifted wide at a corner,
			# the corner is still to be got round, not cut across)
			i += 1
		else:
			break
	var to_end := Defs.flat(pts[n - 1] - position).length()
	if i >= n - 1 and to_end < 1.8:
		_coast(dt)
		return n if absf(speed) < 0.4 else i
	if i >= n - 1 and not is_tracked() and not is_boat() and to_end < _ground_turn_radius():
		# the spot's within its turning circle and off to the side: steering
		# for it on full lock only circles it for ever. A driver stops where
		# he is, near enough.
		var off_end := absf(wrapf(Defs.yaw_of(Defs.flat(pts[n - 1] - position)) - rotation.y - (PI if _rev else 0.0), -PI, PI))
		if off_end > 1.1:
			_coast(dt)
			return n if absf(speed) < 0.4 else i
	vmax *= world.terrain.speed_mul(position, true, is_tracked())
	if _foot_mode >= 0:
		vmax = minf(vmax, Soldier.SPEEDS[_foot_mode] * world.terrain.speed_mul(position, false))
	# a long vehicle looks further down the road (and doesn't weave at a crawl)
	var ld0 := maxf(4.0, _wheelbase() * 1.4)
	var ld := clampf(ld0 + absf(speed) * 0.9, ld0, 16.0)
	var la := _lookahead(pts, i, ld)
	if lane != 0.0:
		# keep to the right-hand side of the road
		var rd := _lookahead(pts, i, ld + 2.5) - la
		if rd.length() > 0.1:
			la += rd.normalized().cross(Vector3.UP) * lane
	if not world.nav.can_step(position, la, true, is_tracked()):
		la = _clear_lookahead(pts, i, ld)
	if may_reverse:
		# (a route is known by its first two points: a column's grows at the far end)
		var sig := Vector4(pts[0].x, pts[0].z, pts[mini(1, n - 1)].x, pts[mini(1, n - 1)].z)
		if sig != _plan_sig:
			_plan_sig = sig
			_plan = _plan_turn(pts, i)
			_kt_back = false
			_kt_d = 0.0
			_kt_legs = 0
	else:
		_plan = "fwd"
	_rev = _plan == "rev" or (_plan == "kturn" and _kt_back)
	if not _rev:
		la = _avoid(la, Defs.dir_of(rotation.y))
	var to := la - Defs.flat(position)
	var err := wrapf(Defs.yaw_of(to) - rotation.y, -PI, PI)
	if _plan == "rev" and may_reverse and _route_left(pts, i) > 15.0 and approach != VehicleApproach.REV:
		# backing out of somewhere too tight to turn: turn round as soon as
		# there's room (looked for once a second)
		_kt_d += dt
		if _kt_d > 1.0:
			_kt_d = 0.0
			_plan = _plan_turn(pts, i)
			_kt_back = false
			_kt_legs = 0
	if _plan == "kturn":
		_turn_legs(err, dt)
	_rev = _plan == "rev" or (_plan == "kturn" and _kt_back)
	var swing := _plan == "kturn" and _kt_back  # (backing with the nose swinging round)
	var e := wrapf(err - PI, -PI, PI) if _rev else err  # measured from the way it's travelling
	# the arc that runs through the point it's steering for - but a point
	# abaft the beam is steered for as hard as one abeam: sin(e) dwindles
	# back to nothing as it comes round dead astern, and a driver (or a
	# coxswain) with where he's going right behind him puts the wheel over
	# and comes round, rather than keep on away from it
	var kappa := 2.0 * (sin(e) if absf(e) < PI * 0.5 else signf(e)) / maxf(to.length(), 1.0)
	var v_t: float = vmax * (float(h[3]) if _rev else 1.0)
	# slow for the bend ahead, and to stop where it's going
	var far := _lookahead(pts, i, 18.0) - Defs.flat(position)
	var bend := absf(wrapf(Defs.yaw_of(far) - rotation.y - (PI if _rev else 0.0), -PI, PI))
	var k_ahead := maxf(absf(kappa), 2.0 * sin(minf(bend, PI * 0.5)) / 18.0)
	v_t = minf(v_t, sqrt(float(h[2]) / maxf(k_ahead, 0.0005)))
	v_t = minf(v_t, sqrt(2.0 * float(h[1]) * maxf(0.0, to_end - 1.5)) + 0.3)
	var pivot := false
	if is_tracked():
		# skid steer: pivot on the spot for a sharp turn, wider turns at speed
		if absf(e) > 0.9:
			pivot = true
			v_t = minf(v_t, 0.8)
		var ymax: float = float(motion_profile().hull_turn) * (1.0 - 0.45 * clampf(absf(speed) / maxf(vmax, 0.1), 0.0, 1.0))
		var turn := clampf(signf(e) * float(motion_profile().hull_turn) * 0.75 if pivot else kappa * absf(speed), -ymax, ymax)
		yaw_rate = move_toward(yaw_rate, turn, float(motion_profile().hull_accel) * dt)
	else:
		# steered wheels: no tighter than full lock; slow right down for a hairpin
		var wb := _wheelbase()
		var kmax := tan(_max_steer()) / wb
		if absf(e) > 1.0:
			# the road doubles back: round on full lock, as fast as the tyres hold it
			v_t = minf(v_t, sqrt(float(h[2]) / kmax))
		var turn := clampf(kappa, -kmax, kmax) * absf(speed)
		if swing:
			# backing on full lock the way that brings the nose round to it
			turn = signf(err) * kmax * absf(speed)
			v_t = minf(v_t, 2.5)
		yaw_rate = move_toward(yaw_rate, turn, float(motion_profile().hull_accel) * dt)
		# A wheeled hull cannot pivot as its speed crosses zero.
		yaw_rate = clampf(yaw_rate, -kmax * absf(speed), kmax * absf(speed))
	if not _rev:
		v_t = minf(minf(v_t, minf(_avoid_cap, _col_cap)), _traffic_limit(Defs.dir_of(rotation.y), v_t))
	var want := -v_t if _rev else v_t
	var rate: float = float(h[0]) if absf(want) > absf(speed) and signf(want) == signf(speed + want * 0.001) else float(h[1])
	speed = move_toward(speed, want, rate * dt)
	rotation.y += yaw_rate * dt
	_move_by(Defs.dir_of(rotation.y) * speed, dt)
	return i


## Rolling to a stop where it is.
func _coast(dt: float) -> void:
	speed = move_toward(speed, 0.0, float(_handling()[1]) * dt)
	# (unless the hull is pivoting to a facing: _face drives the turn, and
	# bleeding it off here first held it to a creep of a degree a second)
	if not (face_yaw != INF and is_tracked() and not track_broken and absf(wrapf(face_yaw - rotation.y, -PI, PI)) >= 0.12):
		yaw_rate = move_toward(yaw_rate, 0.0, 2.0 * dt)
	_move_by(Defs.dir_of(rotation.y) * speed, dt)


func _move_by(v: Vector3, dt: float) -> void:
	velocity = v
	var np := position + velocity * dt
	if world.nav == null:
		# (a pilot's own computer, moving her ahead of the host's word: it has
		# no map of what's in the way, and the host says what she runs into)
		np.y = WaterMap.LEVEL if is_boat() else world.terrain.landform.height(np)
		if Defs.in_map(np, 4.0):
			position = np
		return
	if is_boat():
		np.y = WaterMap.LEVEL
		_grounded = not world.nav.boat_ok(np)
		if not _grounded:
			position = np
		else:
			# aground / against the bank: it takes the way off her
			speed *= 0.4
			_sway *= 0.4
			yaw_rate *= 0.5
		return
	np.y = world.terrain.landform.height(np)
	if world.nav.can_step(position, np, true, is_tracked()) or _in_blocked_cell(np):
		position = np
	else:
		# scrape along whatever we hit instead of stopping dead
		var sx := position + Vector3(velocity.x * dt, 0, 0)
		var sz := position + Vector3(0, 0, velocity.z * dt)
		if absf(velocity.x) > absf(velocity.z) and world.nav.can_step(position, sx, true, is_tracked()):
			position = sx
		elif world.nav.can_step(position, sz, true, is_tracked()):
			position = sz
		elif world.nav.can_step(position, sx, true, is_tracked()):
			position = sx
		speed *= 0.6


## Standing in a cell the vehicle grid calls blocked (shoved there by a
## blast, a building put up round it, a wreck left beside it), every step
## from it is into blocked cells too, and it could never move again: it
## sat there for the rest of the battle. It may drive while it's in one,
## as long as it stays on the map, off ground too steep for it and out of
## deep water; the hull sweep
## (_settle_hull) still keeps it out of the walls themselves.
func _in_blocked_cell(np: Vector3) -> bool:
	if world.nav.vkind_at(position, is_tracked()) != Nav.SOLID or not Defs.in_map(np, 4.0):
		return false
	# (ground too steep for it is still too steep: that's not shoved into)
	var t: TerrainMap = world.terrain
	if not t.vehicle_slopes.is_empty() and t.vehicle_slopes[t.idx_of(np)] > (Nav.TRACK_SLOPE if is_tracked() else Nav.WHEEL_SLOPE):
		return false
	var water: WaterMap = world.terrain.world.water
	return water == null or not water.too_deep(np)


func _drive(dt: float) -> void:
	if col_head != null:
		_column_tick()
	if _route_retry_t > 0.0 and path.is_empty() and not path_pending and not track_broken:
		_route_retry_t -= dt
		if _route_retry_t <= 0.0:
			_request_ground_path(path_destination, 0.5)
	if track_broken or path_i >= path.size() or brain_hold:
		_coast(dt)
		_stuck_t = 0.0
		_face(dt)
		return
	# attack-move: halt for steady shots - but close in on men dug into a trench,
	# whom a round from range just bursts over
	var halt := 65.0 if vdef.cannon else 50.0
	if _target_ok() and target is Soldier and world.terrain.in_trench(target.position) and hp > max_hp * 0.45:
		halt = 32.0
	if assault and _target_ok() and Defs.flat(target.position - position).length() < halt:
		_coast(dt)
		_stuck_t = 0.0
		_face(dt)
		return
	# watchdog: hung up on something -> back off, turn, and plan again
	_stuck_t += dt
	if _unstick_t > 0.0:
		_unstick_t -= dt
		speed = move_toward(speed, 2.6 * _unstick_way, 8.0 * dt)
		yaw_rate = move_toward(yaw_rate, _unstick_dir * float(motion_profile().hull_turn) * 0.5, float(motion_profile().hull_accel) * dt)
		if not is_tracked():
			var limit := absf(speed) * tan(_max_steer()) / _wheelbase()
			yaw_rate = clampf(yaw_rate, -limit, limit)
		rotation.y += yaw_rate * dt
		velocity = Defs.dir_of(rotation.y) * speed
		var bp := position + velocity * dt
		if world.nav.can_step(position, bp, true, is_tracked()):
			position = bp
		if _unstick_t <= 0.0:
			_request_ground_path(path[path.size() - 1], 0.0)
			path_i = 0
			_stuck_t = 0.0
			_stuck_p = position
		return
	var circling := _no_progress(path_i, path[mini(path_i, path.size() - 1)], dt)
	if _stuck_t > 3.0 or circling:
		# (a tank pivoting on the spot is going somewhere, if not anywhere yet)
		if circling or Defs.flat(position - _stuck_p).length() < 1.2 and absf(wrapf(rotation.y - _stuck_yaw, -PI, PI)) < 0.5:
			world.stat("veh_unstick")
			_note_stuck()
			_unstick_t = 1.6
			# Backing off, the driver swings the nose round towards where the
			# route goes on (the first leg of a three-point turn), not
			# whichever way: the other way only wedges it again further round.
			# If the last try got it nowhere (that way is blocked too), the
			# other way.
			var on := Defs.flat(path[mini(path_i, path.size() - 1)] - position)
			var off := wrapf(Defs.yaw_of(on) - rotation.y, -PI, PI) if on.length() > 0.5 else 0.0
			if Defs.flat(position - _unstick_from).length() < 0.5:
				_unstick_dir = -_unstick_dir
			elif absf(off) > 0.15:
				_unstick_dir = signf(off)
			else:
				_unstick_dir = 1.0 if world.rng.randf() < 0.5 else -1.0
			_unstick_from = position
			# (backing in, hung up, it pulls forward out of it: backing off
			# further only presses it harder into what it's backed against)
			_unstick_way = 1.0 if _rev else -1.0
		_stuck_t = 0.0
		_stuck_p = position
		_stuck_yaw = rotation.y
	path_i = _follow(path, path_i, dt, float(vdef.speed))
	# shove soldiers out of the way
	var front := position + Defs.dir_of(rotation.y) * 2.5
	for s in world.soldiers_near(front, 2.6):
		if s.life == Soldier.Life.HIDDEN or s.flinging:
			continue
		var push := Defs.flat(s.position - position)
		var side := Defs.dir_of(rotation.y).cross(Vector3.UP)
		var dir := side if push.dot(side) > 0.0 else -side
		var np: Vector3 = s.position + dir * 3.0 * dt
		if world.nav.walkable(np):
			s.position = np


## Standing still: a tracked hull turns on the spot to put its front plate
## (the thickest armour) towards the threat the crew's watching (see VehicleBrain).
func _face(dt: float) -> void:
	if face_yaw == INF or track_broken or not is_tracked() or absf(speed) > 0.5:
		return
	var e := wrapf(face_yaw - rotation.y, -PI, PI)
	if absf(e) < 0.12:
		return
	var next := VehicleMotion.slew(rotation.y, yaw_rate, face_yaw,
		float(motion_profile().hull_turn) * 0.6, float(motion_profile().hull_accel), dt)
	var step := wrapf(next.x - rotation.y, -PI, PI)
	yaw_rate = next.y
	rotation.y += step
	if base() != "tank":
		turret_yaw -= step  # tanks stabilize across every driving manoeuvre in sim()


## The watchdogs' last resort. A route keeps a vehicle's middle a pad's width
## off a building, and a long hull swung across a corner can still touch it:
## backing off and planning again finds the same way past, and it touches
## again. The third time in one spot, it's let squeeze past the one thing it
## keeps meeting for a few seconds, as a driver would scrape by, rather than
## sit there for the rest of the battle.
func _note_stuck() -> void:
	if _stuck_at != Vector3.INF and Defs.flat(position - _stuck_at).length() < 4.0:
		_stuck_n += 1
	else:
		_stuck_n = 1
		_stuck_at = position
	if _stuck_n >= 3 and _last_block != 0:
		_squeeze_eid = _last_block
		_squeeze_t = 6.0
		_stuck_n = 0
		world.stat("veh_squeeze")


## After a tick's move: the whole hull, not just its middle, has to fit where
## it went. The route keeps the middle of a vehicle a pad's width off every
## wall (Nav.PAD_VEH), but a lorry is three times as long as that: steering
## round a corner or nosing up to a building, the cab or the tailboard went
## through the wall, and wedged there. Only heavy tracked hulls were swept;
## now every ground vehicle is (`crush`: it flattens what it meets).
func _settle_hull(before: Vector3, before_yaw: float, crush: bool) -> void:
	var end_p := position
	var end_yaw := rotation.y
	var end_speed := speed
	var end_turn := yaw_rate
	if _resolve_hull(before, before_yaw, crush) and before != end_p and before_yaw != end_yaw:
		# Turning and moving at once, the hull caught something (the end
		# of a bridge's parapet, a wall's corner): a driver still has the
		# turn on the spot, or the straight move, whichever clears it.
		# Stopping dead for the pair of them, he never got either and
		# sat there nosed against it.
		var held_p := position
		var held_yaw := rotation.y
		position = before
		rotation.y = end_yaw
		if not _resolve_hull(before, before_yaw, crush):
			yaw_rate = end_turn
		else:
			position = end_p
			rotation.y = before_yaw
			if not _resolve_hull(before, before_yaw, crush):
				speed = end_speed
			else:
				position = held_p
				rotation.y = held_yaw


## Sweep the corners as well as the centre. A long tick, reversing or pivoting
## can all put a track into a wall before the vehicle's navigation cell changes.
const HULL_GRAZE := 0.12

func _resolve_hull(start: Vector3, start_yaw: float, crush := true) -> bool:
	var size := _hull_size()
	var half := Vector2(size.x, size.z) * 0.5
	var travel := position.distance_to(start)
	var nearby := world.structures_near((position + start) * 0.5, half.length() + travel * 0.5)
	if nearby.is_empty():
		return false
	var turn := wrapf(rotation.y - start_yaw, -PI, PI)
	var steps := maxi(1, ceili((travel + absf(turn) * half.length()) / 0.5))
	var previous := start
	var previous_yaw := start_yaw
	var crushed: Array[Structure] = []
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var next := start.lerp(position, t)
		var c := Vector2(next.x, next.z)
		var heading := start_yaw + turn * t
		crushed.clear()
		for st: Structure in nearby:
			if st.gone or not Defs.obb_overlap(c, half, heading, Vector2(st.position.x, st.position.z), st.foot, st.yaw):
				continue
			var friendly := st.team == team and st.is_player_building()
			if st.smashable and not st.indestructible and not friendly:
				# (on wheels it doesn't roll over it: it shoves it down, as
				# _smash has it, or the route takes it round)
				if crush and st.skind != StructureKind.RUBBLE:
					crushed.append(st)
				continue
			if _squeeze_t > 0.0 and st.eid == _squeeze_eid:
				continue
			for part in st.nav_parts():
				# (a hull grazing a wall isn't stopped by it: only one that
				# would go a hand's breadth into it)
				if part.v != Nav.SOLID or Defs.obb_depth(c, half, heading, part.c, part.h, part.yaw) <= HULL_GRAZE:
					continue
				if crush and not st.indestructible and not friendly and st.skind in [StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.MEDIC_TENT, StructureKind.DOCK]:
					crushed.append(st)
					break
				# A vehicle already into a solid (put down there, swung into it
				# turning, a building gone up round it) may work its way out,
				# or along it, so long as it gets no further in. (Moving its
				# middle away from the solid's was all it was allowed, and a
				# lorry with its tailboard in the corner of the FOB it had
				# come to, its road running past the FOB, could do neither:
				# it sat there.)
				var old := Vector2(previous.x, previous.z)
				var was := Defs.obb_depth(old, half, previous_yaw, part.c, part.h, part.yaw)
				if was > HULL_GRAZE and Defs.obb_depth(c, half, heading, part.c, part.h, part.yaw) <= was + 0.001:
					continue
				_last_block = st.eid
				position = previous
				rotation.y = previous_yaw
				speed = 0.0
				yaw_rate = 0.0
				velocity = Vector3.ZERO
				return true
		for st in crushed:
			if st.smashable:
				st.smash(self)
			else:
				st.take_damage(st.hp, self)
			world.stat("smash")
		previous = next
		previous_yaw = heading
	return false


const WALLS := ["tall_wall", "house_wall", "concrete_wall"]

func _smash() -> void:
	if speed < 0.5 and weight() < 2:
		return
	var hs := _hull_size()
	var half := Vector2(hs.x * 0.5, hs.z * 0.5 + 0.3)
	var c := Vector2(position.x, position.z)
	for st in world.structures_near(position, 5.0):
		if st.gone or not st.smashable:
			continue
		if st.team == team and st.is_player_building():
			continue
		if Defs.obb_overlap(c, half, rotation.y, Vector2(st.position.x, st.position.z), st.foot, st.yaw):
			if is_light() and st.skind in WALLS:
				continue
			st.smash(self)
			world.stat("smash")
			if is_light() and int(vdef.armor) == 0:
				take_damage(15.0, null)  # a pickup doesn't ram walls for free


func _scan() -> void:
	if vdef.has("radar"):
		# a missile launcher under its own radar: aircraft are all it looks for
		target = AirDefence.of(world).radar_scan(self)
		_report_self()
		return
	var best: Entity = null
	var bs := -1e9
	var eye := turret_pos()
	var ex := get_exclude()
	var sight := float(vdef.get("sight", 50.0))
	var night := 1.0 if is_air() else Vision.night_share(world, team, true)
	var night_r := sight * night
	var shoots_air: bool = vdef.get("aa", false) or sam_left > 0
	var heavy_mg: bool = Defs.WEAPONS.get(String(vdef.get("mg", "")), {}).get("ap", false)
	var vs_vehicle := 110.0 if vdef.cannon else (70.0 if base() == "attack_heli" else 40.0)
	# The crew score everything in sight range first, then look at them best
	# first: the first one they can actually see is the one they'd have picked
	# had they looked at every one in turn (the highest score, the earliest
	# found on a tie), and the ones they'd never have chosen cost no sight
	# line. A crew looks at a handful a time (SCAN_RAYS), as a soldier does;
	# one that something was in the way of a moment ago they pass over until
	# it's worth another look (SCAN_BLOCKED_HOLD), so the next look round
	# gets to the ones further down. In a crowded fight most are hidden:
	# they cost a ray each, at every look, every half second.
	var found := world.units_near(position, maxf(72.0, sight + 20.0), team)
	var cands: Array[Entity] = _scan_cands
	var scores := PackedFloat64Array()
	cands.clear()
	for e: Entity in found:
		if e.team < 0:
			continue
		if e is Soldier and e.life != Soldier.Life.ALIVE:
			continue
		var d: float = Defs.flat(e.position - position).length()
		if night < 1.0 and e is Soldier and d > night_r and not world.rules.seen_in_dark(e):
			continue  # at night the thermal sight finds a man only so far, unless he's lit or firing
		var sc := 0.0
		if e is Vehicle and e.is_air():
			if shoots_air:
				sc = 160.0 - d
			elif heavy_mg:
				sc = 20.0 - d  # a heavy MG or a cannon will have a go at a helicopter
			else:
				continue
		elif e is Vehicle:
			sc = vs_vehicle - d
			if prio == Prio.ARMOUR:
				sc += 80.0
			elif prio == Prio.INFANTRY:
				sc -= 60.0
		else:
			sc = 50.0 - d
			if e.rockets > 0:
				sc += 25.0
			if prio == Prio.INFANTRY:
				sc += 70.0
			elif prio == Prio.ARMOUR:
				sc -= 30.0
		if e == target:
			sc += 8.0
		cands.append(e)
		scores.append(sc)
	var left := cands.size()
	var rays := 0
	var now := world.time
	if _scan_blocked.size() > 96:
		for k: int in _scan_blocked.keys():
			if float(_scan_blocked[k]) <= now:
				_scan_blocked.erase(k)
	while left > 0 and rays < SCAN_RAYS:
		var top := -1
		var top_sc := -INF
		for i in cands.size():
			if scores[i] > top_sc:
				top_sc = scores[i]
				top = i
		if top < 0 or top_sc <= bs:
			break
		scores[top] = -INF
		left -= 1
		var e: Entity = cands[top]
		if e != target and float(_scan_blocked.get(e.eid, -1.0)) > now:
			continue  # (looked at a moment ago, and something was in the way)
		rays += 1
		if world.combat.can_see_from(eye, e, ex):
			bs = top_sc
			best = e
			_scan_blocked.erase(e.eid)
			break
		_scan_blocked[e.eid] = now + SCAN_BLOCKED_HOLD
	cands.clear()
	if vdef.get("aa", false) or sam_left > 0:
		# a transport on its drop run (Paradrop): slow, low and full of men
		var plane := Paradrop.plane_for(self, eye, ex, float(vdef.get("sam_range", 160.0)) if sam_left > 0 else 105.0)
		if plane != null and 160.0 - Defs.flat(plane.position - position).length() > bs:
			best = plane
	if best == null and vdef.cannon:
		for st in world.structures_near(position, 55.0):
			# (an HQ can't be shot down, only overrun: a gun that shelled it
			# would shell it for ever. A wrecked FOB it carries on at, to raze it.)
			if st.team < 0 or st.team == team or st.indestructible or not st.is_player_building() or st.skind in [StructureKind.MINES, StructureKind.WIRE, StructureKind.TANK_TRAP, StructureKind.TRENCH, StructureKind.CAMO_NET, StructureKind.HESCO, StructureKind.BARRICADE]:
				continue
			if not st.visible_to_team(team):
				continue
			if world.combat.sees_structure(eye, st):
				best = st
				break
	if forced_target and not forced_target.gone:
		var fd := Defs.flat(forced_target.position - position).length()
		if fd < 75.0:
			best = forced_target
	if (best == null or not (best is Vehicle and best.is_air())) and (sam_left > 0 or vdef.get("aa", false)) and not is_air():
		# nothing flying near: an anti-aircraft crew looks up for a jet or a gunship overhead
		var sortie := AirDefence.of(world).sortie_for(self)
		if sortie != null:
			best = sortie
	target = best
	_report_self()


## Enemy infantry close by know it's there (their squads are told).
func _report_self() -> void:
	for s in world.soldiers_near(position, 30.0):
		if s.team != team and s.team >= 0 and s.squad and s.life == Soldier.Life.ALIVE:
			s.squad.report(self)


func _target_ok() -> bool:
	if not is_instance_valid(target) or target.gone:
		return false
	if target is Soldier:
		return target.life == Soldier.Life.ALIVE
	if target is Drone:
		return not target.dead
	return true


func _slew_turret(wanted: float, dt: float, returning_v := false) -> void:
	var p := motion_profile()
	var next := VehicleMotion.slew(turret_yaw, _traverse, wanted,
		maxf(0.0, float(p.traverse) * (0.5 if returning_v else 1.0) - _stabilization_rate), float(p.traverse_accel), dt, base() != "attack_heli")
	# A chin gun must traverse through the nose, never through the rear stop.
	if base() == "attack_heli":
		var limit := deg_to_rad(110.0)
		if absf(next.x) > limit:
			next.x = clampf(next.x, -limit, limit)
			next.y = 0.0
	turret_yaw = next.x
	_traverse = next.y


func _turret_tick(dt: float) -> void:
	var has_target := _target_ok()
	var want := Defs.yaw_of(Defs.flat(target.position - position)) - rotation.y if has_target else 0.0
	if not has_target and order_face != INF and base() != "attack_heli":
		want = wrapf(order_face - rotation.y, -PI, PI)  # watching the way it was told to face
	if base() == "attack_heli":
		want = clampf(wrapf(want, -PI, PI), -deg_to_rad(110.0), deg_to_rad(110.0))
	_slew_turret(want, dt, not has_target)
	var target_id := target.eid if has_target else 0
	if target_id != _aim_target:
		_aim_time = 0.0
		_aim_target = target_id
	if has_target and _aim_err() < 0.025 and absf(_traverse) < 0.12:
		_aim_time += dt
	else:
		_aim_time = 0.0


func _aim_err() -> float:
	if not _target_ok():
		return PI
	var want := Defs.yaw_of(Defs.flat(target.position - position))
	return absf(wrapf(want - (rotation.y + turret_yaw), -PI, PI))


func cannon_interval() -> float:
	return float(vdef.get("gun", {}).get("cd", 5.5))


func _fire_tick() -> void:
	if not _target_ok():
		return
	if not may_engage(target):
		if world.time > float(bt_cd.get("held", 0.0)):
			bt_cd["held"] = world.time + 2.0
			world.stat("veh_held_fire")
		return
	var err := _aim_err()
	var dist := Defs.flat(target.position - position).length()
	if _try_missiles(err, dist):
		return
	if vdef.cannon and cannon_t <= 0.0 and err < 0.05 and (base() != "tank" or _aim_time >= 0.3):
		var worth := target is Vehicle or target is Structure
		if target is Soldier:
			var n := 0
			for o in world.soldiers_near(target.position, 5.0):
				if o.team == target.team and o.life == Soldier.Life.ALIVE:
					n += 1
			worth = n >= 2 or target.rockets > 0 or target.mounted != null or world.rng.randf() < 0.25
			if prio != Prio.AUTO:
				# infantry first: high explosive on any of them; armour first: the
				# main gun is saved for vehicles (the machine gun takes the men)
				worth = prio == Prio.INFANTRY or (worth and (target.rockets > 0 or target.mounted != null))
		if worth:
			_fire_cannon()
			cannon_t = cannon_interval()
			return
	var mg: String = vdef.mg
	var gs := base() == "attack_heli"
	var mg_range := 70.0 if not (gs or base() == "spaa" or AirDefence.flies(target)) else 105.0
	if mg != "" and mg_t <= 0.0 and err < 0.15 and dist < mg_range and not (target is Structure and not gs) and not (target is Vehicle and vdef.armor >= 2 and target.vdef.armor >= 2 and mg != "chaingun"):
		var w: Dictionary = Defs.WEAPONS[mg]
		if mg_burst <= 0:
			mg_burst = world.rng.randi_range(w.burst.x, w.burst.y)
		mg_burst -= 1
		var muzzle := weapon_muzzle("mg")
		var aim: Vector3 = target.exposed_points()[0] if target is Soldier else target.center_point()
		world.combat.fire_bullet(self, muzzle, aim, target, w, 1.0)
		last_fire_t = world.time
		mg_t = float(w.interval) if mg_burst > 0 else world.rng.randf_range(0.6, 1.3)


## Guided missiles: an ATGM at armour or a bunker, a SAM at anything flying.
func _try_missiles(err: float, dist: float) -> bool:
	if AirDefence.flies(target):
		if sam_left > 0 and world.time > sam_t and AirDefence.may_launch(self, dist, err):
			_launch("sam", target)
			sam_left -= 1
			sam_t = world.time + float((vdef.sam as Array)[1])
			return true
		return false
	if atgm_left > 0 and world.time > atgm_t and err < 0.4 and dist > 22.0 and dist < float(vdef.get("atgm_range", 125.0)):
		var worth: bool = target is Vehicle or (target is Structure and target.skind in [StructureKind.BUNKER, StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.AT_POST, StructureKind.WATCHTOWER])
		if worth:
			_launch("atgm", target)
			atgm_left -= 1
			atgm_t = world.time + float((vdef.atgm as Array)[1])
			return true
	return false


## A missile truck's raised canister pack: [where its mouth is, which way it
## points] in the world ([] for a vehicle without one). The model's muzzle
## socket is the mouth with the pack lying on its rest; raised, it has swung
## up about the hinge at the pack's back end (VmSam.HINGE), and the turntable
## has swung the lot round onto the target.
func pack_mouth() -> Array:
	if not vdef.has("sam_setup"):
		return []
	var item: Dictionary = VehicleSockets.layout(vkind).get("gun", {})
	if not item.has("pivot"):
		return []
	var pv: Array = item.pivot
	var pt: Array = item.point
	var pivot := Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
	var hinge := pivot + VmSam.HINGE
	var up := Basis(Vector3.RIGHT, float(vdef.get("elev", 0.6)))
	var local := hinge + up * (Vector3(float(pt[0]), float(pt[1]), float(pt[2])) - hinge)
	var rounded := Basis(Vector3.UP, turret_yaw)
	var pose := Basis(Vector3.UP, rotation.y)
	return [position + pose * (pivot + rounded * (local - pivot)), (pose * rounded * up * Vector3.FORWARD).normalized()]


func _launch(kind: String, t: Entity) -> void:
	var fwd := Defs.dir_of(rotation.y + turret_yaw)
	var from := turret_pos() + fwd * 1.0 + Vector3(0, 0.45, 0)
	var aim := t.center_point()
	var mk := String(vdef.get("sam_seeker", "")) if kind == "sam" else ""
	var md: Dictionary = AirDefence.missile(mk) if kind == "sam" else {}
	var v := ((aim - from).normalized() + Vector3(0, 0.3 if kind == "atgm" else 0.5, 0)).normalized() * (26.0 if kind == "atgm" else float(md.eject))
	var mouth := pack_mouth() if kind == "sam" else []
	if not mouth.is_empty():
		# out of its canister the way the pack points, then it turns for the target
		from = mouth[0]
		v = (mouth[1] as Vector3) * float(md.eject)
	world.spawn("projectile", {"ptype": kind, "team": team, "pos": from, "vel": v, "thrower": eid, "tgt": t.eid, "target": aim, "mk": mk})
	if kind == "sam" and float(md.ignite) > 0.0:
		# thrown out cold: no flame at the launcher (the missile shows its own puff of gas)
		world.fx_event([Fx.SOUND, "thud", from])
	else:
		world.fx_event([Fx.LAUNCH, from, v.normalized()])
		if not mouth.is_empty():
			# a canister's motor blows out of its back end, onto the blast plate
			world.fx_event([Fx.LAUNCH, from - v.normalized() * (float(md.len) + 0.5), -v.normalized()])
	world.stat("veh_" + kind)
	last_fire_t = world.time


# --- self-propelled artillery ---------------------------------------------------------

## Halted, it lays its gun (or raises its launcher) on spotted enemies in
## range - or on the player's fire missions - and fires a salvo, then reloads.
func _arty_tick(dt: float) -> void:
	var a: Dictionary = vdef.art
	if _salvo > 0:
		var want := Defs.yaw_of(Defs.flat(_salvo_at - position)) - rotation.y
		_slew_turret(want, dt)
		_lay_yaw = want
		_salvo_t -= dt
		if _salvo_t <= 0.0 and absf(wrapf(want - turret_yaw, -PI, PI)) < 0.06:
			_fire_shell(a)
			_salvo -= 1
			_salvo_t = float(a.get("gap", 0.8))
			if _salvo <= 0:
				_lay_yaw = INF
		return
	if path_pending or (path_i < path.size() and not piloted and not is_boat()) or world.time < arty_t:
		return
	var tp := Vector3.INF
	if not fire_queue.is_empty():
		tp = fire_queue.pop_front()
	elif not piloted:
		tp = world.rules.mortar_target(team, position, float(a.get("min", 40.0)), float(a.get("max", 230.0)))
	if tp == Vector3.INF:
		# (a crew look again in a couple of seconds; a player's trigger isn't kept waiting)
		if not piloted:
			arty_t = world.time + 2.0
		return
	_salvo_at = tp
	_salvo = int(a.get("salvo", 3))
	_salvo_t = float(a.get("lay", 2.0))
	arty_t = world.time + float(a.get("cd", 18.0))
	world.stat("arty_mission")


func _fire_shell(a: Dictionary) -> void:
	var fwd := Defs.dir_of(rotation.y + turret_yaw)
	var from := position + Vector3(0, float(vdef.get("gun_h", 2.2)) + 1.2, 0) + fwd * float(a.get("muzzle", 4.0))
	var mounts: Array = a.get("mounts", [])
	if not mounts.is_empty():
		# a warship's salvo leaves her turrets in turn, each where it stands on her deck
		var z := float(mounts[_salvo % mounts.size()])
		from = position + Defs.dir_of(rotation.y) * -z + Vector3(0, float(vdef.get("gun_h", 2.2)) + 0.6, 0) + fwd * float(a.get("muzzle", 4.0))
	var d := Defs.flat(_salvo_at - from).length()
	var scatter := float(a.get("scatter", 3.0)) + d * 0.025
	var ang := world.rng.randf() * TAU
	var r := sqrt(world.rng.randf()) * scatter
	var tp := Vector3(_salvo_at.x + cos(ang) * r, 0.05, _salvo_at.z + sin(ang) * r)
	var shell := String(a.get("shell", "arty"))
	world.spawn("projectile", {"ptype": shell, "team": team, "pos": from, "origin": from, "target": tp, "T": 2.6 + d / 45.0, "thrower": eid})
	if shell == "grad":
		world.fx_event([Fx.LAUNCH, from, (fwd + Vector3(0, 1.2, 0)).normalized()])
	elif is_boat():
		world.fx_event([Fx.NAVAL_GUN, from, fwd, 2.0 if shell == ProjectileKind.NAVAL else 1.0])
		recoil(-fwd)
	else:
		world.fx_event([Fx.MORTAR, from])
		recoil(-fwd)
	last_fire_t = world.time
	world.stat("arty_round")


# --- support vehicles -----------------------------------------------------------------

## Repair, ammunition and medical vehicles look after everything near them.
func _service_tick(dt: float) -> void:
	_svc_t -= dt
	if _svc_t > 0.0 or speed > 1.0:
		return
	_svc_t = 1.0
	match String(vdef.service):
		"repair":
			for v in world.vehicles_near(position, 13.0):
				if v != self and v.team == team and v.needs_repair():
					v.repair(1.4)
					world.stat("veh_repaired")
		"ammo":
			for s in world.soldiers_near(position, 13.0):
				if s.team == team and s.life == Soldier.Life.ALIVE:
					s.resupply(1.0)
			for v in world.vehicles_near(position, 13.0):
				if v != self and v.team == team:
					v.rearm()
		"medical":
			for s in world.soldiers_near(position, 11.0):
				if s.team != team:
					continue
				if s.life == Soldier.Life.DOWNED and s.dragged_by == null and s.carried_by.is_empty() and world.rng.randf() < 0.22:
					s.revive()
					world.stat("veh_medevac_revive")
				elif s.life == Soldier.Life.ALIVE and s.hp < s.max_hp:
					s.hp = minf(s.max_hp, s.hp + 5.0)


# --- troop-carrying helicopters -------------------------------------------------------

## Every rotorcraft phase flies the same way (see HelicopterFlight): given
## only where to be, the pilot works out the height to cross the ground at
## and the speed, climbing out after lift-off and down a glide path to goal.
func _fly_to(goal: Vector3, dt: float, face := INF) -> bool:
	flight.step(self, goal, dt, face)
	position.y = maxf(position.y, _flight_ground(position))
	flight_pitch = flight.pitch
	flight_roll = flight.roll
	return flight.settled(self, goal)


## How far a load on the sling hangs below the helicopter (0 without one).
func sling_hang() -> float:
	return 0.0 if sling_cargo == null else SLING_ROPE + _cargo_h()


## A low hover over the spot, where she stops before setting down (with a
## load, a few metres clear of the ground before lowering it).
func _hover_over(p: Vector3) -> Vector3:
	return Vector3(p.x, _flight_ground(p) + (sling_hang() + 3.0 if sling_cargo != null else HelicopterFlight.HOVER_AGL), p.z)


const ROTOR_IDLE := 0.35


## The rotor winds up to flight speed before she lifts, and stays there on
## the ground while she's busy (troops piling out, a quick turnaround); left
## sitting with nothing to do, the crew throttle back to ground idle.
func _spool(dt: float, wanted: bool) -> bool:
	if position.y - world.ground_y(position) > 0.3:
		rotor_rpm = 1.0
		_rotor_idle = 0.0
		_rotor_want = true
		return true
	_rotor_idle = 0.0 if wanted else _rotor_idle + dt
	_rotor_want = wanted or _rotor_idle < 20.0
	var target_v := 1.0 if _rotor_want else ROTOR_IDLE
	rotor_rpm = move_toward(rotor_rpm, target_v, dt * (0.3 if target_v > rotor_rpm else 0.08))
	return rotor_rpm >= 0.999


## Lift into the hover check, a couple of metres up (and the load clear of
## the ground): rotor at flight speed first, then up, steady, ready to go.
## True once she's there (at once if she's already flying).
func _lift_off(dt: float) -> bool:
	var agl := position.y - world.ground_y(position)
	var hover := HelicopterFlight.HOVER_AGL + sling_hang()
	if not _spool(dt, true):
		_fly_to(Vector3(position.x, _flight_ground(position), position.z), dt)
		return false
	if agl > hover + 1.0:
		return true
	_fly_to(Vector3(position.x, _flight_ground(position) + hover, position.z), dt)
	return agl >= hover - 0.35 and absf(velocity.y) < 0.6


func _flight_ground(p: Vector3) -> float:
	return maxf(0.0, world.ground_y(p)) + 0.15


const LIFT_ALT := 16.0


## Somewhere to put down near p: open ground, nothing built on it.
func _landing_spot(p: Vector3) -> Vector3:
	for ring: float in [0.0, 6.0, 11.0, 16.0]:
		var n := 1 if ring == 0.0 else 8
		for i in n:
			var q: Vector3 = Vector3(p.x, 0.0, p.z) + Vector3(cos(i * TAU / n), 0, sin(i * TAU / n)) * ring
			if not Defs.in_map(q, 8.0) or world.nav.vkind_at(q, is_tracked()) != Nav.FREE or not world.terrain.landform.fits(q, Vector2(5, 5), 0.0):
				continue
			var clear := true
			for st in world.structures_near(q, 6.0):
				if not st.gone and st.skind != StructureKind.FLOOR and Defs.flat(st.position - q).length() < st.radius + 4.0:
					clear = false
					break
			if clear:
				return q
	return Vector3(p.x, 0.0, p.z)


const SLING_ROPE := 7.0  # from the hook under the helicopter to the top of the load


## Height of the ground under the load (where it would sit if let go).
func _cargo_h() -> float:
	return 0.0 if sling_cargo == null else sling_cargo._hull_size().y


func _hook(v: Vehicle) -> void:
	sling_target = null
	sling_cargo = v
	sling_eid = v.eid
	v.slung_by = self
	v.path = PackedVector3Array()
	v.path_i = 0
	v.speed = 0.0
	v.velocity = Vector3.ZERO
	v.assault = false
	_swing = Vector3.ZERO
	_swing_v = Vector3.ZERO
	_hook_v = Defs.flat(velocity)
	lift_phase = 1
	world.stat("sling_hooked")
	if not is_auto():
		world.send_msg(team, "info", "%s has %s on the sling." % [display_name(), v.display_name()], position)


## Set the load down where it hangs (on the ground under it).
func _release_sling() -> void:
	var v := sling_cargo
	sling_cargo = null
	sling_eid = 0
	if v == null or v.gone:
		return
	v.slung_by = null
	v.position = world.nav.nearest_walkable(Vector3(v.position.x, 0, v.position.z), true, v.is_tracked())
	v.position.y = world.terrain.landform.height(v.position)
	v.velocity = Vector3.ZERO
	world.stat("sling_delivered")
	if not is_auto():
		world.send_msg(team, "info", "%s set down at %s." % [v.display_name(), Defs.grid_ref(v.position)], v.position)


## (cargo) The helicopter's gone (shot down, say): it falls.
func _drop_from_sling() -> void:
	var h := position.y - world.ground_y(position)
	slung_by = null
	position = world.nav.nearest_walkable(Vector3(position.x, 0, position.z), true, is_tracked())
	position.y = world.terrain.landform.height(position)
	velocity = Vector3.ZERO
	if h > 3.0:
		take_damage(max_hp * clampf(h / 30.0, 0.15, 0.9), null)
		world.fx_event([Fx.DEBRIS, position + Vector3(0, 0.5, 0), Color(0.3, 0.28, 0.24), 10])
		world.fx_event([Fx.SOUND, "thud", position])
	world.stat("sling_dropped")


## (heli) The load hangs under the hook as a pendulum: it lags when she
## accelerates, swings forward when she flares to stop, and trails back in
## the airflow in cruise, then the swing slowly dies away.
func _sling_tick(dt: float) -> void:
	var v := sling_cargo
	if v == null:
		return
	if v.gone:
		sling_cargo = null
		sling_eid = 0
		return
	var length := SLING_ROPE + v._hull_size().y * 0.5
	var hook_v := Defs.flat(velocity)
	if dt > 0.0:
		var hook_a := (hook_v - _hook_v) / dt
		var w2 := 9.81 / length
		var air := -hook_v * (hook_v.length() * 0.008)
		_swing_v += (-_swing * w2 - hook_a + air - _swing_v * (0.6 * sqrt(w2))) * dt
		_swing += _swing_v * dt
		var most := length * 0.45
		if _swing.length() > most:
			_swing = _swing.limit_length(most)
			_swing_v -= _swing.normalized() * maxf(0.0, _swing_v.dot(_swing.normalized()))
	_hook_v = hook_v
	var off := _swing.length()
	var rise := length - sqrt(maxf(0.0, length * length - off * off))
	v.position = position + Vector3(_swing.x, -SLING_ROPE - v._hull_size().y + rise, _swing.z)
	v.rotation.y = lerp_angle(v.rotation.y, rotation.y, 1.0 - exp(-dt * 0.8))
	v.velocity = velocity + _swing_v


# --- fast-roping ---------------------------------------------------------------------

const ROPE_AGL := 12.0  # the hover the ropes go out from, skids above the ground
const ROPE_SLIDE := 5.5  # how fast a man comes down the rope (m/s)
const ROPE_GAP := 1.2  # between one man on a rope and the next, so two at most share it
const ROPE_RIG := 1.0  # kicking the ropes out before the first man goes, and hauling them in after

var rope_dest := Vector3.INF  # (heli) where she's been sent to put her men down the ropes
var rope_assault := Vector3.INF  # (heli) what they attack from the foot of the ropes (INF: they hold there)
var ropes := 0  # (replicated) how many ropes are out
var _rope_at := Vector3.INF  # the ground under the hover (kept once the order's been spent)
var _roping: Array = []  # the men on the ropes: [soldier, rope]
var _rope_sqs: Array = []  # the squads with men on the ground, so far
var _rope_t := 0.0
var _rope_home := false  # ropes in after a full stick: fly home, as after a landing


## Has she anyone aboard to put down the ropes? (Any troop helicopter can:
## the ropes are part of her kit.)
func can_rope() -> bool:
	if base() != "lift_heli" or is_auto() or gone or hp <= 0.0 or crashing != 0 or sling_cargo != null:
		return false
	for s in passengers:
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			return true
	return false


## Fast-rope the men aboard at p: fly there, hold a hover at rope height, and
## they slide down two ropes, one from each door, the next man following
## before the last is off. No clear ground is needed, only somewhere to stand
## at the bottom, so it works in streets, yards and woods where she can't put
## down - but she hangs there, a still target, until the last man is off.
## With `assault_to` they attack that from the foot of the ropes.
func order_rope(p: Vector3, assault_to := Vector3.INF) -> void:
	if not can_rope() or lift_phase in [9, 10]:
		return
	rope_dest = world.nav.nearest_walkable(Vector3(p.x, 0.0, p.z))
	rope_assault = assault_to
	_rope_at = rope_dest
	sling_target = null
	lift_dest = Vector3.INF
	lift_phase = 8 if (position.y - world.ground_y(position)) > 3.0 else 1
	world.stat("fast_rope_order")


func _rope_hover() -> Vector3:
	return Vector3(_rope_at.x, _flight_ground(_rope_at) + ROPE_AGL, _rope_at.z)


## Where a rope is made fast: the bar over the cabin door on that side.
func _rope_top_local(i: int) -> Vector3:
	var hs := _hull_size()
	return Vector3((hs.x * 0.5 + 0.25) * (1.0 if (i & 1) == 0 else -1.0), minf(hs.y * 0.62, 2.3), -hs.z * 0.04)


func _rope_top(i: int) -> Vector3:
	return position + Basis(Vector3.UP, rotation.y) * _rope_top_local(i)


## In the hover: the ropes are kicked out of both doors.
func _ropes_out() -> void:
	lift_phase = 9
	ropes = 2
	_rope_t = ROPE_RIG
	_rope_home = false
	_rope_sqs.clear()
	world.push_props(self, {"ropes": ropes})
	world.stat("fast_rope_start")
	if not is_auto():
		world.send_msg(team, "info", "%s fast-roping at %s." % [display_name(), Defs.grid_ref(position)], position)


## Told to go elsewhere (or to stop) before the last man is out: nobody else
## leaves the cabin, but the pilot holds the hover until the men already on
## the ropes are down. The rest stay aboard.
func _rope_wave_off() -> void:
	rope_dest = Vector3.INF
	if lift_phase == 8:
		lift_phase = 7
		_flight_hold = position
	elif lift_phase == 9:
		lift_phase = 10
		_rope_t = ROPE_RIG
		_rope_home = false
		world.stat("fast_rope_waved_off")


## (hover) One man onto each rope every ROPE_GAP seconds until the cabin is
## empty; then, the last of them down, the ropes come in and she's free.
func _rope_work(dt: float) -> void:
	if lift_phase == 9:
		_rope_t -= dt
		if _rope_t <= 0.0:
			_rope_t = ROPE_GAP
			for i in ropes:
				var next: Soldier = null
				for s in passengers:
					if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
						next = s
						break
				if next == null:
					break
				passengers.erase(next)
				var top := _rope_top(i)
				next.rope_out(self, Vector3(top.x, top.y - 1.9, top.z), rotation.y + (PI * 0.5 if (i & 1) == 0 else -PI * 0.5))
				_roping.append([next, i])
				world.stat("fast_rope_man")
			_pax_changed()
		if not can_rope():
			for s in passengers.duplicate():
				if not is_instance_valid(s) or s.gone or s.life != Soldier.Life.HIDDEN:
					passengers.erase(s)
			lift_phase = 10
			_rope_t = ROPE_RIG
			_rope_home = true
			rope_dest = Vector3.INF
		return
	# ropes clear: haul them in and go
	if not _roping.is_empty():
		return
	if ropes > 0:
		ropes = 0
		world.push_props(self, {"ropes": 0})
		_rope_formed_up()
	_rope_t -= dt
	if _rope_t > 0.0:
		return
	if lift_dest != Vector3.INF:
		lift_phase = 2
	elif _rope_home:
		lift_phase = 1
		var home := heli_home if heli_home and not heli_home.gone and heli_home.team == team else null
		if home and Defs.flat(home.position - position).length() > 20.0:
			lift_dest = _landing_spot(home.position)
			lift_phase = 2
	else:
		_flight_hold = position
		lift_phase = 7


## The men on the ropes come down under the doors, braking for the ground. A
## man hit on the rope lets go.
func _rope_tick(dt: float) -> void:
	if _roping.is_empty():
		return
	for k in range(_roping.size() - 1, -1, -1):
		var s: Soldier = _roping[k][0]
		if not is_instance_valid(s) or s.gone or s.roped != self:
			_roping.remove_at(k)
			continue
		if s.life != Soldier.Life.ALIVE:
			_roping.remove_at(k)
			s.rope_fall(velocity)
			world.stat("fast_rope_fell")
			continue
		var top := _rope_top(int(_roping[k][1]))
		var foot := Vector3(top.x, 0.0, top.z)
		foot.y = world.ground_y(foot)
		var y := s.position.y - minf(ROPE_SLIDE, 1.6 + (s.position.y - foot.y) * 1.5) * dt
		if y > foot.y + 0.05:
			s.position = Vector3(foot.x, y, foot.z)
			continue
		_roping.remove_at(k)
		s.rope_land(foot)
		world.stat("fast_roped")
		# the first of a squad down cover the rest from where they landed
		if s.squad and not s.squad in _rope_sqs:
			_rope_sqs.append(s.squad)
			var lead: Soldier = s.squad.get_leader()
			if lead and lead.life == Soldier.Life.ALIVE:
				lead.say("Off the rope! Move, move!" if team == 0 else "Down! Spread out!", true)
			s.squad.order_defend(_rope_at + Defs.dir_of(rotation.y) * 5.0, Defs.dir_of(rotation.y))


## Everyone's down: the squads get on with what they came for.
func _rope_formed_up() -> void:
	var fwd := Defs.dir_of(rotation.y)
	for sq in _rope_sqs:
		if not is_instance_valid(sq) or not sq.has_alive_members():
			continue
		if rope_assault != Vector3.INF:
			sq.order_assault(rope_assault, Defs.flat(rope_assault - _rope_at).normalized())
		else:
			sq.order_defend(_rope_at + fwd * 5.0, fwd)
	_rope_sqs.clear()
	rope_assault = Vector3.INF
	world.stat("fast_rope_done")


## Shot down with men on the ropes: they fall from wherever they'd got to.
func _rope_cut() -> void:
	for row in _roping:
		var s: Soldier = row[0]
		if is_instance_valid(s) and not s.gone and s.roped == self:
			s.rope_fall(velocity)
			world.stat("fast_rope_fell")
	_roping.clear()
	_rope_sqs.clear()
	rope_dest = Vector3.INF
	if ropes > 0:
		ropes = 0
		world.push_props(self, {"ropes": 0})


## Lifts off when sent somewhere, flies there, puts down on clear ground and
## the troops pile out; then it flies home to the pad. Door gunners fire at
## whatever they can see on the way.
func _lift_tick(dt: float) -> void:
	_sling_tick(dt)
	_rope_tick(dt)
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.5
		_scan()
	if _target_ok() and (position.y - world.ground_y(position)) > 3.0:
		_turret_tick(dt)  # traverse before the door gunner can fire
		_fire_tick()
	match lift_phase:
		0:
			_fly_to(Vector3(position.x, _flight_ground(position), position.z), dt)
			var tasked := lift_dest != Vector3.INF and Defs.flat(lift_dest - position).length() > 0.7
			_spool(dt, tasked)
			if tasked:
				lift_phase = 1
		1:
			if sling_target == null and lift_dest == Vector3.INF and rope_dest == Vector3.INF:
				# nowhere to go yet: climb out and wait up there
				_spool(dt, true)
				_fly_to(Vector3(position.x, world.ground_y(position) + LIFT_ALT, position.z), dt)
			elif _lift_off(dt):
				lift_phase = 5 if sling_target != null else (8 if rope_dest != Vector3.INF else 2)
		2:
			# out over the ground at cruise height, then down the approach
			# into a low hover over the spot (or the drop height for a load)
			if _fly_to(_hover_over(lift_dest), dt):
				_sling_t = 0.0
				lift_phase = 3
		3:
			if sling_cargo != null:
				# lower the load onto the ground, hold it there until it has
				# stopped swinging, then let go
				if _fly_to(Vector3(lift_dest.x, _flight_ground(lift_dest) + sling_hang(), lift_dest.z), dt):
					_sling_t += dt
					if (_sling_t > 1.2 and _swing.length() < 0.4) or _sling_t > 6.0:
						_release_sling()
						lift_dest = Vector3.INF
						lift_phase = 1
				return
			var touchdown := Vector3(lift_dest.x, _flight_ground(lift_dest), lift_dest.z)
			if _fly_to(touchdown, dt):
				lift_dest = Vector3.INF
				if not passengers.is_empty():
					dismount()
					lift_t = 3.0
					lift_phase = 4
				else:
					lift_phase = 0
		5:
			var tv := sling_target
			if tv == null or tv.gone or not can_sling(tv):
				sling_target = null
				lift_phase = 1
				return
			# straight in and down the approach to a hover over the load
			if _fly_to(tv.position + Vector3(0, tv._hull_size().y + SLING_ROPE + 3.0, 0), dt):
				_sling_t = 0.0
				lift_phase = 6
		6:
			var tv := sling_target
			if tv == null or tv.gone or not can_sling(tv):
				sling_target = null
				lift_phase = 1
				return
			var hover := tv.position + Vector3(0, tv._hull_size().y + SLING_ROPE, 0)
			if _fly_to(hover, dt):
				_sling_t += dt
				if _sling_t > 1.5:
					_hook(tv)
			else:
				_sling_t = 0.0
		4:
			_fly_to(Vector3(position.x, _flight_ground(position), position.z), dt)
			_spool(dt, true)
			lift_t -= dt
			if lift_t <= 0.0:
				lift_phase = 0
				var home := heli_home if heli_home and not heli_home.gone and heli_home.team == team else null
				if home and Defs.flat(home.position - position).length() > 20.0:
					lift_dest = _landing_spot(home.position)
		7:
			_fly_to(_flight_hold, dt)
		8:
			# in to the hover the ropes go out from
			if rope_dest == Vector3.INF or not can_rope():
				rope_dest = Vector3.INF
				lift_phase = 1
			elif _fly_to(_rope_hover(), dt):
				_ropes_out()
		9, 10:
			_fly_to(_rope_hover(), dt)
			_rope_work(dt)


# --- drones -----------------------------------------------------------------------------

## A drone circles the spot it's sent to, high up, spotting for its side (and
## the armed ones fire missiles at what they find).
func _uav_tick(dt: float) -> void:
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.5
		_scan()
	var alt := float(vdef.get("alt", 20.0))
	var c := uav_dest if uav_dest != Vector3.INF else Vector3(position.x, 0, position.z)
	var rad := float(vdef.get("orbit", 16.0))
	var spd := float(vdef.speed)
	var to_c := Defs.flat(c - position)
	var want: Vector3
	if to_c.length() > rad * 1.6:
		want = c
	else:
		_orbit += dt * spd / maxf(rad, 4.0)
		want = c + Vector3(cos(_orbit), 0, sin(_orbit)) * rad
	var fl := Defs.flat(want - position)
	velocity = velocity.move_toward(fl.normalized() * minf(spd, fl.length() * 1.5), 6.0 * dt)
	position += velocity * dt
	position.y = maxf(world.ground_y(position) + 4.0, move_toward(position.y, world.terrain.landform.height(position + velocity * 2.0) + alt, 4.0 * dt))
	if velocity.length() > 0.3:
		var p := motion_profile()
		var next := VehicleMotion.slew(rotation.y, yaw_rate, Defs.yaw_of(velocity), float(p.hull_turn), float(p.hull_accel), dt)
		rotation.y = next.x
		yaw_rate = next.y
	if _target_ok():
		_turret_tick(dt)
		_fire_tick()


func _fire_cannon() -> void:
	var from := barrel_tip()
	var aim := target.center_point()
	if target is Soldier and world.terrain.in_trench(target.position) and not world.terrain.in_trench(position) and not world.trench_enfiladed(target.position, from):
		# a flat-trajectory round can't drop into a trench: it bursts on the lip
		# in front of the man, unless we're looking straight down the bay
		var to := Defs.flat(target.position - from).normalized()
		var k := 0.3
		while k < 3.0 and world.terrain.in_trench(target.position - to * k):
			k += 0.2
		aim = Vector3(target.position.x, 0.35, target.position.z) - to * (k + 0.35)
	var dist := from.distance_to(aim)
	aim += Vector3(world.rng.randf_range(-1, 1), world.rng.randf_range(-0.4, 0.4), world.rng.randf_range(-1, 1)) * dist * 0.012
	_cannon_round(from, aim)


const CANNON_BODY := 0.3  # how near the shell's path a man's middle has to be for it to strike him (m; a standing man's height adds to it)

## One round from the main gun at `aim`: it bursts on the first thing in its way.
func _cannon_round(from: Vector3, aim: Vector3) -> void:
	var dir := (aim - from).normalized()
	var r := world.combat.ray(from, aim + dir * 3.0, get_exclude())
	var hit_pos: Vector3 = r.position if not r.is_empty() else aim
	# a man is no body the ray strikes, so the round flew on through him to
	# the ground or the wall behind, bursting up to 3 m past the man it was
	# laid on: it strikes the first enemy standing in its path instead (his
	# body, not the sight's room for error: a near miss flies on)
	var man: Array = world.combat.man_on_line(from, dir, from.distance_to(hit_pos) + 0.5, team, CANNON_BODY)
	if not man.is_empty():
		hit_pos = from + dir * float(man[0])
		r = {}
		world.stat("cannon_on_man")
	if hit_pos.y < world.ground_y(hit_pos) + 0.1:
		hit_pos.y = world.ground_y(hit_pos) + 0.1
	world.fx_event([Fx.CANNON, from, hit_pos, eid])
	world.stat("cannon")
	last_fire_t = world.time
	var g: Dictionary = vdef.get("gun", {})
	var blast := {"dmg": float(g.get("dmg", 160.0)), "radius": float(g.get("radius", 5.5)), "fling": 10.0, "at": float(g.get("at", 320.0)), "team": team,
		"size": float(g.get("size", 1.4)), "track": 0.3, "dir": dir, "struct_mult": 2.5}
	if has_tank_model():
		var surface := world.combat.ent_of(r.get("collider"))
		var normal: Vector3 = r.normal if surface is Vehicle and surface.is_tracked() and surface.weight() >= 2 else Vector3.ZERO
		world.combat.queue_cannon(from, hit_pos, self, normal, blast)
	else:
		blast["src"] = self
		world.combat.explode(hit_pos, blast)


# --- damage --------------------------------------------------------------------------

## `spent`: the share of its punch the round still has (Ballistics.dmg_k).
func bullet_hit(p: Vector3, dir: Vector3, w: Dictionary, _shooter, spent := 1.0) -> int:
	if _shooter is Entity and is_instance_valid(_shooter) and _shooter.team != team:
		fired_on_t = world.time
	var armor := int(vdef.armor)
	var ap: bool = w.get("ap", false)
	if armor >= 2:
		if ap:
			take_damage(3.0, null)
		if world.rng.randf() < 0.3:
			var n := Defs.flat(p - position).normalized()
			world.fx_event([Fx.RICOCHET, p, dir.bounce(n) if n.length() > 0.1 else -dir])
			world.stat("ricochet")
		return 3
	# armor 0: soft skin (pickups, trucks); 1: light armour, rifles barely scratch it
	var mult := 1.0
	if armor == 0:
		mult = 1.0 if ap else 0.35
	else:
		mult = 0.45 if ap else 0.05
	if w.get("aa", false) and is_air():
		mult = 1.6
	take_damage(float(w.dmg) * mult * spent, _shooter)
	return 3


func explosion_hit(pos: Vector3, d: Dictionary) -> void:
	var dist := Warship.blast_dist(self, pos)
	var bsize := float(d.get("size", 1.0))
	_last_blast = [pos, bsize, world.time]
	# a big blast close by shoves it bodily - a pickup a lot, a tank hardly at all
	if not is_air() and bsize >= 1.2:
		var pw := bsize * clampf(1.0 - dist / (4.0 + bsize * 3.0), 0.0, 1.0)
		if pw > 0.0:
			var away := Defs.flat(position - pos)
			away = away.normalized() if away.length() > 0.1 else Defs.dir_of(world.rng.randf() * TAU)
			knock_v += away * pw * float(_toss_class()[0])
	var at: float = d.get("at", 0.0)
	var armor := int(vdef.armor)
	var dmg := 0.0
	if at > 0.0 and dist < 4.5:
		var dir: Vector3 = d.get("dir", Defs.flat(position - pos).normalized())
		var fwd := Defs.dir_of(rotation.y)
		var facing := -Defs.flat(dir).normalized().dot(fwd)
		var mult := 1.0
		var top: bool = d.get("top", false)
		world.stat("at_hit")
		if armor >= 2 and not top:
			if facing > 0.7:
				mult = 0.6
				if world.rng.randf() < 0.25:
					world.stat("at_bounce")
					world.fx_event([Fx.RICOCHET, pos, Vector3.UP])
					world.send_msg(team, "info", "Round bounced off the %s's armour!" % display_name().to_lower())
					return
			elif facing < -0.6:
				mult = 1.35
		elif armor < 2:
			mult = 1.5
		dmg = at * mult
		var side_hit := absf(facing) < 0.6
		if base() != "supply" and not is_heli() and not is_boat() and not track_broken and world.rng.randf() < float(d.get("track", 0.3)) * (1.5 if side_hit else 1.0):
			track_broken = true
			world.stat("track_broken")
			world.fx_event([Fx.DEBRIS, position + Vector3(0, 0.5, 0), Color(0.1, 0.1, 0.1), 8])
			world.send_msg(team, "alert", "Our %s %s at %s! It's stuck until engineers repair it." % [display_name().to_lower(), "threw a track" if is_tracked() else "lost a wheel", Defs.grid_ref(position)], position)
	else:
		var r: float = float(d.get("radius", 5.0)) + 2.0
		dmg = float(d.get("dmg", 100.0)) * maxf(0.0, 1.0 - dist / r) * (0.12 if armor >= 2 else 0.8) * float(d.get("veh_mult", 1.0))
	if dmg > 0.0:
		# The damage has already been resolved. A hard hit folds the outer
		# skirt on the side it struck, and engineers straighten it on repair.
		if has_tank_model() and dmg >= max_hp * 0.25:
			var side := 2 if to_local(pos).x > 0.0 else 1
			_set_bent_skirts(bent_skirts | side)
		take_damage(dmg, d.get("src"))


func _set_bent_skirts(mask: int) -> void:
	if mask != bent_skirts:
		var change := {"bent_skirts": mask}
		apply_props(change)
		world.push_props(self, change)


## A missile or rocket coming at it: armour fires its smoke dischargers - a
## wall of smoke between it and the shooter - and the crew calls it.
func threatened(from: Vector3) -> void:
	fired_on_t = world.time
	if not srv or gone or not has_smoke() or world.time < smoke_cd:
		return
	smoke_cd = world.time + 25.0
	_discharge(Defs.flat(from - position).normalized())
	world.stat("veh_smoke")
	if not is_auto():
		world.send_msg(team, "info", "%s popped smoke - missile inbound!" % display_name(), position)
	VehicleBrain.on_threat(self, from)


## It has smoke dischargers with a salvo left in them.
func has_smoke() -> bool:
	return int(vdef.get("armor", 0)) >= 1 and not is_air() and smoke_left > 0


## The player's call: smoke now, between it and the nearest threat it can see
## (or the way the turret points). A few seconds after the last salvo at least.
func pop_smoke() -> bool:
	if not srv or gone or not has_smoke() or world.time - smoke_t < 4.0:
		return false
	var th: Entity = VehicleBrain._threat_near(self, 150.0)
	if th == null and _target_ok():
		th = target
	var to := Defs.flat(th.position - position).normalized() if th else Defs.dir_of(rotation.y + turret_yaw)
	smoke_cd = maxf(smoke_cd, world.time + 6.0)
	_discharge(to)
	world.stat("veh_smoke_ordered")
	return true


## Fire a salvo from the dischargers: a wall of smoke 11-16 m out that way.
func _discharge(to: Vector3) -> void:
	smoke_left -= 1
	smoke_t = world.time
	world.push_props(self, {"smoke": smoke_left})
	var top := position + Vector3(0, float(vdef.get("gun_h", 2.0)) + 0.3, 0)
	for i in 4:
		var dir := to.rotated(Vector3.UP, (i - 1.5) * 0.32)
		var land := position + dir * world.rng.randf_range(11.0, 16.0)
		world.spawn("projectile", {"ptype": ProjectileKind.SMOKE, "team": team, "pos": top, "vel": world.combat.ballistic_vel(top, land), "thrower": eid, "fuse": 0.0})
	world.fx_event([Fx.SOUND, "launch", position])


func take_damage(amount: float, _src) -> void:
	if gone or not srv or hp <= 0.0:
		return
	if _src == null or (_src is Entity and is_instance_valid(_src) and _src.team != team):
		fired_on_t = world.time
	if world.battle:
		world.battle.vehicle_hit(self, amount, _src)
	if amount > 0.0 and _src is Node3D and is_instance_valid(_src):
		world.fx_event([Fx.UNIT_HIT, eid, (position - _src.global_position).normalized(), clampf(amount / 250.0, 0.01, 1.0)])
		world.stat("vehicle_hit_reaction")
	if OS.has_environment("FL_DEBUG_DMG"):
		print("DMG %s hp=%.0f -%.1f from %s t=%.1f" % [vkind, hp, amount, _src.display_name() if _src else "?", world.time])
	hp -= amount
	if hp > 0.0 and not on_fire and amount > 0.0:
		_maybe_catch_fire(amount)
	if world.time > _alert_t and not is_auto() and amount > 50.0:
		_alert_t = world.time + 20.0
		world.send_msg(team, "alert", "%s under fire at %s!" % [display_name(), Defs.grid_ref(position)], position)
	if hp <= 0.0:
		_destroyed()


# --- on fire --------------------------------------------------------------------------
#
# A hit that leaves a vehicle badly hurt may set it burning (fuel or hydraulic
# fluid from a holed line, oil in the engine bay, the stowage on the hull),
# the more likely the harder the hit and the thinner the armour: a soft-skin
# truck or a technical goes up readily, a tank seldom. Once alight it burns
# on: the fire eats it until it's put out or it brews up. Whoever rides in
# the back gets out at once. The crew fights it with the hand extinguishers,
# which sometimes works; a modern tank's or IFV's automatic system floods the
# engine bay the moment it starts and most often has it out in a second or
# two, but it has one charge. Engineers (or a repair truck) put it out first
# thing. On a client the hull shows its fire through F_BURNING.

## [chance a hit that leaves it under FIRE_AT catches it, by armour (0 soft
## skin, 1 light, 2 heavy)]
const FIRE_CATCH := [0.45, 0.25, 0.12]
const FIRE_AT := 0.25  # (of its strength left)
const FIRE_EATS := 0.009  # (of its whole strength a second, at the height of it: a quarter in half a minute)
var on_fire := false  # (server; clients read F_BURNING)
var _fire_t := 0.0  # how long it's been burning
var _halon := true  # a modern hull's automatic extinguisher still charged


func _maybe_catch_fire(amount: float) -> void:
	if is_air() or is_boat() or is_auto() or base() in ["uav", "ugv"] or hp > max_hp * FIRE_AT:
		return
	var armour := clampi(int(vdef.get("armor", 0)), 0, 2)
	var p := float(FIRE_CATCH[armour]) * clampf(0.5 + 3.0 * amount / maxf(max_hp, 1.0), 0.5, 1.6)
	if world.rng.randf() < p:
		catch_fire()


## (server) It's alight: the alarm goes up and whoever's in the back bails out.
func catch_fire() -> void:
	if on_fire or gone or hp <= 0.0:
		return
	on_fire = true
	_fire_t = 0.0
	world.stat("vehicle_fire")
	world.send_msg(team, "alert", "%s is on fire at %s!" % [display_name(), Defs.grid_ref(position)], position)
	if not passengers.is_empty():
		keep_aboard = false
		dismount()


## [chance a second, at full heat, that a fire it stands in sets it alight;
## its paint and tyres burning, of its whole strength a second] by armour.
## A truck or a technical in burning grass, or parked against a burning
## house, soon catches: tyres, fuel lines, a canvas tilt, the load. Light
## armour's rubber and stowage seldom do, and a tank drives through a grass
## fire as through smoke.
const SCORCH := [[0.14, 0.006], [0.025, 0.0], [0.0, 0.0]]


## (server, once a second) It stands in a fire's heat, `heat` 0..1 (a grass
## fire round it, a burning building beside it).
func scorch(heat: float) -> void:
	if gone or hp <= 0.0 or on_fire or is_air() or is_boat():
		return
	var row: Array = SCORCH[clampi(int(vdef.get("armor", 0)), 0, 2)]
	if float(row[1]) > 0.0:
		hp -= max_hp * float(row[1]) * heat
		if hp <= 0.0:
			world.stat("vehicle_burnt_out")
			_destroyed()
			return
	if world.rng.randf() < float(row[0]) * heat:
		world.stat("vehicle_fire_caught")
		catch_fire()


## A fire-suppression system: modern armour on the Coalition side and the
## Rebels' newest (a tier-2 or better tracked or armoured hull).
func has_halon() -> bool:
	return int(vdef.get("armor", 0)) >= 1 and int(vdef.get("tier", 1)) >= 2


func _engine_fire(dt: float) -> void:
	_fire_t += dt
	if _halon and has_halon() and _fire_t > 1.2:
		_halon = false
		if world.rng.randf() < 0.75:
			_fire_out("extinguisher")
			return
	# the crew at it with the hand extinguishers: a chance a second, best early
	# while it's small
	if world.rng.randf() < dt * (0.05 if _fire_t < 10.0 else 0.015):
		_fire_out("crew")
		return
	# it grows over its first seconds, then eats the hull away
	hp -= max_hp * FIRE_EATS * clampf(_fire_t / 6.0, 0.3, 1.0) * dt
	if hp <= 0.0:
		world.stat("vehicle_burnt_out")
		_destroyed()


func _fire_out(how: String) -> void:
	on_fire = false
	world.stat("vehicle_fire_out_" + how.replace(" ", "_"))
	if not is_auto():
		world.send_msg(team, "info", "%s: fire's out." % display_name(), position)


func _destroyed() -> void:
	on_fire = false
	world.stat("vehicle_destroyed")
	if world.battle:
		world.battle.vehicle_destroyed(self)
	# the squad whose man knocked it out learns from it
	if hit_by.size() > 3 and int(hit_by[1]) != team and int(hit_by[3]) > 0:
		var killer := world.entity(int(hit_by[3]))
		if killer is Soldier and killer.squad != null:
			Veterancy.gain(killer.squad, Veterancy.XP_VEHICLE)
	if sling_cargo != null and is_instance_valid(sling_cargo) and not sling_cargo.gone:
		var load_v := sling_cargo
		sling_cargo = null
		load_v._drop_from_sling()
	_rope_cut()
	if slung_by != null and is_instance_valid(slung_by):
		slung_by.sling_cargo = null
		slung_by.sling_eid = 0
	if is_boat():
		_sink()
		return
	if base() == "supply":
		world.rules.truck_lost(self)
	else:
		world.send_msg(team, "alert", "%s destroyed at %s." % [display_name(), Defs.grid_ref(position)], position)
	if is_heli():
		world.send_msg(team, "alert", "%s shot down at %s!" % [display_name(), Defs.grid_ref(position)], position)
		world.send_msg(1 - team, "info", "Enemy %s shot down!" % display_name().to_lower(), position)
		if flight and position.y - maxf(0.0, world.ground_y(position)) > 2.5:
			_go_down()
			return
	_wreck_out()


## What's left of her: whoever was inside scrambles out of the burning wreck
## (not all of them: the men who knocked it out get the ones who don't), the
## fuel goes up, and the burnt-out hull stays where she died. `hard` is how
## hard a helicopter hit the ground (0 for one destroyed sitting on it, up to
## 1.5 for a spin-in): it decides who walks away and what's hurt under her.
func _wreck_out(hard := 0.0) -> void:
	var heli := is_heli()
	var was: Array = world.battle.blame_hit(hit_by) if world.battle else []
	for s in _aboard():
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			s.riding = null
			s.unhide(position + Vector3(world.rng.randf_range(-2.5, 2.5), 0, world.rng.randf_range(-2.5, 2.5)))
			s.take_damage(world.rng.randf_range(30.0, 150.0) * ((0.5 + hard) if heli else 1.0), null, Vector3.UP, "explosion")
	passengers.clear()
	rider = null
	var ground := Vector3(position.x, world.ground_y(position), position.z)
	if heli and hard > 0.0 and world.combat:
		# she comes down on whatever's under her, and her fuel goes up
		world.combat._explode(ground + Vector3(0, 0.6, 0), {"dmg": 90.0 + 60.0 * hard, "radius": 4.0 + 2.5 * hard, "fling": 9.0, "at": 60.0,
			"team": team, "size": 1.6 + 0.6 * hard, "vfx": "fuel", "struct_mult": 1.5})
	elif is_tracked() and weight() >= 2:
		world.fx_event(Fx.tank_knockout(to_global(Vector3(0, 1.6, 1.2))))
	else:
		world.fx_event([Fx.EXPLODE, position + Vector3(0, 1.0, 0), 2.0, "fuel"])
	if world.battle:
		world.battle.end_blame(was)
	if world.fires and not is_boat():
		# her tanks split and the fuel runs out burning into the grass round her
		world.fires.fuel_spill(ground, 1.0 + (0.6 * hard if heli else 0.25 * weight()))
	world.fx_event([Fx.DEBRIS, position + Vector3(0, 1.5, 0), Color(0.15, 0.15, 0.14), 24 if heli else 16])
	for s in world.soldiers_near(position, 7.0):
		s.flinch_from(position, Defs.flat(s.position - position).length(), 7.0)
	var p := Vector3(position.x, 0.0, position.z)
	var y := rotation.y
	var hs := _hull_size()
	var props := {"skind": "wreck", "pos": p, "yaw": y, "vk": vkind, "size": Vector3(hs.x, maxf(hs.y, 1.2), hs.z),
		"variant": 9 if heli else (6 if weight() >= 2 else 8)}
	# every wreck is built in its own paint and burnt out over it (Structure._ruin)
	props["wreck_finish"] = {"team": team, "seed": eid, "since": world.time}
	if heli:
		# a helicopter's wreck lies where she hit, on her side after a spin-in,
		# in her own paint with the fire's soot spreading over it (and broken
		# up: Structure._break_up)
		props["tilt"] = _crash_tilt if crashing != 0 else Vector2(world.rng.randf_range(-0.04, 0.04), world.rng.randf_range(-0.06, 0.06))
	else:
		var plan := _toss_plan(p, y)
		if has_tank_model():
			props["bent_skirts"] = bent_skirts
			props["wreck_turret_yaw"] = turret_yaw
		if (has_tank_model() or String(vdef.get("cat", "")) == "armour") and bool(vdef.get("cannon", false)):
			# A hit that sets her ammunition off lifts the turret clean off its
			# ring and throws it down beside her (Structure._blow_turret): the
			# harder she was hit, the likelier.
			var odds := 0.15 + 0.45 * clampf(-hp / maxf(max_hp, 1.0), 0.0, 1.0)
			if brew_up_next > 0 or (brew_up_next == 0 and world.rng.randf() < odds):
				props["turret_off"] = true
				world.stat("turret_blown_off")
				world.fx_event([Fx.EXPLODE, position + Vector3(0, hs.y + 0.4, 0), 2.2, "fuel"])
			brew_up_next = 0
		props["pos"] = plan[0]
		props["yaw"] = plan[1]
		props["tilt"] = plan[2]
		if (plan[3] as Vector3).length() > 0.3:
			props["toss"] = [position, y, plan[3], plan[4]]
	_bail_out(-hp)
	var w := world
	world.despawn(self)
	var wst = w.spawn("structure", props)
	if props.has("toss"):
		w.get_tree().create_timer(3.0).timeout.connect(wst.finish_toss)


# --- going down -------------------------------------------------------------------------
#
# A helicopter that's shot down falls; she doesn't vanish. With the tail rotor
# or the controls shot away she winds up into a spin against the main rotor's
# torque, rolling and pitching about, and comes down hard, still carrying her
# speed. With only the engines gone the pilot drops the collective and
# autorotates: nose down to keep the rotor turning, a steep glide, a flare at
# the bottom and a heavy landing that some of the men inside walk away from.
# Either way she breaks up and burns where her fall takes her, on whatever is
# under her; over deep water she ditches and sinks.

const CRASH_SPIN := 1
const CRASH_AUTOROTATE := 2
var crashing := 0  # (host) 0 flying, or how she's coming down
var crash_mode_next := 0  # (tests and showcase stages) how the next shoot-down goes; 0 at random
var brew_up_next := 0  # (tests and showcase stages) 1: her ammunition goes up when she's knocked out, -1: it doesn't; 0 by chance
var _crash_t := 0.0
var _crash_tilt := Vector2.ZERO  # (pitch, roll) the wreck comes to rest at


func _go_down() -> void:
	var agl := position.y - maxf(0.0, world.ground_y(position))
	# too low to settle into autorotation: she just falls
	crashing = CRASH_SPIN if world.rng.randf() < 0.55 or agl < 8.0 else CRASH_AUTOROTATE
	if crash_mode_next != 0:
		crashing = crash_mode_next
	_crash_t = 0.0
	yaw_rate = flight.yaw_rate
	target = null
	forced_target = null
	world.stat("heli_going_down")


func _crash_tick(dt: float) -> void:
	if dt <= 0.0:
		return
	_crash_t += dt
	var t := _crash_t
	var agl := position.y - maxf(0.0, world.ground_y(position))
	var flat := Defs.flat(velocity)
	var ph := float(eid % 13)
	if crashing == CRASH_SPIN:
		# the airframe winds up against the rotor's torque (the rotor turns
		# anticlockwise seen from above, so she spins the other way)
		yaw_rate = move_toward(yaw_rate, -4.2, 2.4 * dt)
		# the rotor still holds her up a little, less and less
		var holding := clampf(0.8 - t * 0.3, 0.2, 0.8)
		velocity.y -= 9.81 * (1.0 - holding) * dt
		# the tilted disc drags her round in a widening corkscrew
		flat = flat * exp(-0.35 * dt) + Defs.dir_of(rotation.y + 1.3) * (2.5 * minf(1.0, t) * dt)
		var shake := minf(1.0, t / 1.2)
		flight_pitch = (-0.18 + sin(t * 2.6 + ph) * 0.22) * shake
		flight_roll = sin(t * 1.9 + ph * 0.7) * 0.45 * shake
	else:
		# autorotation: nose down for airspeed, a steady steep glide, and a
		# flare near the ground that trades the speed for a softer landing
		yaw_rate = move_toward(yaw_rate, 0.25, 0.5 * dt)
		var fwd := Defs.dir_of(rotation.y)
		var along := flat.dot(fwd)
		var drift := flat - fwd * along
		if agl > 7.0:
			along = move_toward(along, 13.0, 3.0 * dt)
			velocity.y = move_toward(velocity.y, -8.5, 5.0 * dt)
			flight_pitch = lerpf(flight_pitch, -0.2, 1.0 - exp(-dt * 2.0))
		else:
			along = move_toward(along, 2.0, 7.0 * dt)
			velocity.y = move_toward(velocity.y, -3.2, 9.0 * dt)
			flight_pitch = lerpf(flight_pitch, 0.32, 1.0 - exp(-dt * 4.0))
		flat = fwd * along + drift * exp(-1.5 * dt)
		flight_roll = lerpf(flight_roll, sin(t * 1.3 + ph) * 0.1, 1.0 - exp(-dt * 3.0))
	rotation.y = wrapf(rotation.y + yaw_rate * dt, -PI, PI)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	var np := position + velocity * dt
	if Defs.in_map(np, 6.0):
		position = np
	else:
		position.y = np.y
		velocity.x = 0.0
		velocity.z = 0.0
	speed = Defs.flat(velocity).length()
	flags = F_CRASH | F_SPOOL
	var ground := maxf(0.0, world.ground_y(position))
	if position.y <= ground + 0.3 or _crash_t > 15.0:
		position.y = ground + 0.3
		var hard := clampf((-velocity.y + speed * 0.25) / 12.0, 0.15, 1.5)
		if crashing == CRASH_SPIN:
			# rolled right over onto her side, nose dug in
			_crash_tilt = Vector2(world.rng.randf_range(-0.25, 0.0), (1.0 if world.rng.randf() < 0.5 else -1.0) * world.rng.randf_range(1.2, 1.5))
		else:
			# slumped where the undercarriage gave way, nose down
			_crash_tilt = Vector2(world.rng.randf_range(-0.16, -0.04), (1.0 if world.rng.randf() < 0.5 else -1.0) * world.rng.randf_range(0.08, 0.22))
		world.stat("heli_crashed")
		if world.water != null and world.terrain != null and world.water.deep_at(position) and not world.water.on_deck(position):
			_ditch(hard)
			return
		_wreck_out(hard)


## Down in deep water: she breaks up and sinks, and whoever gets out swims
## for the nearest bank (if it's near enough to make).
func _ditch(hard: float) -> void:
	var shore := world.nav.nearest_walkable(position)
	var near := Defs.flat(shore - position).length() < 60.0
	for s in _aboard():
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			s.riding = null
			s.unhide(world.nav.nearest_walkable(shore + Vector3(world.rng.randf_range(-3, 3), 0, world.rng.randf_range(-3, 3))))
			s.take_damage(world.rng.randf_range(30.0, 110.0) * (0.5 + hard) if near else 999.0, null, Vector3.UP, "explosion")
	passengers.clear()
	rider = null
	var sea := Vector3(position.x, 0.0, position.z)
	world.fx_event([Fx.EXPLODE, sea + Vector3(0, 1.2, 0), 1.4, "fuel"])  # (above the water: fire, not spray)
	world.fx_event([Fx.DEBRIS, sea + Vector3(0, 0.8, 0), Color(0.3, 0.3, 0.3), 14])
	world.fx_event([Fx.SINK, eid, sea])
	world.stat("heli_ditched")
	world.despawn(self)


## (server) The span she was on dropped into the river under her: she goes
## to the bottom with it, and whoever's aboard swims for the bank.
func into_river() -> void:
	if gone:
		return
	world.stat("bridge_vehicle_lost")
	_sink("%s lost with the bridge at %s!")


## A boat going down: a blast, debris, and she founders (Vfx.sink); whoever's
## aboard swims for the nearest bank (if it's near enough to make).
func _sink(alert := "%s sunk at %s!") -> void:
	var shore := world.nav.nearest_walkable(position)
	var near := Defs.flat(shore - position).length() < 60.0
	for s in _aboard():
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			s.riding = null
			s.unhide(world.nav.nearest_walkable(shore + Vector3(world.rng.randf_range(-3, 3), 0, world.rng.randf_range(-3, 3))))
			s.take_damage(world.rng.randf_range(30.0, 110.0) if near else 999.0, null, Vector3.UP, "explosion")
	passengers.clear()
	rider = null
	world.fx_event([Fx.EXPLODE, position + Vector3(0, 1.4, 0), 1.6 if weight() >= 2 else 1.1, "fuel"])  # (above the water: fire, not spray)
	world.fx_event([Fx.DEBRIS, position + Vector3(0, 1.0, 0), Color(0.3, 0.3, 0.3), 12])
	world.fx_event([Fx.SINK, eid, position])  # (she goes down on every screen that can see her)
	world.send_msg(team, "alert", alert % [display_name(), Defs.grid_ref(position)], position)
	if is_boat():
		world.stat("boat_sunk")
	world.despawn(self)


# --- on the water --------------------------------------------------------------------------
#
# A boat isn't driven like a car: nothing grips the road. Her hull slides
# through the water, so in a turn she skids - her bow inside the circle she's
# making, her stern swinging out - and the skid costs her way. There are no
# brakes: the water's drag takes her way off, hard when she's fast and hardly
# at all once she's slow, and to stop she goes astern. Her rudder (or her
# jets) turns her only with water going past it - her own way, or the wash
# when the engines are going ahead, which is how a coxswain turns a boat lying
# stopped - and going astern she hardly steers. Engines, helm and hull all
# answer after a moment, a big hull's after a long one, so he puts the helm
# over before the turn and meets her with opposite helm as she comes round.
# A river carries her down with it.

## [thrust at full ahead (m/s²), how hard the water stops her sliding sideways
## (1/s), how long she takes to answer the helm (s), how long the engines take
## to answer the throttle (s), the helm to go hard over from amidships (s), how
## hard she'll turn at speed (m/s² sideways)]: light boats quick in all of it,
## a patrol ship slower, a deep displacement hull slowest of all
# Last three values: low-speed radius / length, ahead prop-wash / top speed,
# astern thrust / ahead thrust. Shared riverine hulls deliberately match.
const BOAT_HULLS := {
	"rhib": [2.5, 2.6, 0.45, 0.65, 0.6, 4.2, 0.85, 0.28, 0.45],
	"motorboat": [2.1, 2.2, 0.55, 0.8, 0.7, 3.6, 0.95, 0.25, 0.4],
	"speedboat_minigun": [1.6, 1.8, 0.85, 1.2, 1.0, 3.0, 1.1, 0.30, 0.5],
	"speedboat_hmg": [1.6, 1.8, 0.85, 1.2, 1.0, 3.0, 1.1, 0.30, 0.5],
	"patrol_ship": [0.95, 1.1, 1.6, 2.4, 1.7, 2.0, 1.06, 0.30, 0.55],
	"gun_trawler": [0.35, 0.7, 3.2, 4.0, 3.0, 0.65, 1.8, 0.18, 0.35],
	# the warships: a torpedo boat as lively as a patrol ship, a cruiser and a
	# battleship long in answering everything, turning in a circle of about
	# their own length on twin screws and twin rudders (Warship)
	"torpedo_boat": [1.3, 1.4, 1.2, 1.8, 1.3, 2.4, 0.95, 0.30, 0.5],
	"torpedo_boat_csat": [1.3, 1.4, 1.2, 1.8, 1.3, 2.4, 0.95, 0.30, 0.5],
	"cruiser": [0.45, 0.8, 3.0, 4.5, 2.5, 0.9, 0.7, 0.22, 0.4],
	"cruiser_csat": [0.45, 0.8, 3.0, 4.5, 2.5, 0.9, 0.7, 0.22, 0.4],
	"battleship": [0.32, 0.7, 3.8, 5.5, 3.0, 0.7, 0.6, 0.18, 0.35],
	"battleship_csat": [0.32, 0.7, 3.8, 5.5, 3.0, 0.7, 0.6, 0.18, 0.35],
}

var _sway := 0.0  # how fast she's sliding sideways through the water (m/s, + to her left)
var _throttle := 0.0  # her engines as they've answered: -1 full astern .. 1 full ahead
var _rudder := 0.0  # her helm as it's answered: -1 hard right .. 1 hard left
var _current := Vector3.ZERO  # the way the water's moving where she is (a river's current)
var _current_t := 0.0
var _about := 0.0  # the way she's coming about (+1 to the left; 0: the nearer way)
var _landing := false  # under way with men aboard: they go ashore where it stops
var _grounded := false  # her last move would have put her on the bank (see _move_by)
var _rejoin_t := 0.0
var _astern := false  # going astern off the bank (see _back_off)
var _astern_t := 0.0
var _astern_from := Vector3.ZERO  # where she began
var _astern_stop := false  # backed off far enough: taking the way off her
var _tries := 0  # how many times she's gone astern to try again for...
var _tries_for := Vector3.INF  # ...this spot
var _tries_t := -INF  # (when she last did)


func _hull_k() -> Array:
	return BOAT_HULLS.get(vkind, BOAT_HULLS.gun_trawler)


## The radius of the circle she turns in hard over, going slow: about her own
## length for a boat or a patrol ship on jets, nearly twice that for a
## displacement hull with one screw and a rudder.
func _turn_radius() -> float:
	return _hull_size().z * float(_hull_k()[6])


## How close behind her a spot has to be for her to back into it rather than
## come about for it: closer than she'd swing out coming about - a few metres
## for an RHIB, which spins round in her own length and runs in bow first;
## fifty for a patrol ship, whose loop would be 150 m and more.
func _back_in() -> float:
	return 2.0 * _turn_radius()


## The water's drag on her at `u` m/s ahead (or astern): mostly growing with
## the square of her speed, so it takes her way off hard when she's fast and
## barely at all when she's slow (and a transom shoved through the water is
## draggier still).
func _drag(u: float) -> float:
	var x := u / float(vdef.speed)
	return float(_hull_k()[0]) * (0.8 * x * absf(x) + 0.2 * x) * (2.5 if u < 0.0 else 1.0)


## The water going past her rudder: her way through it, and the wash of her
## screws (or jets) going ahead, which counts for most when she's slow.
func _rudder_flow(u: float) -> float:
	var vmax := float(vdef.speed)
	var wash := float(_hull_k()[7]) * vmax * maxf(_throttle, 0.0) * clampf(1.0 - u / (0.5 * vmax), 0.0, 1.0)
	return (u if u >= 0.0 else u * 0.5) + wash


## One tick of her through the water (see above): the engines and the helm
## coming round to their orders, thrust against drag, the hull skidding in a
## turn and - `carried` - the current taking her with it.
func _hull_tick(dt: float, throttle: float, helm: float, carried := true) -> void:
	var k: Array = _hull_k()
	_throttle = move_toward(_throttle, clampf(throttle, -1.0, 1.0), dt / float(k[3]))
	_rudder = move_toward(_rudder, clampf(helm, -1.0, 1.0), dt / float(k[4]))
	var u := speed
	var thrust: float = float(k[0]) * (_throttle if _throttle > 0.0 else _throttle * float(k[8]))
	# the helm turns her as fast as the water past it will - and at speed no
	# harder than the hull will take
	var turn := _rudder * _rudder_flow(u) / _turn_radius()
	var most: float = float(k[5]) / maxf(absf(u), 1.0)
	yaw_rate += (clampf(turn, -most, most) - yaw_rate) * (1.0 - exp(-dt / float(k[2])))
	# her way carries on as the hull swings: she skids, the water stops the
	# slide, and the slide costs her way
	u += (thrust - _drag(u) + yaw_rate * _sway) * dt
	_sway = (_sway - yaw_rate * u * dt) / (1.0 + float(k[1]) * dt)
	speed = u
	rotation.y += yaw_rate * dt
	var fwd := Defs.dir_of(rotation.y)
	var through := fwd * speed + Vector3.UP.cross(fwd) * _sway
	# (the current carries her where there's water to carry her; against the
	# bank it just holds her there)
	if carried and _current != Vector3.ZERO and world.nav.boat_ok(position + (through + _current) * dt):
		through += _current
	_move_by(through, dt)


## The coxswain: helm and engines to take her on for `to` at `want` m/s
## (stern first, going astern, if it's less than nothing). He steers by the
## way she's really going - skid, current and all - not where her bow points.
func _con(dt: float, to: Vector3, want: float) -> void:
	var astern := want < 0.0
	var me := Defs.flat(position)
	var ground := Defs.flat(velocity)
	var course := rotation.y + (PI if astern else 0.0)
	if ground.length() > 1.0 and (ground.dot(Defs.dir_of(rotation.y)) < 0.0) == astern:
		course = Defs.yaw_of(ground)
	var e := wrapf(Defs.yaw_of(to - me) - course, -PI, PI)
	var turn := 0.0  # the rate of turn he wants
	if absf(e) < PI * 0.5:
		turn = 2.0 * sin(e) * maxf(ground.length(), 1.0) / maxf(me.distance_to(to), 1.0)
	else:
		turn = (_about if _about != 0.0 and not astern else signf(e)) * 10.0  # (hard over)
	# the helm that gives her that: a touch more while she gathers the turn,
	# less - or the other way, meeting her - as she comes up to it
	var flow := _rudder_flow(speed)
	var helm := (2.0 * turn - yaw_rate) * _turn_radius() / flow if absf(flow) > 0.3 else _rudder
	# and the engines: what holds that speed against the drag, more to gather
	# way, astern to take it off
	var vmax := float(vdef.speed)
	var hold := _drag(want) / float(_hull_k()[0]) * (1.0 / float(_hull_k()[8]) if astern else 1.0)
	_hull_tick(dt, hold + (want - speed) * 3.0 / vmax, helm)


## Lying to: the way taken off her with the engines - the water alone would
## let her drift on at a crawl for minutes - and her helm left where it was,
## so she carries on round the turn she was in as she slows; stopped, she
## keeps her station on her engines.
func _lie_to(dt: float) -> void:
	var throttle := 0.0
	if absf(speed) > 0.05:
		throttle = -signf(speed) * minf(1.0, absf(speed) * 3.0 / float(vdef.speed) + 0.15)
	elif _throttle == 0.0:
		speed = 0.0
	_hull_tick(dt, throttle, _rudder, absf(speed) > 1.0)


## How far down her route she looks to steer by: further the faster she's
## going and the slower she answers.
func _boat_ld() -> float:
	var k: Array = _hull_k()
	return clampf(0.8 * _hull_size().z + absf(speed) * (1.0 + float(k[2]) + float(k[4])), 8.0, 45.0)


## How fast she should be going down her route (from point i): for the bends
## ahead - looked for as far off as she'd need to slow for them, which with no
## brakes is a long way - and to stop where she's going (astern, once the
## engines have come round).
func _passage_speed(pts: PackedVector3Array, i: int) -> float:
	var k: Array = _hull_k()
	var me := Defs.flat(position)
	var stop := 0.4 * float(k[0])
	var to_end := me.distance_to(Defs.flat(pts[pts.size() - 1]))
	var v := minf(float(vdef.speed), sqrt(2.0 * stop * maxf(0.0, to_end - 2.0 - absf(speed) * float(k[3]))) + 0.4)
	var heading := rotation.y + (PI if _rev else 0.0)
	var d := 16.0
	var far := speed * speed / (2.0 * stop) + 16.0
	while d < far * 1.5 and d <= 128.0:
		var bend := absf(wrapf(Defs.yaw_of(_lookahead(pts, i, d) - me) - heading, -PI, PI))
		# (the curve through it from here - round hard over for one abaft her beam)
		var kappa := 1.0 / _turn_radius() if bend > PI * 0.5 else 2.0 * sin(bend) / d
		var v_bend := sqrt(float(k[5]) / maxf(kappa, 0.0005))
		v = minf(v, sqrt(v_bend * v_bend + 2.0 * stop * maxf(0.0, d - 16.0)))
		d *= 2.0
	return v


## On her way down her route from point path_i: past the points she's reached
## or gone by, then steering for one some way down it at the speed for the
## water ahead (and no more than `cap`). Returns the point she's got to,
## path.size() once she's there.
func _under_way(dt: float, cap := INF) -> int:
	var pts := path
	var n := pts.size()
	var i := path_i
	var me := Defs.flat(position)
	var reach := maxf(2.5, _hull_size().z * 0.2)
	while i < n - 1:
		var pi := Defs.flat(pts[i])
		var seg := Defs.flat(pts[i + 1]) - pi
		if me.distance_to(pi) < reach or (seg.length() > 0.01 and (me - pi).dot(seg) > 0.0):
			i += 1
		else:
			break
	var to_end := me.distance_to(Defs.flat(pts[n - 1]))
	if i >= n - 1 and to_end < reach and Defs.flat(velocity).length() < 0.6:
		return n
	var la := _lookahead(pts, i, _boat_ld())
	if not world.nav.boat_line(position, la):
		la = Defs.flat(pts[i])  # (where her route rounds a point of land she doesn't cut the corner over it)
	# close behind her she backs into it, rather than come about for it
	var err := wrapf(Defs.yaw_of(la - me) - rotation.y, -PI, PI)
	if not _rev and absf(err) > 2.1 and to_end < _back_in():
		_rev = true
	elif _rev and (absf(err) < 1.2 or to_end > _back_in() + 10.0):
		_rev = false
	var fwd := Defs.dir_of(rotation.y)
	var want := _passage_speed(pts, i)
	if _rev:
		want = -minf(want, float(vdef.speed) * 0.3)
	else:
		la = _avoid(la, fwd)
		want = minf(minf(minf(want, cap), _avoid_cap), _traffic_limit(fwd, want))
	_con(dt, la, want)
	return i


## Under way: down her route - on an attack, fighting at a steady speed (or
## lying to) when there's something in range. A hull with a big turning
## circle comes about the way she has the sea room for (_choose_about) and
## picks her route up further on once she's round (_rejoin); one that runs
## onto the bank goes astern off it (_back_off).
func _boat_drive(dt: float) -> void:
	position.y = WaterMap.LEVEL
	_current_t -= dt
	if _current_t <= 0.0:
		_current_t = 0.5
		_current = world.water.current_at(position) if world.water else Vector3.ZERO
	if path_i >= path.size():
		_astern = false
		_tries = 0
		_lie_to(dt)
		return
	if not passengers.is_empty():
		_landing = true
	if OS.has_environment("FL_DEBUG_BOAT") and fmod(world.time, 2.0) < dt:
		_debug_boat("")
	if _astern:
		_back_off(dt)
		return
	# on an attack she fights at a steady speed rather than stop dead for the
	# shot, as a tank would: a boat lying stopped is a sitting target, her
	# guns are stabilised, and stopping a big hull and getting her going
	# again takes the best part of a minute. But she doesn't steam away from
	# a fight: with the enemy abaft her beam she lies to and fights it out.
	var cap := INF
	if assault and _target_ok() and Defs.flat(target.position - position).length() < (70.0 if vdef.cannon else 58.0):
		var bearing := wrapf(Defs.yaw_of(Defs.flat(target.position - position)) - rotation.y, -PI, PI)
		cap = float(vdef.speed) * 0.4 if absf(bearing) < PI * 0.5 else 0.0
	# watchdog: hung up on something without touching the bank - or just not
	# quite settling where she's going (a big hull is hard to put exactly on
	# a spot: close is there)
	_stuck_t = 0.0 if cap == 0.0 else _stuck_t + dt
	if _stuck_t > 4.0:
		if Defs.flat(position - _stuck_p).length() < 1.5:
			if _near_end():
				path_i = path.size()
				return
			world.stat("boat_unstick")
			_tried_for()
			_go_astern()
			return
		_stuck_t = 0.0
		_stuck_p = position
	_rejoin_t -= dt
	if _rejoin_t <= 0.0:
		_rejoin_t = 1.0
		_rejoin()
	_choose_about()
	path_i = _under_way(dt, cap)
	if _grounded and speed > 0.5 and path_i < path.size():
		# run onto the bank: close to where she's going, that's as far in as
		# she gets, and she's there (a boat landing men runs in till she
		# touches); short of it, she doesn't sit on the sand but goes astern
		if _near_end():
			path_i = path.size()
		else:
			world.stat("boat_aground")
			if OS.has_environment("FL_DEBUG_BOAT"):
				_debug_boat(" aground")
			_tried_for()
			_go_astern()


## (FL_DEBUG_BOAT) where she is, how she's going, and how far down her route.
func _debug_boat(what: String) -> void:
	print("BOAT t=%.1f %s %d at %s heading %.2f speed %.1f sliding %.1f turning %.2f engines %.2f helm %.2f point %d/%d of a route to %s%s%s" % [
		world.time, vkind, eid, Defs.flat(position).snapped(Vector3.ONE * 0.1), wrapf(rotation.y, -PI, PI), speed, _sway, yaw_rate,
		_throttle, _rudder, path_i, path.size(), Defs.flat(path[path.size() - 1]).snapped(Vector3.ONE), " (astern)" if _astern else "", what])


## Close to where she's going: within 10 m, or most of her length for a big
## hull - and further each time she's had to go astern and try again for the
## same spot (as close in as she'll get is close enough), up to a few times
## that: further off she's still on her way, working round in narrow water.
func _near_end() -> bool:
	var end := path[path.size() - 1]
	var tries := mini(_tries, 3) if end.is_equal_approx(_tries_for) else 0
	return Defs.flat(end - position).length() < maxf(10.0, _hull_size().z * 0.6) * (1 + tries)


## Another go astern to try again for where she's going (a nudge against the
## bank a moment after the last isn't another try: she's working round).
func _tried_for() -> void:
	var end := path[path.size() - 1]
	if not end.is_equal_approx(_tries_for):
		_tries = 1
	elif world.time - _tries_t > 6.0:
		_tries += 1
	_tries_for = end
	_tries_t = world.time


## Having come about (or been pushed off her route), a hull with a big
## turning circle can find the next point of her route out of her reach:
## astern of her, or inside the circle she turns in, so that steering for it
## only takes her round again - back to where the route began. A coxswain
## picks his route up further on instead: the furthest point of it ahead of
## him, wide enough of his turning circle to make for, with open water for
## the turn onto it and the run in.
func _rejoin() -> void:
	var n := path.size()
	var me := Defs.flat(position)
	# (within as far as she looks ahead to steer, she's on her route; and
	# backing into a spot astern, there's nothing ahead to pick up)
	if path_i >= n - 1 or _rev or me.distance_to(Defs.flat(path[path_i])) < _boat_ld():
		return
	var fwd := Defs.dir_of(rotation.y)
	var r := _turn_radius()
	if _in_reach(Defs.flat(path[path_i]) - me, fwd, r):
		return
	var tries := 0
	for j in range(mini(n - 1, path_i + 24), path_i, -1):
		var rel := Defs.flat(path[j]) - me
		if rel.length() > 150.0 or not _in_reach(rel, fwd, r):
			continue
		if _can_come_round(signf(wrapf(Defs.yaw_of(rel) - rotation.y, -PI, PI)), Defs.flat(path[j]), PI):
			path_i = j
			world.stat("boat_rejoin")
			return
		tries += 1
		if tries >= 6:
			return


## Coming about for a point abaft her beam, she goes round on full lock, the
## nearer way for her course - and a big hull's turning circle is a lot of
## water. With the shore in the way of coming round that side, the coxswain
## brings her round the other way, out to sea, if that way's clear.
func _choose_about() -> void:
	var err := wrapf(Defs.yaw_of(_lookahead(path, path_i, _boat_ld()) - Defs.flat(position)) - rotation.y, -PI, PI)
	# (close behind her she backs into it instead: see _under_way)
	if absf(err) < PI * 0.5 or _rev or (absf(err) > 2.1 and Defs.flat(path[path.size() - 1] - position).length() < _back_in()):
		_about = 0.0
	elif _about == 0.0:
		# round towards her course a few turning circles on - not the point
		# she's just missed, which may lie dead astern and either way round
		var course := _lookahead(path, path_i, _turn_radius() * 3.0)
		var ce := wrapf(Defs.yaw_of(course - Defs.flat(position)) - rotation.y, -PI, PI)
		var s := signf(ce) if absf(ce) < 3.0 else signf(err)
		_about = s
		if not _can_come_round(s, course, TAU) and _can_come_round(-s, course, TAU):
			_about = -s
			world.stat("boat_about_seaward")
			if OS.has_environment("FL_DEBUG_BOAT"):
				_debug_boat(" comes about the other way, for sea room")


## Can she come round on full lock to that side (+1 left, -1 right) till
## she's pointing at `to`, and then run in to it, in open water all the way
## for her beam? (Not if she'd go round more than `most` radians first: a
## point inside her turning circle she never comes to point at.)
func _can_come_round(side: float, to: Vector3, most: float) -> bool:
	var r := _turn_radius()
	var me := Defs.flat(position)
	var c := me + Vector3.UP.cross(Defs.dir_of(rotation.y)) * side * r  # what she turns about
	var hw := _hull_size().x * 0.5
	var step := minf(4.0 / r, 0.3)  # (about 4 m of the turn at a time)
	var p := me
	var a := 0.0
	while a < most:
		var off := wrapf(Defs.yaw_of(to - p) - (rotation.y + side * a), -PI, PI)
		if absf(off) < PI * 0.5 and (absf(off) <= step or signf(off) != side):
			# round: she straightens up and runs in (the last length of it
			# may be close by the bank: that's a spot she comes alongside)
			var run := to - p
			var by := to - run.normalized() * minf(run.length(), _hull_size().z)
			return world.nav.boat_line(p, by, hw) and world.nav.boat_line(by, to)
		a += step
		var arm := (me - c).rotated(Vector3.UP, side * a)
		p = c + arm
		var out := arm.normalized() * hw
		if not world.nav.boat_ok(p) or not world.nav.boat_ok(p + out) or not world.nav.boat_ok(p - out):
			return false
	return false


## Can she steer straight for a point `rel` off her bow: ahead of her beam,
## and outside the circle she turns in on that side?
static func _in_reach(rel: Vector3, fwd: Vector3, r: float) -> bool:
	var f := rel.dot(fwd)
	var l := absf(rel.dot(fwd.cross(Vector3.UP)))
	return f > 0.0 and f * f + l * l > 2.0 * r * l


## Off the bank she has run onto, or whatever she's hung up on: astern, on
## a fresh course from where she is.
func _go_astern() -> void:
	path = world.nav.find_boat_path(position, path[path.size() - 1])
	path_i = 0
	_about = 0.0
	_astern = true
	_astern_t = 12.0
	_astern_from = position
	_astern_stop = false
	_stuck_t = 0.0
	_stuck_p = position


## Going astern, swinging her bow round towards her course as she goes: far
## enough to get clear of the bank (a fair way, for a big hull), then till
## she points near enough the way she's going to go ahead for it - or till
## her stern touches too. Then, the way off her, she plans her course again
## from there.
func _back_off(dt: float) -> void:
	_astern_t -= dt
	var r := _turn_radius()
	var aim := 0.0
	if not path.is_empty():
		aim = wrapf(Defs.yaw_of(_lookahead(path, 0, r * 2.0) - Defs.flat(position)) - rotation.y, -PI, PI)
	var backed := Defs.flat(position - _astern_from).length()
	if backed > r * 1.5 or (backed > maxf(3.0, r * 0.3) and absf(aim) < 0.7) or _astern_t <= 0.0:
		_astern_stop = true
	var vmax := float(vdef.speed)
	var want := 0.0 if _astern_stop else -vmax * 0.3
	# (going astern the helm works the other way round, and not for much)
	var flow := _rudder_flow(speed)
	var helm := clampf(aim * 2.0, -1.0, 1.0) * absf(speed) / flow if absf(flow) > 0.3 else _rudder
	_hull_tick(dt, _drag(want) / float(_hull_k()[0]) * 2.0 + (want - speed) * 3.0 / vmax, helm)
	if path.is_empty() or (_astern_stop and absf(speed) < 0.3) or (_grounded and speed < 0.0) or _astern_t < -8.0:
		_astern = false
		if not path.is_empty():
			path = world.nav.find_boat_path(position, path[path.size() - 1])
			path_i = 0
		_stuck_t = 0.0
		_stuck_p = position


## The crew - those who live through it - bail out of the hatches, burnt and
## shaken, and run for the nearest FOB to crew another (Tactics.crew_tick).
## A catastrophic kill (ammunition going up) leaves few.
func _bail_out(overkill: float) -> void:
	if is_heli() or is_auto() or base() in ["supply", "uav", "ugv", "attack_heli", "lift_heli", "boat"]:
		return
	var n: int = int(vdef.get("crew", {"tank": 3, "afv": 3, "car": 2, "spaa": 2}.get(base(), 2)))
	var p_live := 0.2 if overkill > max_hp * 0.35 else 0.6
	var sq: Squad = null
	for i in n:
		if world.rng.randf() > p_live:
			continue
		if sq == null:
			sq = world.new_squad(team, owner_peer, "crew" if team == 0 else "r_crew")
		var off := Defs.dir_of(rotation.y + PI * 0.5) * (1.7 if i % 2 == 0 else -1.7) + Defs.dir_of(rotation.y) * (i - 1) * 1.3
		var sp := world.nav.nearest_walkable(position + off)
		var s: Soldier = world.spawn("soldier", {"utype": "crewman" if team == 0 else "r_crewman", "team": team, "owner": owner_peer, "pos": sp,
			"yaw": rotation.y, "squad": sq.sid, "name": world.rules.random_name(team)})
		sq.add(s)
		s.hp = s.max_hp * world.rng.randf_range(0.35, 0.85)  # burnt, cut, concussed
	if sq == null:
		world.stat("crew_lost")
		return
	sq.order_pos = position
	sq.bt_cd["refund"] = int(float(vdef.get("cost", 0)) * 0.12 * sq.members.size() / maxf(1.0, n))
	sq.bt_cd["crew_n"] = sq.order_n
	(sq.members[0] as Soldier).say("Bail out! Bail out!" if team == 0 else "Out! Get out, it's burning!", true)
	if not is_auto():
		world.send_msg(team, "alert", "%s crew bailed out - %d of %d made it." % [display_name(), sq.members.size(), n], position)
	world.stat("crew_bailout")
	Tactics.crew_tick(sq)


## How a blast moves this kind of vehicle: [shove (m/s per unit of blast),
## launch speed range, throw speed range, chance of landing on its side or roof].
func _toss_class() -> Array:
	match weight():
		2:
			return [0.3, Vector2(0.8, 2.2), Vector2(0.2, 0.8), 0.0]
		1:
			return [0.9, Vector2(1.5, 4.5), Vector2(0.5, 2.5), 0.15]
	return [2.2, Vector2(3.0, 9.0), Vector2(2.0, 6.0), 0.45]


## Where the wreck ends up and how it gets there: [pos, yaw, tilt (pitch, roll),
## launch velocity, spin]. Killed by a blast it's thrown away from it - a pickup
## can land on its side or its roof; killed otherwise it just stops.
func _toss_plan(p: Vector3, y: float) -> Array:
	var rng := world.rng
	if _last_blast.is_empty() or world.time - float(_last_blast[2]) > 0.6:
		return [p, y, Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.04, 0.04)), Vector3.ZERO, Vector3.ZERO]
	var cls := _toss_class()
	var bp: Vector3 = _last_blast[0]
	var bsize: float = _last_blast[1]
	var away := Defs.flat(p - bp)
	var dist := away.length()
	away = away.normalized() if dist > 0.1 else Defs.dir_of(rng.randf() * TAU)
	var pw := clampf(bsize * (1.0 - dist / (5.0 + bsize * 3.0)) / 2.6, 0.12, 1.0)
	var up: float = lerpf((cls[1] as Vector2).x, (cls[1] as Vector2).y, pw)
	var out: float = lerpf((cls[2] as Vector2).x, (cls[2] as Vector2).y, pw)
	var t_air := 2.0 * up / 19.6
	var dest := p + away * out * t_air
	if not Defs.in_map(dest, 4.0) or not world.nav.walkable(dest):
		dest = p
	var pitch := rng.randf_range(-0.06, 0.06)
	var roll := rng.randf_range(-0.07, 0.07)
	var r := rng.randf()
	var flip := float(cls[3]) * pw
	if r < flip:
		roll = PI
	elif r < flip * 2.0:
		roll = PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
	var dyaw := rng.randf_range(-1.0, 1.0) * pw
	var axis := away.cross(Vector3.UP).normalized()
	var spin := -axis * (absf(roll) + 0.6) / maxf(t_air, 0.35) + Vector3.UP * dyaw / maxf(t_air, 0.35)
	return [dest, y + dyaw, Vector2(pitch, roll), away * out + Vector3.UP * up, spin]


## A blast close by rocks the hull on its suspension.
func blast_jolt(p: Vector3, bsize: float) -> void:
	var away := Defs.flat(position - p)
	var dist := away.length()
	var pw := bsize * clampf(1.0 - dist / (5.0 + bsize * 5.0), 0.0, 1.0) * (0.45 if weight() >= 2 else 1.0)
	if pw <= 0.0:
		return
	away = away.normalized() if dist > 0.1 else Vector3.FORWARD
	var fwd := Defs.dir_of(rotation.y)
	var side := fwd.cross(Vector3.UP)
	_sus_v += Vector3(-away.dot(fwd), -away.dot(side), 0.6) * pw * 1.6


## A gun on the turret fired (view): the turret jolts back on its ring, `k`
## metres, and settles.
func gun_kick(k: float) -> void:
	if turret:
		_gun_kick = minf(_gun_kick + k, 0.32)


## Incoming rounds rock the hull; heavy armour resists the same impact.
func impact_react(direction: Vector3, strength: float) -> void:
	if is_air() or is_boat():
		return
	var local := global_basis.inverse() * direction.normalized()
	var resistance := 0.35 if weight() >= 2 else 1.0
	impact_response.kick(Vector3(local.z, -local.x, 0.0) * strength * resistance * 2.0)


## A mounted machine gun or autocannon fired a round (view): the gun runs back
## `k` metres on its cradle and its muzzle jumps; the cradle's buffer runs it
## out again before the next round. Without a cradle of its own an autocannon
## still jolts its turret, as before.
func mg_kick(k: float) -> bool:
	if _vm == null or _vm.mg_mounts.is_empty():
		return false
	_mg_recoil = minf(_mg_recoil + k, k * 2.4)
	_mg_climb = minf(_mg_climb + k * randf_range(0.15, 0.6), 0.045)
	_gunner_fire = 0.0
	_mg_heat = minf(_mg_heat + k * 3.0, 2.0)
	return true


## Where the crew are laying their guns (view): on the target, as the host
## knows it or sends it to a client. INF with nothing to shoot at.
func aim_point() -> Vector3:
	if srv:
		return target.center_point() if _target_ok() else Vector3.INF
	return position + aim_offset if aim_offset.is_finite() else Vector3.INF


## Where the machine gun's receiver is right now (view), for the brass it
## throws out: its cradle's trunnion. INF without one.
func breech_world() -> Vector3:
	if _vm == null or _vm.mg_mounts.is_empty() or model == null or not model.is_visible_in_tree():
		return Vector3.INF
	return _vm.mg_mounts[0].global_position


## The crew lay the machine gun (view): its cradle elevates to what the
## vehicle is shooting at - a pintle or door gun on no turret also swings to
## it, within its arc - at a gunner's or a remote station's pace, easing
## into the lay and settling, and goes back to its rest with nothing to
## shoot. AA guns climb steeply; a helicopter's guns depress well down. Each
## round's recoil and muzzle jump ride on top.
func _lay_guns(dt: float) -> void:
	var mounts: Array[Node3D] = _vm.mg_mounts
	if _mg_lay.size() != mounts.size():
		_mg_lay.resize(mounts.size())
		_mg_rate.resize(mounts.size())
		for i in mounts.size():
			_mg_lay[i] = Vector2(_vm.mg_stow[i], _vm.mg_rests[i].basis.get_euler().x)
	var aim := aim_point()
	var w: Dictionary = Defs.WEAPONS.get(String(vdef.mg), {})
	var high := 1.3 if w.get("aa", false) else 0.85
	var low := -1.1 if is_air() else -0.3
	if String(vdef.mg) == "coax":
		# (laid with the main gun, within its mantlet's travel)
		high = 0.31
		low = -0.16
	var arc := _vm.mg_arc if _vm.mg_free else 0.0
	if _mg_recoil > 0.0 or _mg_climb > 0.0:
		_mg_recoil = maxf(0.0, _mg_recoil * exp(-dt * 26.0) - dt * 0.004)
		_mg_climb = maxf(0.0, _mg_climb * exp(-dt * 9.0) - dt * 0.002)
	for i in mounts.size():
		var mount := mounts[i]
		var rest: Transform3D = _vm.mg_rests[i]
		var want := Vector2(_vm.mg_stow[i], rest.basis.get_euler().x)
		if aim.is_finite():
			var frame := (mount.get_parent() as Node3D).global_basis.orthonormalized()
			var local := frame.inverse() * (aim - mount.global_position)
			# a gun in a side door swings out of its own side, never back
			# across the cabin (positive yaw turns it to the left)
			if _vm.mg_free:
				var side := signf(rest.origin.x) if absf(rest.origin.x) > 0.3 else 0.0
				want.x = clampf(atan2(-local.x, -local.z), -arc if side >= 0.0 else -0.15, arc if side <= 0.0 else 0.15)
			want.y = clampf(atan2(local.y, Vector2(local.x, local.z).length()), low, high)
		var lay := _mg_lay[i]
		var rate := _mg_rate[i]
		var yaw := VehicleMotion.slew(lay.x, rate.x, want.x, 1.5, 7.0, dt, false)
		var pitch := VehicleMotion.slew(lay.y, rate.y, want.y, 1.1, 6.0, dt, false)
		_mg_lay[i] = Vector2(yaw.x, pitch.x)
		_mg_rate[i] = Vector2(yaw.y, pitch.y)
		var pose := Basis.from_euler(Vector3(pitch.x + _mg_climb, yaw.x, 0.0))
		var xf := Transform3D(pose, rest.origin + pose.z * _mg_recoil)
		if mount.transform != xf:
			mount.transform = xf
	if not _gunners.is_empty():
		_pose_gunners(dt)
	if _mg_heat > 0.02:
		_barrel_smoke(dt)


## A barrel hot from a burst smokes (view): once the firing stops, thin
## wisps of burnt propellant and oil curl up off the muzzle and drift away on
## the wind for a few seconds, thicker after a long burst and from a cannon.
func _barrel_smoke(dt: float) -> void:
	_mg_heat *= exp(-dt / 4.5)
	_smoke_t -= dt
	if _gunner_fire < 0.18 or _smoke_t > 0.0 or _vm.mg_tip == null or world.fx == null or world.fx.gunfx == null:
		return
	var heat := minf(_mg_heat, 1.5)
	_smoke_t = lerpf(0.42, 0.1, heat / 1.5)
	var camera := get_viewport().get_camera_3d()
	var muzzle := _vm.mg_tip.global_position
	if camera == null or camera.global_position.distance_to(muzzle) > 140.0 or randf() > Settings.fx_mult():
		return
	var axis := -_vm.mg_tip.global_basis.z
	var size := clampf(_mg_heat * 0.5, 0.25, 1.0)
	var at := muzzle - axis * randf_range(0.0, 0.25) + GunFx._jit(0.02)
	var col := Color(GunFx.SMOKE.r, GunFx.SMOKE.g, GunFx.SMOKE.b, 0.07 + 0.12 * minf(heat, 1.0))
	world.fx.gunfx.puff(at, Vector3(0, randf_range(0.25, 0.45), 0) + GunFx._jit(0.06), 0.015 * size + 0.01, (0.1 + 0.16 * size) * randf_range(0.8, 1.25), randf_range(1.6, 2.6), col, 1.6, 0.35, 0.0, 1.0)


## The crew on the crew-served guns (view): a man of the vehicle's side, in
## its kit, on each gun with grips - a technical's DShK, a Humvee's .50 in its
## turret, a door gun, a boat's bow gun - his hands on the grips wherever it's
## laid, standing behind it (kneeling at a boat's bow or crouched in a
## helicopter's door) and turning with it, his shoulders working when it fires.
## (Each is made the first time the vehicle comes near enough to see him, so
## one never seen costs nothing.)
func _build_gunners() -> void:
	_gunners.clear()
	if team < 0 or _vm.mg_mounts.is_empty() or _vm.gunner_seated:
		return
	var any := false
	for i in _vm.mg_mounts.size():
		var hands: Array = _vm.mg_hands[i]
		_gunners.append(true if hands.size() >= 2 else (null as Variant))
		any = any or hands.size() >= 2
	if not any:
		_gunners.clear()


func _make_gunner(i: int) -> SoldierModel:
	var g := SoldierModel.new()
	g.host_world = world
	model.add_child(g)
	g.build("rifleman" if team == 0 else "fighter", team, eid * 13 + i)
	g.crew = true
	_gunners[i] = g
	return g


func _pose_gunners(dt: float) -> void:
	_gunner_fire += dt
	# Close ones are posed every frame, distant ones every few; far off the
	# gun reads on its own and the man is left out.
	_gunner_dt += dt
	var camera := get_viewport().get_camera_3d()
	var cd := camera.global_position.distance_to(global_position) if camera else 0.0
	var shown := cd < 260.0
	for i in _gunners.size():
		var g: Variant = _gunners[i]
		if g is bool and shown:
			_make_gunner(i)
			_gunner_skip = 99  # (posed at once: never seen standing at the model's origin)
		elif g is SoldierModel and is_instance_valid(g) and (g as Node3D).visible != shown:
			(g as Node3D).visible = shown
	if not shown:
		return
	_gunner_skip += 1
	if _gunner_skip < (1 if cd < 60.0 else (2 if cd < 120.0 else 4)):
		return
	_gunner_skip = 0
	dt = _gunner_dt
	_gunner_dt = 0.0
	var low := is_heli() or is_boat()
	var posture: int = Soldier.Post.CROUCH if low else Soldier.Post.STAND
	var act: int = Soldier.Act.SHOOT if _gunner_fire < 0.6 else Soldier.Act.IDLE
	for i in _gunners.size():
		if not _gunners[i] is SoldierModel:
			continue
		var g: SoldierModel = _gunners[i]
		if not is_instance_valid(g):
			continue
		var mount: Node3D = _vm.mg_mounts[i]
		var hands: Array = _vm.mg_hands[i]
		var xf := mount.global_transform
		var right: Vector3 = xf * (hands[0] as Vector3)
		var left: Vector3 = xf * (hands[1] as Vector3)
		var fwd := Defs.flat(-xf.basis.z)
		if fwd.length_squared() < 0.0001:
			continue
		fwd = fwd.normalized()
		var mid := (right + left) * 0.5
		# behind the grips at arm's length, the grips at his chest standing
		# (lower, kneeling or crouched), feet on whatever he stands on
		var feet := mid - fwd * (0.42 if not low else 0.38) - Vector3(0, GUNNER_CHEST if not low else 0.78, 0)
		if i == 0 and not _vm.gunner_floor.is_empty():
			feet = _gunner_feet(_vm.gunner_floor, mid, fwd)
		g.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), feet)
		g.crew_r = right
		g.crew_l = left
		g.pose(dt, Soldier.Life.ALIVE, posture, act, 0.0, false, act == Soldier.Act.SHOOT)


## Where a standing gunner's feet go on the floor his builder gave him
## (VehicleModels.gunner_floor): in a hatch, on its one spot; in a bed, behind
## the grips at arm's length (`mid` their middle, `fwd` the gun's flat
## heading, both world), kept on the floor. Where the floor runs out behind
## the grips - the gun swung back over his spot - he steps round the receiver
## to its side instead of standing in front of the muzzle.
func _gunner_feet(st: Dictionary, mid: Vector3, fwd: Vector3) -> Vector3:
	var on: Node3D = st.on
	var xf := on.global_transform
	var area: Rect2 = st.area
	var y: float = st.y
	if area.size == Vector2.ZERO:
		return xf * Vector3(area.position.x, y, area.position.y)
	var grips := xf.affine_inverse() * mid
	var f3 := xf.basis.inverse() * fwd
	var f := Vector2(f3.x, f3.z)
	if f.length_squared() < 0.0001:
		return xf * Vector3(area.get_center().x, y, area.get_center().y)
	var at := gunner_spot(area, Vector2(grips.x, grips.z), f.normalized())
	return xf * Vector3(at.x, y, at.y)


## Where on the floor `area` a standing gunner goes, in its x and z: behind
## the grips `g` at arm's length along the gun's heading `f`, kept on the
## floor - or, where the floor runs out behind them, beside the receiver on
## the roomier side, out of the gun's line.
static func gunner_spot(area: Rect2, g: Vector2, f: Vector2) -> Vector2:
	var at := (g - f * GUNNER_REACH).clamp(area.position, area.end)
	if (at - g).dot(f) > -GUNNER_REACH * 0.6:
		var side := Vector2(-f.y, f.x)
		var room := (area.get_center() - g).dot(side)
		at = (g - f * 0.12 + side * (0.45 if room >= 0.0 else -0.45)).clamp(area.position, area.end)
	return at


## The main gun's kick rocks the hull back from the shot.
func recoil(dir: Vector3) -> void:
	_cradle_age = 0.0
	# (the blast throws the snow off the barrel, and it's too hot to hold more a while)
	_barrel_hot = 1.0
	_barrel_snow = 0.0
	var fwd := Defs.dir_of(rotation.y)
	var side := fwd.cross(Vector3.UP)
	var k := 0.9 if weight() >= 2 else 0.5
	_sus_v += Vector3(dir.dot(fwd), dir.dot(side), 0.0) * k


## Hull on springs: it squats when it pulls away, dips its nose when it stops,
## leans out of turns, pitches over trenches and craters and rocks back to level.
func _suspension(dt: float, on_ground: bool) -> void:
	if dt <= 0.0:
		return
	var fwd := Defs.dir_of(rotation.y)
	var side := fwd.cross(Vector3.UP)
	var vel := Defs.flat(position - _last_pos) / dt
	if vel.length() > 30.0:
		vel = Vector3.ZERO  # a snap correction, not driving
	_vel_s = _vel_s.lerp(vel, 1.0 - exp(-dt * 6.0))
	var acc := (_vel_s - _vel_prev) / dt
	_vel_prev = _vel_s
	var heavy := weight() >= 2 or (weight() == 1 and is_tracked())
	var kp := 0.011 if heavy else 0.02
	var tgt := Vector3(clampf(acc.dot(fwd) * kp, -0.08, 0.08), clampf(acc.dot(side) * kp * 0.9, -0.07, 0.07), 0.0)
	if on_ground:
		var hs := _hull_size()
		var hf := _ground_h(position + fwd * hs.z * 0.38)
		var hr := _ground_h(position - fwd * hs.z * 0.38)
		tgt.x += atan2(hf - hr, hs.z * 0.76)
		var hl := _ground_h(position - side * hs.x * 0.4)
		var hh := _ground_h(position + side * hs.x * 0.4)
		tgt.y += atan2(hh - hl, hs.x * 0.8)
		tgt.z += (hf + hr) * 0.5
	var spring := 55.0 if heavy else 80.0
	var damp := 8.0 if heavy else 6.5
	_sus_v += ((tgt - _sus) * spring - _sus_v * damp) * dt
	_sus += _sus_v * dt
	_sus = Vector3(clampf(_sus.x, -0.5, 0.5), clampf(_sus.y, -0.5, 0.5), clampf(_sus.z, -0.6, 0.5))
	var rumble := 0.0
	if on_ground and _vel_s.length() > 1.0:
		var tt := Time.get_ticks_msec() / 1000.0
		rumble = (sin(tt * 31.0 + eid) * 0.5 + sin(tt * 47.0) * 0.5) * (0.004 if heavy else 0.006) * minf(_vel_s.length() / 6.0, 1.0)
	var hit := impact_response.step(dt, 9.0 if heavy else 12.0)
	var sus := Transform3D(Basis.from_euler(Vector3(_sus.x + rumble + hit.x, 0.0, _sus.y + rumble * 0.6 + hit.y)), Vector3(0, _sus.z, 0))
	var pose := draw_offset() * sus
	if model.transform != pose:
		model.transform = pose


## How far the ground drops under a point: into a trench, or a crater.
func _ground_h(p: Vector3) -> float:
	if world.water and world.water.on_deck(p):
		return 0.06
	if world.in_trench(p):
		return world.terrain.landform.height(p) - position.y + (-0.3 if is_tracked() else -0.55)
	var base_h := world.terrain.landform.height(p)
	return base_h - position.y + (world.terrain.deform_at(p) - base_h) * 0.85


# --- attack helicopter ------------------------------------------------------------------

const GS_ALT := 14.0
var gs_dest := Vector3.INF
var gs_orbit := 0.0
var rocket_t := 6.0


## Flies straight to its orders, then circles whatever it is fighting at
## 60-75 m, nose on the target: chain gun bursts and rocket salvos.
func _gunship_tick(dt: float) -> void:
	scan_t -= dt
	rocket_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.4
		_scan()
		HeliRadar.sweep(self)  # (the fire-control radar, on the gunships that carry one)
	var want := Vector3(position.x, GS_ALT, position.z)
	var has_t := _target_ok()
	if has_t:
		var tp := target.position
		var to := Defs.flat(position - tp)
		var ang := atan2(to.z, to.x) + dt * 0.22
		var rad := clampf(to.length(), 60.0, 75.0)
		want = tp + Vector3(cos(ang), 0.0, sin(ang)) * rad
		if gs_dest != Vector3.INF and Defs.flat(tp - gs_dest).length() > 110.0:
			want = gs_dest
	elif gs_dest != Vector3.INF:
		want = gs_dest
	want.y = world.ground_y(want) + (GS_ALT if hp > max_hp * 0.25 else GS_ALT * 0.7)
	# On the way there she flies nose first; near the firing position the
	# pilot swings the nose onto the target and holds it there, side-stepping.
	var face := INF
	if has_t and Defs.flat(want - position).length() < 30.0:
		face = Defs.yaw_of(Defs.flat(target.position - position))
	_fly_to(want, dt, face)
	_turret_tick(dt)
	_fire_tick()
	_ripple_tick()
	if has_t and rocket_t <= 0.0 and _aim_err() < 0.35 and may_engage(target):
		var dist := Defs.flat(target.position - position).length()
		var worth := target is Vehicle or target is Structure
		if target is Soldier:
			var n := 0
			for o in world.soldiers_near(target.position, 6.0):
				if o.team == target.team and o.life == Soldier.Life.ALIVE:
					n += 1
			worth = n >= 3
		if worth and dist < 100.0 and int(vdef.get("rockets", 4)) > 0:
			rocket_t = 9.0
			_rocket_salvo()


## A salvo of rockets ripples off the pods, left and right in turn a tenth of a
## second or so apart, as the pilot holds the trigger: not all at once. Where
## each goes is settled as the salvo starts (the same draws as ever), so a
## target that dies part way through still gets the rest of it.
const RIPPLE := 0.12
var _ripple: Array = []  # [when, which pod side (+1/-1), aim point] rockets still to leave


## `at`: where a pilot laid them (the nose's line on the ground), else the target.
func _rocket_salvo(at := Vector3.INF) -> void:
	for i in int(vdef.get("rockets", 4)):
		var aim: Vector3 = (at if at.is_finite() else target.center_point()) + Vector3(world.rng.randf_range(-2.5, 2.5), 0, world.rng.randf_range(-2.5, 2.5))
		_ripple.append([world.time + i * RIPPLE, 1.0 if i % 2 == 0 else -1.0, aim])
	_ripple_tick()


## (host) Fires the rockets of a salvo whose time has come.
func _ripple_tick() -> void:
	while not _ripple.is_empty() and world.time >= float(_ripple[0][0]) - 0.001:
		var r: Array = _ripple.pop_front()
		var fwd := Defs.dir_of(rotation.y)
		var side := fwd.cross(Vector3.UP)
		var from := position + Vector3(0, 1.2, 0) + side * float(r[1]) * 1.1 + fwd * 1.0
		var v := ((r[2] as Vector3) - from).normalized() * 75.0
		world.spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": team, "pos": from, "vel": v, "thrower": eid})
		world.fx_event([Fx.LAUNCH, from, v.normalized()])
		last_fire_t = world.time


# --- helicopters ------------------------------------------------------------------------

func _heli_tick(dt: float) -> void:
	var home := heli_home if heli_home and not heli_home.gone and heli_home.team == team else null
	match heli_phase:
		0:  # waiting on the pad, then pick the FOB that needs supply most
			_fly_to(Vector3(position.x, _flight_ground(position), position.z), dt)
			heli_t -= dt
			_spool(dt, false)
			if heli_t > 0.0:
				return
			heli_dest = null
			var low := 1e9
			for f in world.rules.fobs(team):
				var need: float = f.supply + Defs.flat(f.position - position).length() * 0.5
				if need < low:
					low = need
					heli_dest = f
			if heli_dest == null:
				heli_t = 5.0
				return
			heli_phase = 1
		1, 4:  # lift off into the hover
			if _lift_off(dt):
				heli_phase += 1
		2, 5:  # climb out, cruise, and down the approach into a hover over the pad
			var goal: Vector3
			if heli_phase == 2:
				if heli_dest == null or heli_dest.gone or heli_dest.team != team:
					heli_phase = 5
					return
				goal = heli_dest.position + Vector3(9.0, 0, 0)
			else:
				goal = home.position if home else world.rules.depots[team].position + Vector3(0, 0, -12)
			if _fly_to(_hover_over(goal), dt):
				_flight_hold = Vector3(goal.x, _flight_ground(goal), goal.z)
				heli_phase += 1
		3, 6:  # land
			_flight_hold.y = _flight_ground(_flight_hold)
			if _fly_to(_flight_hold, dt):
				if heli_phase == 3:
					heli_t = 3.0
					heli_phase = 7
				else:
					heli_phase = 0
					heli_t = 12.0
		7:  # unloading
			_flight_hold.y = _flight_ground(_flight_hold)
			_fly_to(_flight_hold, dt)
			_spool(dt, true)
			heli_t -= dt
			if heli_t <= 0.0:
				if heli_dest and not heli_dest.gone and heli_dest.team == team:
					var load_v := int(vdef.get("load", 80))
					heli_dest.supply += load_v
					heli_dest.net_dirty = true
					world.fx_event([Fx.DELIVER, heli_dest.position + Vector3(0, 4, 0), load_v, team])
					world.stat("heli_delivered")
					world.rules.note_income(team, load_v)
				heli_phase = 4


# --- trucks ---------------------------------------------------------------------------

func _truck_tick(dt: float) -> void:
	if route_i >= route.size():
		if not returning:
			world.rules.truck_arrived(self)
			returning = true
			if _road_home.is_empty():
				route.reverse()
			else:
				route = _road_home
				_road_home = PackedVector3Array()
			route_i = 1
			speed = 0.0
			return
		world.rules.truck_home(self)
		return
	if _road_blocked():
		blocked_t += dt
		speed = 0.0
		velocity = Vector3.ZERO
		if blocked_t > 5.0:
			world.rules.truck_blocked(self)
		return
	blocked_t = 0.0
	if _unstick_t > 0.0:
		# backing off what it's hung up on before it sets off again
		_unstick_t -= dt
		speed = move_toward(speed, -2.6, 8.0 * dt)
		yaw_rate = move_toward(yaw_rate, 0.0, 2.0 * dt)
		_move_by(Defs.dir_of(rotation.y) * speed, dt)
		return
	_truck_watch(dt)
	route_i = _follow(route, route_i, dt, float(vdef.speed))


## The lorry's watchdog. Its road was laid when the FOB went up; since then a
## wreck may lie across it, a building may stand on it, or the driver may
## have got himself wedged at a corner. It never looked again: it sat there
## with its engine running, and the FOB starved. Getting nowhere for a few
## seconds, the driver backs off and finds his own way round to where the
## road was taking him.
func _truck_watch(dt: float) -> void:
	var circling := _no_progress(route_i, route[mini(route_i, route.size() - 1)], dt)
	if not circling:
		if Defs.flat(position - _stuck_p).length() > 1.5:
			_stuck_p = position
			_stuck_t = 0.0
			return
		_stuck_t += dt
		if _stuck_t < 4.0:
			return
	_stuck_t = 0.0
	_stuck_p = position
	if Defs.flat(route[route.size() - 1] - position).length() < _hull_size().z * 0.5 + 2.5:
		# pulled up against the FOB (or the depot) it was making for, the
		# spot at the end of its road a cab's length further in: it's there
		route_i = route.size()
		world.stat("truck_pulled_up")
		return
	world.stat("truck_unstick")
	_note_stuck()
	_unstick_t = 1.2
	if not _reroute_truck():
		# no way through at all (a wreck across a lane between walls): the
		# side hears its road is cut, and the driver keeps trying
		world.rules.truck_blocked(self)


## Shunting to and fro (a three-point turn that never comes out, backing off
## and driving back into the same corner) moves it more than the watchdogs
## look for, and they never fired: a lorry spent three minutes at a FOB's
## Hesco wall like that. What it isn't doing is getting nearer the end of the
## leg it's on: ten seconds of that and it's stuck, however much it moves.
const CIRCLING_T := 10.0

func _no_progress(i: int, nxt: Vector3, dt: float) -> bool:
	var d := Defs.flat(nxt - position).length()
	if i != _prog_i or d < _prog_d - 1.0:
		_prog_i = i
		_prog_d = d
		_prog_t = 0.0
		return false
	# (only while it's under way: one waiting - for a gun to stow, a column
	# to close up - is the other watchdogs' business)
	if absf(speed) > 0.5:
		_prog_t += dt
	if _prog_t < CIRCLING_T:
		return false
	_prog_t = 0.0
	_prog_d = d
	world.stat("veh_circling")
	return true


func _reroute_truck() -> bool:
	var goal := route[route.size() - 1]
	var path_v := world.nav.find_path(position, goal, true)
	if path_v.is_empty():
		return false
	if not returning and _road_home.is_empty():
		_road_home = route.duplicate()
		_road_home.reverse()
	var fresh := PackedVector3Array([Defs.flat(position)])
	fresh.append_array(path_v)
	route = fresh
	route_i = 1
	world.stat("truck_reroute")
	return true


func _road_blocked() -> bool:
	if route.size() < 2:
		return false
	# down the road, not out of the windscreen (it may be swinging round to
	# turn back), and not among its own base's buildings at either end
	var nxt := route[clampi(route_i, 0, route.size() - 1)]
	if Defs.flat(route[route.size() - 1] - position).length() < 14.0 or Defs.flat(route[0] - position).length() < 14.0:
		return false
	var dir := Defs.flat(nxt - position)
	var ahead := position + (dir.normalized() if dir.length() > 0.5 else Defs.dir_of(rotation.y)) * 4.0
	for st in world.structures_near(ahead, 3.0):
		if st.team < 0 or st.gone or st.team == team:
			continue  # (its own side's buildings by the road don't stop it: the enemy's roadblocks do)
		if st.skind in [StructureKind.TANK_TRAP, StructureKind.CONCRETE_WALL, StructureKind.HESCO, StructureKind.AMMO_CACHE, StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.MEDIC_TENT] and Defs.flat(st.position - ahead).length() < st.radius + 1.5:
			return true
	for v in world.vehicles_near(ahead, 3.0):
		if v != self and v.team != team:
			return true
	return false


# --- a player at the controls ------------------------------------------------------------

## Where she's drawn against where she "is": between the last two ticks on
## whichever computer moves her (the host; her pilot's own), and there with
## what's left of the host's last correction still being eased out.
func draw_offset() -> Transform3D:
	if pilot_local:
		return ip_offset() * Transform3D(Basis.IDENTITY, basis.inverse() * _pred_off)
	return ip_offset() if srv else Transform3D.IDENTITY


## The way the gun points with a player laying it: the turret's bearing, at
## the height his sight is laid (as far as the mounting lets it follow).
func pilot_aim_dir() -> Vector3:
	var lo := -0.16
	var hi := 0.31
	if is_air():
		lo = -1.2
		hi = 0.25
	elif base() == "spaa" or not bool(vdef.get("cannon", false)):
		hi = 1.1
	var pitch := clampf(pilot_pitch, lo, hi)
	return Basis(Vector3.UP, rotation.y + turret_yaw) * Vector3(0.0, sin(pitch), -cos(pitch))


## One tick with a player at the controls (the host): fly the ticks of his
## that have arrived, then whatever his triggers ask of the weapons.
##
## Each of his ticks is flown once, exactly as his own computer flew it, so
## the two agree on where she is. They don't arrive one a tick: the line and
## his frame rate bunch them. None waiting, she holds where she is for the
## moment; several, and the host flies up to three to catch up - but never,
## over time, more than one a tick (`_pilot_bank`), so nobody drives faster
## by sending more. Nothing heard for half a second and the hands come off:
## she's flown on with the controls let go.
const PILOT_CATCH_UP := 3
const PILOT_BANK := 20.0

func _pilot_tick(dt: float) -> void:
	rocket_t -= dt
	target = null
	forced_target = null
	_pilot_bank = minf(_pilot_bank + 1.0, PILOT_BANK)
	var flown := 0
	while not pilot_queue.is_empty() and _pilot_bank >= 1.0 and flown < PILOT_CATCH_UP:
		pilot_in = pilot_queue.pop_front()
		_pilot_bank -= 1.0
		flown += 1
		_pilot_move(pilot_in, dt)
	if flown > 0:
		_pilot_starve = 0.0
	else:
		_pilot_starve += dt
		if _pilot_starve > 0.5:
			if pilot_in.buttons != PilotInput.HOVER or pilot_in.throttle != 0.0 or pilot_in.steer != 0.0 or pilot_in.strafe != 0.0 or pilot_in.lift != 0.0:
				pilot_in = pilot_in.copy()
				pilot_in.throttle = 0.0
				pilot_in.steer = 0.0
				pilot_in.strafe = 0.0
				pilot_in.lift = 0.0
				pilot_in.buttons = PilotInput.HOVER
			_pilot_move(pilot_in, dt)
	if not is_air() and not is_boat():
		if vdef.has("art"):
			_arty_tick(dt)
		if vdef.has("service"):
			_service_tick(dt)
	_pilot_fire(pilot_in)
	_ripple_tick()  # (a salvo she let go still ripples off the pods)
	world.pilot.flown(self)


## One of his ticks, flown: she moves as his hands have her, and meets what
## only the host knows is in the way.
func _pilot_move(inp: PilotInput, dt: float) -> void:
	var hull_yaw := rotation.y
	var before := position
	PilotDrive.step(self, inp, dt)
	if is_air():
		_sling_tick(dt)
	elif not is_boat():
		var crushes := is_tracked() and not is_light()
		if before != position or hull_yaw != rotation.y:
			_settle_hull(before, hull_yaw, crushes)
		if not crushes:
			smash_t -= dt
			if smash_t <= 0.0:
				smash_t = 0.15
				_smash()


## What the sight is on: the first thing along the gun's line, out to
## `reach` - a wall, a hull, the ground, or an enemy soldier standing in it
## (men are no bodies a ray can strike: `Combat.man_on_line`). The gunner's
## sight is magnified, so a man far down the line is as easy to lay on as a
## near one. [where, what (an Entity or null)]
const PILOT_ASSIST := 0.6
const PILOT_SPREAD := 0.004

func _pilot_sight(from: Vector3, dir: Vector3, reach: float) -> Array:
	var end := from + dir * reach
	var what: Entity = null
	var r := world.combat.ray(from, end, get_exclude())
	if not r.is_empty():
		end = r.position
		what = world.combat.ent_of(r.get("collider"))
	var man: Array = world.combat.man_on_line(from, dir, from.distance_to(end), team, PILOT_ASSIST, PILOT_SPREAD)
	if not man.is_empty():
		what = man[1]
		end = what.center_point()
	return [end, what]


## The triggers. The guns keep their own rates of fire and reloads; what a
## player adds is the choice of when, and at what.
func _pilot_fire(inp: PilotInput) -> void:
	if inp.has(PilotInput.SMOKE):
		pop_smoke()
	var dir := pilot_aim_dir()
	var has_cannon := bool(vdef.get("cannon", false))
	var mg: String = vdef.get("mg", "")
	var gunship := base() == "attack_heli"
	if inp.has(PilotInput.FIRE):
		if vdef.has("art"):
			if _salvo <= 0 and world.time >= arty_t and fire_queue.is_empty():
				fire_queue.append(pilot_fall_of_shot())
				world.stat("pilot_arty")
		elif has_cannon:
			if cannon_t <= 0.0:
				var from := barrel_tip()
				# (the round bursts on what the sight is on, a man in the open
				# included, rather than flying on through him)
				_cannon_round(from, _pilot_sight(from, dir, 900.0)[0])
				cannon_t = cannon_interval()
				world.stat("pilot_cannon")
		elif mg != "":
			_pilot_mg(mg, dir)
	if inp.has(PilotInput.FIRE2):
		if gunship and int(vdef.get("rockets", 0)) > 0:
			if rocket_t <= 0.0:
				rocket_t = 9.0
				var nose := Defs.dir_of(rotation.y)
				var from := position + Vector3(0, 1.2, 0)
				# (rockets go where the nose points, and fall where that line meets the ground)
				var fall: Vector3 = _pilot_sight(from, (nose + Vector3(0, tan(flight_pitch) - 0.08, 0)).normalized(), 220.0)[0]
				_rocket_salvo(fall)
				world.stat("pilot_rockets")
		elif has_cannon and mg != "":
			_pilot_mg(mg, dir)
	if inp.has(PilotInput.MISSILE):
		_pilot_missile(dir)


## A machine gun laid by hand: the gunner has put the sight on the man
## himself, so a round goes where a crew's would if they'd laid it as well
## (`fire_bullet`'s odds are a crew's aim as well as the gun's spread), and
## out as far as his sight shows him men (`Vision.piloted_eyes`), the odds
## thinning with the range.
const PILOT_MG_ACC := 1.8

func _pilot_mg(mg: String, dir: Vector3) -> void:
	if mg_t > 0.0:
		return
	var w: Dictionary = Defs.WEAPONS[mg]
	var muzzle := weapon_muzzle("mg")
	var seen := _pilot_sight(muzzle, dir, float(w.range) * Vision.PILOT_REACH_MG)
	var hit: Entity = seen[1]
	if hit != null and (hit.gone or not hit.is_hostile_to(team)):
		hit = null
	if hit is Soldier:
		world.stat("pilot_mg_on_man")
	world.combat.fire_bullet(self, muzzle, seen[0], hit, w, PILOT_MG_ACC if hit is Soldier else 1.0)
	last_fire_t = world.time
	mg_t = float(w.interval)
	world.stat("pilot_mg")


## Where a self-propelled gun's round falls for the sight as it's laid: the
## higher the sight, the longer the range (between the piece's shortest and
## longest), on the turret's bearing.
func pilot_fall_of_shot() -> Vector3:
	var a: Dictionary = vdef.art
	var near := float(a.get("min", 40.0))
	var far := float(a.get("max", 230.0))
	var f := clampf(inverse_lerp(-0.16, 0.31, pilot_pitch), 0.0, 1.0)
	var p := position + Defs.dir_of(rotation.y + turret_yaw) * lerpf(near, far, f)
	return Vector3(p.x, 0.0, p.z)


## A guided missile needs something to guide on: the hostile vehicle (an
## aircraft, for a SAM), bunker or post nearest the sight line, close to it
## and in plain view.
func _pilot_missile(dir: Vector3) -> void:
	var from := turret_pos()
	var best: Entity = null
	var best_off := 0.09
	var sam := sam_left > 0 and world.time > sam_t
	var atgm := atgm_left > 0 and world.time > atgm_t
	if not sam and not atgm:
		return
	var reach := maxf(float(vdef.get("sam_range", 160.0)) if sam else 0.0, float(vdef.get("atgm_range", 125.0)) if atgm else 0.0)
	var marks: Array = world.units_near(position, reach)
	marks.append_array(world.structures_near(position, reach))
	for e: Entity in marks:
		if e == self or e.gone or not e.is_hostile_to(team) or not e.visible_to_team(team):
			continue
		var air := e is Vehicle and (e as Vehicle).is_air() or e is Drone
		var ok := false
		if air:
			ok = sam
		elif atgm:
			ok = e is Vehicle or (e is Structure and (e as Structure).skind in [StructureKind.BUNKER, StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.AT_POST, StructureKind.WATCHTOWER])
		if not ok:
			continue
		var to := e.center_point() - from
		var d := to.length()
		if d < 22.0 or d > float(vdef.get("sam_range", 160.0) if air else vdef.get("atgm_range", 125.0)):
			continue
		var off := dir.angle_to(to)
		if off < best_off:
			best_off = off
			best = e
	pilot_lock = best
	if best == null:
		return
	if best is Vehicle and (best as Vehicle).is_air() or best is Drone:
		_launch("sam", best)
		sam_left -= 1
		sam_t = world.time + float((vdef.sam as Array)[1])
	else:
		_launch("atgm", best)
		atgm_left -= 1
		atgm_t = world.time + float((vdef.atgm as Array)[1])
	world.stat("pilot_missile")


# --- replication -------------------------------------------------------------------------

func write_state(b: StreamPeerBuffer) -> void:
	put_v3(b, position)
	put_ang(b, rotation.y)
	put_ang(b, turret_yaw)
	b.put_u8(int(clampf(hp / maxf(1.0, max_hp), 0.0, 1.0) * 255.0))
	b.put_u8(flags)
	b.put_u8(vis_mask)
	b.put_8(team)
	b.put_u32(sling_eid)
	put_ang(b, flight_pitch)
	put_ang(b, flight_roll)
	# where the guns are laid, to the decimetre (what's shot at may be hidden
	# from a client, but the turret's bearing already gives that away)
	var aim := target.center_point() - position if _target_ok() else Vector3.INF
	if piloted:
		aim = pilot_aim_dir() * 200.0 + turret_pos() - position
	if aim.is_finite() and aim.length() < 3000.0:
		b.put_16(roundi(aim.x * 10.0))
		b.put_16(roundi(aim.y * 10.0))
		b.put_16(roundi(aim.z * 10.0))
	else:
		b.put_16(-32768)
		b.put_16(0)
		b.put_16(0)


func read_state(b: StreamPeerBuffer) -> void:
	net_pos = get_v3(b)
	net_yaw = get_ang(b)
	var laid := get_ang(b)
	if not pilot_local:
		turret_yaw = lerp_angle(turret_yaw, laid, 0.5)
	hp_frac = b.get_u8() / 255.0
	flags = b.get_u8()
	vis_mask = b.get_u8()
	team = b.get_8()
	sling_eid = b.get_u32()
	flight_pitch = wrapf(get_ang(b), -PI, PI)
	flight_roll = wrapf(get_ang(b), -PI, PI)
	var ax := b.get_16()
	var ay := b.get_16()
	var az := b.get_16()
	if pilot_local:
		# (his own gun is where his own computer has laid it)
		flight_pitch = flight.pitch if flight else flight_pitch
		flight_roll = flight.roll if flight else flight_roll
		aim_offset = pilot_aim_dir() * 200.0 + turret_pos() - position
		return
	aim_offset = Vector3(ax, ay, az) * 0.1 if ax != -32768 else Vector3.INF


func health_frac() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0) if srv else hp_frac


# --- view --------------------------------------------------------------------------------

func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("vehicles", _t0)


func _view_process(dt: float) -> void:
	if not world.has_view or model == null:
		return
	if pilot_local:
		_pred_off *= exp(-dt * 9.0)
	elif not srv:
		net_smooth(dt)
	var v := seen_by_local()
	if v != _vis:
		visible = v
		_vis = v
	_dress_shape()
	# Off the screen (or hidden in the fog), the gun's lay, the springs, the
	# wheels and the aerials go unseen: they're left where they were and
	# picked up again as she comes into view. A tank is a hundred-odd pieces
	# to move each time. (Where she is, her engine's sound, her dust and her
	# fire carry on regardless.)
	var shown := _vis and _on_screen()
	if turret and shown:
		var facing := turret.rotation
		facing.y = turret_yaw
		if turret.rotation != facing:
			turret.rotation = facing
		if _vm and _vm.gun_mount:
			var mount := _vm.gun_mount
			var cradle := turret.global_basis
			var direction := Defs.dir_of(rotation.y + turret_yaw)
			var aim := aim_point()
			if aim.is_finite():
				direction = aim - mount.global_position
			var local := cradle.inverse() * direction
			var pitch := clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.16, 0.31)
			# The cradle eases into a change of elevation and brakes as it settles.
			var pose := VehicleMotion.slew(mount.rotation.x - _cradle_rise, _barrel_pitch_rate, pitch, 0.9, 3.2, dt, false)
			_cradle_age = minf(0.95, _cradle_age + dt)
			_cradle_rise = deg_to_rad(2.6) * sin(_cradle_age * PI / 0.95) * exp(-1.6 * _cradle_age) if _cradle_age < 0.95 else 0.0
			mount.rotation.x = pose.x + _cradle_rise
			_barrel_pitch_rate = pose.y
		if _gun_kick > 0.0:
			_gun_kick = maxf(0.0, _gun_kick * exp(-dt * 7.0) - dt * 0.01)
			if _vm and _vm.gun_mount:
				var slide := _vm.gun_tip.get_parent() as Node3D
				slide.position.z = -_vm.gun_mount.position.z + _gun_kick
			else:
				if _turret_rest == Vector3.INF:
					_turret_rest = turret.position
				turret.position = _turret_rest + Basis(Vector3.UP, turret_yaw) * Vector3(0, 0, _gun_kick)
	if _vm and not _vm.mg_mounts.is_empty() and shown:
		_lay_guns(dt)
	if _vm and _vm.elev:
		# laid for indirect fire: the barrel (or the launcher) goes up
		var want_e := float(vdef.get("elev", 0.6)) if (flags & F_ELEV) != 0 else 0.0
		_elev_v = move_toward(_elev_v, want_e, dt * 0.5)
		var elevation := _vm.elev.rotation
		elevation.x = _elev_v
		if _vm.elev.rotation != elevation:
			_vm.elev.rotation = elevation
	if _vm and not _vm.turrets.is_empty() and shown:
		Warship.lay_turrets(self, _vm, _elev_v)
	if rotor:
		# flight rpm in the air and whenever the crew have her wound up on the
		# ground (about to lift, troops getting out); ground idle otherwise
		var want := 30.0 if (position.y - world.ground_y(position)) > 0.3 or (flags & (F_FIRE | F_SPOOL)) != 0 else 9.0
		if (flags & F_CRASH) != 0:
			want = 21.0  # (shot down: the rotor runs down as she falls)
		_rotor_spd = move_toward(_rotor_spd, want, dt * 12.0)
		if _rotor_snd:
			# the beat follows the rotor; pulling hard (a flare, a steep bank)
			# loads the blades and they slap louder
			var load_v := clampf(absf(flight_roll) * 1.1 + maxf(0.0, flight_pitch) * 1.4, 0.0, 0.45)
			var rpm := _rotor_spd / 30.0
			_rotor_snd.pitch_scale = (0.55 + 0.45 * rpm) * (1.0 + load_v * 0.08)
			_rotor_snd.volume_db = _rotor_vol + (rpm - 1.0) * 9.0 + load_v * 6.0
		rotor.rotation.y += dt * _rotor_spd
		var fast := _rotor_spd > 18.0
		if tail_rotor:
			tail_rotor.rotation.x += dt * _rotor_spd * 2.6
			# (the tail rotor's blades turn 2.6 times as fast: they blur with the main ones)
			if _tail_blur:
				_tail_blur.visible = fast
				_tail_blades.visible = not fast
		for i in _vm.rotors.size():
			var xr: Node3D = _vm.rotors[i]
			xr.rotation.y += dt * _rotor_spd * (-1.0 if i % 2 == 0 else 1.0)
			var xb := xr.get_node_or_null("Blur")
			if xb:
				xb.visible = fast
				var xbl := xr.get_node_or_null("Blades")
				if xbl:
					xbl.visible = not xb.visible
		if blur:
			blur.visible = fast
			blades.visible = not fast
	if not rotor and _vm and not _vm.rotors.is_empty():
		for i in _vm.rotors.size():
			(_vm.rotors[i] as Node3D).rotation.y += dt * 30.0 * (-1.0 if i % 2 == 0 else 1.0)
	if flight and model and dt > 0.0:
		_flight_view(dt)
	elif rotor and model and dt > 0.0:
		# Rotary drones keep their own orbit guidance and view treatment.
		var mv2 := position - _last_pos
		var fs := mv2.dot(Defs.dir_of(rotation.y)) / dt
		var ss := mv2.dot(Defs.dir_of(rotation.y).cross(Vector3.UP)) / dt
		model.rotation.x = lerpf(model.rotation.x, clampf(-fs * 0.012, -0.3, 0.3), 1.0 - exp(-dt * 3.0))
		model.rotation.z = lerpf(model.rotation.z, clampf(ss * 0.012, -0.3, 0.3), 1.0 - exp(-dt * 3.0))
	# The ground simulation puts the hull origin on the landform, even over a crater.
	# A helicopter carries that origin clear of the landscape on both peers.
	var on_ground := not rotor and not flight and not is_boat()
	if on_ground:
		var ground_height := world.terrain.landform.height(position) if world.terrain else world.ground_y(position)
		on_ground = position.y <= ground_height + 0.35
	if dust and dt > 0.0:
		var spd2 := Defs.flat(position - _last_pos).length() / dt
		var want_dust := on_ground and spd2 > 2.0 and position.y <= world.ground_y(position) + 0.35
		if want_dust != Vfx.is_emitting(dust):
			Vfx.set_dust(dust, want_dust)
	if is_boat() and model:
		_boat_view(dt)
	elif not rotor and not flight and model and shown:
		_suspension(dt, on_ground)
	if _vm and not _vm.belts.is_empty():
		# Use the drawn hull: the host can render several frames per simulation tick.
		var drawn := global_transform * draw_offset()
		var yaw := Defs.yaw_of(-drawn.basis.z)
		var dyaw := wrapf(yaw - _belt_yaw, -PI, PI)
		var delta_pos := drawn.origin - _belt_origin
		var forward := delta_pos.dot(Defs.dir_of(yaw - dyaw * 0.5))
		var distance := signf(forward) * Vector2(forward, delta_pos.y).length()
		var camera := get_viewport().get_camera_3d()
		var nearby := visible and (not camera or camera.global_position.distance_squared_to(drawn.origin) < 100.0 * 100.0)
		var continuous := on_ground and delta_pos.length_squared() < 4.0
		for belt in _vm.belts:
			var step: float = distance + dyaw * belt.position.x if continuous else 0.0
			if nearby or always_animate_tracks:
				belt.advance(step, world.ground_y)
			if nearby and continuous and world.terrain and world.fx and world.fx.vfx:
				belt.print_ground(world.fx.vfx, step)
			else:
				belt.printed_end = -1
			belt.stir_dust(step / dt if nearby and dt > 0.0 else 0.0)
		if _engine_sound and dt > 0.0:
			var travel := maxf(absf(distance), absf(dyaw * float(_vm.belts[0].position.x)))
			var belt_speed := travel / dt if continuous else 0.0
			_track_audio(dt, nearby and camera != null, belt_speed, signf(forward) * _sus.x)
		if engine_exhaust:
			burner.position = model.transform * _vm.engine_deck
			engine_exhaust.position = model.transform * _vm.engine_vent
			var running := nearby and continuous and absf(distance) > dt * 0.45 and health_frac() >= 0.4
			if Vfx.is_emitting(engine_exhaust) != running:
				Vfx.set_emitting(engine_exhaust, running)
		_belt_yaw = yaw
		_belt_origin = drawn.origin
	elif on_ground and not wheels.is_empty() and shown:
		var mv := position - _last_pos
		var fwd := Defs.dir_of(rotation.y)
		var spd := mv.dot(fwd)
		if spd != 0.0 and absf(spd) < 2.0:
			for w in wheels:
				w.rotation.x -= spd / 0.42
		_steer_wheels(dt, spd)
	if _vm and not _vm.antennas.is_empty() and dt > 0.0 and shown:
		var camera := get_viewport().get_camera_3d()
		var near := v and camera != null and camera.global_position.distance_squared_to(global_position) < 10000.0
		_vm.update_antennas((position - _last_pos) / dt, dt, near)
	_snow_view(dt, Defs.flat(position - _last_pos).length())
	_last_pos = position
	if burner:
		var hf := health_frac()
		var st := 0
		# (flames only while it's on fire: a hull that's badly hurt but not
		# burning pours smoke)
		if (flags & F_BURNING) != 0:
			st = 3
		elif hf < 0.4:
			st = 2
		elif (flags & F_TRACK) != 0 or hf < 0.6:
			st = 1
		if st != _burn_state:
			_burn_state = st
			world.fx.vfx.set_burning(burner, [0.0, 0.0, 0.0, 0.8][st], [0.0, 0.25, 0.6, 1.0][st])
	_sling_view()
	_rope_view(dt)


## (view) The camera's view this frame, shared by every vehicle (its planes
## face outwards), and how far outside it a hull still counts as in view (its
## gun and its shadow reach past its middle).
static var _view_planes: Array[Plane] = []
static var _view_frame := -1
const ON_SCREEN_MARGIN := 14.0


## (view) Whether she's in the camera's view, near enough.
func _on_screen() -> bool:
	var frame := Engine.get_process_frames()
	if frame != _view_frame:
		_view_frame = frame
		var camera := get_viewport().get_camera_3d()
		_view_planes.clear()
		if camera:
			_view_planes.assign(camera.get_frustum())
	var at := global_position
	for plane in _view_planes:
		if plane.distance_to(at) > ON_SCREEN_MARGIN:
			return false
	return true


## (view) The snow it carries, in the snow weather (Mats' snow_k). A fresh fall
## settles on a vehicle standing still as on everything else; one on the move
## is shaken and blown clear of most of it, faster the faster it goes, and a
## turret swinging round throws off what lay on it. A battle that opens in snow
## finds them dusted from a night parked, some more and some less. Each hull
## has its own drifts (a seed), and its engine deck stays warm and bare, the
## bare patch spreading the longer the engine runs. A vehicle on fire melts
## its snow off, and a gun that has fired is bare until its barrel cools.
const SNOW_SHED := 20.0  # (s for one at 5 m/s to shake off most of it)
const SNOW_KEPT := 0.25  # (what's left in the corners however far it drives)
const SNOW_BURN := 15.0  # (s for a fire to melt it all off)
const BARREL_COOL := 180.0  # (s a fired barrel stays too warm to hold snow)
const ENGINE_WARM := 240.0  # (s for an engine's warmth to spread through its deck)


func _snow_view(dt: float, moved: float) -> void:
	var cover: float = world.atmo.snow_cover if world.atmo else 0.0
	if cover <= 0.0 or dt <= 0.0 or model == null:
		return
	var own := float(absi(hash(eid)) % 997) / 997.0
	if _snow < 0.0:
		_snow = 0.5 + 0.4 * fmod(own * 7.31, 1.0)
		_snow_yaw = turret_yaw
		if _barrel_snow < 0.0:
			_barrel_snow = _snow
		# (its engine has been running a while before the battle opens)
		_engine_run = 30.0 + 60.0 * fmod(own * 3.17, 1.0)
	var swing := absf(wrapf(turret_yaw - _snow_yaw, -PI, PI)) / dt
	_snow_yaw = turret_yaw
	_snow = snow_carry(_snow, cover, moved / dt, swing, dt)
	if burner and float(burner.get_meta("fire", 0.0)) > 0.02:
		_snow = maxf(0.0, _snow - dt / SNOW_BURN)
	_barrel_hot = maxf(0.0, _barrel_hot - dt / BARREL_COOL)
	if _barrel_hot <= 0.0:
		_barrel_snow += dt * cover / Atmosphere.SNOW_IN
	_barrel_snow = clampf(_barrel_snow, 0.0, _snow)
	_engine_run += dt
	# (in steps, so a part's values change seldom: in the browser each new
	# value is a material of its own, so fewer steps and seeds there)
	var steps := 4.0 if Mats.per_material else 8.0
	var run := engine_spread(_engine_run)
	if Mats.per_material:
		run = floorf(run / 2.0) * 2.0
	var drawn := Vector3(roundf(_snow * steps) / steps, roundf(_barrel_snow * steps) / steps, run)
	if drawn == _snow_drawn:
		return
	if _snow_drawn.x < 0.0 or (not _snow_meshes.is_empty() and not is_instance_valid(_snow_meshes[0])):
		_snow_meshes = Mats.snow_parts(model)
	_snow_drawn = drawn
	# (the seed in snow_k.y's fraction, the engine's run in its whole part)
	var sq := (floorf(own * 4.0) + 0.5) / 4.0 if Mats.per_material else 0.02 + own * 0.96
	var deck := Vector2(10000.0, 10000.0)
	if _vm and _vm.engine_deck.is_finite():
		# (the engine bay spans the hull: its warmth is centred on the hull's
		# line, at the deck's end; engine_deck itself is where a fire breaks
		# through, over one grille)
		deck = Vector2(0.0, _vm.engine_deck.z)
	var gun: Node3D = _vm.gun_mount if _vm else null
	for mi in _snow_meshes:
		if is_instance_valid(mi):
			var hull := turret == null or not turret.is_ancestor_of(mi)
			var on_gun := gun != null and (gun == mi or gun.is_ancestor_of(mi))
			Mats.set_inst(mi, &"snow_k", Vector4(drawn.y if on_gun else drawn.x, run + sq, deck.x if hull else 10000.0, deck.y if hull else 10000.0))


## How far an engine's warmth has spread through its deck after `secs`
## running, in quarters (0 just started, 4 as far as it goes).
static func engine_spread(secs: float) -> float:
	return clampf(floorf(secs / ENGINE_WARM * 4.0), 0.0, 4.0)


## The snow a vehicle carries after `dt` more seconds: gathering at the pace
## it settles on everything (Atmosphere.SNOW_IN) while it stands, shaken off by
## driving (`speed`, m/s) and by its turret swinging (`swing`, rad/s), down to
## what stays in the corners.
static func snow_carry(was: float, cover: float, speed_v: float, swing: float, dt: float) -> float:
	if speed_v > 0.3 or swing > 0.05:
		var shake := minf(speed_v / 5.0, 2.0) + minf(swing, 0.5)
		return maxf(minf(was, SNOW_KEPT), was - dt * shake / SNOW_SHED)
	return minf(1.0, was + dt * cover / Atmosphere.SNOW_IN)


## (view) A helicopter's attitude, as the host flies it, and what a pilot
## holding a hover looks like from outside: a slight nose-up hang and one side
## low against the tail rotor's push, never quite still. Low over the ground
## the downwash throws dust (or spray) out in a ring.
func _flight_view(dt: float) -> void:
	var bed := world.ground_y(position)
	var ground := maxf(0.0, bed)  # (the sea's surface over deep water)
	var agl := position.y - ground
	var air := clampf((agl - 0.3) / 1.5, 0.0, 1.0)
	var spd := Defs.flat(position - _last_pos).length() / dt
	var hover := air * (1.0 - clampf(spd / 8.0, 0.0, 1.0))
	_sway_t += dt
	var ph := float(eid % 97) * 0.731
	var t := _sway_t
	if _model_rest == Vector3.INF:
		_model_rest = model.position
	model.position = _model_rest + Vector3(sin(t * 0.71 + ph) * 0.06, sin(t * 1.13 + ph * 1.7) * 0.05 + sin(t * 0.37 + ph) * 0.05, sin(t * 0.53 + ph * 2.3) * 0.06) * hover
	var wobble := air * (0.4 + 0.6 * hover)
	var pitch := flight_pitch + hover * 0.03 + sin(t * 0.9 + ph * 1.3) * 0.006 * wobble
	var roll := flight_roll + hover * 0.025 + sin(t * 1.27 + ph * 0.6) * 0.008 * wobble
	model.rotation.x = lerp_angle(model.rotation.x, pitch, 1.0 - exp(-dt * 10.0))
	model.rotation.z = lerp_angle(model.rotation.z, roll, 1.0 - exp(-dt * 10.0))
	if _wash:
		var reach := _hull_size().z * 0.5 * 2.2
		var rpm := clampf((_rotor_spd - 9.0) / 21.0, 0.0, 1.0)
		var vmax := maxf(1.0, float(vdef.speed))
		var strength := clampf(1.15 - agl / reach, 0.0, 1.0) * rpm * (1.0 - 0.6 * clampf(spd / vmax, 0.0, 1.0))
		if not visible:
			strength = 0.0
		var wet := bed < -0.1 or (world.water != null and world.terrain != null and world.water.wet_at(position) and not world.water.on_deck(position))
		_wash.global_position = Vector3(position.x, ground + 0.1, position.z)
		Vfx.set_rotor_wash(_wash, strength, wet)


## (view) The heat its engines put into the air, for the heat haze (HeatHaze):
## over the engine deck at the back, where a tank's or a truck's radiators and
## grilles let it out, and out of every exhaust pipe the model has, harder
## when it's working than idling. A helicopter's turbines blow theirs out of
## their pipes, beaten down by the rotor once it's turning fast.
func heat_sources(hh: HeatHaze) -> void:
	var b := base()
	if b == "uav" or b == "gunship":
		return  # (a drone's motors are cool; a gunship orbits far overhead)
	var hs := _hull_size()
	var xf := model.global_transform
	var work := 0.55
	var down := 0.0
	if rotor:
		var spin := clampf(_rotor_spd / 30.0, 0.0, 1.0)
		if spin < 0.05:
			return  # (shut down)
		work = 0.5 + 0.6 * spin
		down = 0.7 * smoothstep(0.6, 1.0, spin)
	elif dust and Vfx.is_emitting(dust):
		work = 1.0
	var hot: float = [0.6, 0.8, 1.0][clampi(weight(), 0, 2)] * work
	if not rotor:
		# the engine deck: hot air off the radiators, rising
		var w := clampf(hs.x * 0.22, 0.4, 0.7)
		var deck := xf * Vector3(0.0, hs.y * 0.6, hs.z * 0.3)
		hh.add(deck + Vector3.UP * (w * 1.4), w, Vector3.UP, 1.8, hot, 1.6, 0.26, 1.0)
	elif _vm == null or _vm.exhausts.is_empty():
		# the turbines' outlets high on the back of the cabin
		var t := xf * Vector3(0.0, hs.y * 0.8, hs.z * 0.15)
		var ax := (xf.basis.z.normalized() + Vector3.UP * (0.6 - down)).normalized()
		hh.add(t + ax * 0.9, 0.4, ax, 2.6, hot, 3.0, 0.24, 1.6)
	if _vm == null:
		return
	for e in _vm.exhausts:
		var ex := xf * e
		# out of the pipe, then up on its own heat (or down in a rotor's wash)
		var ax := (ex.basis.y.normalized() + Vector3.UP * (0.8 - 1.4 * down)).normalized()
		var w := 0.32 if rotor else 0.24
		hh.add(ex.origin + ax * (w * 1.9), w, ax, 2.6, hot * (1.0 if rotor else 0.75), 3.0, 0.22, 1.6)


var _cables: MultiMeshInstance3D


## The lower straps meet the body of the load below its highest point.
## Their width and shading stay visible when looking down from the cargo door.
func _sling_view() -> void:
	var load_vehicle := world.entity(sling_eid) as Vehicle if sling_eid != 0 else null
	if load_vehicle == null or not visible:
		if _cables:
			_cables.visible = false
		return
	if _cables == null:
		var spans := MultiMesh.new()
		spans.transform_format = MultiMesh.TRANSFORM_3D
		spans.use_colors = true
		spans.mesh = Res.cyl(0.5, 0.5, 1.0, 8)
		spans.instance_count = 5
		spans.set_instance_color(0, Color(0.19, 0.20, 0.19))
		for i in range(1, 5):
			spans.set_instance_color(i, Color(0.40, 0.34, 0.19))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.95
		_cables = MultiMeshInstance3D.new()
		_cables.multimesh = spans
		_cables.material_override = mat
		_cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cables)
	_cables.visible = true
	var body_v := load_vehicle.model if load_vehicle.model else load_vehicle
	var relative := global_transform.affine_inverse() * body_v.global_transform
	var size := load_vehicle._hull_size()
	var hook := to_local(body_v.global_position + Vector3.UP * (size.y + 2.4))
	_sling_span(0, model.transform * _vm.sling_eye, hook, 0.055, 0.055)
	for i in 4:
		var x := size.x * (0.37 if (i & 1) else -0.37)
		var z := size.z * (0.34 if (i & 2) else -0.34)
		var end := relative * Vector3(x, size.y * 0.40, z)
		_sling_span(i + 1, hook, end, 0.09, 0.04)


func _sling_span(i: int, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var span := b - a
	var orient := Basis(Quaternion(Vector3.UP, span.normalized())).scaled_local(Vector3(width, span.length(), depth))
	_cables.multimesh.set_instance_transform(i, Transform3D(orient, (a + b) * 0.5))


const ROPE_THICK := 0.065  # a 40 mm fast rope, drawn a little heavy so it reads from the air
const ROPE_TAIL := 3.0  # spare rope lying on the ground at the foot, so it never lifts clear
const ROPE_HANG := 18  # (view) pieces the hanging rope is drawn in
const ROPE_LIE := 16  # (view) and the rope lying on the ground
const ROPE_SHADER := """shader_type spatial;
// Eight-strand plaited rope: the strands cross in a diamond weave, olive with
// a paler fleck, and the hollows between them sit darker.
uniform vec3 strand : source_color = vec3(0.23, 0.25, 0.15);
uniform vec3 fleck : source_color = vec3(0.42, 0.42, 0.29);
varying float along;
void vertex() {
	// the pieces are stretched to length, so the weave is counted in metres
	along = (UV.y * 2.0 - 0.5) * length(MODEL_MATRIX[1].xyz);
}
void fragment() {
	float u = UV.x * 8.0;
	float v = along * 22.0;
	float a = abs(fract(u + v) - 0.5);
	float b = abs(fract(u - v) - 0.5);
	float weave = smoothstep(0.05, 0.3, min(a, b));
	float over = step(0.5, fract((u + v) * 0.5));
	vec3 woven = mix(strand * 0.45, mix(strand, fleck, over * 0.55), weave);
	// too far off to pick out a strand: one even colour, not a shimmer
	float far = clamp(fwidth(v) * 2.5, 0.0, 1.0);
	ALBEDO = mix(woven, mix(strand, fleck, 0.2) * 0.85, far);
	ROUGHNESS = 0.95;
}
"""

var _rope_lines: MultiMeshInstance3D
var _rope_bars: Array[MeshInstance3D] = []
var _rope_len := 0.0  # (view) how much rope has run out of the door
var _rope_run := 0.0  # (view) how fast it's running out
var _rope_drop := -1.0  # (view) how far the cast-off ropes have fallen (-1: still made fast)
var _rope_drop_v := 0.0
var _rope_lie_t := 0.0  # (view) how long they've lain where they fell
var _rope_tops: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  # (view) where each was made fast when it was let go
var _rope_vt := 0.0  # (view) her own clock for the sway, so it runs as smooth as the picture
var _rope_pts := PackedVector3Array()
var _rope_pins := PackedVector3Array()


## (view) The fast ropes. Each is kicked out of its door as a coil and runs out
## under its own weight until the tail is on the ground; then it hangs from
## the bar over the door, bowed and stirred by the downwash, pulled straight
## through the hands and boots of the men on it and loose below the lowest of
## them. Nobody hauls a fast rope back in: the crew chief pulls the pin, it
## falls where it hung and lies there.
func _rope_view(dt: float) -> void:
	if ropes <= 0 and _rope_len <= 0.0:
		return
	if _rope_lines == null:
		_rope_build()
	var out := ropes > 0
	if out and _rope_drop >= 0.0:
		# rigged again over the old ropes: start a fresh pair
		_rope_drop = -1.0
		_rope_len = 0.0
		_rope_run = 0.0
	var full := 0.0
	for i in 2:
		if out:
			_rope_tops[i] = to_global(_rope_top_local(i))
		full = maxf(full, _rope_tops[i].y - world.ground_y(_rope_tops[i]) + ROPE_TAIL)
	if out:
		if _rope_len <= 0.0:
			_rope_lines.global_transform = Transform3D(Basis.IDENTITY, global_position)
			_rope_lines.scale = Vector3.ONE
		# the coil falls away from the door: slow for the first metre, then it runs
		_rope_run = minf(_rope_run + 14.0 * dt, 22.0)
		_rope_len = minf(_rope_len + _rope_run * dt, full)
	elif _rope_drop < 0.0:
		_rope_drop = 0.0
		_rope_drop_v = 0.0
		_rope_lie_t = 0.0
		_rope_len = maxf(_rope_len, 0.01)
	else:
		_rope_drop_v += 9.8 * dt
		_rope_drop += _rope_drop_v * dt
		if _rope_drop > full:
			# down: it lies a while, then it's lost in the grass
			_rope_lie_t += dt
			if _rope_lie_t > 14.0:
				_rope_len = 0.0
				_rope_lines.visible = false
				return
	for bar in _rope_bars:
		bar.visible = out
	_rope_lines.visible = true
	var thick := ROPE_THICK * clampf(14.0 - _rope_lie_t, 0.0, 1.0)
	var org := _rope_lines.global_position
	var mm := _rope_lines.multimesh
	_rope_vt += dt
	for i in 2:
		_rope_shape(i, _rope_vt)
		var at := i * (ROPE_HANG + ROPE_LIE)
		for k in ROPE_HANG + ROPE_LIE:
			var a := _rope_pts[k]
			var span := _rope_pts[k + 1] - a
			var l := span.length()
			if l < 0.004:
				mm.set_instance_transform(at + k, Transform3D(Basis.from_scale(Vector3.ZERO), a - org))
				continue
			var orient := Basis(Quaternion(Vector3.UP, span / l)).scaled_local(Vector3(thick, l + 0.012, thick))
			mm.set_instance_transform(at + k, Transform3D(orient, a + span * 0.5 - org))


func _rope_build() -> void:
	var spans := MultiMesh.new()
	spans.transform_format = MultiMesh.TRANSFORM_3D
	spans.mesh = Res.cyl(0.5, 0.5, 1.0, 8)
	spans.instance_count = 2 * (ROPE_HANG + ROPE_LIE)
	var sh := Shader.new()
	sh.code = ROPE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_rope_lines = MultiMeshInstance3D.new()
	_rope_lines.multimesh = spans
	_rope_lines.material_override = mat
	# drawn in the world, not on her: a rope that's been let go stays where it
	# fell when she flies off
	_rope_lines.top_level = true
	add_child(_rope_lines)
	_rope_pts.resize(ROPE_HANG + ROPE_LIE + 1)
	# the bar each rope is made fast to, swung out over the door
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.09, 0.1, 0.1)
	steel.roughness = 0.6
	steel.metallic = 0.5
	for i in 2:
		var tip := _rope_top_local(i)
		var root := Vector3(tip.x * 0.55, tip.y + 0.12, tip.z)
		var arm := tip - root
		var bar := MeshInstance3D.new()
		bar.mesh = Res.cyl(0.035, 0.035, 1.0, 6)
		bar.material_override = steel
		bar.transform = Transform3D(Basis(Quaternion(Vector3.UP, arm.normalized())).scaled_local(Vector3(1.0, arm.length() + 0.1, 1.0)), (root + tip) * 0.5)
		add_child(bar)
		_rope_bars.append(bar)


## (view) The line rope `i` takes, top to tail, into _rope_pts: ROPE_HANG
## pieces in the air and ROPE_LIE on the ground.
func _rope_shape(i: int, t: float) -> void:
	var top := _rope_tops[i]
	var gy := world.ground_y(top)
	var side := (global_transform.basis.x * (1.0 if (i & 1) == 0 else -1.0)).slide(Vector3.UP).normalized()
	var fore := Vector3.UP.cross(side)
	var ph := float(i) * 2.4 + float(eid) * 0.7
	var paid := _rope_len
	if _rope_drop >= 0.0:
		top.y = maxf(top.y - _rope_drop, gy + 0.03)
	var hang := minf(paid, top.y - gy)  # rope in the air
	var lie := paid - hang  # rope on the ground
	var end := Vector3(top.x, top.y - hang, top.z)
	# What holds it: the bar, the hands and boots of each man on it (highest
	# first), and the ground under the tail.
	_rope_pins.clear()
	_rope_pins.append(top)
	if _rope_drop < 0.0:
		var men: Array = world.soldiers_near(Vector3(top.x, gy, top.z), 1.2)
		var last_y := top.y
		for pass_n in 2:
			var best: Soldier = null
			for s: Soldier in men:
				if s.act != Soldier.Act.ROPE or s.life != Soldier.Life.ALIVE or s.global_position.y + 1.5 >= last_y - 0.2:
					continue
				if best == null or s.global_position.y > best.global_position.y:
					best = s
			if best == null:
				break
			var f := best.global_transform.basis.z.slide(Vector3.UP).normalized() * -1.0
			var p := best.global_position
			if p.y + 1.5 < end.y:
				break
			_rope_pins.append(p + f * 0.3 + Vector3.UP * 1.5)
			_rope_pins.append(Vector3(p.x, maxf(p.y + 0.42, end.y), p.z) + f * 0.2)
			last_y = p.y + 0.42
	_rope_pins.append(end)
	# Loose rope bows out between the things that hold it and swings in the
	# downwash; rope with a man's weight on it only shivers. A tail still in
	# the air has nothing to hold it and whips.
	var grounded := lie > 0.0
	var falling := _rope_drop >= 0.0
	var total := 0.0
	for k in _rope_pins.size() - 1:
		total += _rope_pins[k].distance_to(_rope_pins[k + 1])
	var seg := 0
	var from := 0.0
	var last := _rope_pins.size() - 2
	for k in ROPE_HANG + 1:
		var d := total * float(k) / float(ROPE_HANG)
		while seg < last and d > from + _rope_pins[seg].distance_to(_rope_pins[seg + 1]):
			from += _rope_pins[seg].distance_to(_rope_pins[seg + 1])
			seg += 1
		var a := _rope_pins[seg]
		var b := _rope_pins[seg + 1]
		var l := maxf(a.distance_to(b), 0.001)
		var u := clampf((d - from) / l, 0.0, 1.0)
		var p := a.lerp(b, u)
		var loaded := seg < last and _rope_pins.size() > 2
		var free := seg == last and not grounded
		var amp := 0.012 if loaded else minf(l * 0.035, 0.42)
		var bow := sin(u * PI)
		var whip := 0.0
		if free:
			# pinned at the top only: the swing grows all the way down
			bow = u * u * 1.6
			whip = u * minf(l * 0.05, 0.5)
		if falling:
			# let go: it crumples as it comes down
			bow = sin(u * PI * 3.0 + ph) * 0.6
			amp = minf(l * 0.05, 0.3)
		var sway := sin(t * 1.7 + ph) * 0.55 + sin(t * 2.9 + ph * 1.7) * 0.25
		var cross := sin(t * 2.3 + ph * 0.6 + u * 2.6) * 0.5
		p += side * (amp * bow * (0.55 + sway) + whip * sin(t * 4.3 + ph + u * 3.0))
		p += fore * (amp * bow * cross * (2.0 if free else 1.0))
		p.y = maxf(p.y, gy + 0.03)
		_rope_pts[k] = p
	# The tail on the ground: it lands in a loose curl out from under the door,
	# and a rope that's been let go piles more of itself on top.
	var turn := 0.0
	var here := _rope_pts[ROPE_HANG]
	var step := lie / float(ROPE_LIE)
	var tight := 2.2 / maxf(lie, 2.0) + 0.55
	for k in ROPE_LIE:
		turn += step * tight * (1.0 + 0.5 * sin(float(k) * 1.9 + ph))
		var dir := side * cos(turn + ph) + fore * sin(turn + ph)
		here += dir * step
		here.y = world.ground_y(here) + 0.03 + (0.02 if (k & 1) == 1 else 0.0)
		_rope_pts[ROPE_HANG + 1 + k] = here


var spray: GeometryInstance3D
var _sheets: Array = []  # (view) the spray her bow throws out as it drives into a wave, port and starboard
var _slam_wait := 0.0
var _ride := Vector3.ZERO  # (view) how the swell has her: heave, pitch, roll


## (view) Afloat: sitting at her draft and riding the swell the player sees
## (see WaterView.height_at) - the bow lifting to each wave, rolling as it
## passes under - the bow coming up as she gets on the plane, heeling into her
## turns; a wake astern, spray off the bow when she's going hard.
func _boat_view(dt: float) -> void:
	var t := world.time + float(eid % 23) * 0.7
	var vmax := maxf(1.0, float(vdef.speed))
	var sp := velocity.length() if srv else (Defs.flat(position - _last_pos).length() / maxf(dt, 0.001))
	var k := clampf(sp / vmax, 0.0, 1.0)
	var light := 1.0 if weight() == 0 else (0.6 if weight() == 1 else 0.25)
	var hs := _hull_size()
	var fwd := Defs.dir_of(rotation.y)
	var side := fwd.cross(Vector3.UP)
	var wv: WaterView = world.atmo.water_view if world.atmo else null
	var ride := Vector3.ZERO
	var dig := 0.0  # how far the sea stands above where she's holding her bow
	if wv:
		var hb := wv.height_at(position + fwd * hs.z * 0.4)
		var ha := wv.height_at(position - fwd * hs.z * 0.4)
		var h_p := wv.height_at(position - side * hs.x * 0.45)
		var hsb := wv.height_at(position + side * hs.x * 0.45)
		ride = Vector3((hb + ha + h_p + hsb) * 0.25, atan2(hb - ha, hs.z * 0.8), atan2(hsb - h_p, hs.x * 0.9))
		dig = hb - (_ride.x + tan(_ride.y) * hs.z * 0.4)
	# (a heavy hull answers the waves slowly)
	_ride = _ride.lerp(ride, 1.0 - exp(-dt * (6.0 if weight() == 0 else (4.0 if weight() == 1 else 2.2))))
	var bob := 0.025 * sin(t * 1.25) * (1.6 - light * 0.6)  # (still water: the odd ripple)
	model.position.y = -float(vdef.get("draft", 0.4)) + _ride.x + bob + k * 0.12 * light
	model.rotation.x = lerpf(model.rotation.x, _ride.y + k * 0.08 * light + 0.01 * sin(t * 0.9), 1.0 - exp(-dt * 4.0))
	var yr := wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(dt, 0.001)
	_last_yaw = rotation.y
	# a planing hull banks into a turn; a deep displacement hull heels out of it
	var heel := yr * k * 0.35 * light * (-0.6 if vdef.get("displacement", false) else 1.0)
	model.rotation.z = lerpf(model.rotation.z, _ride.z + clampf(heel, -0.25, 0.25) + 0.012 * sin(t * 0.7), 1.0 - exp(-dt * 3.0))
	if wv:
		var lv := Vector3(position.x, WaterMap.LEVEL, position.z)
		wv.wake(eid, lv - fwd * hs.z * 0.46, lv + fwd * hs.z * 0.42, hs.x * 0.5, sp, k, visible)
	# spray thrown off the bows of a light boat going hard
	if spray == null and weight() < 2 and world.fx and world.fx.vfx:
		spray = world.fx.vfx.make_spray(clampf(hs.x / 2.6, 0.8, 1.4))
		spray.position = Vector3(0, -position.y + WaterMap.LEVEL + 0.15, -hs.z * 0.22)
		add_child(spray)
	if spray:
		var on := k > 0.45 and visible
		if on != Vfx.is_emitting(spray):
			Vfx.set_emitting(spray, on)
	# and whatever she is, a bow driven into a wave faster than she can lift to
	# it throws a sheet of spray out either side and leaves the water white
	_slam_wait -= dt
	if _slam_wait <= 0.0 and visible and wv and world.fx and world.fx.vfx:
		var hit := Vfx.bow_slam(dig, k, weight())
		if OS.has_environment("FL_DEBUG_SLAM"):
			hit = 1.0  # (every bow, as often as it may: to look at the sheets)
		if hit > 0.2:
			_slam_wait = lerpf(1.7, 0.8, hit) * (1.0 + 0.5 * weight())
			if _sheets.is_empty():
				_sheets = world.fx.vfx.make_bow_sheets(clampf(hs.x / 2.6, 0.8, 2.4))
				for i in _sheets.size():
					# (at her shoulders, where the stem's flare turns the water out)
					var e: GeometryInstance3D = _sheets[i]
					e.position = Vector3((i * 2 - 1) * hs.x * 0.3, -position.y + WaterMap.LEVEL + 0.1, -hs.z * 0.34)
					add_child(e)
			for e: GeometryInstance3D in _sheets:
				Vfx.set_ratio(e, lerpf(0.5, 1.0, hit))
				Vfx.restart_particles(e)
				Vfx.set_emitting(e, true)
			var stem := Vector3(position.x, WaterMap.LEVEL, position.z) + fwd * hs.z * 0.4
			wv.foam(stem, hs.x * 0.5 + 0.8 * hit, 2.5 + 1.5 * hit, WaterView.BOIL)
			if OS.has_environment("FL_DEBUG_SPRAY"):
				print("SLAM %d t=%.2f dig=%.2f k=%.2f hit=%.2f at %s" % [eid, world.time, dig, k, hit, position])


## (view) The shape she shows through what hides her (UnitSilhouette): her
## side's, as the player sees her, while a building or the trees may come
## between her and the camera (looked at a couple of times a second). Not on
## boats (water hides nothing's shape) nor ships (too long: their own decks
## stand further off than a building would), nor in photo mode.
func _dress_shape() -> void:
	if world.time < _shape_t:
		return
	_shape_t = world.time + 0.4 + 0.1 * float(eid % 4)
	var want: ShaderMaterial = null
	if UnitSilhouette.enabled and visible and team >= 0 and not is_boat() and _hull_size().z <= UnitSilhouette.VEHICLE_MAX_LENGTH 			and not (world.photo != null and world.photo.active) and world.cam 			and UnitSilhouette.may_be_hidden(world.terrain, position, world.cam.cam.global_position):
		want = UnitSilhouette.material(team, world.view_team, true)
	if want == _shape:
		return
	# (none yet while her coarse meshes are still being made: tried again)
	if UnitSilhouette.dress(model, want) or want == null:
		_shape = want


## (view) She's going down: her model (and her fire) go to the effects to
## sink (see Vfx.sink), and the vehicle itself is left to be cleared away.
func sink_view() -> void:
	if model == null or world.fx == null or world.fx.vfx == null:
		return
	var m := model
	var helm := m.get_node_or_null("Coxswain")
	if helm:
		helm.queue_free()
	_camera_mounts.clear()
	if _shape != null:
		UnitSilhouette.dress(m, null)
		_shape = null
	model = null
	remove_child(m)
	var b := burner
	burner = null
	if b:
		remove_child(b)
	if spray:
		Vfx.set_emitting(spray, false)
	world.fx.vfx.sink(m, b, transform, _hull_size())


var _vm: VehicleModels = null
var _steer_k: Array = []  # per wheel: how much of the steering it takes (front axles)
var _steer_v := 0.0
var _last_yaw := 0.0


## Front wheels turn into the bend (wheeled vehicles), from how fast it's
## turning for how fast it's going.
func _steer_wheels(dt: float, step: float) -> void:
	if is_tracked() or is_air() or dt <= 0.0:
		return
	if _steer_k.size() != wheels.size():
		_steer_k.clear()
		var wb := _wheelbase()
		var inv := global_transform.affine_inverse()
		for w in wheels:
			var lz: float = (inv * (w as Node3D).global_position).z if (w as Node3D).is_inside_tree() else 0.0
			_steer_k.append(clampf((-lz - wb * 0.1) / (wb * 0.4), 0.0, 1.0))
	var yr := wrapf(rotation.y - _last_yaw, -PI, PI) / dt
	_last_yaw = rotation.y
	var v := absf(step) / dt
	var want := 0.0
	if v > 0.4:
		want = clampf(atan(yr * _wheelbase() / v) * signf(step), -_max_steer(), _max_steer())
	_steer_v = lerpf(_steer_v, want, 1.0 - exp(-dt * 8.0))
	for i in wheels.size():
		var k: float = _steer_k[i]
		if k > 0.0:
			var wheel := wheels[i] as Node3D
			var facing := wheel.rotation
			facing.y = _steer_v * k
			if wheel.rotation != facing:
				wheel.rotation = facing


## Where a shot leaves this vehicle's model right now (view): the tip of the
## machine gun, or of the main gun. INF when there's no model to ask.
func muzzle_world(main_gun := false) -> Vector3:
	if _vm == null or model == null or not model.is_visible_in_tree():
		return Vector3.INF
	var tip: Node3D = _vm.gun_tip if main_gun else _vm.mg_tip
	if tip == null:
		return Vector3.INF
	# Effects can arrive before this frame's vehicle drawing callback.
	if turret:
		turret.rotation.y = turret_yaw
	return tip.global_position


func _track_audio(dt: float, audible: bool, belt_speed: float, grade: float) -> void:
	if not audible or not Sfx.enabled:
		if _engine_sound.playing:
			_engine_sound.stop()
		if _track_sound.playing:
			_track_sound.stop()
		return
	var demand := clampf(belt_speed / 5.5 + maxf(0.0, grade) * 1.4, 0.0, 1.0)
	_drive_load = lerpf(_drive_load, demand, 1.0 - exp(-dt * (2.4 if demand > _drive_load else 1.1)))
	_engine_sound.pitch_scale = 0.89 + 0.40 * _drive_load
	_engine_sound.volume_db = -7.0 + 5.5 * _drive_load
	if not _engine_sound.playing:
		_engine_sound.play()
	if belt_speed > 0.09:
		var reference_speed: float = _vm.belts[0].pitch * 12.0
		var cadence := belt_speed / reference_speed
		if vdef.get("model", vkind) == "tank":
			# The recorded pass includes steel ringing. Keep that pitch
			# recognisable as the shoes slow down.
			_track_sound.pitch_scale = clampf(0.79 + 0.21 * cadence, 0.79, 1.32)
		else:
			_track_sound.pitch_scale = clampf(cadence, 0.10, 3.8)
		_track_sound.volume_db = lerpf(-30, -6, smoothstep(0.08, 2.0, belt_speed))
		if not _track_sound.playing:
			_track_sound.play()
	elif _track_sound.playing:
		_track_sound.stop()


func _build_model() -> void:
	# (a spare built ahead if there is one: see VehicleModels.take_spare)
	var k: VehicleModels = VehicleModels.take_spare(vkind, team) if team >= 0 and world.structure_view != null else null
	if k == null:
		k = VehicleModels.build(vkind, team, eid)
	model = k.root
	add_child(model)
	if k.helm_seat.is_finite() and team >= 0:
		var crew_scene := load("res://assets/infantry/rhib-helm.scn") as PackedScene
		if crew_scene:
			var helm := crew_scene.instantiate() as Node3D
			model.add_child(helm)
			helm.position = k.helm_seat
	turret = k.turret
	_vm = k
	_build_gunners()
	if bent_skirts:
		k.pose_skirts(bent_skirts)
	_belt_yaw = rotation.y
	_belt_origin = global_position
	_last_pos = position
	rotor = k.rotor
	tail_rotor = k.tail_rotor
	if tail_rotor:
		# (an old-style tail rotor has neither: it stays as it is)
		_tail_blades = tail_rotor.get_node_or_null("Blades") as Node3D
		_tail_blur = tail_rotor.get_node_or_null("Blur") as Node3D
		if _tail_blades == null:
			_tail_blur = null
	blades = k.blades
	blur = k.blur
	# A drone's rotors (it has no main rotor) turn at flight speed from the
	# start: their blur discs stand in for the blades, which would strobe.
	if not rotor:
		for xr: Node3D in k.rotors:
			var xb := xr.get_node_or_null("Blur") as Node3D
			var xbl := xr.get_node_or_null("Blades") as Node3D
			if xb and xbl:
				xb.visible = true
				xbl.visible = false
	wheels = k.wheels
	if not k.belts.is_empty() and Sfx.enabled:
		var abrams: bool = vdef.get("model", vkind) in ["tank", "m1a2_sepv3"]
		_engine_sound = Sfx.make_loop_player("turbine_engine" if abrams else "tracked_engine", 13.0, -7.0)
		_track_sound = Sfx.make_loop_player("abrams_tracks" if abrams else "track_links", 10.0 if abrams else 9.0, -12.0)
		for player: AudioStreamPlayer3D in [_engine_sound, _track_sound]:
			player.autoplay = false
			player.max_distance = 100.0
			add_child(player)
		_engine_sound.position.z = _hull_size().z * 0.32
	if rotor:
		_rotor_vol = 0.0 if base() == "attack_heli" else -3.0
		_rotor_snd = Sfx.make_loop_player("rotor", 18.0, _rotor_vol)
		add_child(_rotor_snd)
		if flight and world.fx and world.fx.vfx:
			_wash = world.fx.vfx.make_rotor_wash(_hull_size().z * 0.5)
			_wash.top_level = true
			add_child(_wash)
	elif is_boat():
		pass  # (a wake, not dust: see _boat_view)
	elif world.fx and world.fx.vfx:
		if k.belts.is_empty():
			dust = world.fx.vfx.make_dust(1.3 if weight() >= 2 else 1.0)
			dust.position = Vector3(0, 0.2, _hull_size().z * 0.5)
			add_child(dust)
		else:
			for belt in k.belts:
				belt.dust = world.fx.vfx.make_dust(0.80, true)
				belt.add_child(belt.dust)
	if world.fx and world.fx.vfx:
		burner = world.fx.vfx.make_burner(1.0 if weight() >= 2 else 0.7, k.engine_deck.is_finite())
		burner.position = Vector3(0, 1.6, 1.2) if base() != "lift_heli" else Vector3(0, 2.3, 0.6)
		if k.engine_deck.is_finite():
			burner.position = k.engine_deck
		if k.engine_vent.is_finite():
			engine_exhaust = world.fx.vfx.make_engine_exhaust(vkind == "old_tank")
			engine_exhaust.position = k.engine_vent
			add_child(engine_exhaust)
		add_child(burner)
