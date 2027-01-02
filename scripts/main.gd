extends Node
## Root: owns the menu and the World. Also understands a few command-line
## switches (after `--`) used for automated testing:
##   --aivai               host as spectator, both sides AI
##     --ai-difficulty=LEVEL or 0:LEVEL,1:LEVEL   recruit, regular, veteran or adaptive (every AI, or per side)
##   --play-orders=FILE [--check-replay=FOLDER]   play a battle again from its orders (a .flr file
##                         BattleOrders kept, or --record-orders'), checking it against a recording
##   --watch=FILE          watch a battle again from its orders, as the menu's Replays does
##   --bot-api=PORT [--bot-sides=0,1]   programs command those sides over a local
##                         socket instead of the AI (BotApi; FL_BOT_TOKENS seats them)
##   --host [--players=N]  host and start (when N players have joined; the
##                         lobby shows meanwhile)
##     --battle-name=NAME --coop --max-players=N --password=PW   the lobby's settings
##   --join=IP [--password=PW]   join a host
##   --team=N              the side to play (-1 spectator); a client registers with it
##   --ready [--say=TEXT]  once in the lobby: press Ready (and say something)
##   --drop-at=S [--rejoin-after=S2]   a client leaves the battle S seconds in, then
##                         presses Rejoin Battle S2 (default 5) seconds later
##   --rejoin              press Rejoin Battle (with --rejoin-file=PATH: the record a
##                         run with the same --rejoin-file left, as after a crash)
##   --list                with --host: list the battle on the matchmaker
##   --no-drop-in          with --host: nobody new may join once the battle runs
##   --find-match          press Find Match (joins a listed battle, or hosts one)
##   --login=EMAIL:PASSWORD [--signup=CALLSIGN]   sign in (or create the account) first
##   (and Online's own: --matchmaker=URL --account=PATH --no-stun)
##   --timescale=X --quit-after=SECONDS --stats=SECONDS --verbose
##   --screenshot=PATH --shot-at=SECONDS --focus=X,Z --zoom=D
##   --god=KIND:KEY        god mode open with that unit picked and one put down (squad:fighter_cell, vehicle:tank)
##   --sampler-audit       at --shot-at: check every scene shader drawn keeps to Compatibility's textures (ShaderBudget)
##   --lod-audit           at --shot-at: print what each script's models draw and how much has a level of detail (ModelLod)
##   --sound-dump=DIR      write every sound to DIR as WAVs, then quit
##   --insignia-dump=DIR   write the insignia art and catalog for the website (DIR = web), then quit
##   --insignia-sheet=PATH the whole collection of insignia on one image, then quit

var menu: Control
## The battle (World). This file names none of the game's classes, so loading
## it doesn't compile them: they compile behind the title (GameScripts).
var world: Node3D
var sea: Node3D
var _sea_download: SeaDownload  # while a browser fetches its ships
var probe: PerfProbe
## --perf-at: the measured stretch of a battle and its report (PerfRun).
var perf := PerfRun.new(self)
## What a test run's command line asks of each frame (TestHooks).
var hooks := TestHooks.new(self)
var console: Console
var args := {}
var _quit_at := -1.0
var _rematch := {}  # --rematch: the battle's options, until it has been started again
## How much longer than --quit-after a test client waits for the host's world
## before it gives up and quits anyway (its summary then says waited=-1).
const CLIENT_WAIT := 300.0
var _stats_every := 0.0
var _battle_pending := false  # the rank's battle clock starts once the world is running
var _curtains := false  # intro and loading screens (normal launches; tests skip them)
## While the menu is up, what any battle's view needs is got ready behind it
## (GameScripts.warm_view), this much of a frame at a time.
var _warm_view := false
const WARM_VIEW_US := 2000
var _curtain_layer: CanvasLayer
var _model_callback: JavaScriptObject


func _ready() -> void:
	if Links.handed_on:
		# The other copy owns the link. Skip menu setup and its background compile.
		set_process(false)
		return
	if "--startup-trace" in OS.get_cmdline_user_args():
		print("STARTUP main._ready at %d ms" % Time.get_ticks_msec())
	_read_args()
	_set_physics_rate()
	if OS.has_feature("web"):
		var manual_key: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('manual') || ''")
		if manual_key is String and not manual_key.is_empty():
			args["web-manual"] = manual_key
	if args.has("web-manual"):
		await _open_web_manual()
		return
	if not args.is_empty():
		# a test run: script errors fail it (its exit code; see TestRun)
		TestRun.watch()
	if args.has("perf-at"):
		Engine.max_fps = 0
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if args.has("managed-server"):
		_run_managed_server()
		return
	if args.has("offscreen") and DisplayServer.get_name() != "headless":
		_move_window_off_screen()
	if _run_tool():
		return
	_add_perf_tools()
	_add_menu()
	_curtains = args.is_empty() or args.has("curtain")
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.layer = 120
	add_child(_curtain_layer)
	if _curtains:
		_intro()
	Net.game_start.connect(_on_game_start)
	Net.net_error.connect(_on_net_error)
	_apply_setting_args()
	var port := int(args.get("port", Net.DEFAULT_PORT))
	if args.has("login"):
		await _test_login()
	if not _add_test_drivers():
		return
	if OS.has_feature("web"):
		var replay_url: Variant = JavaScriptBridge.eval("new URLSearchParams(location.search).get('replay') || ''")
		if replay_url is String and not replay_url.is_empty():
			args["replay"] = replay_url
	if args.has("orders-test"):
		# (a test: plays a single-player battle as a person would, for its orders to be replayed)
		var orders_test: Node = GameScripts.load_script("res://scripts/test/orders_test.gd").new()
		orders_test.set("main", self)
		add_child(orders_test)
	await _start_from_args(port)


## The command line's switches, without their dashes, into args (and, with
## --play-orders, the battle's own from its file).
func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--"):
			var kv := s.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("play-orders"):
		# (the battle is set up as it was: its seed, map, sides and levels come from the file)
		var head: Variant = JSON.parse_string(FileAccess.open(String(args["play-orders"]), FileAccess.READ).get_line()) if FileAccess.file_exists(String(args["play-orders"])) else null
		if head is Dictionary and head.get("settings") is String:
			_replay_head = head  # (started from its start settings: _start_replayed)
		elif head is Dictionary and head.get("args") is Dictionary:
			args.merge(head.args, true)
		else:
			push_error("not a battle's orders: " + String(args["play-orders"]))


## Soldiers with skinned models move at 120 physics ticks a second.
func _set_physics_rate() -> void:
	if args.has("skinned-units") or args.has("swat-units") or args.has("swat") or (DisplayServer.get_name() != "headless" and not InfantryAssets.gameplay_model.is_empty()):
		Engine.physics_ticks_per_second = 120
		Engine.max_physics_steps_per_frame = 12
		if OS.has_environment("FL_PHYSICS_HZ"):
			Engine.physics_ticks_per_second = int(OS.get_environment("FL_PHYSICS_HZ"))


## --web-manual: the website's model stage, the field manual on its own.
func _open_web_manual() -> void:
	# The website reuses the manual's model stage, with its own HTML roster and details.
	Settings.no_save = true
	var manual_layer := CanvasLayer.new()
	add_child(manual_layer)
	var field_manual: Control = GameScripts.load_script(GameScripts.FIELD_MANUAL).new()
	field_manual.set("embedded", true)
	manual_layer.add_child(field_manual)
	field_manual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The iframe sizes its model stage directly; desktop UI scaling fights that on resize.
	get_tree().root.size_changed.disconnect(Settings.apply_ui_scale)
	get_tree().root.content_scale_factor = 1.0
	await get_tree().process_frame
	if OS.has_feature("web"):
		_model_callback = JavaScriptBridge.create_callback(func(values: Array) -> void:
			if values.is_empty() or not values[0] is String:
				return
			if values[0] == "select" and values.size() > 1 and values[1] is String:
				var key: String = values[1]
				await field_manual.stop_support()
				field_manual.open("entry", key)
				await RenderingServer.frame_post_draw
				JavaScriptBridge.eval("parent.postMessage({type: 'frontline-model-ready', key: %s}, location.origin)" % JSON.stringify(key))
			elif values[0] == "demo" and values.size() > 1 and values[1] is String:
				var key: String = values[1]
				if await field_manual.play_support(key):
					JavaScriptBridge.eval("parent.postMessage({type: 'frontline-demo-ready', key: %s}, location.origin)" % JSON.stringify(key))
			else:
				field_manual.control_model(String(values[0])))
		JavaScriptBridge.get_interface("window").frontlineModelControl = _model_callback
		JavaScriptBridge.eval("window.addEventListener('message', function(e) { if (e.origin === location.origin && e.source === parent && e.data && e.data.type === 'frontline-model') window.frontlineModelControl(e.data.action, e.data.key); });")
		JavaScriptBridge.eval("const motion = matchMedia('(prefers-reduced-motion: reduce)'); const syncMotion = () => window.frontlineModelControl(motion.matches ? 'reduce-motion' : 'allow-motion'); motion.addEventListener('change', syncMotion); syncMotion();")
		JavaScriptBridge.eval("parent.postMessage({type: 'frontline-model-loaded'}, location.origin)")
		field_manual.demo_finished.connect(func() -> void: JavaScriptBridge.eval("parent.postMessage({type: 'frontline-demo-ended'}, location.origin)"))
	else:
		field_manual.open("entry", String(args["web-manual"]))
	set_process(false)


## --managed-server: this copy is a battle's simulation for the menu's copy.
func _run_managed_server() -> void:
	Net.game_start.connect(_on_game_start)
	LocalServer.ahead_wanted.connect(_lay_out_ahead)
	LocalServer.recycled.connect(_stand_by_again)
	if args.has("standby"):
		LocalServer.wait_child(String(args["managed-server"]))
	else:
		LocalServer.start_child(String(args["managed-server"]))


## --offscreen: renders for tooling never appear over the desktop.
func _move_window_off_screen() -> void:
	# renders for tooling (model sheets): the window starts minimized (the
	# render copy's override.cfg) and is moved far off-screen before it's
	# restored, so it never appears over the desktop or takes the focus
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_position(Vector2i(-12000, -12000))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_position(Vector2i(-12000, -12000))


## A run that makes something and quits, or shows one thing: true if this is one.
func _run_tool() -> bool:
	if args.has("sound-dump"):
		Sfx.dump(String(args["sound-dump"]))
		TestRun.quit(get_tree())
		return true
	if args.has("insignia-dump") or args.has("insignia-sheet"):
		if args.has("insignia-dump"):
			Insignia.dump(String(args["insignia-dump"]))
		if args.has("insignia-sheet"):
			var only := PackedStringArray() if not args.has("only") else String(args.only).split(",")
			Insignia.sheet(String(args["insignia-sheet"]), int(args.get("px", 96)), 16, only)
		TestRun.quit(get_tree())
		return true
	if args.has("platform-test"):
		# installing an update and reading links, as each system does it (offline, no game)
		var pt := _test_script("res://scripts/test/platform_test.gd")
		if pt:
			pt.run()
		TestRun.quit(get_tree())
		return true
	if args.has("ui-gallery"):
		# every interface component in each of its states, saved as an image (docs/UI.md)
		var gl := CanvasLayer.new()
		add_child(gl)
		var gal: Control = preload("res://scripts/test/ui_gallery.gd").new()
		gal.set("args", args)
		gl.add_child(gal)
		return true
	if args.has("soldier-sheet"):
		# a lineup of every kind of soldier, saved as an image (no menu, no game)
		var ss := _test_script("res://scripts/ui/debug/soldier_sheet.gd")
		if ss == null:
			TestRun.quit(get_tree())
			return true
		var sheet: Node3D = ss.new()
		sheet.set("args", args)
		add_child(sheet)
		return true
	return false


## Every frame measured, kept and shown: the probe, the run record, the
## graphics tuner, the overlay (F3) and the console (`).
func _add_perf_tools() -> void:
	probe = PerfProbe.new()
	probe.name = "PerfProbe"
	probe.main = self
	if args.has("hitch-log"):
		# every stutter, each with the view systems it went on (docs/DEVELOPMENT.md)
		probe.log_file = FileAccess.open(String(args["hitch-log"]), FileAccess.WRITE)
		probe.detail = true
		probe.hitch_ms = float(args.get("hitch-ms", 50.0))
	add_child(probe)
	# the last minutes of that, kept on disk for a crash report (and sent after a battle)
	var record: Node = preload("res://scripts/ui/debug/run_record.gd").new()
	record.name = "RunRecord"
	record.probe = probe
	record.main = self
	add_child(record)
	var tuner := GraphicsTuner.new()
	tuner.name = "GraphicsTuner"
	tuner.probe = probe
	tuner.main = self
	add_child(tuner)
	var overlay: CanvasLayer = preload("res://scripts/ui/debug/perf_overlay.gd").new()
	overlay.name = "PerfOverlay"  # (photo mode puts it away while it's on)
	overlay.probe = probe
	add_child(overlay)
	console = Console.new()
	console.name = "Console"
	console.main = self
	console.probe = probe
	add_child(console)


## The menu (not for a test driving the game through its port), and how
## its map is held for screenshots.
func _add_menu() -> void:
	# a test driving the game through its port never sees the menu, so it
	# isn't built: the menu and the screens it opens are a second or more of
	# compiling and building at every start, and a test run starts many games
	# (loaded, not preloaded, so this file doesn't compile them either)
	if not args.has("test-port") or args.has("join"):
		menu = load("res://scripts/ui/menu/menu.gd").new()
		var layer := CanvasLayer.new()
		layer.layer = 10
		add_child(layer)
		layer.add_child(menu)
		# the rest of the game compiles while the title plays, and then a
		# battle's simulation is started, ready for when one is (not in a
		# test run unless it asks: --prewarm; a test's battle loads them at
		# once anyway, and the engine keeps ~140 of a background load's
		# objects to the end, reported as leaked at every test's exit)
		if args.is_empty() or args.has("prewarm"):
			GameScripts.compile_in_background()
			LocalServer.want_standby()
			_warm_view = DisplayServer.get_name() != "headless"
	# --menu-cursor=X,Y: hold the cursor there, the map leaning after it (fractions of the screen; screenshots)
	if args.has("menu-cursor"):
		var mc := String(args["menu-cursor"]).split(",")
		TopoBackdrop.pin_cursor(Vector2(float(mc[0]), float(mc[1])))
	# --menu-clock=SECONDS: start the map that far into its drift and its colours
	if args.has("menu-clock"):
		TopoBackdrop.start_at(float(args["menu-clock"]))


## The switches that set settings and the run's clock.
func _apply_setting_args() -> void:
	if args.has("name"):
		Net.my_name = args.name
	if args.has("mood"):
		Settings.v["mood"] = String(args.mood)
	if not args.is_empty():
		Settings.no_save = true
	if args.has("perf"):
		Settings.v["perf"] = int(args.perf)
	if args.has("preset"):
		Settings.apply_preset(String(args.preset), false)
	# --set=key:value,key:value overrides single settings (render A/B tests)
	if args.has("set"):
		for kv in String(args["set"]).split(","):
			var pair := kv.split(":")
			if pair.size() == 2:
				var cur: Variant = Settings.v.get(pair[0])
				if cur is bool:
					Settings.v[pair[0]] = pair[1] == "true"
				elif cur is float:
					Settings.v[pair[0]] = float(pair[1])
				elif cur is String:
					Settings.v[pair[0]] = pair[1]
				else:
					Settings.v[pair[0]] = int(pair[1])
		Settings.apply_global()
	if args.has("novsync"):
		Settings.v["vsync"] = false
		Settings.apply_global()
	if args.has("timescale"):
		Engine.time_scale = float(args.timescale)
		Engine.max_physics_steps_per_frame = 16
	if args.has("quit-after"):
		_quit_at = float(args["quit-after"])
	if args.has("stats"):
		_stats_every = float(args.stats)


## What drives a test run: its port, the bot API, a battle's orders played
## again. False if the test port was asked for but isn't in this build.
func _add_test_drivers() -> bool:
	# --test-port=N: a test drives the game over a local socket (0: any free port)
	if args.has("test-port"):
		# (exported builds leave it out: export_presets.cfg)
		var tps: Script = load("res://scripts/test/test_port.gd") if ResourceLoader.exists("res://scripts/test/test_port.gd") else null
		if tps == null:
			print("TESTPORT isn't in this build: run the game from source")
			TestRun.fail()
			TestRun.quit(get_tree())
			return false
		var tp: Node = tps.new()
		tp.set("main", self)
		add_child(tp)
	# --bot-api=PORT: programs command sides of the battle over a local socket
	# (BotApi; 0: any free port), the battle running at its own pace
	if args.has("bot-api"):
		var api: Node = GameScripts.load_script("res://scripts/game/bots/bot_api.gd").new()
		api.name = "BotApi"
		api.set("main", self)
		add_child(api)
	# --play-orders=FILE: a benchmark battle played again from its settings and orders (OrderFeed)
	if args.has("play-orders"):
		_add_order_feed()
	return true


## What the command line starts: a replay, a battle on its own, a hosted
## one or a joined one (none of them: the menu).
func _start_from_args(port: int) -> void:
	if args.has("replay-test"):
		var replay_test: Node = GameScripts.load_script("res://scripts/test/replay_test.gd").new()
		replay_test.main = self
		add_child(replay_test)
	elif args.has("replay"):
		open_replay(String(args.replay))
	elif not _replay_head.is_empty():
		_start_replayed(_replay_head)
	elif args.has("watch"):
		# --watch=FILE: watch a battle again from its orders (.flr), as the menu's Replays does
		var why := watch_orders(String(args.watch))
		if not why.is_empty():
			push_error(why)
	elif args.has("sea-port") or args.has("sea-replay"):
		open_sea_port()
	elif args.has("local-server"):
		await _launch_local_server()
	elif args.has("scenario") or args.has("aivai") or (args.has("mission") and not args.has("host")):
		start_local(args)
	elif args.has("host"):
		await _host_from_args(port)
	elif args.has("rejoin"):
		menu._rejoin()
	elif args.has("join") or args.has("find-match"):
		if args.has("team"):
			Net.join_team = int(args.team)
		if args.has("join"):
			menu._join_direct(String(args.join), port, String(args.get("password", "")))
		else:
			menu._find_match()
		if args.has("ready") or args.has("say"):
			Net.lobby_updated.connect(_lobby_test_actions)


## --local-server: a battle simulated in a process of its own, as the menu plays one.
func _launch_local_server() -> void:
	var options := {"ai_fill": not args.has("scenario"), "fixed_seed": int(args.get("seed", 3)), "stress_units": int(args.get("units", 500)), "stress_mode": String(args.get("stress-mode", "combat")), "stress_scenery": int(args.get("scenery", 200))}
	options["map_size"] = int(args.get("map-size", 1024))
	options["biome"] = String(args.get("biome", "valley"))
	options["benchmark_output"] = String(args.get("perf-json", ""))
	options["stress_generated"] = args.has("stress-generated")
	options["stress_vehicles"] = int(args.get("vehicles", 0))
	if args.has("record-replay"):
		options["record_replay"] = ProjectSettings.globalize_path(String(args["record-replay"]))
	if args.has("stress-commanders"):
		options["ai_fill"] = true
	if args.has("perf-at"):
		options["perf_at"] = float(args["perf-at"])
		options["perf_details"] = args.has("perf-details")
		options["perf_duration"] = float(args.get("perf-duration", 10))
	if args.has("scenario"):
		options["scenario"] = String(args.scenario)
		options["scenario_player"] = args.has("play")
		options["scenario_barracks"] = args.has("scenario-barracks")
	if args.has("mission"):
		options["mission"] = String(args.mission)
		options["mission_autoplay"] = args.has("autoplay") or not args.has("play")
		options.merge(_holdout_args(args), true)
	if args.has("prewarm"):
		# --prewarm=S: the battle started S seconds after the menu, as a
		# player would, its simulation started in the meantime (and, as
		# the menu has it, its battlefield laid out)
		# (--prewarm=ready: as soon as that's laid out, however long this
		# computer takes, or after two minutes)
		LocalServer.hint(options)
		LocalServer.want_standby()
		if String(args.prewarm) == "ready":
			var until := Time.get_ticks_msec() + 120000
			while not LocalServer.standby_laid_out() and Time.get_ticks_msec() < until:
				await get_tree().create_timer(0.2).timeout
		else:
			await get_tree().create_timer(float(args.prewarm)).timeout
	if args.has("rematch"):
		# --rematch=S: S seconds into the battle the player leaves it and
		# starts the same one again, as from the menu (its simulation is
		# the first battle's, kept: LocalServer.release)
		_rematch = options
		LocalServer.want_standby()
	if args.has("deploy-test"):
		add_child(GameScripts.load_script("res://scripts/test/deploy_test.gd").new())
	var err := LocalServer.launch(options, int(args.get("team", -1)))
	if err != OK:
		push_error("Local server launch failed: %d" % err)
		get_tree().quit(1)


## --host: a battle hosted on this machine, listed or not.
func _host_from_args(port: int) -> void:
	if args.has("list") or args.has("relay"):
		# (--relay: the battle's simulation in a process of its own, as
		# the menu hosts it)
		await Online.host(port, int(args.get("team", 0)), false, Callable(), args.has("relay"))
	else:
		Net.host_game(port, int(args.get("team", 0)))
	var cfg := {"ai_allies": args.has("ai-allies"), "verbose": args.has("verbose"), "debug_trucks": args.has("debug-trucks"),
		"drop_in": not args.has("no-drop-in"), "bot_sides": bot_sides(args)}
	if args.has("mission"):
		cfg["mission"] = String(args.mission)
		cfg["mission_autoplay"] = args.has("autoplay")
	if args.has("battle-name"):
		cfg["name"] = String(args["battle-name"])
	if args.has("coop"):
		cfg["mode"] = "coop"
		cfg["coop_side"] = maxi(0, int(args.get("team", 0)))
	if args.has("max-players"):
		cfg["max_players"] = int(args["max-players"])
	if args.has("password"):
		Net.set_password(String(args.password))
		cfg["locked"] = true
	cfg["map_size"] = int(args.get("map-size", 1024))
	cfg["biome"] = String(args.get("biome", "valley"))
	Net.configure(cfg)
	if args.has("list"):
		Online.list_game()
	if not args.has("players"):
		Net.start_game()
	else:
		menu._show_lobby()
		Net.lobby_updated.connect(_maybe_autostart)


## Scenarios that show something only one time of day shows (unless --mood says otherwise).
## The fire scenario shows how fire spreads, not how men fight in the dark: at
## night (its seed's own draw) the fight, and with it the spread, goes otherwise.
const SCENARIO_MOODS := {"flares": "night", "fire": "dusk", "burn": "dusk"}


## A game on this machine alone, as tests run one: a --scenario, an AI-vs-AI
## battle (--aivai) or a mission (--mission; on its own it plays itself, --play
## to command it). `a` holds the switches without their dashes; the test port
## passes its own. No network: it hosts offline, so it takes no port (--listen
## opens --port as before, for a client to join). --seed fixes the map and the
## fight, for a scenario as for the rest.
func start_local(a: Dictionary) -> void:
	var naval := String(a.get("scenario", "")) == "sea"
	if (naval and world) or (not naval and sea):
		return_to_menu("")
	if naval:
		var status: int = _sea_mode().start_local(a)
		if status != OK:
			push_error("Unable to start Sea Battles. " + error_string(status))
			TestRun.quit(get_tree())
		return
	var team := -1
	if a.has("play"):
		# (--team=1: the other side's, to see a battle as the rebels do)
		team = int(MissionList.find(String(a.mission)).get("side", 0)) if a.has("mission") else int(a.get("team", 0))
	if a.has("listen"):
		Net.host_game(int(a.get("port", Net.DEFAULT_PORT)), team)
	else:
		Net.host_offline(team)
	if a.has("seed"):
		Net.set_setting("fixed_seed", int(a.seed))
	Net.configure({"map_size": int(a.get("map-size", 1024)), "stress_units": int(a.get("units", 500)),
		"stress_vehicles": int(a.get("vehicles", 0)), "stress_generated": a.has("stress-generated"),
		"stress_mode": String(a.get("stress-mode", "combat")), "stress_scenery": int(a.get("scenery", 200)),
		"gdscript_perception": a.has("gdscript-perception")})
	Net.set_setting("verbose", a.has("verbose"))
	Net.set_setting("debug_trucks", a.has("debug-trucks"))
	# --ai-allies: with --play, an AI commander fights beside you on your side
	Net.set_setting("ai_allies", a.has("ai-allies"))
	# --ai-difficulty=veteran (every AI commander), or per side: 0:recruit,1:regular
	# (set every time: a test port loads one game after another in one process)
	var per := ["", ""]
	Net.set_setting("ai_difficulty", "regular")
	if a.has("ai-difficulty"):
		for part in String(a["ai-difficulty"]).split(","):
			var kv := part.split(":")
			if kv.size() == 2 and kv[0].is_valid_int() and int(kv[0]) in [0, 1]:
				per[int(kv[0])] = kv[1].strip_edges()
			else:
				Net.set_setting("ai_difficulty", part.strip_edges())
	Net.set_setting("ai_difficulty_teams", per)
	Net.set_setting("bot_sides", bot_sides(a))
	# --mood=night (a test port's load takes it too): the battle's time of day,
	# else a scenario's own (one shown best in it), else the player's setting
	# (set every time, as the rest: one load after another in one process)
	Net.set_setting("mood", String(a.get("mood", SCENARIO_MOODS.get(String(a.get("scenario", "")), Settings.get_v("mood")))))
	# --biome=marsh: the country the battle's fought over (valley, marsh,
	# steppe, forest or random; missions and scenarios keep their own)
	Net.set_setting("biome", String(a.get("biome", "valley")))
	if a.has("scenario"):
		# --play: command the Coalition side yourself instead of watching
		Net.set_setting("scenario", String(a.scenario))
		Net.set_setting("scenario_player", a.has("play"))
		Net.set_setting("ai_fill", a.has("stress-commanders"))
		Net.set_setting("debug", true)
		Net.set_setting("debug_cover", a.has("debug-cover"))
		Net.set_setting("static", a.has("static"))
		Net.set_setting("scenario_barracks", a.has("scenario-barracks"))
	elif a.has("mission"):
		# --play: command the force yourself (--autoplay: the autopilot still gives orders)
		Net.set_setting("mission", String(a.mission))
		Net.set_setting("mission_autoplay", a.has("autoplay") or not a.has("play"))
		var hold := _holdout_args(a)
		for k: String in hold:
			Net.set_setting(k, hold[k])
	Net.start_game()


## --bot-sides=0,1: the sides programs command through the bot API (BotApi),
## which then have no AI commander.
static func bot_sides(a: Dictionary) -> Array:
	var out := []
	for part in String(a.get("bot-sides", "")).split(",", false):
		if part.strip_edges() in ["0", "1"]:
			out.append(int(part))
	return out


## --holdout-level=N (0 Recruit .. 4 Nightmare) and --holdout-perks=a,b: a
## Holdout run's level and perks (HoldoutPerks), as the menu would start it
## with them (set every time, as the rest: one load after another in one process).
func _holdout_args(a: Dictionary) -> Dictionary:
	var perks: Array = []
	for p: String in String(a.get("holdout-perks", "")).split(",", false):
		perks.append(p.strip_edges())
	return {"holdout_level": int(a.get("holdout-level", 1)), "holdout_perks": perks}


## --login=EMAIL:PASSWORD (with --signup=CALLSIGN to create the account first).
func _test_login() -> void:
	var cred := String(args.login).split(":", true, 1)
	var r: Dictionary
	# the first frames can hold the main thread for seconds (the menu's backdrop
	# building) and a request times out under them: try again a moment later
	for attempt in 3:
		if args.has("signup"):
			r = await Online.sign_up(cred[0], cred[1] if cred.size() > 1 else "", String(args.signup))
			if not r.ok and int(r.code) != 0:
				# the account is there already (a second run): sign in to it
				r = await Online.sign_in(cred[0], cred[1] if cred.size() > 1 else "")
		else:
			r = await Online.sign_in(cred[0], cred[1] if cred.size() > 1 else "")
		if r.ok or int(r.code) != 0:
			break
		await get_tree().create_timer(2.0).timeout
	print("LOGIN ok=%s callsign=%s %s" % [str(r.ok), Online.callsign, String(r.error)])


## --ready / --say: once we're in the lobby, press Ready and say something.
func _lobby_test_actions() -> void:
	if has_meta("lobby_acted") or Net.in_game or not Net.players.has(multiplayer.get_unique_id()):
		return
	set_meta("lobby_acted", true)
	await get_tree().create_timer(0.6).timeout
	if args.has("say"):
		Net.send_lobby_chat(String(args.say))
	if args.has("ready"):
		Net.press_ready(true)


func _maybe_autostart() -> void:
	if not Net.in_game and Net.players.size() >= int(args.get("players", 2)) and not has_meta("pressed_start"):
		if args.has("press-start"):
			set_meta("pressed_start", true)  # (once: pressed again, Start doesn't wait)
		await get_tree().create_timer(1.0).timeout
		if not Net.in_game:
			# --press-start: as the lobby's Start does (a countdown for anyone not ready)
			if args.has("press-start"):
				Net.request_start()
			else:
				Net.start_game()


func _curtain(mode: String) -> Curtain:
	for c in _curtain_layer.get_children():
		c.queue_free()
	var cur := Curtain.new()
	cur.mode = mode
	_curtain_layer.add_child(cur)
	return cur


## The title carries on from the boot splash (the same picture), wakes the
## map and hands it to the menu, which lies on the same map: only the title
## gives way to the menu.
func _intro() -> void:
	var cur := _curtain("intro")
	# The opaque title already draws the same moving map. Bring the menu's
	# copy back for the fade, or if the title was dismissed another way.
	var backdrop: Control = menu.backdrop if menu else null
	if backdrop:
		backdrop.hide()
	# --intro-at=SECONDS (with --curtain): hold the title at that moment (screenshots;
	# 0 is the boot splash, which is rendered this way)
	if args.has("intro-at"):
		cur.hold_at = float(args["intro-at"])
		TopoBackdrop.hold(cur.hold_at)
	while is_instance_valid(cur) and not cur.title_done():
		await get_tree().process_frame
	if is_instance_valid(backdrop):
		backdrop.show()
	if is_instance_valid(cur):
		if menu:
			menu.arrive()
		cur.finish(1.8)


func _mission_text(s: Dictionary) -> Array:
	var pl: Dictionary = s.get("players", {})
	var me: int = multiplayer.get_unique_id()
	var team := int(pl[me].team) if pl.has(me) else -1
	var what := ""
	var side := ""
	if String(s.get("mission", "")) != "":
		var md := MissionList.find(String(s.mission))
		side = Defs.TEAM_NAMES[int(md.side)]
		return [String(md.title), [["SIDE", side], ["FORCE", String(md.force)], ["AREA", String(md.area)], ["CONDITIONS", "Assessing"]], String(md.op), String(md.brief)]
	if String(s.get("scenario", "")) != "":
		what = "Scenario: %s" % String(s.scenario).capitalize()
	elif team < 0:
		what = "Observe: two AI commanders fight for the town"
	else:
		var humans := 0
		for id: Variant in pl:
			if int(pl[id].team) >= 0:
				humans += 1
		what = ("Command the %s against the AI" % Defs.TEAM_NAMES[team]) if humans <= 1 else ("%d commanders, %s" % [humans, "co-op" if s.get("ai_fill", true) else "head to head"])
	side = Defs.TEAM_NAMES[team] if team >= 0 else "Observer"
	var area := String(Biomes.AREA.get(Biomes.of(s), Biomes.AREA[Biomes.VALLEY]))
	var rows := [["SIDE", side], ["AREA", "%s, %d x %d m" % [area, int(s.get("map_size", 1024)), int(s.get("map_size", 1024))]]]
	if String(s.get("scenario", "")) == "" and not (s.get("ai_teams", []) as Array).is_empty():
		var lv := []
		for t: Variant in s.get("ai_teams", []):
			var n := String(Defs.AI_LEVELS[Defs.ai_level_of(s, int(t))].name)
			if not n in lv:
				lv.append(n)
		rows.append(["AI", " / ".join(lv)])
	rows.append(["CONDITIONS", "Assessing"])
	return [what, rows]


func _sea_mode() -> Node3D:
	if menu:
		menu.visible = false
	if sea == null:
		sea = GameScripts.load_script("res://scripts/game/sea/sea_mode.gd").new()
		sea.name = "Sea"
		add_child(sea)
	return sea


func open_sea_port() -> void:
	if SeaDownload.needed():
		if _sea_download:
			return
		_sea_download = SeaDownload.new()
		add_child(_sea_download)
		var here := await _sea_download.fetch()
		_sea_download.queue_free()
		_sea_download = null
		if not here:
			return
	_sea_mode().open_port(args)


func _cancel_deploy(cur: Curtain) -> void:
	# A partial view owns multiplayer polling and workers reading its map.
	# Let those finish before releasing the child and freeing the world.
	while is_instance_valid(cur) and world and (world.building or
			(world._ground_task >= 0 and not WorkerThreadPool.is_task_completed(world._ground_task))):
		await get_tree().process_frame
	if is_instance_valid(cur) and not cur.is_queued_for_deletion():
		return_to_menu("Deployment cancelled.")


func _on_game_start(s: Dictionary) -> void:
	if String(s.get("scenario", "")) == "sea":
		_sea_mode().start(s, args)
		return
	var cur: Curtain = null
	if _curtains:
		cur = await _loading_curtain(s)
		if cur == null:
			return
	var given := _new_world(s)
	if cur:
		world.build_stage.connect(func(text: String, frac: float) -> void:
			if is_instance_valid(cur):
				cur.set_stage(text, frac))
	if OS.has_feature("web"):
		world.visible = false
	# (with a window, a frame of the loading screen between its stages: World._breathe)
	if given:
		world.give_battle(s)
		if world.building:
			await world.built
	else:
		await world.build()
	if not is_instance_valid(world):
		GameScripts.view_built()
		return
	_view_built_when_loaded(world)
	if OS.has_feature("web"):
		_reveal_next_frame(world)
	world.game_ended.connect(_on_game_ended)
	_print_client_reports()
	# a battle the player fights in (not one they watch, nor a test setup, nor
	# a test run unless it asks with --record-battles, like the service record)
	# counts towards their rank, from when it's under way (_process)
	_battle_pending = world.local_team >= 0 and not s.has("scenario") and Online.record_battles
	if cur and is_instance_valid(cur):
		_warm_up(cur)
	_apply_camera_args()
	# --coop-demo[=N]: N made-up co-commanders on your side, at work beside you;
	# --bot-presence: this (test) client's presence is made up and really sent
	if args.has("coop-demo"):
		world.coop.start_demo(int(args["coop-demo"]))
	if args.has("bot-presence"):
		world.coop.start_bot()
	_add_battle_tests()


## (_on_game_start) The loading screen, its briefing up, once the battle's
## scripts and its terrain's noise are ready; null if it was closed meanwhile.
func _loading_curtain(s: Dictionary) -> Curtain:
	var cur := _curtain("loading")
	if LocalServer.pid > 0:
		cur.allow_cancel(_cancel_deploy.bind(cur))
	cur.picture(MissionArt.path_of(s))
	var mt := _mission_text(s)
	cur.brief(int(s.get("seed", 1)), String(mt[0]), mt[1], String(mt[2]) if mt.size() > 2 else "", String(mt[3]) if mt.size() > 3 else "")
	cur.set_stage("Loading battle scripts", 0.02)
	await get_tree().process_frame
	await get_tree().process_frame
	# Starting immediately after launch must not block the curtain on script compilation.
	while ResourceLoader.load_threaded_get_status(GameScripts.WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not is_instance_valid(cur):
			return null
		await get_tree().process_frame
	if not is_instance_valid(cur) or cur.is_queued_for_deletion():
		return null
	# (without them there's no battle to wait for: said, not waited on for ever)
	if not GameScripts.battle_compiles():
		push_error("The battle's scripts didn't compile. Running from source? Build the native extension (python tools/build_native.py), then import the project again.")
		return_to_menu("The battle couldn't be loaded: some of the game's files are missing or out of date.")
		return null
	# The battle's biome noise, on a worker while the loading screen draws
	# (most of a second of the frame that sets the world up otherwise)
	cur.set_stage("Sampling the terrain", 0.08)
	var terrain_script := GameScripts.load_script(GameScripts.TERRAIN)
	while terrain_script.call("biome_later", s):
		await get_tree().process_frame
		if not is_instance_valid(cur):
			while terrain_script.call("biome_later", s):
				OS.delay_msec(5)  # (nothing left running on a worker)
			return null
	if cur.is_queued_for_deletion():
		return null
	cur.set_stage("Preparing the view", 0.09)
	return cur


## (_on_game_start) The battle's world: the one a standby simulation laid
## out ahead for this battle (true), or a new one; the menu and any last
## battle put away.
func _new_world(s: Dictionary) -> bool:
	if menu:
		menu.visible = false
	Settings.set_ui_menu(false)
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
	# (a standby simulation) the battlefield it laid out ahead, if this is the
	# battle it was laid out for
	var given := false
	if is_instance_valid(_ahead):
		if bool(_ahead.get("waiting")) and LocalServer.fits(_ahead.get("settings"), s):
			world = _ahead
			given = true
		else:
			_ahead.name = "OldWorld"
			_ahead.queue_free()
		_ahead = null
	if not given:
		world = GameScripts.load_script(GameScripts.WORLD).new()
		world.name = "World"
		world.settings = s
		add_child(world)
	return given


## A headless client says which after-action report it was sent (multiplayer tests).
func _print_client_reports() -> void:
	if not world.srv and DisplayServer.get_name() == "headless":
		world.report_updated.connect(func() -> void:
			var r: Dictionary = world.report
			var sd: Array = r.get("sides", [{}, {}])
			print("CLIENT report t=%.0f full=%s commanders=%d units=%d samples=%d enemy_known=%s" % [float(r.get("t", 0.0)), str(r.get("full", false)),
				(r.get("players", []) as Array).size(), (r.get("units", []) as Array).size(), (r.get("tl", []) as Array).size(),
				str(not (sd[1 - maxi(0, world.local_team)] as Dictionary).is_empty())]))


## --focus, --pitch, --cam-yaw, --zoom: where the battle's camera starts (screenshots).
func _apply_camera_args() -> void:
	if args.has("focus") and world.cam:
		var f := String(args.focus).split(",")
		world.cam.focus(Vector3(float(f[0]), 0, float(f[1])))
		world.focused = true
		if world.director:
			world.director.active = false
	if args.has("pitch") and world.cam:
		world.cam.pitch_deg = float(args["pitch"])
	if args.has("cam-yaw") and world.cam:
		world.cam.yaw = float(args["cam-yaw"])
	if args.has("zoom") and world.cam:
		world.cam.target_dist = float(args.zoom)
		world.cam.dist = float(args.zoom)
	# --cam-path=t,x,z,zoom,pitch,yaw;...: a camera move for footage (CameraPath)
	if args.has("cam-path") and world.cam:
		world.cam.set("path", load("res://scripts/game/player/camera_path.gd").call("parse", String(args["cam-path"])))
		world.focused = true
		if world.director:
			world.director.active = false


## --keys-test and --cam-test: the controls' own tests, run in the battle.
func _add_battle_tests() -> void:
	# --keys-test: the key bindings end to end (matching, rebinding, the Controls page)
	if args.has("keys-test") and world.cam:
		var kts := _test_script("res://scripts/test/keys_test.gd")
		if kts:
			var kt: Node = kts.new()
			kt.set("world", world)
			world.add_child(kt)
	# --cam-test: drive the camera through its controls and check each one
	if args.has("cam-test") and world.cam:
		var cts := _test_script("res://scripts/test/cam_test.gd")
		if cts:
			var ct: Node = cts.new()
			ct.set("world", world)
			world.add_child(ct)


## A script only tests use, loaded when its switch is given (not preloaded, so
## it doesn't compile at every launch). Exported builds leave them out
## (export_presets.cfg): there it says so and fails the run.
func _test_script(path: String) -> Script:
	if ResourceLoader.exists(path):
		return load(path)
	print("%s isn't in this build: run the game from source" % path.get_file())
	TestRun.fail()
	return null


## (tests) How many men and vehicles we command.
func _mine() -> int:
	var n := 0
	for s: Variant in world.soldiers:
		if s.owner_peer == world.local_peer and s.life != s.Life.DEAD:
			n += 1
	for v: Variant in world.vehicles:
		if v.owner_peer == world.local_peer and not v.gone:
			n += 1
	return n


func _on_game_ended(w: int) -> void:
	if world == null:
		return
	if not world.srv:
		Net.forget_rejoin()  # nothing to go back to
	var reporting: bool = world.local_team >= 0 and Online.battle_open()
	if world.local_team >= 0:
		Online.battle_end("win" if w == world.local_team else "loss", world.time)
	if world.srv and (args.has("stats") or args.has("quit-on-win")):
		print("WINNER %s at t=%.0f" % [Defs.TEAM_NAMES[w], world.time])
		print("FINAL ", world.debug_stats())
		print("REPORT ", world.battle.summary())
	if args.has("quit-on-win"):
		if reporting:
			# what the battle was worth to the account (tests of the rank)
			var rep: Dictionary = await Online.battle_reported
			print("BATTLE %s rank=%d xp=%d icon=%s" % [JSON.stringify(rep), Online.rank, Online.xp, Online.icon])
		TestRun.quit(get_tree())


## A browser compiles each shader the first time it's drawn, all within that
## frame: the battlefield stays out of sight until the frame after it's built,
## so building it and compiling for it come as separate waits, neither long
## enough for the browser to call the page unresponsive.
func _reveal_next_frame(w: Node3D) -> void:
	w.visible = false
	await get_tree().process_frame
	if is_instance_valid(w):
		w.visible = true


const WARM_UP_FRAMES := 24
## (the frames are what compile the shaders; the time is for a computer that
## draws them faster than the pipelines made in the background are ready)
const WARM_UP_MS := 600
const MINIMAP_WAIT_MS := 5000  # the longest the loading screen waits for the minimap's first bake


## What the menu read ahead for the battle's view is let go once the view
## has loaded, not as soon as build() returns: a client builds most of its
## view after that (ClientLoad.tick), the first soldier drawn in full
## included (World._view_warm_up), and let go of so soon his character, rifle
## and clips were read from disk again, most of a second of one frame of the
## loading screen.
func _view_built_when_loaded(w: Node) -> void:
	while is_instance_valid(w) and not bool(w.get("loaded")):
		await get_tree().process_frame
	GameScripts.view_built()


## After the build: hold the loading screen while the first frames render
## (and compile their shaders) behind it, then fade into the battlefield. A
## client's battle is still on its way from the host then: the screen stays up
## until all of it is here and built (World.loaded), saying how far it has got.
func _warm_up(cur: Curtain) -> void:
	var w := world
	while is_instance_valid(w) and not w.loaded:
		if not is_instance_valid(cur):
			return
		await get_tree().process_frame
	if not is_instance_valid(w) or w != world or not is_instance_valid(cur):
		return
	if world.atmo:
		cur.add_line("CONDITIONS", String(Curtain.MOOD_TEXT.get(world.atmo.mood, world.atmo.mood.capitalize())))
	cur.set_stage("Deploying forces", 0.72)
	var f0 := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_msec()
	# (the minimap asked first, so its bake starts with the warm-up's first frame)
	while world:
		var map_ready := _minimap_warm(world)
		var elapsed := Time.get_ticks_msec() - t0
		# A covered Mac window can process events but draw no frames.
		var drawn := Engine.get_frames_drawn() - f0
		if not world.client_loading() and not world.view_warming and elapsed >= WARM_UP_MS:
			if (map_ready and drawn >= WARM_UP_FRAMES) or elapsed >= MINIMAP_WAIT_MS:
				break
		if not is_instance_valid(cur):
			return
		var k := clampf(float(drawn) / WARM_UP_FRAMES, 0.0, 1.0)
		cur.set_stage("Preparing minimap" if not map_ready else "Rendering first frames", 0.72 + 0.26 * k)
		await get_tree().process_frame
	if is_instance_valid(cur):
		cur.set_stage("Ready", 1.0)
		cur.finish(2.2)


## The minimap's first bake, behind the loading screen (HudMinimap.warm), not
## over the battle's first frames. (Named loosely: the menu's scripts mustn't
## name the game's classes.)
func _minimap_warm(w: Node) -> bool:
	var hud: Object = w.get("hud")
	var map: Object = hud.get("minimap") if hud != null else null
	return map == null or bool(map.call("warm"))


## (a battle's simulation, kept for the next battle: LocalServer.release) The
## battle it fought goes, and its lobby with it, as when a host leaves one.
func _stand_by_again() -> void:
	if is_instance_valid(_ahead):
		_ahead.name = "OldWorld"
		_ahead.queue_free()
	_ahead = null
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
		world = null
	Net.leave()


var _ahead: Node = null  # (a standby simulation) the world laid out ahead of its battle


## (a standby simulation) Lays a battlefield out before its battle is
## started: the world waits, built but for its forces (World.ahead), for
## _on_game_start to give it the battle. One laid out for other settings goes
## (and with no settings, none is laid out in its place).
func _lay_out_ahead(s: Dictionary) -> void:
	if is_instance_valid(_ahead):
		_ahead.name = "OldWorld"
		_ahead.queue_free()
	_ahead = null
	if s.is_empty():
		return
	_ahead = GameScripts.load_script(GameScripts.WORLD).new()
	_ahead.name = "World"
	_ahead.set("settings", s)
	_ahead.set("ahead", true)
	add_child(_ahead)
	_ahead.call("build")


func _on_net_error(msg: String) -> void:
	# a test client whose host ends the battle first (its own --quit-after,
	# counted from the start, runs out before the client's, counted from when
	# the world reached it) reports what it had and quits, rather than waiting
	# at the menu for a world that won't come back
	if _quit_at > 0.0 and world and not world.srv and world.has_meta("world_at"):
		_quit_at = -1.0
		_client_summary(" host_left=1")
		TestRun.quit(get_tree())
		return
	return_to_menu(msg)


## The CLIENT line a test client prints when it quits (docs/DEVELOPMENT.md, "Host / client").
func _client_summary(extra: String) -> void:
	var counts := {}
	var enemy := 0
	for e: Variant in world.entities.values():
		counts[e.ekind()] = int(counts.get(e.ekind(), 0)) + 1
		if e.team >= 0 and e.team != world.local_team:
			enemy += 1
	counts["ENEMY_KNOWN"] = enemy
	print("CLIENT entities=%d %s time=%.1f team_info=%s waited=%.1f team=%d mine=%d%s" % [world.entities.size(), str(counts), world.time, str(world.team_info[0].get("supply", -1)), float(world.get_meta("world_at", -1.0)), world.local_team, _mine(), extra])


func return_to_menu(msg: String) -> void:
	if sea:
		sea.name = "OldSea"
		sea.queue_free()
		sea = null
	if is_instance_valid(replay_viewer):
		replay_viewer.queue_free()
		replay_viewer = null
	stop_replay_sim()

	if args.has("perf-json"):
		push_error("Benchmark interrupted: " + msg)
		get_tree().quit(1)
	# (its simulation, loaded and running, is kept for the next battle)
	LocalServer.release(world != null and bool(world.get("loaded")))
	if args.is_empty() or args.has("prewarm"):
		LocalServer.want_standby()  # (the next battle's)
	if _curtains:
		_intro()
	if not args.has("timescale"):
		Engine.time_scale = 1.0
	if world and Online.battle_open():
		Online.battle_end("left", world.time)
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
		world = null
	Net.leave()
	Settings.set_ui_menu(true)
	if menu:
		menu.show_menu(msg)


func _exit_tree() -> void:
	stop_replay_sim()
	# quitting while the game's classes still compile behind the title (the
	# Quit button, a closed window, a menu screenshot): wait for them, rather
	# than leave the compile cut off half-way through
	GameScripts.finish_compile()
	# (the finished builds' threads: SlicedBuild.reap)
	load("res://scripts/game/rendering/sliced_build.gd").call("reap", true)


func _process(_dt: float) -> void:
	if sea:
		return
	if args.has("startup-trace") and Time.get_ticks_msec() < 9000:
		print("FRAME t=%d ms frames=%d dt=%.0f ms" % [Time.get_ticks_msec(), Engine.get_frames_drawn(), _dt * 1000.0])
	if world == null:
		if _warm_view:
			GameScripts.warm_view(WARM_VIEW_US)
		hooks.menu_frame()
		return
	if world.building:
		return  # (a browser draws the loading screen between its stages: World.build)
	# the map is built and the battle under way: start the clock on it (not
	# before: building the map holds up everything, a request included)
	if _battle_pending and world.time > 1.0 and world.loaded:
		_battle_pending = false
		Online.battle_begin()
	if not world.srv and not world.has_meta("world_at") and not world.client_loading() and not world.entities.is_empty():
		world.set_meta("world_at", world.time)
	var view_time: float = world.time if world.srv else world.time - float(world.get_meta("world_at", CLIENT_WAIT))
	hooks.capture(view_time)
	perf.tick()
	hooks.battle_frame(view_time)
	# a client's --quit-after counts from when the host's world reached it and
	# was built: the host only answers once it has laid out the map (and, with a
	# window, drawn its first frame - a minute or more off-screen), and a client
	# counting from its own empty world can give up before it has been sent anything
	if not world.srv and not world.has_meta("world_at") and world.loaded:
		world.set_meta("world_at", world.time)
	var run_t: float = world.time
	if not world.srv:
		run_t = world.time - float(world.get_meta("world_at", CLIENT_WAIT))
	if not _rematch.is_empty() and not world.srv and world.has_meta("world_at") and run_t >= float(args["rematch"]):
		var options := _rematch
		_rematch = {}
		print("REMATCH at t=%.1f" % world.time)
		return_to_menu("")
		var err := LocalServer.launch(options, int(args.get("team", -1)))
		if err != OK:
			push_error("Local server launch failed: %d" % err)
			get_tree().quit(1)
		return
	if args.has("drop-at") and not world.srv and world.has_meta("world_at") and not has_meta("dropped") and run_t >= float(args["drop-at"]):
		set_meta("dropped", true)
		print("DROP at t=%.1f mine=%d" % [world.time, _mine()])
		return_to_menu("")
		get_tree().create_timer(float(args.get("rejoin-after", 5.0)), true, false, true).timeout.connect(menu._rejoin)
		return
	if _quit_at > 0.0 and run_t >= _quit_at and (world.srv or world.has_meta("world_at") or not LocalServer.connected):
		_quit_at = -1.0
		if args.has("dump-structs"):
			hooks.dump_structs()
		if world.srv:
			print("FINAL ", world.debug_stats())
			print("REPORT ", world.battle.summary())
		else:
			_client_summary("")
		if not world.coop.peers.is_empty() or int(world.coop.stats.get("sent", 0)) > 0:
			print("COOP ", world.coop.summary())
		TestRun.quit(get_tree())


var replay_viewer: Node


func _add_order_feed() -> void:
	var feed: Node = GameScripts.load_script("res://scripts/game/core/order_feed.gd").new()
	feed.set("main", self)
	add_child(feed)


## A battle's orders file's first line (--play-orders), when it holds the
## battle's start settings: the battle is started from those (_start_replayed).
var _replay_head := {}
## The process re-simulating the battle being watched (watch_orders).
var replay_sim_pid := -1
const RELEASES_URL := "https://github.com/Dynasty9/Frontline/releases/tag/v"
const WATCHED_DIR := "user://replays/watched"
## Re-simulated battles kept, so watching one again starts at once.
const WATCHED_KEPT := 6


## The battle a .flr file was played with, started here as its host started it:
## the same settings (seed, map, sides, who played), offline. OrderFeed then
## gives every input as it came.
func _start_replayed(head: Dictionary) -> void:
	var s: Variant = bytes_to_var(Marshalls.base64_to_raw(String(head.settings)))
	if not s is Dictionary:
		push_error("not a battle's orders: " + String(args["play-orders"]))
		return
	Net.host_offline(-1)
	Net._start(s)


## Watches a battle again from its orders (the menu's Replays, given a .flr
## file, or a benchmark battle's orders.jsonl), StarCraft's way: a headless copy
## of the game plays the battle again from them as fast as the computer goes,
## recording it as it goes, and the replay viewer watches that recording while
## it's being made. What's been played can be seeked at once (the recording's
## checkpoints are its keyframes); the recording is kept, so a battle watched
## again opens at once. Returns "" or why it can't be watched here.
func watch_orders(file: String) -> String:
	var f := FileAccess.open(file, FileAccess.READ)
	var head: Variant = JSON.parse_string(f.get_line()) if f else null
	if not head is Dictionary or not ((head as Dictionary).get("args") is Dictionary or (head as Dictionary).get("settings") is String):
		return "That file isn't a Frontline replay."
	var why := replay_mismatch(head)
	if not why.is_empty():
		return why
	f.close()
	var folder := WATCHED_DIR.path_join(FileAccess.get_md5(file))
	DirAccess.make_dir_recursive_absolute(WATCHED_DIR)
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("index.json"))) if FileAccess.file_exists(folder.path_join("index.json")) else null
	if index is Dictionary and String((index as Dictionary).get("status", "")) == "complete":
		open_replay(folder)
		return ""
	_forget_watched(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var argv := PackedStringArray(["--headless", "--fixed-fps", "30", "--log-file", ProjectSettings.globalize_path(folder.path_join("sim.log"))])
	if not OS.has_feature("template"):
		argv.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argv.append_array(["--", "--play-orders=" + ProjectSettings.globalize_path(file), "--record-replay=" + ProjectSettings.globalize_path(folder)])
	replay_sim_pid = LocalServer.launch_sim(argv)
	if replay_sim_pid <= 0:
		return "Couldn't start the replay's simulation."
	open_replay(ProjectSettings.globalize_path(folder), _battle_length(file))
	return ""


## Why a replay can't be played exactly by this copy of the game ("" when it can):
## a battle is replayed by simulating it again, so it takes the version it was
## played with (with the native extension, as it was or wasn't present).
func replay_mismatch(head: Dictionary) -> String:
	var theirs := String(head.get("version", ""))
	if theirs != Updater.version:
		return "This replay was recorded with Frontline %s, and this is %s. A replay plays back only in the version it was recorded with: get %s from %s%s" % [theirs, Updater.version, theirs, RELEASES_URL, theirs]
	var commit := String(ProjectSettings.get_setting("application/config/commit", ""))
	if not String(head.get("commit", "")).is_empty() and not commit.is_empty() and String(head.commit) != commit:
		return "This replay was recorded with a different build of Frontline %s." % theirs
	if head.has("native") and bool(head.native) != ClassDB.class_exists("PerceptionSearch"):
		return "This replay was recorded on a computer whose Frontline had its native simulation library, and this one %s. It can't be played back exactly here." % ("doesn't" if bool(head.native) else "does")
	return ""


## How long the battle in an orders file went on (its last line says, when it ended).
static func _battle_length(file: String) -> float:
	var lines := FileAccess.get_file_as_string(file).strip_edges().split("\n")
	var last: Variant = JSON.parse_string(lines[-1]) if lines.size() > 1 else null
	if last is Array and (last as Array).size() == 4 and last[3] is Dictionary and String(last[2]) == "@end":
		return float(last[3].get("time", 0.0))
	return 0.0


func stop_replay_sim() -> void:
	if replay_sim_pid > 0 and OS.is_process_running(replay_sim_pid):
		OS.kill(replay_sim_pid)
	replay_sim_pid = -1


## Keeps the last few re-simulated battles; a half-made one (`folder`, about to
## be made again) goes too.
func _forget_watched(folder: String) -> void:
	var kept: Array = []
	for dir: String in DirAccess.get_directories_at(WATCHED_DIR):
		var path := WATCHED_DIR.path_join(dir)
		if path == folder:
			_remove_folder(path)
		else:
			kept.append([FileAccess.get_modified_time(path.path_join("index.json")), path])
	kept.sort()
	while kept.size() >= WATCHED_KEPT:
		_remove_folder(String(kept.pop_front()[1]))


static func _remove_folder(path: String) -> void:
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## `total` >= 0: a battle being simulated from its orders as it's watched
## (watch_orders), that went on `total` seconds.
func open_replay(source: String, total := -1.0) -> Node:
	LocalServer.stop()
	if is_instance_valid(replay_viewer):
		replay_viewer.queue_free()
	Net.leave()
	_curtains = false
	for curtain in _curtain_layer.get_children():
		curtain.queue_free()
	if menu:
		menu.visible = false
	var player: Node = GameScripts.load_script("res://scripts/game/core/replay_player.gd").new()
	replay_viewer = player
	player.main = self
	player.source = source
	if total >= 0.0:
		player.set("resim", true)
		player.set("total", total)
	if OS.has_feature("web"):
		Settings.apply_preset("low", false)
	add_child(player)
	return player
