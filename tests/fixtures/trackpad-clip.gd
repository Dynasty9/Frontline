extends Node
## One take of a battle played on a Mac's trackpad alone, for the changelog:
## a squad boxed and made a group, the view turned on the dial, a vehicle's
## controls taken and driven with two fingers, the actions brought up with a
## hard pinch in, and back to the map. Everything goes in as the engine's own
## pointer, scroll and pinch events, through the real interface.
##
## A recording has no pointer and no fingers, so this draws them: an arrow for
## the pointer, two dots for the fingers.
##
##   python tools/launch.py film --scene tests/fixtures/trackpad-clip.tscn
##     --engine=--write-movie --engine=build/trackpad.avi --
##     --mission=bridgehead --play --seed=3 [--take-at=20] [--take-frames=DIR]
##
## It prints the movie's first and last frame of the take, to cut it by.

const FPS := 30.0

var game: Node
var world: World
var at := Vector2(800, 520)  # the pointer
var fingers: Array[Vector2] = []
var glass: Control
var seen_pointer := true
var _shots := ""


func _ready() -> void:
	TestRun.watch()
	Settings.v.trackpad_tools = true
	Settings.v.edge_pan = false
	game = (load("res://main.tscn") as PackedScene).instantiate()
	add_child(game)
	_take.call_deferred()


func _take() -> void:
	var args: Dictionary = game.get("args")
	_shots = String(args.get("take-frames", ""))
	while game.get("world") == null or (game.get("world") as World).time < 1.0:
		await get_tree().process_frame
	world = game.get("world")
	_to_the_road(_vehicle())
	while world.time < float(args.get("take-at", 20.0)):
		await get_tree().process_frame
	if world.director:
		world.director.active = false
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	glass = Control.new()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.draw.connect(_draw_hand)
	layer.add_child(glass)

	var tank := _vehicle()
	if tank:
		print("STAGED at ", tank.position, " yaw ", tank.rotation.y, ", ", _road_ahead, " m of open road ahead")
	if world.input == null or tank == null:
		push_error("The take needs a commander (--play, not headless) with a vehicle of his own")
		get_tree().quit(1)
		return
	var men := _squad_by(tank.position)
	world.input.clear_selection()
	world.cam.focus(tank.position.lerp(men, 0.3))  # (nearer her: the order cards fill the bottom of the screen)
	world.cam.dist = 62.0
	world.cam.target_dist = 62.0
	await _wait(0.5)
	print("TAKE from ", Engine.get_frames_drawn())
	await _wait(0.2)
	await _shot("map")

	# a box round the squad, and "+" makes it group 1
	var mid := _on_screen(men)
	await _to(mid - Vector2(75, 60), 0.5)
	_button(true)
	await _to(mid + Vector2(75, 50), 0.6)
	_button(false)
	await _wait(0.35)
	var strip := world.hud.groups_ui
	await _click(strip, Vector2((strip.chips().size() - 0.5) * HudGroups.CHIP_W, HudGroups.H * 0.5), 0.5)
	await _shot("group")
	await _wait(0.3)

	# the view turned on the dial
	await _to(_tool("view"), 0.5)
	_button(true)
	await _to(at + Vector2(95, -30), 1.0)
	_button(false)
	await _shot("turned")
	await _wait(0.2)

	# the vehicle picked out, and into its seat
	await _to(_on_screen(tank.position + Vector3.UP), 0.5)
	await _press()
	await _wait(0.35)
	var seat: Button = null
	for b: Node in world.hud.card.get_children():
		if not b.is_queued_for_deletion() and String(b.get_meta("order", "")) == "Take controls":
			seat = b as Button
	if seat == null:
		push_error("No Take controls button on the vehicle's orders")
		get_tree().quit(1)
		return
	await _click(seat, seat.size * 0.5, 0.6)
	seen_pointer = false
	while world.pilot.view == null or world.pilot.view.v == null:
		await _wait(0.1)
	await _wait(0.4)

	# two fingers up: the throttle opens and stays; sideways: she turns
	await _slide(Vector2(0, 34.0), 0.6)
	await _wait(0.6)
	await _slide(Vector2(6.0, 0), 0.9)
	await _shot("drive")
	await _wait(0.4)

	# fingers drawn hard together: the rest as buttons
	await _pinch(0.42, 0.4)
	await _wait(0.2)
	var actions := world.pilot.view.actions
	if not is_instance_valid(actions):
		push_error("The pinch brought up no buttons")
		get_tree().quit(1)
		return
	seen_pointer = true
	at = _pad()
	await _over(actions.buttons["pilot_view"] as Button, 0.6)
	await _wait(0.3)
	await _over(actions.buttons["pilot_smoke"] as Button, 0.5)
	await _shot("actions")
	await _wait(0.3)
	var leave: Button = actions.buttons["leave"]
	await _click(leave, leave.size * 0.5, 0.6)
	await _wait(0.4)

	# back on the map: the group's chip takes the view to its men
	var chip := Vector2(HudGroups.CHIP_W, HudGroups.H) * 0.5
	await _click(world.hud.groups_ui, chip, 0.5)
	# (twice quickly goes there, by the wall clock: a recording runs slower than that)
	world.input._last_group_t = Time.get_ticks_msec() / 1000.0
	await _press()
	await _shot("picked")
	await _to(get_viewport().get_visible_rect().size * Vector2(0.62, 0.32), 0.7)
	await _wait(0.6)
	await _shot("back")
	print("TAKE to ", Engine.get_frames_drawn())
	get_tree().quit()


## The nearest of our tanks (else any armed ground vehicle) to the middle of our men.
func _vehicle() -> Vehicle:
	var best: Vehicle = null
	for v: Vehicle in world.vehicles:
		if v.team != world.local_team or v.gone or v.is_air() or v.is_boat():
			continue
		if best == null or int(v.vdef.get("armor", 0)) > int(best.vdef.get("armor", 0)):
			best = v
	return best


## Before the take: `v` ordered to the nearest stretch of road with a clear
## run ahead, facing along it, so that she has somewhere to be driven.
func _to_the_road(v: Vehicle) -> void:
	if v == null:
		return
	var best := INF
	var spot := Vector3.ZERO
	var along := Vector3.ZERO
	for poly: PackedVector3Array in world.roads[2]:
		for i in poly.size():
			var far := Defs.flat(poly[i] - v.position).length()
			if far > 60.0 or far >= best:
				continue
			for dir: int in [1, -1]:
				# (the road bends a little everywhere: ahead is where it is RUN metres on)
				var j := i
				while j >= 0 and j < poly.size() and Defs.flat(poly[j] - poly[i]).length() < RUN:
					j += dir
				if j < 0 or j >= poly.size():
					continue
				var way := Defs.flat(poly[j] - poly[i]).normalized()
				if _clear(poly[i], way, poly):
					best = far
					spot = poly[i]
					along = way
	if best == INF:
		push_error("No clear stretch of road near the vehicle")
		return
	_road_ahead = RUN
	world.send_cmd({"t": "move", "squads": [], "vehicles": [v.eid], "pos": spot, "face": along, "faced": true, "mode": 0})


const RUN := 36.0  # metres of straight, empty road wanted ahead of the vehicle
var _road_ahead := 0.0


## Whether the road `poly` runs on from `p` along `way` for RUN metres with
## nothing standing on it.
func _clear(p: Vector3, way: Vector3, poly: PackedVector3Array) -> bool:
	for k in range(0, int(RUN) + 1, 4):
		var q := p + way * float(k)
		var off := INF
		for i in poly.size() - 1:
			var on := Geometry3D.get_closest_point_to_segment(q, poly[i], poly[i + 1])
			off = minf(off, Defs.flat(on - q).length())
		if off > 3.0 or not world.structures_near(q, 3.5).is_empty():
			return false
		for d: Array in world.decor:
			if not String(d[0]) in ["road_gravel", "road_marker", "wire"] and Defs.flat((d[1] as Vector3) - q).length() < 3.0:
				return false
	return true


## The middle of a squad of ours near `p` that stands well clear of the others,
## so that a box drawn round it holds it alone.
func _squad_by(p: Vector3) -> Vector3:
	var sum := {}
	var men := {}
	for s: Soldier in world.soldiers:
		if s.team == world.local_team and s.sid != 0 and s.life == Soldier.Life.ALIVE and s.riding == null:
			sum[s.sid] = (sum.get(s.sid, Vector3.ZERO) as Vector3) + s.position
			men[s.sid] = int(men.get(s.sid, 0)) + 1
	var best := Vector3.ZERO
	var best_score := -INF
	for sid: int in sum:
		var mid: Vector3 = sum[sid] / float(men[sid])
		var room := 14.0
		for other: int in sum:
			if other != sid:
				room = minf(room, mid.distance_to(sum[other] / float(men[other])))
		var score := room * 4.0 - mid.distance_to(p) + minf(float(men[sid]), 4.0) * 3.0
		if score > best_score:
			best_score = score
			best = mid
	return best


func _on_screen(p: Vector3) -> Vector2:
	return world.cam.cam.unproject_position(p)


func _tool(id: String) -> Vector2:
	var col := world.hud.trackpad_ui
	for i in HudTrackpad.ITEMS.size():
		if HudTrackpad.ITEMS[i][0] == id:
			return col.get_global_transform_with_canvas() * Vector2(HudTrackpad.S * 0.5, i * (HudTrackpad.S + HudTrackpad.GAP) + HudTrackpad.S * 0.5)
	return at


## Where the fingers are drawn: right of the vehicle, over open ground.
func _pad() -> Vector2:
	return get_viewport().get_visible_rect().size * Vector2(0.73, 0.55)


# --- the hand -------------------------------------------------------------------------

func _wait(s: float) -> void:
	for i in maxi(1, roundi(s * FPS)):
		glass.queue_redraw()
		await get_tree().process_frame


func _send(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		var m := ev as InputEventMouse
		var win := get_window().get_final_transform()
		m.position = win * at
		m.global_position = m.position
		# (the interface asks the desktop where the pointer is; there isn't one here)
		world.input.debug_mouse = at
	elif ev is InputEventGesture:
		(ev as InputEventGesture).position = get_window().get_final_transform() * at
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


## The pointer eased to `to` over `s` seconds.
func _to(to: Vector2, s: float) -> void:
	var from := at
	var n := maxi(1, roundi(s * FPS))
	for i in n:
		var k := smoothstep(0.0, 1.0, float(i + 1) / n)
		var was := at
		at = from.lerp(to, k)
		var mm := InputEventMouseMotion.new()
		mm.relative = at - was
		if _down:
			mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		_send(mm)
		glass.queue_redraw()
		await get_tree().process_frame


var _down := false


func _button(down: bool) -> void:
	_down = down
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = down
	if down:
		mb.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(mb)


func _press() -> void:
	_button(true)
	await _wait(0.1)
	_button(false)
	await _wait(0.1)


func _over(on: Control, s: float) -> void:
	await _to(on.get_global_transform_with_canvas() * (on.size * 0.5), s)


func _click(on: Control, spot: Vector2, s: float) -> void:
	await _to(on.get_global_transform_with_canvas() * spot, s)
	await _press()


## Two fingers slid: `total` in the engine's scroll units, over `s` seconds.
func _slide(total: Vector2, s: float) -> void:
	var n := maxi(1, roundi(s * FPS))
	for i in n:
		var pan := InputEventPanGesture.new()
		pan.delta = total / n
		_send(pan)
		var k := smoothstep(0.0, 1.0, float(i + 1) / n) - 0.5
		var c := _pad() - total.normalized() * 110.0 * k
		fingers = [c - Vector2(24, 0), c + Vector2(24, 0)]
		await _wait(0.0)
	fingers = []


## Two fingers drawn together until their spread is `share` of what it was.
func _pinch(share: float, s: float) -> void:
	var n := maxi(1, roundi(s * FPS))
	for i in n:
		var mg := InputEventMagnifyGesture.new()
		mg.factor = pow(share, 1.0 / n)
		_send(mg)
		var half := lerpf(80.0, 80.0 * share * 0.5, float(i + 1) / n)
		fingers = [_pad() + Vector2(-half, half * 0.5), _pad() + Vector2(half, -half * 0.5)]
		await _wait(0.0)
	fingers = []


func _draw_hand() -> void:
	for f in fingers:
		glass.draw_circle(f, 15.0, Color(1, 1, 1, 0.35))
		glass.draw_arc(f, 15.0, 0.0, TAU, 32, Color(1, 1, 1, 0.9), 1.5, true)
	if not seen_pointer:
		return
	var tip := PackedVector2Array([Vector2.ZERO, Vector2(0, 19), Vector2(4.6, 15.2), Vector2(7.8, 22.4), Vector2(10.8, 21.0), Vector2(7.7, 14.0), Vector2(13.6, 13.6)])
	for i in tip.size():
		tip[i] += at
	glass.draw_colored_polygon(tip, Color.BLACK)
	tip.append(tip[0])
	glass.draw_polyline(tip, Color.WHITE, 1.4, true)


## A still of the take as it goes (--take-frames), to check it by.
func _shot(what: String) -> void:
	if _shots == "":
		return
	DirAccess.make_dir_recursive_absolute(_shots)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(what + ".png"))
