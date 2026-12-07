class_name CommanderView
extends Node
## The player's end of his commander on the field (`CommanderBody`): the
## camera at his shoulder or behind his eyes, the mouse turning his head, his
## keys read into what his hands are doing (`Pilot.controls`, the same keys a
## vehicle is driven with), and what he'd know of himself on the glass
## (`CommanderHud`).
##
## The map's camera, orders and interface stand down while the player is in
## him, as they do in a vehicle's seat (`PilotView`), and come back as they
## were when he leaves him or loses him.

const SHOULDER := &"Shoulder"
const EYES := &"Eyes"
const VIEWS: Array[StringName] = [SHOULDER, EYES]
const PITCH_MOST := 1.3
const FOV := 70.0

var pilot: Pilot
var world: World
var s: Soldier
var view_i := 0
var hud: CommanderHud
## A test's hands instead of the keys (--pilot-hold): {"throttle", "strafe",
## "lift", "aim" (where he looks, a bearing on the map, radians to the left of
## up it), "pitch", "fire", "missile" (reload), "smoke" (a grenade)}.
var test_hold := {}
var _saved := {}
var _was_chute := false


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)


## What the view in use is called (`SHOULDER`, `EYES`).
func view_name() -> StringName:
	return VIEWS[view_i]


func enter(soldier: Soldier) -> void:
	if s != null:
		leave()
	s = soldier
	view_i = 0
	test_hold = {}
	_was_chute = false  # (_process looks down the descent once he's known to be under his canopy)
	var cam := world.cam.cam
	_saved = {"cam": cam.transform, "fov": cam.fov, "near": cam.near, "mouse": Input.mouse_mode,
		"hud": world.hud.root.visible if world.hud else false,
		"director": world.director.active if world.director else false}
	world.cam.leave_mount()
	world.cam.stop_follow()
	world.cam.stop_shadow()
	if world.director:
		world.director.active = false
	if world.input:
		world.input.suspend(true)
	world.cam.suspend(true)
	if world.hud:
		world.hud.root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud = CommanderHud.new()
	hud.cv = self
	add_child(hud)
	set_process(true)
	set_process_unhandled_input(true)
	_place()


func leave() -> void:
	if s == null:
		return
	set_process(false)
	set_process_unhandled_input(false)
	if hud:
		hud.queue_free()
		hud = null
	var was := s
	s = null
	var cam := world.cam.cam
	cam.transform = _saved.cam
	cam.fov = float(_saved.fov)
	cam.near = float(_saved.near)
	Input.mouse_mode = _saved.mouse
	if world.hud:
		world.hud.root.visible = bool(_saved.hud)
	if world.director:
		world.director.active = bool(_saved.director)
	if world.input:
		world.input.suspend(false)
	world.cam.suspend(false)
	if is_instance_valid(was):
		was.hide_model = false
		if not was.gone:
			# the map again, over where he is (or fell)
			world.cam.focus(was.position)


func _typing() -> bool:
	return (world.hud != null and world.hud.typing) or Keys.capturing or Keys.console_open


func _process(_dt: float) -> void:
	if s == null or not is_instance_valid(s) or not s.is_inside_tree():
		return
	if world.winner >= 0:
		# the battle's over: out of him, for the end of it to be seen
		pilot.body_lost()
		return
	var aloft := CommanderBody.in_air(s)
	if aloft and not _was_chute:
		# under the canopy: looking down the way he's going
		pilot.controls.aim_pitch = -0.6
	elif _was_chute and not aloft:
		# his feet are down: eyes up from the ground to the fight
		pilot.controls.aim_pitch = 0.0
	_was_chute = aloft
	_read()
	_place()


static func _axis(plus: String, minus: String) -> float:
	return (1.0 if Keys.held(plus) else 0.0) - (1.0 if Keys.held(minus) else 0.0)


## His hands, from the keys held now: the vehicle keys, each doing for a man
## what comes nearest (forward and back, left and right as sidesteps, the
## climb key to run and the descend key to crouch, the trigger, the missile
## key to reload, the smoke key for a grenade).
func _read() -> void:
	var c := pilot.controls
	c.throttle = 0.0
	c.steer = 0.0
	c.strafe = 0.0
	c.lift = 0.0
	c.buttons = 0
	if not test_hold.is_empty():
		c.throttle = float(test_hold.get("throttle", 0.0))
		c.strafe = float(test_hold.get("strafe", 0.0))
		c.lift = float(test_hold.get("lift", 0.0))
		if test_hold.has("aim"):
			c.aim_yaw = float(test_hold.aim)
		c.aim_pitch = float(test_hold.get("pitch", c.aim_pitch))
		for pair: Array in [["fire", PilotInput.FIRE], ["missile", PilotInput.MISSILE], ["smoke", PilotInput.SMOKE]]:
			if test_hold.has(String(pair[0])):
				c.buttons |= int(pair[1])
		return
	if _typing():
		return
	c.throttle = _axis("pilot_fwd", "pilot_back")
	c.strafe = _axis("pilot_right", "pilot_left")
	c.lift = _axis("pilot_up", "pilot_down")
	for pair: Array in [["pilot_fire", PilotInput.FIRE], ["pilot_missile", PilotInput.MISSILE], ["pilot_smoke", PilotInput.SMOKE]]:
		if Keys.held(String(pair[0])):
			c.buttons |= int(pair[1])


func _unhandled_input(ev: InputEvent) -> void:
	if s == null:
		return
	if ev is InputEventMouseMotion:
		var rel := (ev as InputEventMouseMotion).relative * (PilotView.MOUSE_RAD * world.cam.cam.fov / 60.0)
		look(-rel.x, -rel.y)
		return
	if not ev.is_pressed() or ev.is_echo() or _typing():
		return
	if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_ESCAPE:
		# back to the map: he stays where he stands, his own man till the player returns
		pilot.release()
		get_viewport().set_input_as_handled()
		return
	match Keys.action_for(ev, ["commander_leave", "pilot_exit", "pilot_view"]):
		"commander_leave":
			pilot.release()
		"pilot_exit":
			# the key that hands a vehicle back is the one that takes one
			var seat := boardable()
			if seat != null:
				pilot.request(seat)
		"pilot_view":
			next_view()
		_:
			return
	get_viewport().set_input_as_handled()


## Turn his head: left and up are positive (radians).
func look(left: float, up: float) -> void:
	var c := pilot.controls
	c.aim_yaw = wrapf(c.aim_yaw + left, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + up, -PITCH_MOST, PITCH_MOST)


func next_view(to := &"") -> void:
	view_i = VIEWS.find(to) if to != &"" and to in VIEWS else (view_i + 1) % VIEWS.size()
	_place()


## The way he's looking.
func aim_dir() -> Vector3:
	return CommanderBody.aim_dir(pilot.controls)


## The vehicle of his side he's near enough to climb into, if any (the
## nearest): what the host will let him take.
func boardable() -> Vehicle:
	if s == null or CommanderBody.in_air(s) or s.life != Soldier.Life.ALIVE:
		return null
	var best: Vehicle = null
	var best_gap := CommanderBody.REACH
	for v: Vehicle in world.vehicles:
		if v.gone or v.team != s.team or v.piloted or v.hp <= 0.0:
			continue
		if absf(v.position.y - s.position.y) > 6.0:
			continue
		var gap := v.hull_gap(s.position)
		if gap <= best_gap:
			best_gap = gap
			best = v
	return best


## Where he is drawn this frame.
func drawn() -> Vector3:
	return (s.global_transform * s.body_offset).origin


## How high his eyes are as he stands now.
func eye_height() -> float:
	return 0.95 if s.posture == Soldier.Post.CROUCH else (0.32 if s.posture == Soldier.Post.PRONE else 1.5)


func _place() -> void:
	var cam := world.cam.cam
	var at := drawn()
	var aim := aim_dir()
	var head := at + Vector3.UP * (eye_height() + 0.12)
	var eye := head
	var inside := view_name() == EYES
	if CommanderBody.in_air(s) and not inside:
		# behind and above him, far enough back to have the whole canopy over
		# him on the glass (Paradrop.Canopy), looking down the descent
		eye = at + Vector3.UP * (Paradrop.LINE * 0.55) - aim * (Paradrop.LINE + Paradrop.CANOPY_R * 2.0)
	elif not inside:
		# over his right shoulder
		var right := aim.cross(Vector3.UP).normalized()
		eye = head + right * 0.6 + Vector3.UP * 0.3 - aim * 3.3
		# (a bank behind him: the camera comes in to his side of it)
		var hit: Dictionary = world.terrain.ray_ground(head, eye) if world.terrain != null else {}
		if not hit.is_empty():
			eye = head.lerp(hit.position, 0.85)
	else:
		eye = head + Defs.flat(aim).normalized() * 0.12
	if not inside:
		eye.y = maxf(eye.y, world.ground_y(eye) + 0.25)
	cam.global_transform = Transform3D(Basis.looking_at(aim, Vector3.UP), eye)
	cam.fov = FOV
	cam.near = 0.1
	s.hide_model = inside
	if inside and s.model != null:
		s.model.visible = false
	# what follows the commander's camera about (sound, detail) follows him
	world.cam.focus_pos = Vector3(s.position.x, 0.0, s.position.z)
