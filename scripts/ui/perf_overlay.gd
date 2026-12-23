extends CanvasLayer
## Performance overlay. F3 cycles: off -> FPS -> compact -> full breakdown.
## The numbers come from PerfProbe, which measures every frame.
##
## It also carries the line to the host (NetWatch): the ping beside the frame
## rate (Settings "ping"), and, whatever the settings, a lag warning while the
## battle lags and a notice while the host isn't responding.

const GRAPH_N := 240
## The panel's height at each level (the HUD keeps its notifications clear of it).
const PANEL_H := [0.0, 0.0, 184.0, 590.0]
## The panel's width at each level.
const PANEL_W := [0.0, 0.0, 330.0, 560.0]

var probe: PerfProbe
var canvas: Control
var _graph := PackedVector2Array()
var _graph_col := PackedColorArray()
var net := NetWatch.new()
var _net_ms := 0
var _net_debug := OS.has_environment("FL_DEBUG_NET_WATCH")  # print the line's state once a second
var _net_said := 0
## (to see the notice) FL_NET_HUSH=A,B: from A s into the battle until B, take
## nothing the host sends as having come, as if it had gone quiet.
var _hush := Vector2(-1, -1)
var _hush_snaps := -1
## Whether there is a screen to draw on. A process with no window (the one a
## solo battle's simulation runs in, a headless client) still watches the line
## to the host, but laying out and drawing the frame rate there cost it 45 to
## 130 us a frame for nobody to see.
var drawn := DisplayServer.get_name() != "headless"


func _ready() -> void:
	layer = 100
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_overlay)
	add_child(canvas)
	_graph.resize(GRAPH_N)
	_graph_col.resize(GRAPH_N)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var hush := OS.get_environment("FL_NET_HUSH").split(",")
	if hush.size() == 2:
		_hush = Vector2(float(hush[0]), float(hush[1]))


func _input(ev: InputEvent) -> void:
	# (F3 unless rebound; anywhere, the menus included)
	if ev is InputEventKey and ev.pressed and not ev.echo and not Keys.capturing and Keys.is_event(ev, "perf"):
		Settings.set_v("perf", (int(Settings.get_v("perf")) + 1) % 4)


## The battle (World), if one's running: untyped, since this overlay is up from
## the first frame, before the game's classes have compiled (GameScripts).
func _world() -> Node3D:
	return probe.world()


func _process(_dt: float) -> void:
	_watch_net()
	if not drawn:
		canvas.visible = false
		return
	var lvl := int(Settings.get_v("perf"))
	var net_up := net.mode != NetWatch.Mode.NONE and (bool(Settings.get_v("ping")) or net.not_responding or net.restored_s > 0.0 or net.quality() != NetWatch.Quality.GOOD)
	canvas.visible = lvl > 0 or net_up
	if canvas.visible:
		canvas.queue_redraw()


## The line to the battle's host, read once a frame (after the frame's poll
## has taken in what came).
func _watch_net() -> void:
	var now := Time.get_ticks_msec()
	# (real time: the frame's delta runs at the battle's speed)
	var dt := float(now - _net_ms) / 1000.0 if _net_ms > 0 else 0.0
	_net_ms = now
	var w := _world()
	if w == null or not bool(w.get("loaded")) or bool((w.get("settings") as Dictionary).get("replay", false)):
		net.reset()
		return
	var mp := multiplayer.multiplayer_peer
	var enet := mp as ENetMultiplayerPeer
	if bool(w.get("srv")):
		# (an offline peer is a battle nobody else is in: nothing to watch)
		if enet != null:
			net.host_frame(float(w.get("tick_ms")))
		else:
			net.reset()
		return
	if enet == null or enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or enet.host == null:
		net.reset()
		return
	var pp := enet.get_peer(1)
	if pp == null:
		net.reset()
		return
	var heard := enet.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS) > 0.0
	var snaps := int(w.get("snaps_in"))
	var battle_s := float(w.get("_snapshot_time"))
	if (_hush.x >= 0.0 and battle_s >= _hush.x) or _hush_snaps >= 0:
		if _hush_snaps < 0:
			_hush_snaps = snaps
			_hush.y = float(now) / 1000.0 + (_hush.y - _hush.x)  # (from here, in real time)
		if float(now) < _hush.y * 1000.0:
			heard = false
			snaps = _hush_snaps
		else:
			_hush = Vector2(-1, -1)
			_hush_snaps = -1
	var mode := NetWatch.Mode.LOCAL if LocalServer.connected else NetWatch.Mode.REMOTE
	net.frame(mode, now, heard, snaps, battle_s, Engine.time_scale,
		int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)), int(pp.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)),
		pp.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / ENetPacketPeer.PACKET_LOSS_SCALE, dt)
	if _net_debug and now - _net_said >= 1000:
		_net_said = now
		print("NETWATCH ping=%d jitter=%d loss=%.1f%% rate=%.2f gap=%.0f silent=%.1f not_responding=%s quality=%d lag='%s'" % [net.ping_ms, net.jitter_ms,
			net.loss_pct, net.sim_rate, net.gap_ms, net.silent_s, net.not_responding, net.quality(), net.lag_text()])


func _font() -> Font:
	return ThemeDB.fallback_font


func _text(p: Vector2, s: String, col := Color(1, 1, 1, 0.92), size := 13) -> void:
	canvas.draw_string_outline(_font(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.7))
	canvas.draw_string(_font(), p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _fps_col(fps: float) -> Color:
	if fps >= 55.0:
		return Color(0.55, 1.0, 0.55)
	if fps >= 30.0:
		return Color(1.0, 0.85, 0.4)
	return Color(1.0, 0.45, 0.4)


func _draw_overlay() -> void:
	var lvl := int(Settings.get_v("perf"))
	var vs := canvas.size
	var fps := Engine.get_frames_per_second()
	var ft := 1000.0 / maxf(1.0, fps)
	# (the line to the host goes left of the frame rate, or of the panel)
	var right := vs.x - 14.0
	if lvl == 1:
		var s := "%d FPS  %.1f ms" % [fps, ft]
		var w2 := _font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_text(Vector2(vs.x - w2 - 14, 22), s, _fps_col(fps), 14)
		right = vs.x - w2 - 14.0 - 18.0
	elif lvl >= 2:
		right = vs.x - PANEL_W[lvl] - 10.0 - 14.0
	_draw_net(right, vs)
	if lvl < 2:
		return
	var pw: float = PANEL_W[lvl]
	var x := vs.x - pw
	var y := 40.0
	var panel_h: float = PANEL_H[lvl]
	canvas.draw_rect(Rect2(x - 10, y - 18, pw, panel_h), Color(0.02, 0.03, 0.02, 0.8))
	canvas.draw_rect(Rect2(x - 10, y - 18, pw, panel_h), Color(0.5, 0.55, 0.4, 0.5), false, 1.0)
	y = _draw_frame(x, y, fps, ft)
	if lvl == 2:
		return
	_text(Vector2(x, y), "video memory %.0f MB   static %.0f MB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0], Color(0.85, 0.85, 0.8), 12)
	y += 16
	_text(Vector2(x, y), "nodes %d   physics bodies %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)], Color(0.85, 0.85, 0.8), 12)
	y += 22
	y = _draw_graph(x, y)
	var w := _world()
	if w == null:
		_text(Vector2(x, y), "(no battle running)", Color(0.7, 0.7, 0.65), 12)
		return
	_draw_battle(w, x, y)


## The frame rate, where the frame's time goes (a bar and its key) and what
## the renderer drew. Returns the y below it.
func _draw_frame(x: float, y: float, fps: float, ft: float) -> float:
	_text(Vector2(x, y), "%d FPS   %.2f ms" % [fps, ft], _fps_col(fps), 18)
	y += 18
	_text(Vector2(x, y), "min %d  max %d  1%% low %d" % [probe.fps_min, probe.fps_max, probe.low1], Color(0.8, 0.8, 0.75), 12)
	y += 20
	var view_ms := probe.view_ms
	var sim_ms := probe.sim_ms
	var cpu_ms := probe.cpu_ms
	var gpu_ms := probe.gpu_ms
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var objs := Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	# frame breakdown bar
	var other := maxf(0.0, ft - sim_ms - view_ms - cpu_ms)
	var parts := [["game logic (simulation)", sim_ms, Color(1.0, 0.75, 0.35)], ["game view scripts", view_ms, Color(0.4, 0.75, 1.0)],
		["render CPU", cpu_ms, Color(0.75, 0.55, 1.0)], ["engine / sync / idle", other, Color(0.45, 0.45, 0.45)]]
	var total := 0.0
	for pt: Variant in parts:
		total += float(pt[1])
	var bw := 310.0
	var bx := x
	var factor := bw / maxf(maxf(total, ft), 16.7)
	for pt: Variant in parts:
		var w2: float = float(pt[1]) * factor
		canvas.draw_rect(Rect2(bx, y, w2, 10), pt[2])
		bx += w2
	canvas.draw_line(Vector2(x + 16.7 * factor, y - 2), Vector2(x + 16.7 * factor, y + 12), Color(1, 1, 1, 0.6), 1.0)
	# GPU runs alongside the CPU: separate bar on the same scale
	canvas.draw_rect(Rect2(x, y + 13, gpu_ms * factor, 6), Color(0.45, 1.0, 0.6))
	y += 36
	for pt: Variant in parts:
		canvas.draw_rect(Rect2(x, y - 9, 9, 9), pt[2])
		_text(Vector2(x + 14, y), "%s  %.2f ms" % [pt[0], pt[1]], Color(0.9, 0.9, 0.85), 12)
		y += 16
	canvas.draw_rect(Rect2(x, y - 9, 9, 9), Color(0.45, 1.0, 0.6))
	_text(Vector2(x + 14, y), "GPU  %.2f ms  (%s-bound)" % [gpu_ms, "GPU" if gpu_ms > ft - other * 0.5 and gpu_ms > sim_ms + view_ms + cpu_ms else "CPU"], Color(0.9, 0.9, 0.85), 12)
	y += 16
	_text(Vector2(x, y), "draw calls %d   objects %d   tris %.0fk" % [draws, objs, prims / 1000.0], Color(0.85, 0.85, 0.8), 12)
	return y + 16


## The frame-time graph of the last GRAPH_N frames. Returns the y below it.
func _draw_graph(x: float, y: float) -> float:
	var gh := 70.0
	canvas.draw_rect(Rect2(x, y, 310, gh), Color(0, 0, 0, 0.35))
	var gmax := 40.0
	for ref: float in [16.7, 33.3]:
		var ry: float = y + gh - ref / gmax * gh
		canvas.draw_line(Vector2(x, ry), Vector2(x + 310, ry), Color(1, 1, 1, 0.18), 1.0)
		_text(Vector2(x + 312 - 40, ry - 2), "%.0f ms" % ref, Color(1, 1, 1, 0.4), 10)
	# (one polyline: a draw call per segment cost more than the rest of the overlay)
	for i in GRAPH_N:
		var v: float = probe.at(probe.f_ms, GRAPH_N - 1 - i)
		_graph[i] = Vector2(x + float(i) / (GRAPH_N - 1) * 310.0, y + gh - clampf(v / gmax, 0.0, 1.0) * gh)
		_graph_col[i] = _fps_col(1000.0 / maxf(0.01, v))
	canvas.draw_polyline_colors(_graph, _graph_col, 1.2)
	return y + gh + 18


## The battle's own costs: the host's simulation and the view scripts side by
## side, then what's in the battle.
func _draw_battle(w: Node3D, x: float, y: float) -> void:
	var y1 := y
	if w.srv:
		_text(Vector2(x, y), "SIMULATION (host) ms per tick", Color(1.0, 0.85, 0.5), 12)
		y1 = _ms_rows(x, y + 16, w.prof, 40.0, 100.0, Color(1.0, 0.75, 0.35, 0.8))[0]
	var vx := x + 275.0
	_text(Vector2(vx, y), "VIEW scripts ms per frame", Color(0.55, 0.85, 1.0), 12)
	var view: Array = _ms_rows(vx, y + 16, probe.view_avg, 25.0, 110.0, Color(0.45, 0.75, 1.0, 0.8))
	y = view[0]
	_text(Vector2(vx, y), "sum", Color(0.7, 0.8, 0.9), 12)
	_text(Vector2(vx + 105, y), "%.2f" % view[1], Color(1, 1, 1, 0.9), 12)
	y = maxf(y + 15, y1) + 6
	var alive := 0
	for s: Variant in w.soldiers:
		if s.life == s.Life.ALIVE:
			alive += 1
	_text(Vector2(x, y), "entities %d  (soldiers %d alive / %d, vehicles %d, structures %d, projectiles %d)" % [w.entities.size(), alive, w.soldiers.size(), w.vehicles.size(), w.structures.size(), w.projectiles.size()], Color(0.85, 0.85, 0.8), 11)
	y += 15
	if w.fx:
		_text(Vector2(x, y), "effects: %s" % w.fx.stats_text(), Color(0.85, 0.85, 0.8), 11)
		y += 15
	_text(Vector2(x, y), "network: out %.1f KB/s  in %.1f KB/s  peers %d" % [w.net_out_bps / 1024.0, w.net_in_bps / 1024.0, w.ready_peers.size()], Color(0.85, 0.85, 0.8), 11)
	y += 15
	_text(Vector2(x, y), "time scale %.2fx" % Engine.time_scale, Color(0.85, 0.85, 0.8), 11)


## One row per timing, costliest first: its name, its ms and a bar (ms * px_per_ms
## px, at most cap). Returns [the y below the rows, the rows' sum].
func _ms_rows(x: float, y: float, ms_by: Dictionary, px_per_ms: float, cap: float, bar: Color) -> Array:
	var keys: Array = ms_by.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(ms_by[a]) > float(ms_by[b]))
	var sum := 0.0
	for k: Variant in keys:
		var ms: float = ms_by[k]
		sum += ms
		canvas.draw_rect(Rect2(x + 150, y - 9, minf(cap, ms * px_per_ms), 8), bar)
		_text(Vector2(x, y), "%s" % k, Color(0.85, 0.85, 0.8), 12)
		_text(Vector2(x + 105, y), "%.2f" % ms, Color(1, 1, 1, 0.9), 12)
		y += 15
	return [y, sum]


func _net_col(q: NetWatch.Quality) -> Color:
	match q:
		NetWatch.Quality.GOOD:
			return UiKit.GOOD
		NetWatch.Quality.FAIR:
			return UiKit.WARN
	return UiKit.BAD


## The ping (if asked for) and the lag warning on the top line, right-aligned
## at `right`; the notice that the host isn't responding (or is again) across
## the top of the screen.
func _draw_net(right: float, vs: Vector2) -> void:
	if net.mode == NetWatch.Mode.NONE:
		return
	var q := net.quality()
	var x := right
	if bool(Settings.get_v("ping")):
		var p := net.ping_text()
		var pw := UiKit.mono_w(p, 13)
		x -= pw
		UiKit.mono_at(canvas, Vector2(x, 22), p, 13, _net_col(q))
		x -= 6.0 + 4 * 4.0
		_bars(Vector2(x, 22), q)
		x -= 18.0
	var lag := net.lag_text()
	if lag != "":
		var lw := UiKit.caps_w(lag, 12)
		x -= lw
		UiKit.caps_at(canvas, Vector2(x, 22), lag, 12, _net_col(q))
	if net.not_responding:
		var who := "SIMULATION NOT RESPONDING" if net.mode == NetWatch.Mode.LOCAL else "HOST NOT RESPONDING"
		var sub := "No word for %d s. The battle carries on as soon as it answers." % floori(net.silent_s)
		_notice(vs, who, sub, UiKit.BAD, 1.0)
	elif net.restored_s > 0.0:
		var back := "SIMULATION RESPONDING AGAIN" if net.mode == NetWatch.Mode.LOCAL else "CONNECTION RESTORED"
		_notice(vs, back, "After %d s without a word." % floori(net.was_silent_s), UiKit.GOOD, clampf(net.restored_s / 0.6, 0.0, 1.0))


## Four signal bars, lit by how the line is doing, ending at p.x.
func _bars(p: Vector2, q: NetWatch.Quality) -> void:
	var lit := 4 if q == NetWatch.Quality.GOOD else (2 if q == NetWatch.Quality.FAIR else 1)
	var col := _net_col(q)
	for i in 4:
		var h := 4.0 + 3.0 * i
		var r := Rect2(p.x + i * 4.0, p.y - h, 3.0, h)
		canvas.draw_rect(r, col if i < lit else UiKit.fa(UiKit.FAINT, 0.6))


## A notice across the top of the screen: a title and a line under it, on ink,
## the title's colour on a rule along its top.
func _notice(vs: Vector2, title: String, sub: String, col: Color, alpha: float) -> void:
	var tw := UiKit.caps_w(title, 18)
	var sw := UiKit.mono_w(sub, 12)
	var w := maxf(tw, sw) + 48.0
	var r := Rect2(Vector2((vs.x - w) * 0.5, vs.y * 0.14), Vector2(w, 62.0))
	canvas.draw_rect(r, UiKit.fa(UiKit.PANEL, 0.9 * alpha))
	canvas.draw_rect(Rect2(r.position, Vector2(w, 2.0)), UiKit.fa(col, alpha))
	UiKit.ticks(canvas, r, UiKit.fa(UiKit.RULE2, alpha))
	UiKit.caps_at(canvas, Vector2(r.position.x + (w - tw) * 0.5, r.position.y + 28.0), title, 18, UiKit.fa(col, alpha))
	UiKit.mono_at(canvas, Vector2(r.position.x + (w - sw) * 0.5, r.position.y + 48.0), sub, 12, UiKit.fa(UiKit.DIM, alpha))
