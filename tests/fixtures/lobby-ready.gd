extends SceneTree
## A lobby on ENet, without the game around it: a host and two players. One
## player readies up at once; the host presses Start with the other not ready,
## which starts the countdown; the other readies up after a moment
## (--ready-after=S) or never (--ready-after=-1). Each prints what it saw.

var _args := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	run.call_deferred()


func run() -> void:
	var net: Node = root.get_node("Net")
	var port := int(_args.get("port", "7999"))
	var t0 := Time.get_ticks_msec()
	net.lobby_chat.connect(func(text: String, system: bool): print("LOBBY %s chat %s %s" % [_args.get("role"), "system" if system else "player", text]))
	if _args.get("role") == "host":
		net.my_name = "Host"
		net.host_game(port, 0)
		print("LOBBY host listening")
		while net.players.size() < 3:
			await process_frame
		# give the quick player time to press Ready
		while net.unready().size() > 1:
			await process_frame
		var started := [false]
		# (who wasn't ready is noted as the battle starts: the players quit once
		# they see it start, and may be gone by the host's next frame)
		var unready := []
		net.game_start.connect(func(_s: Dictionary) -> void:
			started[0] = true
			unready.assign(net.unready_names()))
		t0 = Time.get_ticks_msec()
		net.request_start()
		print("LOBBY host pressed start: waiting on %s, countdown %.1f" % [", ".join(net.unready_names()), net.countdown_left()])
		while not started[0] and Time.get_ticks_msec() - t0 < 40000:
			await process_frame
		print("LOBBY host started=%s after %.1f s unready=%s" % [str(started[0]), (Time.get_ticks_msec() - t0) / 1000.0, str(unready)])
		await create_timer(1.0).timeout
	else:
		net.my_name = String(_args.get("name", "Player"))
		net.join_game("127.0.0.1", port)
		while not net.players.has(net.multiplayer.get_unique_id()):
			await process_frame
		var after := float(_args.get("ready-after", "0"))
		if after == 0.0:
			net.press_ready(true)
		var started := [false]
		net.game_start.connect(func(_s: Dictionary): started[0] = true)
		while net.countdown_left() < 0.0 and not started[0]:
			await process_frame
		if not started[0]:
			var seen := {}
			for id in net.players:
				seen[String(net.players[id].name)] = bool(net.players[id].ready)
			print("LOBBY %s saw countdown %.1f ready=%s" % [net.my_name, net.countdown_left(), JSON.stringify(seen)])
			if after > 0.0:
				await create_timer(after).timeout
				net.press_ready(true)
				print("LOBBY %s pressed ready" % net.my_name)
		while not started[0]:
			await process_frame
		print("LOBBY %s started" % net.my_name)
	quit()
