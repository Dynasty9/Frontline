extends Node
## Owns the private simulation process. The child binds only to loopback and
## accepts the launcher token; it never advertises a battle to the matchmaker.

var pid := -1
var session := ""
var token := ""
var starting := false
var connected := false
var build_progress := {}
var child := false
var parent_pid := -1
var _started_ms := 0
var _next_poll := 0
var _team := 0
var _config := {}
var _heartbeat_ms := 0
var _port := 0
var _retry_ms := 0
var _retries := 0
var disconnected_peer := 0
var _lease_value := ""
var _lease_seen_ms := 0
# A battle's simulation is a fresh process, and before it can lay out a map it
# compiles every one of the game's scripts: seconds of waiting after the
# player has pressed Start. So while the menu is up one is started ahead of
# need, in standby: it compiles and waits for its battle (see want_standby).
var _standby_wanted := false
var _standby_pid := -1
var _standby_session := ""
var _standby_token := ""
var _standby_failures := 0
var _standby_beat_ms := 0
var _waiting := false  # (the child) started in standby, its battle not yet chosen
# A battle's simulation has compiled the game already. When its battle is
# over it isn't stopped: it lets its world go and stands by for the next one
# (release), which then waits for no compile at all. Not for ever: a process
# that has fought several battles is replaced by a fresh one.
const RECYCLE_MOST := 6
## With this many processors the standby is started with the title, beside
## the menu's own compile, and is ready that many seconds sooner.
const STANDBY_AT_ONCE := 8
var _recycles := 0  # (the launcher) how many battles this standby's process has fought
var _standby_recycled := false  # (the launcher) the standby is a battle's simulation, kept
var _perf := false  # (the launcher) the battle is a benchmark's, with a process of its own switches
## (the child) Its battle is over and it stands by for the next: its world goes.
signal recycled
# A standby that has compiled goes on to lay out a battlefield, for the
# battle the menu shows the player is about to start (hint): the seconds of
# laying out a map, spent before Start is pressed. A battle started as hinted
# takes it over, forces mustered and all; any other is laid out as before.
var _hint := {}  # (the launcher) the options the menu would start a battle with
var _hint_sent: Variant = null  # (the launcher) what the standby was last told (null: nothing yet)
var _hint_seen := ""  # (the child) the hint it last acted on, as written
var _ahead := {}  # (the child) the settings of the battlefield it has laid out ahead
var _took_ahead := false  # (the child) its battle is fought on that battlefield
## (the child) A battlefield to lay out ahead of its battle, with these settings.
signal ahead_wanted(settings: Dictionary)
# A hosted battle (Host Multiplayer, Find Match hosting) has its simulation in
# a process of its own too, as a single-player battle has: the host's game
# would otherwise run the battle and draw it on one core, a few frames a
# second in a big one. The host's game keeps the public port (RelayDoor) and
# passes every player's traffic through to the simulation (RelayPeer), which
# is the lobby's and the battle's server; the host's game joins it like any
# player, with the host's rights (Net.is_host).
## (the child) This process is a hosted battle's simulation.
var relay := false
## (the launcher) Our hosted battle runs in its own process, behind `door`.
var relaying := false
var door: RelayDoor = null
## (the launcher) Lobby choices made before the host's game had joined its
## simulation: sent once it has (Net._check_rights).
var relay_pending := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Net.game_start.connect(func(_s: Variant) -> void:
		if pid > 0 and not relaying:
			starting = false
			connected = true
			_retries = 0
			_retry_ms = 0)
	Net.net_error.connect(func(message: Variant) -> void: _debug("network error: " + message))
	# (a hosted battle's simulation: someone joining finds it at its own pace,
	# whatever the host had it at alone)
	Net.player_joined.connect(func(_id: int, _side: int, _name: String) -> void:
		if relay:
			Engine.time_scale = 1.0)


func launch(options: Dictionary, team: int) -> int:
	if OS.has_feature("web"):
		return ERR_UNAVAILABLE
	stop()
	Net.leave()
	_team = team
	var cfg := options.duplicate(true)
	# (a benchmark's switches go on the command line: it starts its own)
	_perf = options.has("perf_at")
	if _standby_pid > 0 and OS.is_process_running(_standby_pid) and not _perf:
		pid = _standby_pid
		session = _standby_session
		token = _standby_token
		if not _standby_recycled:
			_recycles = 0
		_standby_recycled = false
		_standby_pid = -1
		_standby_session = ""
		_standby_token = ""
		cfg["parent_pid"] = OS.get_process_id()
		cfg["token"] = token
		cfg["version"] = Net.NET_VERSION
		cfg["team"] = team
		cfg["name"] = Net.my_name
		cfg["child_pid"] = pid
		_write(".json", cfg)  # (whole, under its final name at once: the child is polling for it)
		_debug("battle handed to the standby pid=%d" % pid)
		starting = true
		connected = false
		_started_ms = Time.get_ticks_msec()
		return OK
	_stop_standby()
	_recycles = 0
	token = Crypto.new().generate_random_bytes(24).hex_encode()
	session = _new_session(token)
	cfg["parent_pid"] = OS.get_process_id()
	cfg["token"] = token
	cfg["version"] = Net.NET_VERSION
	cfg["team"] = team
	cfg["name"] = Net.my_name
	var file := FileAccess.open(session + ".json", FileAccess.WRITE)
	if file == null:
		return ERR_CANT_CREATE
	file.store_string(JSON.stringify(cfg))
	file.close()
	_write(".heartbeat", {"sequence": Time.get_ticks_msec()})
	var argv := PackedStringArray(["--headless", "--log-file", session + ".log"])
	if not OS.has_feature("template"):
		argv.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argv.append_array(["--", "--managed-server=" + session])
	if options.has("perf_at"):
		argv.append("--perf-at=" + str(options.perf_at))
		if options.get("perf_details", false):
			argv.append("--perf-details")
		argv.append("--perf-duration=" + str(options.get("perf_duration", 10)))
		argv.append("--perf-json=" + session + ".perf.json")
	pid = launch_sim(argv)
	_debug("launched pid=%d executable=%s" % [pid, OS.get_executable_path()])
	if pid <= 0:
		stop()
		return ERR_CANT_FORK
	cfg["child_pid"] = pid
	_write(".json", cfg)
	starting = true
	connected = false
	_started_ms = Time.get_ticks_msec()
	return OK


## (the launcher) Hosts on `port` with the battle's simulation in a process
## of its own (see `relay`); the host's game joins it on `team` once it's up.
func host_relayed(port: int, team: int) -> int:
	var options := {"relay": true}
	var main := get_tree().root.get_node_or_null("Main")
	if main != null and (main.get("args") as Dictionary).has("record-replay"):
		options["record_replay"] = ProjectSettings.globalize_path(String(main.get("args")["record-replay"]))
	if main != null and (main.get("args") as Dictionary).has("perf-at"):
		# (a measured hosted battle: the simulation times its ticks too, into
		# the session's .perf.json, over the same window as the host's game)
		var a: Dictionary = main.get("args")
		options["perf_at"] = float(a["perf-at"])
		options["perf_details"] = a.has("perf-details")
		options["perf_duration"] = float(a.get("perf-duration", 10))
	var err := launch(options, team)
	if err != OK:
		return err
	door = RelayDoor.new()
	err = door.bind(port, Net.MAX_PLAYERS)
	if err != OK:
		door = null
		stop()
		return err
	relaying = true
	relay_pending = {}
	return OK


## Whether hosting puts the battle's simulation in a process of its own: on a
## desktop, unless FL_RELAY_HOST=0 (the battle then runs in the game, as before).
func relay_wanted() -> bool:
	return not OS.has_feature("web") and OS.get_environment("FL_RELAY_HOST") != "0"


func _new_session(key: String) -> String:
	var folder := "user://local_servers"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	return ProjectSettings.globalize_path(folder.path_join(key))


## (the menu) Keep a simulation started ahead of the next battle, from once
## the menu's own compile is done (two compiles at once would slow the title
## on a small machine; one with processors to spare starts it at once:
## STANDBY_AT_ONCE) until a battle takes it.
func want_standby() -> void:
	if OS.has_feature("web") or child:
		return
	_standby_wanted = true


## (the menu) The options it would start a battle with as it stands now (as
## launch takes them): the standby lays that battle's map out ahead. An empty
## one for none.
func hint(options: Dictionary) -> void:
	_hint = options.duplicate(true)


## (the launcher, each poll) The standby told what to lay out, when that has
## changed: the menu's battle, or nothing while a battle that isn't its own
## is on (one hosted here or joined: a battlefield held ready is a gigabyte
## and more of memory, which that battle may want).
func _tend_hint() -> void:
	var want := {} if Net.in_game else _hint
	if _hint_sent is Dictionary and want == _hint_sent:
		return
	_hint_sent = want.duplicate(true)
	_write_to(_standby_session, ".hint", want)


## What a battle's simulation takes from the options it's started with (the
## rest is the launcher's own), as its lobby's settings.
func _battle_settings(cfg: Dictionary) -> Dictionary:
	var out := cfg.duplicate(true)
	for key: String in ["parent_pid", "child_pid", "token", "version", "team", "name", "benchmark_output", "record_replay"]:
		out.erase(key)
	if bool(cfg.get("relay", false)):
		# (a hosted battle measured: its players' games stream their scenery
		# in as players' do, not all at once as a solo benchmark's, World.set_decor)
		for key: String in ["perf_at", "perf_details", "perf_duration"]:
			out.erase(key)
	out["local_server"] = true
	out["drop_in"] = false
	out["ai_fill"] = bool(cfg.get("ai_fill", true))
	return out


## What a battle may differ in from the battlefield laid out ahead of it:
## who plays and who commands the rest. Nothing of the ground hangs on these.
const AHEAD_FREE := ["players", "ai_teams", "ai_fill", "ai_allies", "ai_difficulty", "ai_difficulty_teams", "fixed_seed",
	"holdout_level", "holdout_perks"]


## Whether a battlefield laid out with settings `mine` is the one a battle
## started with `s` would lay out: every setting but AHEAD_FREE the same
## (one neither knows, too: what the ground hangs on isn't listed anywhere,
## so anything that differs is taken to matter).
func fits(mine: Dictionary, s: Dictionary) -> bool:
	if mine.is_empty():
		return false
	for key: Variant in mine:
		if not key in AHEAD_FREE and (not s.has(key) or s[key] != mine[key]):
			return false
	for key: Variant in s:
		if not key in AHEAD_FREE and not mine.has(key):
			return false
	return true


## (the child, in standby, once the game has compiled) Lay out the battle the
## launcher hints at, if it hasn't been: a skirmish's ground or a mission's (a
## test setup's is laid out when it's started).
func _tend_ahead() -> void:
	if not ResourceLoader.has_cached(GameScripts.WORLD) and ResourceLoader.load_threaded_get_status(GameScripts.WORLD) != ResourceLoader.THREAD_LOAD_LOADED:
		return
	if not FileAccess.file_exists(session + ".hint"):
		return
	var text := FileAccess.get_file_as_string(session + ".hint")
	if text == _hint_seen:
		return
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return  # (half written: next poll)
	_hint_seen = text
	var had := not _ahead.is_empty()
	_ahead = {}
	if FileAccess.file_exists(session + ".ahead"):
		DirAccess.remove_absolute(session + ".ahead")
	var cfg: Dictionary = parsed
	if cfg.is_empty() or cfg.has("scenario") or cfg.has("perf_at"):
		if had:
			ahead_wanted.emit({})  # (none: the one laid out goes)
		return
	var s := _battle_settings(cfg)
	Net.ground_settings(s, randi())  # (as Net.start_game sets them)
	_ahead = s
	_debug("laying out ahead seed=%d" % int(s.seed))
	ahead_wanted.emit(s.duplicate(true))


## (the child) The battlefield hinted at is laid out, and waits for its battle.
func ahead_laid_out() -> void:
	if child and _waiting:
		_write(".ahead", {"seed": int(_ahead.get("seed", 0))})


## (the launcher) Whether the standby has a battlefield laid out and waiting.
func standby_laid_out() -> bool:
	return _standby_pid > 0 and FileAccess.file_exists(_standby_session + ".ahead")


## (the child, laying a battlefield out ahead: asked between the stages)
## Whether it has stopped being wanted: the menu hints at another now, or a
## battle it doesn't fit has been started. That battle would otherwise wait
## for this one to be finished before its own was begun.
func ahead_stale() -> bool:
	if _ahead.is_empty():
		return true
	if FileAccess.file_exists(session + ".hint") and FileAccess.get_file_as_string(session + ".hint") != _hint_seen:
		return true
	if FileAccess.file_exists(session + ".json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(session + ".json"))
		if parsed is Dictionary:
			return not fits(_ahead, _as_started(_battle_settings(parsed)))
	return false


## A battle's settings as Net.start_game would complete them, on the seed of
## the battlefield laid out ahead unless it fixes its own.
func _as_started(s: Dictionary) -> Dictionary:
	var out := s.duplicate(true)
	Net.ground_settings(out, int(_ahead.seed))
	return out


const _LARGE_PAGES := "GLIBC_TUNABLES"


## Starts another copy of the game to run a battle's simulation, by its command
## line; answers its process id (nought or less: it couldn't). A battle reads
## its men and vehicles from all over a gigabyte of memory, and much of its time
## goes on finding them there: on Linux the copy asks for its memory in large
## pages, which costs 2% more memory and takes about 8% off a big battle's
## tick (docs/scaling/memory-pages.md). Players' own setting of it is left be.
func launch_sim(argv: PackedStringArray) -> int:
	var ask := OS.get_name() == "Linux" and not OS.has_environment(_LARGE_PAGES)
	if ask:
		OS.set_environment(_LARGE_PAGES, "glibc.malloc.hugetlb=1")
	var started := OS.create_process(OS.get_executable_path(), argv, false)
	if ask:
		OS.unset_environment(_LARGE_PAGES)
	return started


func _start_standby() -> void:
	_recycles = 0
	_standby_token = Crypto.new().generate_random_bytes(24).hex_encode()
	_standby_session = _new_session(_standby_token)
	_write_to(_standby_session, ".heartbeat", {"sequence": Time.get_ticks_msec()})
	_hint_sent = null
	var argv := PackedStringArray(["--headless", "--log-file", _standby_session + ".log"])
	if not OS.has_feature("template"):
		argv.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argv.append_array(["--", "--managed-server=" + _standby_session, "--standby"])
	_standby_pid = launch_sim(argv)
	_debug("standby launched pid=%d" % _standby_pid)
	if _standby_pid <= 0:
		_standby_failures += 1
		_clear_standby()


func _stop_standby() -> void:
	if _standby_pid > 0 and OS.is_process_running(_standby_pid):
		_write_to(_standby_session, ".stop", {})
		OS.kill(_standby_pid)
	_clear_standby()


func _clear_standby() -> void:
	_beaten()
	if not _standby_session.is_empty():
		for suffix: String in [".json", ".stop", ".heartbeat", ".hint", ".progress", ".ahead", ".recycle", ".ready", ".error", ".speed"]:
			if FileAccess.file_exists(_standby_session + suffix):
				DirAccess.remove_absolute(_standby_session + suffix)
	_standby_pid = -1
	_standby_session = ""
	_standby_token = ""
	_standby_recycled = false


## (the launcher, each poll) Keep the standby alive, or start one when it's
## wanted: not while a battle runs (its own simulation, or one hosted here),
## and not over and over if it can't start.
func _tend_standby(now: int) -> void:
	if _standby_pid > 0:
		if not OS.is_process_running(_standby_pid):
			# (a battle then starts one of its own, as before)
			_debug("standby exited")
			if not _standby_recycled:
				_standby_failures += 1  # (one kept from a battle may decline: a fresh one is started)
			_clear_standby()
		else:
			if now >= _standby_beat_ms:
				_standby_beat_ms = now + 1000
				_beat(_standby_session, now)
			_tend_hint()
		return
	if not _standby_wanted or pid > 0 or Net.in_game or _standby_failures >= 2:
		return
	# (two compiles at once would slow the title on a small machine: there it
	# waits for the menu's own to finish)
	if OS.get_processor_count() < STANDBY_AT_ONCE and ResourceLoader.load_threaded_get_status(GameScripts.WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	_start_standby()


## (the child, --standby) Compile the game and wait for a battle: the
## launcher writes its settings to <path>.json when the player starts one.
func wait_child(path: String) -> void:
	_debug("child in standby")
	child = true
	_waiting = true
	Engine.max_fps = 10  # (nothing to do but look for its battle)
	session = path
	_compile()


func _compile() -> void:
	if not ResourceLoader.has_cached(GameScripts.WORLD) and ResourceLoader.load_threaded_get_status(GameScripts.WORLD) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(GameScripts.WORLD)


func start_child(path: String) -> void:
	_debug("child starting")
	child = true
	_waiting = false
	# The headless process has no frames to draw. An uncapped idle loop would
	# consume a core even while waiting for its client to finish loading.
	Engine.max_fps = Engine.physics_ticks_per_second
	session = path
	# (compiling while the player's copy connects, rather than once it has)
	_compile()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	if not parsed is Dictionary or int(parsed.get("version", -1)) != Net.NET_VERSION:
		_fail_child("Incompatible local server configuration")
		return
	_config = parsed
	if _config.has("record_replay"):
		# (a test: where the battle's recording and orders go, as --record-replay says)
		get_tree().root.get_node("Main").get("args")["record-replay"] = String(_config.record_replay)
	_took_ahead = false
	token = String(_config.token)
	parent_pid = int(_config.parent_pid)
	if bool(_config.get("relay", false)):
		_start_relay()
		return
	var port := 20000 + int(Crypto.new().generate_random_bytes(2).decode_u16(0)) % 30000
	var err: int = ERR_CANT_CREATE
	for offset in 32:
		err = Net.host_game(port + offset, -1, "127.0.0.1")
		if err == OK:
			port += offset
			break
	if err != OK:
		_fail_child("Could not bind a private server port")
		return
	Net.settings = _battle_settings(_config)
	if not _ahead.is_empty():
		# the battlefield laid out ahead is this battle's, if the battle is
		# the one it was laid out for: then it's fought on that one's seed
		if fits(_ahead, _as_started(Net.settings)):
			Net.settings["fixed_seed"] = int(_ahead.seed)
			_took_ahead = true
		_ahead = {}
	if not Net.lobby_updated.is_connected(_client_registered):
		Net.lobby_updated.connect(_client_registered)
	_write(".ready", {"port": port, "version": Net.NET_VERSION, "ahead": _took_ahead})
	_debug("child listening on %d" % port)
	_started_ms = Time.get_ticks_msec()


## (the child) A hosted battle's simulation: the lobby's server, behind the
## host's game (RelayPeer), open to everyone the host's port lets in.
func _start_relay() -> void:
	child = false
	relay = true
	_ahead = {}
	ahead_wanted.emit({})  # (a battlefield laid out ahead in standby is a solo battle's: it goes)
	var peer := RelayPeer.new()
	var tunnel := peer.listen()
	if tunnel == 0:
		_fail_child("Could not open the battle's line to the host's game")
		return
	multiplayer.multiplayer_peer = peer
	# (the host's game gone, this battle has no-one to play it: not left
	# running till the lease runs out)
	peer.line_lost.connect(func() -> void:
		_debug("child exit: the host's game is gone")
		get_tree().quit())
	Net._hosting(-1)
	# (the simulation itself plays no side and isn't in the lobby: the host's
	# game joins as the player hosting)
	Net.players.erase(1)
	Net.settings["host_peer"] = 0
	_write(".ready", {"tunnel": tunnel, "version": Net.NET_VERSION, "relay": true})
	_debug("relay child listening on line %d" % tunnel)
	_started_ms = Time.get_ticks_msec()


func _client_registered() -> void:
	_debug("registered players=%d" % Net.players.size())
	if not Net.in_game and Net.players.size() == 2:
		Net.start_game.call_deferred()


func authorize(candidate: String, version: int) -> bool:
	_debug("authorize child=%s token_match=%s version=%d players=%d" % [child, candidate == token, version, Net.players.size()])
	return not child or (candidate == token and version == Net.NET_VERSION)


func requested_team() -> int:
	return int(_config.get("team", 0))


## (the launcher) Our hosted battle's simulation runs apart, and nobody else
## has joined it: the host may pause it or speed it up, as a solo player can.
func relay_alone() -> bool:
	return relaying and pid > 0 and Net.players.size() <= 1


func set_speed(value: float) -> void:
	if pid > 0 and (connected or relaying):
		_write(".speed", {"speed": clampf(value, 0.0, 4.0)})


func reconnect() -> bool:
	if child or pid <= 0 or _port <= 0 or not OS.is_process_running(pid) or _retries >= 5 or (relaying and (door == null or not door.is_open())):
		return false
	_retries += 1
	connected = false
	starting = true
	_started_ms = Time.get_ticks_msec()
	_retry_ms = _started_ms + 1000
	return true


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_poll:
		return
	_next_poll = now + 200
	if child or relay:
		_poll_as_child(now)
		return
	_tend_standby(now)
	if pid <= 0:
		return
	if now >= _heartbeat_ms:
		_heartbeat_ms = now + 1000
		_beat(session, now)
	if not OS.is_process_running(pid):
		var log_path := session + ".log"
		pid = -1
		starting = false
		connected = false
		Net.net_error.emit("The local simulation stopped. Log: " + log_path)
		return
	if not starting:
		if float(build_progress.get("frac", 0.0)) < 0.7 and FileAccess.file_exists(session + ".progress"):
			# A replaced sidecar may briefly be unreadable on Windows; retry next poll.
			var progress := JSON.new()
			if progress.parse(FileAccess.get_file_as_string(session + ".progress")) == OK and progress.data is Dictionary:
				build_progress = progress.data
		return
	if _retry_ms > 0 and now >= _retry_ms:
		_retry_ms = 0
		Net.join_team = _team
		if Net.join_game("127.0.0.1", _port) != OK and not reconnect():
			_give_up("Could not reconnect to the local simulation.")
		return
	if Time.get_ticks_msec() - _started_ms > 600000:
		_give_up("The local simulation did not become ready within ten minutes.")
		return
	if FileAccess.file_exists(session + ".error"):
		var msg := FileAccess.get_file_as_string(session + ".error")
		_give_up(msg)
		return
	if FileAccess.file_exists(session + ".ready"):
		var ready_info: Variant = JSON.parse_string(FileAccess.get_file_as_string(session + ".ready"))
		if not ready_info is Dictionary:
			return
		DirAccess.remove_absolute(session + ".ready")
		if int(ready_info.get("version", -1)) != Net.NET_VERSION:
			_give_up("The local simulation version does not match the game.")
			return
		Net.join_team = _team
		if relaying:
			_open_door(ready_info)
			return
		_port = int(ready_info.port)
		var err := Net.join_game("127.0.0.1", _port)
		_debug("connecting port=%d result=%d%s" % [int(ready_info.port), err, " (its battlefield laid out ahead)" if ready_info.get("ahead", false) else ""])
		if err != OK:
			_give_up("Could not connect to the local simulation.")


## (the sidecar itself, or the relay) Its launcher's lease, and what the
## launcher has asked of it through the session files: stop, stand by again,
## start the battle it was laid out ahead for, or change speed.
func _poll_as_child(now: int) -> void:
	# On Windows is_process_running only knows children spawned by this
	# process. Observe advancing content with a monotonic clock: filesystem
	# timestamps can be cached or jump when the wall clock is corrected.
	var lease := FileAccess.get_file_as_string(session + ".heartbeat") if FileAccess.file_exists(session + ".heartbeat") else ""
	if lease != _lease_value or _lease_seen_ms == 0:
		_lease_value = lease
		_lease_seen_ms = now
	# (one in standby has nothing to lose: it goes as soon as its
	# launcher stops writing, one that crashed or was killed)
	if FileAccess.file_exists(session + ".stop") or now - _lease_seen_ms > (60000 if _waiting else 600000):
		_debug("child exit: launcher lease expired or stopped")
		get_tree().quit()
	elif FileAccess.file_exists(session + ".recycle"):
		_stand_by_again()
	elif _waiting:
		if FileAccess.file_exists(session + ".json"):
			start_child(session)
		else:
			_tend_ahead()
	elif FileAccess.file_exists(session + ".speed"):
		var speed: Variant = JSON.parse_string(FileAccess.get_file_as_string(session + ".speed"))
		DirAccess.remove_absolute(session + ".speed")
		if speed is Dictionary:
			Engine.time_scale = clampf(float(speed.get("speed", 1.0)), 0.0, 4.0)


## The local simulation can't go on: stop it and say why.
func _give_up(msg: String) -> void:
	stop()
	Net.net_error.emit(msg)


## (the launcher) The hosted battle's simulation is up: its line joined to
## the public port, and the host's game joins it there.
func _open_door(ready_info: Dictionary) -> void:
	if door == null or door.open(int(ready_info.get("tunnel", 0))) != OK:
		_give_up("Could not connect to the battle's simulation.")
		return
	_port = door.port
	starting = false  # (a lobby may wait as long as it likes)
	var err := Net.join_game("127.0.0.1", _port)
	_debug("relay door open on %d, joining: %d" % [_port, err])
	if err != OK:
		_give_up("Could not join the battle's simulation.")
		return
	if Online.want_listed:
		Online.list_game()


## The heartbeat a simulation watches for, written on a worker: writing and
## renaming a file now and then took 46 ms on the PC (a virus scanner or the
## child reading it holds the rename up), a hitch a second in the making. One
## still on its way is left to finish; the next comes a second later.
var _beat_task := -1


func _beat(path: String, now: int) -> void:
	if _beat_task >= 0:
		if not WorkerThreadPool.is_task_completed(_beat_task):
			return
		WorkerThreadPool.wait_for_task_completion(_beat_task)
	_beat_task = WorkerThreadPool.add_task(_write_to.bind(path, ".heartbeat", {"sequence": now}), false, "heartbeat")


## Waits for a heartbeat still being written (before its files are cleared away).
func _beaten() -> void:
	if _beat_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_beat_task)
		_beat_task = -1


func _write(suffix: String, value: Dictionary) -> void:
	_write_to(session, suffix, value)


func _write_to(path: String, suffix: String, value: Dictionary) -> void:
	var file := FileAccess.open(path + suffix + ".tmp", FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(value))
		file.close()
		var err := DirAccess.rename_absolute(path + suffix + ".tmp", path + suffix)
		if err != OK:
			_debug("session write failed for %s: %d" % [suffix, err])


func _fail_child(message: String) -> void:
	push_error(message)
	var file := FileAccess.open(session + ".error", FileAccess.WRITE)
	if file:
		file.store_string(message)
	get_tree().quit(1)


## (the launcher) The battle is left. Its simulation is kept as the next
## battle's standby if it can be (`reusable`: the battle was loaded and
## running, so the simulation is whole and idle between ticks): it has
## compiled the game, which a fresh one takes seconds over. Otherwise, and
## where a standby is already kept or isn't wanted, it's stopped.
func release(reusable: bool) -> void:
	if child:
		return
	if reusable and _standby_wanted and pid > 0 and connected and not _perf and _standby_pid <= 0 and _recycles < RECYCLE_MOST and OS.is_process_running(pid):
		for suffix: String in [".json", ".ready", ".error", ".speed", ".progress", ".hint", ".ahead"]:
			if FileAccess.file_exists(session + suffix):
				DirAccess.remove_absolute(session + suffix)
		_write(".recycle", {})
		_debug("battle's simulation kept as the standby pid=%d" % pid)
		_standby_pid = pid
		_standby_session = session
		_standby_token = Crypto.new().generate_random_bytes(24).hex_encode()
		_standby_recycled = true
		_recycles += 1
		_hint_sent = null
		pid = -1
		session = ""
	stop()


## (the child) Its battle is over, and the launcher keeps it for the next:
## the world goes (main.gd), and it waits as a standby does.
func _stand_by_again() -> void:
	DirAccess.remove_absolute(session + ".recycle")
	if _waiting:
		return
	_debug("child standing by again")
	recycled.emit()
	_waiting = true
	_took_ahead = false
	_ahead = {}
	_hint_seen = ""
	_config = {}
	token = ""
	disconnected_peer = 0
	Engine.time_scale = 1.0
	Engine.max_fps = 10


func stop() -> void:
	if child:
		return
	if pid > 0 and OS.is_process_running(pid):
		_write(".stop", {})
		# The process is owned by this session. Killing it also handles an
		# unresponsive simulation during quit; no save is in progress here.
		OS.kill(pid)
	pid = -1
	starting = false
	connected = false
	build_progress.clear()
	if door != null:
		door.close()
		door = null
	relaying = false
	relay_pending = {}
	_port = 0
	_retry_ms = 0
	_retries = 0
	_beaten()
	if not session.is_empty():
		for suffix: String in [".json", ".ready", ".error", ".stop", ".speed", ".heartbeat", ".progress", ".hint", ".ahead", ".recycle"]:
			if FileAccess.file_exists(session + suffix):
				DirAccess.remove_absolute(session + suffix)
	token = ""
	session = ""


func _exit_tree() -> void:
	stop()
	_stop_standby()


func _debug(message: String) -> void:
	if OS.has_environment("FL_DEBUG_LOCAL_SERVER"):
		print("LOCAL_SERVER ", message)
