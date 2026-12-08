extends UnitTest
## A player at a vehicle's controls: what his hands do crosses the wire whole,
## each kind of vehicle answers them, and his own computer, flying ahead of
## the host, ends where the host does.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_p: Vector3) -> float:
		return 0.0


var field: Field
var made: Array[Vehicle] = []


func _field() -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)


func _vehicle(kind: String, at := Vector3.ZERO) -> Vehicle:
	var v := Vehicle.new()
	v.world = field
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.position = at
	if v.base() in ["attack_heli", "lift_heli"]:
		v.flight = HelicopterFlight.new()
		v.rotor_rpm = 1.0
	made.append(v)
	return v


func _done() -> void:
	for v in made:
		v.free()
	made.clear()
	field.queue_free()


func _hands(throttle := 0.0, steer := 0.0, strafe := 0.0, lift := 0.0, buttons := 0) -> PilotInput:
	var p := PilotInput.new()
	p.throttle = throttle
	p.steer = steer
	p.strafe = strafe
	p.lift = lift
	p.buttons = buttons
	p.snap()
	return p


func _fly(v: Vehicle, inp: PilotInput, seconds: float) -> void:
	for i in roundi(seconds * 30.0):
		PilotDrive.step(v, inp, 1.0 / 30.0)


func test_controls_cross_the_wire_as_they_were_snapped() -> void:
	var p := PilotInput.new()
	p.seq = 65535
	p.throttle = 0.337
	p.steer = -1.0
	p.strafe = 0.5
	p.lift = -0.21
	p.aim_yaw = 2.71828
	p.aim_pitch = -0.4
	p.buttons = PilotInput.FIRE | PilotInput.HOVER | PilotInput.JUMP | PilotInput.MELEE
	p.snap()
	var b := StreamPeerBuffer.new()
	p.write(b)
	eq(b.get_size(), PilotInput.BYTES, "bytes a tick")
	b.seek(0)
	var q := PilotInput.read(b)
	eq(q.seq, p.seq, "seq")
	for f in ["throttle", "steer", "strafe", "lift", "aim_yaw", "aim_pitch"]:
		eq(float(q.get(f)), float(p.get(f)), f)
	eq(q.buttons, p.buttons, "buttons")
	check(PilotInput.newer(2, 65534), "the count wraps: 2 comes after 65534")
	check(not PilotInput.newer(65534, 2), "and not the other way")
	check(not PilotInput.newer(7, 7), "a tick isn't newer than itself")


func test_a_car_drives_steers_and_brakes() -> void:
	_field()
	var car := _vehicle("hunter")
	_fly(car, _hands(1.0), 6.0)
	check(car.speed > float(car.vdef.speed) * 0.6, "foot down, she gathers speed (%.1f m/s)" % car.speed)
	check(car.position.z < -20.0, "and goes the way she faces (%.1f)" % car.position.z)
	check(absf(car.position.x) < 0.01, "straight")
	var yaw := car.rotation.y
	_fly(car, _hands(1.0, 1.0), 1.5)
	check(wrapf(car.rotation.y - yaw, -PI, PI) < -0.2, "wheel to the right turns her right")
	check(absf(car.yaw_rate) <= tan(car._max_steer()) / car._wheelbase() * absf(car.speed) + 0.001, "no tighter than full lock")
	_fly(car, _hands(0.0, 0.0, 0.0, 0.0, PilotInput.BRAKE), 6.0)
	near(car.speed, 0.0, 0.01, "brakes stop her")
	yaw = car.rotation.y
	_fly(car, _hands(0.0, 1.0), 2.0)
	near(car.rotation.y, yaw, 0.001, "a car doesn't turn standing still")
	_fly(car, _hands(-1.0), 3.0)
	check(car.speed < -1.0, "and she backs (%.1f m/s)" % car.speed)
	check(absf(car.speed) <= float(car.vdef.speed) * float(car._handling()[3]) * 1.5 + 0.01, "slower than she goes forward")
	_done()


func test_a_tank_pivots_where_it_stands_and_lays_its_gun_at_its_own_pace() -> void:
	_field()
	var tank := _vehicle("slammer")
	_fly(tank, _hands(0.0, -1.0), 2.0)
	check(tank.rotation.y > 0.3, "tracks turn her on the spot (%.2f rad)" % tank.rotation.y)
	check(tank.position.length() < 0.05, "without going anywhere")
	var inp := _hands()
	inp.aim_yaw = tank.rotation.y + PI * 0.5
	inp.snap()
	var laid := tank.turret_yaw
	PilotDrive.step(tank, inp, 1.0 / 30.0)
	check(absf(wrapf(tank.turret_yaw - laid, -PI, PI)) < 0.1, "the turret doesn't jump to the sight")
	_fly(tank, inp, 12.0)
	near(wrapf(tank.rotation.y + tank.turret_yaw - inp.aim_yaw, -PI, PI), 0.0, 0.01, "it gets there")
	inp.aim_pitch = 0.2
	PilotDrive.step(tank, inp, 1.0 / 30.0)
	near(tank.pilot_aim_dir().y, sin(0.2), 0.001, "and the gun rises with the sight")
	inp.aim_pitch = 1.0
	PilotDrive.step(tank, inp, 1.0 / 30.0)
	check(tank.pilot_aim_dir().y < sin(0.32), "as far as the mounting lets it")
	_done()


func test_a_helicopter_answers_stick_collective_and_pedals() -> void:
	_field()
	var heli := _vehicle("hummingbird", Vector3(0, 0.15, 0))
	_fly(heli, _hands(1.0), 2.0)
	check(heli.position.length() < 0.5, "on her skids the stick moves nothing")
	_fly(heli, _hands(0.0, 0.0, 0.0, 1.0), 5.0)
	check(heli.position.y > 5.0, "collective up, she climbs (%.1f m)" % heli.position.y)
	_fly(heli, _hands(0.0, 0.0, 0.0, 0.0, PilotInput.HOVER), 4.0)
	var held := heli.position.y
	_fly(heli, _hands(0.0, 0.0, 0.0, 0.0, PilotInput.HOVER), 4.0)
	near(heli.position.y, held, 0.3, "left alone, she holds her height")
	_fly(heli, _hands(1.0, 0.0, 0.0, 0.0), 5.0)
	check(heli.flight.pitch < -0.05, "stick forward, nose down")
	check(Defs.flat(heli.velocity).dot(Defs.dir_of(heli.rotation.y)) > 5.0, "and she goes forward (%.1f m/s)" % heli.speed)
	_fly(heli, _hands(0.0, 0.0, 0.0, 0.0, PilotInput.HOVER), 14.0)
	check(Defs.flat(heli.velocity).length() < 1.0, "hover hold brings her to a stop (%.2f m/s)" % Defs.flat(heli.velocity).length())
	var yaw := heli.rotation.y
	_fly(heli, _hands(0.0, 1.0, 0.0, 0.0, PilotInput.HOVER), 1.5)
	check(wrapf(heli.rotation.y - yaw, -PI, PI) < -0.2, "right pedal swings the nose right")
	var from := heli.position
	var right := Defs.dir_of(heli.rotation.y).cross(Vector3.UP)
	_fly(heli, _hands(0.0, 0.0, 1.0, 0.0), 3.0)
	check((heli.position - from).dot(right) > 2.0, "stick right slides her right (%.1f m)" % (heli.position - from).dot(right))
	_fly(heli, _hands(0.0, 0.0, 0.0, -1.0, PilotInput.HOVER), 30.0)
	near(heli.position.y, 0.15, 0.01, "collective down puts her back on the ground")
	_done()


func test_flown_by_where_he_looks_the_nose_follows_the_sight() -> void:
	_field()
	var heli := _vehicle("hummingbird", Vector3(0, 20.0, 0))
	heli.velocity = Vector3.ZERO
	# a quarter turn to the right of where she faces, the nose comes round and settles there
	var look := wrapf(heli.rotation.y - PI * 0.5, -PI, PI)
	var follow := _hands(0.0, 0.0, 0.0, 0.0, PilotInput.HOVER | PilotInput.FOLLOW)
	follow.aim_yaw = look
	follow.snap()
	_fly(heli, follow, 1.0)
	var off := absf(wrapf(heli.rotation.y - follow.aim_yaw, -PI, PI))
	check(off < PI * 0.5 - 0.3, "she's coming round to the sight (%.2f rad off)" % off)
	var most := 0.0
	for i in 150:
		_fly(heli, follow, 1.0 / 30.0)
		most = maxf(most, absf(wrapf(heli.rotation.y - follow.aim_yaw, -PI, PI)))
	near(wrapf(heli.rotation.y - follow.aim_yaw, -PI, PI), 0.0, 0.03, "and settles on it")
	# forward is forward of the nose, wherever the sight has taken it
	_fly(heli, _with_aim(_hands(1.0, 0.0, 0.0, 0.0, PilotInput.HOVER | PilotInput.FOLLOW), look), 4.0)
	check(Defs.flat(heli.velocity).dot(Defs.dir_of(look)) > 4.0, "W flies her the way he looks (%.1f m/s)" % heli.speed)
	# a bank at speed no longer carries the nose off the sight
	_fly(heli, _with_aim(_hands(1.0, 0.0, 1.0, 0.0, PilotInput.FOLLOW), look), 3.0)
	near(wrapf(heli.rotation.y - look, -PI, PI), 0.0, 0.08, "sliding right at speed she still looks where he does")
	# a drone the same
	var drone := _vehicle("darter", Vector3(30.0, 20.0, 0))
	var east := wrapf(drone.rotation.y - 1.0, -PI, PI)
	_fly(drone, _with_aim(_hands(0.0, 0.0, 0.0, 0.0, PilotInput.FOLLOW), east), 4.0)
	near(wrapf(drone.rotation.y - east, -PI, PI), 0.0, 0.05, "a drone turns to the sight too")
	_done()


func _with_aim(p: PilotInput, yaw: float) -> PilotInput:
	p.aim_yaw = yaw
	p.snap()
	return p


func test_a_boat_answers_engines_and_helm() -> void:
	_field()
	var boat := _vehicle("rhib")
	_fly(boat, _hands(1.0), 6.0)
	check(boat.speed > 3.0, "engines ahead, she makes way (%.1f m/s)" % boat.speed)
	var yaw := boat.rotation.y
	_fly(boat, _hands(1.0, 1.0), 3.0)
	check(wrapf(boat.rotation.y - yaw, -PI, PI) < -0.2, "wheel to starboard brings her bow to starboard")
	_done()


## The pilot's computer flies each tick as he makes it; the host flies the
## same ticks some time later and says where that left her. Put there, and
## flown again through the ticks the host hasn't reached, she's where she was.
func test_the_pilots_own_computer_ends_where_the_host_does() -> void:
	_field()
	for kind: String in ["hunter", "slammer", "hummingbird", "rhib"]:
		var at := Vector3(0, 0.15 if kind == "hummingbird" else 0.0, 0)
		var host := _vehicle(kind, at)
		var mine := _vehicle(kind, at)
		var pilot := Pilot.new()
		pilot.world = field
		var ticks: Array[PilotInput] = []
		for i in 240:
			var inp := _hands(sin(i * 0.05), cos(i * 0.031), sin(i * 0.02), 1.0 if i < 90 else 0.0, PilotInput.HOVER if i % 50 < 25 else 0)
			inp.aim_yaw = i * 0.01
			inp.seq = i + 1
			inp.snap()
			ticks.append(inp)
		var lag := 6  # the host is this many ticks behind his hands
		for i in ticks.size():
			PilotDrive.step(mine, ticks[i], 1.0 / 30.0)
			pilot._history.append(ticks[i])
			if i >= lag:
				PilotDrive.step(host, ticks[i - lag], 1.0 / 30.0)
				pilot.reconcile(mine, ticks[i - lag].seq, PilotDrive.capture(host))
				eq(pilot._history.size(), lag, "%s: the ticks still to be flown again" % kind)
		check(pilot.worst_correction < 0.01, "%s: the host never had to put her right (%.4f m, %d times)" % [kind, pilot.worst_correction, pilot.corrections])
		check(mine.position.distance_to(at) > 1.0, "%s: and she went somewhere (%.1f m)" % [kind, mine.position.distance_to(at)])
		# the host has her stopped by something his computer couldn't know of
		var stopped := PilotDrive.capture(host)
		var where := Vector3(stopped[0], stopped[1], stopped[2]) + Vector3(2.0, 0.0, 0.0)
		stopped[0] = where.x
		pilot._history.clear()
		PilotDrive.restore(mine, PilotDrive.capture(host))
		mine._pred_off = Vector3.ZERO
		var before := mine.position
		pilot.reconcile(mine, ticks[ticks.size() - 1].seq, stopped)
		near(mine.position.distance_to(where), 0.0, 0.001, "%s: the host's word wins" % kind)
		near((mine.position + mine._pred_off).distance_to(before), 0.0, 0.001, "%s: and she's drawn across to it, not snapped" % kind)
		pilot.free()
	_done()


## The keys as a player presses them become the vehicle's controls, by the
## kind of vehicle: in a helicopter W flies her forward, Space climbs and Ctrl
## comes down, the nose following his look unless he holds Alt; in a tank W
## drives, D steers right and Space brakes; and in both the buttons fire.
func test_the_keyboard_flies_and_drives_her() -> void:
	_field()
	var pv := PilotView.new()
	pv.pilot = Pilot.new()
	pv.world = field
	add_child(pv)
	var c := pv.pilot.controls
	pv.v = _vehicle("hummingbird", Vector3(0, 20.0, 0))
	_key_ev(KEY_W, true)
	_key_ev(KEY_SPACE, true)
	pv._read()
	near(c.throttle, 1.0, 0.001, "helicopter, W: forward")
	near(c.lift, 1.0, 0.001, "helicopter, Space: climb")
	check(c.has(PilotInput.FOLLOW), "the nose follows his look")
	_key_ev(KEY_SPACE, false)
	_key_ev(KEY_CTRL, true)
	_key_ev(KEY_ALT, true)
	pv._read()
	near(c.lift, -1.0, 0.001, "helicopter, Ctrl: descend")
	check(not c.has(PilotInput.FOLLOW), "Alt held: free look, the nose left alone")
	_key_ev(KEY_CTRL, false)
	_key_ev(KEY_ALT, false)
	pv.v = _vehicle("slammer")
	_key_ev(KEY_D, true)
	_key_ev(KEY_SPACE, true)
	_mouse_ev(MOUSE_BUTTON_LEFT, true)
	_key_ev(KEY_R, true)
	pv._read()
	near(c.throttle, 1.0, 0.001, "tank, W: drive")
	near(c.steer, 1.0, 0.001, "tank, D: steer right")
	check(c.has(PilotInput.BRAKE), "tank, Space: brake")
	check(c.has(PilotInput.FIRE), "left button: the main armament")
	check(c.has(PilotInput.MISSILE), "R: a missile")
	check(not c.has(PilotInput.FOLLOW), "a tank has no nose to follow")
	for k: int in [KEY_W, KEY_D, KEY_SPACE, KEY_R]:
		_key_ev(k, false)
	_mouse_ev(MOUSE_BUTTON_LEFT, false)
	pv.free()
	_done()


static func _key_ev(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _mouse_ev(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.button_mask = (1 << (button - 1)) if down else 0
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## The mouse turns the look as the player has set it: twice the sensitivity
## twice as far, inverted up for down, and less through a narrower lens.
func test_the_mouse_look_follows_the_settings() -> void:
	var saved := [Settings.get_v("look_sens"), Settings.get_v("look_invert")]
	Settings.v["look_sens"] = 1.0
	Settings.v["look_invert"] = false
	var base := PilotView.look_per_pixel(60.0)
	near(base.x, PilotView.MOUSE_RAD, 0.000001, "at the start, the usual rate")
	check(base.y > 0.0, "not inverted")
	near(PilotView.look_per_pixel(15.0).x, base.x * 0.25, 0.000001, "a quarter the lens, a quarter the turn")
	Settings.v["look_sens"] = 2.0
	Settings.v["look_invert"] = true
	var set := PilotView.look_per_pixel(60.0)
	near(set.x, base.x * 2.0, 0.000001, "twice the sensitivity, twice the turn")
	near(set.y, -base.y * 2.0, 0.000001, "inverted")
	Settings.v["look_sens"] = saved[0]
	Settings.v["look_invert"] = saved[1]


func test_held_breath_steadies_the_sights() -> void:
	var stand := Soldier.Post.STAND
	var hip := CommanderView.sway_amp(true, 0.0, stand, 0.0, false, false)
	near(hip, 0.0, 0.000001, "from the hip, the sights aren't up to wander")
	var scope := CommanderView.sway_amp(true, 1.0, stand, 0.0, false, false)
	var irons := CommanderView.sway_amp(false, 1.0, stand, 0.0, false, false)
	check(scope > irons, "the 4x glass shows more of the drift than open sights")
	check(CommanderView.sway_amp(true, 1.0, Soldier.Post.PRONE, 0.0, false, false) < scope * 0.5, "flat on the ground, much steadier")
	check(CommanderView.sway_amp(true, 1.0, stand, 0.0, true, false) < scope * 0.2, "breath held, almost still")
	check(CommanderView.sway_amp(true, 1.0, stand, 0.0, false, true) > scope * 2.0, "gasping after, wilder")
	check(CommanderView.sway_amp(true, 1.0, stand, 1.0, false, false) > scope * 1.5, "on the move, wilder")


func test_the_magazine_comes_out_in_his_hand() -> void:
	var h := CommanderHands.make(0, "rifle")
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	var seat := h.mag.position
	var grip := h.lhand.position
	h.pose(0.1, 0.0, 0.0, 0.45, 0.0, 0.0, Vector2.ZERO)
	check(h.mag.position.y < seat.y - 0.25, "half way through, the old magazine is down out of the well")
	check(h.lhand.position.distance_to(h.mag.position) < 0.1, "in his left hand")
	check(h.lhand.position.distance_to(grip) > 0.2, "which has left the handguard")
	h.pose(0.1, 0.0, 0.0, 0.95, 0.0, 0.0, Vector2.ZERO)
	near(h.mag.position.distance_to(seat), 0.0, 0.0001, "near the end, the new one is home")
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(h.lhand.position.distance_to(grip), 0.0, 0.0001, "and his hand back on the handguard")
	h.free()


func test_his_sleeves_are_what_he_wears() -> void:
	var mats := func(h: CommanderHands) -> Array:
		var seen := []
		for m in h.rarm.find_children("*", "MeshInstance3D", true, false):
			seen.append(Mats.base_of((m as MeshInstance3D).material_override))
		return seen
	# a rebel in his own tiger-stripe jacket, sleeves rolled, bare hands
	var rebel := {"top": Color(0.48, 0.46, 0.31), "top_kind": "camo/tiger", "glove": Color(0.72, 0.53, 0.4), "glove_kind": "skin", "rolled": true}
	var h := CommanderHands.make(1, "ak", rebel)
	var worn: Array = mats.call(h)
	check(worn.has(Mats.get_mat("camo/tiger")), "his sleeve is in his jacket's pattern")
	check(worn.has(Mats.get_mat("skin")), "his forearm is bare where it's rolled")
	h.free()
	# the Coalition's slate suit, gloved: no skin showing
	h = CommanderHands.make(0, "rifle")
	worn = mats.call(h)
	check(worn.has(Mats.get_mat("camo/slate")), "a Coalition commander's sleeve is the slate suit")
	check(not worn.has(Mats.get_mat("skin")), "and his gloves meet it")
	h.free()


func test_he_leans_only_on_his_feet() -> void:
	var inp := PilotInput.new()
	inp.buttons = PilotInput.LEAN_R
	check(CommanderBody.lean_side(inp) == 1, "E leans him right")
	inp.buttons = PilotInput.LEAN_L
	check(CommanderBody.lean_side(inp) == -1, "Q left")
	inp.buttons = PilotInput.LEAN_L | PilotInput.LEAN_R
	check(CommanderBody.lean_side(inp) == 0, "both, and he stands upright")
	var upright := CommanderBody.foot_speed(PilotInput.new())
	inp.buttons = PilotInput.LEAN_L
	near(CommanderBody.foot_speed(inp), upright * CommanderBody.LEAN_SPEED, 0.0001, "leaning, his feet slow")
	inp.lift = -0.5
	check(CommanderBody.lean_side(inp) == 0, "crouched, the keys do nothing")
	inp.lift = 1.0
	inp.throttle = 1.0
	check(CommanderBody.lean_side(inp) == 0, "nor in a sprint")


func test_he_looks_his_rifle_over_and_puts_it_back() -> void:
	var h := CommanderHands.make(0, "rifle")
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	var ready := h.gun.transform
	h.inspect = 0.3
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(h.gun.basis.z.angle_to(ready.basis.z) > 0.6, "turned in his hands to show its side")
	h.inspect = 0.7
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	check(h.gun.basis.z.angle_to(ready.basis.z) > 0.6, "and the other side")
	h.inspect = 1.0
	h.pose(0.1, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
	near(h.gun.transform.origin.distance_to(ready.origin), 0.0, 0.002, "and back in his hands at the end")
	h.free()
