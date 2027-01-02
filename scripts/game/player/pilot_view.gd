class_name PilotView
extends Node
## The player's end of a vehicle he has the controls of: his keys and mouse
## read into what his hands are doing (`Pilot.controls`), the camera put where
## his head is, and the instruments in front of him (`PilotHud`).
##
## The commander's camera, orders and interface stand down while he's in the
## seat, the way photo mode stands them down, and come back as they were.
##
## The mouse lays the sight. The gun follows it at its own pace, so in the
## outside and hatch views the two can be apart (the HUD marks where the gun
## really points); through the gunner's sight he sees what the gun sees.
##
## In anything that flies the mouse is where he looks and the nose follows it
## (`PilotInput.FOLLOW`: the pedals are the sight's), with the keys flying her
## relative to the nose, as most games on a keyboard and mouse fly a
## helicopter. A car's or a boat's camera drifts back in behind her when the
## mouse is let alone and she's under way, as a driver looks where he's going.
##
## On the ground the camera rides the hull up and down on a spring
## (`_ride`): a tracked hull bridges a ridge or a rut with its length rather
## than lifting its whole weight over every crest, and a crewman's head or a
## stabilised sight soaks up what's left, so he feels the ground go by without
## the view being thrown about by it.
##
## From the seat he's inside a modelled cab (`VehicleInterior`) that goes with
## the hull: it pitches, leans and shakes, and his head goes part of the way
## with it (`HEAD_TILT`). His own gun and shells landing near knock the view
## (`jolt`), unless the shake is switched off in Settings.

const OUTSIDE := &"Outside"
const SEAT := &"Seat"
const SIGHT := &"Sight"
const HATCH := &"Hatch"
const SIGHT_FOV := [38.0, 14.0, 6.0]
const MOUSE_RAD := 0.0022  # radians a pixel of mouse at a 60 degree field of view


## Radians a pixel of mouse turns the look across and up, at a field of view
## of `fov` degrees, as the player has set it (Settings: sensitivity, invert).
static func look_per_pixel(fov: float) -> Vector2:
	var k := MOUSE_RAD * float(Settings.get_v("look_sens")) * fov / 60.0
	return Vector2(k, -k if bool(Settings.get_v("look_invert")) else k)
const PITCH_MOST := 1.3
const TURN_RATE := 1.6  # how fast the turn keys swing the view in the air (rad/s)
const CENTRE_AFTER := 1.2  # the mouse let alone this long, a moving car's camera comes back behind her (s)
const CENTRE_RATE := 1.8  # and how fast it swings in (rad/s, at most)

var pilot: Pilot
var world: World
var v: Vehicle
var views: Array[StringName] = []
var view_i := 0
var zoom_i := 0
var chase := 1.0  # the outside view's distance, as a multiple of its usual
var hover := true
var hud: PilotHud
## A test's hands instead of the keys (--pilot-hold): {"throttle", "steer",
## "strafe", "lift", "aim" (the sight's bearing off the hull's), "pitch",
## "fire", "fire2", "missile", "smoke", "brake", "hover"}.
var test_hold := {}
var _saved := {}
var _hull_yaw := 0.0
var _still_t := 0.0  # since the mouse last moved (s)
var _ride_y := NAN  # the height the camera rides the hull at (`_ride`); NAN: not yet
var _ride_vy := 0.0  # and how fast it's moving (m/s)
## The cab round him in the seat (null: he sits in the open, or hasn't been in the seat yet).
var interior: VehicleInterior
var _jolt := Vector3.ZERO  # how far the view is knocked off his line (pitch, yaw, roll, rad), springing back
var _jolt_v := Vector3.ZERO
var _shiver := 0.0  # the engine's clock
## The controls card (the help key): every key this vehicle answers to.
var card := false
var pad := TrackpadStick.new()  # two fingers drive her, a pinch zooms or brings up the actions
var _unpinched := [1.0, 0]  # the chase camera's reach and the sight's step as a pinch began
var actions: HudHandActions  # the keys' actions as buttons, while they're up
## The sight's line as he sees it down this view (where his eye is, which way
## it looks), and how far along it the sight is on something (`ranged`).
var sight_from := Vector3.ZERO
var sight_dir := Vector3.FORWARD
var sight_range := SIGHT_FAR
const SIGHT_FAR := 400.0  # nothing on the sight line nearer than this: the gun is laid for here


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)


## What the view in use is called (`OUTSIDE`, `SEAT`, `SIGHT`, `HATCH`).
func view_name() -> StringName:
	return views[view_i] if view_i < views.size() else OUTSIDE


static func armed(vehicle: Vehicle) -> bool:
	var d := vehicle.vdef
	return bool(d.get("cannon", false)) or String(d.get("mg", "")) != "" or d.has("art") or d.has("atgm") or d.has("sam") or int(d.get("rockets", 0)) > 0


## Hands the battle camera to a first-person view (this one, CommanderView):
## the map camera lets go of whatever it rode or followed, and it, the
## director, the player's orders and the HUD stand down, with the mouse
## captured for looking. Returns how they were, for give_camera_back.
static func take_camera(w: World) -> Dictionary:
	var cam := w.cam.cam
	var saved := {"cam": cam.transform, "fov": cam.fov, "near": cam.near, "mouse": Input.mouse_mode,
		"hud": w.hud.root.visible if w.hud else false,
		"director": w.director.active if w.director else false}
	w.cam.leave_mount()
	w.cam.stop_follow()
	w.cam.stop_shadow()
	if w.director:
		w.director.active = false
	if w.input:
		w.input.suspend(true)
	w.cam.suspend(true)
	if w.hud:
		w.hud.root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	return saved


## Puts the camera, mouse, HUD, director and orders back as take_camera found
## them.
static func give_camera_back(w: World, saved: Dictionary) -> void:
	var cam := w.cam.cam
	cam.transform = saved.cam
	cam.fov = float(saved.fov)
	cam.near = float(saved.near)
	Input.mouse_mode = saved.mouse
	if w.hud:
		w.hud.root.visible = bool(saved.hud)
	if w.director:
		w.director.active = bool(saved.director)
	if w.input:
		w.input.suspend(false)
	w.cam.suspend(false)


func enter(vehicle: Vehicle) -> void:
	if v != null:
		leave()
	v = vehicle
	views = [OUTSIDE, SEAT]
	if armed(v):
		views.append(SIGHT)
	if not v.is_heli():
		views.append(HATCH)
	view_i = 0
	zoom_i = 0
	chase = 1.0
	hover = true
	card = false
	pad.reset()
	_still_t = 0.0
	test_hold = {}
	_ride_y = NAN
	_jolt = Vector3.ZERO
	_jolt_v = Vector3.ZERO
	_hull_yaw = v.rotation.y
	_saved = take_camera(world)
	hud = PilotHud.make(self)
	add_child(hud)
	VehicleInterior.prepare(v)
	set_process(true)
	set_process_unhandled_input(true)
	_place()


func leave() -> void:
	if v == null:
		return
	set_process(false)
	set_process_unhandled_input(false)
	Keys.untouch_all()
	if is_instance_valid(actions):
		actions.queue_free()
		actions = null
	if hud:
		hud.queue_free()
		hud = null
	if interior:
		interior.queue_free()
		interior = null
	Sfx.cabin_listening(false)
	var was := v
	v = null
	if is_instance_valid(was) and was.model:
		was.model.visible = true
	give_camera_back(world, _saved)
	if is_instance_valid(was) and not was.gone:
		world.cam.focus(was.position)


func _typing() -> bool:
	return (world.hud != null and world.hud.typing) or Keys.capturing or Keys.console_open


func _process(dt: float) -> void:
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	if world.winner >= 0:
		# the battle's over: out of the seat, for the end of it to be seen
		pilot.vehicle_lost()
		return
	_read()
	_place(dt)


static func _axis(plus: String, minus: String) -> float:
	return (1.0 if Keys.held(plus) else 0.0) - (1.0 if Keys.held(minus) else 0.0)


## Whether the sight turns with the hull: from a driver's seat, where his
## head turns with the vehicle he's sitting in, and in a vehicle with nothing
## to lay. Otherwise the sight stays on its bearing while the hull turns under
## it, as a gunner's does. (In the air it's the other way about: the nose
## turns to the sight.)
func sight_rides_hull() -> bool:
	return not v.is_heli() and (view_name() == SEAT or not armed(v))


## Whether the camera of a car or boat she's driving should come round behind
## her: an armed one under way, seen from outside, the mouse let alone a while.
func _centring() -> bool:
	return view_name() == OUTSIDE and not v.is_heli() and not v.is_tracked() and armed(v) \
			and _still_t > CENTRE_AFTER and absf(v.speed) > 2.0


## His hands, from the keys held now.
func _read() -> void:
	var c := pilot.controls
	var turned := wrapf(v.rotation.y - _hull_yaw, -PI, PI)
	_hull_yaw = v.rotation.y
	if sight_rides_hull():
		c.aim_yaw = wrapf(c.aim_yaw + turned, -PI, PI)
	c.throttle = 0.0
	c.steer = 0.0
	c.strafe = 0.0
	c.lift = 0.0
	c.buttons = PilotInput.HOVER if hover else 0
	if not test_hold.is_empty():
		c.throttle = float(test_hold.get("throttle", 0.0))
		c.steer = float(test_hold.get("steer", 0.0))
		c.strafe = float(test_hold.get("strafe", 0.0))
		c.lift = float(test_hold.get("lift", 0.0))
		if test_hold.has("aim"):
			c.aim_yaw = v.rotation.y + float(test_hold.aim)
		c.aim_pitch = float(test_hold.get("pitch", c.aim_pitch))
		c.buttons = 0
		for pair: Array in [["fire", PilotInput.FIRE], ["fire2", PilotInput.FIRE2], ["missile", PilotInput.MISSILE],
				["smoke", PilotInput.SMOKE], ["brake", PilotInput.BRAKE], ["hover", PilotInput.HOVER]]:
			if test_hold.has(String(pair[0])):
				c.buttons |= int(pair[1])
		return
	if _typing():
		return
	var dt := get_process_delta_time()
	_still_t += dt
	pad.tick(dt)
	for pair: Array in [["pilot_fire", PilotInput.FIRE], ["pilot_fire2", PilotInput.FIRE2], ["pilot_missile", PilotInput.MISSILE],
			["pilot_smoke", PilotInput.SMOKE]]:
		if Keys.held(String(pair[0])):
			c.buttons |= int(pair[1])
	if _at_buttons():
		c.buttons &= ~(PilotInput.FIRE | PilotInput.FIRE2)
	if v.is_heli():
		# the keys fly her relative to her nose, and the nose follows the
		# sight unless he's holding it to look about
		c.throttle = clampf(_axis("fly_fwd", "fly_back") + pad.throttle, -1.0, 1.0)
		c.strafe = clampf(_axis("fly_right", "fly_left") + pad.steer, -1.0, 1.0)
		c.lift = _axis("fly_up", "fly_down")
		var turn := _axis("fly_turn_left", "fly_turn_right")
		if turn != 0.0:
			look(turn * TURN_RATE * dt, 0.0)
		if not Keys.held("fly_free_look"):
			c.buttons |= PilotInput.FOLLOW
	else:
		c.throttle = clampf(_axis("drive_fwd", "drive_back") + pad.throttle, -1.0, 1.0)
		c.steer = clampf(_axis("drive_right", "drive_left") + pad.steer, -1.0, 1.0)
		if Keys.held("drive_brake"):
			c.buttons |= PilotInput.BRAKE
		if _centring() and not c.has(PilotInput.FIRE):
			var off := wrapf(v.rotation.y + (PI if v.speed < 0.0 else 0.0) - c.aim_yaw, -PI, PI)
			var easing := clampf((_still_t - CENTRE_AFTER) * 2.0, 0.0, 1.0)
			c.aim_yaw = wrapf(c.aim_yaw + clampf(off, -CENTRE_RATE * dt, CENTRE_RATE * dt) * easing, -PI, PI)


func _unhandled_input(ev: InputEvent) -> void:
	if v == null:
		return
	var cam := world.cam.cam
	if ev is InputEventMouseMotion:
		var rel := (ev as InputEventMouseMotion).relative * look_per_pixel(cam.fov)
		look(-rel.x, -rel.y)
		if rel.length_squared() > 0.0:
			_still_t = 0.0
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		var b := (ev as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_WHEEL_UP or b == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1 if b == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
			return
	if ev is InputEventMagnifyGesture:
		# a pinch: the sight's magnification (or the chase camera's reach);
		# the fingers drawn hard together bring up the actions
		if not pad.pinching():
			_unpinched = [chase, zoom_i]
		var steps := pad.pinch((ev as InputEventMagnifyGesture).factor)
		if steps == TrackpadStick.TOGETHER:
			# (it wasn't a zoom after all: the view goes back to where it was)
			chase = _unpinched[0]
			zoom_i = _unpinched[1]
			_pinched_in()
		elif steps != 0:
			for i in absi(steps):
				zoom(signi(steps))
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventPanGesture:
		if TrackpadStick.on():
			pad.slide((ev as InputEventPanGesture).delta)
		get_viewport().set_input_as_handled()
		return
	if not ev.is_pressed() or ev.is_echo() or _typing():
		return
	if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_ESCAPE:
		pilot.release()
		get_viewport().set_input_as_handled()
		return
	if act(Keys.action_for(ev, ["pilot_exit", "pilot_view", "pilot_zoom", "fly_hover", "pilot_mark", "help"])):
		get_viewport().set_input_as_handled()



## The keys' actions as buttons (HudHandActions), or with the trackpad tools
## off just the way back to the map.
func _pinched_in() -> void:
	if not TrackpadStick.on():
		pilot.release()
	elif not is_instance_valid(actions):
		actions = HudHandActions.open(self, world, hud, act, pilot.release)


## Whether the pointer is on those buttons, so a click isn't a trigger.
func _at_buttons() -> bool:
	return is_instance_valid(actions)


## Does one of the actions a key press means here: true if ID was one.
func act(id: String) -> bool:
	match id:
		"pilot_exit":
			pilot.release()
		"pilot_mark":
			mark()
		"help":
			card = not card
		"pilot_view":
			next_view()
		"pilot_zoom":
			zoom_i = (zoom_i + 1) % SIGHT_FOV.size()
		"fly_hover":
			if v.is_heli():
				hover = not hover
		_:
			return false
	return true


## The player marks what the view's middle is on, for his side
## (`FieldMarks`): never his own vehicle, nor his own commander aboard.
func mark() -> Dictionary:
	var own: Array = [v]
	if pilot.body != null:
		own.append(pilot.body)
	return FieldMarks.mark(world, world.cam.cam, own)


## Turn the sight: left and up are positive (radians).
func look(left: float, up: float) -> void:
	var c := pilot.controls
	c.aim_yaw = wrapf(c.aim_yaw + left, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + up, -PITCH_MOST, PITCH_MOST)


func next_view(to := &"") -> void:
	view_i = views.find(to) if to != &"" and to in views else (view_i + 1) % views.size()
	_place()


## The wheel: the sight's magnification through the sight, how far back the
## camera stands outside.
func zoom(dir: int) -> void:
	if view_name() == SIGHT:
		zoom_i = clampi(zoom_i + dir, 0, SIGHT_FOV.size() - 1)
	else:
		chase = clampf(chase * (0.87 if dir > 0 else 1.15), 0.5, 3.0)


## The way the sight looks (where the gun is asked to point).
func aim_dir() -> Vector3:
	var c := pilot.controls
	return Basis(Vector3.UP, c.aim_yaw) * Vector3(0.0, sin(c.aim_pitch), -cos(c.aim_pitch))


## The gun laid on what the sight is on (`hands` changed to suit). His eye
## isn't where the gun is: from the hatch it's a metre above the barrel, from
## outside several metres above and behind it, so a gun laid parallel to his
## line of sight passes a metre or more under what he has in the middle of it,
## into the ground short of a man lying down or below a man standing. Like a
## tank's fire control, the gun is laid instead from its own muzzle onto the
## point he's looking at, at the range his sight line meets something
## (`ranged`). Not for aircraft (the nose follows the sight) or guns laid by
## range (artillery: the sight's height is the range).
func lay(hands: PilotInput) -> void:
	if not lays():
		return
	var to := sight_from + sight_dir * sight_range - _muzzle()
	if Defs.flat(to).length() < 6.0:
		return  # (too close to lay on: the gun's own muzzle is nearly there)
	var laid := bearing(to)
	hands.aim_yaw = laid.x
	hands.aim_pitch = laid.y
	hands.snap()


## The sight's bearing and elevation (as `PilotInput` holds them) that point
## along `to`: the inverse of `aim_dir`.
static func bearing(to: Vector3) -> Vector2:
	return Vector2(atan2(-to.x, -to.z), atan2(to.y, Defs.flat(to).length()))


## Where the gun really points, to show it on the glass: as far out along its
## line as the sight is on something, so that once the turret has come round
## the gun's mark sits on the sight's.
func gun_mark() -> Vector3:
	if not lays():
		return drawn().origin + (v.turret_pos() - v.position) + v.pilot_aim_dir() * SIGHT_FAR
	var muzzle := _muzzle()
	return muzzle + v.pilot_aim_dir() * muzzle.distance_to(sight_from + sight_dir * sight_range)


## The laid gun's muzzle, where the vehicle is drawn.
func _muzzle() -> Vector3:
	var m := v.barrel_tip() if bool(v.vdef.get("cannon", false)) else v.weapon_muzzle("mg")
	return m + drawn().origin - v.position


func lays() -> bool:
	return is_instance_valid(v) and not v.is_air() and not v.vdef.has("art") and armed(v)


## How far along a line of sight the first thing on it is - the ground, a
## wall, a hull or a man in view - out to `SIGHT_FAR`: what the gunner's laser
## would read off it.
func ranged(from: Vector3, dir: Vector3) -> float:
	var far := SIGHT_FAR
	var end := from + dir * far
	var q := PhysicsRayQueryParameters3D.create(from, end, Combat.MASK)
	var ex: Array[RID] = []
	ex.assign(v.get_exclude())
	q.exclude = ex
	var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		far = from.distance_to(hit.position)
	# the ground: walked out along the line a stride at a time (a flat
	# scenario field has no hills for the terrain's own ray to meet)
	var step := GROUND_STEP
	var d := step
	while d < far:
		var p := from + dir * d
		if p.y < world.ground_y(p):
			var lo := d - step
			var hi := d
			for i in 6:
				var mid := (lo + hi) * 0.5
				var q2 := from + dir * mid
				if q2.y < world.ground_y(q2):
					hi = mid
				else:
					lo = mid
			far = hi
			break
		d += step
	# men are no bodies a ray can strike: the nearest one standing in the line
	for s: Soldier in world.soldiers:
		if s.gone or s.life == Soldier.Life.HIDDEN or is_instance_valid(s.riding) or not s.is_visible_in_tree():
			continue
		var c := s.center_point()
		var along := (c - from).dot(dir)
		if along < 1.0 or along >= far:
			continue
		if (from + dir * along).distance_to(c) < MAN_ROOM + (0.35 if s.posture == Soldier.Post.STAND else 0.0):
			far = along
	return far


const GROUND_STEP := 1.5  # the stride the line is walked out along to find the ground (m)
const MAN_ROOM := 0.5  # how near the sight line a man's middle is for the sight to be on him (m)


## Where the vehicle is drawn this frame.
func drawn() -> Transform3D:
	return v.global_transform * v.draw_offset()


## How long the camera takes to follow the hull up and down in each view (s):
## the driver's head goes with his seat most, the commander standing in the
## hatch rides it on his knees, and the gunner's sight is stabilised.
const RIDE_LAG := {SEAT: 0.14, HATCH: 0.18, SIGHT: 0.22, OUTSIDE: 0.25}
const RIDE_SLACK := 0.6  # the most the camera is let fall behind the hull, up or down (m)


## The height the camera rides at this frame, `dt` on, for a hull drawn at
## height `y`: what the ground under the hull's length would put it at,
## followed on a critically damped spring, so a crest or a rut is a lift and a
## settle rather than a jolt. Over even ground, up a slope or down one, it's
## where the hull is. Aircraft and boats ride as they are (they're no jolts
## to soak up: a boat's swell is in her model's roll).
func _ride(y: float, dt: float) -> float:
	if v.is_heli() or v.is_air() or v.is_boat():
		_ride_y = NAN
		return y
	var want := y + bed_shift()
	if is_nan(_ride_y) or absf(_ride_y - want) > 4.0:
		_ride_y = want  # (just in, or she's been put somewhere else)
		_ride_vy = 0.0
	var next := smooth_damp(_ride_y, _ride_vy, want, float(RIDE_LAG.get(view_name(), 0.25)), dt)
	_ride_y = clampf(next.x, want - RIDE_SLACK, want + RIDE_SLACK)
	_ride_vy = next.y
	return _ride_y


## How far the ground under the hull's whole length stands above or below the
## ground under its middle, where she's put (m): a hull rests on its tracks or
## wheels from end to end, so over a sharp crest it sits lower than the crest,
## in a sharp dip higher. Zero on even ground or a steady slope.
func bed_shift() -> float:
	var fwd := Defs.dir_of(v.rotation.y) * v._hull_size().z * 0.4
	var mid := world.ground_y(v.position)
	return (world.ground_y(v.position + fwd) + world.ground_y(v.position - fwd)) * 0.25 - mid * 0.5


## One step of a critically damped spring from `at` (moving at `vel`) toward
## `to`, settling in about `lag` seconds: the new place and speed, as
## (x, y). Stable at any frame time.
static func smooth_damp(at: float, vel: float, to: float, lag: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return Vector2(at, vel)
	var w := 2.0 / maxf(lag, 0.001)
	var x := w * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var off := at - to
	var pull := (vel + w * off) * dt
	return Vector2(to + (off + pull) * e, (vel - w * pull) * e)


const HEAD_TILT := 0.6  # how much of the hull's tilt a driver's head goes with
const SEAT_FOV := 78.0  # wide enough for the dials to be in the foot of the view with his eyes on the road
const JOLT_SPRING := 190.0
const JOLT_DAMP := 15.0
const JOLT_MOST := Vector3(0.12, 0.06, 0.07)


## Knocks the view: `by` is how hard, as (pitch, yaw, roll) in rad/s.
func jolt(by: Vector3) -> void:
	if Settings.get_v("shake"):
		_jolt_v += by


## Her own gun has gone, along `dir`: the hull is driven back under him.
func gun_fired(dir: Vector3) -> void:
	var off := wrapf(bearing(dir).x - v.rotation.y, -PI, PI)
	jolt(Vector3(cos(off) * 1.0, 0.0, sin(off) * 0.7) * (0.5 if view_name() == SIGHT else 1.0))


## Something has burst at `p` (`size` as Fx.explosion has it): behind armour a
## near one is a slam through the hull, further off nothing.
func blast_near(p: Vector3, size: float) -> void:
	if view_name() == OUTSIDE:
		return
	var from := v.position - p
	var reach := 6.0 + 9.0 * size
	var near := 1.0 - from.length() / reach
	if near <= 0.0:
		return
	var hard := pow(near, 1.3) * clampf(size, 0.4, 1.6) * (0.6 if v.weight() >= 2 else 1.0)
	var away := Basis(Vector3.UP, -v.rotation.y) * Defs.flat(from).normalized()
	jolt(Vector3(-away.z * 0.9 + 0.5, away.x * 0.4, -away.x * 1.0) * hard * 1.6)


## The knocks springing back, and in the seat the engine and the road felt
## through it: how far the view is off his line this frame.
func _shaken(dt: float) -> Vector3:
	if dt > 0.0:
		# (in steps short enough for the spring at any frame rate)
		var steps := ceili(dt / 0.01)
		var h := minf(dt, 0.1) / steps
		for i in steps:
			_jolt_v += (-_jolt * JOLT_SPRING - _jolt_v * JOLT_DAMP) * h
			_jolt += _jolt_v * h
		_jolt = _jolt.clamp(-JOLT_MOST, JOLT_MOST)
	if view_name() != SEAT or not Settings.get_v("shake"):
		return _jolt
	var way := clampf(Defs.flat(v.velocity).length() / 10.0 if v.is_heli() else absf(v.speed) / 10.0, 0.0, 1.0)
	_shiver += dt * (1.0 + way * 0.6)
	var much := (0.0007 + 0.0016 * way) * (1.5 if v.is_tracked() else 1.0)
	return _jolt + Vector3(sin(_shiver * 71.0) + sin(_shiver * 43.0), sin(_shiver * 37.0) * 0.5, sin(_shiver * 59.0) * 0.8) * much


## How the hull lies this frame: her own bearing with the pitch and lean of
## her springs, her flight or the swell, as she's drawn.
func _hull_lie() -> Basis:
	var lie := v.global_transform.basis
	return (lie * v.model.transform.basis if v.model else lie).orthonormalized()


## Sits him in the cab: the interior made the first time he takes the seat, and
## put round his `eye`, lying as the hull does.
func _seat_cab(eye: Vector3, lie: Basis, dt: float) -> void:
	if interior == null:
		var worn: SkinnedRifleman = pilot.body.model.skinned if is_instance_valid(pilot.body) and pilot.body.model != null else null
		interior = VehicleInterior.make(v, hud, worn)
		if interior == null:
			return
		add_child(interior)
	interior.visible = true
	interior.global_transform = Transform3D(lie, eye)
	interior.tick(dt, pilot.controls)


func _place(dt := 0.0) -> void:
	var cam := world.cam.cam
	var at := drawn()
	at.origin.y = _ride(at.origin.y, dt)
	var size := v._hull_size()
	var aim := aim_dir()
	var eye := at.origin
	var dir := aim
	var roll := 0.0
	var fov := clampf(float(Settings.get_v("fov")), 35.0, 75.0)
	var inside := false
	var lean := Basis.IDENTITY  # his head going with the hull
	var shaken := _shaken(dt)
	match view_name():
		SEAT:
			# the driver's, pilot's or coxswain's head, free to look about
			var cab := VehicleInterior.cab_of(v)
			var lie := _hull_lie()
			var left := -float(VehicleInterior.CABS[cab]["seat"]) if cab != "" else 0.0
			var seat := Vector3(left, size.y * 0.8, -size.z * (0.3 if v.is_heli() else 0.2))
			eye = at.origin + (lie if cab != "" else at.basis) * seat
			fov = 70.0 if cab == "" else SEAT_FOV
			inside = true
			if v.is_heli():
				# (his head banks with her, but he keeps his eyes on the horizon
				# as she noses over: the cockpit dips away in front of him, half as
				# far as she does, or it would hide the view as she slows)
				roll = v.flight_roll
				lie = v.global_transform.basis.orthonormalized() * Basis.from_euler(Vector3(v.model.rotation.x * 0.5, 0.0, v.model.rotation.z)) if v.model else lie
			elif cab != "":
				var level := Basis(Vector3.UP, v.rotation.y)
				lean = Basis.IDENTITY.slerp((lie * level.inverse()).orthonormalized(), HEAD_TILT)
				dir = lean * dir
			if cab != "":
				_seat_cab(eye, lie, dt)
		SIGHT:
			# down the gun: what it points at is what he sees
			dir = v.pilot_aim_dir()
			eye = at.origin + (v.turret_pos() - v.position) + Vector3.UP * 0.3 + dir * 0.6
			fov = SIGHT_FOV[zoom_i]
			inside = true
		HATCH:
			eye = at.origin + Vector3.UP * (size.y + 0.7)
			fov = 60.0
		_:
			var pivot := at.origin + Vector3.UP * (size.y * 0.8 + 0.6)
			eye = pivot - aim * ((size.z * 1.5 + 5.0) * chase) + Vector3.UP * (1.0 + size.y * 0.3)
			eye.y = maxf(eye.y, world.ground_y(eye) + 0.6)
			dir = (pivot + aim * 60.0 - eye).normalized()
	# (through the gunner's sight the picture is the gun's own line, but where
	# he's asking the gun to point is still the way he looks)
	sight_from = eye
	sight_dir = aim if view_name() == SIGHT else dir
	if lays():
		sight_range = ranged(sight_from, sight_dir)
	if interior and view_name() != SEAT:
		interior.visible = false
	var look_at := Basis.looking_at(dir, lean.y)
	if roll != 0.0:
		look_at = look_at * Basis(Vector3.BACK, roll)
	cam.global_transform = Transform3D(look_at * Basis.from_euler(shaken), eye)
	Sfx.ear = Vector3.INF  # (from where he sits, not from the ground the commander last looked at)
	cam.fov = fov
	cam.near = 0.05 if inside else float(_saved.get("near", 0.5))
	if v.model and v.model.visible == inside:
		# (from inside, the hull would only be the backs of its own plates)
		v.model.visible = not inside
		Sfx.cabin_listening(inside)
	# what follows the commander's camera about (sound, detail) follows him
	world.cam.focus_pos = Vector3(v.position.x, 0.0, v.position.z)
