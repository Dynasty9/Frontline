class_name BotApi
extends Node
## The bot API: programs on this machine command sides of the battle over a
## local socket (--bot-api=PORT, with --bot-sides=0,1 naming the sides they
## command; docs/AI_BENCHMARK.md). It is the ordinary game: the battle runs
## at its own pace, as it does for players, and nothing waits for a program.
## A program that takes a second to look and think has lost that second of
## battle, as a player has.
##
## The wire: one JSON object a line each way. A request carries "cmd" (and
## "id", echoed in its reply); a reply carries "ok" and, when that's false,
## "error". A program first says who it is:
##   hello {side: 0 | 1 | "referee", token, name}
## and then, for its side (BotView has what each carries):
##   status                      the battle's state: loading, running or over, its time and winner
##   rules                       what the side can build, train, research and call in
##   observe                     the battle as the side sees it (its fog of war)
##   act {orders: [...]}         orders, given at once; a result for each
##   spot {kind, near, yaw, radius}   somewhere near that takes that building
##   score                       how the battle stands for the benchmark's ruling
## The referee (the benchmark's runner) may also ask "finish": the battle ends
## there, its report comes back and the game quits.
##
## FL_BOT_TOKENS ("0:SECRET,1:SECRET,referee:SECRET") makes each seat take
## only its own token, so one program can't command another's side; without
## it any program on this machine may take any seat (practice).
##
## What a program may ask is limited as a player's hands are: so many
## requests a second of battle, and orders at a commander's pace (a burst of
## ORDER_BURST, then ORDERS_PER_S a second of battle time).

## Requests a connection may make a second of battle; more wait their turn.
const REQUESTS_PER_S := 20.0
## Orders a side may give a second of battle time, and at most at once.
const ORDERS_PER_S := 10.0
const ORDER_BURST := 40.0

var main: Node
var _server := TCPServer.new()
var _conns: Array[Conn] = []
var _tokens := {}  # "0", "1", "referee" -> its token (none: any program may take any seat)
var _world: World = null
var _view: BotView = null
var _names := ["", ""]
## Per side: what its program asked and ordered (the runner's record of a battle).
var _counts := [{"requests": 0, "orders": 0, "refused": 0}, {"requests": 0, "orders": 0, "refused": 0}]


class Conn:
	var peer: StreamPeerTCP
	var inbuf := PackedByteArray()
	var queue: Array = []
	var seat := ""  # "", "0", "1" or "referee"
	var req_budget := REQUESTS_PER_S
	var req_ms := 0
	var orders := ORDER_BURST
	var orders_t := 0.0
	var quit_after_reply := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for part in OS.get_environment("FL_BOT_TOKENS").split(",", false):
		var kv := part.split(":", true, 1)
		if kv.size() == 2 and kv[0].strip_edges() in ["0", "1", "referee"]:
			_tokens[kv[0].strip_edges()] = kv[1].strip_edges()
	# (--bot-api on its own is any free port, as 0 is)
	var port := int(main.args.get("bot-api", "0"))
	if port == 1:
		port = 0
	var err := _server.listen(port, "127.0.0.1")
	if err != OK:
		push_error("BOTAPI can't listen on port %d (error %d)" % [port, err])
		return
	print("BOTAPI listening 127.0.0.1:%d" % _server.get_local_port())


func _process(_dt: float) -> void:
	if not _server.is_listening():
		return
	while _server.is_connection_available():
		var c := Conn.new()
		c.peer = _server.take_connection()
		c.peer.set_no_delay(true)
		c.req_ms = Time.get_ticks_msec()
		_conns.append(c)
	var w := _running()
	if w != _world:
		_world = w
		_view = BotView.new() if w else null
		if w:
			for t in 2:
				BotView.name_side(w, t, _names[t])
			if main.args.has("record-orders"):
				_log_orders(w)
	for c: Conn in _conns.duplicate():
		c.peer.poll()
		if c.peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_conns.erase(c)
			continue
		_read(c)
		# (counted in battle time once it runs, so a battle played faster than
		# the clock - --fixed-fps with --max-fps above it - gives a program the
		# same requests a second of battle)
		var now := roundi(w.time * 1000.0) if w else Time.get_ticks_msec()
		c.req_budget = minf(REQUESTS_PER_S, c.req_budget + maxi(0, now - c.req_ms) * REQUESTS_PER_S / 1000.0)
		c.req_ms = now
		while not c.queue.is_empty() and c.req_budget >= 1.0:
			c.req_budget -= 1.0
			var req: Dictionary = c.queue.pop_front()
			var r: Dictionary = _answer(c, req)
			if c.seat in ["0", "1"]:
				_counts[int(c.seat)].requests += 1
			if req.has("id"):
				r["id"] = req.id
			if not r.has("ok"):
				r["ok"] = true
			c.peer.put_data((JSON.stringify(r) + "\n").to_utf8_buffer())
			if c.quit_after_reply:
				c.peer.poll()
				_finish()
				return


## The battle, once it's running on this machine (null while it loads).
func _running() -> World:
	var w: World = main.world as World
	if w == null or not is_instance_valid(w) or not w.is_inside_tree() or not w.srv or w.building or not w.loaded:
		return null
	return w


func _read(c: Conn) -> void:
	var n := c.peer.get_available_bytes()
	if n <= 0:
		return
	var got: Array = c.peer.get_data(n)
	c.inbuf.append_array(got[1])
	if c.inbuf.size() > 1 << 20 and c.inbuf.find(10) < 0:
		c.inbuf.clear()  # (a line past a megabyte is nobody's request)
		c.queue.append({"bad": "a request over 1 MB"})
	var nl := c.inbuf.find(10)
	while nl >= 0:
		var line := c.inbuf.slice(0, nl).get_string_from_utf8().strip_edges()
		c.inbuf = c.inbuf.slice(nl + 1)
		if line != "":
			var req: Variant = JSON.parse_string(line)
			c.queue.append(req if req is Dictionary else {"bad": line.left(200)})
		nl = c.inbuf.find(10)


func _answer(c: Conn, req: Dictionary) -> Dictionary:
	if req.has("bad"):
		return {"ok": false, "error": "not a JSON object: %s" % req.bad}
	var cmd := String(req.get("cmd", ""))
	var w := _world
	match cmd:
		"hello":
			return _hello(c, req)
		"status":
			return _status(w)
	if c.seat == "":
		return {"ok": false, "error": "say hello first: {cmd: hello, side: 0 or 1, token, name}"}
	if cmd == "finish":
		if c.seat != "referee":
			return {"ok": false, "error": "only the referee ends a battle"}
		if w == null:
			return {"ok": false, "error": "the battle hasn't started"}
		c.quit_after_reply = true
		return {"score": BotView.score(w), "report": w.battle.summary(), "bots": _counts}
	if cmd == "score":
		return BotView.score(w) if w else {"ok": false, "error": "the battle hasn't started", "state": "loading"}
	if c.seat == "referee":
		return {"ok": false, "error": "the referee commands no side (status, score, finish)"}
	var team := int(c.seat)
	if cmd == "rules":
		return BotView.rules(team)
	if not cmd in ["observe", "act", "spot"]:
		return {"ok": false, "error": "unknown command: %s (hello, status, rules, observe, act, spot, score)" % cmd}
	if w == null:
		return {"ok": false, "error": "the battle hasn't started", "state": "loading"}
	match cmd:
		"observe":
			return _view.observe(w, team)
		"act":
			var orders: Variant = req.get("orders", [])
			if not orders is Array:
				return {"ok": false, "error": "orders is a list"}
			# a commander's pace: the orders a second of battle allows, then no more
			c.orders = minf(ORDER_BURST, c.orders + (w.time - c.orders_t) * ORDERS_PER_S)
			c.orders_t = w.time
			var take := mini((orders as Array).size(), int(c.orders))
			var res := BotView.act(w, team, (orders as Array).slice(0, take))
			c.orders -= take
			for i in range(take, (orders as Array).size()):
				res.append({"ok": false, "error": "too many orders: %d a second of battle, %d at once" % [int(ORDERS_PER_S), int(ORDER_BURST)]})
			_counts[team].orders += res.size()
			_counts[team].refused += res.filter(func(x: Dictionary) -> bool: return not x.ok).size()
			return {"t": snappedf(w.time, 0.1), "results": res}
		"spot":
			var near: Variant = BotView._v3(req.get("near"))
			if not near is Vector3:
				return {"ok": false, "error": "spot near [x, z]"}
			return {"pos": BotView.spot(w, team, String(req.get("kind", "")), near, float(req.get("yaw", 0.0)), clampf(float(req.get("radius", 40.0)), 3.0, 120.0))}
	return {"ok": false, "error": "unknown command: %s" % cmd}


func _hello(c: Conn, req: Dictionary) -> Dictionary:
	var seat := str(req.get("side", ""))
	if seat.is_valid_float():
		seat = str(int(float(seat)))
	if not seat in ["0", "1", "referee"]:
		return {"ok": false, "error": "side is 0, 1 or \"referee\""}
	var sides: Array = Net.settings.get("bot_sides", [])
	if seat != "referee" and not int(seat) in sides:
		return {"ok": false, "error": "side %s isn't commanded by a program in this battle (--bot-sides)" % seat}
	if _tokens.has(seat) and String(req.get("token", "")) != String(_tokens[seat]):
		return {"ok": false, "error": "wrong token for side %s" % seat}
	for o in _conns:
		if o != c and o.seat == seat:
			return {"ok": false, "error": "side %s is taken by another connection" % seat}
	c.seat = seat
	if seat != "referee":
		var t := int(seat)
		_names[t] = String(req.get("name", "")).left(60)
		if _world:
			BotView.name_side(_world, t, _names[t])
	var r := _status(_world)
	r["seat"] = seat
	if seat != "referee":
		r["team"] = int(seat)
		r["side"] = Defs.TEAM_NAMES[int(seat)]
	r["limits"] = {"requests_per_s": REQUESTS_PER_S, "orders_per_s": ORDERS_PER_S, "order_burst": ORDER_BURST}
	return r


func _status(w: World) -> Dictionary:
	if w == null:
		return {"state": "loading"}
	return {"state": "over" if w.winner >= 0 else "running", "t": snappedf(w.time, 0.1), "winner": w.winner,
		"seed": int(w.settings.get("seed", 0))}


## The referee has ended the battle: its report, then the game quits (the
## recording finishes as the world leaves).
## --record-orders=FILE: the battle as its settings and the bot sides' orders, one
## JSON line each, from which it plays again exactly (OrderFeed: --play-orders=FILE).
## A first line says how to set the battle up; then [tick, peer, order] per order.
func _log_orders(w: World) -> void:
	var path := String(main.args["record-orders"])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("BOTAPI can't write orders to " + path)
		return
	var setup := {}
	for k: String in main.args:
		if not k in ["bot-api", "record-orders", "record-replay", "quit-after"]:
			setup[k] = main.args[k]
	f.store_line(JSON.stringify({"frontline_orders": 1, "version": Updater.version, "args": setup, "names": _names}))
	f.flush()
	w.order_log = f


func _finish() -> void:
	var w := _world
	if w:
		print("FINAL ", w.debug_stats())
		print("REPORT ", w.battle.summary())
	_server.stop()
	TestRun.quit(get_tree())
