class_name SeaMode
extends Node3D
## Port and Sea Battles share a scene. Only the host runs the simulation;
## a replay runs the same orders on the same seed, without a network peer.

const RECORD := "user://sea-battle.flsea"
const VERSION := 2
const MAX_ORDERS := 64000
var args: Dictionary
var battle: SeaBattle
var view: Node3D
var peer := 1
var side := 0
var listening := false
var server := true
var paused := false
var rate := 1.0
var elapsed := 0.0
var acc := 0.0
var replay := false
var recorded := false
var journal: Array = []
var cursor := 0
var setup: Dictionary
var _listeners := {}
var _lost := {}
var _sent := {}
var _events: Array[Array] = []
var _last_tick := -1
var _stats_at := 0.0
var _capture := 0
var _ended := false
var _save_match := false


func _prepare(cli: Dictionary) -> void:
	args = cli
	paused = false
	rate = 1.0
	acc = 0.0
	elapsed = 0.0
	_ended = false
	recorded = replay
	_last_tick = -1
	_stats_at = 0.0
	_listeners.clear()
	_lost.clear()
	_events.clear()
	_sent.clear()
	if view == null and DisplayServer.get_name() != "headless":
		view = load("res://scripts/game/sea/sea_view.gd").new()
		add_child(view)


func open_port(cli: Dictionary) -> void:
	if battle:
		Net.leave()
	battle = null
	listening = false
	replay = false
	Settings.set_ui_menu(true)
	_prepare(cli)
	if cli.has("sea-replay"):
		if not watch_last():
			push_error("Sea battle replay is absent or incompatible")
			TestRun.quit(get_tree())
	elif view:
		Music.play_cue("menu")
		view.port(self)


func start_local(a: Dictionary) -> int:
	var team := 0 if a.has("play") else -1
	var ship: String = a.get("ship",SeaRegister.DEFAULT)
	var opponent: String = a.get("opponent","")
	if not SeaRegister.SHIPS.has(ship) or (opponent != "" and not SeaRegister.SHIPS.has(opponent)):
		return ERR_INVALID_PARAMETER
	var fleet := not a.has("duel") and SeaRegister.HERITAGE not in [ship,opponent]
	var seats := 3 if fleet else 1
	if a.has("listen"):
		var err := Net.host_game(int(a.get("port", Net.DEFAULT_PORT)), team)
		if err != OK:
			return err
	else:
		Net.host_offline(team)
	var conf := {"scenario":"sea", "name":"Sea Battles", "ship":ship, "layout":SeaLayout.key(),
		"opponent":opponent, "fleet":fleet, "escorts":Array(String(a.get("escorts","")).split(",")),
		"mode":"coop" if a.has("coop") else "versus", "max_players":seats if a.has("coop") else seats * 2}
	if a.has("seed"):
		conf.fixed_seed = int(a.seed)
	if a.get("finishes") is Dictionary:
		conf.finishes = a.finishes
	_save_match = a.has("record-sea")
	Net.configure(conf)
	Net.start_game()
	return OK


func start(settings: Dictionary, cli: Dictionary) -> void:
	if settings.get("layout") != SeaLayout.key():
		var reason := "Sea Battles needs the same Frontline fleet on both computers. Update both games to the same version."
		print(reason)
		get_parent().return_to_menu.call_deferred(reason)
		return
	Settings.set_ui_menu(false)
	_prepare(cli)
	server = multiplayer.is_server()
	peer = multiplayer.get_unique_id()
	side = int(Net.players.get(peer, {}).get("team", -1))
	listening = multiplayer.multiplayer_peer is ENetMultiplayerPeer
	setup = {"ship":String(settings.ship), "opponent":String(settings.opponent), "seed":int(settings.seed), "fleet":bool(settings.fleet)}
	setup.layout = SeaLayout.key()
	setup.escorts = settings.get("escorts", [])
	setup.finishes = settings.get("finishes",{}) if settings.get("finishes") is Dictionary else {}
	# Earlier journals used the iterative lead for player-fired torpedoes.
	setup.director = bool(settings.get("director", not replay))
	battle = SeaBattle.new(setup.ship, setup.opponent, setup.fleet, setup.seed, setup.escorts)
	battle.guns.director = setup.director
	battle.effect.connect(_event)
	if not replay:
		journal.clear()
	if server:
		if not Net.player_left.is_connected(_left):
			Net.player_left.connect(_left)
			Net.player_rejoined.connect(_rejoined)
		_board(peer)
	else:
		for ship: SeaShip in battle.ships:
			ship.spotted = false
		_ready_at_sea.rpc_id(1, SeaLayout.key())
	if view:
		Music.play_cue("battle")
		view.engage(self)
	if cli.has("stats"):
		print("SEA %s side=%d ships=%d seed=%d" % ["host" if server else "client", side, battle.ships.size(), setup.seed])


func command(index: int, op: int, arg := Vector3.ZERO) -> bool:
	if battle == null or replay or side < 0:
		return false
	if server:
		return _apply(peer, side, index, op, arg)
	_order.rpc_id(1, index, op, arg)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _order(index: int, op: int, arg: Vector3) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not server or not _listeners.has(who) or not Net.players.has(who) or op == SeaBattle.Cmd.LEAVE:
		return
	var used := int(_sent.get(who, 0))
	if used < 12:
		_sent[who] = used + 1
		_apply(who, int(Net.players[who].team), index, op, arg)


func _apply(who: int, team: int, index: int, op: int, arg := Vector3.ZERO) -> bool:
	if not battle.issue(who, team, index, op, arg):
		return false
	if journal.size() <= MAX_ORDERS:
		journal.append([battle.tick, who, team, index, op, arg])
	return true


func _board(who: int) -> void:
	if replay or not Net.players.has(who) or battle.owns(who) >= 0:
		return
	var team := int(Net.players[who].team)
	for ship: SeaShip in battle.ships:
		if ship.team == team and ship.owner == 0 and _apply(who, team, ship.index, SeaBattle.Cmd.TAKE):
			return


func _left(who: int, team: int, _name: String) -> void:
	_listeners.erase(who)
	if battle == null:
		return
	var index := battle.owns(who)
	if index >= 0:
		_lost[who] = index
		_apply(who, team, index, SeaBattle.Cmd.LEAVE)


func _rejoined(who: int, old: int, team: int, _name: String) -> void:
	if battle and _lost.has(old):
		_apply(who, team, int(_lost[old]), SeaBattle.Cmd.TAKE)
		_lost.erase(old)


@rpc("any_peer", "call_remote", "reliable")
func _ready_at_sea(layout := "missing") -> void:
	var who := multiplayer.get_remote_sender_id()
	if not server or not Net.players.has(who) or _listeners.has(who):
		return
	if layout != SeaLayout.key():
		multiplayer.multiplayer_peer.disconnect_peer(who)
		return
	_board(who)
	var team := int(Net.players[who].team)
	_listeners[who] = team
	_sync.rpc_id(who, snapshot(team))


## Never include the position or bearing of a concealed ship or the path
## origin of a detected torpedo. Only friendly captains receive orders.
func snapshot(team: int) -> Array:
	var ships: Array = []
	for ship: SeaShip in battle.ships:
		if battle.visible_to(ship, team):
			ships.append(ship.state(ship.team == team or team < 0 or battle.winner != SeaBattle.ONGOING))
	var rounds: Array = []
	for r: SeaGuns.Round in battle.guns.rounds:
		var s := battle.ships[r.shooter]
		if r.visible or s.team == team or team < 0:
			rounds.append([r.number, s.index, r.pos, r.velocity, r.gravity, r.shell.kind if r.shell else "", r.secondary])
	return [battle.tick, ships, rounds, battle.score, battle.zone_owner, battle.progress, battle.contested, battle.screens, battle.winner, battle.reason]


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _update(packet: Array) -> void:
	if server or battle == null or packet[0] < _last_tick:
		return
	_last_tick = packet[0]
	battle.tick = _last_tick
	battle.time = _last_tick * SeaBattle.DT
	for ship: SeaShip in battle.ships:
		ship.spotted = false
	for row: Array in packet[1]:
		battle.ships[row[0]].read_state(row, battle.time)
	battle.guns.rounds.clear()
	for row: Array in packet[2]:
		var r := SeaGuns.Round.new()
		r.number = row[0]
		r.shooter = row[1]
		r.pos = row[2]
		r.velocity = row[3]
		r.gravity = row[4]
		r.visible = true
		r.secondary = row[6]
		var spec := battle.ships[r.shooter].spec
		if r.secondary:
			r.shell = spec.mounts[spec.main_count].shell
		elif row[5] != "":
			for shell: SeaSpec.Shell in spec.shells:
				if shell.kind == row[5]:
					r.shell = shell
		battle.guns.rounds.append(r)
	battle.score = packet[3]
	battle.zone_owner = packet[4]
	battle.progress = packet[5]
	battle.contested = packet[6]
	battle.screens.assign(packet[7])
	battle.winner = packet[8]
	battle.reason = packet[9]
	acc = 0.0


@rpc("authority", "call_remote", "reliable")
func _sync(packet: Array) -> void:
	_update(packet)


func _event(e: Array) -> void:
	var ship := battle.ships[e[1]]
	if view and battle.visible_to(ship, side):
		view.event(e)
	if not _listeners.is_empty():
		var teams := 3 if ship.spotted or ship.hp <= 0.0 else (1 << ship.team)
		_events.append([teams, e])


@rpc("authority", "call_remote", "reliable")
func _receive(events: Array) -> void:
	for e: Array in events:
		if e[0] == SeaBattle.Fx.STRIKE:
			var report: Array = e[3]
			SeaGuns.record(battle.ships[report[1]], report)
			SeaGuns.record(battle.ships[report[2]], report)
		if view:
			view.event(e)


func _broadcast(final: bool) -> void:
	for who: int in _listeners:
		var team: int = _listeners[who]
		var packet := snapshot(team)
		if final:
			_sync.rpc_id(who, packet)
		else:
			_update.rpc_id(who, packet)
		var events: Array = []
		for item: Array in _events:
			if team < 0 or item[0] & (1 << team):
				events.append(item[1])
		if not events.is_empty():
			_receive.rpc_id(who, events)
	_events.clear()


func _process(dt: float) -> void:
	if paused:
		return
	elapsed += dt
	if battle and battle.winner == SeaBattle.ONGOING:
		acc += dt * rate
		if server:
			while acc + 0.0000001 >= SeaBattle.DT and battle.winner == SeaBattle.ONGOING:
				acc -= SeaBattle.DT
				if replay:
					while cursor < journal.size() and int(journal[cursor][0]) == battle.tick:
						var e: Array = journal[cursor]
						battle.issue(e[1], e[2], e[3], e[4], e[5])
						cursor += 1
				battle.step()
				if battle.tick % 4 == 0 and not _listeners.is_empty():
					_broadcast(false)
				_sent.clear()
		else:
			acc = minf(acc, 0.18)
	if battle and battle.winner != SeaBattle.ONGOING and not _ended:
		_ended = true
		if server:
			_broadcast(true)
			if not replay and _save_match:
				recorded = save_last()
				if view and not recorded:
					view.note("Unable to save this replay",6.0)
		if view:
			view.finish()
	if not args.is_empty():
		_hooks()


func save_last() -> bool:
	if journal.size() > MAX_ORDERS:
		return false
	var f := FileAccess.open(RECORD, FileAccess.WRITE)
	if f == null:
		return false
	# Save who sailed. Future additions to Port can change Auto's nearest match.
	var fleet := setup.duplicate()
	fleet.opponent = battle.ships[3 if battle.fleet else 1].spec.id
	fleet.escorts = []
	if battle.fleet:
		for i: int in [1,2,4,5]:
			fleet.escorts.append(battle.ships[i].spec.id)
	f.store_var([VERSION, fleet, journal])
	return f.get_error() == OK


static func valid_record(data: Variant) -> bool:
	if not data is Array or data.size() != 3 or data[0] != VERSION or not data[1] is Dictionary or not data[2] is Array:
		return false
	var cfg: Dictionary = data[1]
	if cfg.get("layout") != SeaLayout.key():
		return false
	if not cfg.get("seed") is int or not cfg.get("fleet") is bool or not cfg.get("director",false) is bool:
		return false
	if not cfg.get("ship") is String or not SeaRegister.SHIPS.has(cfg.ship):
		return false
	if not cfg.get("opponent") is String or (cfg.opponent != "" and not SeaRegister.SHIPS.has(cfg.opponent)):
		return false
	if not cfg.get("escorts", []) is Array or cfg.get("escorts", []).size() > 4:
		return false
	for id: Variant in cfg.get("escorts", []):
		if not id is String or (id != "" and not SeaRegister.SHIPS.has(id)):
			return false
	if data[2].size() > MAX_ORDERS:
		return false
	var last := 0
	for e: Variant in data[2]:
		if not e is Array or e.size() != 6 or not e[5] is Vector3 or not e[5].is_finite():
			return false
		for i: int in 5:
			if not e[i] is int:
				return false
		if e[0] < last or e[0] > SeaBattle.TIME_LIMIT * 30 or e[1] < 1 or e[2] not in [0, 1] or e[3] < 0 or e[3] >= 6 or e[4] < 0 or e[4] > SeaBattle.Cmd.POINT:
			return false
		last = e[0]
	return true


func watch_last() -> bool:
	var f := FileAccess.open(RECORD, FileAccess.READ)
	if f == null or f.get_length() > 6000000:
		return false
	var data: Variant = f.get_var(false)
	if not valid_record(data):
		return false
	replay = true
	journal = data[2]
	cursor = 0
	Net.host_offline(-1)
	start(data[1], args)
	return true


func _hooks() -> void:
	var clock := elapsed if battle == null or not server else maxf(battle.time, elapsed)
	if args.has("stats") and battle and clock >= _stats_at:
		_stats()
		_stats_at = clock + maxf(0.1, float(args.stats))
	if view and args.has("screenshot") and _capture < int(args.get("shots", 1)) and clock >= float(args.get("shot-at", 2.0)) + _capture * float(args.get("shot-every", 0.5)):
		var path := String(args.screenshot)
		if _capture > 0:
			path = path.get_basename() + "_%d.png" % _capture
		_capture += 1
		_save_shot(path)
	if (args.has("quit-after") and clock >= float(args["quit-after"])) or (args.has("quit-on-win") and _ended):
		if battle:
			_stats()
		TestRun.quit(get_tree())


func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png(path) != OK:
		push_error("Could not save " + path)


func _stats() -> void:
	var rows := PackedStringArray()
	for s: SeaShip in battle.ships:
		if battle.visible_to(s, side):
			rows.append("%s=%dHP %d/%d hits %d torp %d cit %d dmg" % [s.spec.id, s.hp, s.hits, s.shots, s.torpedo_hits, s.citadels, s.damage_done])
	print("SEA t=%.1f mine=%d score=%s result=%d %s %s" % [battle.time, battle.owns(peer), str(battle.score), battle.winner, battle.reason, ", ".join(rows)])
