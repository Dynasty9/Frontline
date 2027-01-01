extends "res://tests/lib/input_test.gd"
## A player's commander: which way his hands push him and where the mark
## says his canopy lands him (Paradrop flies him down: tests/commander.test.mjs),
## how his feet take him over ground that lets him and along what
## doesn't, that his hands cross the wire as a vehicle's controls do, and
## that his keys step on nobody else's.


func _hands(throttle := 0.0, strafe := 0.0, lift := 0.0, yaw := 0.0) -> PilotInput:
	var p := PilotInput.new()
	p.throttle = throttle
	p.strafe = strafe
	p.lift = lift
	p.aim_yaw = yaw
	p.snap()
	return p


func test_his_hands_push_him_the_way_he_looks() -> void:
	near(CommanderBody.wish(_hands()).length(), 0.0, 0.0001, "hands off, nowhere")
	# pushing forward while he looks west (a quarter turn to the left of up the map)
	var west := CommanderBody.wish(_hands(1.0, 0.0, 0.0, PI * 0.5))
	near(west.x, -1.0, 0.001, "forward is west")
	near(west.z, 0.0, 0.001, "and none north or south")
	# forward and sideways together is no faster than either
	var both := CommanderBody.wish(_hands(1.0, 1.0))
	near(both.length(), 1.0, 0.001, "a diagonal is no quicker")
	check(both.x > 0.5 and both.z < -0.5, "forward and to his right, looking up the map (%s)" % both)


func test_the_landing_mark_is_where_the_fall_ends() -> void:
	# under an open canopy, going across the ground with the wind and his slip
	var dt := 1.0 / 30.0
	var drift := Fires.WIND * float(Defs.PARA.drift) + Vector3(-float(Defs.PARA.steer), 0.0, 0.0)
	var from := Vector3(-40.0, 73.0, 15.0)
	var fall := float(Defs.PARA.fall)
	var mark := CommanderBody.landing(from, drift, fall, from.y)
	var p := from
	while p.y > 0.0:
		p += (drift + Vector3.DOWN * fall) * dt
	check(Defs.flat(p - mark).length() < 0.3, "he comes down on the mark (%.2f m off)" % Defs.flat(p - mark).length())
	near(mark.y, from.y, 0.0001, "(the mark is a place on the map: its height is the ground's)")
	near(CommanderBody.landing(from, Vector3.ZERO, fall, from.y).x, from.x, 0.0001, "in still air and unsteered, right under him")
	# (a host running slow shows him moving slower every way: the mark is the same place)
	check(CommanderBody.landing(from, drift * 0.6, fall * 0.6, from.y).is_equal_approx(mark), "the same at any pace of the battle")


func test_on_foot_he_walks_runs_and_creeps() -> void:
	var open := func(_a: Vector3, _b: Vector3) -> bool: return true
	var dt := 1.0 / 30.0
	var walk := _hands(1.0)
	var p := Vector3.ZERO
	for i in 30:
		p = CommanderBody.foot_step(p, walk, CommanderBody.foot_speed(walk), dt, open)
	near(p.z, -Soldier.SPEEDS[0], 0.01, "a second's walk, the way he looks")
	var sprint := _hands(1.0, 0.0, 1.0)
	var crouch := _hands(1.0, 0.0, -0.5)
	var prone := _hands(1.0, 0.0, -1.0)
	check(CommanderBody.foot_speed(sprint) > CommanderBody.foot_speed(walk), "the sprint key runs")
	check(CommanderBody.foot_speed(crouch) < CommanderBody.foot_speed(walk), "crouched he creeps")
	check(CommanderBody.foot_speed(prone) < CommanderBody.foot_speed(crouch), "and slower still flat on the ground")
	eq(CommanderBody.stance(walk), Soldier.Post.STAND, "standing")
	eq(CommanderBody.stance(crouch), Soldier.Post.CROUCH, "a half down is crouched")
	eq(CommanderBody.stance(prone), Soldier.Post.PRONE, "right down is flat")
	# a sprint is forward, with the rifle down
	check(not CommanderBody.sprinting(_hands(0.0, 1.0, 1.0)), "no sprinting sideways")
	check(not CommanderBody.sprinting(_hands(-1.0, 0.0, 1.0)), "or backwards")
	var aimed := _hands(1.0, 0.0, 1.0)
	aimed.buttons = PilotInput.AIM
	check(not CommanderBody.sprinting(aimed), "or with the rifle at his eye")
	check(CommanderBody.foot_speed(aimed) < CommanderBody.foot_speed(walk), "aiming, he walks slower")
	aimed.buttons = PilotInput.FIRE
	check(not CommanderBody.sprinting(aimed), "or firing")
	eq(CommanderBody.foot_step(p, _hands(), 3.4, dt, open), p, "hands off, he stands")


func test_a_blocked_cell_stops_him_or_turns_him_along_it() -> void:
	var dt := 1.0 / 30.0
	# a wall along x = 1: nothing goes east of it
	var wall := func(_a: Vector3, b: Vector3) -> bool: return b.x < 1.0
	var p := Vector3(0.95, 0.0, 0.0)
	# straight at it (looking east, a quarter turn to the right): he stops
	var east := _hands(1.0, 0.0, 0.0, -PI * 0.5)
	for i in 30:
		p = CommanderBody.foot_step(p, east, 3.4, dt, wall)
	check(p.x < 1.0, "he doesn't go through it (%.2f)" % p.x)
	near(p.z, 0.0, 0.001, "nor anywhere else, square on")
	# at a slant (north-east): he slides north along it
	var slant := _hands(1.0, 0.0, 0.0, -PI * 0.25)
	for i in 30:
		p = CommanderBody.foot_step(p, slant, 3.4, dt, wall)
	check(p.x < 1.0, "still this side of it (%.2f)" % p.x)
	check(p.z < -1.5, "and along it, the way he was heading (%.2f)" % p.z)
	# boxed in, he stays put
	var boxed := func(_a: Vector3, _b: Vector3) -> bool: return false
	eq(CommanderBody.foot_step(p, slant, 3.4, dt, boxed), p, "nowhere to go")


func test_his_hands_cross_the_wire_as_a_vehicles_controls_do() -> void:
	eq(PilotInput.BYTES, 12, "the same twelve bytes a tick")
	var p := _hands(1.0, -1.0, -1.0, 2.2)
	p.seq = 4242
	p.aim_pitch = -0.31
	p.buttons = PilotInput.FIRE | PilotInput.MISSILE | PilotInput.SMOKE
	p.snap()
	var b := StreamPeerBuffer.new()
	p.write(b)
	eq(b.get_size(), PilotInput.BYTES, "bytes")
	b.seek(0)
	var q := PilotInput.read(b)
	for f in ["seq", "throttle", "strafe", "lift", "aim_yaw", "aim_pitch", "buttons"]:
		eq(q.get(f), p.get(f), f)
	near(CommanderBody.aim_dir(q).y, sin(p.aim_pitch), 0.0001, "he looks as far down as the player does")


func test_his_keys_clash_with_nobodys() -> void:
	for id: String in ["commander_drop", "foot_map", "pilot_enter", "fast_rope"]:
		check(Keys.get_bind(id, 0) != Keys.NONE, "%s is bound to begin with" % id)
		check(Keys.clashes(id, Keys.get_bind(id, 0)).is_empty(), "%s clashes with nothing (%s)" % [id, str(Keys.clashes(id, Keys.get_bind(id, 0)))])
	for id: String in ["commander_drop", "pilot_enter", "fast_rope"]:
		check(id in PlayerInput.KEY_ACTIONS, "the %s key reaches the battle" % id)


func test_every_hand_has_its_own_keys() -> void:
	# a vehicle's driving or flying keys are live with its weapons', never
	# with each other's, and a man on foot has a set of his own: so the same
	# key can do the natural thing in each
	for id: String in ["drive_fwd", "drive_brake", "fly_fwd", "fly_up", "fly_down", "fly_turn_left", "fly_free_look", "fly_hover",
			"pilot_fire", "pilot_missile", "pilot_exit", "foot_fwd", "foot_sprint", "foot_crouch", "foot_prone", "foot_jump",
			"foot_fire", "foot_aim", "foot_reload", "foot_grenade", "foot_use", "foot_view", "foot_map"]:
		check(Keys.has(id), "%s is a key" % id)
		check(Keys.get_bind(id, 0) != Keys.NONE, "%s is bound to begin with" % id)
		check(Keys.clashes(id, Keys.get_bind(id, 0)).is_empty(), "%s clashes with nothing (%s)" % [id, str(Keys.clashes(id, Keys.get_bind(id, 0)))])
	eq(Keys.get_bind("foot_use", 0), Keys.get_bind("pilot_exit", 0), "the same key gets in and out")
	eq(Keys.get_bind("drive_brake", 0), Keys.get_bind("fly_up", 0), "Space brakes a car and lifts a helicopter")
	eq(Keys.get_bind("foot_reload", 0), Keys.get_bind("pilot_missile", 0), "the reload key is a vehicle's missile key")
	check(Keys.clashes("fly_fwd", Keys.get_bind("drive_fwd", 0)).is_empty(), "driving and flying share W")
	check(not Keys.clashes("pilot_fire", Keys.get_bind("drive_fwd", 0)).is_empty(), "but a weapon key can't take a driving one's")


func test_the_rifle_comes_up_to_his_eye() -> void:
	for weapon: String in ["rifle", "ak"]:
		var h := CommanderHands.make(0, weapon, null, PackedInt32Array(), true)
		add_child(h)
		h.pose(1.0, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var sight := h.gun.transform * Vector3(0.0, h.sight_y, 0.0)
		near(sight.x, 0.0, 0.002, "%s aimed: the sight is on the middle of the lens" % weapon)
		near(sight.y, 0.0, 0.002, "%s aimed: on the line of the eye" % weapon)
		check(sight.z < -0.05, "%s aimed: just in front of it (%.2f)" % [weapon, sight.z])
		h.pose(1.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var hip := h.gun.transform.origin
		check(hip.x > 0.08 and hip.y < -0.12, "%s at the hip: low and to the right (%s)" % [weapon, hip])
		h.fired()
		h.pose(1.0 / 60.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		check(h.flash.visible, "%s fired: the flash" % weapon)
		check(h.gun.transform.origin.z > hip.z, "%s fired: kicked back" % weapon)
		h.lowered = 1.0
		h.pose(1.0, 0.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		check(h.gun.transform.origin.y < hip.y - 0.05, "%s lowered for a grenade: down out of the way" % weapon)
		h.queue_free()


## On the modelled rifles his own gloved hands hold the grip and the handguard,
## the sight still on the line of the eye when aimed, and the far ends of his
## sleeves are out of the picture in every way he holds the rifle.
func test_his_arms_hold_the_rifle() -> void:
	if not FirstPersonArms.has():
		return  # (not in this build: the simple hands, checked above)
	var guard := FirstPersonArms.hold("m4 guard").at * FirstPersonArms.PALM
	check(guard.z < -0.2 and guard.z > -0.42 and absf(guard.x) < 0.05, "the other hand forward under the handguard (%s)" % guard)
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = CommanderHands.NEAR
	add_child(cam)
	var shotgun := Loadout.issued()
	shotgun[0] = 1
	for held: Array in [["rifle", Loadout.issued()], ["ak", Loadout.issued()], ["rifle", shotgun], ["pistol", Loadout.issued()]]:
		var weapon: String = held[0]
		var h := CommanderHands.make_sidearm(0, "rifle") if weapon == "pistol" else CommanderHands.make(0, weapon, null, held[1])
		weapon = h.carried
		cam.add_child(h)
		check(h.trigger_arm != null and h.support != null, "%s: his arms on it" % weapon)
		h.pose(1.0, 1.0, 0.0, -1.0, 0.0, 0.0, Vector2.ZERO)
		var sight := h.rig.transform * h.gun.transform * Vector3(0.0, h.sight_y, 0.0)
		near(sight.y, 0.0, 0.002, "%s aimed: the sight on the line of the eye" % weapon)
		# where the sleeves end (behind the elbows) must be off the picture,
		# on a wide screen, in every way he holds it
		var end_right := _far_end(h.trigger_arm)
		var end_support := _far_end(h.support)
		check(not end_right.is_empty() and not end_support.is_empty(), "%s: the sleeves' far ends are known" % weapon)
		var poses: Array = [["at the hip", 0.0, 0.0, -1.0, 0.0], ["aimed", 1.0, 0.0, -1.0, 0.0], ["sprinting", 0.0, 1.0, -1.0, 0.0]]
		for blow: float in [0.1, 0.16, ButtStroke.LANDS, 0.25, 0.32, 0.4, 0.5]:
			poses.append(["with the butt", 0.0, 0.0, -1.0, blow])
		for over: float in [0.07, 0.13, 0.25, 0.36, 0.46, 0.54]:
			poses.append(["over a wall", 0.0, 0.0, -1.0, over])
		for i in 8:
			poses.append(["running", 0.0, 1.0, -1.0, (i + 0.25) * TAU / 8.0])
			poses.append(["crawling", 0.0, 0.0, -1.0, (i + 0.25) * TAU / 8.0])
		for i in 12:
			poses.append(["pointing", 0.0, 0.0, -1.0, (i + 0.5) * 0.8 / 12.0])
			poses.append(["shoving a door", 0.0, 0.0, -1.0, (i + 0.5) * 0.66 / 12.0])
			poses.append(["calling", 0.0, 0.0, -1.0, (i + 0.5) * 1.3 / 12.0])
		for close: float in [0.3, 0.6, 1.0]:
			poses.append(["at a wall", 0.0, 0.0, -1.0, close])
		poses.append(["sliding", 0.0, 0.0, -1.0, 0.0])
		for up: float in [0.25, 0.5, 0.75]:
			poses.append(["on its way up", up, 0.0, -1.0, 0.0])
		for i in 40:
			poses.append(["reloading" if i < 20 else "reloading empty", 0.0, 0.0, (i % 20) * 0.05 + 0.03, 0.0])
			poses.append(["looking it over", 0.0, 0.0, -1.0, 0.0, (i + 0.5) / 40.0])
		for pose: Array in poses:
			h.strike = pose[4] if pose[0] == "with the butt" else -1.0
			h.over = pose[4] if pose[0] == "over a wall" else -1.0
			h.crawling = 1.0 if pose[0] == "crawling" else 0.0
			h.sliding = 1.0 if pose[0] == "sliding" else 0.0
			h.signals.stop()
			h.cramped = pose[4] if pose[0] == "at a wall" else 0.0
			var telling: bool = pose[0] in ["pointing", "calling", "shoving a door"]
			if telling:
				h.signals.give({"pointing": "point", "calling": "call"}.get(pose[0], "shove"))
				h.signals.at = pose[4]
			var going: bool = pose[0] in ["running", "crawling"]
			if h.change != null:
				h.change.at = -1.0  # (each one from its beginning)
				h.change.much = 0.0
			h.empty = pose[0] == "reloading empty"
			h.look_over.much = 0.0
			if pose.size() > 5:
				h.look_over.much = 1.0
				h.look_over.at = pose[5]
			h.pose(0.0001 if pose.size() > 5 or telling else 1.0, pose[1], pose[2], pose[3], float(pose[4]) if going else 0.0, 1.0 if going else 0.0, Vector2.ZERO)
			var xf := cam.global_transform.affine_inverse() * h.gun.global_transform
			if h.cramped == 1.0:
				var nose := xf * h.muzzle
				check(-nose.z < 0.47, "%s: drawn in from a wall right in front of him (its muzzle %.2f m out)" % [weapon, -nose.z])
			for wide: float in [62.0, 78.0]:  # (the default field of view, and a wide one)
				var fov := wide * lerpf(1.0, 0.62, pose[1])
				var into := maxf(_into_picture(end_right, xf * h.trigger_arm.transform * h.trigger_arm.sleeve.transform, fov, 16.0 / 9.0), _into_picture(end_support, xf * h.support.transform * h.support.sleeve.transform, fov, 16.0 / 9.0))
				check(into <= -0.03, "%s %s: the sleeves' ends are out of the picture (%.2f in at %.0f degrees, %.2f through)" % [weapon, pose[0], into, wide, pose[-1] if pose.size() > 5 or float(pose[4]) > 0.0 else pose[3]])
		h.free()
	cam.free()


## The open end of an arm's sleeve, furthest from the wrist.
func _far_end(arm: FirstPersonArms) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var box := arm.sleeve.mesh.get_aabb()
	for p in arm.sleeve.mesh.get_faces():
		if p.z > box.end.z - 0.002:
			out.append(p)
	return out


## How far the nearest of `points` (in the gun's frame, `xf` to the camera's)
## comes into a picture `fov` degrees high and `aspect` wide: 0 at its edge,
## 1 in the middle, below 0 outside.
func _into_picture(points: Array[Vector3], xf: Transform3D, fov: float, aspect: float) -> float:
	var half := tan(deg_to_rad(fov * 0.5))
	var most := -INF
	for p: Vector3 in points:
		var c := xf * p
		if c.z > -0.005:
			continue  # behind the near plane
		most = maxf(most, 1.0 - maxf(absf(c.y / -c.z) / half, absf(c.x / -c.z) / (half * aspect)))
	return most


## On his canopy's toggles: his hands go up as it opens, the one he pushes to
## comes down, both do as the ground comes up, and no sleeve ends in the picture.
func test_his_hands_on_the_toggles() -> void:
	if not FirstPersonArms.has():
		return
	var h := ChuteHands.make(0)
	add_child(h)
	var opened: Array[bool] = []
	h.opened.connect(func() -> void: opened.append(true))
	for i in 30:
		h.pose(1.0 / 60.0, 0.0, 0.0, 70.0)
	check(not h.visible, "falling free: nothing to hold yet")
	var hand := func(i: int) -> Vector3: return h._grips[i].position
	for turn: Array in [["hands up", 0.0, 60.0], ["to his right", 1.0, 50.0], ["to his left", -1.0, 40.0], ["the ground", 0.0, 1.0]]:
		var most := 0.0
		for f in 90:
			var last: Array[Vector3] = [hand.call(0), hand.call(1)]
			var up := h.visible
			h.pose(1.0 / 60.0, turn[1], 0.0, turn[2])
			if up:
				most = maxf(most, maxf(last[0].distance_to(hand.call(0)), last[1].distance_to(hand.call(1))))
		check(most < 0.04, "%s: neither hand jumps (%.3f m in a frame)" % [turn[0], most])
		var right_down: bool = (hand.call(0) as Vector3).y < 0.0
		var left_down: bool = (hand.call(1) as Vector3).y < 0.0
		eq([right_down, left_down], [float(turn[1]) > 0.0 or float(turn[2]) < 2.0, float(turn[1]) < 0.0 or float(turn[2]) < 2.0], "%s: the right hands are down" % turn[0])
		for i in 2:
			var arm: FirstPersonArms = h._arms[i]
			for wide: float in [62.0, 78.0]:
				var into := _into_picture(_far_end(arm), h._grips[i].transform * arm.transform * arm.sleeve.transform, wide, 16.0 / 9.0)
				check(into <= -0.03, "%s: the sleeve's end is out of the picture (%.2f in at %.0f degrees)" % [turn[0], into, wide])
	eq(opened.size(), 1, "it opened once")
	# his boots down: the toggles fly up out of his hands, and those drop, in one go
	var palm := func(i: int) -> Vector3: return h._grips[i].transform * h._arms[i].position
	var before: Array[Vector3] = [palm.call(0), palm.call(1)]
	var toggle: float = (hand.call(0) as Vector3).y
	var frames := 0
	while h.let_go(1.0 / 60.0) and frames < 120:
		frames += 1
		for i in 2:
			check(before[i].distance_to(palm.call(i)) < 0.07, "letting go, his hand never jumps")
			before[i] = palm.call(i)
	check(frames > 12 and frames < 24, "gone in a quarter of a second (%d frames)" % frames)
	check(before[0].y < -0.35 and (hand.call(0) as Vector3).y > toggle + 0.5, "his hand down and the toggle up")
	check(not h.visible, "and nothing of it left in the picture")
	h.queue_free()


## His character is built over some frames as he drops in: his sleeves take its
## camouflage once it's there.
func test_his_sleeves_are_his_uniforms() -> void:
	var h := CommanderHands.make(1, "ak")
	if h.support == null:
		h.free()
		return  # (no gloves in this build)
	# (his hands are up before his character is built, and take its print after)
	check(not h.dressed, "no uniform to go by yet")
	var before := h.support.sleeve.material_override
	check(before is ShaderMaterial, "his side's print till then")
	var worn := SkinnedRifleman.new()
	worn.camo_pattern = "tiger"
	h.dress(worn)
	check(h.dressed, "his own uniform's now")
	eq((h.support.sleeve.material_override as ShaderMaterial).get_shader_parameter("camo_style"), Camo.TIGER, "in the same print")
	eq(h.trigger_arm.sleeve.material_override, h.support.sleeve.material_override, "on both arms")
	worn.free()
	h.free()


## His soldier says how far through the change he is ten times a second; his
## hands move every frame, never back, and stay with him.
func test_the_magazine_change_runs_smoothly() -> void:
	var now := -1.0
	var most := 0.0
	for frame in range(1, 110):
		var u := frame / 120.0
		var before := now
		now = CommanderView.reload_after(now, floorf(u * 20.0) / 20.0, 1.0 / 120.0)
		if before >= 0.0:
			check(now > before, "frame %d: his hands move on" % frame)
			most = maxf(most, now - before)
		near(now, u, 0.06, "frame %d: with him" % frame)
	check(most < 0.02, "no jumps (%.3f)" % most)
	eq(CommanderView.reload_after(now, 1.0, 0.01), -1.0, "and done when he is")


## Shot from his right, his head is knocked to the left (turned and tilted
## away from it), and it springs back.
func test_a_hit_knocks_his_head_away_from_it() -> void:
	var cv := CommanderView.new()
	cv.pilot = Pilot.new()
	cv.pilot.controls.aim_yaw = 0.0  # looking north (-z): his right is +x
	cv.flinch(Vector3(1.0, 0.0, 0.0))
	check(cv._punch.y > 0.0, "turned left, away from the shot (%.3f)" % cv._punch.y)
	check(cv._punch.z > 0.0, "tilted left (%.3f)" % cv._punch.z)
	var from_left := CommanderView.new()
	from_left.pilot = cv.pilot
	from_left.flinch(Vector3(-1.0, 0.0, 0.0))
	check(from_left._punch.y < 0.0, "from the left, turned right (%.3f)" % from_left._punch.y)
	cv.pilot.free()
	cv.free()
	from_left.free()


## The keys as a player presses them, through Keys' bindings, become his hands:
## W forward, Shift with it a sprint, Ctrl held a crouch, the buttons fire, aim
## and jump. (The scenario tests hold his hands directly; this is the keyboard.)
func test_the_keyboard_is_his_hands() -> void:
	var cv := CommanderView.new()
	cv.pilot = Pilot.new()
	add_child(cv)
	var c := cv.pilot.controls
	_key_ev(KEY_W, true)
	cv._read()
	near(c.throttle, 1.0, 0.001, "W: forward")
	near(c.lift, 0.0, 0.001, "W: on his feet, walking")
	_key_ev(KEY_SHIFT, true)
	cv._read()
	check(c.lift > 0.5 and CommanderBody.sprinting(c), "Shift with W: a sprint (lift %.2f)" % c.lift)
	_key_ev(KEY_CTRL, true)
	cv._read()
	near(c.lift, -0.5, 0.001, "Ctrl in a sprint: down, into a slide, Shift still held")
	_key_ev(KEY_CTRL, false)
	cv._read()
	check(not CommanderBody.sprinting(c), "and no sprint again until Shift is pressed afresh")
	_key_ev(KEY_SHIFT, false)
	cv._read()
	_key_ev(KEY_SHIFT, true)
	cv._read()
	check(CommanderBody.sprinting(c), "pressed afresh: sprinting")
	_mouse_ev(MOUSE_BUTTON_RIGHT, true)
	cv._read()
	check(c.has(PilotInput.AIM) and not CommanderBody.sprinting(c), "aiming stops the sprint")
	_mouse_ev(MOUSE_BUTTON_RIGHT, false)
	_key_ev(KEY_SHIFT, false)
	_mouse_ev(MOUSE_BUTTON_LEFT, true)
	_key_ev(KEY_SPACE, true)
	cv._read()
	check(c.has(PilotInput.FIRE), "left button: fire")
	check(c.has(PilotInput.JUMP), "Space: jump")
	_mouse_ev(MOUSE_BUTTON_LEFT, false)
	_key_ev(KEY_SPACE, false)
	_key_ev(KEY_CTRL, true)
	cv._read()
	near(c.lift, -0.5, 0.001, "Ctrl held: crouched")
	check(CommanderBody.stance(c) == Soldier.Post.CROUCH, "crouched, as the host reads it")
	_key_ev(KEY_CTRL, false)
	_key_ev(KEY_W, false)
	cv._read()
	near(c.throttle, 0.0, 0.001, "let go: still")
	cv.pilot.free()
	cv.free()


## The butt of his rifle reaches the nearest enemy in arm's reach in front of
## him: not a friend, not a man behind him or out of reach, not the dead.
func test_the_rifle_butt_finds_the_man_in_front_of_him() -> void:
	var made: Array[Soldier] = []
	var man := func(at: Vector3, team: int) -> Soldier:
		var e := Soldier.new()
		e.position = at
		e.team = team
		made.append(e)
		return e
	# looking north (-z)
	var ahead: Soldier = man.call(Vector3(0, 0, -1.6), 1)
	var nearer_friend: Soldier = man.call(Vector3(0, 0, -0.9), 0)
	var behind: Soldier = man.call(Vector3(0, 0, 1.0), 1)
	var too_far: Soldier = man.call(Vector3(0, 0, -2.6), 1)
	var all := [ahead, nearer_friend, behind, too_far]
	check(CommanderBody.melee_mark(Vector3.ZERO, 0.0, 0, all) == ahead, "the enemy in front, in reach")
	var nearer: Soldier = man.call(Vector3(0.3, 0, -1.0), 1)
	all.append(nearer)
	check(CommanderBody.melee_mark(Vector3.ZERO, 0.0, 0, all) == nearer, "the nearest of two")
	nearer.life = Soldier.Life.DEAD
	check(CommanderBody.melee_mark(Vector3.ZERO, 0.0, 0, all) == ahead, "not a dead one")
	check(CommanderBody.melee_mark(Vector3.ZERO, PI, 0, all) == behind, "turned round, the one that was behind")
	check(CommanderBody.melee_mark(Vector3.ZERO, PI * 0.5, 0, [ahead, too_far]) == null, "looking away: nobody")
	for e in made:
		e.free()
