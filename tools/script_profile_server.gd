extends SceneTree
## A minimal Godot debugger for tools/script_profile.py. It waits for the game
## to connect, turns Godot's script profiler on for a window of wall-clock
## seconds (with calls into the engine timed apart from the script's own time),
## and writes every function's time, summed over the window's frames, as JSON.
## Not part of the game.
##   godot --headless --script tools/script_profile_server.gd -- OUT.json START_S STOP_S [PORT]
##
## It sums the per-frame rows rather than asking for the profiler's own total:
## that total drops the engine-call rows, which Godot clears every frame.

const MAX_FUNCS := 600  # the busiest functions each frame, by total time

var srv := TCPServer.new()
var peer: StreamPeerTCP
var t0 := 0.0
var on := false
var off := false
var done := false
var out_path := ""
var start_s := 0.0
var stop_s := 0.0
var sigs := {}  # signature id -> "path::line::name" (line 0: a call into the engine)
var funcs := {}  # signature id -> [calls, self s, total s, engine-call s, worst frame total s]
var frames := 0
var frame_s := 0.0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[0]
	start_s = float(args[1])
	stop_s = float(args[2])
	srv.listen(int(args[3]) if args.size() > 3 else 6007, "127.0.0.1")


func _process(_delta: float) -> bool:
	if done:
		return true
	if peer == null:
		if srv.is_connection_available():
			peer = srv.take_connection()
			t0 = Time.get_ticks_msec() / 1000.0
		return false
	peer.poll()
	var now := Time.get_ticks_msec() / 1000.0 - t0
	if not on and now > start_s:
		on = true
		_send("profiler:servers", [true, [MAX_FUNCS, true]])
	if on and not off and now > stop_s:
		off = true
		_send("profiler:servers", [false])
	while peer.get_available_bytes() >= 4:
		var size := peer.get_32()
		var got: Array = peer.get_data(size)
		var msg: Array = bytes_to_var(got[1])
		var data: Array = msg[2]
		match String(msg[0]):
			"servers:function_signature":
				sigs[int(data[1])] = String(data[0])
			"servers:profile_frame":
				_add_frame(data)
			"servers:profile_total":
				_write()
				return true
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_write()  # the game quit first: keep what was gathered
		return true
	return false


func _send(message: String, data: Array) -> void:
	var bytes := var_to_bytes([message, 1, data])  # 1: the game's main thread
	peer.put_32(bytes.size())
	peer.put_data(bytes)


## A frame is [frame, frame_time, process, physics, physics_frame, script_time,
## servers..., 5 x functions: sig, calls, self, total, engine calls].
func _add_frame(d: Array) -> void:
	frames += 1
	frame_s += float(d[1])
	var i := 7
	for s in int(d[6]):
		i += 2 + int(d[i + 1])
	var n: int = d[i] / 5
	i += 1
	for f in n:
		var k: int = d[i]
		var a: Array = funcs.get(k, [0, 0.0, 0.0, 0.0, 0.0])
		a[0] += int(d[i + 1])
		a[1] += float(d[i + 2])
		a[2] += float(d[i + 3])
		a[3] += float(d[i + 4])
		a[4] = maxf(a[4], float(d[i + 3]))
		funcs[k] = a
		i += 5


func _write() -> void:
	done = true
	var rows := []
	for k: int in funcs:
		var a: Array = funcs[k]
		rows.append({"sig": sigs.get(k, "?"), "calls": a[0], "self": a[1], "total": a[2], "engine": a[3], "worst_frame": a[4]})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames": frames, "frame_s": frame_s, "window_s": stop_s - start_s, "funcs": rows}))
	f.close()
