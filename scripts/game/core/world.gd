class_name World
extends Node3D
## The battlefield. On the host it owns the simulation and replicates it; on
## clients it mirrors entities from spawn/snapshot RPCs. The node path
## (/root/Main/World) is identical on every peer so RPCs line up.

signal game_ended(winner: int)
signal report_updated
signal door_opened(at: Vector3)  # a house's doors swung open, wherever that is
signal mood_changed  # the battle's weather turned (take_mood)
## How far build() has got: what the loading screen says, and its share of the way.
signal build_stage(text: String, frac: float)

var settings: Dictionary = {}
var recording: BattleRecording
## Battle ticks completed on the host since the battle began: the clock a battle's
## orders are logged against (--record-orders) and given again by (OrderFeed).
var battle_ticks := 0
## How many times a contact squads were told of (Entity.reported) has left the
## field: a squad looks for gone contacts only when this has moved
## (Squad._forget_stale_contacts).
var contacts_gone := 0
## Called at the start of every battle tick on the host, before anything moves
## (OrderFeed: a battle played again from its orders).
var tick_hook := Callable()
## Called on the host right after the players' vehicles have been given their
## controls for the tick (OrderFeed: a host's own player's hands, played again).
var late_hook := Callable()
## The battle as its set-up and every player's input (BattleOrders): kept for
## every battle the host records, from which it plays again exactly.
var orders: BattleOrders
## The battle's ticks are run by something else (OrderFeed, re-simulating a
## battle from its orders as fast as it goes), not by the physics clock.
var driven := false
## A battle simulated for one player in a process of its own (LocalServer.child),
## or one played again from such a battle's orders: a player who drops out
## keeps his forces for when he's back.
var child_rules := LocalServer.child
var srv := false
var has_view := true
var local_peer := 1
var local_team := 0
var time := 0.0
const SIMULATION_STEP := 1.0 / 30.0
var _simulation_pending := 0.0
var _snapshot_time := 0.0
var entities := {}
var next_eid := 1
var ready_peers: Array = []
## (server) The players coming, going and coming back, and what's held for them while they're away.
var players := BattlePlayers.new(self)
## (server) What each client is told, and when (Replication).
var replication := Replication.new(self)
var _reveal_t := 0.0
var tick_ms := 0.0
## Battle ticks run so far (SIMULATION_STEP each). Not the engine's physics
## frames: with the skinned soldiers those run four to a tick (main.gd), so a
## count of them overstated how far behind the battle was.
var sim_ticks := 0
var prof := {}
# Static scenery still participates in combat and fire, but has no building
# simulation. Keep the small working sets independent of the map's tree count.
var sim_structures: Array[Structure] = []
var vantages: Array[Structure] = []  # towers a man can climb and fight from (Vantage)
## Counts the scenery the minimap draws coming and going (floors, roofs,
## bridges and tall walls), so it can tell when to bake its
## map again without walking every tree and wall on the map to find out.
var minimap_rev := 0
const MINIMAP_KINDS := {"floor": true, "roof": true, "bridge": true, "tall_wall": true}
var fob_structures: Array[Structure] = []
## The map's bridges, field bridges and quays, in the order they came (as in
## `structures`): the AI commanders look at them every couple of seconds,
## and walking every tree and wall on the map to find them took ~8 ms.
var bridge_structures: Array[Structure] = []
var owned_structures: Array[Structure] = []
var net_out_bps := 0.0
var net_in_bps := 0.0
var _net_in := 0.0
## (client) Snapshots taken so far: the connection watch (NetWatch) counts
## the host's silence from the last.
var snaps_in := 0
var _net_in_t := 0.0
var _snap_t := 0.0
var _team_t := 0.0

var nav: Nav
var combat: Combat
var rules: Rules
var fires: Fires  # (server) what's burning
var leftovers: Leftovers  # (server) the battle's wrecks, recycled in time
var flares: Flares  # illumination flares in the air (every player's, from the host's Fx.FLARE)
var defence: MissileDefence  # (server) what shoots rounds down on their way in: active protection, gun trucks
var air_defence: AirDefence  # (server) what's flying and who is shooting at it (AirDefence.of)
## A night battle: men see a fraction as far (Defs.NIGHT_SIGHT) unless what
## they look at is lit by a flare or gives itself away firing. From the battle's
## mood, which every player has from the host.
var dark := false
## The battle's time of day and weather (an Atmosphere.MOODS key). The host's:
## picked as the battle starts (Atmosphere.pick_mood), changed only by an order
## (god mode's weather, set_mood). Every player, and a replay, has it from the host.
var mood := ""
var fx: Fx
var phys: PhysicsFx  # ragdolls, thrown chunks, tossed props (clients only)
var cam: RtsCamera
var input: PlayerInput
var hud: Hud
var coop: CoCommand  # what the other commanders on our side are doing (every peer: it relays too)
var pilot: Pilot  # players at vehicles' controls (every peer: the host flies them, the pilot's own runs ahead)
var squads := {}
# each team's squads, out of `squads`: built again when the count changes
# (new_squad and remove_squad mark it, and a squad put straight into `squads`
# changes the count)
var _team_squads := {}
var _team_squads_n := -1
var next_sid := 1
var commanders: Array = []
var delegation: Delegation = null  # (server) units handed to the XO with an intent (see Delegation)
var adviser: Adviser = null  # (the player's view, Play vs AI) suggestions and nudges for a new commander
var battle: BattleStats = null  # (server) the record the after-action report is made from
var report: Dictionary = {}  # the latest after-action report this peer may see (BattleStats.report)
var mission: MissionDirector = null  # (server) the mission being played, if it is one
## (server) A side whose men can't be killed just now, or -1: a hit takes one
## of them no lower than spare_floor. The tutorial spares its player's section
## while he's learning what the buttons do.
var spare_team := -1
var spare_floor := 15.0
var mission_info: Dictionary = {}  # the mission's state as the HUD shows it (every peer)
var mission_rx_t := 0.0  # world time mission_info arrived (its clocks run on from there)
var team_info: Array = [{}, {}]
var roads: Array = [[], [], []]  # team 0 / team 1 supply tracks, [2] the map's own roads
var decor: Array = []  # street furniture and set dressing: [kind, pos, yaw, extra] (see Decor)
var town_rect := Rect2()  # where the streets are paved
var key_points: Array = []  # ground worth holding: [{"pos", "kind" ("town", "village", "woods")}] (server)
var _decor_node: Node3D
var terrain: TerrainMap
var water: WaterMap
var _painted_roads: Array = [[], [], []]
var _road_meshes: Array = [null, null, null]
var pings: Array = []  # [pos, expire, kind]
var winner := -1
var rng := RandomNumberGenerator.new()
## When each side's men last struck up a conversation (Soldier._start_idle):
## one new one a side every few seconds. (The battle's own, not a static: a
## static outlived the battle, so the next one loaded in the same process
## rolled its dice differently from a fresh start.)
var last_chat := [-99.0, -99.0]
var last_incident := [-999.0, -999.0]  # (host) the last bored-soldier incident on each side (SoldierTemperament.incident)
## (host) What each side's men remember of this battle, newest last: [time,
## Personality.M_*, eid of the man it's about, his name, another man's name,
## times brought up]. They talk about it in quiet moments (SoldierDowntime.start_chat).
var memories := [[], []]


var focused := false
var director: Director
var photo: PhotoMode  # photo mode (F9 to begin with): the battle held still, a free camera, a picture
var god: GodMode  # god mode (the console's god command): put units down and take them off, alone in a battle
## (host) Players in god mode: they see through nobody's fog of war (GodMode).
var god_peers := {}
## (host) Players who turned the fog of war off for themselves (the console's
## fog command): they are sent everything too, god mode or not.
var fogless_peers := {}
var structure_view: StructureView
var soldier_view: SoldierViewBatch
var unit_shade: UnitShade  # the soft shade on the ground round the men and vehicles shown (view only)
var fog: FogView  # the fog of war drawn over the ground and the minimap (clients and a host with a view)
var atmo: Atmosphere
var unit_marks: UnitMarks  # (view) the selection's and the hover's marks on the ground
var view_team := -1  # whose fog of war we render (spectators can switch)
var fog_off := false  # the player here has turned the fog of war off (set_fog_off)

var soldiers: Array[Soldier] = []
var _rows := PackedInt32Array()  # soldiers' rows in SoldierBody's table, in the same order
var vehicles: Array[Vehicle] = []
var structures: Array[Structure] = []
var projectiles: Array[Projectile] = []
var smoke_projectiles: Array[Projectile] = []
var grenades := GrenadeWatch.new(self)  # the hand grenades among them, by where they lie
var drones: Array = []
var pets: Array = []  # village dogs and cats (Pet)

const HCELL := 12.0
var _uhash := {}
var _scan_teams: Dictionary[Vector2i, int] = {}
var _scan_neighbours := {}
var perception_cells: Array[Vector2i] = []
var perception_min_d2 := PackedFloat32Array()
var perception: RefCounted
# (with the native library) every unit filed by where it stood at the start
# of the tick (UnitGrid), as in the cells of _uhash: the "who is near here"
# lookups below ask it, and it measures the units in reach from where they
# are now and hands them back. A unit taken off the field during the tick
# (despawn) is forgotten.
var grid: RefCounted
var _grid_xz := PackedFloat64Array()
var _grid_team := PackedInt32Array()
var _grid_soldier := PackedByteArray()
var _spawn_states := {}
var loading_ms := {}
var _load_started := 0
var _load_frame0 := 0  # (FL_DEBUG_LOAD) the frame the load began on
var _local_loading := false


func client_loading() -> bool:
	return not srv and not loaded


const SCELL := 16.0
var _shash := {}
## How many times a structure has been listed in the index (_shash_add), and
## for each cell the count when something was last listed there: a lorry's
## road cleared once needs looking over again only where something has come
## since (Rules._bulldoze).
var _shash_filed := 0
var _shash_filed_at := {}
var _house_hash := {}
var _trench_hash := {}
## The ground as the soldiers' native walking step reads it (bind_ground).
var ground_view := GroundView.new()
var ground_writes := 0  # how often the cells have been written (ground_written)


func _ready() -> void:
	_load_started = Time.get_ticks_msec()
	_load_frame0 = Engine.get_frames_drawn()
	# a mission with a small map of its own (the tutorial) is that size whatever
	# the lobby says: every peer reads it from the mission it's sent
	var arena := MissionList.arena(String(settings.get("mission", "")))
	MapDims.configure(arena if arena > 0 else int(settings.get("map_size", 1024)), arena > 0 or String(settings.get("scenario", "")) != "")
	# Cache dimensions once per match; terrain queries must not dispatch a
	# chain of property getters for every cell lookup.
	Nav.N = MapDims.N
	Nav.H = MapDims.HALF
	TerrainMap.N = MapDims.N
	TerrainMap.H = MapDims.HALF
	TerrainMap.DN = MapDims.N * TerrainMap.DRES
	HNav.C = 16 if MapDims.N == 1024 else 32
	HNav.NC = MapDims.N / HNav.C
	TrenchNet.N = MapDims.N * TrenchNet.RES
	Defs.MAP_HALF = MapDims.HALF
	srv = multiplayer.is_server() and not settings.get("replay", false)
	# The loading curtain covers the scene; drawing partially built scenery
	# only delays construction on large maps. Processing and RPCs stay active.
	visible = srv
	_local_loading = srv and LocalServer.child
	has_view = DisplayServer.get_name() != "headless"
	local_peer = multiplayer.get_unique_id()
	var pl: Dictionary = settings.get("players", {})
	local_team = int(pl[local_peer].team) if pl.has(local_peer) else -1
	view_team = local_team
	rng.seed = int(settings.get("seed", 1))
	mood = Atmosphere.pick_mood(settings)
	dark = Atmosphere.is_night(mood)
	flares = Flares.new(self)
	defence = MissileDefence.new(self)
	_load_mark("allocating terrain")
	# the host has its battle from the start; a client's comes from the host (see
	# Joining), out of sight under the loading screen: drawing it meanwhile only
	# slows the building down
	loaded = srv
	set_process(not srv)
	visible = srv
	if OS.has_environment("FL_DEBUG_LOAD"):
		_stage_took("The ground")
	terrain = TerrainMap.new(self)
	_load_mark("terrain ready")
	if OS.has_environment("FL_DEBUG_LOAD"):
		_stage_took("Setting up")
	water = WaterMap.new(self)
	# A client's view is built a piece a frame (build, _view_breath), not
	# here in one go: its sky, ground, camera and interface were two seconds
	# and more of one frame, the loading screen frozen.
	_view_staged = has_view and not srv and not OS.has_feature("nothreads")
	if has_view and not _view_staged:
		_build_view_base()
	fx = Fx.new()
	fx.name = "Fx"
	fx.world = self
	add_child(fx)
	coop = CoCommand.new()
	coop.name = "CoCommand"
	coop.world = self
	add_child(coop)
	if settings.get("replay", false):
		coop.set_process(false)
	pilot = Pilot.new()
	pilot.name = "Pilot"
	pilot.world = self
	add_child(pilot)
	if has_view:
		phys = PhysicsFx.new(self)
		phys.name = "Phys"
		add_child(phys)


## What a battle's view reads from disk the first time one is built, and
## keeps: the ground's material photographs, the infantry's character and
## rifle. Two seconds and more of the first battle's loading screen, none of
## it the battle's own, so the menu has them read in the background while
## it's up (GameScripts.warm_view), and the battle finds them in memory.
static func view_assets() -> PackedStringArray:
	var paths := PackedStringArray(Pictures.FILES)
	for suffix: String in Atmosphere.MATERIAL_SETS:
		paths.append_array(Atmosphere.material_paths(suffix))
	if not InfantryAssets.gameplay_model.is_empty():
		paths.append(InfantryAssets.gameplay_model)
		paths.append(InfantryAssets.Rifle.SCENE)
		# (and the clips the first man drawn in full has read and fitted to his
		# rig, a hundred files and more, most of a second of the first battle)
		for path: String in SoldierModel.clip_files():
			if path not in paths:
				paths.append(path)
		# (the side nearly everybody plays first: the other's are read as its battle loads)
		for gun in ViewmodelRifle.of_side(0) + ViewmodelRifle.THROWN:
			paths.append_array(ViewmodelRifle.files(gun))
		paths.append_array(FirstPersonArms.files())
	return paths


## The models the opening convoys take (see build), a piece of one at a time
## while the menu is up: six trucks were a second and a half of every
## battle's loading screen. Then the shapes the trees come in
## (TreeModels.warm_tree_shapes), the sandbag runs of the Rebels'
## headquarters (BuildingDepot.warm_bags) and the shapes men and vehicles
## show through cover (UnitSilhouette.warm). True once they're all there.
static func warm_models(budget_us: int) -> bool:
	if not Pictures.ready():
		return false
	for side in 2:
		VehicleModels.want_spare("truck", side)
	VehicleModels.step_spares(budget_us)
	if not VehicleModels.spares_ready():
		return false
	if not TreeModels.warm_tree_shapes(budget_us):
		return false
	if not BuildingDepot.warm_bags():
		return false
	if not Atmosphere.warm_materials() or not Mats.warm_street() or not Vfx.warm_textures() or not DistantForest.warm_atlas():
		return false
	if not UnitSilhouette.warm():
		return false
	return SoldierViewBatch.warm_prototypes()


## The squads each side starts a battle with (see MapGen.generate).
const START_SQUADS := ["rifle_squad", "engineer_team", "fighter_cell", "digger_team"]


## True while build() is under way.
var building := false
signal built

## A simulation started ahead of its battle (LocalServer's standby: the menu
## is still up) lays the battlefield out before it knows who will fight on
## it: the ground, the town and the routes hang on the seed and the map's
## size alone. It then waits, nothing ticking, for the battle's settings
## (give_battle), and musters the sides' forces: seconds of the loading
## screen spent while the player was still choosing. The squads mustered
## last are the squads mustered first (they draw on nothing the routes
## change, nor the routes on them), so a seed gives the battle it always did.
var ahead := false  # (set before it enters the tree)
var waiting := false  # laid out, and held for its battle
var abandoned := false  # no longer wanted, part laid out: the build stops at its next stage
signal battle_given
var _given := false


## (a world laid out ahead) Laid out as far as it can be without its battle,
## it waits for it, nothing ticking (give_battle).
func _hold_for_battle() -> void:
	if _debug_load:
		_stage_took("(held for its battle)")
	waiting = true
	LocalServer.ahead_laid_out()
	process_mode = Node.PROCESS_MODE_DISABLED
	await battle_given
	process_mode = Node.PROCESS_MODE_INHERIT
	waiting = false
	if _debug_load:
		_stage_took("Mustering the forces")


## (a world laid out ahead) Its battle: the settings the players start it with.
func give_battle(s: Dictionary) -> void:
	_given = true
	settings = s
	var pl: Dictionary = settings.get("players", {})
	local_team = int(pl[local_peer].team) if pl.has(local_peer) else -1
	view_team = local_team
	battle_given.emit()


## (a local server, building) What to do while a stage of the build waits on
## the worker threads: answer the network (see build). Empty otherwise.
static var _pump := Callable()


## Waits for a group task on the worker threads, keeping the network going
## meanwhile while the build asks for it (_pump): the battlefield it has sent
## its player goes out a window at a time, and a headless host otherwise
## serves its peers only between frames.
static func wait_group(task: int) -> void:
	pump_now()
	if _pump.is_valid() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		while not WorkerThreadPool.is_group_task_completed(task):
			_pump.call()
			OS.delay_msec(1)
	WorkerThreadPool.wait_for_group_task_completion(task)
	pump_now()


## The network answered once, between two stretches of a build's work, while
## the build asks for it (see wait_group).
static func pump_now() -> void:
	if _pump.is_valid() and OS.get_thread_caller_id() == OS.get_main_thread_id():
		_pump.call()


## The battle itself, once the world is in the tree: the ground and all that
## stands on it, the routes, the AI commanders and the view. main.gd awaits it
## straight after adding the world. With a window it's laid out a stage at a
## time, a frame of the loading screen between stages (see _breathe);
## headless it runs from start to finish at once, as part of that frame.
func build() -> void:
	building = true
	_staged = srv and (OS.has_feature("web") or (has_view and String(settings.get("scenario", "")) == ""))
	var polled := get_tree().multiplayer_poll
	if _staged:
		# nothing ticks a world half built, and no-one's word reaches it: a
		# player who has loaded is answered (sent the battlefield) once it's
		# all there, as when it was built in one go
		process_mode = Node.PROCESS_MODE_DISABLED
		get_tree().multiplayer_poll = false
	if _view_staged:
		process_mode = Node.PROCESS_MODE_DISABLED
		get_tree().multiplayer_poll = false
		await _view_breath()
		await _build_view_base()
		await _view_breath("sky and ground")
	if srv and not await _build_host():
		return
	if not srv and not settings.get("replay", false):
		# The battlefield is asked for once the view is built (its sky, its
		# camera and its interface, a second and more in one go) and this copy
		# is back to a frame at a time. Asked for first, its pieces arrived
		# while that went on, unanswered: the host sent them again later and
		# later (the connection's retries back off), and now and then the
		# battlefield came in a minute late, all at once.
		_ask_for_battlefield.call_deferred()
	if has_view:
		await _build_view()
	if Adviser.wanted(self):
		adviser = Adviser.new(self)
	if _staged or _view_staged:
		get_tree().multiplayer_poll = polled
		_staged = false
		_view_staged = false
	process_mode = Node.PROCESS_MODE_INHERIT
	building = false
	if OS.has_environment("FL_DEBUG_LOAD"):
		_stage_took("")
	built.emit()
	var main := get_tree().root.get_node_or_null("Main")  # (absent in a stage that builds a world of its own)
	# The full observer recording (every unit, every two seconds) runs to megabytes
	# a battle and piled up gigabytes in players' replay folders: it's kept only
	# when asked for, by --record-replay or FL_RECORD_BATTLES=1 (which a solo
	# battle's own process inherits).
	if srv and (OS.has_environment("FL_RECORD_BATTLES") or (main != null and main.args.has("record-replay"))):
		recording = BattleRecording.new()
		recording.world = self
		add_child(recording)
	# (every player's battle keeps its orders, recorded or not: a solo or hosted
	# battle's own process too, whose game shares its replays folder and so
	# doesn't keep a second copy)
	if srv and main != null and not main.args.has("play-orders") and (recording or LocalServer.child or LocalServer.relay or Online.record_battles or main.args.has("record-orders")):
		orders = BattleOrders.open(self, String(main.args.get("record-orders", BattleOrders.path_for(self))))


## (a stage of build, on the host) The ground and all that stands on it, the
## routes and the AI commanders. False if the battle was abandoned meanwhile.
func _build_host() -> bool:
	_make_systems()
	if String(settings.get("scenario", "")) != "":
		await _lay_out_scenario()
	elif String(settings.get("mission", "")) != "":
		if not await _lay_out_mission():
			return false
	elif not await _lay_out_battle():
		return false
	_load_mark("map generated")
	if String(settings.get("scenario", "")) == "":
		Pet.populate(self)
	_send_battlefield_early()
	if not _routed:
		await _ground_and_routes()
	_finish_held_joins()
	_start_commanders()
	await _breathe("Deploying forces", 0.7)
	return true


## (_build_host) The battle's own systems: perception, navigation, combat,
## the rules, the stats, fires and what a battle leaves lying about.
func _make_systems() -> void:
	if ClassDB.class_exists("PerceptionSearch") and not settings.get("gdscript_perception", false):
		perception = ClassDB.instantiate("PerceptionSearch")
		if ClassDB.class_exists("UnitGrid"):
			grid = ClassDB.instantiate("UnitGrid")
	nav = Nav.new()
	_load_mark("navigation grids ready")
	nav.terrain = terrain
	combat = Combat.new(self)
	rules = Rules.new(self)
	battle = BattleStats.new(self)
	fires = Fires.new(self)
	leftovers = Leftovers.new(self)


## (_build_host) A scenario's ground and forces (a generated stress battle's too).
func _lay_out_scenario() -> void:
	if settings.scenario == "stress" and settings.get("stress_generated", false):
		await MapGen.new(self).generate()
		for unit: Entity in soldiers.duplicate() + vehicles.duplicate():
			despawn(unit)
		for squad: Variant in squads.values():
			remove_squad(squad)
		StressBattle.populate(self)
	else:
		MapGen.new(self).scenario(String(settings.scenario))


## (_build_host) A mission's ground and its director. False if the battle
## was abandoned while it was held, laid out ahead.
func _lay_out_mission() -> bool:
	var mgen := MapGen.new(self)
	if MissionList.arena(String(settings.mission)) > 0:
		Missions.ground(String(settings.mission), mgen)
	else:
		await mgen.generate()
	if ahead:
		# (a mission's forces and works go onto its ground before the
		# routes are worked out round them: it's held with the ground
		# laid out, and the rest follows its battle)
		if abandoned:
			return false
		await _hold_for_battle()
	mission = MissionDirector.new(self, String(settings.mission), mgen)
	mission.setup()
	set_mission_info(mission.info())
	return true


## (_build_host) A battle's generated map and, laid out ahead, its routes
## and muster once it's claimed. False if it was abandoned meanwhile.
func _lay_out_battle() -> bool:
	var gen := MapGen.new(self)
	await gen.generate()
	if ahead:
		if not abandoned:
			await _ground_and_routes()
		if abandoned:
			return false  # (main.gd frees it: see _lay_out_ahead)
		await _hold_for_battle()
		gen.muster()
	return true


## (_build_host, a local server) The battlefield sent to its player now,
## as it was laid out, while this copy settles the ground and the routes.
func _send_battlefield_early() -> void:
	if _staged or not LocalServer.child:
		return
	# A local server's player is sent the battlefield now, as it was laid
	# out, and lays out its own ground and builds its view while this one
	# settles the ground and works out the routes: seconds the copy has
	# no use for, that it waited out before. Everything it's sent is
	# final by now (the rest is the host's own: cover, routes, the AI),
	# and the battle stays held till it has loaded (_local_loading).
	_pump = multiplayer.poll
	multiplayer.poll()
	# Then it stays on the line until the player has all of it. A reliable
	# message waits on the other end's word that it came, and a host busy
	# with the routes for a second or more at a time had its unanswered
	# pieces sent again later and later each time, until the map came
	# in seconds after the routes were done.
	var until := Time.get_ticks_msec() + 3000
	while not _join_held.is_empty() and _join_had.size() < _join_held.size() and Time.get_ticks_msec() < until:
		multiplayer.poll()
		OS.delay_msec(1)


## (_build_host) The players the battlefield was sent to mid-build: their
## join finished now.
func _finish_held_joins() -> void:
	_pump = Callable()
	for p in _join_held:
		if p in ready_peers:
			_join_finish(p)
	_join_held.clear()


## (_build_host) The AI commanders and the XO, and the players' comings
## and goings heard.
func _start_commanders() -> void:
	if OS.has_environment("FL_DEBUG_HPA"):
		nav.benchmark(rng)
	for t: Variant in settings.get("ai_teams", []):
		commanders.append(CommanderAI.new(self, int(t)))
		if bool(settings.get("verbose", false)) or OS.has_environment("FL_DEBUG_AI"):
			print("AI %s: %s" % [Defs.TEAM_NAMES[int(t)], commanders[-1].level])
	delegation = Delegation.new(self)
	Net.player_left.connect(players.on_left)
	Net.player_joined.connect(players.on_joined)
	Net.player_rejoined.connect(players.on_rejoined)


## (a stage of build, with a window) The camera, the scenery and unit views,
## the fog, the input and the interface.
func _build_view() -> void:
	cam = RtsCamera.new()
	cam.name = "Cam"
	cam.world = self
	if settings.get("replay", false):
		cam.edge_pan = false
	add_child(cam)
	structure_view = StructureView.new()
	structure_view.world = self
	add_child(structure_view)
	await _view_breath("camera, scenery view")
	unit_marks = UnitMarks.new()
	unit_marks.world = self
	add_child(unit_marks)
	for st: Structure in structures:
		structure_view.add(st)
	soldier_view.prime_kinds()
	await _view_breath("unit marks, men's poses")
	unit_shade = UnitShade.new()
	unit_shade.world = self
	add_child(unit_shade)
	if not srv and String(settings.get("mission", "")) == "" and String(settings.get("scenario", "")) == "":
		# A battle opens with the same squads on each side (MapGen.generate):
		# their men's distant poses are made now, on the workers, while the
		# host is still laying out the map, rather than once they've arrived,
		# when the loading screen waited out the last of them.
		for squad: String in START_SQUADS:
			var team := int(Defs.SQUADS[squad].get("team", 0))
			for unit: String in Defs.SQUADS[squad].members:
				soldier_view.prepare(unit, team)
	if srv or settings.get("replay", false):
		_view_warm_up()
	# (a client's waits for the battlefield to have come: _rpc_join_end)
	await _view_breath("unit shade")
	director = Director.new()
	director.name = "Director"
	director.world = self
	add_child(director)
	fog = FogView.new()
	fog.name = "FogView"
	fog.world = self
	add_child(fog)
	input = PlayerInput.new()
	input.name = "Input"
	input.world = self
	add_child(input)
	await _view_breath("director, fog, input")
	hud = Hud.new()
	hud.name = "Hud"
	hud.world = self
	add_child(hud)
	await _view_breath("hud")
	photo = PhotoMode.new()
	photo.name = "Photo"
	photo.world = self
	add_child(photo)
	var wells := Missions.wells(String(settings.get("mission", "")))
	if not wells.is_empty():
		add_child(OilFires.new(self, wells))
	if String(settings.get("mission", "")) != "" and not settings.get("replay", false):
		var film := MissionScene.new()
		film.name = "MissionScene"
		film.world = self
		add_child(film)
	god = GodMode.new()
	god.name = "God"
	god.world = self
	add_child(god)
	_try_focus()

var _routed := false  # the cover and the routes are worked out (_ground_and_routes)


## (a stage of build) The cover every wall and hedge gives, and the routes
## across the finished ground.
func _ground_and_routes() -> void:
	await _breathe("Settling the ground", 0.56)
	if abandoned:
		return
	terrain.tick(1 << 30)
	await _breathe("Charting the water", 0.6)
	_water_view()
	await _breathe("Plotting the routes", 0.62)
	if abandoned:
		return
	var tn := Time.get_ticks_msec()
	nav.finalize()
	# The first survey uses the unfinished grid. Retry missing supply links
	# now, before the opening view, instead of when the first truck leaves.
	if String(settings.get("scenario", "")) == "" and String(settings.get("mission", "")) == "":
		for team: int in 2:
			for base: Structure in rules.fobs(team):
				if base.road.size() < 2:
					rules.rebuild_network(team)
					stat("road_resurveyed")
					break
	_routed = true
	_load_mark("navigation ready")
	print("Hierarchical nav: %s infantry, %s vehicles (%d ms)" % [nav.hnav_i.stats(), nav.hnav_v.stats(), Time.get_ticks_msec() - tn])


var _staged := false  # build() is waiting a frame between its stages
var _answer_ms := 0
var _stage_was := ""  # (FL_DEBUG_LOAD) the stage under way, and when it began
var _stage_us := 0
var _debug_load := OS.has_environment("FL_DEBUG_LOAD")
## (FL_DEBUG_LOAD) What the view spent on each kind of work while the battle
## loaded, microseconds by key, printed once it has.
static var load_us := {}
static var load_prof := OS.has_environment("FL_DEBUG_LOAD")


static func lacc(key: String, since: int) -> void:
	load_us[key] = int(load_us.get(key, 0)) + Time.get_ticks_usec() - since
	load_n[key] = int(load_n.get(key, 0)) + 1


static var load_n := {}


## (FL_DEBUG_LOAD=1) Prints how long the stage just ended took, as the next
## one is named: where a slow load spends its time. (The loading screen's
## stages, so one name can come up more than once.)
func _stage_took(next: String) -> void:
	if not srv:
		return  # (a client lays nothing out: its own steps are ClientLoad.tick's)
	var now := Time.get_ticks_usec()
	if _stage_us > 0:
		print("LOAD %-32s %6d ms" % [_stage_was, (now - _stage_us) / 1000])
	_stage_was = next
	_stage_us = now


## (a stage of a staged build, on the desktop) Has the window answer the
## system every quarter of a second while the stage lays out the town or the
## woods (several seconds, thousands of things put down): Windows marks a
## window that hasn't answered for five seconds Not Responding. Whatever input
## came in meanwhile is dropped. Nothing in the battle depends on it.
func _answer_window() -> void:
	var now := Time.get_ticks_msec()
	if now >= _answer_ms and not OS.has_feature("web"):
		_answer_ms = now + 250
		DisplayServer.force_process_and_drop_events()


## Between the stages of build() (and of MapGen.generate): tells the loading
## screen, and with a window waits a frame, so the loading bar moves and the
## window answers. Built in one go a battle took half a minute, all in one
## frame: a browser (which runs the game on the page's one thread) calls a page
## like that unresponsive, Windows marks the window Not Responding. The world
## doesn't tick meanwhile, and the stages build exactly what one go did.
## Headless this returns at once, so the build stays one piece; so it does
## for a --scenario test setup on the desktop (small, and its scripted events
## run on timers).
func _breathe(text: String, frac: float) -> void:
	if OS.has_environment("FL_DEBUG_LOAD"):
		_stage_took(text)
	if ahead and not waiting and not abandoned and building and not _given and LocalServer.ahead_stale():
		abandoned = true
		return
	if _pump.is_valid():
		_pump.call()
	if LocalServer.child:
		# Generation blocks the child loop; publish here so the launcher can show each stage.
		LocalServer._write(".progress", {"text": text, "frac": frac})
	build_stage.emit(text, frac)
	if _staged and is_inside_tree():
		await get_tree().process_frame


# --- environment ------------------------------------------------------------

## The sky, the ground and the batch the men are drawn by. (A client's, a
## piece a frame: _view_staged.)
func _build_view_base() -> void:
	Pictures.hold()
	if not InfantryAssets.gameplay_model.is_empty():
		for gun in ViewmodelRifle.of_side(local_team) + ViewmodelRifle.THROWN:
			ViewmodelRifle.hold(gun)
		FirstPersonArms.keep()
	atmo = Atmosphere.new()
	atmo.name = "Atmosphere"
	add_child(atmo)
	await atmo.setup(self, _view_staged)
	# Initial troops register with the same view batch as reinforcements.
	soldier_view = SoldierViewBatch.new()
	soldier_view.world = self
	add_child(soldier_view)
	if not srv and atmo.grass:
		atmo.grass.set_process(false)  # (grown once, on the finished ground: ClientLoad._load_done)


## (a client's view being built, _view_staged) A frame of the loading screen
## between its pieces. Nothing ticks meanwhile, and no-one's word reaches it.
var _view_staged := false


func _view_breath(after := "") -> void:
	if _view_staged and is_inside_tree():
		match after:
			"sky": build_stage.emit("Preparing terrain materials", 0.10)
			"ground": build_stage.emit("Preparing light and vegetation", 0.11)
			"sky and ground": build_stage.emit("Preparing units", 0.12)
			"unit shade": build_stage.emit("Preparing controls", 0.13)
			"hud": build_stage.emit("Requesting battlefield", 0.14)
		if _debug_load and after != "":
			print("LOAD view: %-24s %5d ms" % [after, (Time.get_ticks_usec() - _breath_us) / 1000])
		await get_tree().process_frame
		_breath_us = Time.get_ticks_usec()


var _breath_us := 0  # (FL_DEBUG_LOAD) when the last piece of the view began


func _try_focus() -> void:
	if focused or cam == null:
		return
	if not mission_info.is_empty() and mission_info.get("focus") != null and local_team >= 0:
		cam.focus(mission_info.focus)
		cam.set_heading(float(mission_info.get("fyaw", 0.0)))
		focused = true
		return
	for st in structures:
		if st.skind == StructureKind.FOB and (st.team == local_team or local_team < 0):
			cam.focus(st.position + Vector3(0, 0, 10 if st.team == 0 else -10))
			if local_team == 1:
				cam.set_heading(PI)
			focused = true
			return


# --- entity lifecycle -----------------------------------------------------------

func _make(kind: String) -> Entity:
	match kind:
		"soldier":
			return Soldier.new()
		"structure":
			return Structure.new()
		"vehicle":
			return Vehicle.new()
		"projectile":
			return Projectile.new()
		"drone":
			return Drone.new()
		"pet":
			return Pet.new()
	push_error("Unknown entity kind: " + kind)
	return Entity.new()


## Every man's upkeep in one native pass (SoldierBody.upkeep_all), then the
## GDScript tick of each man it leaves one to: a man settled where he is
## with nothing to do this tick (most men in a firefight, most ticks) has
## none.
## Hands the soldiers' native walking step (SoldierBody.walk) its own copies
## of the map's cell arrays for the soldier loop: the map doesn't write them
## there (a battle's ground changes between loops, by the cover jobs, shells
## and builders), and if it ever does, TerrainMap lets them go
## (ground_written) and the step after it is the script's. The trench works
## are read from their table as it stands.
func bind_ground() -> void:
	var t := terrain
	if t == null or nav == null:
		ground_view.release()
		SoldierBody.walk_on(null)
		return
	ground_view.hold(TerrainMap.N, TerrainMap.H, t.base, t.ford, t.trench, t.crater, t.rubble, t.riprap, t.woods, t.slopes,
			not t.landform.heights.is_empty(), _trench_hash, SCELL, nav.step_cells)
	SoldierBody.walk_on(ground_view)


## The map's cells changed: the soldiers' step lets its copies go.
func ground_written() -> void:
	ground_writes += 1
	if ground_view.is_held():
		ground_view.release()


func _check_ground() -> void:
	var t := terrain
	if ground_view.is_held() and not ground_view.still_the_maps(t.base, t.ford, t.trench, t.crater, t.rubble, t.riprap,
			t.woods, t.slopes):
		push_error("the map's cells changed in the soldier loop without TerrainMap.ground_written")


const MEN_TICK := 1  # (as in soldier_body.rs, MEN_*)
const MEN_DOING := 2
const MEN_WEAPON := 3
const MEN_WRITE := 4
const MEN_WALKED := 5
const MEN_WEAPON_MOVING := 6


## Each man's tick, in turn (the rows of `men` are those upkeep_all was given):
## as far as their bodies can run them, to the next who needs his script, and
## on from him (SoldierBody.run_men).
var men_space: PhysicsDirectSpaceState3D  # what the men's ticks ask of the physics (while they run)
func _men_in_turn(men: Array[Soldier], dt: float, space: PhysicsDirectSpaceState3D) -> void:
	var hilly := not terrain.landform.heights.is_empty()
	men_space = space
	var k := 0
	while true:
		# (asked afresh each time: a man's tick may change the ground or the water)
		var due := SoldierBody.run_men(k, dt, time, terrain.heights_rev, hilly, water.version if water else -1, door_cells, space)
		if due == 0:
			break
		k = due & 0xffffff
		var e: Soldier = men[k]
		match due >> 24 & 0xff:
			MEN_DOING:
				e._update_doing()
				continue  # (and on with the same man)
			MEN_TICK:
				e.sim_after_upkeep(dt, 1)
			MEN_WEAPON:
				e.sim_from_weapon(dt, false)
			MEN_WEAPON_MOVING:
				e.sim_from_weapon(dt, true)
			MEN_WALKED:
				e.sim_from_walk(dt)
			MEN_WRITE:
				e.stood(due >> 32)
		k += 1


func _soldiers_tick(dt: float) -> void:
	bind_ground()
	var men := soldiers.duplicate()
	SoldierBody.upkeep_all(soldier_rows(), dt, time)
	_men_in_turn(men, dt, get_world_3d().direct_space_state)
	if has_view:
		SoldierBody.ip_capture_all(soldier_rows())  # (where each is drawn between ticks from)
	SoldierBody.finish_all(_rows, time)  # (what shows of each man: his flags)
	if OS.is_debug_build():
		_check_ground()
	ground_view.release()
	SoldierBody.walk_on(null)


func spawn(kind: String, props: Dictionary) -> Entity:
	var e := _make(kind)
	e.world = self
	e.eid = next_eid
	next_eid += 1
	e.srv = true
	e.apply_props(props)
	if e is Structure and is_zero_approx(e.position.y) and e.skind != StructureKind.BRIDGE:
		e.position.y = terrain.landform.height(e.position)
	if e is Soldier or (e is Vehicle and not e.is_boat()):
		e.position.y = maxf(e.position.y, ground_y(e.position))
	e.name = "E%d" % e.eid
	_register(e)
	add_child(e)
	e.on_spawned()
	if has_view and loaded and e is Structure:
		# (what a timer's deferred call puts up comes after this frame's moves
		# have gone to the renderer: a fallen wall's rubble was drawn for a frame
		# at the map's origin)
		e.propagate_call(&"force_update_transform")
	if e is Vehicle and battle:
		battle.vehicle_fielded(e)
	if e is Structure:
		_shash_add(e)
		terrain.structure_changed(e, true)
		if structure_view:
			structure_view.add(e)
	if recording and not recording.stopped:
		recording.births.append([e.eid, kind, e.get_props().duplicate(true)])
	if not ready_peers.is_empty():
		replication.pend_spawn.append([e.eid, kind])
	if _staged:
		_answer_window()
	return e


## The men's rows in their bodies' table, in the order of `soldiers`.
func soldier_rows() -> PackedInt32Array:
	if _rows.size() != soldiers.size():  # (soldiers added or dropped other than by _register)
		_rows.resize(soldiers.size())
		for k in soldiers.size():
			_rows[k] = soldiers[k].body.slot()
	return _rows


func refresh_owned_structure(e: Structure) -> void:
	if not entities.has(e.eid) or e.gone:
		return
	if e.team >= 0:
		if not e in owned_structures:
			owned_structures.append(e)
	else:
		owned_structures.erase(e)


func _register(e: Entity) -> void:
	entities[e.eid] = e
	if e is Soldier:
		e.body.eid = e.eid
		soldiers.append(e)
		Soldier.lineup_rev += 1
		_rows.append(e.body.slot())
		if soldier_view:
			soldier_view.prepare(e.utype, e.team)
	elif e is Vehicle:
		vehicles.append(e)
		_traffic_tick = -1
	elif e is Structure:
		structures.append(e)
		if MINIMAP_KINDS.has(e.skind):
			minimap_rev += 1
		# New earth banks bury plants that are already streamed into the view,
		# and a new helipad's downwash strips them off its pad and bed.
		if e.skind in [StructureKind.BUNKER, StructureKind.HELIPAD] and not building and atmo and atmo.grass:
			atmo.grass.request_rebuild(0.2)
		refresh_owned_structure(e)
		mark_static_dirty(e)
		if e.skind in Structure.SIM_KINDS:
			sim_structures.append(e)
		if e.skind in Vantage.KINDS:
			vantages.append(e)
		if e.skind == StructureKind.FOB:
			fob_structures.append(e)
		elif e.skind == StructureKind.BRIDGE:
			bridge_structures.append(e)
	elif e is Projectile:
		projectiles.append(e)
		refresh_smoke_projectile(e)
	elif e is Drone:
		drones.append(e)
	elif e is Pet:
		pets.append(e)


func refresh_smoke_projectile(e: Projectile) -> void:
	grenades.changed()
	if combat:
		combat.smoke_changed()
	if e.ptype == ProjectileKind.SMOKE and not e.gone:
		if not e in smoke_projectiles:
			smoke_projectiles.append(e)
	else:
		smoke_projectiles.erase(e)


func despawn(e: Entity) -> void:
	if e == null or e.gone:
		return
	e.gone = true
	if grid:
		grid.forget(e)
	entities.erase(e.eid)
	for pending: Dictionary in replication.unrevealed.values():
		pending.erase(e.eid)
	if e is Soldier:
		_forget_soldier(e as Soldier)
	elif e is Vehicle:
		vehicles.erase(e)
		_traffic_tick = -1
	elif e is Structure:
		_forget_structure(e as Structure)
	elif e is Projectile:
		_forget_projectile(e as Projectile)
	elif e is Drone:
		drones.erase(e)
	elif e is Pet:
		pets.erase(e)
	e.on_despawn()
	if recording and not recording.stopped:
		recording.deaths.append(e.eid)
	if srv and not ready_peers.is_empty():
		replication.pend_despawn.append(e.eid)
	# Keep the object alive for a while so stale references elsewhere can
	# still read `gone` instead of touching a freed instance.
	e.visible = false
	e.set_process(false)
	_graveyard.append([e, time + 240.0])
	remove_child.call_deferred(e)


## (despawn) A man out of the battle's lists, his row and his squad.
func _forget_soldier(e: Soldier) -> void:
	soldiers.erase(e)
	Soldier.lineup_rev += 1
	var row := _rows.find(e.body.slot())
	if row >= 0:
		_rows.remove_at(row)
	# out of his squad now: nothing may touch him once he's freed
	if e.squad and is_instance_valid(e.squad):
		e.squad.members.erase(e)


## (despawn) A structure out of the views, the lists, the static state
## kept for replays and joins, the hash and the cover map.
func _forget_structure(e: Structure) -> void:
	if structure_view:
		structure_view.remove(e)
	structures.erase(e)
	if MINIMAP_KINDS.has(e.skind):
		minimap_rev += 1
	if e.skind in [StructureKind.BUNKER, StructureKind.HELIPAD] and not building and atmo and atmo.grass:
		atmo.grass.request_rebuild(0.2)
	if recording:
		recording.dirty_static(e.eid)
	owned_structures.erase(e)
	replication.dirty_static.erase(e.eid)
	sim_structures.erase(e)
	fob_structures.erase(e)
	bridge_structures.erase(e)
	vantages.erase(e)
	_shash_remove(e)
	if terrain:
		terrain.structure_changed(e, false)


## (despawn) A projectile out of the lists (smoke clears the sight lines).
func _forget_projectile(e: Projectile) -> void:
	projectiles.erase(e)
	grenades.changed()
	if e.ptype == ProjectileKind.SMOKE and combat:
		combat.smoke_changed()
	smoke_projectiles.erase(e)


var _graveyard: Array = []
var _timers: Array[SceneTreeTimer] = []  # (see timer)
var _grave_t := 0.0


## (view) An entity cleared away within the last few minutes, by its id (or null).
func gone_entity(eid: int) -> Entity:
	for i in range(_graveyard.size() - 1, -1, -1):
		var e: Variant = _graveyard[i][0]
		if is_instance_valid(e) and e.eid == eid:
			return e
	return null


## (host) FL_DEBUG_ROCKETS: rounds fired across the camera's focus for a render (DebugRockets).
var _debug_rockets := DebugRockets.from_env()


func _sweep_graveyard() -> void:
	while not _graveyard.is_empty() and _graveyard[0][1] < time:
		var e: Variant = _graveyard.pop_front()[0]
		if is_instance_valid(e):
			if e.is_inside_tree():
				e.queue_free()
			else:
				e.free()


## A timer for this battle's own scripted moments (the scenarios' waves and
## strikes): the tree's timer, so it runs exactly as one asked of the tree, but
## let go of when the battle ends, so a timer still running then doesn't call
## into a battle that's gone.
func timer(sec: float, process_always := true, process_in_physics := false, ignore_time_scale := false) -> SceneTreeTimer:
	var t := get_tree().create_timer(sec, process_always, process_in_physics, ignore_time_scale)
	_timers.append(t)
	return t


func _exit_tree() -> void:
	# the scripted moments still to come won't: they'd act on a battle that's gone
	for t: SceneTreeTimer in _timers:
		for c: Dictionary in t.timeout.get_connections():
			t.timeout.disconnect(c.callable)
	_timers.clear()
	if orders:
		orders.end(self, -1)  # (left before the end: the battle stops here)
	# (the trees' shapes stay for the next battle: TreeModels.warm_tree_shapes)
	# (left while the ground was still being laid out: it works on this world's maps)
	client_load.stop_workers()
	for it: Variant in _graveyard:
		if is_instance_valid(it[0]) and not it[0].is_inside_tree():
			it[0].free()
	_graveyard.clear()
	# a squad and the plan it is part of hold each other: let both go
	for sq: Squad in squads.values():
		sq.plan = null
		sq.ambush_plan = null
	# and the water's rip rap holds the water that holds it (and through it the
	# ground: the whole battle's maps, kept to the end otherwise)
	if water != null and water.riprap != null:
		water.riprap.water = null


func entity(id: int) -> Entity:
	return entities.get(id)


## Ground height at p: the duckboards, a metre down, inside a finished trench.
func ground_y(p: Vector3) -> float:
	if water and not water.deck.is_empty() and water.on_deck(p):
		return 0.06  # on a bridge deck, over the water
	var depth := trench_depth(p)
	if depth > 0.0:
		var inset := INF
		for st: Structure in _trenches_at(p):
			if st.gone or st.trench_depth() <= 0.0:
				continue
			var seg := TrenchNet.seg_of(st)
			inset = minf(inset, TrenchNet.sd_seg(seg[0], seg[1], p))
			var recess := TrenchNet.recess_of(st)
			if not recess.is_empty():
				inset = minf(inset, TrenchNet.sd_seg(recess[0], recess[1], p))
		var step := 0.3 if depth >= 1.0 and inset > -0.4 else minf(0.15, depth * 0.125)
		return terrain.landform.height(p) - depth + step
	return terrain.deform_at(p) if terrain else 0.0


func trench_depth(p: Vector3, margin := 0.05) -> float:
	if _trench_hash.is_empty():
		return 0.0
	var depth := 0.0
	for st: Structure in _trenches_at(p):
		if is_instance_valid(st) and not st.gone:
			depth = maxf(depth, TrenchNet.depth_at(st, p, self, margin))
	return depth


func in_trench(p: Vector3) -> bool:
	return not _trench_hash.is_empty() and trench_depth(p) >= 0.6


## Why `team` can't put up a `kind` at `pos` facing `yaw`, or "" if it can
## (BuildSites): the client's placement ghost and the server's validation ask
## the same. anywhere: as god mode puts one down, with no FOB to build from.
func placement_error(team: int, kind: String, pos: Vector3, yaw: float, anywhere := false) -> String:
	return BuildSites.error(self, team, kind, pos, yaw, anywhere)


func push_props(e: Entity, d: Dictionary) -> void:
	if e is Structure and structure_view:
		structure_view.unbatch(e)
		if d.has("pos"):
			structure_view.remove(e)
			structure_view.add(e)
	if recording:
		recording.changed(e.eid, d)
	if not _join_touched.is_empty():
		_join_touch(e)
	if not srv or ready_peers.is_empty():
		return
	var cur: Dictionary = replication.pend_props.get(e.eid, {})
	cur.merge(d, true)
	replication.pend_props[e.eid] = cur


func fx_event(ev: Array) -> void:
	if recording and not recording.stopped:
		recording.events.append(ev.duplicate(true))
	if has_view:
		fx.play(ev)
	if srv and not ready_peers.is_empty():
		replication.pend_fx.append(ev)


## (host) Something worth talking about later happened to one of a side's men.
func remember(team: int, kind: int, a: Soldier, b_name := "") -> void:
	if a == null or team < 0:
		return
	var mem: Array = memories[1 if team == 1 else 0]
	mem.append([time, kind, a.eid, a.sname, b_name, 0])
	if mem.size() > 16:
		mem.pop_front()
	stat("memory")


## (host) A feeling shows over a man's head for a few seconds on every client
## that can see him: grief, fear, resolve, a heart (Personality.MOOD_*).
func emote(e: Entity, kind: int) -> void:
	if e == null:
		return
	fx_event([Fx.EMOTE, e.eid, kind])
	stat("emote_sent")


static var _debug_say := OS.has_environment("FL_DEBUG_SAY")


func say(e: Entity, text: String) -> void:
	fx_event([Fx.SAY, e.eid, text])
	if _debug_say and e is Soldier:
		var s: Soldier = e
		print("SAY t=%.1f %s [%s] %s" % [time, s.sname, Personality.describe(s.pers, s.team), text])


# --- server tick ------------------------------------------------------------------

func _physics_process(dt: float) -> void:
	if driven:
		return
	# Physical contacts need smaller steps than the battle AI and replication.
	var step := SIMULATION_STEP * Engine.time_scale
	if step <= 0.0: return
	_simulation_pending += dt
	while _simulation_pending + 1e-9 >= step:
		_simulation_pending = maxf(0.0, _simulation_pending - step)
		_simulate(step)
	if adviser and (srv or loaded):
		adviser.tick()  # (the player's own: on the host and on a client alike; it paces itself)


## Battle ticks a second of real time, at the battle's speed.
func sim_hz() -> float:
	return Engine.time_scale / SIMULATION_STEP


func simulation_fraction() -> float:
	if Engine.time_scale <= 0.0: return 0.0
	var between_ticks := Engine.get_physics_interpolation_fraction() * Engine.time_scale / Engine.physics_ticks_per_second
	return clampf((_simulation_pending + between_ticks) / (SIMULATION_STEP * Engine.time_scale), 0.0, 1.0)


func _simulate(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	sim_ticks += 1
	# (a client loading works through the cover map under the loading screen
	# instead, by the time it takes rather than by the tick: ClientLoad.tick)
	if terrain and loaded:
		terrain.tick(2500)
	_grave_t -= dt
	if _grave_t <= 0.0:
		_grave_t = 5.0
		_sweep_graveyard()
	if not srv:
		_client_tick(dt)
		return
	# A private battle begins once its renderer has built the initial world.
	# Network flushing continues, so loading never advances combat unseen.
	if orders:
		orders.tick(self, dt, _local_loading)
	if _local_loading:
		replication.flush()
		return
	if tick_hook.is_valid():
		tick_hook.call()
	time += dt
	var tp := _p("terrain + cleanup", t0)
	if recording:
		recording.before_tick()
	replication.flush()
	tp = _p("network", tp)
	nav.take_paths()
	tp = _p("pathing", tp)
	nav.update_hier()
	tp = _p("navigation rebuild", tp)
	_rebuild_uhash()
	tp = _p("spatial hash", tp)
	combat.land_cannon_rounds()
	if pilot:
		pilot.host_tick()
		if late_hook.is_valid():
			late_hook.call()
		pilot.local_tick(dt)
	_soldiers_tick(dt)
	tp = _p("soldiers", tp)
	for e: Structure in sim_structures.duplicate():
		if not e.gone:
			e.sim(dt)
	tp = _p("structures", tp)
	fires.tick(dt)
	combat.smoke_changed()  # (the smoke rolling off the fires is drawn afresh)
	if leftovers:
		leftovers.tick(dt)
	flares.tick()
	if _debug_rockets:
		_debug_rockets.tick(self)
	tp = _p("fire", tp)
	for arr: Variant in [vehicles.duplicate(), projectiles.duplicate(), drones.duplicate(), pets]:
		for e: Variant in arr:
			if not e.gone:
				e.sim(dt)
				if has_view and e is Vehicle:
					e.ip_capture()
	defence.tick()
	tp = _p("vehicles+projectiles", tp)
	for sq: Squad in squads.values():
		sq.tick(dt)
	tp = _p("squads", tp)
	rules.tick(dt)
	battle.tick(dt)
	tp = _p("rules + fog", tp)
	for c: Variant in commanders:
		c.tick(dt)
	if delegation:
		delegation.tick(dt)
	if mission:
		mission.tick(dt)
	tp = _p("AI commanders", tp)
	if recording:
		recording.after_tick()
	tp = _p("replay recording", tp)
	battle_ticks += 1
	_snap_t -= dt
	if _snap_t <= 0.0:
		_snap_t = 1.0 / 15.0
		replication.send_snapshots()
	tp = _p("snapshots", tp)
	_send_team_info(dt)
	_reveal_t -= dt
	if _reveal_t <= 0.0:
		_reveal_t = 0.4
		replication.reveal_pass()
	tp = _p("team + reveal", tp)
	nav.send_paths()  # (searched for while the next tick is waited for: see Nav)
	_p("route orders", tp)
	_note_tick_cost(t0, dt)


## (_simulate, a client) Its clock follows the host's snapshots; what
## came in is counted; its own hands on a vehicle are ticked.
func _client_tick(dt: float) -> void:
	if not settings.get("replay", false):
		time = minf(time + dt, _snapshot_time + 0.1)
	_net_in_t += dt
	if _net_in_t >= 1.0:
		net_in_bps = _net_in / _net_in_t
		_net_in = 0.0
		_net_in_t = 0.0
	if pilot:
		pilot.local_tick(dt)


## (_simulate, host) Each side's summary to the players, twice a second
## (an observer gets both, a player his own side's).
func _send_team_info(dt: float) -> void:
	_team_t -= dt
	if _team_t <= 0.0:
		_team_t = 0.5
		team_info = rules.team_summary()
		for p: Variant in ready_peers:
			var view := replication.view_of(p)
			if view < 0:
				rpc_id(p, "_rpc_team", team_info)
			else:
				var mine := [{}, {}]
				mine[view] = team_info[view]
				rpc_id(p, "_rpc_team", mine)


## (_simulate, host) What the tick cost, smoothed and measured, and the
## bytes it sent.
func _note_tick_cost(t0: int, dt: float) -> void:
	tick_ms = lerpf(tick_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	prof["TOTAL"] = tick_ms
	sim_usec += Time.get_ticks_usec() - t0
	if measure_ticks:
		var elapsed := (Time.get_ticks_usec() - t0) / 1000.0
		measured_ticks.append(elapsed)
		if elapsed > float(measured_worst_tick.get("total_ms", 0.0)):
			measured_worst_tick = {"time": time, "total_ms": elapsed, "systems_ms": _measured_tick_systems.duplicate()}
	net_out_bps = lerpf(net_out_bps, replication.bytes_out / maxf(dt, 0.001), 0.05)
	replication.bytes_out = 0.0


## Profiling helper: accumulates a smoothed per-tick cost for a named system.
## Client-side (view) profiling: microseconds per system, summed each frame.
## PerfProbe takes these and sets them back to zero: the totals every frame,
## each system's own every half second (every frame once someone's looking).
var vprof := {}
var measure_ticks := false
var measure_details := false
var measured_ticks: Array[float] = []
var measured_systems := {}
var measured_worst_tick := {}
var _measured_tick_systems := {}
var measured_details := {}
var measured_detail_max := {}
var measured_views := {}
var frame_views := {}  # (measuring) this frame's view costs so far, ms: FrameAnatomy takes them at the end of the frame


func detail(key: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	var elapsed := (now - since) / 1000.0
	measured_details[key] = float(measured_details.get(key, 0.0)) + elapsed
	measured_detail_max[key] = maxf(float(measured_detail_max.get(key, 0.0)), elapsed)
	return now
var vp_usec := 0
var prof_raw := {}
var sim_usec := 0  # simulation time accumulated since the overlay last read it
var vprof_avg := {}


func vp(key: String, since: int) -> void:
	var elapsed := Time.get_ticks_usec() - since
	if load_prof:
		lacc("vp: " + key, since)
	vprof[key] = int(vprof.get(key, 0)) + elapsed
	vp_usec += elapsed
	if measure_ticks:
		measured_views[key] = float(measured_views.get(key, 0.0)) + elapsed / 1000.0
		frame_views[key] = float(frame_views.get(key, 0.0)) + elapsed / 1000.0


func _p(key: String, since: int) -> int:
	var now := Time.get_ticks_usec()
	var ms := (now - since) / 1000.0
	prof[key] = lerpf(float(prof.get(key, 0.0)), ms, 0.05)
	prof_raw[key] = float(prof_raw.get(key, 0.0)) + ms
	if measure_ticks:
		measured_systems[key] = float(measured_systems.get(key, 0.0)) + ms
		_measured_tick_systems[key] = ms
	return now


func mark_static_dirty(e: Entity) -> void:
	if not _join_touched.is_empty():
		_join_touch(e)
	if recording and not recording.stopped:
		recording.dirty_static(e.eid)
	if srv and not e.gone and (not ready_peers.is_empty() or replication.measuring):
		replication.dirty_static[e.eid] = e


# --- client RPCs ---------------------------------------------------------------------


@rpc("any_peer", "call_remote", "reliable")
func _client_loaded() -> void:
	if srv and multiplayer.get_remote_sender_id() in ready_peers:
		Net._long_timeout(multiplayer.get_remote_sender_id(), false)
		if LocalServer.child:
			if _local_loading:
				for job: Array in nav._path_jobs.values():
					job[6] = Time.get_ticks_msec()
			_local_loading = false

@rpc("any_peer", "call_remote", "reliable")
func _client_ready() -> void:
	if not srv:
		return
	var p := multiplayer.get_remote_sender_id()
	if p in ready_peers:
		# (again: it has all of the battlefield it was sent, see ClientLoad.tell_had)
		_join_had[p] = true
		_stay_on_the_line(false)
		return
	# only players the lobby let in (not a peer that never said who it was)
	if not Net.players.has(p):
		return
	if _joining.has(p):
		return
	var t0 := Time.get_ticks_usec()
	var view := replication.view_of(p)
	# A battle's buildings, trees and walls are thousands of records, 15 us
	# each: made all in one frame they held the host's picture, and every
	# player's battle, a tenth of a second and more whenever someone joined.
	# So they're written up a few milliseconds a frame beforehand, and in the
	# frame the battlefield is sent only what changed meanwhile is written
	# again (a local server's one player is still loading: done at once).
	var pre := {}
	if not LocalServer.child:
		_joining[p] = true
		_join_touched[p] = {}
		pre = await _join_prepare(view)
		var touched: Dictionary = _join_touched.get(p, {})
		_joining.erase(p)
		_join_touched.erase(p)
		if not is_inside_tree() or not srv or not Net.players.has(p) or not multiplayer.has_multiplayer_peer() \
				or not p in multiplayer.get_peers() or p in ready_peers:
			return
		for eid: Variant in touched:
			pre.erase(eid)
	var t_send := Time.get_ticks_usec()
	var kn := {}
	replication.known[p] = kn
	replication.unrevealed[p] = {}
	var recs := []
	for e: Variant in entities.values():
		if not Replication.can_know(e, view):
			(replication.unrevealed[p] as Dictionary)[e.eid] = e
			continue
		var rec: Variant = pre.get(e.eid)
		recs.append(rec if rec != null else _join_rec(e, view))
		kn[e.eid] = true
	# the battlefield as it stands, packed small (see Joining): the ground first,
	# so the client lays its water out while the rest comes in, then everything
	# on it, then word that that's all there is
	var sent := 0
	var pk := _pack({"n": recs.size(), "water": water.to_dict(), "roads": roads, "decor": decor, "town": town_rect, "kinds": terrain.base, "landform": terrain.landform.heights})
	rpc_id(p, "_rpc_join_map", pk)
	sent += (pk[1] as PackedByteArray).size()
	for i in range(0, recs.size(), JOIN_PACK):
		pk = _pack(recs.slice(i, i + JOIN_PACK))
		rpc_id(p, "_rpc_join_ents", pk)
		sent += (pk[1] as PackedByteArray).size()
	if OS.has_environment("FL_DEBUG_NET"):
		print("JOIN sent peer %d %d entities in %d kB (%.1f ms, %.1f ms of it in the frame it went)" % [p, recs.size(), sent / 1024,
				(Time.get_ticks_usec() - t0) / 1000.0, (Time.get_ticks_usec() - t_send) / 1000.0])
	ready_peers.append(p)
	if LocalServer.child and not _pump.is_valid():
		_stay_on_the_line(true)
	if _pump.is_valid():
		# (answered while the build goes on: the word that that's all waits
		# for the end of it, so the player can't finish loading, and give an
		# order, before the routes it would follow are there)
		_join_held.append(p)
	else:
		_join_finish(p)


var _joining := {}  # (host) peers whose battlefield is being written up (_join_prepare)
var _join_touched := {}  # (host) for each of them, the entities changed meanwhile (push_props, mark_static_dirty)
const JOIN_PREP_US := 3000  # (us) of a frame spent writing up a joining peer's battlefield


## (host) The records of the battle's structures for a peer about to be sent
## the battlefield, a few milliseconds of them a frame. Records of anything
## that changes meanwhile are thrown away and written again at the end.
func _join_prepare(view: int) -> Dictionary:
	var out := {}
	var todo: Array = structures.duplicate()
	var t := Time.get_ticks_usec()
	for it: Variant in todo:
		if not is_instance_valid(it):
			continue
		var e: Structure = it
		if not e.gone and Replication.can_know(e, view):
			out[e.eid] = _join_rec(e, view)
		if Time.get_ticks_usec() - t > JOIN_PREP_US:
			await get_tree().process_frame
			if not is_inside_tree():
				return {}
			t = Time.get_ticks_usec()
	return out


## (host) Something a joining peer's records already hold has changed.
func _join_touch(e: Entity) -> void:
	for p: Variant in _join_touched:
		(_join_touched[p] as Dictionary)[e.eid] = true


## (a local server) While its player is being sent the battlefield it comes
## round every couple of milliseconds, not thirty times a second: the pieces
## go out a lot at a time, the next when the player's copy says the last
## arrived, and each of those words waited a thirtieth of a second for this
## end to hear it. Back to its idle pace once the copy has it all (or, the
## copy gone quiet, after a few seconds).
func _stay_on_the_line(on: bool) -> void:
	if not LocalServer.child:
		return
	if on:
		Engine.max_fps = 500
		get_tree().create_timer(LINE_HELD_S, true, false, true).timeout.connect(_stay_on_the_line.bind(false))
	elif Engine.max_fps == 500:
		Engine.max_fps = Engine.physics_ticks_per_second


const LINE_HELD_S := 6.0


## The end of a peer's join: word that that's all there is, and the mission
## or the outcome if there is one.
func _join_finish(p: int) -> void:
	rpc_id(p, "_rpc_join_end")
	if mood != Atmosphere.pick_mood(settings):
		rpc_id(p, "_rpc_mood", mood)
	if not mission_info.is_empty():
		rpc_id(p, "_rpc_mission", mission_info)
	if winner >= 0:
		# (joining, or back, after it was decided: the after-action report and
		# the end screen)
		rpc_id(p, "_rpc_report", battle.report(-1))
		rpc_id(p, "_rpc_over", winner)


var _join_held: Array[int] = []  # peers sent the battlefield mid-build, their join's end held (see build)
var _join_had := {}  # those of them that have said they have all of it (see ClientLoad.tell_had)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn(arr: Array) -> void:
	for it: Variant in arr:
		client_load.queue_ent(int(it[0]), String(it[1]), it[2], it[3] if it.size() > 3 else PackedByteArray())
	if loaded and not focused:
		_try_focus()


@rpc("authority", "call_remote", "reliable")
func _rpc_despawn(ids: Array) -> void:
	for id: Variant in ids:
		_spawn_states.erase(id)
		snap_reader.forget(id)
		var e: Entity = entities.get(id)
		if e:
			despawn(e)
		elif client_load.queued.has(id):
			# gone before we got round to building it
			(client_load.queued[id] as Array)[1] = ""
			client_load.queued.erase(id)


@rpc("authority", "call_remote", "reliable")
func _rpc_props(d: Dictionary) -> void:
	for id: Variant in d:
		var e: Entity = entities.get(id)
		if e:
			var moved: bool = e is Structure and structure_view != null and (d[id] as Dictionary).has("pos")
			if moved:
				structure_view.remove(e)
				e.set_view_active(false)
			e.apply_props(d[id])
			if moved:
				structure_view.add(e)
		elif client_load.queued.has(id):
			# (still waiting to be built: it's built as it is now)
			((client_load.queued[id] as Array)[2] as Dictionary).merge(d[id], true)


var snap_reader := SnapshotReader.new()  # (client) every entity's record, as the snapshots have it


## What changed since the last snapshots (Replication.changes).
@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_snap(data: PackedByteArray) -> void:
	var started := Time.get_ticks_usec()
	if not _take_clock(data):
		return
	var news := snap_reader.take(data)
	var b := StreamPeerBuffer.new()
	b.data_array = snap_reader.records()
	for i in range(0, news.size(), 3):
		_take_record(news[i], b, news[i + 1], news[i + 2])
	# most of what changes is men walking and looking about: no need to read
	# the rest of such a man again
	var stirred := snap_reader.stirred()
	var places := snap_reader.places()
	var bearings := snap_reader.bearings()
	var fire := snap_reader.fire()
	for i in stirred.size():
		var s: Soldier = entities.get(stirred[i])
		if s:
			s.net_pos = places[i]
			s.net_yaw = bearings[i]
			s.supp_net = fire[i]
		elif client_load.queued.has(stirred[i]):
			_spawn_states[stirred[i]] = snap_reader.state(stirred[i])
	vp("snapshot decode", started)


## A snapshot of whole records (Replication.build_snapshot): a recorded
## battle's.
func take_whole_snapshot(data: PackedByteArray) -> void:
	if not _take_clock(data):
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	var at := 4
	while at + 5 <= data.size():
		var ln := data[at + 4]
		if at + 5 + ln > data.size():
			return
		_take_record(data.decode_u32(at), b, at + 5, ln)
		at += 5 + ln


## The host's clock, at the head of every snapshot. False if there's none.
func _take_clock(data: PackedByteArray) -> bool:
	_net_in += data.size()
	if data.size() < 4:
		return false
	# Loading time and a slow host must not advance the client's battle clock.
	var snapshot_time := data.decode_float(0)
	if not is_finite(snapshot_time) or snapshot_time < 0.0:
		return false
	_snapshot_time = snapshot_time
	time = _snapshot_time
	snaps_in += 1
	return true


## One entity's whole record, `ln` bytes at `at` (none: out of our sight).
func _take_record(id: int, b: StreamPeerBuffer, at: int, ln: int) -> void:
	var e: Entity = entities.get(id)
	if e:
		if ln > 0:
			b.seek(at)
			e.read_state(b)
		elif local_team >= 0:
			e.vis_mask &= ~(1 << local_team)
	elif client_load.queued.has(id):
		_spawn_states[id] = b.data_array.slice(at, at + ln)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _rpc_fx(evs: Array) -> void:
	# (nobody sees them under the loading screen, and a crater dug meanwhile
	# would be dug into ground still being laid out: ClientLoad._lay_ground)
	if not has_view or not loaded:
		return
	for ev: Variant in evs:
		fx.play(ev)


## (reliable, on a channel of its own: in a big battle a side's summary runs
## past one packet, and an unreliable one that size is lost whole whenever any
## of its pieces is; twice a second, it never queues up behind the snapshots)
@rpc("authority", "call_remote", "reliable", 3)
func _rpc_team(d: Array) -> void:
	team_info = d


## (host) Turns the battle's weather to `m` (a mood: time of day and weather),
## for every player at once. Night shortens sight and rain damps the fires
## from this tick on, as if the battle had begun in it. False if it can't.
func set_mood(m: String) -> bool:
	if not srv or not Atmosphere.MOODS.has(m) or m == mood:
		return false
	take_mood(m)
	replication.to_ready("_rpc_mood", m)
	return true


## The battle's weather is now `m` (the host's set_mood; a replay's frame).
func take_mood(m: String) -> void:
	if not Atmosphere.MOODS.has(m):
		return
	var was := mood
	mood = m
	dark = Atmosphere.is_night(m)
	if fires:
		fires.wet = Atmosphere.is_rain(m)
	if m != was:
		if atmo:
			atmo.set_battle_mood(m)
		mood_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_mood(m: String) -> void:
	take_mood(m)


@rpc("authority", "call_remote", "reliable")
func _rpc_msg(m: Array) -> void:
	_show_msg(m)


## The mission's state (objectives, clocks, the end), from the server.
func set_mission_info(d: Dictionary) -> void:
	mission_info = d
	mission_rx_t = time
	for p: Variant in ready_peers:
		rpc_id(p, "_rpc_mission", d)


@rpc("authority", "call_remote", "reliable")
func _rpc_mission(d: Dictionary) -> void:
	if OS.has_environment("FL_DEBUG_MISSION") and (d.get("objs", []) as Array).size() != (mission_info.get("objs", []) as Array).size():
		print("CLIENT mission %s: %d objectives, over=%d" % [String(d.get("key", "")), (d.get("objs", []) as Array).size(), int(d.get("over", 0))])
	mission_info = d
	mission_rx_t = time
	_try_focus()


## (view) The water's surface, and everything that draws differently by it.
func _water_view(air_later := false) -> void:
	if not has_view or water.is_empty() or atmo == null:
		return
	atmo.build_water(water, air_later)
	if hud and hud.has_method("refresh_minimap"):
		hud.refresh_minimap()


@rpc("authority", "call_remote", "reliable")
func _rpc_roads(r: Array) -> void:
	roads = r
	# A late survey can arrive after the ribbons were laid but before loaded.
	if loaded or client_load.ground_part >= 2:
		_rebuild_roads()


func set_decor(d: Array, r: Rect2) -> void:
	decor = d
	town_rect = r
	if not has_view or OS.has_environment("FL_NO_DECOR"):
		return
	if _decor_node:
		_decor_node.queue_free()
	_decor_node = Decor.new()
	add_child(_decor_node)
	# (a joining player's is built as it comes into view: Decor.build. A
	# measured run's all at once, so none of it is built in the frames measured.)
	_decor_node.build(self, decor, not srv and not settings.has("perf_at"))
	if _road_meshes[2]:
		# (the town's main streets are drawn as wide as the decor says they
		# are: Atmosphere.make_road_mesh)
		_road_meshes[2].queue_free()
		_road_meshes[2] = null
		_rebuild_roads()
	if atmo:
		atmo.set_town(town_rect)
		if atmo.grass:
			atmo.grass.request_rebuild(1.0)


@rpc("authority", "call_remote", "reliable")
func _rpc_over(w: int) -> void:
	winner = w
	game_ended.emit(w)
	_record()
	if hud:
		hud.show_game_over(w)


# --- joining (client) ------------------------------------------------------------------
# A client's world starts empty; the host sends it the battle as it stands once
# it says it's ready (_client_ready), and the client takes it in behind the
# loading screen (ClientLoad). What the stream carries is packed here.

const ENT_KINDS := ["soldier", "structure", "vehicle", "projectile", "drone", "pet"]
const JOIN_PACK := 400  # entities in each message of the join stream
const JOIN_MAX := 1 << 28  # (bytes) more than any battle unpacks to

## The battle as the host had it when we came in is all here and built (the
## host's is from the start).
var loaded := false
var load_frac := 0.0  # (client) how far it has got, 0..1
## (client) Taking the battle in from the host while the loading screen is up.
var client_load := ClientLoad.new(self)
var _load_t0 := 0
var _load_marks: Array = []  # (FL_DEBUG_NET) when each stage was done


## One entity as the join stream carries it: [eid, its kind (ENT_KINDS), props].
## A structure leaves out what a new one has anyway: most of the map is trees,
## walls and floors that nothing has touched, and the client starts from the
## same defaults.
func _join_rec(e: Entity, view: int) -> Array:
	var initial := replication.initial_spawn(e, view)
	var d: Dictionary = initial[2]
	if e is Structure:
		var def := _struct_defaults()
		for k: Variant in def:
			if d.has(k) and typeof(d[k]) == typeof(def[k]) and d[k] == def[k]:
				d.erase(k)
	var ki := ENT_KINDS.find(e.ekind())
	return [e.eid, ki as Variant if ki >= 0 else e.ekind(), d, initial[3]]


static var _sdef := {}


static func _struct_defaults() -> Dictionary:
	if _sdef.is_empty():
		var s := Structure.new()
		_sdef = s.get_props()
		s.free()
	return _sdef


## A value packed for the join stream: [its size, zstd-compressed bytes].
static func _pack(v: Variant) -> Array:
	var raw := var_to_bytes(v)
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


static func _unpack(pk: Array) -> Variant:
	if pk.size() != 2 or not pk[1] is PackedByteArray or int(pk[0]) <= 0 or int(pk[0]) > JOIN_MAX:
		return null
	return bytes_to_var((pk[1] as PackedByteArray).decompress(int(pk[0]), FileAccess.COMPRESSION_ZSTD))


@rpc("authority", "call_remote", "reliable")
func _rpc_join_map(pk: Array) -> void:
	client_load.take_map(pk)


@rpc("authority", "call_remote", "reliable")
func _rpc_join_ents(pk: Array) -> void:
	client_load.take_ents(pk)


@rpc("authority", "call_remote", "reliable")
func _rpc_join_end() -> void:
	client_load.stream_ended()


## (client) Asks the host for the battlefield, a couple of frames after
## the view's been built (see build).
func _ask_for_battlefield() -> void:
	for i in 2:
		await get_tree().process_frame
	# (gone already: the link dropped and this game is on its own again)
	if not is_inside_tree() or not multiplayer.has_multiplayer_peer() or multiplayer.is_server():
		return
	_client_ready.rpc_id(1)
	var line := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if line != null and line.host != null:
		line.host.flush()


var _view_warmed := false


## What the view builds ahead, behind the loading screen, at a second and
## more in one go. A client does it once the battlefield has come: it asks
## for it first thing (see _client_ready), and a frame of a second or two
## while the host's packets were arriving left them unanswered, so the host
## sent them again later and later (the connection's retries back off), and
## now and then the battlefield came in forty seconds late, all at once.
func _view_warm_up() -> void:
	if _view_warmed or not has_view or not is_inside_tree():
		return
	_view_warmed = true
	view_warming = true
	var warm_started := Time.get_ticks_usec()
	if mission == null and String(settings.get("mission", "")) == "" and not settings.get("replay", false):
		# the first supply trucks leave a few seconds in, both sides', a convoy
		# at a time: their models built ahead (VehicleModels.take_spare), here
		# while the battle loads, so the first convoy doesn't stop the picture
		for side in 2:
			VehicleModels.want_spare("truck", side)
		VehicleModels.finish_spares()  # (the menu has most often built them already)
		if not await _warm_frame():
			return
	if not InfantryAssets.gameplay_model.is_empty():
		# The first soldier drawn in full loads the infantry character, its
		# rifle and its clips, a second and more: here, behind the loading
		# screen, not when the first man walks up to the camera. His clips are
		# fitted to the rig first, a few a frame, on a stand-in of him
		# (MixamoClips.prepare): in the one frame he's built, they were half a
		# second of a frozen loading screen.
		if InfantryAssets.gameplay_model == InfantryAssets.SWAT:
			var stand_in := SkinnedRifleman.new()
			stand_in.model_asset = InfantryAssets.gameplay_model
			stand_in.visible = false
			if SoldierGear.ready():
				stand_in.worn = SoldierGear.outfit("rifleman", 0, 1)
			add_child(stand_in)
			var rigged := stand_in.build(MocapCharacter.CLIPS, null)
			while rigged and not SoldierModel.MixamoClips.prepare(stand_in, true, maxi(WARM_SLICE_US, load_spare_us)):
				if not await _warm_frame():
					break
			if is_instance_valid(stand_in):
				stand_in.queue_free()
			if not await _warm_frame():
				return
		var warm := SoldierModel.new()
		warm.host_world = self
		add_child(warm)
		warm.build("rifleman", 0, 1)
		# drawn, not only built, a few frames behind the loading screen, in
		# front of the camera: the shared surface shader's pipelines for a
		# skinned man (his camouflage, his shadow, his rifle) compile here.
		# Built and freed in one frame, he never drew, and on a Mac's first
		# start the first men to walk up froze the battle for three to eight
		# seconds.
		var under: ChuteHands = null
		if cam and cam.cam:
			var eye := cam.cam.global_transform
			warm.global_position = eye.origin - eye.basis.z * 4.0 - Vector3(0, 1.0, 0)
			if FirstPersonArms.has():
				# (and the straps and lines a player's own hands hold on the way down)
				under = ChuteHands.make(0)
				cam.cam.add_child(under)
				under.scale = Vector3.ONE
				under.age = ChuteHands.OPENS + ChuteHands.REACH
				under.pose(0.0, 0.0, 0.0, 50.0)
		var pane: MeshInstance3D = null
		if cam and cam.cam and LightProbes.level() > 0:
			pane = GlassSheen.stand_in()
			cam.cam.add_child(pane)
			pane.position = Vector3(0, 0, -6.0)
		var f0 := Engine.get_frames_drawn()
		while is_instance_valid(warm) and Engine.get_frames_drawn() - f0 < WARM_DRAWN_FRAMES:
			if not await _warm_frame():
				break
		if is_instance_valid(warm):
			warm.queue_free()
		if is_instance_valid(under):
			under.queue_free()
		if is_instance_valid(pane):
			pane.queue_free()
		if hud != null and not settings.get("replay", false) and ViewmodelRifle.has("m4"):
			var room_started := Time.get_ticks_usec()
			await hud.warm_barracks()
			if not is_inside_tree():
				return
			if OS.has_environment("FL_DEBUG_LOAD"):
				print("LOAD view: the barracks warmed in %d ms" % ((Time.get_ticks_usec() - room_started) / 1000))
		if OS.has_environment("FL_DEBUG_LOAD"):
			print("LOAD view: the first soldier warmed in %d ms" % ((Time.get_ticks_usec() - warm_started) / 1000))
	view_warming = false


## (_view_warm_up) True while it's under way: a client's load waits for it.
var view_warming := false
## (loading frames run 100-300 ms on their own: an 8 ms slice spread the clips
## over ~60 of them and held the load ~4 s longer; 40 ms keeps a frame under
## ~70 ms of clip fitting and done in a dozen or so)
const WARM_SLICE_US := 40000
## (_view_warm_up) The frames the first soldier is drawn in.
const WARM_DRAWN_FRAMES := 4


func _warm_frame() -> bool:
	await get_tree().process_frame
	return is_inside_tree()


func _process(_dt: float) -> void:
	if not srv and not loaded:
		client_load.frame()


## (client, loading) What this frame's ClientLoad.tick left of its slice:
## StructureView spends that as well on the scenery in view, so a frame of
## the loading screen does as much once the entities are all in as it did
## while they came.
var load_spare_us := 0


func _load_mark(what: String) -> void:
	loading_ms[what] = Time.get_ticks_msec() - _load_started
	if settings.has("perf_at") and not LocalServer.session.is_empty():
		LocalServer._write(".load" if srv else ".view-load", loading_ms)
	if _load_t0 == 0:
		_load_t0 = Time.get_ticks_usec()
	_load_marks.append("%s %.1f s" % [what, (Time.get_ticks_usec() - _load_t0) / 1000000.0])


# --- messages / roads / end of game ------------------------------------------------

## team = -1 sends to everyone. ping: Vector3 or null (shows a marker for 30 s).
func send_msg(team: int, kind: String, text: String, ping: Variant = null) -> void:
	var m := [team, kind, text, ping]
	_show_msg(m)
	for p: Variant in ready_peers:
		var pt := team_of_peer(p)
		if team < 0 or pt < 0 or pt == team:
			rpc_id(p, "_rpc_msg", m)


func send_msg_to(peer: int, kind: String, text: String) -> void:
	var m := [-1, kind, text, null]
	if peer == local_peer:
		_show_msg(m)
	elif peer in ready_peers:
		rpc_id(peer, "_rpc_msg", m)


func _show_msg(m: Array) -> void:
	var t: int = m[0]
	if t >= 0 and local_team >= 0 and t != local_team:
		return
	if not has_view:
		if settings.get("verbose", false):
			print("[%s] %s" % [m[1], m[2]])
		return
	if hud:
		hud.add_message(m[1], m[2])
	if m[3] != null:
		pings.append([m[3], time + 30.0, m[1]])


func set_roads(team: int, polys: Array) -> void:
	roads[team] = polys
	_rebuild_roads()
	for p: Variant in ready_peers:
		rpc_id(p, "_rpc_roads", roads)


func _rebuild_roads() -> void:
	var changed_view := false
	for t in 3:
		var current: Array = roads[t]
		var previous: Array = _painted_roads[t]
		var changed := current != previous
		if terrain and changed:
			# A captured town adds a supply route; the island's existing roads stay put.
			var added := []
			for poly: PackedVector3Array in current:
				if not poly in previous:
					added.append(poly)
			if not added.is_empty():
				terrain.paint_roads(added, 2.4 if t == 2 else 1.8)
			_painted_roads[t] = current.duplicate()
		if not has_view or atmo == null:
			continue
		if not changed and (_road_meshes[t] != null or current.is_empty()):
			continue
		changed_view = true
		if _road_meshes[t]:
			_road_meshes[t].queue_free()
			_road_meshes[t] = null
		if current.is_empty():
			continue
		var ahead_v := client_load.roads_ahead(t)
		var mi: MeshInstance3D = atmo.road_mesh(ahead_v, t) if not ahead_v.is_empty() else atmo.make_road_mesh(current, t)
		add_child(mi)
		_road_meshes[t] = mi
		if OS.has_environment("FL_DEBUG_ROADS"):
			print("ROADS t=%d polys=%d aabb=%s" % [t, current.size(), str(mi.get_aabb())])
	if changed_view and atmo.grass:
		atmo.grass.request_rebuild(1.0)


func declare_winner(t: int) -> void:
	if winner >= 0:
		return
	winner = t
	if mission:
		send_msg(-1, "system", ("Mission accomplished. " if mission.over == 1 else "Mission failed. ") + mission.end_text)
	else:
		send_msg(-1, "system", "%s win the battle!" % Defs.TEAM_NAMES[t])
	# everyone gets the whole after-action report, then the end
	report = battle.report(-1)
	if recording and not recording.replay_id.is_empty():
		report["replay"] = recording.replay_id
	if orders:
		orders.end(self, t)
		report["orders_key"] = orders.key
	# every player takes the battle's replay home with the report, as
	# StarCraft's do (a local battle's player has it already: it's his computer)
	var sent := report
	if orders and not child_rules:
		sent = report.duplicate()
		sent["orders"] = orders.packed()
	for p: Variant in ready_peers:
		rpc_id(p, "_rpc_report", sent)
	game_ended.emit(t)
	_record()
	if hud:
		hud.show_game_over(t)
	for p: Variant in ready_peers:
		rpc_id(p, "_rpc_over", t)


## The battle goes on this player's service record (if they keep one; nothing
## for an observer).
func _record() -> void:
	Online.record_battle(BattleStats.service_record(self))


## Asks the host for the after-action report as it stands (it answers with
## _rpc_report and report_updated fires).
func request_report() -> void:
	if settings.get("replay", false):
		report_updated.emit()
		return
	if srv:
		report = battle.report(local_team)
		report_updated.emit()
	else:
		_rpc_report_req.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_report_req() -> void:
	if not srv:
		return
	var p := multiplayer.get_remote_sender_id()
	if p in ready_peers:
		rpc_id(p, "_rpc_report", battle.report(team_of_peer(p)))


@rpc("authority", "call_remote", "reliable")
func _rpc_report(d: Dictionary) -> void:
	if d.has("orders"):
		d = d.duplicate()
		BattleOrders.keep(d.orders)
		d.erase("orders")
	report = d
	report_updated.emit()


# --- spatial queries ------------------------------------------------------------------

func _rebuild_uhash() -> void:
	if perception_cells.is_empty():
		_lay_out_perception_cells()
	var previous_teams := _scan_teams
	_scan_teams = {}
	_uhash.clear()
	if grid:
		_rebuild_grid()
		return
	_rebuild_hash_in_script(previous_teams)


## (_rebuild_uhash, once) The cells around a man in the order the perception
## search visits them, nearest first, and the least distance still to come
## at each step.
func _lay_out_perception_cells() -> void:
	for x in range(-8, 9):
		for z in range(-8, 9):
			perception_cells.append(Vector2i(x, z))
	perception_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	# The closest two points in cells one cell apart can touch. Keep the
	# shortest possible distance among all cells still to visit at each step.
	perception_min_d2.resize(perception_cells.size())
	var nearest := INF
	for i in range(perception_cells.size() - 1, -1, -1):
		var offset := perception_cells[i].abs()
		var gap := Vector2(maxi(0, offset.x - 1), maxi(0, offset.y - 1)) * HCELL
		nearest = minf(nearest, gap.length_squared())
		perception_min_d2[i] = nearest


## (_rebuild_uhash, no native grid) The hash, each cell's teams and the
## perception index's contacts, built in script over every man and vehicle.
func _rebuild_hash_in_script(previous_teams: Dictionary[Vector2i, int]) -> void:
	var contact_meta := PackedInt32Array()
	var contact_values := PackedFloat64Array()
	var contact_count := 0
	if perception:
		contact_meta.resize((soldiers.size() + vehicles.size()) * 3)
		contact_values.resize(contact_meta.size())
	# (_hadd written out: this runs over every man every tick)
	for s: Soldier in soldiers:
		var life := s.life
		if life == Soldier.Life.HIDDEN:
			continue
		var pos := s.position
		var k := Vector2i(floori(pos.x / HCELL), floori(pos.z / HCELL))
		var a: Variant = _uhash.get(k)
		if a == null:
			a = []
			_uhash[k] = a
		a.append(s)
		var team := s.team
		if not perception:
			if team >= 0:
				_scan_teams[k] = _scan_teams.get(k, 0) | (1 << team)
		elif team >= 0 and (life == Soldier.Life.ALIVE or (life == Soldier.Life.DOWNED and time - s.last_shot_t <= 2.0)):
			# (his ground's concealment comes in after the loop: conceal_contacts;
			# Soldier.is_moving written out; a man in a ghillie: Soldier.hide_k)
			var factor := 1.0
			if s.ghillie:
				factor = s.hide_k()
			elif time - s.last_shot_t > 8.0 and not (s._path_pending or s.path_i < s.path.size()) and (s.at_cover or s.posture == Soldier.Post.PRONE):
				factor = 0.7
			contact_meta[contact_count] = s.eid
			contact_meta[contact_count + 1] = team
			contact_meta[contact_count + 2] = 0
			contact_values[contact_count] = pos.x
			contact_values[contact_count + 1] = pos.z
			contact_values[contact_count + 2] = factor
			contact_count += 3
	for v: Vehicle in vehicles:
		_hadd(v)
		if perception and not v.gone:
			var factor := 0.5 if not v.is_air() and terrain.netted[terrain.idx_of(v.position)] > 0 else 1.0
			contact_meta[contact_count] = v.eid
			contact_meta[contact_count + 1] = v.team
			contact_meta[contact_count + 2] = 1
			contact_values[contact_count] = v.position.x
			contact_values[contact_count + 1] = v.position.z
			contact_values[contact_count + 2] = factor
			contact_count += 3
	if previous_teams != _scan_teams:
		_scan_neighbours.clear()
	if perception:
		contact_meta.resize(contact_count)
		contact_values.resize(contact_count)
		contact_values = terrain.conceal_contacts(contact_meta, contact_values)
		perception.rebuild(contact_meta, contact_values)


## _rebuild_uhash with the native library: the grid, and the perception
## index's contacts, in one pass over every man and vehicle. The men's part
## comes from their rows in SoldierBody's table (_grid_soldier_rows, the same
## pass in script, is what it must match).
func _rebuild_grid() -> void:
	if _rows.size() != soldiers.size():  # (as for upkeep: soldiers added or dropped other than by _register)
		_rows.resize(soldiers.size())
		for k in soldiers.size():
			_rows[k] = soldiers[k].body.slot()
	var men := SoldierBody.grid_rows(_rows, soldiers, time)
	var ents: Array = men[0]
	var xz: PackedFloat64Array = men[1]
	var team: PackedInt32Array = men[2]
	var soldier: PackedByteArray = men[3]
	var contact_meta: PackedInt32Array = men[4]
	var contact_values: PackedFloat64Array = men[5]
	for v: Vehicle in vehicles:
		if v.gone:
			continue  # (the cells hold one but no lookup names it)
		var pos := v.position
		ents.append(v)
		xz.append(pos.x)
		xz.append(pos.z)
		team.append(v.team)
		soldier.append(0)
		var factor := 0.5 if not v.is_air() and terrain.netted[terrain.idx_of(pos)] > 0 else 1.0
		contact_meta.append(v.eid)
		contact_meta.append(v.team)
		contact_meta.append(1)
		contact_values.append(pos.x)
		contact_values.append(pos.z)
		contact_values.append(factor)
	# (the native grid takes any list and keeps its own copy of who is in
	# it: copying ~500 men into a typed list first checked each one's class
	# every tick, for nothing)
	_grid_xz = xz
	_grid_team = team
	_grid_soldier = soldier
	grid.rebuild(HCELL, ents, _grid_xz, _grid_team, _grid_soldier)
	contact_values = terrain.conceal_contacts(contact_meta, contact_values)
	perception.rebuild(contact_meta, contact_values)


## The men's part of _rebuild_grid as script once built it: what
## SoldierBody.grid_rows must give back, row for row (the unit tests hold the
## two side by side).
func _grid_soldier_rows() -> Array:
	var ents: Array = []
	var xz := PackedFloat64Array()
	var team := PackedInt32Array()
	var soldier := PackedByteArray()
	var contact_meta := PackedInt32Array()
	var contact_values := PackedFloat64Array()
	for s: Soldier in soldiers:
		var life := s.life
		if life == Soldier.Life.HIDDEN:
			continue
		var pos := s.position
		ents.append(s)
		xz.append(pos.x)
		xz.append(pos.z)
		team.append(s.team)
		soldier.append(1)
		if s.team >= 0 and (life == Soldier.Life.ALIVE or (life == Soldier.Life.DOWNED and time - s.last_shot_t <= 2.0)):
			# (his ground's concealment comes in after, as in the cells' pass)
			var factor := 1.0
			if time - s.last_shot_t > 8.0 and not (s._path_pending or s.path_i < s.path.size()) and (s.at_cover or s.posture == Soldier.Post.PRONE):
				factor = 0.7
			contact_meta.append(s.eid)
			contact_meta.append(s.team)
			contact_meta.append(0)
			contact_values.append(pos.x)
			contact_values.append(pos.z)
			contact_values.append(factor)
	return [ents, xz, team, soldier, contact_meta, contact_values]


func _hadd(e: Entity) -> void:
	var k := Vector2i(floori(e.position.x / HCELL), floori(e.position.z / HCELL))
	var a: Variant = _uhash.get(k)
	if a == null:
		a = []
		_uhash[k] = a
	a.append(e)
	if not perception and e.team >= 0:
		_scan_teams[k] = _scan_teams.get(k, 0) | (1 << e.team)


## Men in the same patch of ground search the same occupied cells, nearest
## first. Their individual range, concealment and line of sight still decide
## which contacts they see. Only cell membership is shared across ticks.
func scan_neighbours(cell: Vector2i, team: int) -> PackedInt32Array:
	var cache_key := Vector3i(cell.x, cell.y, team)
	if _scan_neighbours.has(cache_key):
		return _scan_neighbours[cache_key]
	var found := PackedInt32Array()
	var enemy_bits := ~(1 << team) if team >= 0 else -1
	for i in perception_cells.size():
		if int(_scan_teams.get(cell + perception_cells[i], 0)) & enemy_bits:
			found.append(i)
	_scan_neighbours[cache_key] = found
	return found


## Soldiers (not hidden) and vehicles within r of p. Server only.
func units_near(p: Vector3, r: float, enemy_of := -1) -> Array:
	if grid:
		return grid.near(p.x, p.z, r, enemy_of)
	var out := []
	var x0 := floori((p.x - r) / HCELL)
	var x1 := floori((p.x + r) / HCELL)
	var z0 := floori((p.z - r) / HCELL)
	var z1 := floori((p.z + r) / HCELL)
	var r2 := r * r
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var a: Variant = _uhash.get(Vector2i(x, z))
			if a == null:
				continue
			for e: Entity in a:
				if e.gone or (enemy_of >= 0 and (e.team == enemy_of or e.team < 0)):
					continue
				var ep := e.position
				var dx := ep.x - p.x
				var dz := ep.z - p.z
				if dx * dx + dz * dz <= r2:
					out.append(e)
	return out


## The squads of the living men, not on `team` (nor on no side), within r of
## p: each once, in the order soldiers_near(p, r) would first list one of its
## men. A shot gives the firer away to every such squad (Combat.fire_bullet):
## one look over the cells, with a man on the firer's side passed over before
## he is measured, rather than a list of everyone in reach to go through after.
func enemy_squads_near(p: Vector3, r: float, team: int) -> Array[Squad]:
	var out: Array[Squad] = []
	if grid:
		out.assign(grid.enemy_squads(p.x, p.z, r, team, Soldier.Life.ALIVE))
		return out
	var x0 := floori((p.x - r) / HCELL)
	var x1 := floori((p.x + r) / HCELL)
	var z0 := floori((p.z - r) / HCELL)
	var z1 := floori((p.z + r) / HCELL)
	var r2 := r * r
	for x: int in range(x0, x1 + 1):
		for z: int in range(z0, z1 + 1):
			var a: Variant = _uhash.get(Vector2i(x, z))
			if a == null:
				continue
			for e: Entity in a:
				if e.gone or e.team == team or e.team < 0 or not (e is Soldier):
					continue
				var s := e as Soldier
				if s.squad == null or s.life != Soldier.Life.ALIVE:
					continue
				var ep := e.position
				var dx := ep.x - p.x
				var dz := ep.z - p.z
				if dx * dx + dz * dz <= r2 and not out.has(s.squad):
					out.append(s.squad)
	return out


func soldiers_near(p: Vector3, r: float) -> Array[Soldier]:
	var out: Array[Soldier] = []
	if grid:
		out.assign(grid.soldiers(p.x, p.z, r))
		return out
	for e: Variant in units_near(p, r):
		if e is Soldier:
			out.append(e)
	return out


## Of soldiers_by_line's men, in its order, those who could be within `w` of
## the line a-b itself (in the air, not just on the ground): the native grid
## drops the ones it can see are farther off than that from above (a gap
## seen from above is never longer than it is), so the caller measures only
## the few left.
func soldiers_near_line(a: Vector3, b: Vector3, w: float) -> Array:
	if grid:
		return grid.by_line_within(a.x, a.z, b.x, b.z, w, w + 0.05)
	return soldiers_by_line(a, b, w)


## Soldiers (not hidden) in the cells within `w` of the line a-b on the ground:
## every man within w of the line is among them, with some farther off (the
## caller measures). A round's crack along its path asks only the cells it
## passes, not all those in a circle round the whole of it. They come in the
## order soldiers_near round the line's middle lists them, so what the caller
## does to each man happens in the same order.
func soldiers_by_line(a: Vector3, b: Vector3, w: float) -> Array[Soldier]:
	var out: Array[Soldier] = []
	if grid:
		out.assign(grid.by_line(a.x, a.z, b.x, b.z, w))
		return out
	# (a little over w, so a man right on the edge of a cell is never missed)
	var pad := w + 0.01
	var dx := b.x - a.x
	for x in range(floori((minf(a.x, b.x) - pad) / HCELL), floori((maxf(a.x, b.x) + pad) / HCELL) + 1):
		# the part of the line that comes within pad of this column of cells
		var t0 := 0.0
		var t1 := 1.0
		if absf(dx) > 0.000001:
			var u0 := (x * HCELL - pad - a.x) / dx
			var u1 := ((x + 1) * HCELL + pad - a.x) / dx
			t0 = maxf(0.0, minf(u0, u1))
			t1 = minf(1.0, maxf(u0, u1))
			if t0 > t1:
				continue
		var za := a.z + (b.z - a.z) * t0
		var zb := a.z + (b.z - a.z) * t1
		for z in range(floori((minf(za, zb) - pad) / HCELL), floori((maxf(za, zb) + pad) / HCELL) + 1):
			var cell: Variant = _uhash.get(Vector2i(x, z))
			if cell == null:
				continue
			for e: Entity in cell:
				if not e.gone and e is Soldier:
					out.append(e)
	return out


# shut doors (server): 1.5 m cells round each doorway -> the doors there
var door_cells := {}


func _door_keys(st: Structure) -> Array:
	var out := []
	var cx := floori(st.position.x / 1.5)
	var cz := floori(st.position.z / 1.5)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append(Vector2i(cx + dx, cz + dz))
	return out


func add_door(st: Structure) -> void:
	for k: Variant in _door_keys(st):
		if not door_cells.has(k):
			door_cells[k] = []
		door_cells[k].append(st)


## A door's leaves have swung, here as on every player's computer (`Structure.open_door`).
func door_went(at: Vector3) -> void:
	door_opened.emit(at)


func remove_door(st: Structure) -> void:
	for k: Variant in _door_keys(st):
		var l: Array = door_cells.get(k, [])
		l.erase(st)
		if l.is_empty():
			door_cells.erase(k)


## The square of door_cells that p is in.
static func door_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / 1.5), floori(p.z / 1.5))


## The shut door a man at p heading dir is about to walk into, or null.
func door_in_way(p: Vector3, dir: Vector3) -> Structure:
	var l: Variant = door_cells.get(door_cell(p))
	if l == null:
		return null
	for st: Variant in l:
		if not st.gone and st.door_blocks(p, dir):
			return st
	return null


func vehicles_near(p: Vector3, r: float) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	var r2 := r * r
	var lo_x := floori((p.x - r - VGRID_PAD) / VGRID_CELL)
	var hi_x := floori((p.x + r + VGRID_PAD) / VGRID_CELL)
	var lo_z := floori((p.z - r - VGRID_PAD) / VGRID_CELL)
	var hi_z := floori((p.z + r + VGRID_PAD) / VGRID_CELL)
	if vehicles.size() < VGRID_MIN or (hi_x - lo_x + 1) * (hi_z - lo_z + 1) > VGRID_MOST_CELLS:
		for v: Vehicle in vehicles:
			var vp_v := v.position
			var dx := vp_v.x - p.x
			var dz := vp_v.z - p.z
			if dx * dx + dz * dz <= r2:
				out.append(v)
		return out
	_vgrid_fresh()
	var picked := PackedInt32Array()
	for cx in range(lo_x, hi_x + 1):
		for cz in range(lo_z, hi_z + 1):
			var cell: Variant = _vgrid.get(cx * 65536 + cz)
			if cell != null:
				picked.append_array(cell)
	picked.sort()  # (in the order of `vehicles`, as a scan of it gives them)
	var n := vehicles.size()
	for i in picked:
		if i >= n:
			continue
		var v: Vehicle = vehicles[i]
		var vp_v := v.position
		var dx := vp_v.x - p.x
		var dz := vp_v.z - p.z
		if dx * dx + dz * dz <= r2:
			out.append(v)
	return out


## vehicles_near's buckets: the vehicles' indices by 32 m square, made afresh
## each tick and frame (and when the list changes). Asked twice a tick by every
## vehicle on the move (following, steering round), a scan of every vehicle was
## N squared: ~2.5 ms a tick with 50 of them. A vehicle moves a little within
## a tick after it's bucketed: the squares looked in reach VGRID_PAD further.
const VGRID_CELL := 32.0
const VGRID_PAD := 6.0
const VGRID_MIN := 12  # fewer vehicles than this: the plain scan is quicker
const VGRID_MOST_CELLS := 16  # a wider look: the plain scan
var _vgrid := {}
var _vgrid_key := Vector3i(-1, -1, -1)


func _vgrid_fresh() -> void:
	var key := Vector3i(sim_ticks, Engine.get_process_frames(), vehicles.size())
	if key == _vgrid_key:
		return
	_vgrid_key = key
	_vgrid.clear()
	for i in vehicles.size():
		var v: Vehicle = vehicles[i]
		var k := floori(v.position.x / VGRID_CELL) * 65536 + floori(v.position.z / VGRID_CELL)
		var cell: Variant = _vgrid.get(k)
		if cell == null:
			_vgrid[k] = PackedInt32Array([i])
		else:
			var ids: PackedInt32Array = cell
			ids.append(i)
			_vgrid[k] = ids


## Where the vehicles are, for a driver looking ahead of him (VehicleDriver),
## noted afresh for each tick's driving and whenever one comes or goes.
var vehicle_traffic := VehicleTraffic.new()
var _traffic_tick := -1


## Notes it for this tick, unless it has been.
func note_traffic() -> void:
	if _traffic_tick == sim_ticks:
		return
	_traffic_tick = sim_ticks
	var sizes := PackedVector2Array()
	sizes.resize(vehicles.size())
	for i in vehicles.size():
		var size := vehicles[i]._size
		sizes[i] = Vector2(size.x, size.z)
	vehicle_traffic.note(vehicles, sizes)


func _shash_cells(e: Structure) -> Array:
	var r: float = e.radius
	var out := []
	for x in range(floori((e.position.x - r) / SCELL), floori((e.position.x + r) / SCELL) + 1):
		for z in range(floori((e.position.z - r) / SCELL), floori((e.position.z + r) / SCELL) + 1):
			out.append(Vector2i(x, z))
	return out


func _shash_add(e: Structure) -> void:
	e.hash_cells = _shash_cells(e)
	_shash_filed += 1
	for k: Variant in e.hash_cells:
		_shash_filed_at[k] = _shash_filed
		var a: Variant = _shash.get(k)
		if a == null:
			a = []
			_shash[k] = a
		a.append(e)
		if e.skind == StructureKind.FLOOR:
			if not _house_hash.has(k):
				_house_hash[k] = []
			(_house_hash[k] as Array).append(e)
		if e.skind == StructureKind.TRENCH:
			if not _trench_hash.has(k):
				_trench_hash[k] = []
			(_trench_hash[k] as Array).append(e)


func _shash_remove(e: Structure) -> void:
	for k: Variant in e.hash_cells:
		var a: Variant = _shash.get(k)
		if a:
			a.erase(e)
		if _house_hash.has(k):
			(_house_hash[k] as Array).erase(e)
			if (_house_hash[k] as Array).is_empty():
				_house_hash.erase(k)
		if _trench_hash.has(k):
			(_trench_hash[k] as Array).erase(e)
			if (_trench_hash[k] as Array).is_empty():
				_trench_hash.erase(k)
	e.hash_cells = []


## Trench bounds already occupy every cell they cross, including their ends.
func _trenches_at(p: Vector3) -> Array:
	return _trench_hash.get(Vector2i(floori(p.x / SCELL), floori(p.z / SCELL)), [])


## Every structure whose own radius comes within r of p on the ground, in the
## order the index lists them (floors_only: the houses' floors). The host's
## battle asks the native copy of the index (StructureSearch), which names
## only those within reach rather than handing every wall and tree of the
## cells round p to the script to measure; the answer is the same.
func structures_near(p: Vector3, r: float, floors_only := false) -> Array:
	if not floors_only and combat != null and combat.standing != null:
		var out := []
		for st: Structure in combat.standing.near(p.x, p.z, r, SCELL):
			# (its sums keep more figures than a Vector3 does: the last word is ours)
			if not st.gone and Defs.flat(st.position - p).length() <= r + st.radius:
				out.append(st)
		return out
	return _structures_near_script(p, r, floors_only)


## structures_near by the script's own index: on a client, in a world whose
## structures were listed before its Combat was made, and for floors.
func _structures_near_script(p: Vector3, r: float, floors_only: bool) -> Array:
	var index := _house_hash if floors_only else _shash
	var out := []
	var seen := {}
	for x in range(floori((p.x - r) / SCELL), floori((p.x + r) / SCELL) + 1):
		for z in range(floori((p.z - r) / SCELL), floori((p.z + r) / SCELL) + 1):
			var a: Variant = index.get(Vector2i(x, z))
			if a == null:
				continue
			for st: Variant in a:
				if not is_instance_valid(st) or st.gone or seen.has(st.eid):
					continue
				seen[st.eid] = true
				if Defs.flat(st.position - p).length() <= r + st.radius:
					out.append(st)
	return out


# --- squads -----------------------------------------------------------------------------

func new_squad(team: int, owner_name: int, kind: String) -> Squad:
	var sq := Squad.new()
	sq.world = self
	sq.sid = next_sid
	# Spread squad planning across the half-second without consuming combat RNG.
	sq.think_t = fmod(float(sq.sid) * 0.309016994, 0.5)
	next_sid += 1
	sq.team = team
	sq.owner = owner_name
	sq.kind = kind
	squads[sq.sid] = sq
	_team_squads_n = -1
	if battle:
		battle.squad_formed(sq)
	return sq


func remove_squad(sq: Squad) -> void:
	squads.erase(sq.sid)
	_team_squads_n = -1
	if battle:
		battle.squad_gone(sq)


## One team's squads, in the order `squads` holds them.
func team_squads(team: int) -> Array:
	if _team_squads_n != squads.size():
		_team_squads = {}
		for sq: Variant in squads.values():
			if not _team_squads.has(sq.team):
				_team_squads[sq.team] = []
			_team_squads[sq.team].append(sq)
		_team_squads_n = squads.size()
	return _team_squads.get(team, [])


var recent_impacts: Array = []  # [pos, time] of shells and bombs, the last 40 s


## How many shells or bombs have landed within r of p in the last `secs`.
func impacts_near(p: Vector3, r: float, secs: float) -> int:
	var n := 0
	for im: Variant in recent_impacts:
		if time - float(im[1]) < secs and Defs.flat(im[0] - p).length() < r:
			n += 1
	return n


## A shell or bomb landing: squads near it note it (they get out of the
## impact area rather than sit in it - see SquadBrain).
func note_heavy_impact(p: Vector3) -> void:
	recent_impacts.append([p, time])
	while not recent_impacts.is_empty() and time - float(recent_impacts[0][1]) > 40.0:
		recent_impacts.pop_front()
	for sq: Variant in squads.values():
		if not sq.members.is_empty() and Defs.flat(sq.centroid() - p).length() < 45.0:
			sq.impacts.append([p, time])


# --- commands ------------------------------------------------------------------------------

func team_of_peer(peer: int) -> int:
	if peer < 0:
		return -1 - peer
	var pl: Variant = Net.players.get(peer)
	return int(pl.team) if pl else -1


func send_cmd(d: Dictionary) -> void:
	if settings.get("replay", false):
		return
	if hud and not (d.get("vehicles", []) as Array).is_empty() and (d.get("squads", []) as Array).is_empty():
		hud.vehicle_ack(d)  # (squads answer when their order arrives back: Hud._track_orders)
	if srv:
		log_input(local_peer, d)
		execute_cmd(local_peer, d)
	else:
		_rpc_cmd.rpc_id(1, d)


## Turns the fog of war off for the player here, or back on (the console's fog
## command): what his own copy hides and shades, and what the host sends him.
func set_fog_off(off: bool) -> void:
	fog_off = off
	var view := -1 if off else local_team
	if god and god.active:
		god.view_after(view)
	else:
		view_team = view
	send_cmd({"t": "god_fog", "off": off})


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cmd(d: Dictionary) -> void:
	if not srv:
		return
	log_input(multiplayer.get_remote_sender_id(), d)
	execute_cmd(multiplayer.get_remote_sender_id(), d)


## (server) A peer has gone: the connection's own bookkeeping of it.
func forget_peer(id: int) -> void:
	ready_peers.erase(id)
	pilot.peer_left(id)
	replication.known.erase(id)
	replication.unrevealed.erase(id)
	fogless_peers.erase(id)


## (host) An input that reaches the battle from outside it, a player's or a
## program's, kept with the battle's orders (BattleOrders) before anything
## reads or changes it. Orders the battle gives itself (the AI commanders, a
## mission's or the tutorial's autopilot) follow from the seed, so aren't kept.
func log_input(peer: int, d: Dictionary) -> void:
	if orders:
		orders.input(self, peer, d)


## Human commanders share every unit on their side. The AI keeps its own
## allocation, so it cannot silently take over a human commander's troops.
## Check the team as well as ownership: neither client-supplied IDs nor an
## old owner field can grant command of an enemy or neutral unit.
func can_command_unit(peer: int, unit_team: int, owner_id: int) -> bool:
	var team := team_of_peer(peer)
	return team in [0, 1] and unit_team == team and (peer > 0 or owner_id == peer)


## An explicit human order takes an AI-controlled unit out of the strategic
## AI's allocation. Keep human owners unchanged for attribution and rejoining;
## every allied player can still command the unit, regardless of that owner.
func take_command(peer: int, sqs: Array, vehs: Array) -> void:
	if peer <= 0:
		return
	for sq: Variant in sqs:
		if sq.owner < 0 and can_command_unit(peer, sq.team, sq.owner):
			players.give_squad(sq, peer)
	for v: Variant in vehs:
		if v.owner_peer < 0 and can_command_unit(peer, v.team, v.owner_peer):
			players.give_vehicle(v, peer)


## (host) Carry out an order (a player's, an AI commander's or a program's):
## god mode's own (GodOrders), or one to a side's units (UnitOrders).
func execute_cmd(peer: int, d: Dictionary) -> void:
	if settings.get("replay", false):
		return
	if recording:
		recording.order(peer, d)
	if not srv:
		return
	if String(d.get("t", "")) in GodOrders.ORDERS:
		GodOrders.execute(self, peer, d)
		return
	UnitOrders.execute(self, peer, d)


## The middle of some squads and vehicles together: each counts once.
static func centroid_of(sqs: Array, vehs: Array) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for sq: Variant in sqs:
		c += sq.centroid()
		n += 1
	for v: Variant in vehs:
		c += v.position
		n += 1
	return c / maxf(1, n)


# --- debugging -----------------------------------------------------------------------------

var stats := {}


func stat(key: String) -> void:
	stats[key] = int(stats.get(key, 0)) + 1


## The state summary --stats prints (DebugStats).
func debug_stats() -> String:
	return DebugStats.text(self)

