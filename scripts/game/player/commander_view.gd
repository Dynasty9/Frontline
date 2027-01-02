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
const SCOPE_AT := 0.92  # how far up the rifle is when the view goes through the scope
const SPRINT_WIDEN := 1.07
const EYE := CommanderBody.EYE
## A round's climb goes into his aim over a few hundredths of a second (1/s),
## not in one jump: the eye follows a push and loses a jump.
const CLIMB_IN := 34.0
const CLIMB_HOLD := 0.07  # past his rifle's next round, before it starts to settle back (s)
const FOV_KICK := 0.9  # and each round nudges the view in by this much (degrees)
const SHELL_SHOCK := preload("res://scripts/shaders/shell_shock.gdshader")

var pilot: Pilot
var world: World
var s: Soldier
var view_i := 0
var hud: CommanderHud
var _spot: MeshInstance3D  # the laser's dot on what the rifle points at
var hands: CommanderHands  # on whichever of his weapons is out
var _long_hands: CommanderHands  # his rifle's (or whatever he picked)
var _side_hands: CommanderHands  # and his pistol's
var pistol_out := false  # he wants his pistol out (Sidearm)
var _changing := false  # the one going down, the other coming up
var _pull_t := 0.0  # how long this pull of a pistol's trigger is still good for (Sidearm.PULL_KEPT)
var _pulling := false  # it was down last frame
## A test's hands instead of the keys (--pilot-hold): {"throttle", "strafe",
## "lift", "aim" (where he looks, a bearing on the map, radians to the left of
## up it), "pitch", "fire", "missile" (reload), "smoke" (a grenade), "ads"
## (aiming), "jump", "side" (his pistol out), "look" (over his weapon)}.
var test_hold := {}
var buying := false  # (Trench Assault) what supply buys is up
## The controls card (the help key).
var card := false
## How he means to hold himself (`Soldier.Post`): the crouch and prone keys
## toggle it, the sprint key stands him up.
var stance := Soldier.Post.STAND
var ads := 0.0  # 0 rifle at the hip .. 1 at his eye, as it's drawn
var _ads_t := 0.0  # the same, at an even pace: how much of the time it takes has gone
var sprint := 0.0  # 0 .. 1, as it's drawn
var spread := 0.0  # how far off the middle his rounds may go (rad), as the host reckons it (Gunplay.cone), for the cross
var _bloom := 0.0  # how a burst has opened it (0 to 1)
var _climb_due := Vector2.ZERO  # climb not yet in his aim (left, up; rad)
var _climbed := Vector2.ZERO  # and what is in it that he hasn't pulled back himself
var _since_shot := 9.0  # (s)
var _fov_kick := 0.0
var _taps := 0  # triggers pressed since his hands were last sent (PilotInput's), let go again or not
var _laid: Vector2 = Vector2.INF  # where the sight was (yaw, pitch) as a round went that the host hasn't been sent yet
var _mag := 0  # rounds in the magazine as this computer counts them (the host's word is a moment old)
var _mag_told := -1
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
var _at := Vector3.INF  # where he is this frame (_follow)
var _path := SnapshotPath.new()
var _last_at := Vector3.INF
var _crouch_held := false
var _no_sprint := false  # crouched out of a sprint (a slide): Shift sprints again once it's let go and pressed
var _foot := 0  # which footfall of the stride he's on (a step sounds as it changes)
var _knees := 0.0  # how far his knees have given as he landed (m), and how fast
var _knees_v := 0.0
var _feet_t := -1.0  # how long since he came down under his canopy (s; -1: he's over it)
var _looks_up := 0.0  # and how far his eyes had to come up from there (rad)
var _fall := 0.0  # how fast he's coming down (m/s), for the thump when he lands
var _level_t := 0.0  # and how long he has stopped coming down (s)
const LANDED_AFTER := 0.05  # level this long, he has landed (s)
var _was_reload := false
var _was_slide := false
var _was_throw := false
var frag := HandGrenade.new()  # the grenade in his hand, as this computer reckons it
var grenade_hands: GrenadeHands  # his hands on it (null in the browser's build)
var chute_hands: ChuteHands  # and on his canopy's toggles, on the way down (null once he's landed)
var ladder_hands: LadderHands  # and on a ladder's rungs (null till he first climbs one)
var _ladder: Structure = null  # the tower whose ladder he's on
var _ladder_eye := Vector3.ZERO  # where his eyes were as he took hold of it
var _test_used := false  # (test_hold's "use" is a press)
var _ladder_t := 0.0  # and for how long (s)
const LADDER_TURN := 0.45  # he turns to it as he takes hold (s)
const LADDER_BACK := 0.16  # and hangs back from it at the length of his arms (m)
var _was_over := false
var _raised := 0  # whose weapon has come up for the first time (his eid): once for each man
var _frag_doubt := 0.0  # how long the host has said there's none (s)
var thrown := BlastThrow.new()  # a blast throwing him off his feet
var strike := ButtStroke.new()  # a blow with what he's carrying, as this computer reckons it
var _over := -1.0  # how long he's been going over a wall with a hand on it (s; -1: he isn't)
var _dry := false  # the trigger held on an empty magazine
var _punch := Vector3.ZERO  # the camera knocked off his line (pitch, yaw, roll, rad), by a shot or a hit, springing back
var shock := 0.0  # how stunned he is by a shell close by (1 just hit, back to 0 over a few seconds)
var _shock_layer: CanvasLayer
var scope: ScopeView  # the glass, and what's round it, with a scope at his eye
var _shock_mat: ShaderMaterial
var _shock_clock := 0.0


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
	if not world.door_opened.is_connected(_door_opened):
		world.door_opened.connect(_door_opened)
	view_i = 0
	test_hold = {}
	card = false
	buying = false
	stance = Soldier.Post.STAND
	ads = 0.0
	_ads_t = 0.0
	sprint = 0.0
	_climb_due = Vector2.ZERO
	_climbed = Vector2.ZERO
	_mag_told = -1
	pistol_out = s.side_out
	_changing = false
	_pull_t = 0.0
	eye_h = EYE[Soldier.Post.STAND]
	_last_at = Vector3.INF
	_at = Vector3.INF
	_path = SnapshotPath.new()
	_was_chute = false  # (_process looks down the descent once he's known to be under his canopy)
	var cam := world.cam.cam
	_saved = PilotView.take_camera(world)
	var worn: SkinnedRifleman = s.model.skinned if s.model != null else null
	var weapon := String(Defs.UNITS.get(s.utype, {}).get("weapon", "rifle"))
	_long_hands = CommanderHands.make(s.team, weapon, worn, s.loadout)
	_side_hands = CommanderHands.make_sidearm(s.team, weapon, worn)
	for h: CommanderHands in [_long_hands, _side_hands]:
		cam.add_child(h)
		h.visible = false
		if h.pump != null:
			h.pump.sounded.connect(_pumped)
		elif h.change != null:
			h.change.sounded.connect(Sfx.own_works)
	frag = HandGrenade.new()
	strike = ButtStroke.new()
	thrown = BlastThrow.new()
	if GrenadeHands.has():
		grenade_hands = GrenadeHands.make(s.team, worn)
		grenade_hands.sounded.connect(Sfx.own_works)
		cam.add_child(grenade_hands)
	if FirstPersonArms.has() and (CommanderBody.in_air(s) or not s.srv):
		# (another computer hears that he's in the air a moment after it hears of him)
		chute_hands = ChuteHands.make(s.team, worn)
		chute_hands.opened.connect(_canopy_fills)
		if world.ground_y(s.position) + JUST_OUT > s.position.y:
			chute_hands.age = 9.0  # (taken over on the way down: it's open already)
		cam.add_child(chute_hands)
	hands = _side_hands if pistol_out else _long_hands
	# (held somewhere from the first frame: he brings it up as he steps out)
	hands.lowered = 1.0
	hands.pose(0.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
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
	if world.door_opened.is_connected(_door_opened):
		world.door_opened.disconnect(_door_opened)
	if hud:
		hud.queue_free()
		hud = null
	if scope:
		scope.queue_free()
		scope = null
	if _shock_layer:
		_shock_layer.queue_free()
		_shock_layer = null
	shock = 0.0
	if _spot:
		_spot.queue_free()
		_spot = null
	if grenade_hands:
		grenade_hands.queue_free()
		grenade_hands = null
	if chute_hands:
		chute_hands.queue_free()
		chute_hands = null
	if ladder_hands:
		ladder_hands.queue_free()
		ladder_hands = null
	_ladder = null
	if hands:
		_long_hands.queue_free()
		_side_hands.queue_free()
		_long_hands = null
		_side_hands = null
		hands = null
	var was := s
	s = null
	PilotView.give_camera_back(world, _saved)
	if not is_instance_valid(was) or was.gone or (was.life != Soldier.Life.ALIVE and was.life != Soldier.Life.HIDDEN):
		pilot.lost_here = world.time  # (the barracks counts the wait for his next from here)
	if is_instance_valid(was):
		was.hide_model = false
		was.view_muzzle = null
		if not was.gone:
			# the map again, over where he is (or fell)
			world.cam.focus(was.position)


func _typing() -> bool:
	return (world != null and world.hud != null and world.hud.typing) or Keys.capturing or Keys.console_open


func _process(dt: float) -> void:
	if not is_instance_valid(s) or not s.is_inside_tree():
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
		_touch_down()
	_was_chute = aloft
	_find_his_feet(dt)
	_follow(dt)
	_read()
	_find_ladder(dt)
	_feel(dt)
	_place(dt)
	_climb_rungs(dt)
	_point()
	_tick_shock(dt)


const FEET := 1.05  # how long the landing stays in his knees (s)
const EYES_UP := 0.75  # and how long he takes to look up from the ground to the fight (s)
const SINKS := 0.34  # how far down he goes (m)


## His boots are on the ground: the thud of it, and his knees give.
func _touch_down() -> void:
	_feet_t = 0.0
	_looks_up = maxf(0.0, -pilot.controls.aim_pitch)
	if chute_hands != null or view_name() == EYES:
		Sfx.own_works("own_touchdown")
	if Settings.get_v("shake") and view_name() == EYES:
		_punch += Vector3(-0.05, 0.012, -0.03)


## What's left of the landing, this frame: down quickly and up again slowly, his
## eyes coming up off the ground meanwhile (on top of wherever his player looks).
func _find_his_feet(dt: float) -> void:
	if _feet_t < 0.0:
		return
	var was := _feet_t
	_feet_t += dt
	pilot.controls.aim_pitch += _looks_up * (smoothstep(0.1, EYES_UP, _feet_t) - smoothstep(0.1, EYES_UP, was))
	if _feet_t >= FEET:
		_feet_t = -1.0


## How far down his knees have let him (m).
func _sunk() -> float:
	return SINKS * smoothstep(0.0, 0.16, _feet_t) * (1.0 - smoothstep(0.2, FEET, _feet_t)) if _feet_t >= 0.0 else 0.0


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
			c.aim_yaw = float(test_hold.aim) + _climbed.x
		if test_hold.has("pitch"):
			c.aim_pitch = float(test_hold.pitch) + _climbed.y
		for pair: Array in [["fire", PilotInput.FIRE], ["missile", PilotInput.MISSILE], ["smoke", PilotInput.SMOKE],
				["ads", PilotInput.AIM], ["jump", PilotInput.JUMP], ["melee", PilotInput.MELEE]]:
			if test_hold.has(String(pair[0])):
				c.buttons |= int(pair[1])
		take_in_hand(float(test_hold.get("side", 0.0)) > 0.5)
		if pistol_out:
			c.buttons |= PilotInput.SIDEARM
		if test_hold.has("light") and hands != null and hands.lamp != null:
			hands.lamp.visible = float(test_hold.light) > 0.5
		if test_hold.has("look") and hands != null and hands.look_over != null and hands.look_over.at < 0.0 and hands.look_over.much <= 0.0:
			look_over()
		var using := float(test_hold.get("use", 0.0)) > 0.5
		if using and not _test_used:
			use_tower()
		_test_used = using
		for what: String in HandSignal.SIGNALS:
			if float(test_hold.get(what, 0.0)) > 0.5 and hands != null and hands.signals.what == "":
				tell(what)
		return
	if pistol_out:
		c.buttons |= PilotInput.SIDEARM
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
	var want_sprint := shift and c.throttle > 0.0 and not _no_sprint
	if want_sprint and stance != Soldier.Post.STAND:
		stance = Soldier.Post.STAND  # (up and running: the sprint key gets him off the ground)
	for pair: Array in [["foot_fire", PilotInput.FIRE], ["foot_aim", PilotInput.AIM], ["foot_reload", PilotInput.MISSILE],
			["foot_grenade", PilotInput.SMOKE], ["foot_jump", PilotInput.JUMP], ["foot_melee", PilotInput.MELEE]]:
		if Keys.held(String(pair[0])):
			c.buttons |= int(pair[1])
	c.lift = _lift(want_sprint and not c.has(PilotInput.AIM) and not c.has(PilotInput.FIRE))


## The weapon his player has him holding here, which the host's word on is a moment behind.
func gun() -> Dictionary:
	if s.wdef.is_empty() or not s.gun_override.is_empty():
		return s.cur_weapon()
	return Defs.WEAPONS[Sidearm.KEY] if pistol_out else (s.own_weapon() if s.side_out else s.wdef)


## Has him take his pistol out, or put it by for the weapon he came with.
func take_in_hand(pistol: bool) -> void:
	if pistol == pistol_out or s.wdef.is_empty() or not s.gun_override.is_empty() or CommanderBody.in_air(s):
		return
	pistol_out = pistol
	_changing = true
	_pull_t = 0.0
	_reload = -1.0
	_climb_due = Vector2.ZERO
	# (what the host said of the other's rounds isn't said of this one's)
	_mag_told = -1
	_mag = 0
	_dry = true
	_shot_t = maxf(_shot_t, Sidearm.takes(pistol_out))


## The one goes down out of sight, and the other comes up in its place at once:
## none of the time it takes him is spent on an empty picture.
func _swap(dt: float) -> void:
	var coming := _side_hands if pistol_out else _long_hands
	if hands != coming:
		hands.lowered = move_toward(hands.lowered, hands.gone_at, dt * hands.gone_at / Sidearm.PUT_BY)
		if hands.lowered < hands.gone_at:
			return
		hands.lowered = 1.0
		hands.visible = false
		hands = coming
		hands.lowered = hands.gone_at
		s.view_muzzle = hands.flash
		Sfx.own_works("own_mag_out" if pistol_out else "own_action")
	hands.lowered = move_toward(hands.lowered, 0.0, dt * hands.gone_at / (Sidearm.DRAW if pistol_out else Sidearm.SHOULDER))
	_changing = hands.lowered > 0.0


## Has him look over what he's carrying.
func look_over() -> void:
	if hands != null and hands.look_over != null and _reload < 0.0 and not _changing and not CommanderBody.in_air(s):
		hands.look_over.ask()


## His hands for the tick about to be sent: as they are now, with any trigger
## pressed since the last one however short the press, and, if a round has gone
## since, the sight where it was as the trigger broke (the climb of that very
## round isn't in it).
func hands_now() -> PilotInput:
	var c := pilot.controls.copy()
	c.buttons |= _taps
	_taps = 0
	if _laid != Vector2.INF:
		c.aim_yaw = _laid.x
		c.aim_pitch = _laid.y
		_laid = Vector2.INF
	return c


func _unhandled_input(ev: InputEvent) -> void:
	if s == null:
		return
	if ev.is_pressed() and not ev.is_echo() and not _typing():
		# (a click can be over before the next frame reads the keys)
		for pair: Array in [["foot_fire", PilotInput.FIRE], ["foot_reload", PilotInput.MISSILE], ["foot_jump", PilotInput.JUMP], ["foot_melee", PilotInput.MELEE], ["foot_grenade", PilotInput.SMOKE]]:
			if Keys.is_event(ev, String(pair[0])):
				_taps |= int(pair[1])
				if int(pair[1]) == PilotInput.FIRE:
					_pull_t = Sidearm.PULL_KEPT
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
	if buying and _buy(ev):
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if not _changing:
			take_in_hand(not pistol_out)
		get_viewport().set_input_as_handled()
		return
	match Keys.action_for(ev, ["foot_primary", "foot_sidearm", "foot_map", "foot_use", "foot_view", "foot_crouch", "foot_prone", "foot_mark", "foot_supply", "foot_light", "foot_inspect", "help"]):
		"foot_map":
			pilot.release()
		"foot_primary":
			take_in_hand(false)
		"foot_sidearm":
			take_in_hand(true)
		"foot_supply":
			buying = not buying and not HudTrench.state(world).is_empty()
			if buying:
				tell("call")
		"foot_mark":
			mark()
		"foot_light":
			if hands != null and hands.switch_lamp():
				Sfx.ui("click", -6.0, 1.5)
		"foot_inspect":
			look_over()
		"foot_use":
			var seat := boardable()
			if seat != null:
				pilot.request(seat)
			else:
				use_tower()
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
		"help":
			card = not card
		_:
			return
	get_viewport().set_input_as_handled()


## (Trench Assault) A number key with the supply strip up buys what it's on.
func _buy(ev: InputEvent) -> bool:
	var st := HudTrench.state(world)
	if st.is_empty():
		buying = false
		return false
	var shop: Array = st.shop
	for i: int in mini(shop.size(), 9):
		if Keys.is_event(ev, "group_%d" % (i + 1)):
			HudTrench.buy(world, shop[i])
			return true
	return false


## He marks what he's looking at, for his side (`FieldMarks`): never
## himself, nor the vehicle he's beside.
func mark() -> Dictionary:
	tell("point")
	return FieldMarks.mark(world, world.cam.cam, [s])


const DOOR_REACH := 2.2  # (m)


## A door went, somewhere: if it's the one he's walking into, that was his hand on it.
func _door_opened(at: Vector3) -> void:
	var off := Defs.flat(at - drawn())
	if stride > 0.1 and off.length() < DOOR_REACH and off.normalized().dot(Defs.flat(aim_dir()).normalized()) > 0.5:
		tell("shove")
		if sprint > 0.5:
			# (shouldered open at a run: it jolts him)
			_punch += Vector3(-0.03, 0.02, 0.025)


const NOSE := 0.5  # a wall this near his eyes leaves no room for his weapon at all (m)


## How much of the room his weapon wants in front of him a wall (or a vehicle)
## takes up, 0 to 1. The ground doesn't count: he lies on that.
func _cramped() -> float:
	if view_name() != EYES or not hands.visible:
		return 0.0
	var from := drawn() + Vector3.UP * eye_height()
	var most := hands.reach() + 0.15
	var hit: Dictionary = world.combat.ray(from, from + aim_dir() * most)
	# (none at all out from inside a thing: he's under a roof that's one block)
	if not hit.has("collider") or (hit.normal as Vector3).length_squared() < 0.5:
		return 0.0
	return clampf((most - from.distance_to(hit.position)) / (most - NOSE), 0.0, 1.0)


## Shows him telling the others something with his free hand (HandSignal), if it is free.
func tell(what: String) -> void:
	if hands != null and hands.visible and hands.can_signal(ads, sprint if what != "shove" else 0.0, _reload):
		if hands.look_over != null:
			hands.look_over.stop()
		if hands.first != null:
			hands.first.stop()
		hands.signals.give(what)


## Turn his head: left and up are positive (radians).
func look(left: float, up: float) -> void:
	var c := pilot.controls
	c.aim_yaw = wrapf(c.aim_yaw + left, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + up, -PITCH_MOST, PITCH_MOST)
	_turned += Vector2(left, up)
	# (what he pulls back of the climb himself isn't given back to him again)
	if up < 0.0 and _climbed.y > 0.0:
		_climbed.y = maxf(0.0, _climbed.y + up)
	if left * _climbed.x < 0.0:
		_climbed.x = signf(_climbed.x) * maxf(0.0, absf(_climbed.x) - absf(left))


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


## The tower he can climb from where he stands (the foot of its stairs or
## its ladder within reach) or, up one, the one he's up (Vantage).
func climbable() -> Structure:
	if s == null or CommanderBody.in_air(s) or s.life != Soldier.Life.ALIVE:
		return null
	for st: Structure in world.vantages:
		if st.gone:
			continue
		if up_on(st) or Defs.flat(Vantage.foot(st) - s.position).length() < CommanderBody.REACH:
			return st
	return null


## Up the tower he stands at, or down from the one he's on.
func use_tower() -> void:
	var tower := climbable()
	if tower != null:
		world.send_cmd({"t": "climb", "target": 0 if up_on(tower) else tower.eid})


## Is he up (or on the way up) tower `st`? (What any computer can see: he's
## well off the ground over its footprint.)
func up_on(st: Structure) -> bool:
	return s.position.y - world.ground_y(s.position) > 2.0 and Defs.flat(s.position - st.position).length() < maxf(st.size.x, st.size.z)


## Where he is this frame, as his player's eyes ride on him.
func drawn() -> Vector3:
	return _at if _at != Vector3.INF else s.global_position


## Where he is this frame. On the host, between his last two ticks, worked out
## here: his model's own offset (Soldier.body_offset) is set later in the frame
## than the camera, and last frame's put with this tick's place threw the view
## half a step on and back at every other frame.
func _follow(dt: float) -> void:
	if s.srv:
		_at = (s.global_transform * s.ip_offset()).origin
	else:
		_at = _path.follow(s.net_pos, dt)


## How high his eyes are as he stands now.
func eye_height() -> float:
	return eye_h


## His kit as the host last told it (`Pilot.body_telemetry`): before its
## first word, what can be seen from here.
func kit() -> Dictionary:
	var t := pilot.body_telemetry()
	if float(t.hp) < 0.0:
		var w := gun()
		t = {"hp": s.health_frac(), "mag": float(w.get("mag", 0)), "reserve": 0.0, "frags": 0.0, "reload": 1.0,
			"hits": 0.0, "kills": 0.0, "hurt_x": 0.0, "hurt_z": 0.0, "heads": 0.0, "load": 0.0, "side": 1.0 if pistol_out else 0.0}
	elif _mag_told >= 0:
		t.mag = float(_mag)
	return t


## Is the view through his rifle's scope: a magnified optic, up at his eye.
func scoped() -> bool:
	return hands != null and hands.optic and ads >= SCOPE_AT and view_name() == EYES


## Can he bring his rifle up now: on his feet, not under a canopy, not
## sprinting, not changing the magazine.
func can_aim() -> bool:
	var t := kit()
	return not CommanderBody.in_air(s) and float(t.reload) >= 1.0 and not _changing and not CommanderBody.sprinting(pilot.controls) \
			and not frag.busy() and not strike.busy()


## How far through changing his magazine his hands are drawn, 0 to 1 (-1: they
## aren't): his soldier only says so ten times a second (`told`), so between
## those they go on by `by`, eased towards what he last said.
static func reload_after(now: float, told: float, by: float) -> float:
	if told < 0.0 or told >= 1.0:
		return -1.0
	if now < 0.0 or absf(told - now) > 0.15:
		return told
	return clampf(maxf(now, now + by + (told - now) * minf(by * 4.0, 1.0)), 0.0, 1.0)


const FRAG_DOUBT := 0.8  # the host's this long behind at most (s)
var _reload := -1.0


## The feel of it, this frame: the rifle coming up or going down, his stride,
## his eyes dropping with his stance, and the rounds his rifle fires as this
## computer reckons them (the kick, the flash, the climb of a burst).
func _feel(dt: float) -> void:
	var c := pilot.controls
	var t := kit()
	var aiming := c.has(PilotInput.AIM) and can_aim()
	var w := gun()
	var up_time := Gunplay.aim_time(w)
	_ads_t = move_toward(_ads_t, 1.0 if aiming else 0.0, dt / up_time)
	# (up fast and settling in: most of the way there in half the time)
	ads = 1.0 - pow(1.0 - _ads_t, 2.4)
	var sprinting := CommanderBody.sprinting(c) and not CommanderBody.in_air(s)
	sprint = move_toward(sprint, 1.0 if sprinting and stride > 0.3 else 0.0, dt / Gunplay.SPRINT_OUT)
	var post: int = s.posture if s.life == Soldier.Life.ALIVE else Soldier.Post.PRONE
	var stood := eye_h
	eye_h = lerpf(eye_h, float(EYE.get(post, EYE[Soldier.Post.STAND])), 1.0 - exp(-dt * 9.0))
	# the stride, from how far he's gone since the last frame
	var at := drawn()
	var moved := 0.0
	var dropped := 0.0
	var going := Vector3.ZERO
	if _last_at != Vector3.INF and dt > 0.0:
		moved = Defs.flat(at - _last_at).length()
		dropped = _last_at.y - at.y
		going = (at - _last_at) / dt
	_last_at = at
	var speed := moved / maxf(dt, 0.0001)
	stride = lerpf(stride, clampf(speed / Soldier.SPEEDS[0], 0.0, 1.6) if not CommanderBody.in_air(s) else 0.0, 1.0 - exp(-dt * 8.0))
	# (his stride lengthens as he runs: fewer, longer steps)
	step = fmod(step + moved * lerpf(3.6, 2.6, sprint), TAU * 2.0)
	_hear(dt, post, dropped)
	_punch = _punch.lerp(Vector3.ZERO, 1.0 - exp(-dt * 11.0))
	# (down in a tenth of a second and up again in three, however slow the frames)
	var steps := ceili(dt / 0.008)
	for i in steps:
		var h := minf(dt, 0.1) / steps
		_knees_v += (-_knees * 170.0 - _knees_v * 24.0) * h
		_knees += _knees_v * h
	_fov_kick *= exp(-dt * 16.0)
	_turn = _turned / maxf(dt, 0.0001)
	_turned = Vector2.ZERO
	# (till the host has him change over too, what it says is of the other weapon)
	var heard := pilot.body_telemetry()
	var same := float(heard.hp) < 0.0 or (float(heard.side) > 0.5) == pistol_out
	if same:
		_count_rounds(int(heard.mag), c.has(PilotInput.FIRE))
	# his rifle, as this computer reckons it fires with the trigger held (the
	# host fires the very rounds: these are the kick, the flash and the crack of
	# them, at the instant he pulls it rather than when the host's word is back)
	if thrown.run(dt, s.act == Soldier.Act.FLUNG and s.life == Soldier.Life.ALIVE):
		Sfx.play("land", s.global_position, 0.0, 0.8)
		Sfx.own_works("own_ground")
	if thrown.busy():
		strike.drop()
	_grenade(dt, heard)
	_strike(dt)
	_climb_over(dt)
	var loaded := _mag > 0 and float(t.reload) >= 1.0 and same and not frag.busy() and not strike.busy() and not thrown.busy()
	_shot_t = maxf(_shot_t - dt, -dt)
	if sprint > 0.0 and sprinting:
		_shot_t = maxf(_shot_t, Gunplay.SPRINT_OUT)
	_since_shot += dt
	_bloom = maxf(0.0, _bloom - dt * Gunplay.BLOOM_SETTLE)
	# (a pistol: a round for each pull, however long he holds it)
	var down := c.has(PilotInput.FIRE)
	_pull_t = Sidearm.PULL_KEPT if down and not _pulling else _pull_t - dt
	_pulling = down
	var pulled := _ladder == null and (_pull_t > 0.0 if w.has("semi") else down or _taps & PilotInput.FIRE != 0)
	if pulled and loaded and not w.is_empty() and not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE:
		while _shot_t <= 0.0 and _mag > 0:
			_shot_t += Gunplay.interval(w)
			_fired(w, aiming)
			if w.has("semi"):
				_pull_t = 0.0
				break
	elif _since_shot > Gunplay.interval(w) * 1.6:
		_burst = 0
	_climb(dt, w)
	# the trigger pulled on an empty chamber: the hammer falls on nothing
	var dry := c.has(PilotInput.FIRE) and _mag <= 0 and same and not CommanderBody.in_air(s) and not frag.busy() and not strike.busy()
	if dry and not _dry:
		Sfx.play("click", s.global_position + Vector3.UP * 1.3, -4.0, 0.8)
	_dry = dry
	# how wide his rounds may go, as the host reckons it
	spread = lerpf(spread, Gunplay.cone(post, _ads_t, stride + sprint, s.act == Soldier.Act.VAULT, _bloom, float(w.get("hip", 1.0))), 1.0 - exp(-dt * 22.0))
	if hands:
		if frag.busy() or strike.busy():
			_reload = -1.0  # (the magazine he was changing he'll begin on again)
		elif hands.pump != null and not same:
			_reload = -1.0
		elif hands.pump != null:
			_reload = -1.0  # (a shell at a time: his hands follow it themselves)
			var enough := _mag > 0 and (hands.pulled or sprinting)
			hands.pump.load_now.follow(dt, int(t.load) as ShellLoad.Step, float(t.reload), int(heard.mag), int(w.get("mag", 1)), int(t.reserve), enough)
		elif same:
			hands.reload_time = RifleReload.time(w, int(heard.mag) <= 0)
			_reload = reload_after(_reload, float(t.reload), dt / hands.reload_time)
		if not hands.dressed and s.model != null and s.model.skinned != null:
			hands.dress(s.model.skinned)
		hands.visible = view_name() == EYES and not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE and not scoped() and (chute_hands == null or not chute_hands.visible)
		# a grenade in his hand: the rifle dropped out of the way till it's gone
		var throwing := frag.busy() and (frag.step != HandGrenade.Step.AFTER or frag.t < HandGrenade.AFTER * 0.55)
		# (and slung while he's on a ladder)
		var away := throwing or _ladder != null or thrown.disarmed()
		if _changing:
			_swap(dt)
			hands.visible = hands.visible or view_name() == EYES and not CommanderBody.in_air(s) and s.life == Soldier.Life.ALIVE
		else:
			hands.lowered = move_toward(hands.lowered, 1.0 if away else 0.0, dt * (4.0 if not away else 5.0 if _ladder != null else 8.0))
			if hands.lowered >= 1.0 and (_ladder != null or throwing and grenade_hands != null):
				hands.visible = false
		if hands.visible and _raised != s.eid:
			# his boots are on the ground: up it comes, and he makes it ready
			_raised = s.eid
			hands.lowered = hands.gone_at
			if hands.first != null:
				hands.first.begin()
		hands.strike = strike.t
		hands.over = _over
		hands.lean = lerpf(hands.lean, c.strafe * clampf(stride, 0.0, 1.0), 1.0 - exp(-dt * 9.0))
		hands.pulled = c.has(PilotInput.FIRE)
		hands.empty = _mag == 0 if float(t.reload) >= 1.0 and same and _mag_told >= 0 else hands.empty
		var busy := _reload >= 0.0 or aiming or hands.pulled or frag.busy() or strike.busy() or (hands.pump != null and hands.pump.busy())
		hands.crawling = move_toward(hands.crawling, 1.0 if post == Soldier.Post.PRONE and stride > 0.12 and not busy else 0.0, dt * 4.0)
		hands.sliding = move_toward(hands.sliding, 1.0 if s.act == Soldier.Act.SLIDE and not busy else 0.0, dt * 6.0)
		hands.cramped = lerpf(hands.cramped, _cramped(), 1.0 - exp(-dt * 13.0))
		# (crouching and getting up again throw its weight about as a step does)
		var sinks := (eye_h - stood) / maxf(dt, 0.001) * 0.4
		hands.weigh(dt, Basis(Vector3.UP, c.aim_yaw).inverse() * going + Vector3.UP * sinks)
		hands.pose(dt, ads, sprint, _reload, step, stride, _turn)
	_through_scope(dt)
	_come_down(dt)
	if grenade_hands != null:
		if not grenade_hands.dressed and s.model != null and s.model.skinned != null:
			grenade_hands.dress(s.model.skinned)
		grenade_hands.pose(dt, frag, step, stride, _turn)
		grenade_hands.visible = grenade_hands.visible and view_name() == EYES


## Is he on a ladder (Vantage.rungs), and whose?
func _find_ladder(dt: float) -> void:
	var on: Structure = null
	if s.act == Soldier.Act.CLIMB and s.life == Soldier.Life.ALIVE:
		on = _ladder if is_instance_valid(_ladder) and not _ladder.gone else climbable()
	if on == null or not Vantage.ladder(on):
		_ladder = null
		return
	if _ladder == null:
		_ladder_t = 0.0
		_ladder_eye = world.cam.cam.global_position
	_ladder = on
	_ladder_t += dt
	if _ladder_t < LADDER_TURN:
		var out := (Vantage.rungs(on)[0] as Transform3D).basis.z
		var c := pilot.controls
		var k := 1.0 - exp(-dt * 8.0)
		c.aim_yaw = lerp_angle(c.aim_yaw, Defs.yaw_of(-out), k)
		c.aim_pitch = lerpf(c.aim_pitch, 0.3, k)


## Are his hands on a ladder, and his weapon slung?
func on_ladder() -> bool:
	return _ladder != null


## His hands on its rungs, once his eyes are where they'll be this frame.
func _climb_rungs(dt: float) -> void:
	if _ladder == null:
		if ladder_hands != null:
			ladder_hands.pose(dt, Transform3D.IDENTITY)
		return
	if ladder_hands == null:
		if not FirstPersonArms.has():
			return
		ladder_hands = LadderHands.make(s.team, s.model.skinned if s.model != null else null)
		ladder_hands.grabbed.connect(Sfx.own_works.bind("own_plant"))
		world.cam.cam.add_child(ladder_hands)
	elif not ladder_hands.dressed and s.model != null and s.model.skinned != null:
		ladder_hands.dress(s.model.skinned)
	var rungs := Vantage.rungs(_ladder)
	# (not till his weapon's out of them)
	var free := hands == null or not hands.visible or hands.lowered >= hands.gone_at
	ladder_hands.pose(dt, world.cam.cam.global_transform, rungs[0], rungs[1], rungs[2] if free else 0)
	ladder_hands.visible = ladder_hands.visible and view_name() == EYES


const JUST_OUT := 66.0  # higher than this he's just left the aircraft (m)


## His hands on the toggles, as long as he's under his canopy.
func _come_down(dt: float) -> void:
	if chute_hands == null:
		return
	if not CommanderBody.in_air(s):
		# (nothing he's asked to do waits for it)
		var c := pilot.controls
		var wanted := c.has(PilotInput.FIRE) or c.has(PilotInput.AIM) or view_name() != EYES
		if chute_hands.age > 1.0 and (wanted or not chute_hands.let_go(dt)):
			chute_hands.queue_free()
			chute_hands = null
		elif chute_hands.age <= 1.0:
			chute_hands.visible = false
		return
	if not chute_hands.dressed and s.model != null and s.model.skinned != null:
		chute_hands.dress(s.model.skinned)
	chute_hands.pose(dt, pilot.controls.strafe, -pilot.controls.throttle, drawn().y - world.ground_y(drawn()))
	chute_hands.visible = chute_hands.visible and view_name() == EYES


## It has filled over him: a crack of cloth, and he's hauled up by his shoulders.
func _canopy_fills() -> void:
	Sfx.own_works("own_canopy")
	if Settings.get_v("shake") and view_name() == EYES:
		_punch += Vector3(-0.11, 0.02, 0.045)


## The grenade in his hand this frame, begun here as the key goes down and not a
## moment later, when the host's word on it is back. If the host never has him
## at it, it's put away again.
func _grenade(dt: float, heard: Dictionary) -> void:
	var down := pilot.controls.has(PilotInput.SMOKE) or _taps & PilotInput.SMOKE != 0
	var may := float(heard.frags) >= 1.0 and not CommanderBody.in_air(s) and not _changing and s.life == Soldier.Life.ALIVE and s.gun_override.is_empty() and not strike.busy() and not thrown.busy()
	if frag.asked(down, may):
		_frag_doubt = 0.0
	frag.run(dt, down)
	_frag_doubt = _frag_doubt + dt if frag.busy() and float(heard.frag) == 0.0 else 0.0
	if s.life != Soldier.Life.ALIVE or (_frag_doubt > FRAG_DOUBT and frag.step != HandGrenade.Step.AFTER):
		frag.drop()


## A blow with the butt of his rifle, begun here as the key goes down. As it
## lands on a man his arms and his head feel it.
func _strike(dt: float) -> void:
	var may := not CommanderBody.in_air(s) and not _changing and not frag.busy() and not thrown.busy() and s.life == Soldier.Life.ALIVE and not gun().is_empty()
	if strike.asked(pilot.controls.has(PilotInput.MELEE) or _taps & PilotInput.MELEE != 0, may):
		Sfx.own_works("own_swing")
	if strike.run(dt):
		var steady := 1.0 if Settings.get_v("shake") else 0.0
		_punch += Vector3(-0.012, 0.018, 0.022) * steady
		var man := CommanderBody.melee_mark(s.position, pilot.controls.aim_yaw, s.team, world.soldiers_near(s.position, CommanderBody.MELEE_REACH + 0.5))
		if man != null:
			Sfx.own_works("own_butt")
			if world.fx != null:
				world.fx.own_blow(man, (man.position - s.position).normalized())
			_punch += Vector3(0.03, -0.012, -0.03) * steady
			if hands:
				hands.jolt(Vector3(1.4, 1.2, -1.6))
	if s.life != Soldier.Life.ALIVE:
		strike.drop()


## Going over a wall or a fence, by his own feet or with a jump: a hand on the
## top of it, if he has one free.
func _climb_over(dt: float) -> void:
	if _over >= 0.0:
		_over += dt
		if _over >= WallHand.LASTS:
			_over = -1.0
		return
	var going := s.act == Soldier.Act.VAULT and world.nav != null and world.nav.kind_at(s.position) == Nav.LOW
	var begins := going and not _was_over
	_was_over = going
	if begins and not frag.busy() and not strike.busy() and not _changing and ads < 0.3 and _reload < 0.0 \
			and (hands == null or hands.pump == null or not hands.pump.busy()):
		_over = 0.0
		Sfx.own_works("own_plant")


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
	# landing: he was coming down fast and has stayed level since (his height
	# may stand still for a frame in the middle of a fall)
	var vy := dropped / dt
	if aloft:
		_fall = 0.0
	elif vy > 2.2:
		_fall = maxf(_fall, vy)
	_level_t = _level_t + dt if vy < 0.5 else 0.0
	if _fall > 0.0 and _level_t > LANDED_AFTER:
		Sfx.play("land", feet, -10.0 + minf(_fall - 2.2, 4.0) * 1.5, 0.95)
		# his knees take it, and his head goes down with them
		_knees_v += 0.28 * minf(_fall, 6.0)
		_fall = 0.0
		_foot = int(step / PI)
	# dropping onto his hip into a slide: the scuff of it
	var sliding := s.act == Soldier.Act.SLIDE
	if sliding and not _was_slide:
		Sfx.play("land", feet, -12.0, 1.15)
		Sfx.own_works("own_ground")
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
			if wading:
				Sfx.play("splash", feet, vol - 4.0, 1.4)
			elif post == Soldier.Post.PRONE:
				# (his sleeves and his kit dragged through the grass, no boot in it)
				Sfx.own_works("own_crawl")
			else:
				Sfx.play("step" if foot & 1 == 0 else "step2", feet, vol)
	# the grenade's lever springing off as it leaves his hand (GrenadeHands says so for itself)
	var throwing := s.act == Soldier.Act.THROW
	if grenade_hands == null and throwing and not _was_throw:
		Sfx.play("spoon", feet + Vector3.UP * 1.4, -6.0)
	_was_throw = throwing
	# his hands on the magazine: out as the change begins, home as it ends
	# (the modelled ones say for themselves: RifleReload)
	var t := kit()
	var reloading := float(t.reload) >= 0.0 and float(t.reload) < 1.0
	if reloading != _was_reload and (hands == null or (hands.pump == null and hands.change == null)):
		Sfx.play("mag_in" if _was_reload else "mag_out", feet + Vector3.UP * 1.2, -8.0)
	_was_reload = reloading


## His shotgun's works, as his hands show them. A fired shell lands a moment
## after the pump throws it out.
func _pumped(what: String) -> void:
	Sfx.own_works(what)
	if what == "pump_back":
		Sfx.play("brass", s.global_position + aim_dir().cross(Vector3.UP).normalized() * 1.2, -20.0, 0.62, &"Effects", false, randf_range(0.55, 0.7))


## A round goes (as this computer reckons it): the rifle kicks, the muzzle
## climbs, and a little to one side and the other as a burst goes on.
func _fired(w: Dictionary, aiming: bool) -> void:
	shots += 1
	_burst += 1
	_mag -= 1
	_since_shot = 0.0
	_bloom = minf(1.0, _bloom + Gunplay.BLOOM_ROUND)
	var c := pilot.controls
	if _laid == Vector2.INF:
		_laid = Vector2(c.aim_yaw, c.aim_pitch)
	var jump: float = Gunplay.handling(w)[5]
	_climb_due += Gunplay.climb(w, _burst, aiming, s.posture)
	if hands:
		hands.fired(jump, ads)
	# the jolt of the butt in his shoulder, on top of the climb: gone in a
	# moment. A tilt and a nudge, never the line of sight: that's his to hold
	var jolt := 1.0 if Settings.get_v("shake") else 0.0
	_punch.z += (0.0045 if _burst & 1 == 0 else -0.0045) * jump * jolt * lerpf(1.0, 0.6, ads)
	_fov_kick = minf(_fov_kick + FOV_KICK * jump * jolt, FOV_KICK * 2.0)
	var full := maxi(int(w.get("mag", 30)), 1)
	if _burst & 1 == 1 and not w.has("shells"):
		var side := aim_dir().cross(Vector3.UP).normalized()
		Sfx.play("brass", s.global_position + side * 1.2, -15.0, 1.0, &"Effects", false, randf_range(0.4, 0.6))
	Sfx.own_shot(String(w.get("cart", "")), clampf(1.0 - _mag / (full * 0.34), 0.0, 1.0), w.has("quiet"))


## The rounds in his magazine as this computer counts them: the host's word
## when it changes, less what he's fired since that it hasn't heard of.
func _count_rounds(told: int, firing: bool) -> void:
	if told < 0:
		return
	if told != _mag_told or not firing and _since_shot > 0.4:
		# (while he's firing the host is a round or two behind: only a new
		# magazine, or a count well off his own, is believed over his)
		if told > _mag_told or _mag_told < 0 or absi(told - _mag) > 3 or _since_shot > 0.4:
			_mag = told
		_mag_told = told


## The muzzle's climb: each round's goes into his aim quickly but smoothly, and
## once he lets up what he hasn't pulled down himself settles back to where
## he was aiming, so the next burst starts on the same man.
func _climb(dt: float, w: Dictionary) -> void:
	var into := _climb_due * (1.0 - exp(-dt * CLIMB_IN))
	_climb_due -= into
	if _since_shot > Gunplay.interval(w) + CLIMB_HOLD:
		into -= _climbed * (1.0 - exp(-dt * float(Gunplay.handling(w)[4])))
	_climbed += into
	var c := pilot.controls
	c.aim_yaw = wrapf(c.aim_yaw + into.x, -PI, PI)
	c.aim_pitch = clampf(c.aim_pitch + into.y, -PITCH_MOST, PITCH_MOST)


## He's been hit, from `from` (a direction on the ground, toward whoever
## hurt him): his head is knocked away from it (the HUD calls this as it sees
## his health drop).
func flinch(from: Vector3) -> void:
	if view_name() != EYES:
		return
	var aim := Defs.flat(aim_dir()).normalized()
	var side := aim.cross(Vector3.UP).dot(from.normalized()) if from.length() > 0.01 else 0.0
	_punch += Vector3(0.025, side * 0.02, side * 0.05)  # (a turn and a tilt to the left, for a hit from the right)


## A shell bursting close to him: the blast knocks his head back and to one
## side, and for a few seconds after he's stunned: his sight blurred and
## drained of colour (SHELL_SHOCK), the battle heard as if through cotton and
## a high ringing in his ears (Sfx.shell_shock), all fading as he comes to.
## The closer and heavier, the worse; a grenade a few metres off is enough.
func blast_near(p: Vector3, size: float) -> void:
	if not is_instance_valid(s) or s.life != Soldier.Life.ALIVE:
		return
	var eye := s.global_position + Vector3.UP * eye_h
	var d := eye.distance_to(p)
	var reach := 4.0 + 7.0 * size
	if d >= reach:
		return
	var k := pow(1.0 - d / reach, 1.4) * clampf(size, 0.4, 1.5)
	if Settings.get_v("shake"):
		var away := Defs.flat(eye - p).normalized()
		var side := Defs.flat(aim_dir()).normalized().cross(Vector3.UP).dot(away)
		_punch += Vector3(0.07 * k, side * 0.04 * k, side * 0.04 * k)
		if not thrown.busy():
			thrown.side = -1.0 if side < 0.0 else 1.0
		# (a barrage's bursts mustn't add up into a spin: he's knocked, not rolled over)
		_punch = Vector3(clampf(_punch.x, -0.12, 0.12), clampf(_punch.y, -0.08, 0.08), clampf(_punch.z, -0.06, 0.06))
	shock = minf(1.0, maxf(shock, k))
	Sfx.shell_shock(k)


## The laser's dot, on the first thing the rifle points at: the way it points
## at the hip as at his eye, so it's where a round goes if it goes true.
const LASER_REACH := 220.0
func _point() -> void:
	var on := hands != null and hands.laser and hands.visible and sprint < 0.2 and _reload < 0.0 and hands.lowered < 0.1
	if not on:
		if _spot != null:
			_spot.visible = false
		return
	if _spot == null:
		_spot = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_spot.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.disable_fog = true
		m.albedo_color = Color(4.0, 0.25, 0.15)
		var glow := GradientTexture2D.new()
		glow.width = 64
		glow.height = 64
		glow.fill = GradientTexture2D.FILL_RADIAL
		glow.fill_from = Vector2(0.5, 0.5)
		glow.fill_to = Vector2(1.0, 0.5)
		glow.gradient = Gradient.new()
		glow.gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.3, 1.0])
		glow.gradient.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(0.2, 0.2, 0.2), Color.BLACK])
		m.albedo_texture = glow
		_spot.material_override = m
		_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_spot)
	var from := world.cam.cam.global_position
	var dir := aim_dir()
	var hit: Dictionary = world.combat.ray(from, from + dir * LASER_REACH)
	var near := LASER_REACH if hit.is_empty() else from.distance_to(hit.position)
	var man := CommanderBody.man_struck(world, s, from, dir, near)
	if not man.is_empty():
		near = from.distance_to(man[0]) - 0.12
	_spot.visible = near < LASER_REACH
	# (the size of a coin at his feet, and never too small to see further off)
	_spot.scale = Vector3.ONE * (0.03 + near * 0.0042)
	_spot.global_position = from + dir * maxf(near - 0.03 - near * 0.002, 0.2)


## The glass of his scope, and the sun in it if nothing stands in its way.
func _through_scope(dt: float) -> void:
	if not scoped():
		if scope != null:
			scope.look(dt, false, hands, world.cam.cam, Vector3.ZERO)
		return
	if scope == null:
		scope = ScopeView.new()
		add_child(scope)
	scope.fit(hands.mark, hands.sight)
	var sun := Vector3.ZERO
	var atmo: Atmosphere = world.atmo
	if atmo != null and atmo.sun != null and atmo.sun.visible:
		sun = atmo.sun.global_basis.z
		var from := world.cam.cam.global_position
		# (looked for only with it ahead of him)
		if sun.dot(aim_dir()) < 0.7 or not (world.combat.ray(from, from + sun * 120.0) as Dictionary).is_empty():
			sun = Vector3.ZERO
	scope.look(dt, true, hands, world.cam.cam, sun)


func _tick_shock(dt: float) -> void:
	if shock <= 0.0 and _shock_layer == null:
		return
	shock = maxf(0.0, shock - dt / 4.0)
	_shock_clock += dt
	if _shock_layer == null:
		_shock_layer = CanvasLayer.new()
		_shock_layer.layer = -1  # (over the battle, under his HUD)
		var rect := ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shock_mat = ShaderMaterial.new()
		_shock_mat.shader = SHELL_SHOCK
		rect.material = _shock_mat
		_shock_layer.add_child(rect)
		add_child(_shock_layer)
	# (eased: the worst of it passes quickly, the last of it lingers)
	var amount := shock * shock * (3.0 - 2.0 * shock) if Settings.get_v("shake") else 0.0
	_shock_layer.visible = amount > 0.005 and view_name() == EYES
	_shock_mat.set_shader_parameter("amount", amount)
	_shock_mat.set_shader_parameter("clock", _shock_clock)
	if shock <= 0.0:
		_shock_layer.queue_free()
		_shock_layer = null


func _place(_dt: float) -> void:
	var cam := world.cam.cam
	var at := drawn()
	var aim := aim_dir()
	var head := at + Vector3.UP * eye_height()
	var eye := head
	var inside := view_name() == EYES
	var wide := clampf(float(Settings.get_v("fov_fps")), 50.0, 90.0)
	var fov := wide * lerpf(1.0, AIM_ZOOM, ads) * lerpf(1.0, SPRINT_WIDEN, sprint)
	if scoped():
		fov = wide * hands.magnified
	fov -= _fov_kick * fov / FOV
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
		eye += Vector3.DOWN * (_knees + _sunk() + minf(thrown.sunk(), maxf(eye_h - BlastThrow.LOWEST, 0.0))) + Vector3.UP * (sin(step * 2.0) * 0.028 * bob) + right * (sin(step) * 0.018 * bob)
		if hands != null:
			eye.y += CrawlReach.rise(step) * hands.crawling
		if _ladder != null:
			eye += (Vantage.rungs(_ladder)[0] as Transform3D).basis.z * LADDER_BACK * smoothstep(0.0, LADDER_TURN, _ladder_t)
			# (drawn in to it, not there in one frame)
			if inside and _ladder_eye.distance_to(eye) < 3.0:
				eye = _ladder_eye.lerp(eye, smoothstep(0.0, LADDER_TURN, _ladder_t))
	if not inside:
		eye.y = maxf(eye.y, world.ground_y(eye) + 0.25)
	var basis := Basis.looking_at(aim, Vector3.UP)
	if inside:
		basis = basis * Basis(Vector3.BACK, sin(step) * 0.006 * stride * (1.0 - ads)) * Basis.from_euler(_punch + thrown.tipped() * (1.0 if Settings.get_v("shake") else 0.25) + Vector3(-_knees * 0.45, 0.0, WallHand.tip(_over) + (CrawlReach.tip(step) * hands.crawling if hands else 0.0)))
	cam.global_transform = Transform3D(basis, eye)
	Sfx.ear = Vector3.INF  # (by his own ears, not from the ground the commander last looked at)
	cam.fov = fov
	cam.near = CommanderHands.NEAR if inside else 0.1
	s.hide_model = inside
	if inside and s.model != null:
		s.model.visible = false
	# what follows the commander's camera about (sound, detail) follows him
	world.cam.focus_pos = Vector3(s.position.x, 0.0, s.position.z)
