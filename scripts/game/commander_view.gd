class_name CommanderView
extends Node
## The player's end of his commander on the field (`CommanderBody`): the
## camera behind his eyes (or at his shoulder), the mouse turning his head,
## his keys read into what his hands are doing (`Pilot.controls`), and what
## he'd know of himself on the glass (`CommanderHud`).
##
## Through his eyes it plays as a first-person shooter does on a keyboard and
## mouse: his rifle and hands in front of the lens (`CommanderHands`), up to
## the eye to aim with the right button (the view narrows, the rifle steadies),
## down across him to sprint, kicking with each round and climbing with a
## long burst; his head rising and falling with his stride and dropping as he
## crouches or goes flat. All of that is this computer's: what the host is told
## is only where he looks, how he moves and which triggers are down.
##
## The map's camera, orders and interface stand down while the player is in
## him, as they do in a vehicle's seat (`PilotView`), and come back as they
## were when he leaves him or loses him.

const EYES := &"Eyes"
const SHOULDER := &"Shoulder"
const VIEWS: Array[StringName] = [EYES, SHOULDER]
const PITCH_MOST := 1.45
const FOV := 62.0  # (the default of the first-person field of view setting, `fov_fps`) vertical: about 95 degrees across a wide screen
const AIM_ZOOM := 0.62  # the field of view looking down the sights, of the usual
const SCOPE_ZOOM := 0.27  # and through a 4x optic: about a quarter (the picture the scope makes)
const SCOPE_AT := 0.92  # how far up the rifle is when the view goes through the scope
const SPRINT_WIDEN := 1.07
const EYE := {Soldier.Post.STAND: 1.62, Soldier.Post.CROUCH: 1.05, Soldier.Post.PRONE: 0.36}
## How far a round throws the muzzle up (rad), from the hip and aimed. The
## player pulls it down again, as he would.
## Looking his rifle over takes this long (s).
const INSPECT_TIME := 3.2
## Leaning, his head tilts this far over (rad).
const LEAN_ROLL := 0.18
const KICK_HIP := 0.010
const KICK_AIMED := 0.006
## The sights drifting with his breath and his pulse when he aims (rad, at
## their widest): more through the 4x glass, where it shows four times over.
const SWAY_SCOPE := 0.0042
const SWAY_IRONS := 0.0016
## Holding his breath steadies them this long; then he has to gasp, and the
## sights wander wider for a moment.
const BREATH_HOLD := 4.5
const GASP := 1.6

var pilot: Pilot
var world: World
var s: Soldier
var view_i := 0
var hud: CommanderHud
var hands: CommanderHands
## A test's hands instead of the keys (--pilot-hold): {"throttle", "strafe",
## "lift", "aim" (where he looks, a bearing on the map, radians to the left of
## up it), "pitch", "fire", "missile" (reload), "smoke" (a grenade), "ads"
## (aiming), "jump", "lean" (-1 left, 1 right)}.
var test_hold := {}
## The controls card (the help key).
var card := false
## How he means to hold himself (`Soldier.Post`): the crouch and prone keys
## toggle it, the sprint key stands him up.
var stance := Soldier.Post.STAND
var ads := 0.0  # 0 rifle at the hip .. 1 at his eye, as it's drawn
var sprint := 0.0  # 0 .. 1, as it's drawn
var spread := 0.0  # how far off the middle his rounds may go, for the cross (0 steady .. 1 wild)
var eye_h := 1.62  # how high his eyes are, as it's drawn (eases to `EYE` for his stance)
var step := 0.0  # his stride's phase (rad)
var stride := 0.0  # how much of one he's taking
var shots := 0  # rounds he's fired, as this computer counts them
var _saved := {}
var _was_chute := false
var _shot_t := 0.0  # till his rifle fires again with the trigger held, as this computer reckons it
var _burst := 0  # rounds in this burst (a long one climbs)
var _turn := Vector2.ZERO  # how fast his head is turning (rad/s)
var _turned := Vector2.ZERO  # how far it turned since the last frame
var _last_at := Vector3.INF
var _crouch_held := false
var _no_sprint := false  # crouched out of a sprint (a slide): Shift sprints again once it's let go and pressed
var _foot := 0  # which footfall of the stride he's on (a step sounds as it changes)
var _fall := 0.0  # how fast he's coming down (m/s), for the thump when he lands
var _was_reload := false
var _mag_home := false
var _rel_u := -1.0  # how far through changing the magazine, as it's drawn (-1 not): smooth between the host's word of it
var _was_slide := false
var _was_throw := false
var _jab_t := 0.0  # into a stroke with the rifle's butt (s), as it's drawn
var _inspect_t := -1.0  # into looking his rifle over (s), -1 not
var _dry := false  # the trigger held on an empty magazine
var breath := 1.0  # 1 a full chest of air to hold .. 0 none left
var holding := false  # holding his breath, the sights steady
var gasp := 0.0  # s left gasping for air, after holding it too long
var _sway_t := 0.0
var _sway_amp := 0.0
var _sway_was := Vector2.ZERO
var _land := 0.0  # 1 as his feet hit the ground from a jump or a drop, dying away
var _land_hard := 0.0  # how hard that was (0 .. 1)
var tilt := 0.0  # the rifle and his head leaning into a sidestep (-1 .. 1, right negative)
var lean := 0.0  # leaning out (-1 left .. 1 right), as it's drawn
var _lean_room := 1.0  # how much of a full lean the wall beside him allows
var _punch := Vector3.ZERO  # the camera knocked off his line (pitch, yaw, roll, rad), by a shot or a hit, springing back


func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)


## What the view in use is called (`EYES`, `SHOULDER`).
func view_name() -> StringName:
	return VIEWS[view_i]


func enter(soldier: Soldier) -> void:
	if s != null:
		leave()
	s = soldier
	view_i = 0
	test_hold = {}
	card = false
	stance = Soldier.Post.STAND
	ads = 0.0
	sprint = 0.0
	eye_h = EYE[Soldier.Post.STAND]
	_last_at = Vector3.INF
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
	hands = CommanderHands.make(s.team, String(Defs.UNITS.get(s.utype, {}).get("weapon", "rifle")),
		s.model.kit if is_instance_valid(s.model) else {})
	cam.add_child(hands)
	s.view_muzzle = hands.flash
	hud = CommanderHud.new()
	hud.cv = self
	add_child(hud)
	set_process(true)
	set_process_unhandled_input(true)
	_place(0.0)


func leave() -> void:
	if s == null:
		return
	set_process(false)
	set_process_unhandled_input(false)
	if hud:
		hud.queue_free()
		hud = null
	if hands:
		hands.queue_free()
		hands = null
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
		was.view_muzzle = null
		if not was.gone:
			# the map again, over where he is (or fell)
			world.cam.focus(was.position)


func _typing() -> bool:
	return (world != null and world.hud != null and world.hud.typing) or Keys.capturing or Keys.console_open


func _process(dt: float) -> void:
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
	_feel(dt)
	_place(dt)


static func _axis(plus: String, minus: String) -> float:
	return (1.0 if Keys.held(plus) else 0.0) - (1.0 if Keys.held(minus) else 0.0)


## The stance he's asking for, as `PilotInput.lift` carries it (sprinting
## above half; crouched at minus a half; flat at minus one).
func _lift(sprinting: bool) -> float:
	if sprinting:
		return 1.0
	var st := Soldier.Post.CROUCH if _crouch_held and stance == Soldier.Post.STAND else stance
	return -1.0 if st == Soldier.Post.PRONE else (-0.5 if st == Soldier.Post.CROUCH else 0.0)


## His hands, from the keys held now.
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
		for pair: Array in [["fire", PilotInput.FIRE], ["missile", PilotInput.MISSILE], ["smoke", PilotInput.SMOKE],
				["ads", PilotInput.AIM], ["jump", PilotInput.JUMP], ["melee", PilotInput.MELEE]]:
			if test_hold.has(String(pair[0])):
				c.buttons |= int(pair[1])
		if float(test_hold.get("lean", 0.0)) != 0.0:
			c.buttons |= PilotInput.LEAN_R if float(test_hold.lean) > 0.0 else PilotInput.LEAN_L
		return
	if _typing():
		return
	c.throttle = _axis("foot_fwd", "foot_back")
	c.strafe = _axis("foot_right", "foot_left")
	_crouch_held = Keys.held("foot_crouch_hold")
	var shift := Keys.held("foot_sprint")
	if not shift:
		_no_sprint = false
	elif _crouch_held:
		_no_sprint = true  # (Ctrl in a sprint: down into a slide)
	# (Shift aimed holds his breath instead: no sprint, and no standing up for one)
	var want_sprint := shift and c.throttle > 0.0 and not _no_sprint and not Keys.held("foot_aim")
	if want_sprint and stance != Soldier.Post.STAND:
		stance = Soldier.Post.STAND  # (up and running: the sprint key gets him off the ground)
	for pair: Array in [["foot_fire", PilotInput.FIRE], ["foot_aim", PilotInput.AIM], ["foot_reload", PilotInput.MISSILE],
			["foot_grenade", PilotInput.SMOKE], ["foot_jump", PilotInput.JUMP], ["foot_melee", PilotInput.MELEE],
			["foot_lean_l", PilotInput.LEAN_L], ["foot_lean_r", PilotInput.LEAN_R]]:
		if Keys.held(String(pair[0])):
			c.buttons |= int(pair[1])
	c.lift = _lift(want_sprint and not c.has(PilotInput.AIM) and not c.has(PilotInput.FIRE))


func _unhandled_input(ev: InputEvent) -> void:
	if s == null:
		return
	if ev is InputEventMouseMotion:
		var rel := (ev as InputEventMouseMotion).relative * PilotView.look_per_pixel(world.cam.cam.fov)
		look(-rel.x, -rel.y)
		return
	if not ev.is_pressed() or ev.is_echo() or _typing():
		return
	if ev is InputEventKey and (ev as InputEventKey).keycode == KEY_ESCAPE:
		# back to the map: he stays where he stands, his own man till the player returns
		pilot.release()
		get_viewport().set_input_as_handled()
		return
	match Keys.action_for(ev, ["foot_map", "foot_use", "foot_view", "foot_crouch", "foot_prone", "foot_inspect", "help"]):
		"foot_map":
			pilot.release()
		"foot_use":
			var seat := boardable()
			if seat != null:
				pilot.request(seat)
		"foot_view":
			next_view()
		"foot_crouch":
			if Keys.held("foot_sprint") and not _no_sprint:
				# C in a sprint: down into a slide, and crouched after it
				_no_sprint = true
				stance = Soldier.Post.CROUCH
			else:
				stance = Soldier.Post.STAND if stance == Soldier.Post.CROUCH else Soldier.Post.CROUCH
		"foot_prone":
			stance = Soldier.Post.STAND if stance == Soldier.Post.PRONE else Soldier.Post.PRONE
		"foot_inspect":
			if _inspect_t < 0.0:
				_inspect_t = 0.0
		"help":
			card = not card
		_:
			return
	get_viewport().set_input_as_handled()


## Turn his head: left and up are positive (radians).
func look(left: float, up: float) -> void:
	var c := pilot.controls
	c.aim_yaw = wrapf(c.aim_yaw + left, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + up, -PITCH_MOST, PITCH_MOST)
	_turned += Vector2(left, up)


func next_view(to := &"") -> void:
	view_i = VIEWS.find(to) if to != &"" and to in VIEWS else (view_i + 1) % VIEWS.size()
	_place(0.0)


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
	return eye_h


## His kit as the host last told it (`Pilot.body_telemetry`): before its
## first word, what can be seen from here.
func kit() -> Dictionary:
	var t := pilot.body_telemetry()
	if float(t.hp) < 0.0:
		var w := s.cur_weapon()
		t = {"hp": s.health_frac(), "mag": float(w.get("mag", 0)), "reserve": 0.0, "frags": 0.0, "reload": 1.0,
			"hits": 0.0, "kills": 0.0, "hurt_x": 0.0, "hurt_z": 0.0}
	return t


## Is the view through his rifle's scope: a magnified optic, up at his eye.
func scoped() -> bool:
	return hands != null and hands.optic and ads >= SCOPE_AT and view_name() == EYES


## Can he bring his rifle up now: on his feet, not under a canopy, not
## sprinting, not changing the magazine.
func can_aim() -> bool:
	var t := kit()
	return not CommanderBody.in_air(s) and float(t.reload) >= 1.0 and not CommanderBody.sprinting(pilot.controls) \
			and s.act != Soldier.Act.THROW


## The feel of it, this frame: the rifle coming up or going down, his stride,
## his eyes dropping with his stance, and the rounds his rifle fires as this
## computer reckons them (the kick, the flash, the climb of a burst).
func _feel(dt: float) -> void:
	var c := pilot.controls
	var t := kit()
	var aiming := c.has(PilotInput.AIM) and can_aim()
	ads = move_toward(ads, 1.0 if aiming else 0.0, dt * 6.0)
	_breathe(dt, c)
	tilt = lerpf(tilt, -c.strafe * (1.0 - ads * 0.7) if not CommanderBody.in_air(s) else 0.0, 1.0 - exp(-dt * 6.0))
	_land = move_toward(_land, 0.0, dt * 3.5)
	# leaning out and back: a quick, eased lean, no further than the wall
	# beside him lets him (as the host reckons it for where his rounds start)
	var side := CommanderBody.lean_side(c) if not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE and s.act != Soldier.Act.SLIDE else 0
	lean = move_toward(lean, float(side), dt * 4.0)
	if absf(lean) > 0.001:
		var right := Defs.flat(aim_dir()).normalized().cross(Vector3.UP) * signf(lean)
		_lean_room = lerpf(_lean_room, CommanderBody.lean_room(world, drawn() + Vector3.UP * 1.45, right), 1.0 - exp(-dt * 12.0))
	var sprinting := CommanderBody.sprinting(c) and not CommanderBody.in_air(s)
	sprint = move_toward(sprint, 1.0 if sprinting and stride > 0.3 else 0.0, dt * 5.0)
	var post: int = s.posture if s.life == Soldier.Life.ALIVE else Soldier.Post.PRONE
	eye_h = lerpf(eye_h, float(EYE.get(post, EYE[Soldier.Post.STAND])), 1.0 - exp(-dt * 9.0))
	# the stride, from how far he's gone since the last frame
	var at := drawn()
	var moved := 0.0
	var dropped := 0.0
	if _last_at != Vector3.INF and dt > 0.0:
		moved = Defs.flat(at - _last_at).length()
		dropped = _last_at.y - at.y
	_last_at = at
	var speed := moved / maxf(dt, 0.0001)
	stride = lerpf(stride, clampf(speed / Soldier.SPEEDS[0], 0.0, 1.6) if not CommanderBody.in_air(s) else 0.0, 1.0 - exp(-dt * 8.0))
	step = fmod(step + moved * 3.6, TAU * 2.0)
	_hear(dt, post, dropped)
	_punch = _punch.lerp(Vector3.ZERO, 1.0 - exp(-dt * 11.0))
	_turn = _turned / maxf(dt, 0.0001)
	_turned = Vector2.ZERO
	# his rifle, as this computer reckons it fires with the trigger held (the
	# host fires the very rounds: these are the kick and the flash of them)
	var w := s.cur_weapon()
	var loaded := float(t.mag) > 0.0 and float(t.reload) >= 1.0
	if c.has(PilotInput.FIRE) and loaded and not w.is_empty() and not CommanderBody.in_air(s):
		_shot_t -= dt
		while _shot_t <= 0.0:
			_shot_t += float(w.interval)
			_fired(aiming)
	else:
		_shot_t = 0.0
		_burst = 0
	# the trigger pulled on an empty chamber: the hammer falls on nothing
	var dry := c.has(PilotInput.FIRE) and float(t.mag) <= 0.0 and not CommanderBody.in_air(s)
	if dry and not _dry:
		Sfx.play("click", s.global_position + Vector3.UP * 1.3, -4.0, 0.8)
	_dry = dry
	# how wide the rounds may go: wide moving, from the hip and in a burst,
	# close aimed and still and low
	var want := 0.35 + stride * 0.45 + sprint * 0.6
	want *= lerpf(1.0, 0.25, ads)
	if post == Soldier.Post.CROUCH:
		want *= 0.8
	elif post == Soldier.Post.PRONE:
		want *= 0.65
	spread = lerpf(spread, want + minf(_burst, 8) * 0.06, 1.0 - exp(-dt * 10.0))
	# the magazine change: the host says how far it's got ten times a second;
	# drawn, it runs on at its own pace between, pulled back if it strays
	var told := float(t.reload)
	if told < 0.0 or told >= 1.0:
		_rel_u = -1.0
	elif _rel_u < 0.0 or absf(_rel_u - told) > 0.12:
		_rel_u = told
	else:
		_rel_u = minf(_rel_u + dt / maxf(float(w.get("reload", 2.0)), 0.1), 0.999)
	if hands:
		var reload := -1.0 if float(t.reload) >= 1.0 or float(t.reload) < 0.0 else float(t.reload)
		hands.visible = view_name() == EYES and not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE and not scoped()
		# a grenade in his hand: the rifle dropped out of the way till it's gone
		var throwing := s.act == Soldier.Act.THROW
		hands.lowered = move_toward(hands.lowered, 1.0 if throwing else 0.0, dt * (7.0 if throwing else 4.0))
		# a stroke with the butt: out hard, back slower
		if s.act == Soldier.Act.MELEE:
			_jab_t += dt
		else:
			_jab_t = 0.0
		var u := clampf(_jab_t / 0.45, 0.0, 1.0)
		hands.jab = sin(minf(u * 2.2, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.45, 1.0, u)) if _jab_t > 0.0 else 0.0
		# looking his rifle over, till it's done or his hands are wanted for
		# anything else (then it goes straight back to them)
		var busy := c.buttons != 0 or sprint > 0.05 or reload >= 0.0 or throwing or s.act == Soldier.Act.MELEE or ads > 0.05 			or CommanderBody.in_air(s) or s.life != Soldier.Life.ALIVE
		if test_hold.has("inspect") and _inspect_t < 0.0 and not busy and not test_hold.has("inspected"):
			_inspect_t = 0.0
			test_hold["inspected"] = 1.0
		if _inspect_t >= 0.0:
			_inspect_t += dt
			if _inspect_t >= INSPECT_TIME:
				_inspect_t = -1.0
			elif busy:
				_inspect_t = maxf(_inspect_t, INSPECT_TIME * 0.82)  # (put back at once: the last of its turn)
		hands.inspect = _inspect_t / INSPECT_TIME if _inspect_t >= 0.0 else -1.0
		hands.tilt = tilt
		hands.dip = land_dip()
		hands.pose(dt, ads, sprint, reload, step, stride, _turn)


## A round goes (as this computer reckons it): the rifle kicks, the muzzle
## climbs, and a little to one side and the other as a burst goes on.
## What he hears of himself: a footfall each time a foot comes down (soft
## crouched, louder at a run, a slosh in the water, a rustle crawling), the
## thump of landing from a jump or a drop, and his hands on the magazine as he
## changes it. Through his own ears only: what others hear of him is the
## world's.
func _hear(dt: float, post: int, dropped: float) -> void:
	if dt <= 0.0:
		return
	var feet := s.global_position
	var aloft := CommanderBody.in_air(s)
	# landing: he was coming down fast and has stopped
	var vy := dropped / dt
	if vy > 2.2 and not aloft:
		_fall = maxf(_fall, vy)
	elif _fall > 0.0 and vy < 0.5:
		Sfx.play("land", feet, -10.0 + minf(_fall - 2.2, 4.0) * 1.5, 0.95)
		_land = 1.0
		_land_hard = clampf((_fall - 2.2) / 4.0, 0.3, 1.0)
		_fall = 0.0
		_foot = int(step / PI)
	# dropping onto his hip into a slide: the scuff of it
	var sliding := s.act == Soldier.Act.SLIDE
	if sliding and not _was_slide:
		Sfx.play("land", feet, -12.0, 1.15)
	_was_slide = sliding
	# a footfall each half of the stride's turn (one foot, then the other)
	var foot := int(step / PI)
	if foot != _foot:
		_foot = foot
		if not aloft and stride > 0.15 and not sliding:
			var wading: bool = world.water != null and world.water.depth_at(feet) > 0.15
			var vol := -15.0 + sprint * 4.0 + clampf(stride - 1.0, 0.0, 0.6) * 4.0
			if post == Soldier.Post.CROUCH:
				vol -= 5.0
			elif post == Soldier.Post.PRONE:
				vol -= 9.0
			if wading:
				Sfx.play("splash", feet, vol - 4.0, 1.4)
			else:
				Sfx.play("step" if foot & 1 == 0 else "step2", feet, vol, 0.95 if post == Soldier.Post.PRONE else 1.0)
	# the grenade's lever springing off as it leaves his hand
	var throwing := s.act == Soldier.Act.THROW
	if throwing and not _was_throw:
		Sfx.play("spoon", feet + Vector3.UP * 1.4, -6.0)
	_was_throw = throwing
	# his hands on the magazine: the old one out of the well as his hand
	# pulls it, the new one home as he pushes it in
	var u := _rel_u
	if u >= 0.15 and not _was_reload:
		Sfx.play("mag_out", feet + Vector3.UP * 1.2, -8.0)
	_was_reload = u >= 0.15
	if u >= 0.8 and not _mag_home:
		Sfx.play("mag_in", feet + Vector3.UP * 1.2, -7.0)
	_mag_home = u >= 0.8


func _fired(aiming: bool) -> void:
	shots += 1
	_burst += 1
	var c := pilot.controls
	var kick := KICK_AIMED if aiming else KICK_HIP
	if s.posture == Soldier.Post.PRONE:
		kick *= 0.55
	elif s.posture == Soldier.Post.CROUCH:
		kick *= 0.8
	c.aim_pitch = clampf(c.aim_pitch + kick, -PITCH_MOST, PITCH_MOST)
	c.aim_yaw = wrapf(c.aim_yaw + sin(float(_burst) * 2.3) * kick * 0.35, -PI, PI)
	if hands:
		hands.fired()
	# the jolt of the butt in his shoulder, on top of the climb: gone in a moment
	_punch += Vector3(kick * 0.6, 0.0, sin(float(_burst) * 1.7) * 0.004)


## He's been hit, from `from` (a direction on the ground, toward whoever
## hurt him): his head is knocked away from it (the HUD calls this as it sees
## his health drop).
func flinch(from: Vector3) -> void:
	if view_name() != EYES:
		return
	var aim := Defs.flat(aim_dir()).normalized()
	var side := aim.cross(Vector3.UP).dot(from.normalized()) if from.length() > 0.01 else 0.0
	_punch += Vector3(0.025, side * 0.02, side * 0.05)  # (a turn and a tilt to the left, for a hit from the right)


func _place(_dt: float) -> void:
	var cam := world.cam.cam
	var at := drawn()
	var aim := aim_dir()
	var head := at + Vector3.UP * eye_height()
	# leaning: his head out to the side and a little down, as his body bends
	var bend := lean_out()
	head += Defs.flat(aim).normalized().cross(Vector3.UP) * bend - Vector3.UP * absf(bend) * 0.15
	var eye := head
	var inside := view_name() == EYES
	var wide := clampf(float(Settings.get_v("fov_fps")), 50.0, 90.0)
	var fov := wide * lerpf(1.0, AIM_ZOOM, ads) * lerpf(1.0, SPRINT_WIDEN, sprint)
	if scoped():
		fov = wide * SCOPE_ZOOM
	if CommanderBody.in_air(s) and not inside:
		# behind and above him, far enough back to have the whole canopy over
		# him on the glass (Paradrop.Canopy), looking down the descent
		eye = at + Vector3.UP * (Paradrop.LINE * 0.55) - aim * (Paradrop.LINE + Paradrop.CANOPY_R * 2.0)
	elif not inside:
		# over his right shoulder, in closer as he aims
		var right := aim.cross(Vector3.UP).normalized()
		# (far enough to the side that he stands left of the middle, out of the line of fire)
		eye = head + right * lerpf(0.9, 0.55, ads) + Vector3.UP * 0.22 - aim * lerpf(3.0, 1.4, ads)
		# (a bank behind him: the camera comes in to his side of it)
		var hit: Dictionary = world.terrain.ray_ground(head, eye) if world.terrain != null else {}
		if not hit.is_empty():
			eye = head.lerp(hit.position, 0.85)
	else:
		eye = head + Defs.flat(aim).normalized() * 0.1
		# his head rising and falling with his stride (barely, aimed)
		var right := Defs.flat(aim).normalized().cross(Vector3.UP)
		var bob := stride * (1.0 - ads * 0.8)
		eye += Vector3.UP * (sin(step * 2.0) * 0.028 * bob) + right * (sin(step) * 0.018 * bob)
		# his knees taking a landing
		eye.y -= land_dip() * 0.09
	if not inside:
		eye.y = maxf(eye.y, world.ground_y(eye) + 0.25)
	var basis := Basis.looking_at(aim, Vector3.UP)
	if inside:
		basis = basis * Basis(Vector3.BACK, sin(step) * 0.006 * stride * (1.0 - ads) + tilt * 0.012 - _ease_lean() * LEAN_ROLL) * Basis.from_euler(_punch)
	cam.global_transform = Transform3D(basis, eye)
	cam.fov = fov
	cam.near = CommanderHands.NEAR if inside else 0.1
	s.hide_model = inside
	if inside and s.model != null:
		s.model.visible = false
	# what follows the commander's camera about (sound, detail) follows him
	world.cam.focus_pos = Vector3(s.position.x, 0.0, s.position.z)


## How far his head is out to the side, leaning (m, right positive).
func lean_out() -> float:
	return _ease_lean() * CommanderBody.LEAN_OUT * _lean_room


func _ease_lean() -> float:
	return signf(lean) * smoothstep(0.0, 1.0, absf(lean))


## How far down his knees have taken him on landing (0 .. 1): straight down
## with the jolt and up again, deeper the harder he came down.
func land_dip() -> float:
	return sin(clampf(1.0 - _land, 0.0, 1.0) * PI) * _land_hard if _land > 0.0 else 0.0


## His breathing as he aims: the sights drift with it (the drift is put into
## where he looks, so his rounds go where the sights are); Shift aimed holds
## it, steady, till it runs out.
func _breathe(dt: float, c: PilotInput) -> void:
	var aimed := ads >= 0.9 and not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE
	var key := test_hold.has("breath") if not test_hold.is_empty() else (Keys.held("foot_sprint") and not _typing())
	holding = aimed and key and gasp <= 0.0 and breath > 0.0
	if holding:
		breath = maxf(breath - dt / BREATH_HOLD, 0.0)
		if breath <= 0.0:
			holding = false
			gasp = GASP
			Sfx.play("land", s.global_position + Vector3.UP * 1.5, -20.0, 1.6)  # (the breath let go)
	else:
		breath = minf(breath + dt / 2.5, 1.0)
	gasp = maxf(gasp - dt, 0.0)
	_sway_t += dt
	var post: int = s.posture
	_sway_amp = lerpf(_sway_amp, sway_amp(hands != null and hands.optic, ads, post, stride, holding, gasp > 0.0), 1.0 - exp(-dt * 5.0))
	var t := _sway_t
	var sway := Vector2(sin(t * 0.83) + 0.35 * sin(t * 2.3 + 1.1), 0.7 * sin(t * 1.27 + 0.4) + 0.25 * sin(t * 3.1)) * _sway_amp
	var d := sway - _sway_was
	_sway_was = sway
	c.aim_yaw = wrapf(c.aim_yaw + d.x, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + d.y, -PITCH_MOST, PITCH_MOST)


## How far his sights wander (rad): through a magnified optic more (it shows
## more), less crouched and less again flat on the ground, more on the move,
## almost none with his breath held and twice as much gasping after it.
static func sway_amp(optic: bool, ads_: float, post: int, stride_: float, held: bool, gasping: bool) -> float:
	var a := (SWAY_SCOPE if optic else SWAY_IRONS) * smoothstep(0.5, 1.0, ads_)
	if post == Soldier.Post.CROUCH:
		a *= 0.7
	elif post == Soldier.Post.PRONE:
		a *= 0.35
	a *= 1.0 + minf(stride_, 1.5)
	if held:
		a *= 0.12
	elif gasping:
		a *= 2.2
	return a
