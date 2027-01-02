class_name MissionScene
extends CanvasLayer
## A mission's film: the short scenes a big battle opens, turns and ends on.
## The host's script names one (MissionScript.scene, in mission_info) and every
## player's own game shows it: the camera runs its shots close to the ground,
## each keeping to a vehicle as it drives or to a place, under black bars, with
## the place and the hour typed on. A shot can also go with a round from the gun
## to what it hits (RoundRide). The battle never stops for it, and any key
## goes straight back to it.
##
## A scene can end in a seat: the player whose vehicle it names finds himself
## at its controls. A player already at a vehicle's controls, or on foot, is
## left alone: he has a better view of it than any camera.
##
## With the player in a seat the command net's subtitles and the objective in
## hand are drawn here too, since the commander's interface stands down there
## and with it the only words he'd have to go by.

const BAR := 0.115  # each black bar's share of the screen's height
const BAR_IN := 0.45  # seconds they take to close in
const SETTLE := 0.4  # (s) the dark a film opens on: men who were far off a moment ago are dressed close up in it
const CUT := 0.3  # the dark between the last shot and the player's own view
const EYE := 0.55  # the lens never comes nearer the ground than this (m)
const SWAY := 0.0045  # how far a hand-held camera wanders (rad)
const LATE := 12.0  # a scene this long gone, when the game first hears of it (still loading, or joining), isn't shown (s)

var world: World
var playing := false
var _n := 0  # the number of the last scene seen, shown or not
var _shots: Array = []
var _paths: Array[CameraPath] = []
var _ride: RoundRide  # the round this shot goes with, if it goes with one
var _i := 0
var _t := 0.0  # into this shot
var _age := 0.0  # into the scene
var _long := 0.0
var _title: Array = []
var _seat := 0
var _saved := {}
var _blind := 0  # frames left to hide after a cut
var _dark := 0.0  # the cut back to the player's own view: seconds of it left
var _at := Vector3.ZERO  # where this shot's subject was last seen
var _sway := FastNoiseLite.new()
var _art: Control
var _cover: ColorRect


func _ready() -> void:
	layer = 30
	# (what hides the frame a cut leaves broken is on a layer of its own: a film
	# recorded without the scenes' bars and words needs it as much)
	var over := CanvasLayer.new()
	over.layer = 29
	add_child(over)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.visible = false
	over.add_child(_cover)
	_sway.frequency = 0.35
	_art = Control.new()
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)


func _exit_tree() -> void:
	UnitSilhouette.filmed = false


## Is there a scene to show, and may it have the camera?
func _spot() -> void:
	var s: Dictionary = world.mission_info.get("scene", {})
	if s.is_empty() or int(s.n) == _n:
		return
	_n = int(s.n)
	var secs := 0.0
	for shot: Dictionary in s.shots:
		secs += float(shot.secs)
	var taken := world.pilot != null and (world.pilot.vehicle != null or world.pilot.body != null)
	if taken or world.time - float(s.t) > LATE or world.cam.path != null or (world.photo and world.photo.active) or (world.god and world.god.active):
		return
	_shots = s.shots
	_paths.clear()
	for shot: Dictionary in _shots:
		_paths.append(null if RoundRide.rides(shot) else CameraPath.parse(String(shot.path)))
	_title = s.get("title", [])
	_seat = int(s.get("seat", 0))
	_i = 0
	# (word of it takes a moment to arrive, and what the script has timed to it goes by the battle's clock)
	var late := world.time - float(s.t)
	_t = late if late > 0.0 and late < 1.0 else 0.0
	_age = _t
	_long = secs
	_at = _shots[0].get("at", world.cam.focus_pos)
	if not playing:  # (one film cutting into another: the view to go back to is the player's, not the last film's)
		_saved = PilotView.take_camera(world)
	playing = true
	if world.fog:
		world.fog.set_filmed(true)
	UnitSilhouette.filmed = true
	_cut()


func _process(scaled: float) -> void:
	if world.cam == null or world.hud == null:
		return
	_spot()
	var dt := scaled / Engine.time_scale if Engine.time_scale > 0.0001 else 0.0
	_dark = maxf(0.0, _dark - dt)
	if playing:
		_age += dt
		_t += dt
		while playing and _t >= float(_shots[_i].secs):
			_t -= float(_shots[_i].secs)
			_i += 1
			if _i >= _shots.size():
				_finish()
			else:
				_cut()
		if playing:
			_place(dt)
	if _blind == 1:
		_hurry_men(false)
	_blind = maxi(_blind - 1, 0)
	_cover.visible = _blind > 0 or (playing and _i == 0 and _age < SETTLE)
	_art.visible = playing or _dark > 0.0 or _seated()
	if _art.visible:
		_art.queue_redraw()


## The view jumps to somewhere else. What is carried over from one frame to the
## next belongs to the last shot: its light would hang in the air of the new one
## for half a second. And smoke nobody was looking at has stood still
## meanwhile, so a fire minutes old would begin smoking as the shot does.
## (The very first frame is hidden: it is still smoothed and blurred from the
## last shot's, with what stands there not drawn in yet.)
func _cut() -> void:
	_blind = 2
	_cover.visible = true
	_hurry_men(true)
	if _ride != null:
		_ride.queue_free()
		_ride = null
	if playing and RoundRide.rides(_shots[_i]):
		_ride = RoundRide.new()
		world.add_child(_ride)
		_ride.start(world, _shots[_i])
	if world.atmo:
		world.atmo.cut()
	if world.fx and world.fx.vfx:
		world.fx.vfx.fire_views.catch_up()


## While the picture is dark between two shots, the men standing where the next
## one looks are made in full, however long the frame: made a step at a time as
## in play, those nearest the lens stood as plain grey figures until theirs came.
func _hurry_men(on: bool) -> void:
	if world.soldier_view != null:
		world.soldier_view.hurry = on


func _seated() -> bool:
	return world.pilot != null and world.pilot.vehicle != null


func _place(dt: float) -> void:
	var shot := _shots[_i] as Dictionary
	if _ride != null:
		var seen := _ride.place(_t, dt)
		_at = _ride.focus()
		_film(seen, float(shot.get("fov", 52.0)), seen.origin - seen.basis.z * 20.0)
		return
	var pose := _paths[_i].sample(_t)
	var on: Entity = world.entity(int(shot.get("on", 0)))
	if is_instance_valid(on):
		# (where it's drawn, between the ticks; lost, the shot stays with where it was)
		var v := on as Vehicle
		_at = (v.global_transform * v.draw_offset()).origin if v != null else on.position
	elif shot.has("at"):
		_at = shot.at
	var look := Basis.from_euler(Vector3(deg_to_rad(pose[3]) + _sway.get_noise_2d(_age * 2.0, 0.0) * SWAY * 2.0, pose[4] + _sway.get_noise_2d(0.0, _age * 2.0) * SWAY * 2.0,
		_sway.get_noise_2d(_age * 2.0, 50.0) * SWAY))
	var to := Vector3(_at.x + pose[0], 0.0, _at.z + pose[1])
	to.y = (_at.y if shot.get("air", false) else world.ground_y(to)) + float(shot.get("up", 1.6))  # ("air": measured from the aircraft it's on)
	var from := to + look.z * pose[2]
	from.y = maxf(from.y, world.ground_y(from) + EYE)
	_film(Transform3D(look, from), float(shot.get("fov", 42.0)), to)


func _film(from: Transform3D, fov: float, to: Vector3) -> void:
	var cam := world.cam.cam
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	cam.near = 0.1
	cam.fov = fov
	cam.global_transform = from
	world.cam.focus_pos = Vector3(to.x, 0.0, to.z)  # (what follows the view, the haze and the sand among them, goes by this)
	Sfx.ear = Vector3.INF


func _finish() -> void:
	playing = false
	_dark = CUT
	if world.fog:
		world.fog.set_filmed(false)
	UnitSilhouette.filmed = false
	_cut()
	PilotView.give_camera_back(world, _saved)
	var focus: Variant = world.mission_info.get("focus")
	if focus is Vector3 and _seat != 0:
		world.cam.focus(focus)
	else:
		world.cam.focus(_at)
	var v := world.entity(_seat) as Vehicle
	if v != null and not v.gone and world.local_team >= 0 and v.owner_peer == world.local_peer:
		world.send_cmd({"t": "pilot", "vehicle": _seat})


func _input(ev: InputEvent) -> void:
	if not playing or _age < 0.4 or Keys.console_open:
		return
	var key := ev as InputEventKey
	var btn := ev as InputEventMouseButton
	if (key and key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]) or (btn and btn.pressed and btn.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_finish()


# --- what's drawn over it --------------------------------------------------------------

func _draw_art() -> void:
	var sz := _art.size
	if _dark > 0.0:
		_art.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, clampf(_dark / CUT, 0.0, 1.0)))
	if not playing:
		if _seated():
			_draw_orders(sz)
			_draw_net(sz, sz.y * 0.8)
		return
	var shut := 1.0 if UiMotion.reduced() else smoothstep(0.0, 1.0, minf(_age, _long - _age) / BAR_IN)
	var bar := roundf(sz.y * BAR * shut)
	_art.draw_rect(Rect2(0, 0, sz.x, bar), Color.BLACK)
	_art.draw_rect(Rect2(0, sz.y - bar, sz.x, bar), Color.BLACK)
	# (up out of the dark at the start of it: slowly at the opening, a blink in mid-battle)
	var up := 1.2 if not _title.is_empty() else CUT
	if _age < SETTLE + up:
		_art.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, clampf(1.0 - (_age - SETTLE) / up, 0.0, 1.0)))
	_draw_title(sz)
	_draw_net(sz, sz.y * (1.0 - BAR) - 78.0)
	var hint := "SPACE  SKIP"
	UiKit.mono_at(_art, Vector2(sz.x - UiKit.mono_w(hint, 11) - 28.0, sz.y - bar * 0.4), hint, 11, UiKit.fa(UiKit.DIM, 0.7 * shut))


## The place and the hour, typed on a line at a time low on the left, the
## first of them large.
func _draw_title(sz: Vector2) -> void:
	if _title.is_empty() or _age > 9.5:
		return
	var out := 1.0 - smoothstep(8.7, 9.5, _age)
	var x := roundf(sz.x * 0.055)
	var y := roundf(sz.y * 0.62)
	var at := 1.3
	for i: int in _title.size():
		var line := String(_title[i])
		var big := 46 if i == 0 else 15
		var n := line.length() if UiMotion.reduced() else clampi(int((_age - at) * 26.0), 0, line.length())
		if n > 0:
			if i == 0:
				UiKit.caps_at(_art, Vector2(x, y), line.to_upper().substr(0, n), big, UiKit.fa(UiKit.TEXT, out))
			else:
				UiKit.mono_at(_art, Vector2(x + 2.0, y), line.to_upper().substr(0, n), big, UiKit.fa(UiKit.TEXT, 0.85 * out))
		at += line.length() / 26.0 + 0.15
		y += 34.0 if i == 0 else 23.0


## What's being said on the command net, as a film's subtitle.
func _draw_net(sz: Vector2, y: float) -> void:
	var said: Array = world.hud.radio.speaking()
	if said.is_empty():
		return
	var a := float(said[2])
	var who := String(said[0]).to_upper()
	UiKit.caps_at(_art, Vector2(sz.x * 0.5 - UiKit.caps_w(who, 12) * 0.5, y), who, 12, UiKit.fa(UiKit.ACCENT, a))
	for ln: Variant in MapSymbols.wrap(String(said[1]), 17, 500, minf(820.0, sz.x * 0.7)):
		y += 24.0
		UiKit.text_f(_art, UiKit.font(500), Vector2(sz.x * 0.5 - UiKit.text_width(String(ln), 17, 500) * 0.5, y), String(ln), 17, UiKit.fa(UiKit.TEXT, a))


## From the seat: the objective in hand and how far off it is.
func _draw_orders(sz: Vector2) -> void:
	var y := 34.0
	for o: Variant in world.mission_info.get("objs", []):
		if int(o[2]) != MissionDirector.ACTIVE or bool(o[7]):
			continue
		var line := String(o[1])
		if String(o[6]) != "":
			line += "   " + String(o[6])
		if o[4] is Vector3:
			line += "   %d M" % int(Defs.flat((o[4] as Vector3) - world.pilot.vehicle.position).length())
		UiKit.caps_at(_art, Vector2(sz.x * 0.5 - UiKit.caps_w(line, 13) * 0.5, y), line, 13, UiKit.TEXT)
		y += 20.0
