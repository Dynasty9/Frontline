class_name RelayPeer
extends MultiplayerPeerExtension
## A hosted battle's simulation, in a process of its own (LocalServer.relay):
## the host's game keeps the public port, the router punching and the
## matchmaker listing, and passes every player's packets through to here over
## one loopback TCP line (RelayDoor). To the simulation's Net and
## SceneMultiplayer this is a server like any other: peer 1, with each player
## the peer id the host's port gave them.
##
## The line carries frames: a u32 length, then a byte saying what it is.
##   from the door: CONNECT id, GONE id, PACKET from channel mode bytes
##   to the door:   PACKET target channel mode bytes, CUT id force

enum { CONNECT = 1, GONE = 2, PACKET = 3, CUT = 4 }

## The host's game is gone (the line to it closed): the battle has no-one left.
signal line_lost

var _server := TCPServer.new()
var _line: StreamPeerTCP = null
var _buf := PackedByteArray()
var _out := PackedByteArray()  # written as the line takes it (see _flush)
var _in: Array = []  # [from, channel, mode, bytes]
var _peers := {}
var _target := 0
var _channel := 0
var _mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var _refuse := false
var _status := MultiplayerPeer.CONNECTION_CONNECTED


## Listens for the door on loopback; returns the port (0 if it couldn't).
func listen() -> int:
	for i in 32:
		var port := 30000 + randi() % 20000
		if _server.listen(port, "127.0.0.1") == OK:
			return port
	return 0


func _get_unique_id() -> int:
	return 1


func _is_server() -> bool:
	return true


func _is_server_relay_supported() -> bool:
	return true


func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status


func _set_target_peer(peer: int) -> void:
	_target = peer


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable


func _is_refusing_new_connections() -> bool:
	return _refuse


func _get_max_packet_size() -> int:
	return 1 << 24


func _get_available_packet_count() -> int:
	return _in.size()


func _get_packet_peer() -> int:
	return int(_in[0][0]) if not _in.is_empty() else 0


func _get_packet_channel() -> int:
	return int(_in[0][1]) if not _in.is_empty() else 0


func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return int(_in[0][2]) as MultiplayerPeer.TransferMode if not _in.is_empty() else MultiplayerPeer.TRANSFER_MODE_RELIABLE


func _get_packet_script() -> PackedByteArray:
	if _in.is_empty():
		return PackedByteArray()
	return _in.pop_front()[3]


func _put_packet_script(data: PackedByteArray) -> Error:
	if _line == null:
		return ERR_UNCONFIGURED
	var head := PackedByteArray()
	head.resize(11)
	head.encode_u32(0, 7 + data.size())
	head[4] = PACKET
	head.encode_s32(5, _target)
	head[9] = _channel
	head[10] = _mode
	_out.append_array(head)
	_out.append_array(data)
	_flush()
	return OK


## As much of what's waiting as the line takes now, never waiting on it. A
## blocking write could wait for ever: the door writes to us on the same line
## and stops reading while it waits for us to read, and we'd stopped reading
## to write (a big battlefield sent while a joining game talks). Windows'
## small socket buffers met that every time, the host's game left without its
## battlefield until its connection timed out five minutes later.
func _flush() -> void:
	if _out.is_empty() or _line == null:
		return
	var put: Array = _line.put_partial_data(_out)
	var sent := int(put[1]) if int(put[0]) == OK else 0
	if sent >= _out.size():
		_out = PackedByteArray()
	elif sent > 0:
		_out = _out.slice(sent)


func _disconnect_peer(peer: int, force: bool) -> void:
	if _line != null:
		var f := PackedByteArray()
		f.resize(10)
		f.encode_u32(0, 6)
		f[4] = CUT
		f.encode_s32(5, peer)
		f[9] = 1 if force else 0
		_out.append_array(f)
		_flush()
	if force and _peers.erase(peer):
		peer_disconnected.emit(peer)


func _close() -> void:
	for p: int in _peers.keys():
		peer_disconnected.emit(p)
	_peers.clear()
	if _line != null:
		_line.disconnect_from_host()
	_line = null
	_server.stop()
	_status = MultiplayerPeer.CONNECTION_DISCONNECTED


func _poll() -> void:
	if _line == null:
		if _server.is_connection_available():
			_line = _server.take_connection()
			_line.set_no_delay(true)
		return
	_line.poll()
	if _line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		# the host's game is gone: so is everyone it let in
		for p: int in _peers.keys():
			peer_disconnected.emit(p)
		_peers.clear()
		_line = null
		_out = PackedByteArray()
		line_lost.emit()
		return
	_flush()
	var n := _line.get_available_bytes()
	if n > 0:
		var got: Array = _line.get_partial_data(n)
		if int(got[0]) == OK:
			_buf.append_array(got[1])
	var at := 0
	while _buf.size() - at >= 4:
		var size := _buf.decode_u32(at)
		if _buf.size() - at - 4 < size:
			break
		var kind := _buf[at + 4]
		var id := _buf.decode_s32(at + 5)
		match kind:
			CONNECT:
				if not _peers.has(id):
					_peers[id] = true
					peer_connected.emit(id)
			GONE:
				if _peers.erase(id):
					peer_disconnected.emit(id)
			PACKET:
				if _peers.has(id):
					_in.append([id, _buf[at + 9], _buf[at + 10], _buf.slice(at + 11, at + 4 + size)])
		at += 4 + size
	if at > 0:
		_buf = _buf.slice(at)
