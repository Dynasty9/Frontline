extends Node
## The test port (--test-port=N; 0 takes any free port): a test drives the game
## from outside over a local socket, one JSON object per line each way. It loads
## a battle, gives orders as a player would, steps time and asks what happened.
## The client and the tests are in tests/; docs/DEVELOPMENT.md lists the commands.
##
## Game time moves only when the test says so. The game must run with
## --fixed-fps 30 (an engine switch, before the --): every frame is then exactly
## one 1/30 s tick, as in play, however long the frame really takes. Between
## commands this node holds the frame, so nothing happens while the test thinks,
## and a seed replays the same battle every time.
##
## It listens on 127.0.0.1 only, and only when asked. Exported builds leave this
## file out (export_presets.cfg).

const TPS := 30
## Nobody connected this long after it started listening: give up.
const CONNECT_WAIT_MSEC := 60000
## What a query of structures leaves out unless asked for by kind: the map's
## countless trees and floors.
const SCENERY := ["tree", "floor"]

var main: Node  # main.gd: its world, and start_local to load a game
var _server := TCPServer.new()
var _peer: StreamPeerTCP = null
var _inbuf := PackedByteArray()
var _queue: Array = []  # requests received, not yet run
var _t_listen := 0
var _quitting := false
## A request waiting on frames to run: a step (until _steps reaches 0) or a
## load (until the new world is up).
var _waiting: Dictionary = {}
var _steps := 0
var _phys0 := 0
var _old_world: Node = null
## Bots' view of the battle (BotView, as BotApi serves it to a running game):
## the names of the bots in the battle loading, and what each side has seen
## of the other.
var _names: Array = []
var _view := BotView.new()


func _ready() -> void:
	# after everything else in the frame, so a reply sees the frame's work done
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	var err := _server.listen(int(main.args["test-port"]), "127.0.0.1")
	if err != OK:
		print("TESTPORT can't listen on port %s (error %d)" % [str(main.args["test-port"]), err])
		_give_up()
		return
	print("TESTPORT listening 127.0.0.1:%d" % _server.get_local_port())
	_t_listen = Time.get_ticks_msec()


func _give_up() -> void:
	_quitting = true
	TestRun.fail()
	TestRun.quit(get_tree())


func _process(dt: float) -> void:
	if _quitting:
		return
	# (the engine keeps --fixed-fps to itself: tell it by the frame, which is
	# then exactly a tick whatever the clock says)
	if absf(dt - 1.0 / TPS) > 1e-6:
		print("TESTPORT needs the engine switch --fixed-fps %d before the -- (one tick per frame; this frame was %.4f s)" % [TPS, dt])
		_give_up()
		return
	if not _waiting.is_empty():
		if String(_waiting.get("cmd", "")) == "step":
			_steps -= 1
			if _steps > 0:
				return
			_reply(_waiting, _stepped())
		else:
			if not _world_ok() or main.world == _old_world:
				return
			_reply(_waiting, _loaded())
		_waiting = {}
	_serve()


## Answers requests until one needs frames to run (a step, a load) or the test
## hangs up. This holds the frame, which is what keeps game time still.
func _serve() -> void:
	while not _quitting:
		if _peer == null:
			if _server.is_connection_available():
				_peer = _server.take_connection()
				_peer.set_no_delay(true)
			elif Time.get_ticks_msec() - _t_listen > CONNECT_WAIT_MSEC:
				print("TESTPORT nobody connected")
				_give_up()
				return
			else:
				OS.delay_msec(5)
				continue
		_peer.poll()
		if _peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			# the test hung up: the run is over
			_quitting = true
			TestRun.quit(get_tree())
			return
		_read()
		while not _queue.is_empty():
			if _run(_queue.pop_front()):
				return
		OS.delay_msec(1)


func _read() -> void:
	var n := _peer.get_available_bytes()
	if n <= 0:
		return
	var got: Array = _peer.get_data(n)
	_inbuf.append_array(got[1])
	var nl := _inbuf.find(10)
	while nl >= 0:
		var line := _inbuf.slice(0, nl).get_string_from_utf8().strip_edges()
		_inbuf = _inbuf.slice(nl + 1)
		if line != "":
			var req: Variant = JSON.parse_string(line)
			_queue.append(req if req is Dictionary else {"cmd": "", "bad": line})
		nl = _inbuf.find(10)


## Runs one request. True when it needs frames to run before its reply.
func _run(req: Dictionary) -> bool:
	var cmd := String(req.get("cmd", ""))
	if req.has("bad"):
		_reply(req, {"ok": false, "error": "not a JSON object: %s" % String(req.bad).left(200)})
		return false
	match cmd:
		"step":
			if not _world_ok() and not main.sea and not main.args.has("join"):
				_reply(req, {"ok": false, "error": "no game loaded"})
				return false
			_steps = int(req.ticks) if req.has("ticks") else roundi(float(req.get("seconds", 0.0)) * TPS)
			_phys0 = Engine.get_physics_frames()
			if _steps <= 0:
				_reply(req, _stepped())
				return false
			_waiting = req
			return true
		"load":
			var a: Variant = _load_args(req)
			if a is String:
				_reply(req, {"ok": false, "error": a})
				return false
			_old_world = main.world
			_names = req.get("names", [])
			_view = BotView.new()
			main.start_local(a)
			if main.sea and main.sea.battle:
				_reply(req, _sea({}))
				return false
			if _world_ok() and main.world != _old_world:
				_reply(req, _loaded())
				return false
			_waiting = req  # (the new world arrives on a later frame)
			return true
		"quit":
			_reply(req, {})
			_quitting = true
			TestRun.quit(get_tree())
			return true
	var r: Variant = _answer(cmd, req)
	if r == null:
		# a script error cut the command short (it's counted, and in "errors")
		var last: String = TestRun.recent.back() if not TestRun.recent.is_empty() else "?"
		r = {"ok": false, "error": "script error running %s: %s" % [cmd, last]}
	_reply(req, r)
	return false


## The commands that answer at once.
func _answer(cmd: String, req: Dictionary) -> Variant:
	match cmd:
		"sea":
			return _sea(req)
		"hello":
			# native: the numeric extension (tools/build_native.py) is loaded. Without
			# it the game falls back on GDScript perception and AStar3D routes, as it
			# does on macOS and in a browser: a fight goes another way than in CI.
			var native := ClassDB.class_exists("PerceptionSearch") and ClassDB.class_exists("RouteGraph") and ClassDB.class_exists("FormationGround")
			return {"version": Updater.version, "net": Net.NET_VERSION, "tps": TPS, "headless": DisplayServer.get_name() == "headless", "native": native}
		"errors":
			return {"count": TestRun.script_errors, "recent": TestRun.recent}
		"console":
			# a line typed into the console, and what it printed
			return {"out": Array(main.console.run_captured(String(req.get("line", ""))))}
	if not _world_ok():
		return {"ok": false, "error": "no game loaded" if cmd in ["order", "query", "stats", "hash", "hurt"] else "unknown command: %s" % cmd}
	var w: World = main.world
	match cmd:
		"order":
			return _order(w, req)
		"query":
			return _query(w, req)
		"stats":
			return {"t": w.time, "counters": w.stats, "report": w.battle.summary()}
		"ping":
			# a commander's ping, as the host receives it ("peer" 1: you, in a game loaded with play)
			var pd: Dictionary = _decode(req)
			w.coop._ping_from(int(pd.get("peer", 1)), String(pd.get("kind", "look")), pd.get("pos", Vector3.ZERO), 0)
			return {"t": w.time}
		"hash":
			return {"t": w.time, "hash": _hash(w), "entities": w.entities.size()}
		"hurt":
			# damage done to a soldier, a vehicle or a structure outright: what no
			# order can arrange on cue (a commander killed, the vehicle he's in
			# knocked out, the bridge he's driving for blown)
			var e: Entity = w.entities.get(int(req.get("entity", 0)))
			if e is Soldier:
				e.take_damage(float(req.get("amount", 9999.0)), null, Vector3.UP, "bullet")
			elif e is Vehicle:
				e.take_damage(float(req.get("amount", 99999.0)), null)
			elif e is Structure:
				e.take_damage(float(req.get("amount", 99999.0)), null)
			else:
				return {"ok": false, "error": "hurt which soldier, vehicle or structure? (entity)"}
			return {"t": w.time, "hp": e.hp}
		"observe":
			# the battle as a bot commanding one side sees it (BotView)
			return _view.observe(w, _team(req))
		"act":
			var orders: Variant = _decode(req.get("orders", []))
			if not orders is Array:
				return {"ok": false, "error": "orders is a list"}
			return {"t": w.time, "results": BotView.act(w, _team(req), orders)}
		"rules":
			return BotView.rules(_team(req))
		"spot":
			var near: Variant = BotView._v3(_decode(req.get("near")))
			if not near is Vector3:
				return {"ok": false, "error": "spot near [x, z]"}
			return {"pos": BotView.spot(w, _team(req), String(req.get("kind", "")), near, float(req.get("yaw", 0.0)), clampf(float(req.get("radius", 40.0)), 3.0, 120.0))}
		"score":
			return BotView.score(w)
	return {"ok": false, "error": "unknown command: %s" % cmd}


func _team(req: Dictionary) -> int:
	return clampi(int(req.get("team", 0)), 0, 1)


## The AI commanders and how good each is (Defs.AI_LEVELS).
func _ai(w: World) -> Array:
	var out := []
	for c: CommanderAI in w.commanders:
		out.append({"team": c.team, "level": c.level, "skill": snappedf(c.skill, 0.01), "think": snappedf(c.think_every, 0.01),
			"flanks": c.flanks, "ambushes": c.ambushes, "scouts": c.scouts, "retreat_at": snappedf(c.retreat_at, 0.01),
			"supply": snappedf(w.rules.ai_supply(c.team), 0.01)})
	return out


## The illumination flares in the air: where each one's chute is and how bright it burns.
func _flares(w: World) -> Array:
	var out := []
	for f in w.flares.list:
		var age := w.time - float(f.t0)
		var c := Flares.chute_at(f.p, age, float(f.ph))
		out.append({"id": int(f.id), "team": int(f.team), "pos": _xz(c), "height": snappedf(c.y - w.ground_y(c), 0.1),
			"age": snappedf(age, 0.1), "brightness": snappedf(Flares.brightness(age, float(f.life)), 0.01)})
	return out


## A load request as start_local's switches: one of scenario, mission,
## battle (AI against AI) or skirmish (Play vs AI: you, with play, against the
## AI commander), and seed, play, autoplay, static, verbose...
func _load_args(req: Dictionary) -> Variant:
	var a := {}
	for k: Variant in req:
		var key := String(k).replace("_", "-")
		if key in ["cmd", "id", "names"]:
			continue
		if key == "bot-sides":
			# the sides bots command: no AI commander on them (BotView)
			a[key] = ",".join(PackedStringArray((req[k] as Array).map(func(t: Variant) -> String: return str(int(t)))))
			continue
		var v: Variant = req[k]
		if v is bool:
			if v:
				a[key] = "1"
		else:
			a[key] = str(int(v)) if v is float and v == floorf(v) else str(v)
	if a.has("battle"):
		a.erase("battle")
		a["aivai"] = "1"
	var skirmish := a.has("skirmish")
	a.erase("skirmish")
	var what := int(a.has("scenario")) + int(a.has("mission")) + int(a.has("aivai")) + int(skirmish)
	if what != 1:
		return "load one of: scenario, mission, battle, skirmish"
	if skirmish and not a.has("play"):
		return "a skirmish is played: load it with play"
	# (find falls back to a mission: a mistyped key mustn't quietly play that one)
	if a.has("mission") and String(MissionList.find(String(a.mission)).key) != String(a.mission):
		return "no such mission: %s" % a.mission
	a.erase("listen")  # (a test's game is always offline)
	return a


func _loaded() -> Dictionary:
	var w: World = main.world
	for t in mini(_names.size(), 2):
		BotView.name_side(w, t, String(_names[t]))
	return {"t": w.time, "seed": int(w.settings.get("seed", 0)), "soldiers": w.soldiers.size(), "vehicles": w.vehicles.size(),
		"structures": w.structures.size(), "squads": w.squads.size()}


func _stepped() -> Dictionary:
	if main.sea or (main.world == null and main.args.has("join")):
		return _sea({})
	var w: World = main.world
	return {"t": w.time, "ticks": Engine.get_physics_frames() - _phys0, "winner": w.winner}


## A naval order goes through the same ownership checks and network RPC
## as a captain's click. Observe just what this player's chart can show.
func _sea(req: Dictionary) -> Dictionary:
	var sea: SeaMode = main.sea
	if sea == null or sea.battle == null:
		return {"mine":-1}
	var b := sea.battle
	var result := {"t":b.time,"tick":b.tick,"side":sea.side,"seed":sea.setup.seed,"winner":b.winner,"score":Array(b.score)}
	if req.has("order"):
		var op := int(SeaBattle.Cmd.get(String(req.order).to_upper(),-1))
		result.sent = sea.command(int(req.get("ship",b.owns(sea.peer))),op,_decode(req.get("point",Vector3.ZERO)))
	result.mine = b.owns(sea.peer)
	result.ships = {}
	for s: SeaShip in b.ships:
		if b.visible_to(s,sea.side):
			var state := {"hp":roundi(s.hp),"id":s.spec.id,"pos":_xz(s.pos)}
			if sea.side < 0 or s.team == sea.side or b.winner != SeaBattle.ONGOING:
				state.merge({"shots":s.shots,"damage":roundi(s.damage_done),"helm":s.manual,"target":s.target,"hits":s.hits,"ammo":s.ammo,
					"narrow":s.narrow,"spot":[s.aim.x,s.aim.y,s.aim.z] if s.point_lock else []})
			result.ships[s.index] = state
	return result


## A battle is loaded once it's built (with a window it's built over several
## frames: see World._breathe).
func _world_ok() -> bool:
	return main.world != null and is_instance_valid(main.world) and main.world.is_inside_tree() and main.world.srv and not main.world.building


## An order, as a commander gives it (World.execute_cmd): "t" is the order and
## the rest its fields, positions as {"v3": [x, z]} or {"v3": [x, y, z]}. It's
## given as team 0's or team 1's AI (which owns a scenario's squads too), or as
## "peer" (1: you, in a game loaded with play).
func _order(w: World, req: Dictionary) -> Dictionary:
	var d: Dictionary = _decode(req)
	var peer := int(d.get("peer", -1 - int(d.get("team", 0))))
	for k: String in ["cmd", "id", "peer", "team"]:
		d.erase(k)
	# what the order reaches: enemy, neutral or unknown squads and vehicles are ignored
	var sqs: int = UnitOrders.squads_of(w, peer, d.get("squads", [])).size()
	var vehs: int = UnitOrders.vehicles_of(w, peer, d.get("vehicles", [])).size()
	w.log_input(peer, d)
	w.execute_cmd(peer, d)
	return {"t": w.time, "squads": sqs, "vehicles": vehs}


func _decode(v: Variant) -> Variant:
	if v is Dictionary:
		if v.size() == 1 and v.has("v3"):
			var p: Array = v.v3
			return Vector3(float(p[0]), 0.0, float(p[1])) if p.size() == 2 else Vector3(float(p[0]), float(p[1]), float(p[2]))
		var out := {}
		for k: Variant in v:
			out[k] = _decode(v[k])
		return out
	if v is Array:
		var out := []
		for x: Variant in v:
			out.append(_decode(x))
		return out
	return v


## What's on the field: "what" is world, squads, soldiers, vehicles,
## structures or decor, narrowed by "team", "kind" and "ids".
func _query(w: World, req: Dictionary) -> Dictionary:
	var what := String(req.get("what", "world"))
	var team := int(req.get("team", -9))
	var kind := String(req.get("kind", ""))
	var ids := {}
	for id: Variant in req.get("ids", []):
		ids[int(id)] = true
	var out := []
	match what:
		"land":
			# the country the battle's fought over and what's on it (Biomes)
			var tm := w.terrain
			var bog := 0
			var mud := 0
			for i in tm.bog.size():
				if tm.bog[i] >= TerrainMap.BOG_SOFT and tm.base[i] != TerrainMap.ROAD:
					bog += 1
				if tm.base[i] == TerrainMap.MUD:
					mud += 1
			var trees := 0
			var pines := 0
			for st in w.structures:
				if st.skind == StructureKind.TREE:
					trees += 1
					if (int(st.variant) & 15) in [2, 3]:
						pines += 1
			return {"biome": Biomes.of(w.settings), "bog": bog, "mud": mud, "trees": trees, "pines": pines, "peak": snappedf(tm.landform.peak, 0.1),
				"ponds": w.water.ponds.size(), "rivers": w.water.rivers.size(), "bogs": w.water.bogs.size(), "lowland": Atmosphere.is_lowland(w.settings)}
		"world":
			return {"t": w.time, "winner": w.winner, "seed": int(w.settings.get("seed", 0)), "scenario": String(w.settings.get("scenario", "")),
				"mission": String(w.settings.get("mission", "")), "soldiers": w.soldiers.size(), "vehicles": w.vehicles.size(),
				"structures": w.structures.size(), "squads": w.squads.size(), "supply": [w.rules.supply_total(0), w.rules.supply_total(1)],
				"view": w.view_team, "dark": w.dark, "mood": w.mood, "wet": w.fires.wet if w.fires else false, "flares": _flares(w),
				"mission_info": _plain(w.mission_info), "ai": _ai(w),
				"key_points": w.key_points.map(func(k: Dictionary) -> Dictionary: return {"kind": k.kind, "pos": _xz(k.pos)})}
		"squads":
			for sq: Variant in w.squads.values():
				if (team == -9 or sq.team == team) and (kind == "" or sq.kind == kind) and (ids.is_empty() or ids.has(sq.sid)):
					var alive: Array = sq.alive_members()
					out.append({"id": sq.sid, "kind": sq.kind, "name": sq.display_name(), "team": sq.team, "owner": sq.owner, "order": sq.order,
						"drill": sq.drill, "intent": w.delegation.kind_of_squad(sq.sid) if w.delegation else "", "cleared_houses": sq.cleared.keys(), "morale": roundi(sq.morale), "vet": sq.vet, "vet_xp": roundi(sq.vet_xp), "men": sq.members.size(), "alive": alive.size(),
						"pos": _xz(sq.centroid()) if not sq.members.is_empty() else (null as Variant)})
		"soldiers":
			for s in w.soldiers:
				if (team == -9 or s.team == team) and (kind == "" or s.utype == kind) and (ids.is_empty() or ids.has(s.eid)):
					out.append({"id": s.eid, "type": s.utype, "team": s.team, "squad": s.sid, "life": Soldier.Life.keys()[s.life],
						"hp": snappedf(s.hp, 0.1), "pos": _xz(s.position), "posture": Soldier.Post.keys()[s.posture], "task": s.task,
						"riding": s.riding.eid if is_instance_valid(s.riding) else 0, "stance": s.stance, "roe": s.roe,
						"yaw": snappedf(wrapf(s.rotation.y, -PI, PI), 0.001), "height": snappedf(s.position.y - w.ground_y(s.position), 0.01),
						"chute": s.chute >= 0.0, "ctl": s.ctl_peer, "mag": s.mag, "reserve": s.reserve, "frags": s.frags,
						"in_trench": w.in_trench(s.position), "seen_by": [s.visible_to_team(0), s.visible_to_team(1)], "supp": roundi(s.suppression), "cover": s.cover_mat if s.at_cover else -1})
		"vehicles":
			for v in w.vehicles:
				if (team == -9 or v.team == team) and (kind == "" or v.vkind == kind) and (ids.is_empty() or ids.has(v.eid)):
					out.append({"id": v.eid, "kind": v.vkind, "team": v.team, "owner": v.owner_peer, "hp": snappedf(v.hp, 0.1),
						"max_hp": v.max_hp, "pos": _xz(v.position), "yaw": snappedf(wrapf(v.rotation.y, -PI, PI), 0.001),
						"speed": snappedf(v.speed, 0.01), "vel": _xz(v.velocity), "passengers": v.passengers.size(),
						"roe": v.roe, "prio": v.prio, "smoke": v.smoke_left, "aps": v.aps_left, "cram": v.cram_left, "pax": _plain(v.pax), "target": v.target.eid if is_instance_valid(v.target) else 0,
						"piloted": v.pilot_peer if v.piloted else 0, "height": snappedf(v.position.y - w.ground_y(v.position), 0.01),
						"turret": snappedf(wrapf(v.rotation.y + v.turret_yaw, -PI, PI), 0.001)})
		"structures":
			for st in w.structures:
				if (team == -9 or st.team == team) and (st.skind == kind if kind != "" else not st.skind in SCENERY) and (ids.is_empty() or ids.has(st.eid)):
					out.append({"id": st.eid, "kind": st.skind, "team": st.team, "built": st.built, "progress": snappedf(st.progress, 0.01),
						"wrecked": st.wrecked, "hp": snappedf(st.hp, 0.1), "pos": _xz(st.position), "yaw": snappedf(st.yaw, 0.01),
						"variant": st.variant, "size": [snappedf(st.size.x, 0.01), snappedf(st.size.y, 0.01), snappedf(st.size.z, 0.01)],
						"rigged_by": st.charge_team if st.armed else -1})
		"decor":
			# (the scenery drawn on the map but not standing in it: lamps, zebras,
			# parking bays... as World.decor has them, narrowed by "kind")
			for e: Array in w.decor:
				if kind == "" or String(e[0]) == kind:
					out.append({"kind": String(e[0]), "pos": _xz(e[1]), "yaw": snappedf(float(e[2]), 0.01)})
		"adviser":
			# Play vs AI's adviser, as the player's screen has it (Adviser)
			return {"t": w.time, "adviser": w.adviser.state() if w.adviser else (null as Variant)}
		_:
			return {"ok": false, "error": "query what? world, squads, soldiers, vehicles, structures, decor or adviser"}
	return {"t": w.time, what: out}


func _xz(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.z, 0.01)]


## Something JSON can carry: vectors as arrays, objects left out.
func _plain(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[str(k)] = _plain(v[k])
		return out
	if v is Array:
		var out := []
		for x: Variant in v:
			out.append(_plain(x))
		return out
	if v is Vector3:
		return [v.x, v.y, v.z]
	if v is Vector2:
		return [v.x, v.y]
	if v is Object:
		return null
	return v


## A fingerprint of the simulation: every entity's place and state, every
## squad, the clock and the dice. Two runs from one seed must agree on it tick
## for tick; where they part is where something escaped the seed.
func _hash(w: World) -> String:
	var parts := PackedStringArray()
	parts.append("%.4f|%d|%d" % [w.time, w.next_eid, w.rng.state])
	var eids: Array = w.entities.keys()
	eids.sort()
	for eid: Variant in eids:
		var e: Entity = w.entities[eid]
		var s := "%d:%s:%d:%.3f,%.3f,%.3f:%.2f" % [eid, e.ekind(), e.team, e.position.x, e.position.y, e.position.z, e.hp]
		if e is Soldier:
			s += ":%d:%d" % [e.life, e.posture]
		elif e is Structure:
			s += ":%s:%.2f:%s" % [str(e.built), e.progress, str(e.wrecked)]
		parts.append(s)
	for sq: Variant in w.squads.values():
		parts.append("s%d:%d:%s:%.2f" % [sq.sid, sq.members.size(), sq.drill, sq.morale])
	return "\n".join(parts).md5_text()


func _reply(req: Dictionary, r: Dictionary) -> void:
	if not r.has("ok"):
		r["ok"] = true
	r["errors"] = TestRun.script_errors
	if req.has("id"):
		r["id"] = req.id
	if _peer:
		_peer.put_data((JSON.stringify(_plain(r)) + "\n").to_utf8_buffer())
