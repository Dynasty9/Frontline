class_name RtsCamera
extends Node3D
## The commander's camera: an orbit round a point on the ground, with the
## controls players bring from other RTS games.
## Pan: WASD / arrows / screen edge (Shift: faster), or grab the map with the
## middle mouse. Zoom: wheel (toward the cursor) or + / -. Turn: Q / E, or drag
## with the middle mouse (up and down tilts). Tilt: Page Up / Page Down.
## Backspace squares the view up again. The middle-mouse drag turns the view
## by default, Alt+drag grabs the map (a setting swaps them).
## On a Mac's trackpad: pinch to zoom, scroll with two fingers to grab the map
## (or to zoom, a setting), and hold Option (Alt) to turn and tilt instead.

## How far the camera pulls back (a bigger map wants a wider view).
const MAX_DIST := 210.0
const MIN_DIST := 12.0
## The player's tilt is added to the pitch that comes with the zoom (low and
## level close in, steep from high up), within these bounds.
const TILT_MIN := -26.0  # degrees: down towards a plan view
const TILT_MAX := 22.0  # up towards the horizon
const PITCH_MIN := -86.0
const PITCH_MAX := -20.0
## Never lower than this over the ground: close in, tilting up stops before
## the lens ends up in the hedges and the roofs.
const MIN_HEIGHT := 6.5
## MIN_HEIGHT clears the hedges, not a town: a two-storey house stands taller,
## and low over a street, tilted up, the lens went into its attic. So it also
## keeps ROOF_CLEAR over the buildings under it, rising over ROOF_EASE metres
## either side of their walls so it glides up over a roof rather than jumping.
const ROOF_CLEAR := 1.5
const ROOF_EASE := 5.0
## The pieces a lens could end up inside (not trees, whose leaves it may brush,
## nor the walls and cars MIN_HEIGHT already clears).
const ROOFED := {"house_wall": true, "tall_wall": true, "floor": true, "roof": true, "church": true,
	"factory": true, "depot": true, "barracks": true, "research": true}
## Rays at or above the horizon are taken as meeting the ground this steeply
## (so an order given with the cursor in the sky lands far out, not behind us).
const MIN_RAY_DIP := 0.05
## A trackpad's two-finger scroll comes in units of about 33 points of finger
## travel (the engine's scale on a Mac), and zooms this many wheel notches a unit.
const TRACKPAD_PT := 1.0 / 0.03
const TRACKPAD_ZOOM := 0.4

var world: World
var cam: Camera3D
var yaw := 0.0
var home_yaw := 0.0  # Backspace turns back to this: looking out from our own lines
var tilt := 0.0  # degrees, added to the zoom's pitch
var pitch_deg := NAN  # debug: a fixed pitch (model close-ups)
var dist := 55.0
var target_dist := 55.0
var focus_pos := Vector3.ZERO
## Shake is "trauma": blasts add to it, it drains away, and the camera moves
## by its square, so a small knock barely nudges the view while a shell close by
## throws it about, and the jolt dies off quickly rather than at a steady rate.
var _shake := 0.0
## Shocks still on their way: Vector2(when, how hard), in the camera's own clock.
## The ground wave from a distant blast reaches you a moment after its flash.
var _kicks: Array[Vector2] = []
var _shake_clock := 0.0
## Smooth noise to shake by: a hand-held camera rocks, it doesn't vibrate
## (white noise each frame read as a flicker, worst at high frame rates).
var _shake_noise: FastNoiseLite
var edge_pan := bool(Settings.get_v("edge_pan"))
# An embedded movie has no operator, but its pointer can sit at the viewport corner.
var _recording := not Engine.get_write_movie_path().is_empty()
var user_moved := false
var _last_us := 0
var _vel := Vector2.ZERO  # eased keyboard / edge pan, -1..1 on each screen axis

# the middle-mouse drag: turning the view, or holding a spot on the ground under the cursor
var _mmb := false
var _mmb_pan := false
var _grab := Vector3.ZERO
var _grab_far := false

# zooming toward the cursor: this ground point stays under that screen point until the zoom settles
var _zoom_anchor := Vector3.INF
var _zoom_screen := Vector2.ZERO

# a smooth jump (alerts, bases, groups, saved views)
var _gliding := false
var _g_t := 0.0
var _g_len := 0.3
var _g_pos := [Vector3.ZERO, Vector3.ZERO]
var _g_yaw := [0.0, 0.0]
var _g_tilt := [0.0, 0.0]
var _g_moves := false
## a camera move for footage (--cam-path), and how far into it the camera is
var path: CameraPath = null
var _path_t := 0.0

## Following the selection (Ctrl+F): the camera keeps the selected units in view until you pan away.
var mount_label: StringName
var mount_subject: Entity
var mount_marker: Marker3D
var _eyepiece: ColorRect
var follow := false
var _follow_at := Vector3.INF
var _follow_t := 0.0

## Saved views (Ctrl+F5..F8 to save, F5..F8 to go back): key -> [focus, zoom, heading, tilt].
var bookmarks := {}

## Looking over a co-commander's shoulder: the camera keeps to his view (the
## peer, 0 for none) until you move it yourself.
var shadow := 0


## Which scenery can throw a shadow into the view.
var sun_reach := SunReach.new()


func _ready() -> void:
	sun_reach.world = world
	add_child(sun_reach)
	cam = Camera3D.new()
	cam.fov = _lens_fov()
	cam.near = 0.3
	cam.far = maxf(4000.0, MapDims.SIZE * 2.0)
	add_child(cam)
	cam.current = true
	_apply()


func _exit_tree() -> void:
	if mount_label == &"Periscope":
		Sfx.cabin_listening(false)
	if Sfx.ear_cam == cam:
		Sfx.ear = Vector3.INF
		Sfx.ear_cam = null


## Jumps straight there (the minimap, test framing).
func focus(p: Vector3) -> void:
	leave_mount()
	focus_pos = _clamp_map(p)
	_gliding = false
	_zoom_anchor = Vector3.INF
	_apply()


## Sets the heading the battle starts on, which Backspace comes back to.
func set_heading(y: float) -> void:
	yaw = y
	home_yaw = y


## Slides the view there instead of cutting, so you can see which way you went.
## Optionally to a zoom, a heading and a tilt as well.
func glide_to(p: Vector3, zoom := -1.0, heading := NAN, to_tilt := NAN) -> void:
	leave_mount()
	_g_pos = [focus_pos, _clamp_map(p)]
	_g_yaw = [yaw, yaw if is_nan(heading) else yaw + wrapf(heading - yaw, -PI, PI)]
	_g_tilt = [tilt, tilt if is_nan(to_tilt) else to_tilt]
	var far := Defs.flat(_g_pos[1] - focus_pos).length()
	_g_len = 0.22 + clampf(far / 900.0, 0.0, 0.38) + (0.12 if absf(_g_yaw[1] - yaw) > 0.5 else 0.0)
	_g_t = 0.0
	_gliding = true
	# a jump somewhere else ends a follow; turning on the spot (Backspace) doesn't
	_g_moves = far > 0.5
	if _g_moves:
		stop_follow()
		stop_shadow()
	_zoom_anchor = Vector3.INF
	if zoom > 0.0:
		target_dist = clampf(zoom, MIN_DIST, MAX_DIST)
	user_moved = true


## Backspace: turn back to the starting heading and the zoom's own tilt.
func reset_view() -> void:
	glide_to(focus_pos, -1.0, home_yaw, 0.0)


func shake(amount: float, delay := 0.0) -> void:
	if delay > 0.02:
		_kicks.append(Vector2(_shake_clock + delay, amount))
		return
	_shake = minf(1.2, _shake + amount)


## A heavy burst close by hits the view once, hard, before it rocks: the
## blast wave arriving. The view is knocked down and away from the burst and
## springs back within a third of a second (a stiff spring, well damped).
## `amount` ~ metres of knock at the default height; `delay` (s) lets it
## arrive with the bang rather than the flash.
var _knock := Vector2.ZERO
var _knock_v := Vector2.ZERO
var _knocks: Array = []  # [when, impulse] not yet arrived


func kick(from: Vector3, amount: float, delay := 0.0) -> void:
	var away := focus_pos - from
	away.y = 0.0
	var right := cam.global_basis.x if cam else Vector3.RIGHT
	right.y = 0.0
	var side := 0.0
	if away.length() > 0.1 and right.length() > 0.01:
		side = clampf(away.normalized().dot(right.normalized()), -1.0, 1.0)
	var impulse := Vector2(side * 0.6, -1.0) * amount * 9.0
	if delay > 0.02:
		_knocks.append([_shake_clock + delay, impulse])
	else:
		_knock_v += impulse


func _tick_knock(dt: float) -> void:
	for i in range(_knocks.size() - 1, -1, -1):
		if float(_knocks[i][0]) <= _shake_clock:
			_knock_v += _knocks[i][1] as Vector2
			_knocks.remove_at(i)
	if _knock == Vector2.ZERO and _knock_v == Vector2.ZERO:
		return
	# (in small steps: the spring is stiff, and a slow frame mustn't fling it)
	var steps := clampi(ceili(dt / 0.008), 1, 8)
	var h := dt / float(steps)
	for i in steps:
		_knock_v += (-_knock * 170.0 - _knock_v * 17.0) * h
		_knock += _knock_v * h
	_knock = _knock.limit_length(1.2)
	if _knock.length() < 0.001 and _knock_v.length() < 0.01:
		_knock = Vector2.ZERO
		_knock_v = Vector2.ZERO


## The view's shake this frame: sideways, up and roll (radians), from smooth
## noise scaled by trauma squared. Zoomed out it moves further, so a jolt reads
## the same on screen at any height.
func _shake_offsets() -> Vector3:
	if _shake <= 0.0:
		return Vector3.ZERO
	if _shake_noise == null:
		_shake_noise = FastNoiseLite.new()
		_shake_noise.noise_type = FastNoiseLite.TYPE_PERLIN
		_shake_noise.frequency = 1.0
		_shake_noise.fractal_type = FastNoiseLite.FRACTAL_NONE  # (one smooth layer: the finer ones jitter)
	var k := _shake * _shake
	var t := _shake_clock * 8.0  # (about eight rocks a second)
	return Vector3(_shake_noise.get_noise_2d(t, 0.0), _shake_noise.get_noise_2d(0.0, t), _shake_noise.get_noise_2d(t, 91.0)) * k


## One notch of the wheel; toward a point on the screen when there is one.
func zoom_step(dir: int, at := Vector2(-1, -1)) -> void:
	zoom_by(0.87 if dir < 0 else 1.15, at)


## A pinch on a trackpad: spreading the fingers (a factor above 1) zooms in,
## toward the point between them, as the wheel does toward the cursor.
func pinch(factor: float, at := Vector2(-1, -1)) -> void:
	if factor > 0.0:
		zoom_by(1.0 / factor, at)


## A trackpad's two-finger scroll, as a zoom: scrolling down zooms out, like
## the wheel turned toward you.
func scroll_zoom(dy: float, at := Vector2(-1, -1)) -> void:
	zoom_by(pow(1.15, dy * TRACKPAD_ZOOM), at)


## Two fingers on a trackpad (or a Magic Mouse). They grab the map, which
## follows them like a map pushed round a table; or, set to zoom, they zoom.
## With Option (Alt) they turn and tilt the view like a middle-mouse drag.
## `delta` is the scroll as the engine gives it: the way the view moves, so the
## fingers moved the other way (with macOS's usual "natural" scrolling).
func two_finger(delta: Vector2, at: Vector2, turn := false) -> void:
	leave_mount()
	var fingers := -delta * TRACKPAD_PT * DisplayServer.screen_get_scale()
	_gliding = false
	_zoom_anchor = Vector3.INF
	user_moved = true
	stop_shadow()
	if turn:
		yaw -= fingers.x * 0.006
		tilt = clampf(tilt - fingers.y * 0.15, TILT_MIN, TILT_MAX)
	elif int(Settings.get_v("scroll_mode")) == 1:
		scroll_zoom(delta.y, at)
		return
	else:
		# the spot in the middle of the screen moves with the fingers (held at
		# the middle rather than under the cursor, so a cursor up by the
		# horizon doesn't send the map hundreds of metres)
		var mid := get_viewport().get_visible_rect().size * 0.5
		focus_pos = _clamp_map(focus_pos + Defs.flat(ground_point(mid) - ground_point(mid + fingers)))
		stop_follow()
	_apply()


## Turns and tilts the view as a middle-mouse drag of `px` pixels does (the
## trackpad tools' view dial, for a Mac with no middle button or Option key).
func turn_tilt(px: Vector2) -> void:
	leave_mount()
	_gliding = false
	_zoom_anchor = Vector3.INF
	user_moved = true
	stop_shadow()
	yaw -= px.x * 0.006
	tilt = clampf(tilt - px.y * 0.15, TILT_MIN, TILT_MAX)
	_apply()


## Zooms by a factor (below 1 in), toward a point on the screen when there is one.
func zoom_by(mult: float, at := Vector2(-1, -1)) -> void:
	leave_mount()
	target_dist = clampf(target_dist * mult, MIN_DIST, MAX_DIST)
	user_moved = true
	stop_shadow()
	_zoom_anchor = Vector3.INF
	# (mid-jump or following, the camera is already going somewhere: zoom on the middle)
	if at.x >= 0.0 and bool(Settings.get_v("zoom_cursor")) and not _gliding and not follow:
		var g := ground_point(at)
		# a spot out near the horizon would drag the view a long way: zoom on the centre instead
		if Defs.flat(g - focus_pos).length() < dist * 2.2:
			_zoom_anchor = g
			_zoom_screen = at


func cycle_mount(requested := &"") -> void:
	var subject := world.input.camera_subject()
	if not is_instance_valid(subject) or subject.gone or not subject.seen_by_local() or not subject.is_visible_in_tree():
		leave_mount()
		if world.hud:
			world.hud.flash("Select one vehicle, building or individual soldier")
		return
	var mounts := subject.camera_mounts()
	var index := mounts.keys().find(mount_label) + 1 if subject == mount_subject else 0
	if requested != &"":
		index = mounts.keys().find(requested)
	if index < 0 or index >= mounts.size():
		leave_mount()
		return
	stop_follow()
	stop_shadow()
	if world.director:
		world.director.active = false
	_gliding = false
	_zoom_anchor = Vector3.INF
	user_moved = true
	mount_subject = subject
	mount_label = mounts.keys()[index]
	mount_marker = mounts[mount_label]
	Sfx.cabin_listening(mount_label == &"Periscope")
	if mount_label == &"Periscope" and not _eyepiece:
		_eyepiece = ColorRect.new()
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://scripts/shaders/vehicle_eyepiece.gdshader")
		_eyepiece.material = glass
		_eyepiece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_eyepiece)
		_eyepiece.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _eyepiece:
		_eyepiece.visible = mount_label == &"Periscope"
	cam.fov = _lens_fov()
	_apply()
	if world.hud:
		world.hud.flash("%s · %s" % [subject.display_name(), mount_label])

func leave_mount() -> void:
	if mount_label == &"":
		return
	mount_label = &""
	mount_subject = null
	mount_marker = null
	Sfx.cabin_listening(false)
	if _eyepiece:
		_eyepiece.hide()
	cam.fov = _lens_fov()
	cam.transform = Transform3D.IDENTITY
	_apply()

func toggle_follow() -> void:
	leave_mount()
	if follow:
		stop_follow()
		return
	_follow_at = world.input.selection_centre() if world.input else Vector3.INF
	if _follow_at == Vector3.INF:
		if world.hud:
			world.hud.flash("Select units for the camera to follow")
		return
	follow = true
	_follow_t = 0.0
	_gliding = false
	user_moved = true
	stop_shadow()
	if world.hud:
		var fk := Keys.label("cam_follow")
		world.hud.flash("Camera following the selection  (%span to stop)" % (("%s or " % fk) if fk != "" else ""))


func stop_follow() -> void:
	if not follow:
		return
	follow = false
	if world.hud:
		world.hud.flash("Camera stopped following")


## Looks through a co-commander's eyes: your camera glides to his view and
## keeps to it as he moves, until you pan, turn or zoom (or press it again).
func toggle_shadow(peer: int) -> void:
	leave_mount()
	if shadow == peer:
		stop_shadow()
		return
	var p: Variant = world.coop.peers.get(peer) if world.coop else null
	if p == null:
		return
	stop_follow()
	_gliding = false
	_zoom_anchor = Vector3.INF
	shadow = peer
	user_moved = true
	if world.hud:
		world.hud.flash("Watching %s's view  (pan, turn or zoom to take the camera back)" % Net.player_name(peer))


func stop_shadow() -> void:
	if shadow == 0:
		return
	var who := Net.player_name(shadow)
	shadow = 0
	if world.hud:
		world.hud.flash("Back to your own view (%s's view released)" % who)


## Saves the view in a slot (5-8: saved views 1-4, on F5-F8 to begin with), or goes back to it.
func bookmark(slot: int, save: bool) -> void:
	var n := slot - 4
	if save:
		bookmarks[slot] = [focus_pos, target_dist, yaw, tilt]
		if world.hud:
			world.hud.flash("View %d saved%s" % [n, _key_hint("view_go_%d" % n, "goes back to it")])
		return
	var b: Array = bookmarks.get(slot, [])
	if b.is_empty():
		if world.hud:
			world.hud.flash("No view %d saved yet%s" % [n, _key_hint("view_save_%d" % n, "saves one")])
		return
	stop_follow()
	glide_to(b[0], float(b[1]), float(b[2]), float(b[3]))


## Photo mode takes the lens off the orbit (on) and gives it back (off): the
## orbit stands where it was meanwhile, and a drag held when it went is let go.
var _suspended := []  # [processing, taking input] as photo mode found them


func suspend(on: bool) -> void:
	if on == (not _suspended.is_empty()):
		return
	if on:
		_suspended = [is_processing(), is_processing_unhandled_input()]
		set_process(false)
		set_process_unhandled_input(false)
		_mmb = false
		_vel = Vector2.ZERO
		_shake = 0.0
		_kicks.clear()
		_knocks.clear()
		_knock = Vector2.ZERO
		_knock_v = Vector2.ZERO
		return
	set_process(bool(_suspended[0]))
	set_process_unhandled_input(bool(_suspended[1]))
	_suspended = []
	_last_us = 0
	_apply()


## Keys are going into the chat, the console, or any text box (signing in at the end of a battle).
func _typing() -> bool:
	# (or a key is being rebound in Settings: it isn't for the camera)
	return (world.hud != null and world.hud.typing) or Keys.capturing or Keys.console_open or get_viewport().gui_get_focus_owner() is LineEdit


func _clamp_map(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, -MapDims.HALF, MapDims.HALF), 0.0, clampf(p.z, -MapDims.HALF, MapDims.HALF))


func _process(_scaled_dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(_scaled_dt)
	if world:
		world.vp("camera", t0)


func _view_process(scaled_dt: float) -> void:
	var dt := _real_dt(scaled_dt)
	var move := Vector2.ZERO
	var turn := 0.0
	var lift := 0.0
	var zoom := 0.0
	var fast := false
	if not _typing():
		# held keys, as bound in Settings > Controls
		move = Vector2(_held_axis("cam_left", "cam_right"), _held_axis("cam_up", "cam_down"))
		turn = _held_axis("cam_turn_right", "cam_turn_left")
		lift = _held_axis("cam_tilt_down", "cam_tilt_up")
		zoom = _held_axis("cam_zoom_in", "cam_zoom_out")
		fast = Keys.held("cam_fast")
	move += _edge_pan()
	move = move.limit_length(1.0)
	if move != Vector2.ZERO:
		# any pan of your own takes the camera back from a jump, a follow or a cursor zoom
		_gliding = false
		_zoom_anchor = Vector3.INF
		stop_follow()
	if move != Vector2.ZERO or turn != 0.0 or lift != 0.0 or zoom != 0.0:
		leave_mount()
		user_moved = true
		stop_shadow()
	# ease in and out over a few frames: starts and stops read as a glide, not a jolt
	_vel = _vel.lerp(move, 1.0 - exp(-dt * 14.0))
	if move == Vector2.ZERO and _vel.length_squared() < 0.0001:
		_vel = Vector2.ZERO
	var spd := (12.0 + dist * 1.1) * float(Settings.get_v("cam_speed")) * (2.5 if fast else 1.0)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	focus_pos += (right * _vel.x - fwd * _vel.y) * spd * dt
	yaw += turn * dt * 1.6
	tilt = clampf(tilt + lift * dt * 45.0, TILT_MIN, TILT_MAX)
	if zoom != 0.0:
		target_dist = clampf(target_dist * exp(zoom * dt * 1.8), MIN_DIST, MAX_DIST)
		_zoom_anchor = Vector3.INF
	_step_glide(dt)
	_step_path(dt)
	_step_follow(dt)
	_step_shadow(dt)
	focus_pos = _clamp_map(focus_pos)
	dist = lerpf(dist, target_dist, 1.0 - exp(-dt * 10.0))
	if mount_label == &"Periscope":
		cam.fov = move_toward(cam.fov, 28.0, dt * 32.0)
	_step_shake(dt)
	_tick_knock(dt)
	_apply()
	_hold_zoom_anchor()


## The screen's edges pan the camera when the pointer rests on them.
func _edge_pan() -> Vector2:
	var pan := Vector2.ZERO
	if edge_pan and not _recording and not _mmb and get_window().has_focus():
		var mp := get_viewport().get_mouse_position()
		var vs := get_viewport().get_visible_rect().size
		if mp.x >= 0 and mp.y >= 0 and mp.x <= vs.x and mp.y <= vs.y:
			if mp.x < 4:
				pan.x -= 1.0
			elif mp.x > vs.x - 5:
				pan.x += 1.0
			if mp.y < 4:
				pan.y -= 1.0
			elif mp.y > vs.y - 5:
				pan.y += 1.0
	return pan


## A jump's glide to where it was sent (see glide_to).
func _step_glide(dt: float) -> void:
	if _gliding:
		_g_t = minf(1.0, _g_t + dt / _g_len)
		var e := 1.0 - pow(1.0 - _g_t, 3.0)
		if _g_moves:
			focus_pos = (_g_pos[0] as Vector3).lerp(_g_pos[1], e)
		yaw = lerpf(_g_yaw[0], _g_yaw[1], e)
		tilt = lerpf(_g_tilt[0], _g_tilt[1], e)
		_gliding = _g_t < 1.0


## Flies the footage move (--cam-path) on movie time, so every frame of a clip
## moves the camera by the same amount.
func _step_path(dt: float) -> void:
	if path == null:
		return
	_path_t += dt
	var pose := path.sample(_path_t)
	focus_pos = Vector3(pose[0], 0.0, pose[1])
	target_dist = pose[2]
	dist = pose[2]
	pitch_deg = pose[3]
	yaw = pose[4]


## Easing after the selection while following it.
func _step_follow(dt: float) -> void:
	if follow:
		_follow_t -= dt
		if _follow_t <= 0.0:
			# where the selection is, a few times a second (it walks; the camera eases after it)
			_follow_t = 0.1
			_follow_at = world.input.selection_centre() if world.input else Vector3.INF
			if _follow_at == Vector3.INF:
				stop_follow()
		if follow:
			focus_pos = focus_pos.lerp(_follow_at, 1.0 - exp(-dt * 3.5))


## Easing after a co-op player's view while shadowing them.
func _step_shadow(dt: float) -> void:
	if shadow != 0:
		var sp: Variant = world.coop.peers.get(shadow) if world.coop else null
		if sp == null:
			stop_shadow()
		else:
			# their view, eased so their own jumps read as a quick glide
			var k := 1.0 - exp(-dt * 7.0)
			focus_pos = focus_pos.lerp(sp.focus, k)
			yaw = lerp_angle(yaw, sp.yaw, k)
			tilt = lerpf(tilt, sp.tilt, k)
			target_dist = sp.dist


## Shell kicks land and the shake dies away.
func _step_shake(dt: float) -> void:
	_shake_clock += dt
	if not _kicks.is_empty():
		for i in range(_kicks.size() - 1, -1, -1):
			if _kicks[i].x <= _shake_clock:
				_shake = minf(1.2, _shake + _kicks[i].y)
				_kicks.remove_at(i)
	_shake = maxf(0.0, _shake - dt * 1.6)


## Keeps the spot that was under the cursor there while a cursor zoom eases in.
func _hold_zoom_anchor() -> void:
	if _zoom_anchor != Vector3.INF:
		# keep the spot that was under the cursor there while the zoom eases in
		var g := ground_point(_zoom_screen)
		focus_pos = _clamp_map(focus_pos + Defs.flat(_zoom_anchor - g))
		_apply()
		if absf(dist - target_dist) < 0.02:
			_zoom_anchor = Vector3.INF


## -1, 0 or +1: which of two opposite keys is held (both held cancel out).
func _held_axis(less: String, more: String) -> float:
	return float(Keys.held(more)) - float(Keys.held(less))


## The commander's lens, from Settings (clamped, as a hand-edited file may hold anything).
func _lens_fov() -> float:
	return clampf(float(Settings.get_v("fov")), 35.0, 75.0)


## "  (<key> <does>)" for a rebindable action, or nothing when it has no key.
func _key_hint(action: String, does: String) -> String:
	var key := Keys.label(action)
	return ("  (%s %s)" % [key, does]) if key != "" else ""


## This frame's length in real seconds, so the camera keeps moving while the
## game is paused or slowed. The engine's own frame time, with the game speed
## taken back out, is smoothed and steady; whole milliseconds of wall clock are
## not (at 144 fps a frame is 6.9 ms but reads as 6 or 7, so every pan, zoom and
## glide stepped unevenly and the whole picture shimmered). A movie gets exactly
## one movie frame per frame, however long it took to draw. Only while time is
## stopped (time_scale 0) does it fall back to the wall clock, in microseconds.
func _real_dt(scaled: float) -> float:
	var now := Time.get_ticks_usec()
	var dt: float
	if Engine.time_scale > 0.0001:
		dt = scaled / Engine.time_scale
	else:
		dt = (now - _last_us) / 1000000.0 if _last_us > 0 else 0.016
	_last_us = now
	return clampf(dt, 0.0, 0.1)


## The pitch in degrees: the zoom's own, plus the player's tilt.
func pitch() -> float:
	if not is_nan(pitch_deg):
		return pitch_deg
	return pitch_for(dist, tilt)


## The pitch a camera this far out and tilted this much looks down at.
static func pitch_for(d: float, t: float) -> float:
	var k := clampf((d - MIN_DIST) / (MAX_DIST - MIN_DIST), 0.0, 1.0)
	var p := clampf(lerpf(-38.0, -66.0, k) + t, PITCH_MIN, PITCH_MAX)
	return minf(p, -rad_to_deg(asin(clampf(MIN_HEIGHT / maxf(d, 0.1), 0.0, 1.0))))


## How far the lens at p must rise to keep ROOF_CLEAR over the buildings round
## it (see ROOF_CLEAR): all of it over a roof, less and less out to ROOF_EASE
## metres beyond the walls.
func _roof_lift(p: Vector3) -> float:
	var lift := 0.0
	for st: Structure in world.structures_near(p, ROOF_EASE):
		if not ROOFED.has(st.skind):
			continue
		var top := st.position.y + st._vis_height() + ROOF_CLEAR
		if st.skind == StructureKind.ROOF:
			top += minf(st.foot.x, st.foot.y) * 0.75  # (a pitched roof's ridge stands over its eaves)
		if top - p.y <= lift:
			continue
		var axes: Array = Defs._axes(st.yaw)
		var d := Vector2(p.x - st.position.x, p.z - st.position.z)
		var outside := Vector2(maxf(0.0, absf(d.dot(axes[0])) - st.foot.x), maxf(0.0, absf(d.dot(axes[1])) - st.foot.y)).length()
		lift = maxf(lift, (top - p.y) * (1.0 - smoothstep(0.0, ROOF_EASE, outside)))
	return lift


func _mount_visible() -> bool:
	if not is_instance_valid(mount_subject) or not is_instance_valid(mount_marker):
		return false
	if mount_subject.gone or mount_subject != world.input.camera_subject() or not mount_subject.seen_by_local():
		return false
	return mount_marker.is_visible_in_tree() and mount_subject.is_ancestor_of(mount_marker)


func _apply() -> void:
	if mount_label != &"":
		if _mount_visible():
			focus_pos = mount_subject.global_position
			var pose := mount_marker.global_transform.orthonormalized()
			# An observer outside the vehicle sees the hull heel against a level horizon.
			if mount_marker.has_meta(&"level_horizon") and absf(pose.basis.z.y) < 0.9999:
				pose.basis = Basis.looking_at(-pose.basis.z)
			pose.origin.y = maxf(pose.origin.y, world.ground_y(pose.origin) + 0.45)
			# The observer follows the load as it swings away from the fixed door sightline.
			if mount_label == &"Cargo door" and mount_subject is Vehicle:
				var helicopter := mount_subject as Vehicle
				var load_vehicle := world.entity(helicopter.sling_eid) as Vehicle
				if load_vehicle and load_vehicle.model and load_vehicle.is_visible_in_tree():
					var center := load_vehicle.model.to_global(Vector3.UP * load_vehicle._hull_size().y * 0.55)
					pose = pose.looking_at(center, pose.basis.y)
			# (a gunner's sight rocks with the hull: a little shift, a little roll)
			var jolt2 := _shake_offsets()
			if jolt2 != Vector3.ZERO:
				pose.basis = pose.basis * Basis(Vector3.BACK, jolt2.z * 0.03)
			cam.global_transform = pose
			Sfx.ear = Vector3.INF  # (riding along, he hears from the seat itself)
			cam.h_offset = jolt2.x * 0.1
			cam.v_offset = jolt2.y * 0.1
			return
		leave_mount()
		return
	position = focus_pos
	if world != null:
		position.y = maxf(position.y, world.ground_y(focus_pos))
	rotation = Vector3(deg_to_rad(pitch()), yaw, 0)
	cam.position = Vector3(0, 0, dist)
	if world != null:
		position.y += maxf(0.0, world.ground_y(cam.global_position) + MIN_HEIGHT - cam.global_position.y)
		position.y += _roof_lift(cam.global_position)
	# the commander hears the battle from the ground he's looking at
	Sfx.ear = Vector3(focus_pos.x, world.ground_y(focus_pos) + 1.7 if world != null else focus_pos.y, focus_pos.z)
	Sfx.ear_cam = cam
	var jolt := _shake_offsets()
	# (a metre of jolt at the default height, more when zoomed out, so it shows)
	var reach := 1.6 * clampf(dist / 55.0, 0.4, 2.5)  # (the noise swings about ±0.5)
	cam.h_offset = (jolt.x + _knock.x) * reach
	cam.v_offset = (jolt.y + _knock.y) * reach
	cam.rotation.z = jolt.z * 0.05 + _knock.x * 0.02


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and not mb.shift_pressed:
			zoom_step(-1, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not mb.shift_pressed:
			zoom_step(1, mb.position)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mmb = mb.pressed
			if mb.pressed:
				leave_mount()
				# the setting picks what a plain drag does; Alt does the other
				_mmb_pan = (int(Settings.get_v("mmb_mode")) == 1) != mb.alt_pressed
				_gliding = false
				_zoom_anchor = Vector3.INF
				stop_shadow()
				if _mmb_pan:
					_grab = ground_point(mb.position)
					_grab_far = Defs.flat(_grab - focus_pos).length() > dist * 2.5
					stop_follow()
			user_moved = true
	elif ev is InputEventMouseMotion and _mmb:
		var mm := ev as InputEventMouseMotion
		if _mmb_pan and not _grab_far:
			# the spot grabbed stays under the cursor, like dragging a paper map
			var g := ground_point(mm.position)
			focus_pos = _clamp_map(focus_pos + Defs.flat(_grab - g))
		elif _mmb_pan:
			# grabbed out by the horizon, where a pixel is many metres: pan at the
			# scale of the middle of the screen instead, so the map doesn't lurch
			var mpp := dist * 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
			var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
			var right := Vector3(cos(yaw), 0, -sin(yaw))
			focus_pos = _clamp_map(focus_pos + (fwd * mm.relative.y - right * mm.relative.x) * mpp)
		else:
			yaw -= mm.relative.x * 0.006
			tilt = clampf(tilt - mm.relative.y * 0.15, TILT_MIN, TILT_MAX)
		_apply()
	elif ev is InputEventMagnifyGesture:
		var mg := ev as InputEventMagnifyGesture
		pinch(mg.factor, mg.position)
	elif ev is InputEventPanGesture and not (ev as InputEventPanGesture).shift_pressed \
			and not (world != null and world.input != null and world.input.pan_is_mine(ev as InputEventPanGesture)):
		# (Shift and two fingers turn what's being placed, as Shift and the wheel
		# do; so does the trackpad tools' Shift, latched on)
		var pg := ev as InputEventPanGesture
		two_finger(pg.delta, pg.position, pg.alt_pressed)


func ground_point(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	d.y = minf(d.y, -MIN_RAY_DIP)
	var t := -o.y / d.y
	var end := o + d * maxf(t, 0.0)
	var hit: Dictionary = world.terrain.ray_ground(o, end - Vector3.UP * 2.0) if world != null and world.terrain != null else {}
	return hit.position if not hit.is_empty() else end
