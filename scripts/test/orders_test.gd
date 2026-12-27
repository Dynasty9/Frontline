extends Node
## --orders-test (with --local-server --team=0 --record-replay=FOLDER): plays a
## single-player battle as a person would, from the player's own copy of the
## game, so that everything a player can put into a battle reaches its
## simulation the way it does in play: orders to squads (positions with all
## their digits), pings an AI ally answers, a vehicle flown by hand, the battle
## sped up and slowed down, and the player's connection dropped and taken up
## again. The simulation keeps the battle's orders beside its recording
## (BattleOrders); tests/replay-orders*.test.mjs then plays the battle again
## from them (--play-orders, --check-replay) and expects it the same at every
## checkpoint.
##   ORDERS TEST gave=N walked=W flew=F pings=P reconnected=yes|no

var main: Node
var gave := 0
var flew := 0
var walked := 0
var pings := 0
var reconnected := false
var _flying: Node


func _ready() -> void:
	_run()


func _world() -> Node:
	var w: Node = main.get("world")
	return w if w != null and is_instance_valid(w) and (w.srv and not w.building or not w.srv and not w.client_loading()) else null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _run() -> void:
	var deadline := Time.get_ticks_msec() + 180000
	while _world() == null or (_world().get("soldiers") as Array).is_empty():
		if Time.get_ticks_msec() > deadline:
			print("ORDERS TEST no battle")
			TestRun.fail()
			TestRun.quit(get_tree())
			return
		await _wait(0.2)
	await _wait(1.0)
	var step := 0
	for turn: int in 6:
		var tw := _world()
		if tw == null:
			break
		var hosting: bool = tw.srv
		_orders(tw, step)
		step += 1
		if turn == 1:
			tw.coop.ping("attack", _own_centroid(tw) + Vector3(31.337, 0, -47.123))
			pings += 1
		if turn == 2 and not hosting:
			LocalServer.set_speed(2.0)
		if turn == 2 and hosting:
			Engine.time_scale = 2.0
		if turn == 3:
			if hosting:
				Engine.time_scale = 1.0
			else:
				LocalServer.set_speed(1.0)
				_fly(tw)
		if turn == 0 and not hosting:
			_hands(tw)
		await _wait(3.0)
	var w := _world()
	if w and w.srv:
		# (the battle's own host: nobody to drop out)
		print("ORDERS TEST gave=%d walked=%d flew=%d pings=%d reconnected=%s" % [gave, walked, flew, pings, "host"])
		TestRun.quit(get_tree())
		return
	if w:
		w.send_cmd({"t": "unpilot"})
	# the connection drops and is taken up again: his forces are his again
	var old_pid: int = LocalServer.pid
	multiplayer.multiplayer_peer.close()
	Net._on_server_disconnected()
	deadline = Time.get_ticks_msec() + 30000
	await _wait(1.0)
	while _world() == null and Time.get_ticks_msec() < deadline:
		await _wait(0.2)
	reconnected = _world() != null and LocalServer.pid == old_pid
	await _wait(1.0)
	w = _world()
	if w:
		_orders(w, step)
	await _wait(4.0)
	print("ORDERS TEST gave=%d walked=%d flew=%d pings=%d reconnected=%s" % [gave, walked, flew, pings, "yes" if reconnected else "no"])
	TestRun.quit(get_tree())


func _own_centroid(w: Node) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for s: Node3D in w.soldiers:
		if s.get("team") == 0:
			c += s.position
			n += 1
	return c / maxf(1.0, n)


## Each of his squads somewhere a little different, at positions no round
## number reaches (a hair off would be a different battle a minute later).
func _orders(w: Node, step: int) -> void:
	var ids: Array = []
	for s: Node in w.soldiers:
		if s.get("team") == 0 and s.get("owner_peer") == w.local_peer and not int(s.get("sid")) in ids:
			ids.append(int(s.get("sid")))
	for i in mini(4, ids.size()):
		var sq := int(ids[i])
		var at := _own_centroid(w) + Vector3(sin(step * 1.7 + i) * 23.456789, 0, cos(step * 0.9 + i) * 17.0 / 3.0)
		w.send_cmd({"t": "move" if (step + i) % 2 == 0 else "assault", "squads": [sq], "pos": at, "face": Vector3(1, 0, 1.0 / 3.0).normalized(), "mode": 1})
		gave += 1


## His commander dropped onto the field, in his own hands: walked about.
## (A player's copy without a window draws no commander's view, so it sends
## his hands' ticks itself, as the view would: Pilot._rpc_input.)
func _hands(w: Node) -> void:
	w.send_cmd({"t": "drop", "pos": _own_centroid(w) + Vector3(-6.5, 0, 4.75)})
	var me: Node3D = null
	var t := 0.0
	while t < 14.0 and _world() != null:
		if me == null:
			for s: Node3D in w.soldiers:
				if int(s.get("ctl_peer")) == w.local_peer:
					me = s
		if me != null:
			_send(w, int(me.get("eid")), 0.6, sin(t) * 0.5, t * 0.21)
			walked += 1
		await get_tree().physics_frame
		t += 1.0 / 30.0
	_commander = me


## Takes the controls of a vehicle of his side, put down beside his commander
## for it (god mode's orders are orders too), and drives it about.
func _fly(w: Node) -> void:
	var by: Vector3 = _commander.position if _commander != null and is_instance_valid(_commander) else _own_centroid(w)
	w.send_cmd({"t": "god_place", "what": "vehicle", "key": "tank", "pos": by + Vector3(4.5, 0, 1.25), "yaw": 0.4, "side": 0})
	await _wait(1.5)
	var near := INF
	for v: Node3D in w.vehicles:
		if v.get("team") == 0 and not v.get("gone") and v.position.distance_to(by) < near:
			near = v.position.distance_to(by)
			_flying = v
	if _flying == null:
		return
	w.send_cmd({"t": "pilot", "vehicle": int(_flying.get("eid"))})
	await _wait(0.5)
	var t := 0.0
	while is_instance_valid(_flying) and t < 6.0 and _world() != null:
		_send(w, int(_flying.get("eid")), 0.8, sin(t * 1.3) * 0.7, t * 0.37)
		flew += 1
		await get_tree().physics_frame
		t += 1.0 / 30.0


var _seq := 0
var _commander: Node3D


func _send(w: Node, eid: int, throttle: float, steer: float, aim: float) -> void:
	_seq = (_seq + 1) & 0xFFFF
	var inp := PilotInput.new()
	inp.seq = _seq
	inp.throttle = throttle
	inp.steer = steer
	inp.strafe = steer
	inp.aim_yaw = aim
	inp.snap()
	var b := StreamPeerBuffer.new()
	inp.write(b)
	w.pilot._rpc_input.rpc_id(1, eid, b.data_array)
