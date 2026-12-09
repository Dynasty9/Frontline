class_name RelayDoor
extends RefCounted
## (the host's game) The public side of a hosted battle whose simulation runs
## in a process of its own (RelayPeer): the port players join on, its packets
## passed to and from the simulation over a loopback TCP line. It runs on a
## thread of its own, so a slow frame in the host's game (loading a map, a
## hitch) never delays the battle's traffic or lets a player's link time out.
##
## The host's own game joins through the same port, on loopback, like
## everyone else.

var pub: ENetMultiplayerPeer = null
var port := 0
var _line := StreamPeerTCP.new()
var _thread: Thread = null
var _run := false
var _lock := Mutex.new()
var _punches: Array = []  # [ip, port, bytes]: sent from the public socket (Online's hole punching)
var _buf := PackedByteArray()
var _out := PackedByteArray()
var _known := {}  # (the door's thread) the players connected now, by id
## Bytes passed each way, for the console (`net`).
var bytes_in := 0
var bytes_out := 0


## Takes the public port. Before open(): fails as hosting does when it's taken.
func bind(p: int, max_players: int) -> Error:
	pub = ENetMultiplayerPeer.new()
	var err := pub.create_server(p, max_players)
	if err != OK:
		pub = null
		return err
	port = p
	return OK


## Connects to the simulation's line and starts passing traffic.
func open(tunnel_port: int) -> Error:
	var err := _line.connect_to_host("127.0.0.1", tunnel_port)
	if err != OK:
		return err
	var t0 := Time.get_ticks_msec()
	while _line.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_msec() - t0 < 5000:
		_line.poll()
		OS.delay_msec(5)
	if _line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return ERR_CANT_CONNECT
	_line.set_no_delay(true)
	pub.peer_connected.connect(_on_connected)
	pub.peer_disconnected.connect(func(id: int) -> void:
		_known.erase(id)
		_frame(RelayPeer.GONE, id))
	_run = true
	_thread = Thread.new()
	_thread.start(_loop)
	return OK


## (the door's thread) Someone came in: the battle is told, and they get the
## long timeout every host gives its players (Net._long_timeout), as laying
## out a big battlefield can keep their game from answering for minutes. The
## host's own game is one of them: on the ordinary 30 s it was dropped while
## it built the battlefield's models, and came back to a battle without it.
func _on_connected(id: int) -> void:
	_known[id] = true
	var pp := pub.get_peer(id)
	if pp != null:
		pp.set_timeout(64, 300000, 600000)
	_frame(RelayPeer.CONNECT, id)


func is_open() -> bool:
	return _run


## (Online) A hole-punching packet, sent from the public port.
func punch(ip: String, p: int, data: PackedByteArray) -> void:
	_lock.lock()
	_punches.append([ip, p, data])
	_lock.unlock()


func close() -> void:
	_run = false
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if pub != null:
		if pub.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			pub.close()
		pub = null
	_line.disconnect_from_host()


func _frame(kind: int, id: int) -> void:
	var f := PackedByteArray()
	f.resize(9)
	f.encode_u32(0, 5)
	f[4] = kind
	f.encode_s32(5, id)
	_out.append_array(f)


func _loop() -> void:
	while _run:
		var busy := _pump()
		if not busy:
			OS.delay_usec(1000)


## One pass both ways; whether anything moved.
func _pump() -> bool:
	var busy := false
	_lock.lock()
	var shots := _punches
	_punches = []
	_lock.unlock()
	for s: Array in shots:
		pub.host.socket_send(String(s[0]), int(s[1]), s[2])
	pub.poll()
	while pub.get_available_packet_count() > 0:
		var from := pub.get_packet_peer()
		var ch := pub.get_packet_channel()
		var mode := pub.get_packet_mode()
		var data := pub.get_packet()
		var head := PackedByteArray()
		head.resize(11)
		head.encode_u32(0, 7 + data.size())
		head[4] = RelayPeer.PACKET
		head.encode_s32(5, from)
		head[9] = ch
		head[10] = mode
		_out.append_array(head)
		_out.append_array(data)
		bytes_in += data.size()
		busy = true
	_line.poll()
	if _line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		# the simulation is gone: so is the battle, for everyone in it
		pub.close()
		_run = false
		return false
	if not _out.is_empty():
		# (never waiting on the line: see RelayPeer._flush)
		var put: Array = _line.put_partial_data(_out)
		var sent := int(put[1]) if int(put[0]) == OK else 0
		if sent >= _out.size():
			_out = PackedByteArray()
		elif sent > 0:
			_out = _out.slice(sent)
			busy = true
	var n := _line.get_available_bytes()
	if n > 0:
		var got: Array = _line.get_partial_data(n)
		if int(got[0]) == OK:
			_buf.append_array(got[1])
		busy = true
	var at := 0
	while _buf.size() - at >= 4:
		var size := _buf.decode_u32(at)
		if _buf.size() - at - 4 < size:
			break
		var kind := _buf[at + 4]
		var id := _buf.decode_s32(at + 5)
		if kind == RelayPeer.PACKET and (id <= 0 or _known.has(id)):
			var data := _buf.slice(at + 11, at + 4 + size)
			pub.set_transfer_channel(_buf[at + 9])
			pub.set_transfer_mode(_buf[at + 10])
			pub.set_target_peer(id)
			pub.put_packet(data)
			bytes_out += data.size()
		elif kind == RelayPeer.CUT and _known.has(id):
			pub.disconnect_peer(id, _buf[at + 9] == 1)
		at += 4 + size
	if at > 0:
		_buf = _buf.slice(at)
	return busy
