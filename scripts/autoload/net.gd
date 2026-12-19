extends Node
## Connection + lobby management. The host is always the authoritative server
## (peer id 1). Team -1 means spectator.

signal lobby_updated
signal game_start(settings: Dictionary)
signal net_error(msg: String)
signal lobby_chat(text: String, system: bool)  # system: joins, leaves and the like
signal player_left(id: int, team: int, pname: String)
signal player_joined(id: int, team: int, pname: String)
## A player who left came back: `old_id` is the peer id they had before.
signal player_rejoined(id: int, old_id: int, team: int, pname: String)
signal session_closed  # left a lobby or a battle, or stopped hosting
## The host wants a password before letting us in (`wrong`: we offered one
## and it wasn't it). We've already been disconnected: set join_password and
## join again.
signal password_needed(wrong: bool)

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8
## The host pressed Start with players still getting set: they get this long
## to ready up, the battle starting when it runs out or once everyone is ready.
const READY_COUNTDOWN_S := 25.0
## Bump when what host and client send each other changes, so the matchmaker
## only pairs players who can understand each other.
const NET_VERSION := 20
## Each commander's colour: his cursor, his view and his pings on his
## teammates' screens. Handed out in the lobby so it stays the same all battle
## (and "I'm the pink one" works over voice). Clear of the sides' blue and red.
const PLAYER_COLORS := [Color(0.38, 0.95, 0.72), Color(1.0, 0.5, 0.82), Color(0.74, 0.62, 1.0), Color(0.8, 0.98, 0.38),
	Color(0.4, 0.9, 1.0), Color(1.0, 0.86, 0.46), Color(1.0, 0.64, 0.5), Color(0.62, 0.78, 1.0)]
## A fresh lobby. "mode": "versus" (players pick sides, the AI fills an empty
## one) or "coop" (every player on "coop_side", the AI commands the other);
## a "mission" setting overrides both. "name" is what the server browser
## shows ("" for "<host>'s battle").
const DEFAULT_SETTINGS := {"ai_fill": true, "ai_allies": false, "ai_difficulty": "regular", "drop_in": true, "mode": "versus", "coop_side": 0, "max_players": MAX_PLAYERS, "name": ""}

## peer_id -> {"name": String, "team": int, "ready": bool, "col": int (into PLAYER_COLORS),
## "icon": String, "rank": int (the insignia worn and the rank: "" and -1 signed out)}
var players := {}
var settings := DEFAULT_SETTINGS.duplicate()
var my_name := "Commander"
# the insignia and rank of a signed-in player ("" and -1 signed out), shown
# beside their name in the lobby (set by Online)
var my_icon := ""
var my_rank := -1
var in_game := false
## The lobby's password while hosting ("" for none). It never leaves this
## machine: joiners send theirs and the host compares.
var password := ""
## The password to offer the next host we join.
var join_password := ""
## The side a test client asked for with --team (-2: none). It goes with the
## registration rather than as a request_team after it, so a host that starts
## as soon as everyone is in (--players=N) can't start before it lands.
var join_team := -2
## Players who have connected but not yet said who they are, so the lobby
## can show them arriving (host: peer id -> true; everyone: how many).
var _arriving := {}
var arriving := 0
var _turned_away := {}  # host: peers refused (full, closed, kicked), whatever they send next
var _closing := false  # the host is closing the lobby: no starting now
## The countdown to the battle (the host pressed Start before everyone was
## ready): the host's own clock reading when it runs out, and on every copy
## when the one shown does (0: none). It travels in the lobby's settings as
## the seconds left when sent ("countdown"), so it needs no message of its own.
var _count_end := 0
var _count_until := 0
var _debug := OS.has_environment("FL_DEBUG_NET")  # print the lobby handshake

## Who we are to a host: a random token each copy of the game makes for
## itself, sent when it registers. A player who drops out and comes back with
## the same token gets their place back: their side, their colour and what's
## left of their force. The host never passes it on, so nobody else can claim
## a player's place.
var token := ""
var _tokens := {}  # (host) peer id -> token
## (host) Players who have left the battle, by token, in case they come back:
## {"peer": the id they had, "name", "team", "col"}.
var away := {}

## The battle we were last in as a client, to get back into it after a dropped
## connection, a crash or a restart: {"ip", "port", "lobby" (its matchmaker
## listing, "" if joined by address), "host" (its host's name), "token", "at"
## (unix time we were last in it)}, or {}. Kept in user://rejoin.cfg so it
## outlasts the game.
var rejoin := {}
const REJOIN_PATH := "user://rejoin.cfg"
## A battle left longer ago than this is taken to be over.
const REJOIN_FOR_S := 2 * 3600
var _rejoin_path := REJOIN_PATH
var _target := {}  # where the connection being made goes: {"ip", "port", "lobby"}
var _rejoining := false  # that connection is a try at getting back into Net.rejoin's battle
var _rejoin_t := 0  # (msec) when the record next says we're still in that battle
## (a player) The lobby and its battle are ours to run, though the battle's
## simulation is a process of its own that we joined (LocalServer.relay): its
## settings, starting it, removing players go to it to be done (_ask_host).
var _host_rights := false
## The lobby controls the host's game may ask the simulation to work (_host_call).
const HOST_CALLS := ["start_game", "request_start", "configure", "set_setting", "kick", "close_lobby", "set_password"]


func _ready() -> void:
	# Every player talks to the host alone: nothing goes from one player to
	# another, and no player needs to hear of the others' links (the lobby's
	# list of players comes from the host). So the host doesn't pass on who
	# came and went, which, when two players dropped at once, had it send one
	# of them news of the other down a link already closed.
	(multiplayer as SceneMultiplayer).server_relay = false
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	token = Crypto.new().generate_random_bytes(16).hex_encode()
	RenderingServer.frame_pre_draw.connect(_flush_line)
	# automated test runs (started with --switches) leave the player's record
	# alone, unless given one of their own with --rejoin-file=PATH
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rejoin-file="):
			_rejoin_path = a.substr(14)
			break
		if a.begins_with("--"):
			_rejoin_path = ""
	_load_rejoin()


func host_game(port := DEFAULT_PORT, team := 0, bind_ip := "*") -> int:
	if OS.has_feature("web"):
		# a browser can't open a port for anyone to join: the game is the
		# player's alone, still run as its own host
		host_offline(team)
		return OK
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	_hosting(team)
	lobby_updated.emit()
	return OK


## A game on this machine alone (the test runs: scenarios, AI-vs-AI battles,
## missions playing themselves, the test port). Godot's offline peer makes this
## the server, peer 1, with nobody to talk to, so it takes no port and two runs
## at once can't collide.
func host_offline(team := 0) -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_hosting(team)
	lobby_updated.emit()


## A fresh game hosted here: nothing carried over from the last one (a
## mission, a password, a name; a test port loading one game after another
## mustn't carry the last one's seed or scenario either).
func _hosting(team: int) -> void:
	players.clear()
	players[1] = {"name": my_name, "team": team, "ready": true, "col": 0, "icon": my_icon, "rank": my_rank}
	in_game = false
	_stop_countdown()
	settings = DEFAULT_SETTINGS.duplicate()
	password = ""
	_turned_away.clear()
	_waiting_for_host.clear()
	_arriving.clear()
	arriving = 0
	_tokens.clear()
	away.clear()


## `local_port`: the UDP port to connect from (0 for any). The matchmaker's
## hole punching needs a known one: the port the router has already been
## shown, and the host told to expect. `lobby`: the matchmaker listing it came
## from, if it did (remembered for rejoining).
func join_game(ip: String, port := DEFAULT_PORT, local_port := 0, lobby := "") -> int:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port, 0, 0, 0, local_port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players.clear()
	in_game = false
	_stop_countdown()
	_target = {"ip": ip, "port": port, "lobby": lobby}
	return OK


func leave() -> void:
	if in_game and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not multiplayer.is_server() and not rejoin.is_empty():
		_touch_rejoin()
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	in_game = false
	_stop_countdown()
	password = ""
	_arriving.clear()
	arriving = 0
	_tokens.clear()
	away.clear()
	_rejoining = false
	_host_rights = false
	session_closed.emit()


## Our insignia or rank changed (picked another, or the account caught up
## with the matchmaker). Hosting a lobby, it shows the new one at once; a
## client's goes with it when it joins.
func set_insignia(icon: String, rank: int) -> void:
	my_icon = icon
	my_rank = rank
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.is_server() and players.has(1) and not in_game:
		if String(players[1].get("icon", "")) != icon or int(players[1].get("rank", -1)) != rank:
			players[1].icon = icon
			players[1].rank = rank
			_broadcast_lobby()


## The host closes its lobby: everyone in it is told why before the line is
## cut (a bare disconnect would read as the host's game crashing).
func close_lobby() -> void:
	if _ask_host("close_lobby", []):
		# (the simulation tells everyone, then it's stopped)
		await get_tree().create_timer(0.5, true, false, true).timeout
		leave()
		LocalServer.stop()
		return
	if LocalServer.relaying:
		# (not yet joined to it, or no longer)
		leave()
		LocalServer.stop()
		return
	if multiplayer.is_server() and not in_game and players.size() > 1:
		_closing = true
		_kick.rpc("%s closed the lobby." % String(players[host_id()].name if players.has(host_id()) else my_name))
		await get_tree().create_timer(0.3, true, false, true).timeout
		_closing = false
	leave()


# --- rejoining ------------------------------------------------------------------

## Whether there's a battle to get back into (see `rejoin`).
func can_rejoin() -> bool:
	return not rejoin.is_empty() and Time.get_unix_time_from_system() - float(rejoin.get("at", 0.0)) < REJOIN_FOR_S


## The next connection is a try at getting back into the battle we were last
## in: it goes as the player we were there, with that battle's token.
func begin_rejoin() -> void:
	if rejoin.is_empty():
		return
	token = String(rejoin.get("token", token))
	_rejoining = true


## That battle is over, or can't be reached: stop offering it.
func forget_rejoin() -> void:
	rejoin = {}
	_rejoining = false
	if _rejoin_path != "" and FileAccess.file_exists(_rejoin_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_rejoin_path))


func _load_rejoin() -> void:
	var cf := ConfigFile.new()
	if _rejoin_path == "" or cf.load(_rejoin_path) != OK:
		return
	if not (cf.has_section_key("rejoin", "ip") and cf.has_section_key("rejoin", "port") and cf.has_section_key("rejoin", "token")):
		return
	rejoin = {"ip": String(cf.get_value("rejoin", "ip")), "port": int(cf.get_value("rejoin", "port")),
		"lobby": String(cf.get_value("rejoin", "lobby", "")), "host": String(cf.get_value("rejoin", "host", "")),
		"token": String(cf.get_value("rejoin", "token")), "at": float(cf.get_value("rejoin", "at", 0.0))}


## The record says we were in that battle just now. Kept up while we play, so
## a crash late in a long battle still leaves a fresh one.
func _touch_rejoin() -> void:
	rejoin["at"] = Time.get_unix_time_from_system()
	_rejoin_t = Time.get_ticks_msec() + 60000
	_save_rejoin()


func _process(_dt: float) -> void:
	if _count_end > 0 and not in_game and multiplayer.is_server() and (Time.get_ticks_msec() >= _count_end or unready().is_empty()):
		start_game()
	if in_game and not rejoin.is_empty() and Time.get_ticks_msec() >= _rejoin_t and not multiplayer.is_server():
		_touch_rejoin()


## What this frame said to the host (an order, a ping on the map) or, hosting,
## to the players goes out as the frame ends rather than as the next begins:
## ENet only sends when it's polled, at the start of each frame, so every
## order waited a whole frame on the line (50 ms at 20 frames a second).
func _flush_line() -> void:
	var mp := multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer and mp.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		var line: ENetConnection = (mp as ENetMultiplayerPeer).host
		if line != null:
			line.flush()


func _save_rejoin() -> void:
	if _rejoin_path == "":
		return
	var cf := ConfigFile.new()
	for k: Variant in rejoin:
		cf.set_value("rejoin", k, rejoin[k])
	cf.save(_rejoin_path)


## A player's colour (see PLAYER_COLORS).
func player_color(id: int) -> Color:
	var p: Dictionary = players.get(id, {})
	var i := int(p.get("col", -1))
	if i < 0:
		i = posmod(id, PLAYER_COLORS.size())
	return PLAYER_COLORS[i % PLAYER_COLORS.size()]


func player_name(id: int) -> String:
	var p: Dictionary = players.get(id, {})
	return String(p.get("name", "Commander"))


## The first colour nobody has yet.
func _free_color() -> int:
	var used := {}
	for id: int in players:
		used[int(players[id].get("col", -1))] = true
	for i in PLAYER_COLORS.size():
		if not used.has(i):
			return i
	return players.size() % PLAYER_COLORS.size()


func _dbg(msg: String) -> void:
	if _debug:
		print("NET %s" % msg)


func _sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()


# --- connection callbacks ---------------------------------------------------

func _on_peer_connected(id: int) -> void:
	# (the client registers itself with _register once connected) - and the
	# link survives the host going quiet for a while: laying out a 1 km map
	# and its nav takes it several seconds. A client's one link is to the host
	# (peer 1): the other players it hears of are relayed through the host and
	# have no ENet peer here to set
	if multiplayer.is_server() or id == 1:
		_long_timeout(id)
	_dbg("peer %d connected" % id)
	if multiplayer.is_server():
		# someone is coming in: the lobby shows them arriving until they say
		# who they are (or give up, or are turned away)
		_arriving[id] = true
		if not in_game:
			_broadcast_lobby()
		get_tree().create_timer(30.0, true, false, true).timeout.connect(func() -> void:
			# still hasn't said who they are: not a player of this game
			if _arriving.erase(id) and multiplayer.is_server():
				_drop_later(id)
				if not in_game:
					_broadcast_lobby())


## Large-map construction can block polling for several minutes. Allow that
## during loading, then restore the ordinary timeout once the client is ready.
func _long_timeout(id: int, loading := true) -> void:
	var mp := multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer:
		var pp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(id)
		if pp:
			pp.set_timeout(64, 300000 if loading else 45000, 600000 if loading else 90000)


func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server():
		return
	var was_arriving := _arriving.erase(id)
	var tok := String(_tokens.get(id, ""))
	_tokens.erase(id)
	if players.has(id):
		var p: Dictionary = players[id]
		players.erase(id)
		if LocalServer.child:
			LocalServer.disconnected_peer = id
		if in_game and tok != "":
			# their place is kept for the rest of the battle
			away[tok] = {"peer": id, "name": String(p.name), "team": int(p.team), "col": int(p.get("col", -1))}
		player_left.emit(id, int(p.team), String(p.name))
		# (everyone's list of who's in the battle loses them, in it too)
		_broadcast_lobby()
		if not in_game:
			_announce("%s left." % String(p.name), true)
	elif was_arriving and not in_game:
		_broadcast_lobby()


func _on_connected() -> void:
	_dbg("connected to the host, registering as %s" % my_name)
	# (players pick their side in the lobby; only a test client says one now.
	# The token says who we are if we've been here before)
	var offer := join_password
	if LocalServer.relaying:
		# (our own battle's simulation: the password chosen while it started
		# goes with us, so it's there before anyone else can be let in)
		offer = String(LocalServer.relay_pending.get("password", ""))
	_register.rpc_id(1, my_name, offer, join_team, my_icon, my_rank, token, LocalServer.token, NET_VERSION)


func _on_conn_failed() -> void:
	_dbg("connection failed")
	var back := _rejoining
	var host := _rejoin_host()
	if back:
		forget_rejoin()
	leave()
	if LocalServer.reconnect():
		return
	net_error.emit(("Couldn't get back into %s's battle: nobody answered. It may have ended." % host) if back
		else "The host didn't answer. The battle may have closed, or their router is blocking the way in.")


func _on_server_disconnected() -> void:
	var was := in_game and can_rejoin()
	leave()
	if LocalServer.reconnect():
		return
	net_error.emit("Lost connection to the host. You can rejoin while the battle lasts." if was else "Lost connection to host.")


func _rejoin_host() -> String:
	var h := String(rejoin.get("host", ""))
	return h if h != "" else "the host"


# --- lobby RPCs ---------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
## `pw`: the password they offer; `team`: the side a test client asked for
## (-2: none, the lobby decides); `icon` and `rank`: the insignia they wear;
## `tok`: who they are (see `token`).
func _register(pname: String, pw: String, team := -2, icon := "", rank := -1, tok := "", private_token := "", version := NET_VERSION) -> void:
	if not multiplayer.is_server():
		return
	_admit(multiplayer.get_remote_sender_id(), pname, pw, team, icon, rank, tok, private_token, version)


## (the host, a hosted battle's simulation: LocalServer.relay) Those who came
## through the host's port before the host's own game had: [id, then
## _register's arguments], let in (or asked for the password) once it has.
var _waiting_for_host: Array[Array] = []


func _let_in_waiting() -> void:
	var waiting := _waiting_for_host
	_waiting_for_host = []
	var peers := multiplayer.get_peers()
	for w: Array in waiting:
		if int(w[0]) in peers:
			callv("_admit", w)


## `id` asks to be let in, as _register.
func _admit(id: int, pname: String, pw: String, team := -2, icon := "", rank := -1, tok := "", private_token := "", version := NET_VERSION) -> void:
	if version != NET_VERSION or not LocalServer.authorize(private_token, version):
		_turn_away(id, "Incompatible game version or private session.")
		return
	if LocalServer.relay and private_token != "" and private_token == LocalServer.token:
		# the host's own game: the lobby is theirs, and no password asked;
		# the one it brings (chosen while this simulation started) is the lobby's
		settings["host_peer"] = id
		if pw.strip_edges() != "":
			password = pw
		pw = password
		_let_in_waiting.call_deferred()
	elif LocalServer.relay and int(settings.get("host_peer", 0)) == 0:
		# someone through the host's port before the host's own game: they
		# wait for it, and for the password it brings
		_waiting_for_host.append([id, pname, pw, team, icon, rank, tok, private_token, version])
		return
	if LocalServer.child:
		team = LocalServer.requested_team()
	_arriving.erase(id)
	_dbg("%d registers as %s (in game: %s)" % [id, pname, in_game])
	if players.has(id) or _turned_away.has(id):
		return
	# the insignia is only for show, but one they couldn't have earned isn't shown
	rank = clampi(rank, -1, Insignia.MAX_RANK)
	if not Insignia.unlocked(icon, rank):
		icon = ""
	tok = tok.substr(0, 64)
	if tok != "":
		_take_token(id, tok)
	if in_game and tok != "" and away.has(tok):
		_rejoin(id, tok, pname, icon, rank)
		return
	# (spaces either end are a slip of the copy and paste, not the password)
	if password != "" and pw.strip_edges() != password.strip_edges():
		_ask_password.rpc_id(id, pw.strip_edges() != "")
		_drop_later(id)
		if not in_game:
			_broadcast_lobby()
		return
	if players.size() >= max_players():
		_turn_away(id, "That battle is full.")
		return
	if in_game and not bool(settings.get("drop_in", true)) and not LocalServer.child:
		_turn_away(id, "That battle has already started, and the host isn't letting anyone join mid-battle.")
		return
	var clean := _unique_name(pname)
	if in_game:
		# drop-in: put them on a side and hand them the running game
		var side := LocalServer.requested_team() if LocalServer.child else _pick_join_team()
		players[id] = {"name": clean, "team": side, "ready": true, "col": _free_color(), "icon": icon, "rank": rank}
		_hand_battle(id)
		player_joined.emit(id, side, clean)
		return
	players[id] = {"name": clean, "team": _pick_join_team(), "ready": false, "col": _free_color(), "icon": icon, "rank": rank}
	if team >= -1:
		_put_on_team(id, team)
	_broadcast_lobby()
	_announce("%s joined." % clean, true)


## The same player connecting again while we still hold their old link: it
## died without a word (a crash, a pulled cable) and ENet won't notice for a
## minute or more, so let it go now.
func _take_token(id: int, tok: String) -> void:
	for pid: Variant in _tokens.keys():
		if _tokens[pid] == tok and int(pid) != id:
			_drop_stale(int(pid))
	_tokens[id] = tok


## A player back in the battle they left: their own place, even when the
## battle is closed to newcomers or its seats have filled, and no password
## asked (they were let in before).
func _rejoin(id: int, tok: String, pname: String, icon: String, rank: int) -> void:
	var was: Dictionary = away[tok]
	away.erase(tok)
	var col := int(was.col)
	for pid: Variant in players:
		if col < 0 or int(players[pid].get("col", -1)) == col:
			col = _free_color()
			break
	var back := _unique_name(pname)
	players[id] = {"name": back, "team": int(was.team), "ready": true, "col": col, "icon": icon, "rank": rank}
	_hand_battle(id)
	player_rejoined.emit(id, int(was.peer), int(was.team), back)


## A player let into the running battle: everyone else learns who they are;
## they get the whole game at once.
func _hand_battle(id: int) -> void:
	_sync_to_players(id)
	var s: Dictionary = settings.duplicate(true)
	s["players"] = players.duplicate(true)
	_start.rpc_id(id, s)


## A callsign no one else in the battle has: with two "Commander"s in one
## lobby, nobody can tell which is which.
func _unique_name(pname: String) -> String:
	var base := pname.strip_edges().substr(0, 20)
	if base == "":
		base = "Player"
	var taken := {}
	for pid: Variant in players:
		taken[String(players[pid].name).to_lower()] = true
	var out := base
	var n := 2
	while taken.has(out.to_lower()):
		out = "%s %d" % [base.substr(0, 17), n]
		n += 1
	return out


## What the battle is called in the server browser and the lobby.
func battle_name() -> String:
	var n := String(settings.get("name", "")).strip_edges()
	if n != "":
		return n
	return "%s's battle" % (String(players[host_id()].name) if players.has(host_id()) else my_name)


## The player whose lobby and battle this is: peer 1, the server, unless the
## battle's simulation is a process of its own (LocalServer.relay), which then
## names the host's game as it joins.
func host_id() -> int:
	return int(settings.get("host_peer", 1))


## Whether this game runs the lobby: it's the server, or the host whose
## battle's simulation runs in a process of its own.
func is_host() -> bool:
	return (multiplayer.multiplayer_peer != null and multiplayer.is_server()) or _host_rights


## (a player with host rights) Has the simulation do a host's lobby control
## instead: true when it was sent there (the caller then does nothing more).
func _ask_host(method: String, args: Array) -> bool:
	if not _host_rights or multiplayer.multiplayer_peer == null or multiplayer.is_server():
		return false
	_host_call.rpc_id(1, method, args)
	return true


@rpc("any_peer", "call_remote", "reliable")
func _host_call(method: String, args: Array) -> void:
	if not multiplayer.is_server() or _sender() != host_id() or not method in HOST_CALLS:
		return
	callv(method, args)


func _check_rights() -> void:
	_host_rights = multiplayer.multiplayer_peer != null and not multiplayer.is_server() and host_id() != 1 and host_id() == multiplayer.get_unique_id()
	if _host_rights and not LocalServer.relay_pending.is_empty():
		# what the host chose before its game had joined the simulation
		var p: Dictionary = LocalServer.relay_pending
		LocalServer.relay_pending = {}
		if p.has("password"):
			set_password(String(p.password))
		if p.has("lobby"):
			configure(p.lobby)
		if p.has("start"):
			start_game()


## (the host) The lobby's password ("" for none).
func set_password(pw: String) -> void:
	password = pw  # (the host's game lists the battle, locked or not: Online)
	if _held("password", pw) or _ask_host("set_password", [pw]):
		return


## (the host's game, its battle's simulation not yet joined: LocalServer.relay)
## A lobby choice held until it has (_check_rights). True when held.
func _held(key: String, value: Variant) -> bool:
	if not LocalServer.relaying or _host_rights:
		return false
	if key == "lobby":
		var l: Dictionary = LocalServer.relay_pending.get("lobby", {})
		l.merge(value, true)
		LocalServer.relay_pending["lobby"] = l
	else:
		LocalServer.relay_pending[key] = value
	return true


## Seats in this battle, the host's included.
func max_players() -> int:
	return clampi(int(settings.get("max_players", MAX_PLAYERS)), 1, MAX_PLAYERS)


## Say why, then cut the line if they haven't already gone.
func _turn_away(id: int, reason: String) -> void:
	_turned_away[id] = true
	_kick.rpc_id(id, reason)
	_drop_later(id)
	if not in_game:
		_broadcast_lobby()


## A link the host still holds for a player who has connected again. Their
## old place is given up (to a teammate or the AI, as if they'd left) so the
## new link can take it back.
func _drop_stale(pid: int) -> void:
	_on_peer_disconnected(pid)
	# and the link itself goes once this frame's messages are out: cut now,
	# ENet would keep a peer it can't send to until its next poll
	_cut.call_deferred(pid)


## Whether a player's link can still carry a message. When several leave at
## once, the others' links are already closing while the first one's leave
## is handled, and ENet refuses (loudly) to send on a closing link.
func _linked(pid: int) -> bool:
	var mp := multiplayer.multiplayer_peer
	if not mp is ENetMultiplayerPeer:
		return true
	if not pid in multiplayer.get_peers():
		return false
	var pp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(pid)
	return pp != null and pp.get_state() == ENetPacketPeer.STATE_CONNECTED


func _cut(pid: int) -> void:
	var mp := multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer and pid in multiplayer.get_peers():
		var pp: ENetPacketPeer = (mp as ENetMultiplayerPeer).get_peer(pid)
		if pp:
			pp.peer_disconnect_now()


func _drop_later(id: int) -> void:
	await get_tree().create_timer(2.0, true, false, true).timeout
	var mp := multiplayer.multiplayer_peer
	if mp is ENetMultiplayerPeer and multiplayer.is_server() and not players.has(id) and id in multiplayer.get_peers():
		(mp as ENetMultiplayerPeer).disconnect_peer(id)


## The side a mission is played from (-1: not a mission).
func mission_side() -> int:
	var mk := String(settings.get("mission", ""))
	if mk == "":
		return -1
	return int(MissionList.find(mk).get("side", 0))


## The side every player fights on, in a mission or a co-op battle (-1 when
## players pick their own).
func locked_side() -> int:
	if mission_side() >= 0:
		return mission_side()
	if String(settings.get("mode", "versus")) == "coop":
		return clampi(int(settings.get("coop_side", 0)), 0, 1)
	return -1


func _pick_join_team() -> int:
	if locked_side() >= 0:
		return locked_side()
	var n := [0, 0]
	for pid: Variant in players:
		var t := int(players[pid].team)
		if t >= 0:
			n[t] += 1
	# At sea, versus players replace the AI captains on the smaller side.
	# A co-op fleet is handled by locked_side() above.
	if settings.get("scenario") == "sea":
		return 0 if n[0] <= n[1] else 1
	if n[0] > 0 and n[1] == 0:
		return 0
	if n[1] > 0 and n[0] == 0:
		return 1
	return 0 if n[0] <= n[1] else 1


@rpc("authority", "call_remote", "reliable")
func _kick(reason: String) -> void:
	_dbg("turned away: %s" % reason)
	if _rejoining:
		reason = "Couldn't get back into %s's battle: %s" % [_rejoin_host(), reason]
		forget_rejoin()
	leave()
	net_error.emit(reason)


@rpc("authority", "call_remote", "reliable")
func _ask_password(wrong: bool) -> void:
	_dbg("the host wants a password (wrong: %s)" % wrong)
	leave()
	password_needed.emit(wrong)


## Everyone in the lobby hears who's in it. Only those let in: someone still
## at the door (a password to give, a full battle) learns nothing.
func _broadcast_lobby() -> void:
	_sync_to_players(-1)


func _sync_to_players(skip: int) -> void:
	if _count_end > 0:
		settings["countdown"] = maxf(0.0, (_count_end - Time.get_ticks_msec()) / 1000.0)
	else:
		settings.erase("countdown")
	var n := _arriving.size()
	for pid: Variant in players:
		if pid != 1 and pid != skip and _linked(pid):
			_sync_lobby.rpc_id(pid, players, settings, n, in_game)
	_sync_lobby(players, settings, n, in_game)


## `running`: the host's battle has started.
@rpc("authority", "call_local", "reliable")
func _sync_lobby(p: Dictionary, s: Dictionary, n_arriving: int, running := false) -> void:
	players = p
	settings = s
	arriving = n_arriving
	_count_until = Time.get_ticks_msec() + int(float(s.countdown) * 1000.0) if s.has("countdown") and not running else 0
	_check_rights()
	if _rejoining and not running:
		# we went back for a battle, but its host is in a lobby now: it's over
		forget_rejoin()
	lobby_updated.emit()


@rpc("any_peer", "call_local", "reliable")
func request_team(team: int) -> void:
	if not multiplayer.is_server() or in_game:
		return
	var id := _sender()
	if players.has(id):
		_put_on_team(id, team)
		_broadcast_lobby()


func _put_on_team(id: int, team: int) -> void:
	players[id].team = clampi(team, -1, 1)
	if locked_side() >= 0 and players[id].team >= 0:
		players[id].team = locked_side()  # co-op: everyone on the one side


## Ready or not: the host sees who is still getting set before starting.
@rpc("any_peer", "call_local", "reliable")
func set_ready(on: bool) -> void:
	if not multiplayer.is_server() or in_game:
		return
	var id := _sender()
	_dbg("%d is %s" % [id, "ready" if on else "not ready"])
	if players.has(id) and bool(players[id].get("ready", false)) != on:
		players[id].ready = on
		_broadcast_lobby()
		_announce("%s is ready." % String(players[id].name) if on else "%s isn't ready any more." % String(players[id].name), true)


## This player pressed Ready (or pressed it again): their own lobby shows it at
## once, and the host is told, who tells everyone.
func press_ready(on: bool) -> void:
	var me := multiplayer.get_unique_id()
	if in_game or not players.has(me):
		return
	players[me].ready = on
	set_ready.rpc_id(1, on)
	lobby_updated.emit()


## The players the battle is waiting on: everyone but the host who hasn't
## pressed Ready, by id.
func unready() -> Array:
	var ids: Array = []
	for id: int in players:
		if int(id) != host_id() and not bool(players[id].get("ready", false)):
			ids.append(int(id))
	ids.sort()
	return ids


func unready_names() -> Array:
	var names: Array = []
	for id: int in unready():
		names.append(String(players[id].name))
	return names


## Seconds left before the battle starts on its own (-1: no countdown).
func countdown_left() -> float:
	if _count_until <= 0 or in_game:
		return -1.0
	return maxf(0.0, (_count_until - Time.get_ticks_msec()) / 1000.0)


func _stop_countdown() -> void:
	_count_end = 0
	_count_until = 0
	settings.erase("countdown")


## The host pressed Start. Everyone ready: the battle starts. Anyone not: the
## host (and everyone) is told who, and they get READY_COUNTDOWN_S to get
## set, the battle starting when it runs out or as soon as they all are
## (_process). Pressed again while it counts down: the battle starts now.
func request_start() -> void:
	if _held("start", true) or _ask_host("request_start", []):
		return
	if not multiplayer.is_server() or _closing or in_game:
		return
	var waiting := unready_names()
	if waiting.is_empty() or _count_end > 0:
		start_game()
		return
	_count_end = Time.get_ticks_msec() + int(READY_COUNTDOWN_S * 1000.0)
	_dbg("countdown: waiting on %s" % ", ".join(waiting))
	_broadcast_lobby()
	_announce("Not ready: %s. The battle starts in %d seconds, or as soon as everyone is ready." % [", ".join(waiting), int(READY_COUNTDOWN_S)], true)


## The host removes a player from the lobby.
func kick(id: int) -> void:
	if _ask_host("kick", [id]):
		return
	if not multiplayer.is_server() or in_game or id == 1 or id == host_id() or not players.has(id):
		return
	var pname := String(players[id].name)
	players.erase(id)
	_turned_away[id] = true
	_kick.rpc_id(id, "The host removed you from the battle.")
	_drop_later(id)
	_broadcast_lobby()
	_announce("%s was removed by the host." % pname, true)


## Everyone playing moves to the side a co-op battle (or mission) is fought
## from: the host changed it, or the mode.
func _herd_to_locked_side() -> void:
	var t := locked_side()
	if t < 0:
		return
	for id: int in players:
		if int(players[id].team) >= 0:
			players[id].team = t


## The host's choices for the lobby, all at once.
func configure(values: Dictionary) -> void:
	if _held("lobby", values) or _ask_host("configure", [values]):
		return
	if not multiplayer.is_server():
		return
	settings.merge(values, true)
	_herd_to_locked_side()
	_broadcast_lobby()


func set_setting(key: String, value: Variant) -> void:
	if _held("lobby", {key: value}) or _ask_host("set_setting", [key, value]):
		return
	if not multiplayer.is_server():
		return
	settings[key] = value
	if key in ["mode", "coop_side", "mission"]:
		_herd_to_locked_side()
	_broadcast_lobby()


## Chat goes through the host, which puts the sender's name on it and passes
## it to everyone in the lobby.
func send_lobby_chat(text: String) -> void:
	var t := text.strip_edges().substr(0, 200)
	if t != "":
		_chat_up.rpc_id(1, t)


@rpc("any_peer", "call_local", "reliable")
func _chat_up(text: String) -> void:
	var id := _sender()
	if not multiplayer.is_server() or not players.has(id):
		return
	_announce("%s: %s" % [String(players[id].name), text.strip_edges().substr(0, 200)], false)


## The host tells everyone in the lobby (system: a join, a leave, not chat).
func _announce(text: String, system: bool) -> void:
	for pid: Variant in players:
		if pid != 1 and _linked(pid):
			_lobby_msg.rpc_id(pid, text, system)
	_lobby_msg(text, system)


@rpc("authority", "call_remote", "reliable")
func _lobby_msg(text: String, system: bool) -> void:
	lobby_chat.emit(text, system)


## What a battle's ground hangs on, completed in its settings as a battle
## is started with them: its seed (`any_seed` unless the lobby fixed one) and
## its time of day (the lobby's, if it picked one, else this player's
## setting), or a mission's own of both. Who plays changes none of it, so a
## simulation laying a battlefield out ahead of its battle (LocalServer)
## completes its settings here too.
func ground_settings(s: Dictionary, any_seed: int) -> void:
	s["seed"] = int(s.get("fixed_seed", any_seed))
	s["mood"] = String(s.get("mood", Settings.get_v("mood")))
	var mk := String(s.get("mission", ""))
	if mk != "":
		var md := MissionList.find(mk)
		s["seed"] = int(s.fixed_seed) if s.has("fixed_seed") else int(md.get("seed", s.seed))
		s["mood"] = String(md.get("mood", s.mood))


func start_game() -> void:
	if _held("start", true) or _ask_host("start_game", []):
		return
	if not multiplayer.is_server() or _closing or in_game:
		return
	_stop_countdown()
	var s: Dictionary = settings.duplicate(true)
	ground_settings(s, randi())
	if String(s.get("mode", "versus")) == "coop":
		# co-op: the AI always commands the side nobody plays
		s["ai_fill"] = true
	var humans := [false, false]
	for id: int in players:
		var t := int(players[id].team)
		if t >= 0:
			humans[t] = true
	var ai := []
	# a side a program commands through the bot API (BotApi) has no AI
	# commander, as a side a player commands has none
	var bots: Array = s.get("bot_sides", [])
	for t in 2:
		if t in bots:
			continue
		if not humans[t] and bool(s.get("ai_fill", true)):
			ai.append(t)
		elif humans[t] and bool(s.get("ai_allies", false)):
			ai.append(t)
	s["ai_teams"] = ai
	var mk := String(s.get("mission", ""))
	if mk != "":
		# a mission: its own ground, weather and enemy (no AI commander), and
		# every player on its side
		var md := MissionList.find(mk)
		s["ai_teams"] = []
		for id: int in players:
			if int(players[id].team) >= 0:
				players[id].team = int(md.get("side", 0))
	s["players"] = players.duplicate(true)
	away.clear()
	# to the players: anyone still at the door gets the game when they're let in
	for pid: Variant in players:
		if pid != 1:
			_start.rpc_id(pid, s)
	_start(s)


@rpc("authority", "call_local", "reliable")
func _start(s: Dictionary) -> void:
	_dbg("battle starting")
	in_game = true
	_count_until = 0
	settings = s
	players = s.players
	_check_rights()
	if not multiplayer.is_server() and not _target.is_empty():
		# remembered, so we can get back in if we drop out
		_rejoining = false
		var hp: Dictionary = players.get(1, {})
		rejoin = {"ip": String(_target.ip), "port": int(_target.port), "lobby": String(_target.lobby),
			"host": String(hp.get("name", "")), "token": token}
		_touch_rejoin()
	game_start.emit(s)
