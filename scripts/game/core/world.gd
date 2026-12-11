class_name World
extends Node3D
## The battlefield. On the host it owns the simulation and replicates it; on
## clients it mirrors entities from spawn/snapshot RPCs. The node path
## (/root/Main/World) is identical on every peer so RPCs line up.

signal game_ended(winner: int)
signal report_updated
signal mood_changed  # the battle's weather turned (take_mood)
## How far build() has got: what the loading screen says, and its share of the way.
signal build_stage(text: String, frac: float)

var settings: Dictionary = {}
var recording: BattleRecording
## Battle ticks completed on the host since the battle began: the clock a battle's
## orders are logged against (--record-orders) and given again by (OrderFeed).
var battle_ticks := 0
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
## (server) What each player who has left commanded, by the peer id they had:
## {"squads": {sid: true}, "vehicles": {eid: true}}. Teammates or the AI
## command it meanwhile; it goes back to them if they rejoin.
var away_forces := {}
var known := {}  # peer -> {eid: true}: what each client has been told exists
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
var owned_structures: Array[Structure] = []
var net_out_bps := 0.0
var net_in_bps := 0.0
var _net_out := 0.0
var _net_in := 0.0
## (client) Snapshots taken so far: the connection watch (NetWatch) counts
## the host's silence from the last.
var snaps_in := 0
var _net_in_t := 0.0
var _pend_spawn: Array = []
var _pend_despawn: Array = []
var _pend_props: Dictionary = {}
var _pend_fx: Array = []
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
var structure_view: StructureView
var soldier_view: SoldierViewBatch
var unit_shade: UnitShade  # the soft shade on the ground round the men and vehicles shown (view only)
var fog: FogView  # the fog of war drawn over the ground and the minimap (clients and a host with a view)
var atmo: Atmosphere
var unit_marks: UnitMarks  # (view) the selection's and the hover's marks on the ground
var view_team := -1  # whose fog of war we render (spectators can switch)

var soldiers: Array[Soldier] = []
var vehicles: Array[Vehicle] = []
var structures: Array[Structure] = []
var _dirty_static := {}
var _static_cursor := 0
var _unrevealed := {}  # peer -> entities not yet known to that peer
var projectiles: Array[Projectile] = []
var smoke_projectiles: Array[Projectile] = []
var drones: Array = []
var pets: Array = []  # village dogs and cats (Pet)

const HCELL := 12.0
var _uhash := {}
var _scan_teams: Dictionary[Vector2i, int] = {}
var _scan_neighbours := {}
var perception_cells: Array[Vector2i] = []
var perception_min_d2 := PackedFloat32Array()
var perception: RefCounted
var _spawn_states := {}
var loading_ms := {}
var _load_started := 0
var _load_frame0 := 0  # (FL_DEBUG_LOAD) the frame the load began on
var _local_loading := false


func client_loading() -> bool:
	return not srv and not loaded


const SCELL := 16.0
var _shash := {}
var _house_hash := {}
var _trench_hash := {}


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
	var paths := PackedStringArray()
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
	return paths


## The models the opening convoys take (see build), a piece of one at a time
## while the menu is up: six trucks were a second and a half of every
## battle's loading screen. Then the shapes the trees come in
## (TreeModels.warm_tree_shapes) and the sandbag runs of the Rebels'
## headquarters (BuildingDepot.warm_bags). True once they're all there.
static func warm_models(budget_us: int) -> bool:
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
	if ClassDB.class_exists("PerceptionSearch") and not settings.get("gdscript_perception", false):
		perception = ClassDB.instantiate("PerceptionSearch")
	nav = Nav.new()
	_load_mark("navigation grids ready")
	nav.terrain = terrain
	combat = Combat.new(self)
	rules = Rules.new(self)
	battle = BattleStats.new(self)
	fires = Fires.new(self)
	leftovers = Leftovers.new(self)
	if String(settings.get("scenario", "")) != "":
		if settings.scenario == "stress" and settings.get("stress_generated", false):
			await MapGen.new(self).generate()
			for unit: Entity in soldiers.duplicate() + vehicles.duplicate():
				despawn(unit)
			for squad in squads.values():
				remove_squad(squad)
			StressBattle.populate(self)
		else:
			MapGen.new(self).scenario(String(settings.scenario))
	elif String(settings.get("mission", "")) != "":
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
	else:
		var gen := MapGen.new(self)
		await gen.generate()
		if ahead:
			if not abandoned:
				await _ground_and_routes()
			if abandoned:
				return false  # (main.gd frees it: see _lay_out_ahead)
			await _hold_for_battle()
			gen.muster()
	_load_mark("map generated")
	if String(settings.get("scenario", "")) == "":
		Pet.populate(self)
	if not _staged and LocalServer.child:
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
	if not _routed:
		await _ground_and_routes()
	_pump = Callable()
	for p in _join_held:
		if p in ready_peers:
			_join_finish(p)
	_join_held.clear()
	if OS.has_environment("FL_DEBUG_HPA"):
		nav.benchmark(rng)
	for t in settings.get("ai_teams", []):
		commanders.append(CommanderAI.new(self, int(t)))
		if bool(settings.get("verbose", false)) or OS.has_environment("FL_DEBUG_AI"):
			print("AI %s: %s" % [Defs.TEAM_NAMES[int(t)], commanders[-1].level])
	delegation = Delegation.new(self)
	Net.player_left.connect(_on_player_left)
	Net.player_joined.connect(_on_player_joined)
	Net.player_rejoined.connect(_on_player_rejoined)
	await _breathe("Deploying forces", 0.7)
	return true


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
## (FL_DEBUG_LOAD, a client) What each step of _load_tick has cost: the time
## spent in it, and the frames it was the step for (a step that waits, on the
## host or on the buildings in view, takes many frames and little time).
const LOAD_STEPS := ["Waiting for the map", "Street furniture", "Shaping the ground", "Moving in", "Taking cover"]
var _step_us := PackedInt64Array([0, 0, 0, 0, 0])
var _step_frames := PackedInt32Array([0, 0, 0, 0, 0])


## (FL_DEBUG_LOAD=1) Prints how long the stage just ended took, as the next
## one is named: where a slow load spends its time. (The loading screen's
## stages, so one name can come up more than once.)
func _stage_took(next: String) -> void:
	if not srv:
		return  # (a client lays nothing out: its own steps are _load_tick's)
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
	atmo = Atmosphere.new()
	atmo.name = "Atmosphere"
	add_child(atmo)
	await atmo.setup(self, _view_staged)
	# Initial troops register with the same view batch as reinforcements.
	soldier_view = SoldierViewBatch.new()
	soldier_view.world = self
	add_child(soldier_view)
	if not srv and atmo.grass:
		atmo.grass.set_process(false)  # (grown once, on the finished ground: _load_done)


## (a client's view being built, _view_staged) A frame of the loading screen
## between its pieces. Nothing ticks meanwhile, and no-one's word reaches it.
var _view_staged := false


func _view_breath(after := "") -> void:
	if _view_staged and is_inside_tree():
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
		_pend_spawn.append([e.eid, kind])
	if _staged:
		_answer_window()
	return e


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
		soldiers.append(e)
		if soldier_view:
			soldier_view.prepare(e.utype, e.team)
	elif e is Vehicle:
		vehicles.append(e)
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
	elif e is Projectile:
		projectiles.append(e)
		refresh_smoke_projectile(e)
	elif e is Drone:
		drones.append(e)
	elif e is Pet:
		pets.append(e)


func refresh_smoke_projectile(e: Projectile) -> void:
	if e.ptype == ProjectileKind.SMOKE and not e.gone:
		if not e in smoke_projectiles:
			smoke_projectiles.append(e)
	else:
		smoke_projectiles.erase(e)


func despawn(e: Entity) -> void:
	if e == null or e.gone:
		return
	e.gone = true
	entities.erase(e.eid)
	for pending: Dictionary in _unrevealed.values():
		pending.erase(e.eid)
	if e is Soldier:
		soldiers.erase(e)
		# out of his squad now: nothing may touch him once he's freed
		if e.squad and is_instance_valid(e.squad):
			e.squad.members.erase(e)
	elif e is Vehicle:
		vehicles.erase(e)
	elif e is Structure:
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
		_dirty_static.erase(e.eid)
		sim_structures.erase(e)
		fob_structures.erase(e)
		vantages.erase(e)
		_shash_remove(e)
		if terrain:
			terrain.structure_changed(e, false)
	elif e is Projectile:
		projectiles.erase(e)
		smoke_projectiles.erase(e)
	elif e is Drone:
		drones.erase(e)
	elif e is Pet:
		pets.erase(e)
	e.on_despawn()
	if recording and not recording.stopped:
		recording.deaths.append(e.eid)
	if srv and not ready_peers.is_empty():
		_pend_despawn.append(e.eid)
	# Keep the object alive for a while so stale references elsewhere can
	# still read `gone` instead of touching a freed instance.
	e.visible = false
	e.set_process(false)
	_graveyard.append([e, time + 240.0])
	remove_child.call_deferred(e)


var _graveyard: Array = []
var _grave_t := 0.0


## (view) An entity cleared away within the last few minutes, by its id (or null).
func gone_entity(eid: int) -> Entity:
	for i in range(_graveyard.size() - 1, -1, -1):
		var e: Variant = _graveyard[i][0]
		if is_instance_valid(e) and e.eid == eid:
			return e
	return null


## (host) FL_DEBUG_ROCKETS=S: an RPG round across the camera's focus every S
## seconds, from 25 m off to one side and 1.6 m over the ground, left to right
## on the screen, so a render catches a rocket in flight where it looks (its
## launch blast too). FL_DEBUG_ROCKETS_KIND picks the round: recoilless, atgm
## or sam (a missile steers for a point 35 m past the focus, a little high);
## cannon (a tank round; apfsds at a vehicle); mortar, arty (a shell whose arc comes down just
## past the focus); grad (a rocket launched just short of it); frag, smoke (a thrown grenade); bomb (dropped from a pass
## overhead); ac105, ac40, ac25 (gunship rounds from above); pod (a helicopter's
## rocket, fired a little from above); gmg (a 40 mm grenade from 30 m off);
## decoys (an aircraft's flares, popped FL_DEBUG_ROCKETS_UP m (25) over the
## focus as it crosses at 110 m/s); a10 (a gun run on the focus, coming in
## from the left of the screen).
## FL_DEBUG_ROCKETS_AT=T: the first at T seconds (1 by default);
## FL_DEBUG_ROCKETS_OFF=M: fired from M m off to the side (25), 2 to watch it leave.
var _debug_rockets := OS.get_environment("FL_DEBUG_ROCKETS").to_float() if OS.has_environment("FL_DEBUG_ROCKETS") else 0.0
var _debug_rocket_at := OS.get_environment("FL_DEBUG_ROCKETS_AT").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_AT") else 1.0


func _debug_rocket_pass() -> void:
	if time < _debug_rocket_at:
		return
	_debug_rocket_at = time + _debug_rockets
	var at := cam.focus_pos if cam else Vector3.ZERO
	at.y = ground_y(at)
	var across := Vector3.RIGHT
	if cam and cam.cam:
		across = Defs.flat(cam.cam.global_basis.x).normalized()
	var from := at - across * (OS.get_environment("FL_DEBUG_ROCKETS_OFF").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_OFF") else 25.0)
	from.y = ground_y(from) + 1.6
	var kind := OS.get_environment("FL_DEBUG_ROCKETS_KIND") if OS.has_environment("FL_DEBUG_ROCKETS_KIND") else "rocket"
	match kind:
		"cannon", "apfsds":
			# (apfsds: fired from just short of the focus, and shown shedding its
			# sabot as a round fired at a vehicle does)
			var to := at + across * 60.0 + Vector3(0, 1.0, 0)
			if kind == "apfsds":
				from = at - across * 4.0 + Vector3(0, 2.2, 0)
				if fx:
					fx._sabot(from, (to - from).normalized())
			fx_event([Fx.CANNON, from, to, 0])
		"mortar", "mortar_smoke", "mortar_illum", "arty":
			# a long arc whose last stretch comes down through the frame
			var o := at - across * 160.0
			o.y = ground_y(o) + 3.0
			var tgt := at + across * 18.0
			var t_total := (4.5 if kind != "arty" else 6.0) + 178.0 / float({"arty": 110.0}.get(kind, 60.0))
			spawn("projectile", {"ptype": kind, "team": 0, "pos": o, "origin": o, "target": tgt, "T": t_total, "thrower": 0})
		"grad":
			# launched just off to one side, so its burn climbs through the frame
			var o := at - across * 15.0
			o.y = ground_y(o) + 1.5
			var tgt := at + across * 300.0
			# (FL_DEBUG_ROCKETS_TEAM=1: the other side's, the smaller 122 mm rocket)
			spawn("projectile", {"ptype": kind, "team": OS.get_environment("FL_DEBUG_ROCKETS_TEAM").to_int(), "pos": o, "origin": o, "target": tgt, "T": 4.5 + 315.0 / 140.0, "thrower": 0})
			fx_event([Fx.LAUNCH, o, (tgt - o + Vector3(0, 120, 0)).normalized()])
		"frag", "smoke":
			var f := at - across * 7.0 + Vector3(0, 1.5, 0)
			spawn("projectile", {"ptype": kind, "team": 0, "pos": f, "vel": combat.ballistic_vel(f, at + across * 6.0), "thrower": 0, "fuse": 3.5})
		"bomb":
			spawn("projectile", {"ptype": ProjectileKind.BOMB, "team": 0, "pos": at - across * 70.0 + Vector3(0, 45.0, 0), "vel": across * 85.0, "thrower": 0})
		"ac105", "ac40", "ac25":
			var o := at - across * Projectile.AC_R + Vector3(0, Projectile.AC_ALT, 0)
			spawn("projectile", {"ptype": kind, "team": 0, "pos": o, "origin": o, "target": at + across * 8.0, "T": 2.0, "thrower": 0})
		"gmg":
			# a grenade machine gun's round from 30 m off, across the focus to burst 20 m past it
			var o := at - across * 30.0 + Vector3(0, 2.6, 0)
			var tgt := at + across * 20.0 + Vector3(0, 0.05, 0)
			tgt.y = ground_y(tgt) + 0.05
			fx_event([Fx.EXPLODE, tgt, 0.38, "he", false, Vector3.ZERO, GunFx.flight_time("gmg", o.distance_to(tgt))])
			fx_event([Fx.SHOT, o, tgt, Fx.HIT_DIRT, "gmg", 0])
		"autocannon":
			# an IFV's 25 mm HE from 60 m off, walking across the focus a round at a
			# time (FL_DEBUG_ROCKETS=0.3 for a burst); FL_DEBUG_AC_VFX picks the look
			var o := at - across * 60.0 + Vector3(0, 2.6, 0)
			var tgt := at + across * (fmod(time * 2.3, 1.0) * 10.0 - 5.0)
			tgt.y = ground_y(tgt) + 0.05
			var look := OS.get_environment("FL_DEBUG_AC_VFX") if OS.has_environment("FL_DEBUG_AC_VFX") else "ac"
			fx_event([Fx.EXPLODE, tgt, 0.38, look, false, Vector3.ZERO, GunFx.flight_time("ac", o.distance_to(tgt))])
			fx_event([Fx.SHOT, o, tgt, Fx.HIT_DIRT, "ac", 0])
		"decoys":
			var up := OS.get_environment("FL_DEBUG_ROCKETS_UP").to_float() if OS.has_environment("FL_DEBUG_ROCKETS_UP") else 25.0
			fx_event([Fx.DECOYS, 0, at - across * 12.0 + Vector3(0, up, 0), across * 110.0])
		"a10":
			var st := at + across * Projectile.A10_START
			st.y = maxf(terrain.landform.height(at), terrain.landform.height(st)) + Projectile.A10_ALT
			spawn("projectile", {"ptype": ProjectileKind.A10, "team": 0, "pos": st, "vel": across * Projectile.A10_SPEED, "target": at, "fuse": 0.0, "thrower": 0})
		"pod":
			# a helicopter's rocket: fired by a vehicle (any will do), so drawn as one off a pod
			var by_v: int = (vehicles[0] as Vehicle).eid if not vehicles.is_empty() else 0
			spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": 0, "pos": from + Vector3(0, 6.0, 0), "vel": (across * 75.0 + Vector3(0, -12.0, 0)), "thrower": by_v})
		_:
			var speed := {"recoilless": 90.0, "atgm": 26.0, "sam": 40.0}.get(kind, 60.0) as float
			spawn("projectile", {"ptype": kind, "team": 0, "pos": from, "vel": across * speed, "thrower": 0, "target": at + across * 35.0 + Vector3(0, 2.5, 0)})
			fx_event([Fx.LAUNCH, from, across])


func _sweep_graveyard() -> void:
	while not _graveyard.is_empty() and _graveyard[0][1] < time:
		var e: Variant = _graveyard.pop_front()[0]
		if is_instance_valid(e):
			if e.is_inside_tree():
				e.queue_free()
			else:
				e.free()


func _exit_tree() -> void:
	if orders:
		orders.end(self, -1)  # (left before the end: the battle stops here)
	# (the trees' shapes stay for the next battle: TreeModels.warm_tree_shapes)
	if _ground_task >= 0:
		# (left while the ground was still being laid out: it works on this world's maps)
		WorkerThreadPool.wait_for_task_completion(_ground_task)
		_ground_task = -1
	if _roads_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_roads_task)
		_roads_task = -1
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
	for wm: WaterMap in [water, _ground_water]:
		if wm != null and wm.riprap != null:
			wm.riprap.water = null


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


## A machine gun placed on a trench goes into the trench as a gun bay: the spot
## on the trench line nearest `pos` (not right at its ends) and the heading
## square to the trench closest to the one asked for. {} if no trench is close.
func trench_mount_spot(pos: Vector3, yaw: float) -> Dictionary:
	var best := {}
	var bd := 1.7
	for st: Variant in structures_near(pos, 8.0):
		if st.skind != StructureKind.TRENCH or st.gone:
			continue
		var sg := TrenchNet.seg_of(st)
		var a: Vector3 = Defs.flat(sg[0])
		var b: Vector3 = Defs.flat(sg[1])
		var ab := b - a
		var span := ab.length()
		if span < 2.0:
			continue
		var t := clampf((Defs.flat(pos) - a).dot(ab) / (span * span), 1.2 / span, 1.0 - 1.2 / span)
		var q := a + ab * t
		var d := Defs.flat(pos - q).length()
		if d < bd:
			bd = d
			var n := Vector3(-ab.z, 0, ab.x).normalized()
			if n.dot(Defs.dir_of(yaw)) < 0.0:
				n = -n
			best = {"pos": q, "yaw": Defs.yaw_of(n)}
	return best


## A spot the coarse cover grid calls "in the trench" can be a pace outside the
## cut, standing on its lip, or at the foot of the back wall. A man sent there
## belongs on the fire step: the nearest point against the wall facing `face`.
func onto_fire_step(p: Vector3, face: Vector3) -> Vector3:
	var best := p
	var bd := 1.6
	for st: Variant in structures_near(p, 5.0):
		if st.skind != StructureKind.TRENCH or st.trench_depth() < 0.6:
			continue
		var sg := TrenchNet.seg_of(st)
		var a := Defs.flat(sg[0])
		var ab := Defs.flat(sg[1]) - a
		var length := ab.length()
		if length < 1.2:
			continue
		var dir := ab / length
		var side := Vector3(-dir.z, 0, dir.x)
		if side.dot(face) < 0.0:
			side = -side
		var q := a + dir * clampf(Defs.flat(p - a).dot(dir), 0.6, length - 0.6) + side * (TrenchNet.HALF_W - 0.34)
		var d := Defs.flat(q - p).length()
		if d < bd and trench_depth(q) >= 0.6:
			bd = d
			best = q
	return best


const TRENCH_ORDER_REACH := 4.0  # how near a trench a move order lands to be taken as into it (m)


## A squad told to hold a trench line mans it: a man to every pace and a half
## of fire step along the bays that face `face` near `pos`, nearest first, in
## the trench rather than spread in a ring on the ground round it. Clear of a
## gun bay's own crew. Fewer than n when the line there is short.
func trench_spots(pos: Vector3, face: Vector3, n: int) -> Array:
	var found := []
	for st: Variant in structures_near(pos, 12.0):
		if st.skind != StructureKind.TRENCH or st.trench_depth() < 0.85:
			continue
		var sg := TrenchNet.seg_of(st)
		var a := Defs.flat(sg[0])
		var ab := Defs.flat(sg[1]) - a
		var length := ab.length()
		if length < 2.4:
			continue
		var dir := ab / length
		var side := Vector3(-dir.z, 0, dir.x)
		if absf(side.dot(face)) < 0.7:
			continue  # running towards the enemy: nobody fires over its side
		if side.dot(face) < 0.0:
			side = -side
		var guns := TrenchFittings.gun_bays(st)
		var k := 0
		while 0.8 + k * Cover.SPACING * 1.2 <= length - 0.8:
			var t := 0.8 + k * Cover.SPACING * 1.2
			k += 1
			var q := a + dir * t + side * (TrenchNet.HALF_W - 0.34)
			var local := t - length * 0.5
			var clear := true
			for span: Variant in guns:
				if local > span[0] - 0.4 and local < span[1] + 0.4:
					clear = false
			if clear and Defs.flat(q - pos).length() < 10.0 and trench_depth(q) >= 0.6:
				found.append([Defs.flat(q - pos).length(), q])
	found.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out := []
	for f: Variant in found:
		if out.size() >= n:
			break
		out.append(f[1])
	return out


## A move order given at a trench: its fire-step spots (trench_spots), if
## the spot clicked is in the trench or right at its edge; none otherwise
## (an order to the field beside one doesn't pull the squad into it).
func trench_spots_at(pos: Vector3, face: Vector3, n: int) -> Array:
	var spots := trench_spots(pos, face, n)
	if spots.is_empty() or Defs.flat((spots[0] as Vector3) - pos).length() > TRENCH_ORDER_REACH:
		return []
	return spots


## The nearest dugout within r of p with room left in it, or null.
func dugout_for(p: Vector3, r: float) -> Structure:
	var best: Structure = null
	var bd := r
	for st: Variant in structures_near(p, r + 4.0):
		if not TrenchNet.has_dugout(st) or TrenchNet.dugout_room(st) <= 0:
			continue
		var d := Defs.flat(TrenchNet.dugout_door(st) - p).length()
		if d < bd:
			bd = d
			best = st
	return best


func trench_depth(p: Vector3, margin := 0.05) -> float:
	var depth := 0.0
	for st: Structure in _trenches_at(p):
		if is_instance_valid(st) and not st.gone:
			depth = maxf(depth, TrenchNet.depth_at(st, p, self, margin))
	return depth


func in_trench(p: Vector3) -> bool:
	return trench_depth(p) >= 0.6


## True when a shooter at `from` is looking along the trench bay that `p` is in
## (enfilade): the zig-zag keeps that to one short bay at a time.
func trench_enfiladed(p: Vector3, from: Vector3) -> bool:
	var to := Defs.flat(p - from)
	if to.length() < 1.0:
		return true
	to = to.normalized()
	for st: Variant in structures_near(p, 4.0):
		if st.skind == StructureKind.TRENCH and st.trench_depth() >= 0.6 and TrenchNet.inside(st, p):
			var sg := TrenchNet.seg_of(st)
			var ax := Defs.flat(sg[1] - sg[0]).normalized()
			return absf(ax.dot(to)) > 0.95
	return false


## Shared by the client's placement ghost and the server's validation.
## anywhere: as god mode puts one down, with no FOB to build from, no supply
## road to keep clear and no other FOB to keep its distance from (the ground,
## the water and what already stands there still count).
func placement_error(team: int, kind: String, pos: Vector3, yaw: float, anywhere := false) -> String:
	if not Defs.BUILDINGS.has(kind):
		return "Unknown building."
	var def: Dictionary = Defs.BUILDINGS[kind]
	if not team in def.teams:
		return "Your side can't build that."
	if not Defs.in_map(pos, 8.0):
		return "Too close to the map edge."
	var half: Vector2 = def.size * 0.5
	if kind == "trench":
		half.x += TrenchNet.HALF_W
		half.y = maxf(half.y, 2.0)
	if kind == "field_bridge":
		return _field_bridge_error(team, pos, yaw)
	if kind == "stone_ford":
		return _stone_ford_error(team, pos)
	if not terrain.landform.fits(pos, half, yaw):
		return "The ground is too steep or uneven to build here."
	var c := Vector2(pos.x, pos.z)
	if not water.is_empty():
		var b := Basis(Vector3.UP, yaw)
		for o: Vector3 in [Vector3.ZERO, Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, -half.y)]:
			var q: Vector3 = pos + b * o
			if water.wet_at(q) or water.on_deck(q):
				return "Can't build in the water." if kind != "dock" else "A dock stands on the shore, its jetty out over the water."
		if kind == "dock":
			# its jetty runs out over open water in front of it
			var f := Defs.dir_of(yaw)
			var wet_near := false
			var deep := false
			for k in range(int(half.y) + 1, int(half.y) + 28, 3):
				var q: Vector3 = pos + f * float(k)
				if float(k) <= half.y + 12.0 and water.wet_at(q):
					wet_near = true
				if water.deep_at(q):
					deep = true
					break
			if not (wet_near and deep):
				return "A dock must face open water: put it on the shore with its front to the sea or the river."
			if not anywhere and ((team == 0 and pos.z < -40.0) or (team == 1 and pos.z > 40.0)):
				return "Build docks on your own half of the map."
	elif kind == "dock":
		return "There's no water on this map."
	var clear := Defs.clear_of(kind)
	for st: Variant in structures_near(pos, 16.0 + clear + Defs.PAD_CLEAR):
		if st.skind == StructureKind.FLOOR or (kind == "trench" and st.skind == StructureKind.TRENCH) or (st.skind == StructureKind.TRENCH and kind in ["mg_nest", "hmg_nest"]):
			continue
		# a net goes up over whatever's to be hidden, and anything can go in under one
		if kind == "camo_net" or st.skind == StructureKind.CAMO_NET:
			if kind == "camo_net" and st.skind == StructureKind.CAMO_NET and Defs.flat(st.position - pos).length() < 3.0:
				return "There's a net here already."
			continue
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
		# a helipad keeps a ring round its pad clear, whichever goes up first:
		# nothing is built inside it, nor the pad laid where its ring takes in
		# something already standing (each footprint grown by its own ring)
		var st_clear := Defs.clear_of(st.skind)
		if clear + st_clear > 0.0 and Defs.obb_overlap(c, half - Vector2(0.12 - clear, 0.12 - clear), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12 - st_clear, 0.12 - st_clear), st.yaw):
			return "A helipad needs %d m clear all round: %s is too close." % [roundi(Defs.PAD_CLEAR), st.display_name()]
	if anywhere:
		return ""
	if not kind in ["mines", "wire", "trench", "sandbags", "fob", "camo_net"] and team >= 0 and team <= 1:
		var fp := Vector3(pos.x, 0, pos.z)
		for poly: Variant in roads[team]:
			var pts: PackedVector3Array = poly
			for i in range(pts.size() - 1):
				if Defs.dist_point_segment(fp, Defs.flat(pts[i]), Defs.flat(pts[i + 1])) < half.length() + 3.0:
					return "That would block your own supply road."
	if kind == "dock":
		pass  # (see above: the shore, our half)
	elif kind == "fob":
		# a town you hold is a foothold too: a FOB can go up near it
		var near_own := false
		for st in structures:
			if st.skind != StructureKind.FOB and st.skind != StructureKind.DEPOT and st.skind != StructureKind.TOWN:
				continue
			var d := Defs.flat(st.position - pos).length()
			if st.skind == StructureKind.FOB and d < Defs.FOB_MIN_SPACING:
				return "Too close to another FOB."
			if st.team == team and st.built and d < Defs.FOB_EXPAND_RADIUS:
				near_own = true
		if not near_own:
			return "A new FOB must be within %d m of one of yours, or of a town you hold." % int(Defs.FOB_EXPAND_RADIUS)
	elif not kind in Defs.FIELD_DEFENCES:
		var ok := false
		for st in structures:
			if st.skind == StructureKind.FOB and st.team == team and st.built and not st.wrecked and Defs.flat(st.position - pos).length() < Defs.BUILD_RADIUS:
				ok = true
				break
		if not ok:
			return "Must be within %d m of a working FOB." % int(Defs.BUILD_RADIUS)
	return ""


## The longest field bridge engineers can throw across (m): a Bailey's
## longest single span, a pontoon bridge as many boats as a company carries.
const FIELD_BRIDGE_MAX := 60.0


## Where a field bridge laid across the water at `pos` would run, `yaw` the way
## across: [its middle, its length], from a couple of metres up one bank to a
## couple up the other; [] if there's no bank within reach either way, or the
## way across meets a bridge already there.
func field_bridge_span(pos: Vector3, yaw: float) -> Array:
	if water.is_empty() or not water.wet_at(pos):
		return []
	var f := Defs.dir_of(yaw)
	var reach := PackedFloat32Array()
	for sd: float in [-1.0, 1.0]:
		var d := 0.0
		var dry := -1.0
		while d < FIELD_BRIDGE_MAX:
			d += 0.5
			var q := pos + f * (sd * d)
			if water.on_deck(q):
				return []
			if not water.wet_at(q):
				dry = d
				break
		if dry < 0.0:
			return []
		reach.append(dry + 2.0)
	var length := reach[0] + reach[1]
	if length > FIELD_BRIDGE_MAX:
		return []
	var mid := pos + f * ((reach[1] - reach[0]) * 0.5)
	return [Vector3(mid.x, 0.0, mid.z), length]


## The way across the water at `pos` a field bridge is shortest (square
## across the stream), as a yaw; INF if there's no way across here.
func field_bridge_yaw(pos: Vector3) -> float:
	var best := INF
	var best_len := INF
	for i in 24:
		var y := i * PI / 24.0
		var sp := field_bridge_span(pos, y)
		if not sp.is_empty() and float(sp[1]) < best_len - 0.01:
			best_len = sp[1]
			best = y
	return best


func _field_bridge_error(team: int, pos: Vector3, yaw: float) -> String:
	if water.is_empty() or not water.wet_at(pos):
		return "A field bridge goes across water: click on the river where it's to cross."
	var sp := field_bridge_span(pos, yaw)
	if sp.is_empty():
		return "Too wide to bridge here (%d m at most), or there's a bridge in the way." % int(FIELD_BRIDGE_MAX)
	var mid: Vector3 = sp[0]
	var half := Vector2(3.5, float(sp[1]) * 0.5)
	# (over the river, not along its edge: somewhere under it the water's deep)
	var deep := false
	var i := -half.y
	while i <= half.y and not deep:
		deep = terrain.base[terrain.idx_of(mid + Defs.dir_of(yaw) * i)] == TerrainMap.WATER
		i += 1.0
	if not deep:
		return "A field bridge goes across the river, not along its edge."
	if not Defs.in_map(mid, 8.0 + half.y):
		return "Too close to the map edge."
	var c := Vector2(mid.x, mid.z)
	for st: Structure in structures_near(mid, half.y + 16.0):
		if st.skind == StructureKind.FLOOR:
			continue
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
	# (from a bank you hold: a working FOB near one end of it)
	for st in structures:
		if st.skind == StructureKind.FOB and st.team == team and st.built and not st.wrecked:
			for e: float in [-1.0, 1.0]:
				if Defs.flat(st.position - (mid + Defs.dir_of(yaw) * (e * half.y))).length() < Defs.FOB_EXPAND_RADIUS:
					return ""
	return "One end must be within %d m of a working FOB." % int(Defs.FOB_EXPAND_RADIUS)


## How far from a ford a click still means that ford.
const FORD_REACH := 18.0


## The natural ford nearest `pos` (within FORD_REACH), and the stone ford
## engineers would lay on it: [its middle, its yaw (square across the
## stream), its length from bank to bank with an apron up each], or [] if
## there's no ford here.
func stone_ford_at(pos: Vector3) -> Array:
	if water.is_empty():
		return []
	var best := Vector3.INF
	var bd := FORD_REACH
	for f: Vector3 in water.fords:
		var d := Defs.flat(f - pos).length()
		if d < bd:
			bd = d
			best = f
	if best == Vector3.INF:
		return []
	var y := field_bridge_yaw(best)
	if y == INF:
		return []
	var sp := field_bridge_span(best, y)
	return [sp[0], y, float(sp[1]) + 4.0]


func _stone_ford_error(team: int, pos: Vector3) -> String:
	var sf := stone_ford_at(pos)
	if sf.is_empty():
		return "A stone ford is laid on a ford: click where the river is shallow enough to wade."
	var mid: Vector3 = sf[0]
	var yaw: float = sf[1]
	var half := Vector2(float(Defs.BUILDINGS.stone_ford.size.x) * 0.5, float(sf[2]) * 0.5)
	if not Defs.in_map(mid, 8.0 + half.y):
		return "Too close to the map edge."
	var c := Vector2(mid.x, mid.z)
	for st: Structure in structures_near(mid, half.y + 16.0):
		if st.skind == StructureKind.FLOOR:
			continue
		if st.skind == StructureKind.STONE_FORD and Defs.flat(st.position - mid).length() < 1.0:
			return "This ford is paved already." if st.built else "This ford is being paved already."
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
	for st in structures:
		if st.skind == StructureKind.FOB and st.team == team and st.built and not st.wrecked \
				and Defs.flat(st.position - mid).length() < Defs.FOB_EXPAND_RADIUS + half.y:
			return ""
	return "The ford must be within %d m of a working FOB." % int(Defs.FOB_EXPAND_RADIUS)


func push_props(e: Entity, d: Dictionary) -> void:
	if e is Structure and structure_view:
		structure_view.unbatch(e)
		if d.has("pos"):
			structure_view.remove(e)
			structure_view.add(e)
	if recording:
		recording.changed(e.eid, d)
	if not srv or ready_peers.is_empty():
		return
	var cur: Dictionary = _pend_props.get(e.eid, {})
	cur.merge(d, true)
	_pend_props[e.eid] = cur


func fx_event(ev: Array) -> void:
	if recording and not recording.stopped:
		recording.events.append(ev.duplicate(true))
	if has_view:
		fx.play(ev)
	if srv and not ready_peers.is_empty():
		_pend_fx.append(ev)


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
	# instead, by the time it takes rather than by the tick: _load_tick)
	if terrain and loaded:
		terrain.tick(2500)
	_grave_t -= dt
	if _grave_t <= 0.0:
		_grave_t = 5.0
		_sweep_graveyard()
	if not srv:
		if not settings.get("replay", false):
			time = minf(time + dt, _snapshot_time + 0.1)
		_net_in_t += dt
		if _net_in_t >= 1.0:
			net_in_bps = _net_in / _net_in_t
			_net_in = 0.0
			_net_in_t = 0.0
		if pilot:
			pilot.local_tick(dt)
		return
	# A private battle begins once its renderer has built the initial world.
	# Network flushing continues, so loading never advances combat unseen.
	if orders:
		orders.tick(self, dt, _local_loading)
	if _local_loading:
		_flush()
		return
	if tick_hook.is_valid():
		tick_hook.call()
	time += dt
	var tp := _p("terrain + cleanup", t0)
	if recording:
		recording.before_tick()
	_flush()
	tp = _p("network", tp)
	nav.update_hier()
	tp = _p("navigation rebuild", tp)
	nav.process_paths()
	tp = _p("pathing", tp)
	_rebuild_uhash()
	tp = _p("spatial hash", tp)
	combat.land_cannon_rounds()
	if pilot:
		pilot.host_tick()
		if late_hook.is_valid():
			late_hook.call()
		pilot.local_tick(dt)
	for e: Variant in soldiers.duplicate():
		if not e.gone:
			e.sim(dt)
			if has_view:
				e.ip_capture()
	tp = _p("soldiers", tp)
	for e: Variant in sim_structures.duplicate():
		if not e.gone:
			e.sim(dt)
	tp = _p("structures", tp)
	fires.tick(dt)
	if leftovers:
		leftovers.tick(dt)
	flares.tick()
	if _debug_rockets > 0.0:
		_debug_rocket_pass()
	tp = _p("fire", tp)
	for arr: Variant in [vehicles.duplicate(), projectiles.duplicate(), drones.duplicate(), pets]:
		for e: Variant in arr:
			if not e.gone:
				e.sim(dt)
				if has_view and e is Vehicle:
					e.ip_capture()
	defence.tick()
	tp = _p("vehicles+projectiles", tp)
	for sq: Variant in squads.values():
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
		_send_snapshots()
	tp = _p("snapshots", tp)
	_team_t -= dt
	if _team_t <= 0.0:
		_team_t = 0.5
		team_info = rules.team_summary()
		for p: Variant in ready_peers:
			var view := view_of(p)
			if view < 0:
				rpc_id(p, "_rpc_team", team_info)
			else:
				var mine := [{}, {}]
				mine[view] = team_info[view]
				rpc_id(p, "_rpc_team", mine)
	_reveal_t -= dt
	if _reveal_t <= 0.0:
		_reveal_t = 0.4
		_reveal_pass()
	tp = _p("team + reveal", tp)
	tick_ms = lerpf(tick_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.05)
	prof["TOTAL"] = tick_ms
	sim_usec += Time.get_ticks_usec() - t0
	if measure_ticks:
		var elapsed := (Time.get_ticks_usec() - t0) / 1000.0
		measured_ticks.append(elapsed)
		if elapsed > float(measured_worst_tick.get("total_ms", 0.0)):
			measured_worst_tick = {"time": time, "total_ms": elapsed, "systems_ms": _measured_tick_systems.duplicate()}
	net_out_bps = lerpf(net_out_bps, _net_out / maxf(dt, 0.001), 0.05)
	_net_out = 0.0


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


func _flush() -> void:
	if ready_peers.is_empty():
		_pend_spawn.clear()
		_pend_despawn.clear()
		_pend_props.clear()
		_pend_fx.clear()
		return
	if not _pend_spawn.is_empty():
		for p: Variant in ready_peers:
			var view := view_of(p)
			var kn: Dictionary = known.get(p, {})
			var arr := []
			for it: Variant in _pend_spawn:
				var e: Entity = entities.get(it[0])
				if e and not kn.has(e.eid):
					if can_know(e, view):
						arr.append(_initial_spawn(e, view))
						kn[e.eid] = true
					else:
						(_unrevealed[p] as Dictionary)[e.eid] = e
			if not arr.is_empty():
				rpc_id(p, "_rpc_spawn", arr)
		_pend_spawn.clear()
	if not _pend_despawn.is_empty():
		for p: Variant in ready_peers:
			var kn: Dictionary = known.get(p, {})
			var ids := []
			for id: Variant in _pend_despawn:
				if kn.has(id):
					ids.append(id)
					kn.erase(id)
			if not ids.is_empty():
				rpc_id(p, "_rpc_despawn", ids)
		_pend_despawn.clear()
	if not _pend_props.is_empty():
		for p: Variant in ready_peers:
			var view := view_of(p)
			var kn: Dictionary = known.get(p, {})
			var d := {}
			for id: Variant in _pend_props:
				if not kn.has(id):
					continue
				var props: Dictionary = _pend_props[id]
				var e: Entity = entities.get(id)
				if e and view >= 0 and e.team >= 0 and e.team != view and props.has("queue"):
					props = props.duplicate()
					props.erase("queue")
					if props.is_empty():
						continue
				d[id] = props
			if not d.is_empty():
				rpc_id(p, "_rpc_props", d)
		_pend_props.clear()
	if not _pend_fx.is_empty():
		# Unreliable events must fit a datagram even during a whole platoon's
		# opening volley. Reserve space for RPC and Variant array headers.
		var batch: Array = []
		var bytes := 64
		for event: Variant in _pend_fx:
			var size := var_to_bytes(event).size()
			if bytes + size > 1200 and not batch.is_empty():
				_to_ready("_rpc_fx", batch)
				batch = []
				bytes = 64
			batch.append(event)
			bytes += size
		if not batch.is_empty():
			_to_ready("_rpc_fx", batch)
		_pend_fx.clear()


func _to_ready(method: StringName, arg: Variant) -> void:
	for p: Variant in ready_peers:
		rpc_id(p, method, arg)


## Spectators see everything; players only learn about enemy units and
## buildings their side has actually spotted.
func view_of(p: int) -> int:
	return -1 if god_peers.has(p) else team_of_peer(p)


func can_know(e: Entity, view: int) -> bool:
	if view < 0 or e.team < 0 or e.team == view:
		return true
	if e is Projectile:
		return true
	if e is Structure:
		return ((e.seen_mask >> view) & 1) == 1
	return ((e.vis_mask >> view) & 1) == 1


func _reveal_pass() -> void:
	for p: Variant in ready_peers:
		var view := view_of(p)
		# (an observer knew everything from the start; a player in god mode
		# still has what his fog of war hid to be sent)
		if view < 0 and not god_peers.has(p):
			continue
		var arr := []
		for e: Entity in _take_reveals(p, view):
			arr.append(_initial_spawn(e, view))
			if arr.size() >= 80:
				rpc_id(p, "_rpc_spawn", arr)
				arr = []
		if not arr.is_empty():
			rpc_id(p, "_rpc_spawn", arr)


func _take_reveals(peer: int, view: int) -> Array:
	var out := []
	var pending: Dictionary = _unrevealed.get(peer, {})
	var kn: Dictionary = known.get(peer, {})
	for e: Entity in pending.values():
		if e.gone or kn.has(e.eid):
			pending.erase(e.eid)
		elif can_know(e, view):
			pending.erase(e.eid)
			kn[e.eid] = true
			out.append(e)
	return out


func _initial_spawn(e: Entity, view: int) -> Array:
	var state := StreamPeerBuffer.new()
	writing_view = view
	e.write_state(state)
	writing_view = -1
	var props := e.get_props()
	if view >= 0 and e.team >= 0 and e.team != view:
		props.erase("queue")
		props.erase("supply")
	return [e.eid, e.ekind(), props, state.data_array]


func mark_static_dirty(e: Entity) -> void:
	if recording and not recording.stopped:
		recording.dirty_static(e.eid)
	if srv and not e.gone and not ready_peers.is_empty():
		_dirty_static[e.eid] = e


func _snapshot_entities() -> Array:
	var list := []
	for e: Variant in soldiers + vehicles + projectiles + drones + pets:
		if e.gone:
			continue
		if e.is_static():
			if not e.net_dirty and time < e.resend_t:
				continue
			e.net_dirty = false
			e.resend_t = time + 2.5 + randf() * 1.5
		list.append(e)
	# Changed buildings go immediately; unchanged scenery is refreshed over
	# three seconds, rather than scanning the whole map fifteen times a second.
	var selected := _dirty_static.duplicate()
	_dirty_static.clear()
	for i in ceili(structures.size() / 45.0):
		if structures.is_empty():
			break
		_static_cursor %= structures.size()
		var e: Entity = structures[_static_cursor]
		_static_cursor += 1
		selected[e.eid] = e
	for e: Entity in selected.values():
		if not e.gone:
			e.net_dirty = false
			list.append(e)
	return list


func _send_snapshots() -> void:
	if ready_peers.is_empty():
		return
	var list := _snapshot_entities()
	var by_view := {}
	for p: Variant in ready_peers:
		var v := view_of(p)
		if not by_view.has(v):
			by_view[v] = _build_snapshot(list, v)
		for pk: Variant in by_view[v]:
			rpc_id(p, "_rpc_snap", pk)
			_net_out += pk.size()


## The team whose snapshot is being written (-1 = full view). Entities use it
## to hide private details such as an enemy FOB's supply.
var writing_view := -1


func _build_snapshot(list: Array, view: int) -> Array:
	writing_view = view
	var packets := []
	var b := StreamPeerBuffer.new()
	b.put_float(time)
	for e: Variant in list:
		var hidden: bool = view >= 0 and e.team >= 0 and e.team != view and not can_know(e, view)
		if hidden and e is Structure:
			continue
		b.put_u32(e.eid)
		if hidden:
			b.put_u8(0)  # zero-length record: this unit is no longer visible to you
		else:
			var lp := b.get_position()
			b.put_u8(0)
			e.write_state(b)
			var end := b.get_position()
			b.seek(lp)
			b.put_u8(end - lp - 1)
			b.seek(end)
		if b.get_position() > 1100:
			packets.append(b.data_array)
			b = StreamPeerBuffer.new()
			b.put_float(time)
	if b.get_position() > 4:
		packets.append(b.data_array)
	writing_view = -1
	return packets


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
		# (again: it has all of the battlefield it was sent, see _tell_had)
		_join_had[p] = true
		_stay_on_the_line(false)
		return
	# only players the lobby let in (not a peer that never said who it was)
	if not Net.players.has(p):
		return
	var t0 := Time.get_ticks_usec()
	var view := view_of(p)
	var kn := {}
	known[p] = kn
	_unrevealed[p] = {}
	var recs := []
	for e: Variant in entities.values():
		if not can_know(e, view):
			(_unrevealed[p] as Dictionary)[e.eid] = e
			continue
		recs.append(_join_rec(e, view))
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
		print("JOIN sent peer %d %d entities in %d kB (%.1f ms)" % [p, recs.size(), sent / 1024, (Time.get_ticks_usec() - t0) / 1000.0])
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
var _join_had := {}  # those of them that have said they have all of it (see _tell_had)


@rpc("authority", "call_remote", "reliable")
func _rpc_spawn(arr: Array) -> void:
	for it: Variant in arr:
		_queue_ent(int(it[0]), String(it[1]), it[2], it[3] if it.size() > 3 else PackedByteArray())
	if loaded and not focused:
		_try_focus()


@rpc("authority", "call_remote", "reliable")
func _rpc_despawn(ids: Array) -> void:
	for id: Variant in ids:
		_spawn_states.erase(id)
		var e: Entity = entities.get(id)
		if e:
			despawn(e)
		elif _load_rec.has(id):
			# gone before we got round to building it
			(_load_rec[id] as Array)[1] = ""
			_load_rec.erase(id)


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
		elif _load_rec.has(id):
			# (still waiting to be built: it's built as it is now)
			((_load_rec[id] as Array)[2] as Dictionary).merge(d[id], true)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_snap(data: PackedByteArray) -> void:
	var started := Time.get_ticks_usec()
	var n := data.size()
	_net_in += n
	if n < 4:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
	# Loading time and a slow host must not advance the client's battle clock.
	var snapshot_time := b.get_float()
	if not is_finite(snapshot_time) or snapshot_time < 0.0:
		return
	_snapshot_time = snapshot_time
	time = _snapshot_time
	snaps_in += 1
	while b.get_position() + 5 <= n:
		var id := b.get_u32()
		var ln := b.get_u8()
		var st := b.get_position()
		if st + ln > n:
			return
		var e: Entity = entities.get(id)
		if e:
			if ln > 0:
				e.read_state(b)
			elif local_team >= 0:
				e.vis_mask &= ~(1 << local_team)
		elif _load_rec.has(id):
			_spawn_states[id] = data.slice(st, st + ln)
		b.seek(st + ln)
	vp("snapshot decode", started)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _rpc_fx(evs: Array) -> void:
	# (nobody sees them under the loading screen, and a crater dug meanwhile
	# would be dug into ground still being laid out: _lay_ground)
	if not has_view or not loaded:
		return
	for ev: Variant in evs:
		fx.play(ev)


@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _rpc_team(d: Array) -> void:
	team_info = d


## (host) Turns the battle's weather to `m` (a mood: time of day and weather),
## for every player at once. Night shortens sight and rain damps the fires
## from this tick on, as if the battle had begun in it. False if it can't.
func set_mood(m: String) -> bool:
	if not srv or not Atmosphere.MOODS.has(m) or m == mood:
		return false
	take_mood(m)
	_to_ready("_rpc_mood", m)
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
	# (while loading, they're laid with the rest of the ground: _ground_done)
	if loaded:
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
# it says it's ready (_client_ready): the ground's shapes and kinds, then every
# entity it may know of, in a few compressed messages, then word that that's
# all. The client lays the ground out on a worker thread while the rest comes
# in, then builds what stands on it a slice at a time, then works out the cover
# map; the loading screen stays up meanwhile (main.gd), so the battle isn't
# built in a few huge frames after it's shown, and the connection is answered
# every frame, so the stream doesn't stall behind the building. Whatever the
# host sends meanwhile (new entities, changes, removals) queues up behind it.

const ENT_KINDS := ["soldier", "structure", "vehicle", "projectile", "drone", "pet"]
const JOIN_PACK := 400  # entities in each message of the join stream
const JOIN_MAX := 1 << 28  # (bytes) more than any battle unpacks to
const LOAD_SLICE_US := 45000  # building per frame under the loading screen (it still moves, at 15 fps or so)

## The battle as the host had it when we came in is all here and built (the
## host's is from the start).
var loaded := false
var load_frac := 0.0  # (client) how far it has got, 0..1
var _join_n := 0  # how many entities the host is sending
var _join_ground := false  # the ground has come
var _join_end := false  # and everything else
var _join_landform := PackedFloat32Array()
var _join_kinds := PackedByteArray()  # the host's ground kinds, until laid
var _load_q: Array = []  # [eid, kind ("" once gone), props], to build in the order they came
var _load_i := 0
var _load_rec := {}  # eid -> its record in _load_q, while it waits
var _load_step := 0
var _load_built := 0
var _load_cells := 0  # cover cells to work out after the building
var _cover_batch := 512  # and how many at a time (as many as take about a third of a slice)
var _cover_min := -1  # (or at least as many as TerrainMap shares out over its worker threads, if it does)
var _load_t0 := 0
var _load_marks: Array = []  # (FL_DEBUG_NET) when each stage was done
var _ground_task := -1
var _ground_water: WaterMap  # the water laid out off the main thread, then handed over


## One entity as the join stream carries it: [eid, its kind (ENT_KINDS), props].
## A structure leaves out what a new one has anyway: most of the map is trees,
## walls and floors that nothing has touched, and the client starts from the
## same defaults.
func _join_rec(e: Entity, view: int) -> Array:
	var initial := _initial_spawn(e, view)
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
	var d: Variant = _unpack(pk)
	if not d is Dictionary:
		push_error("The host's map didn't unpack.")
		return
	var relief: Variant = d.get("landform", PackedFloat32Array())
	if not Landform.valid(relief, MapDims.N):
		push_error("The host terrain is invalid.")
		return
	_join_landform = relief
	_join_n = int(d.get("n", 0))
	_join_got = 0
	_tell_had()
	water.from_dict(d.get("water", {}))
	roads = d.get("roads", [[], [], []])
	decor = d.get("decor", [])
	town_rect = d.get("town", Rect2())
	_join_kinds = d.get("kinds", PackedByteArray())
	_join_ground = true
	_load_mark("map")


@rpc("authority", "call_remote", "reliable")
func _rpc_join_ents(pk: Array) -> void:
	var arr: Variant = _unpack(pk)
	if not arr is Array:
		push_error("The host's entities didn't unpack.")
		return
	for it: Variant in arr:
		var k: Variant = it[1]
		_queue_ent(int(it[0]), ENT_KINDS[int(k)] if k is int else String(k), it[2], it[3])
	_join_got += arr.size()
	_tell_had()


## (client) Tells the host once it has every entity it said it was sending,
## by saying it's ready again (a host sending them mid-build waits for the
## word: see build; any other has answered already, and lets it go).
func _tell_had() -> void:
	if _join_got == _join_n and multiplayer.has_multiplayer_peer():
		_join_got = -1  # (said)
		_client_ready.rpc_id(1)


var _join_got := 0


@rpc("authority", "call_remote", "reliable")
func _rpc_join_end() -> void:
	_join_end = true
	_load_mark("stream")
	if has_view:
		_view_warm_up.call_deferred()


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
			add_child(stand_in)
			var rigged := stand_in.build(MocapCharacter.CLIPS, null)
			while rigged and not SoldierModel.MixamoClips.prepare(stand_in, true, WARM_SLICE_US):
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
		warm.queue_free()
		if OS.has_environment("FL_DEBUG_LOAD"):
			print("LOAD view: the first soldier warmed in %d ms" % ((Time.get_ticks_usec() - warm_started) / 1000))
	view_warming = false


## (_view_warm_up) True while it's under way: a client's load waits for it.
var view_warming := false
## (loading frames run 100-300 ms on their own: an 8 ms slice spread the clips
## over ~60 of them and held the load ~4 s longer; 40 ms keeps a frame under
## ~70 ms of clip fitting and done in a dozen or so)
const WARM_SLICE_US := 40000


func _warm_frame() -> bool:
	await get_tree().process_frame
	return is_inside_tree()


## (client) An entity the host has told us of: built at once in a running
## battle; while we're loading, it waits its turn behind the rest.
func _queue_ent(id: int, kind: String, props: Dictionary, state := PackedByteArray()) -> void:
	if entities.has(id) or _load_rec.has(id):
		return
	_spawn_states[id] = state
	if loaded:
		_build_ent(id, kind, props)
		return
	var rec := [id, kind, props]
	_load_q.append(rec)
	_load_rec[id] = rec


func _build_ent(id: int, kind: String, props: Dictionary) -> void:
	var e := _make(kind)
	e.world = self
	e.eid = id
	e.srv = false
	e.apply_props(props)
	e.name = "E%d" % id
	_register(e)
	add_child(e)
	if e is Structure and structure_view != null:
		e.defer_view = true
	e.on_spawned()
	if _spawn_states.has(id):
		var data: PackedByteArray = _spawn_states[id]
		_spawn_states.erase(id)
		if not data.is_empty():
			var buffer := StreamPeerBuffer.new()
			buffer.data_array = data
			e.read_state(buffer)
		elif local_team >= 0:
			e.vis_mask &= ~(1 << local_team)
	if e is Structure:
		_shash_add(e)
		terrain.structure_changed(e, true)
		if structure_view:
			structure_view.add(e)


func _process(_dt: float) -> void:
	if not srv and not loaded:
		if not _debug_load:
			_load_tick()
			return
		var step := _load_step
		var began := Time.get_ticks_usec()
		_load_tick()
		_step_us[step] += Time.get_ticks_usec() - began
		_step_frames[step] += 1
		if load_prof and step == 4:
			# (the wait for the view to warm up: whole frames, drawing included)
			var now := Time.get_ticks_usec()
			if _lf_last > 0:
				load_us["frame wall while warming"] = int(load_us.get("frame wall while warming", 0)) + now - _lf_last
			_lf_last = now


var _lf_last := 0


## (client) A frame's worth of loading: the ground (and, meanwhile, the set
## dressing), then the entities and the cover map a slice at a time.
func _load_tick() -> void:
	var t0 := Time.get_ticks_usec()
	_load_tick_steps()
	load_spare_us = maxi(0, LOAD_SLICE_US - (Time.get_ticks_usec() - t0))


## (client, loading) What this frame's _load_tick left of its slice:
## StructureView spends that as well on the scenery in view, so a frame of
## the loading screen does as much once the entities are all in as it did
## while they came.
var load_spare_us := 0


func _load_tick_steps() -> void:
	var t0 := Time.get_ticks_usec()
	if _load_t0 == 0:
		_load_t0 = t0
	if not _join_end:
		_take_stream(_load_step == 0 and not _join_ground or _load_step == 2)
	match _load_step:
		0:
			if not _join_ground:
				if LocalServer.pid > 0 and not LocalServer.build_progress.is_empty():
					var progress: Dictionary = LocalServer.build_progress
					build_stage.emit(String(progress.get("text", "Preparing the battlefield")), 0.14 + 0.26 * clampf(float(progress.get("frac", 0.0)) / 0.7, 0.0, 1.0))
				else:
					_load_stage("Waiting for the host", 0.0)
				return
			_lay_ground()
			_load_step = 1
			_load_stage("Laying out the town", 0.03)
		1:
			# (the street furniture stands on nothing the ground's work touches)
			set_decor(decor, town_rect)
			_load_mark("decor")
			_load_step = 2
			_load_stage("Shaping the ground", 0.1)
		2:
			if _ground_task >= 0 and not WorkerThreadPool.is_task_completed(_ground_task):
				_load_stage("Shaping the ground", 0.1 + 0.08 * terrain.landform_progress)
				return
			# (a part a frame: the carved banks, the roads, the water's meshes)
			_ground_done(_ground_part)
			_ground_part += 1
			if _ground_part < 4:
				return
			_load_step = 3
			_load_stage("Moving in", 0.2)
		3:
			# The host is answered as the building goes, every few milliseconds,
			# not once a frame: it sends the next lot of entities only on word
			# that the last came, and a frame here is a long one. With the
			# ground laid sooner than the entities come, building them waited
			# on that word going out.
			var answered := t0
			while Time.get_ticks_usec() - t0 < LOAD_SLICE_US:
				if _load_i >= _load_q.size():
					if _join_end:
						break
					_take_stream(false)
					answered = Time.get_ticks_usec()
					if _load_i >= _load_q.size():
						break  # (nothing more has come yet)
				elif not _join_end and Time.get_ticks_usec() - answered > STREAM_ANSWER_US:
					_take_stream(false)
					answered = Time.get_ticks_usec()
				var rec: Array = _load_q[_load_i]
				_load_i += 1
				if String(rec[1]) == "":
					continue
				_load_rec.erase(rec[0])
				_build_ent(int(rec[0]), String(rec[1]), rec[2])
				_load_built += 1
			# The camera goes to the base as soon as it has come, so the scenery
			# in view is built while the rest comes in, not after it. (A
			# mission's opening view is sent after its entities.)
			if not focused and String(settings.get("mission", "")) == "":
				_try_focus()
			if _load_i >= _load_q.size():
				_load_q.clear()
				_load_i = 0
				if _join_end:
					if _load_cells == 0:
						_load_mark("entities")
					_load_cells = maxi(1, terrain._queue.size() - terrain._qhead)
					_load_step = 4
					# Drawn from here on, behind the loading screen: the battle's
					# shaders compile a few at a time as the last of the scenery
					# goes up, not all in the one frame the world first shows
					# (a hundred and more, half a second and more of one frame)
					visible = true
			_load_stage("Moving in", 0.2 + 0.7 * minf(1.0, float(_load_built) / maxf(1.0, _join_n)))
		4:
			if _load_i < _load_q.size():
				_load_step = 3  # (more came in meanwhile)
				return
			# the cover every wall and hedge gives, worked out as the host did
			# when it laid the map out: in batches as big as fit the frame (a
			# big batch may be shared out over the worker threads)
			if _cover_min < 0:
				_cover_min = int(terrain.get_script().get_script_constant_map().get("THREAD_CELLS", 0))
			while terrain._qhead < terrain._queue.size() and Time.get_ticks_usec() - t0 < LOAD_SLICE_US:
				var c0 := Time.get_ticks_usec()
				terrain.tick(maxi(_cover_batch, _cover_min))
				var took := maxi(1, Time.get_ticks_usec() - c0)
				_cover_batch = clampi(int(_cover_batch * (LOAD_SLICE_US / 3.0) / took), 128, 1 << 16)
			var left: int = terrain._queue.size() - terrain._qhead
			_load_stage("Taking cover", 0.9 + 0.1 * (1.0 - float(left) / _load_cells))
			if terrain._queue.is_empty():
				_load_done()


## (client) What has come of the battlefield is taken in now, not at the next
## frame's poll. It comes as a few hundred pieces, and the host sends the next
## lot only on word that the last arrived: answering once a frame, a copy
## waited eight or ten frames for a map its host had sent in a tenth of a
## second. `waiting`: this frame has nothing to do but wait (for the map, or
## for the ground being laid on a worker), so it stays on the line for a
## while, answering as each lot comes.
func _take_stream(waiting_v: bool) -> void:
	# (a world put together by hand, as a test's, is in no tree and on no line)
	if not is_inside_tree() or not multiplayer.has_multiplayer_peer() or not multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return
	multiplayer.poll()
	if not waiting_v:
		return
	var until := Time.get_ticks_usec() + STREAM_WAIT_US
	while Time.get_ticks_usec() < until and not _join_end:
		if _load_step == 0 and _join_ground:
			break  # (the map is here: on with the ground)
		if _load_step == 2 and (_ground_task < 0 or WorkerThreadPool.is_task_completed(_ground_task)):
			break
		OS.delay_msec(1)
		multiplayer.poll()


const STREAM_WAIT_US := 30000
## (client, building its entities) How often the host is answered meanwhile.
const STREAM_ANSWER_US := 5000


func _load_stage(text: String, frac: float) -> void:
	load_frac = frac
	# (the loading screen runs from where the client's empty world left it to
	# where main.gd's warm-up takes over)
	var start := 0.4 if LocalServer.pid > 0 and _join_ground else 0.14
	build_stage.emit(text, start + (0.72 - start) * frac)


func _load_mark(what: String) -> void:
	loading_ms[what] = Time.get_ticks_msec() - _load_started
	if settings.has("perf_at") and not LocalServer.session.is_empty():
		LocalServer._write(".load" if srv else ".view-load", loading_ms)
	if _load_t0 == 0:
		_load_t0 = Time.get_ticks_usec()
	_load_marks.append("%s %.1f s" % [what, (Time.get_ticks_usec() - _load_t0) / 1000000.0])


## (client) The ground as the host has it: the water's shapes rasterized into
## the ground kinds and carved into the ground heights, and over that the kinds
## the host ended up with (a bridge deck or a paved square is road there
## because of the order its map was laid out in, which the shapes alone don't
## tell). Seconds of work, done on a worker thread while the rest comes in and
## the street furniture goes up; nothing else touches the ground meanwhile
## (entities wait to be built, effects aren't played, the cover map and the
## roads wait). The water is laid out by a WaterMap of its own, handed over
## when it's done, since the view reads the real one's decks every frame. (The
## carving says when it's done itself: Atmosphere takes the new heights to the
## view and the physics ground.)
func _lay_ground() -> void:
	_ground_water = WaterMap.new(self)
	_ground_water.from_dict(water.to_dict())
	# (the landform's own passes go here, in the native extension, which only
	# the main thread may call: a fraction of a second, where the worker's
	# script did them in seconds)
	_landform_laid = TerrainMap.native_landform()
	if _landform_laid:
		terrain.install_landform(_join_landform)
	_ground_task = WorkerThreadPool.add_task(_ground_job, false, "Laying out the ground")
	if has_view and atmo != null:
		# (the roads' ribbons hang on nothing the ground's work changes: on a
		# worker of their own meanwhile, see _rebuild_roads)
		_roads_asked = roads.duplicate(true)
		_roads_made = [[], [], []]
		_roads_wides = Atmosphere.street_wides(decor)
		_roads_bridges = water.bridges.duplicate(true)
		_roads_task = WorkerThreadPool.add_task(_roads_job, false, "Laying the roads")


var _landform_laid := false
# (client, loading) The roads' ribbons worked out ahead of the ground, on a
# worker: the roads they were asked for, kind by kind, and what came of them
# (Atmosphere.road_arrays).
var _roads_task := -1
var _roads_asked: Array = []
var _roads_made: Array = []
var _roads_wides: Array = []
var _roads_bridges: Array = []


func _roads_job() -> void:
	for t in 3:
		var polys: Array = _roads_asked[t]
		if not polys.is_empty():
			_roads_made[t] = Atmosphere.road_arrays(polys, t, _roads_wides, _roads_bridges)


## (client, loading) The ribbons of kind `t`'s roads if they were worked out
## ahead and the roads are still the ones asked for; else empty.
func _roads_ahead(t: int) -> Array:
	if _roads_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_roads_task)
		_roads_task = -1
	if _roads_asked.size() <= t or _roads_asked[t] != roads[t]:
		return []
	var made: Array = _roads_made[t]
	_roads_made[t] = []
	_roads_asked[t] = []
	return made


func _ground_job() -> void:
	if not _landform_laid:
		terrain.install_landform(_join_landform)
	var w := _ground_water
	if not w.is_empty():
		w.paint_kinds()
	var tm := terrain
	var k := _join_kinds
	if k.size() == tm.base.size():
		for i in k.size():
			if tm.base[i] != k[i]:
				tm.base[i] = k[i]
				tm._refresh_cell(i)
	if not w.is_empty():
		w.carve()


var _ground_part := 0  # (loading) which part of _ground_done is next


## The ground laid (the worker done): `part` 0 the water's carved banks and
## the bridges' decks, 1 the roads, 2 the water's meshes, 3 the air's survey
## of them, each its own frame while loading.
func _ground_done(part := -1) -> void:
	var t0 := Time.get_ticks_usec()
	if part <= 0:
		if _ground_task >= 0:
			WorkerThreadPool.wait_for_task_completion(_ground_task)
			_ground_task = -1
		var w := _ground_water
		_ground_water = null
		_join_kinds = PackedByteArray()
		_join_landform = PackedFloat32Array()
		if w and not w.is_empty():
			water.deck = w.deck
			water.mask = w.mask
			water.riprap = w.riprap
			if water.riprap:
				water.riprap.water = water
			water.version += w.version
			w.show_carved()
			# (the water was laid out with all the map's own bridges
			# standing: the ones down since, and those thrown across, as they are)
			for st: Structure in structures:
				if st.skind == StructureKind.BRIDGE and not st.gone:
					st._sync_deck(true)
		terrain.version += 1
		_load_mark("ground")
		_ground_part_ms("water, bridges", t0)
		if part == 0:
			return
		t0 = Time.get_ticks_usec()
	if part < 0 or part == 1:
		_rebuild_roads()
		_ground_part_ms("roads", t0)
		if part == 1:
			return
		t0 = Time.get_ticks_usec()
	if part < 0 or part == 2:
		_water_view(part == 2)
		_ground_part_ms("water view", t0)
		if part == 2:
			return
		t0 = Time.get_ticks_usec()
	# (the air's wind and rain over the water and ground: a frame of its own)
	if has_view and not water.is_empty() and atmo != null and atmo.air and part == 3:
		atmo.air.survey()
		_ground_part_ms("air survey", t0)


func _ground_part_ms(what: String, t0: int) -> void:
	if OS.has_environment("FL_DEBUG_LOAD"):
		print("LOAD ground: %s %.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])


var _load_held := {}  # (FL_DEBUG_LOAD) what the load waited on, and when last


## (loading) Whether the load waits on this, noted.
func _held(what: String, waits: bool) -> bool:
	if waits:
		_load_held[what] = Time.get_ticks_msec()
	return waits


func _load_done() -> void:
	_try_focus()
	# the grass (its worker works out where nothing grows, the longest single
	# job) set going with the rest, from the first frame the load waits: on
	# the ground as it will be, every structure on it by now
	if atmo != null and atmo.grass != null and not atmo.grass.early and focused:
		atmo.grass.early = true
		atmo.grass.set_process(true)
	if _held("first soldier", view_warming):
		return
	if _held("soldiers", soldier_view != null and soldier_view.warming()):
		return
	if structure_view != null and structure_view.warming():
		_held("scenery: " + structure_view.why, true)
		return
	if _held("street furniture", _decor_node != null and _decor_node.warming()):
		return
	if _held("light probes", atmo != null and atmo.light_probes != null and atmo.light_probes.warming(StructureView.LOAD_NEAR)):
		return
	if _held("sky and forest", atmo != null and atmo.warming()):
		return
	# the grass, while the loading screen is up still: grown after it lifted,
	# the field in front of the camera filled in and the paths and yards it
	# lays into the ground (its wear map) appeared a second or two into the
	# battle
	if atmo != null and atmo.grass != null and not atmo.grass.early:
		atmo.grass.early = true
		atmo.grass.set_process(true)
		return
	if _held("grass", atmo != null and atmo.grass != null and atmo.grass.warming()):
		return
	if OS.has_environment("FL_DEBUG_LOAD"):
		var last := []
		for k: String in _load_held:
			last.append("%s %.1f s" % [k, (int(_load_held[k]) - _load_started) / 1000.0])
		print("LOAD view: last waited on: " + ", ".join(last))
	loaded = true
	_load_mark("client ready")
	if is_inside_tree() and multiplayer.get_unique_id() != 1:
		_client_loaded.rpc_id(1)
		Net._long_timeout(1, false)
	set_process(false)
	visible = true  # (main.gd's warm-up draws its first frames behind the loading screen)
	_load_rec.clear()
	_load_mark("cover")
	if atmo and atmo.grass:
		atmo.grass.set_process(true)
	if hud and hud.has_method("refresh_minimap"):
		hud.refresh_minimap()
	_try_focus()
	_load_stage("Ready", 1.0)
	if _debug_load:
		for i in LOAD_STEPS.size():
			print("LOAD view: %-26s %6d ms in %4d frames" % [LOAD_STEPS[i], _step_us[i] / 1000, _step_frames[i]])
		var keys := load_us.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return int(load_us[a]) > int(load_us[b]))
		for k: String in keys.slice(0, 40):
			print("LOAD view cost: %-40s %7.1f ms  x%d" % [k, int(load_us[k]) / 1000.0, int(load_n.get(k, 0))])
		load_prof = false
		var bands := {}
		var focus: Vector3 = cam.focus_pos if cam else Vector3.ZERO
		for st: Structure in structures:
			if st.model != null:
				var band := mini(int(Defs.flat(st.position - focus).length() / 100.0), 10)
				bands[band] = int(bands.get(band, 0)) + 1
		print("LOAD view: built pieces by 100 m from the camera's focus: %s (focus %s, camera height %.0f)" % [bands, focus, cam.global_position.y if cam else 0.0])
		ModelBench.run(self)
		print("LOAD view: %d entities built %d ms and %d frames after the battle began to load (%s)" % [entities.size(), Time.get_ticks_msec() - _load_started, Engine.get_frames_drawn() - _load_frame0, ", ".join(_load_marks)])
	if OS.has_environment("FL_DEBUG_NET"):
		print("JOIN loaded %d entities: %s" % [entities.size(), ", ".join(_load_marks)])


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
		var ahead_v := _roads_ahead(t)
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
	var previous_teams := _scan_teams
	_scan_teams = {}
	_uhash.clear()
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
			var factor := terrain.concealment(pos)
			if time - s.last_shot_t > 8.0 and not s.is_moving() and (s.at_cover or s.posture == Soldier.Post.PRONE):
				factor *= 0.7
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
		perception.rebuild(contact_meta, contact_values)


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


func soldiers_near(p: Vector3, r: float) -> Array[Soldier]:
	var out: Array[Soldier] = []
	for e: Variant in units_near(p, r):
		if e is Soldier:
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


func remove_door(st: Structure) -> void:
	for k: Variant in _door_keys(st):
		var l: Array = door_cells.get(k, [])
		l.erase(st)
		if l.is_empty():
			door_cells.erase(k)


## The shut door a man at p heading dir is about to walk into, or null.
func door_in_way(p: Vector3, dir: Vector3) -> Structure:
	var l: Variant = door_cells.get(Vector2i(floori(p.x / 1.5), floori(p.z / 1.5)))
	if l == null:
		return null
	for st: Variant in l:
		if not st.gone and st.door_blocks(p, dir):
			return st
	return null


func vehicles_near(p: Vector3, r: float) -> Array[Vehicle]:
	var out: Array[Vehicle] = []
	var r2 := r * r
	for v: Vehicle in vehicles:
		var vp_v := v.position
		var dx := vp_v.x - p.x
		var dz := vp_v.z - p.z
		if dx * dx + dz * dz <= r2:
			out.append(v)
	return out


func _shash_cells(e: Structure) -> Array:
	var r: float = e.radius
	var out := []
	for x in range(floori((e.position.x - r) / SCELL), floori((e.position.x + r) / SCELL) + 1):
		for z in range(floori((e.position.z - r) / SCELL), floori((e.position.z + r) / SCELL) + 1):
			out.append(Vector2i(x, z))
	return out


func _shash_add(e: Structure) -> void:
	e.hash_cells = _shash_cells(e)
	for k: Variant in e.hash_cells:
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


func structures_near(p: Vector3, r: float, floors_only := false) -> Array:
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
	if battle:
		battle.squad_formed(sq)
	return sq


func remove_squad(sq: Squad) -> void:
	squads.erase(sq.sid)
	if battle:
		battle.squad_gone(sq)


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


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cmd(d: Dictionary) -> void:
	if not srv:
		return
	log_input(multiplayer.get_remote_sender_id(), d)
	execute_cmd(multiplayer.get_remote_sender_id(), d)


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


func _command_squads(peer: int, ids: Array) -> Array:
	var out := []
	for id: Variant in ids:
		var sq: Squad = squads.get(int(id))
		if sq and can_command_unit(peer, sq.team, sq.owner) and not sq in out:
			out.append(sq)
	return out


func _command_vehicles(peer: int, ids: Array) -> Array:
	var out := []
	for id: Variant in ids:
		var v: Variant = entities.get(int(id))
		if v is Vehicle and not v.is_auto() and can_command_unit(peer, v.team, v.owner_peer) and not v in out:
			out.append(v)
	return out


## An explicit human order takes an AI-controlled unit out of the strategic
## AI's allocation. Keep human owners unchanged for attribution and rejoining;
## every allied player can still command the unit, regardless of that owner.
func take_command(peer: int, sqs: Array, vehs: Array) -> void:
	if peer <= 0:
		return
	for sq: Variant in sqs:
		if sq.owner < 0 and can_command_unit(peer, sq.team, sq.owner):
			give_squad(sq, peer)
	for v: Variant in vehs:
		if v.owner_peer < 0 and can_command_unit(peer, v.team, v.owner_peer):
			give_vehicle(v, peer)


func execute_cmd(peer: int, d: Dictionary) -> void:
	if settings.get("replay", false):
		return
	if recording:
		recording.order(peer, d)
	if not srv:
		return
	if String(d.get("t", "")) in GodMode.ORDERS:
		GodMode.execute(self, peer, d)
		return
	if String(d.get("t", "")) == "demo_support":
		if _demo_ok(peer):
			rules.demo_support(String(d.get("kind", "")), d.pos, d.get("dir", Vector3.ZERO))
		return
	var team := team_of_peer(peer)
	if not team in [0, 1] or winner >= 0:
		return
	if mission:
		mission.on_cmd(peer, d)
	var t: String = d.get("t", "")
	var sqs := _command_squads(peer, d.get("squads", []))
	var vehs := _command_vehicles(peer, d.get("vehicles", []))
	# a routed squad runs whatever it's told, until it has rallied
	for sq: Variant in sqs.duplicate():
		if sq.drill == SquadDrill.ROUT and t != "retreat" and t != "unit":
			sqs.erase(sq)
			if peer > 0:
				send_msg_to(peer, "alert", "%s is routing - it won't take orders until it rallies." % sq.display_name())
	if not t in ["unit", "dismount", "stance", "roe", "prio", "pop_smoke"]:
		for sq: Variant in sqs:
			sq.order_n += 1
	# any order of your own to a delegated unit takes it back from the XO,
	# and he says so on the net (building and fire missions as much as moves);
	# standing orders (stance, fire discipline, target priority) and popping
	# smoke are only how they fight, and leave them with him
	if delegation and peer > 0 and not t in ["delegate", "take_back", "stance", "roe", "prio", "pop_smoke"]:
		delegation.release(sqs, vehs, "back under your command")
	if t != "dismount" and t != "pop_smoke":
		# a vehicle with a player at its controls is his: orders pass it by
		vehs = vehs.filter(func(v: Vehicle) -> bool: return not v.piloted)
	match t:
		"pilot":
			# take a vehicle's controls (see Pilot): any of your side's, the
			# ones that run themselves included
			var seat: Variant = entities.get(int(d.get("vehicle", 0)))
			if seat is Vehicle and can_command_unit(peer, seat.team, seat.owner_peer) and pilot.take(peer, seat):
				if not seat.is_auto():
					take_command(peer, [], [seat])
		"unpilot":
			# hand a vehicle back; with none, the hands come off his commander
			if pilot.seats.has(peer):
				if pilot.can_leave(peer):
					pilot.leave(peer)
				else:
					send_msg_to(peer, "alert", "No bank within reach to step off onto.")
			else:
				pilot.free_body(peer)
		"climb":
			# his commander up the tower at his feet, or (up one, or with no
			# target) down it again (Vantage, CommanderBody)
			var me := pilot.in_hand(peer)
			if me != null:
				var tw: Variant = entities.get(int(d.get("target", 0)))
				if me.perch >= 0 or me._down != null:
					if me.perch >= 0:
						me.release_mount()
				elif Vantage.is_vantage(tw) and tw.built and Defs.flat(Vantage.foot(tw) - me.position).length() < CommanderBody.REACH + 1.0:
					if Vantage.free_spot(tw, me.team) < 0:
						send_msg_to(peer, "alert", "No room up there, or the enemy holds it.")
					else:
						me.start_man(tw)
						me.stop_moving()
						stat("commander_climb")
		"drop":
			# his commander, by parachute over that spot (or, with one on the
			# field already, back into him): see Pilot.drop
			if d.get("pos") is Vector3:
				pilot.drop(peer, d.pos)
		"pilot_input":
			# the controls held as given until told otherwise: how a side's AI
			# (and a test) flies what it has taken. A player's own hands come
			# tick by tick instead (Pilot._rpc_input).
			if peer < 0:
				pilot.hold(peer, d)
		"delegate":
			# hand them to the XO with an intent: hold a sector, take an
			# objective, screen, wait in reserve, ambush (see Delegation)
			var kind := String(d.get("intent", ""))
			if delegation and peer > 0 and kind in Delegation.KINDS and d.has("pos"):
				var dsq := sqs.filter(func(q: Variant) -> Variant: return q.kind not in ["crew", "r_crew"])
				take_command(peer, dsq, vehs)
				delegation.assign(peer, team, kind, dsq, vehs, d.pos, d.get("face", Vector3.ZERO))
		"take_back":
			if delegation:
				if delegation.release(sqs, vehs, "back under your command").is_empty() and peer > 0:
					send_msg_to(peer, "info", "None of those were delegated.")
		"move":
			take_command(peer, sqs, vehs)
			var pos: Vector3 = d.pos
			var face: Vector3 = d.get("face", Vector3.ZERO)
			var mode: int = int(d.get("mode", 0))
			# dragged out by the player ("faced"): the vehicles are to end up
			# facing that way too, not just the men (see Vehicle.order_face)
			var vface := Defs.yaw_of(Defs.flat(face)) if bool(d.get("faced", false)) and face.length() > 0.1 else INF
			if face.length() < 0.1:
				var c := centroid_of(sqs, vehs)
				face = Defs.flat(pos - c).normalized() if c.distance_to(pos) > 1.0 else Vector3.FORWARD
			var side := face.cross(Vector3.UP).normalized()
			var n := sqs.size()
			for i in n:
				sqs[i].order_move(pos + side * (i - (n - 1) / 2.0) * 13.0, face, mode)
			# A shared travel order gives ground drivers the same pace setting as the walkers.
			var foot_mode := -1
			if not vehs.is_empty():
				for sq: Squad in sqs:
					if sq.members.any(func(man: Soldier) -> bool: return man.riding == null and man.can_take_orders()):
						foot_mode = clampi(mode, 0, Soldier.SPEEDS.size() - 1)
						break
			var m := vehs.size()
			var vslots := []
			for i in m:
				vslots.append(pos + side * (i - (m - 1) / 2.0) * 9.0 - face * (6.0 if n > 0 else 0.0))
			var ground := vehs.filter(func(v: Vehicle) -> bool: return not v.is_heli() and not v.is_boat() and not v.base() in ["supply", "uav", "attack_heli", "lift_heli"])
			if foot_mode < 0 and ground.size() >= 2 and ground.size() == m and centroid_of([], vehs).distance_to(pos) > 80.0:
				# a long drive: a column, in order of march (the one furthest
				# on leads), fanning out at the end from the outside in (see
				# Vehicle.order_column)
				ground.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return (a.position - pos).dot(face) > (b.position - pos).dot(face))
				var order := range(m)
				order.sort_custom(func(a: int, b: int) -> bool: return absf(a - (m - 1) / 2.0) > absf(b - (m - 1) / 2.0))
				var end := pos - face * (6.0 if n > 0 else 0.0)
				ground[0].order_column(null, ground[0], vslots[order[0]], end, vface)
				for i in range(1, m):
					ground[i].order_column(ground[i - 1], ground[0], vslots[order[i]], end, vface)
				stat("convoy")
			else:
				for i in m:
					vehs[i].order_move(vslots[i], foot_mode, vface)
		"assault", "defend":
			take_command(peer, sqs, vehs)
			var apos: Vector3 = d.pos
			var aface: Vector3 = d.get("face", Vector3.ZERO)
			if aface.length() < 0.1:
				var ac := centroid_of(sqs, vehs)
				aface = Defs.flat(apos - ac).normalized() if ac.distance_to(apos) > 1.0 else Vector3.FORWARD
			var aside := aface.cross(Vector3.UP).normalized()
			var an := sqs.size()
			# "plain": straight at it, no base of fire and no flanking (a green
			# AI commander's attack: see CommanderAI._apply_skill)
			var plain: bool = d.get("plain", false)
			for i in an:
				var sp: Vector3 = apos + aside * (i - (an - 1) / 2.0) * 13.0
				if t == "assault":
					sqs[i].order_assault(sp, aface, an == 1 and not plain)
				else:
					sqs[i].order_defend(sp, aface)
			# several squads attacking together: one fixes the enemy, the rest flank
			if t == "assault" and an >= 2 and not plain:
				AttackPlan.make(self, sqs, apos, aface)
			var am := vehs.size()
			for i in am:
				var vp_v: Vector3 = apos + aside * (i - (am - 1) / 2.0) * 9.0 - aface * (6.0 if an > 0 else 0.0)
				if t == "assault":
					vehs[i].order_assault(vp_v)
				else:
					vehs[i].order_move(vp_v)
		"dismount":
			# everyone, or "n" men, or squad "squad" (Vehicle.dismount)
			take_command(peer, [], vehs)
			for v: Variant in vehs:
				v.dismount(int(d.get("n", 0)), int(d.get("squad", 0)))
		"stance", "roe", "prio":
			# standing orders: they stick through every other order until changed
			# (Soldier.set_standing, Vehicle.set_standing); "v" is the setting
			var val := int(d.get("v", 0))
			var one: Variant = entities.get(int(d.get("soldier", 0)))
			if one is Soldier and t != "prio" and can_command_unit(peer, one.team, one.owner_peer):
				one.set_standing(t, val)
			if t != "prio":
				take_command(peer, sqs, [])
				for sq: Variant in sqs:
					sq.set_standing(t, val)
			if t != "stance":
				take_command(peer, [], vehs)
				for v: Variant in vehs:
					v.set_standing(t, val)
		"pop_smoke":
			for v: Variant in vehs:
				v.pop_smoke()
		"unit":
			var us: Variant = entities.get(int(d.get("soldier", 0)))
			if us is Soldier and can_command_unit(peer, us.team, us.owner_peer):
				if us.squad:
					if delegation and peer > 0:
						delegation.release([us.squad], [], "back under your command")
					take_command(peer, [us.squad], [])
				elif peer > 0 and us.owner_peer < 0:
					us.owner_peer = peer
					push_props(us, {"owner": peer})
				us.unit_order(d)
		"attack":
			var tgt: Entity = entities.get(int(d.get("target", 0)))
			if tgt and tgt.is_hostile_to(team):
				take_command(peer, sqs, vehs)
				for sq: Variant in sqs:
					sq.order_attack(tgt)
				for v: Variant in vehs:
					v.order_attack(tgt)
		"stop":
			take_command(peer, sqs, vehs)
			for sq: Variant in sqs:
				sq.order_stop()
			for v: Variant in vehs:
				v.order_stop()
		"retreat":
			take_command(peer, sqs, vehs)
			for sq: Variant in sqs:
				sq.order_retreat()
			for v: Variant in vehs:
				var f := rules.nearest_fob(team, v.position)
				if f:
					v.order_move(f.position + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)))
		"build":
			if rules.try_place(peer, team, String(d.kind), d.pos, float(d.get("yaw", 0.0)), sqs) != null:
				coop.deed(peer, "Placed %s" % String(Defs.BUILDINGS[String(d.kind)].name), d.pos)
		"build_many":
			var first := true
			var laid := 0
			var at := Vector3.ZERO
			for it: Variant in d.get("items", []):
				var sz := Vector3.ZERO
				if it.size() > 2 and Defs.BUILDINGS.has(String(d.kind)):
					sz = Vector3(clampf(float(it[2]), 1.5, 8.0), 3.0, (Defs.BUILDINGS[String(d.kind)].size as Vector2).y)
				if rules.try_place(peer, team, String(d.kind), it[0], float(it[1]), sqs, first, sz) != null:
					first = false
					laid += 1
					at = it[0]
			if laid > 0:
				coop.deed(peer, "Laid %d × %s" % [laid, String(Defs.BUILDINGS[String(d.kind)].name)], at)
		"fire_mission":
			var kind := String(d.get("kind", "he"))
			var pit = entities.get(int(d.get("building", 0)))
			if pit is Structure and pit.team == team:
				pit.queue_fire(d.pos, kind, peer)
			for av in vehs:
				if av.vdef.has("art") and av.fire_queue.size() < 3:
					var ad: Dictionary = av.vdef.art
					var dist: float = Defs.flat((d.pos as Vector3) - av.position).length()
					if dist < float(ad.get("min", 40.0)) or dist > float(ad.get("max", 240.0)):
						send_msg(team, "info", "%s: out of range (%d-%d m)." % [av.display_name(), int(ad.get("min", 40.0)), int(ad.get("max", 240.0))], av.position)
						continue
					take_command(peer, [], [av])
					av.fire_queue.append(d.pos)
					av.arty_t = minf(av.arty_t, time)
			take_command(peer, sqs, [])
			for sq in sqs:
				sq.order_fire_mission(d.pos, kind)
		"work":
			var tgt: Entity = entities.get(int(d.get("target", 0)))
			# (a bridge is anybody's to mend or finish, whoever began it)
			if tgt and (tgt.team == team or (tgt is Structure and tgt.skind == StructureKind.BRIDGE)):
				take_command(peer, sqs, [])
				for sq: Variant in sqs:
					sq.order_work(tgt)
		"demolish":
			# engineers to blow a bridge, anybody's (Squad.order_demolish)
			var br: Entity = entities.get(int(d.get("target", 0)))
			if br is Structure and br.can_demolish():
				var eng := sqs.filter(func(sq: Squad) -> bool: return sq.has_engineer())
				take_command(peer, eng, [])
				for sq: Squad in eng:
					sq.order_demolish(br, bool(d.get("hold", false)))
		"detonate":
			# a bridge rigged to blow (by this side) fired from the bank
			var rb: Entity = entities.get(int(d.get("target", 0)))
			if rb is Structure and rb.skind == StructureKind.BRIDGE:
				rb.fire_charges(team)
		"enter":
			var st: Variant = entities.get(int(d.get("target", 0)))
			# (a tower anyone may climb, whoever built it: Vantage)
			if st is Structure and (st.team == team or Vantage.is_vantage(st)):
				take_command(peer, sqs, [])
				for sq: Variant in sqs:
					sq.order_enter(st)
		"sling":
			var sv: Variant = entities.get(int(d.get("target", 0)))
			if sv is Vehicle and sv.team == team:
				for v: Variant in vehs:
					if v.can_sling(sv):
						take_command(peer, [], [v, sv])
						v.order_sling(sv)
						break
		"rope":
			# transport helicopters put the men aboard down ropes from a hover
			# over the spot (Vehicle.order_rope); several take a spot each
			if d.has("pos"):
				var ropers := vehs.filter(func(v: Vehicle) -> Variant: return v.can_rope())
				take_command(peer, [], ropers)
				var then: Vector3 = d.assault if d.get("assault") is Vector3 else Vector3.INF
				for i in ropers.size():
					var rv: Vehicle = ropers[i]
					var abreast := Defs.flat(d.pos - rv.position).normalized().cross(Vector3.UP)
					rv.order_rope(d.pos + abreast * (i - (ropers.size() - 1) * 0.5) * 24.0, then)
		"board":
			var bv: Variant = entities.get(int(d.get("target", 0)))
			if bv is Vehicle and bv.team == team:
				take_command(peer, sqs, [])
				for sq: Variant in sqs:
					sq.order_board(bv)
		"throw":
			take_command(peer, sqs, [])
			for sq in sqs:
				sq.order_throw(d.pos, String(d.get("kind", "frag")))
		"support":
			if rules.call_support(peer, team, String(d.get("kind", "")), d.pos, d.get("dir", Vector3.ZERO)):
				coop.deed(peer, "Called in %s" % String(Defs.SUPPORT[String(d.kind)].name), d.pos, true)
		"train", "research", "cancel", "rally", "tunnel_exit":
			var st = entities.get(int(d.get("building", 0)))
			if not (st is Structure) or st.team != team:
				return
			var queued: int = st.queue.size()
			match t:
				"train":
					st.queue_item(peer, String(d.item))
					if st.queue.size() > queued:
						coop.deed(peer, "Training %s at %s" % [Defs.item_name(String(d.item)), st.display_name()], st.position)
				"research":
					st.queue_research(peer, String(d.item))
					if st.queue.size() > queued:
						coop.deed(peer, "Researching %s" % Defs.item_name(String(d.item)), st.position, true)
				"cancel":
					st.cancel_last(peer)
				"rally":
					st.rally = d.pos
				"tunnel_exit":
					var ex: Variant = entities.get(int(d.get("exit", 0)))
					if ex is Structure:
						rules.tunnel_exit(st, ex, peer)
		"chat":
			var txt := String(d.get("text", "")).strip_edges().substr(0, 200)
			if txt == "":
				return
			var pname := "AI"
			if Net.players.has(peer):
				pname = String(Net.players[peer].name)
			if bool(d.get("team_only", false)):
				send_msg(team, "chat", "[TEAM] %s: %s" % [pname, txt])
			else:
				send_msg(-1, "chat", "%s: %s" % [pname, txt])


## Observer demo strikes: the host's own observer, or anyone watching an
## AI-only battle (never someone spectating a real match).
func _demo_ok(peer: int) -> bool:
	if team_of_peer(peer) >= 0:
		return false
	if peer == 1 or peer == multiplayer.get_unique_id() and srv:
		return true
	for id: Variant in Net.players:
		if int(Net.players[id].team) >= 0:
			return false
	return true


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


func _on_player_joined(id: int, team: int, pname: String) -> void:
	var reclaim := LocalServer.disconnected_peer if child_rules else 0
	log_input(id, {"t": "@joined", "team": team, "name": pname, "reclaim": reclaim, "player": Net.players.get(id, {})})
	if child_rules:
		LocalServer.disconnected_peer = 0
	player_joined(id, team, pname, reclaim)


## A player has come into the battle; `reclaim`, a local battle's player back
## under a new connection: what was his (peer `reclaim`) is his again.
func player_joined(id: int, team: int, pname: String, reclaim: int) -> void:
	if recording:
		recording.order(id, {"t": "player_joined", "team": team, "name": pname})

	if reclaim != 0:
		var old := reclaim
		for sq: Variant in squads.values():
			if sq.owner == old:
				sq.owner = id
		for e: Entity in entities.values():
			if e.owner_peer == old:
				e.owner_peer = id
				push_props(e, {"owner": id})
		if mission:
			mission.owner_changed(old, id)
		return
	battle.joined(id, team)
	if mission:
		if team == mission.side:
			mission.player_joined(id)
		send_msg(-1, "system", "%s joined the mission." % pname)
		return
	var f: Structure = null
	for st: Variant in rules.fobs(team, false):
		if f == null or st.completed_order < f.completed_order:
			f = st
	if f:
		var fwd := Vector3.FORWARD if team == 0 else Vector3.BACK
		var side := Vector3.RIGHT * world_rng_side()
		rules.spawn_squad("rifle_squad" if team == 0 else "fighter_cell", team, id, f.position + fwd * 11.0 + side, f.position + fwd * 18.0 + side)
		rules.spawn_squad("engineer_team" if team == 0 else "digger_team", team, id, f.position - fwd * 10.0 + side)
	send_msg(-1, "system", "%s joined the battle on the %s side." % [pname, Defs.TEAM_NAMES[team]])


func world_rng_side() -> float:
	return rng.randf_range(-12.0, 12.0)


## Who takes over a side's forces when one of its commanders goes: another
## player on that side, or else the AI.
func heir_of(team: int) -> int:
	var heir := 0
	for pid: Variant in Net.players:
		if int(Net.players[pid].team) == team:
			heir = int(pid)
	return heir if heir != 0 else -1 - team


## Who commands for `peer`: the peer, while they're here; while they're away,
## whoever took over their forces.
func acting_owner(peer: int, team: int) -> int:
	if peer <= 0 or Net.players.has(peer):
		return peer
	return heir_of(team)


## A squad or vehicle that came for a player who has left (one they had
## queued, say): it's theirs again if they come back.
func hold_for(peer: int, e: Variant) -> void:
	var keep: Dictionary = away_forces.get(peer, {})
	if keep.is_empty():
		return
	if e is Squad:
		keep.squads[(e as Squad).sid] = true
	elif e is Vehicle:
		keep.vehicles[(e as Vehicle).eid] = true
		for m: Variant in (e as Vehicle).passengers:
			if is_instance_valid(m) and m.squad:
				keep.squads[m.squad.sid] = true


func give_squad(sq: Squad, to: int) -> void:
	sq.owner = to
	for m in sq.members:
		m.owner_peer = to
		push_props(m, {"owner": to})


func give_vehicle(v: Vehicle, to: int) -> void:
	v.owner_peer = to
	push_props(v, {"owner": to})


func _on_player_left(id: int, team: int, pname: String) -> void:
	log_input(id, {"t": "@left", "team": team, "name": pname})
	player_left(id, team, pname)


func player_left(id: int, team: int, pname: String) -> void:
	if recording:
		recording.order(id, {"t": "player_left", "team": team, "name": pname})
	ready_peers.erase(id)
	pilot.peer_left(id)
	known.erase(id)
	_unrevealed.erase(id)
	if child_rules:
		return  # the authenticated launcher can reclaim exactly these forces
	if team < 0:
		send_msg(-1, "system", "%s left the game." % pname)
		return
	var new_owner := heir_of(team)
	var heir := maxi(new_owner, 0)  # (0: nobody left, the AI takes over)
	var keep := {"squads": {}, "vehicles": {}}
	for sq: Variant in squads.values():
		if sq.owner == id:
			keep.squads[sq.sid] = true
			give_squad(sq, new_owner)
	for v in vehicles:
		if v.owner_peer == id:
			keep.vehicles[v.eid] = true
			give_vehicle(v, new_owner)
	away_forces[id] = keep
	if mission:
		mission.owner_changed(id, new_owner)
		send_msg(-1, "system", "%s left the mission." % pname)
		return
	if heir == 0:
		var has_ai := false
		for c: Variant in commanders:
			if c.team == team:
				has_ai = true
		if not has_ai:
			commanders.append(CommanderAI.new(self, team))
		send_msg(-1, "system", "%s left. The AI takes over their forces." % pname)
	else:
		send_msg(-1, "system", "%s left. %s takes command of their forces." % [pname, String(Net.players[heir].name)])


## A player back after a dropped connection, a crash or a restart. Whatever of
## their force is still fighting comes back to them from whoever held it, and
## an AI that only stood in for a side left without commanders hands back
## command too (with all it was holding).
func _on_player_rejoined(id: int, old_id: int, team: int, pname: String) -> void:
	if child_rules:
		_on_player_joined(id, team, pname)
		return
	log_input(id, {"t": "@rejoined", "old": old_id, "team": team, "name": pname, "player": Net.players.get(id, {})})
	player_rejoined(id, old_id, team, pname)


func player_rejoined(id: int, old_id: int, team: int, pname: String) -> void:
	var keep: Dictionary = away_forces.get(old_id, {})
	away_forces.erase(old_id)
	battle.rejoined(old_id, id, team)
	stat("rejoined")
	if team < 0:
		send_msg(-1, "system", "%s is back, watching." % pname)
		return
	var back := 0
	for sid: Variant in keep.get("squads", {}):
		var sq: Squad = squads.get(int(sid))
		if sq and sq.team == team and sq.has_alive_members():
			give_squad(sq, id)
			back += 1
	for eid: Variant in keep.get("vehicles", {}):
		var v: Variant = entities.get(int(eid))
		if v is Vehicle and not v.gone and v.team == team:
			give_vehicle(v, id)
			back += 1
	for i in back:
		stat("rejoin_returned")
	# what they had queued is still on its way to them
	for st in structures:
		for q: Variant in st.queue:
			if int(q.owner) == old_id:
				q.owner = id
	if mission:
		mission.player_rejoined(id, back > 0)
		send_msg(-1, "system", "%s is back in the mission." % pname)
		return
	var ai := -1 - team
	var stood_down := false
	if not team in settings.get("ai_teams", []):
		for c: Variant in commanders.duplicate():
			if c.team == team:
				commanders.erase(c)
				stood_down = true
	if stood_down:
		for sq: Variant in squads.values():
			if sq.team == team and sq.owner == ai:
				give_squad(sq, id)
		for v in vehicles:
			if v.team == team and v.owner_peer == ai and not v.is_auto():
				give_vehicle(v, id)
		stat("rejoin_ai_stood_down")
		send_msg(-1, "system", "%s is back and takes command from the AI." % pname)
	elif back > 0:
		send_msg(-1, "system", "%s is back and takes command of their forces again." % pname)
	else:
		send_msg(-1, "system", "%s is back in the battle." % pname)


# --- debugging -----------------------------------------------------------------------------

var stats := {}


func stat(key: String) -> void:
	stats[key] = int(stats.get(key, 0)) + 1


func debug_stats() -> String:
	var c := [{}, {}]
	var own := [{}, {}]  # whose soldiers: a player's peer id, or "ai"
	for s in soldiers:
		if s.team < 0 or s.team > 1:
			continue
		var k: String = Soldier.Life.keys()[s.life]
		c[s.team][k] = int(c[s.team].get(k, 0)) + 1
		var o := str(s.owner_peer) if s.owner_peer > 0 else "ai"
		own[s.team][o] = int(own[s.team].get(o, 0)) + 1
	var out := "t=%.0f ents=%d" % [time, entities.size()]
	for t in 2:
		var ti: Dictionary = rules.team_summary()[t] if rules else {}
		out += " | %s %s own=%s veh=%d sup=%d inc=%d/min fobs=%d towns=%d" % [Defs.TEAM_NAMES[t], str(c[t]), str(own[t]), _count_veh(t), int(ti.get("supply", 0)), int(ti.get("inc", 0)),
			(ti.get("fobs", []) as Array).size(), (ti.get("towns", []) as Array).size()]
		var bl := {}
		for st in structures:
			if st.team == t and st.skind != StructureKind.DEPOT and st.skind != StructureKind.TOWN:
				var key: String = st.skind + ("" if st.built else "*")
				bl[key] = int(bl.get(key, 0)) + 1
		out += " bld=%s" % str(bl)
		# each squad's nerve (and the drill it's in)
		var mor := []
		for sq: Variant in squads.values():
			if sq.team == t and sq.has_alive_members():
				mor.append("%d%s" % [int(sq.morale), ("/" + sq.drill) if sq.drill != "" else ""])
		out += " mor=%s" % ",".join(mor)
	if not pets.is_empty():
		var by_st := {}
		var near := 0
		for p: Variant in pets:
			by_st[p.st] = int(by_st.get(p.st, 0)) + 1
			if not soldiers_near(p.position, 25.0).is_empty():
				near += 1
		out += "\n   pets=%d by state %s, %d with men within 25 m" % [pets.size(), str(by_st), near]
	out += "\n   events=%s" % str(stats)
	if settings.get("debug", false):
		for d: Variant in drones:
			out += "\n   drone%d phase=%d pos=%s tgt=%s life=%.1f dead=%s" % [d.eid, d.phase, str(d.position.snapped(Vector3.ONE * 0.1)), str(d.target_pos.round()), d.life_t, str(d.dead)]
		for v in vehicles:
			if v.vkind != "truck":
				out += "\n   %s%d t%d pos=%s hp=%d track=%s tgt=%s path=%d/%d" % [v.vkind, v.eid, v.team, str(v.position.round()), int(v.hp), str(v.track_broken), v.target.display_name() if v.target and not v.target.gone else "-", v.path_i, v.path.size()]
		for s in soldiers:
			out += """
   %s %s t%d %s pos=%s post=%s cov=%s at=%s h=%.2f m=%d up=%s bl=%s task=%s goal=%s supp=%d ammo=%d hp=%d tgt=%s vis=%d""" % [s.utype, s.sname, s.team, Soldier.Life.keys()[s.life], str(s.position.snapped(Vector3.ONE * 0.1)), Soldier.Post.keys()[s.posture], Soldier.Cov.keys()[s.cover_type], str(s.at_cover), s.cover_h, s.cover_mat, str(s.peek_up), str(s.blind), s.task, s.goal_kind, int(s.suppression), s.total_ammo(), int(s.hp), s.target.display_name() if s.target and not s.target.gone else "-", s.vis_targets.size()]
	if settings.get("debug_trucks", false):
		for v in vehicles:
			if v.vkind == "truck":
				out += "\n   truck%d t%d pos=%s route %d/%d ret=%s blocked=%.1f speed=%.1f" % [v.eid, v.team, str(v.position.round()), v.route_i, v.route.size(), str(v.returning), v.blocked_t, v.speed]
		for st in structures:
			if st.skind == StructureKind.FOB:
				out += "\n   fob %s t%d truck=%s truck_t=%.1f status=%s road=%d" % [st.sname, st.team, str(st.truck != null), st.truck_t, st.supply_status, st.road.size()]
		for tn: Variant in rules.town_list:
			out += "\n   town %s t%d stock=%d intact=%.2f cap=%d/%d truck=%s status=%s road=%d" % [tn.sname, tn.team, int(tn.supply), tn.intact, int(tn.cap_prog), tn.cap_team, str(tn.truck != null), tn.supply_status, tn.road.size()]
	if atmo and atmo.air:
		out += "\n " + atmo.air.stats_text()
	return out


func _count_veh(t: int) -> int:
	var n := 0
	for v in vehicles:
		if v.team == t and v.vkind != "truck":
			n += 1
	return n
