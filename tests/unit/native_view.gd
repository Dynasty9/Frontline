extends UnitTest
## A man's frame on a client is run in his body (SoldierBody.view_men), and
## only a man drawn close up needs the script's (Soldier._view_process) for
## the rest of it. Both must show the same: men in every state a snapshot may
## give them are followed for a few seconds, one twin each way.

const MEN := 600
const FRAMES := 90
const NEAR := 0.0005


class Field extends World:
	var fraction := 0.0  # (host) how far between ticks this frame is drawn

	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

	func simulation_fraction() -> float:
		return fraction


## A man whose own model is never made (its posing is the script's alone).
class Plain extends Soldier:
	func _make_model_step(_view_camera: Camera3D) -> bool:
		return false



## A man whose frame the army hands back to be posed, as framed, says where
## the script's own test (Soldier._pose_due unframed) would have put him.
class Framed extends Plain:
	var asked := 0  # men handed back as framed
	var wrong := ""  # the first that the script's own test would not have framed

	func view_drawn_framed(dt: float, view_camera: Camera3D, distance: float) -> void:
		asked += 1
		var truly := view_camera.global_position.distance_to(position)
		var framed := SoldierViewBatch.within(view_camera.get_frustum(), position + Vector3(0, 1.0, 0), VIEW_REACH)
		if wrong == "" and (not framed or absf(truly - distance) > NEAR):
			wrong = "man %d at %s: framed %s, %f m off, told %f" % [eid, position, framed, truly, distance]
		super(dt, view_camera, distance)


var field: Field
var batch: SoldierViewBatch
var camera: Camera3D


func before_each() -> void:
	super()
	field = Field.new()
	field.has_view = true
	field.view_team = 0
	add_child(field)
	batch = SoldierViewBatch.new()
	batch.world = field
	field.soldier_view = batch
	field.add_child(batch)
	batch.set_process(false)
	camera = Camera3D.new()
	camera.far = 600.0
	field.add_child(camera)
	camera.make_current()


func after_each() -> void:
	field.free()
	super()


func _man(eid: int, pos: Vector3, yaw: float) -> Soldier:
	var s := Plain.new()
	s.world = field
	s.eid = eid
	s.utype = "rifleman"
	s.position = pos
	s.rotation.y = yaw
	s.net_pos = pos
	s.net_yaw = yaw
	s.net_init = true
	s._last_view_pos = pos
	field.add_child(s)
	s.set_process(false)
	return s


## The host's next word of a man, drawn from `rng`: most walk on and turn
## a little, some stop, jump, fall, vault or go out of sight.
func _word(s: Soldier, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf_range(-0.6, 0.6)
	if rng.randf() < 0.1:
		turn = PI
	s.net_yaw += turn
	if rng.randf() < 0.7:
		s.net_pos += Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.4, 0.4))
	if rng.randf() < 0.02:
		s.net_pos += Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
	if rng.randf() < 0.1:
		s.act = [Soldier.Act.IDLE, Soldier.Act.WALK, Soldier.Act.VAULT, Soldier.Act.DIVE, Soldier.Act.CLIMB, Soldier.Act.ROPE][rng.randi() % 6]
	if rng.randf() < 0.03:
		s.life = rng.randi() % 6
	if rng.randf() < 0.05:
		s.vis_mask = rng.randi() % 4
	if rng.randf() < 0.01:
		s.team = rng.randi() % 3 - 1


func _same(a: Soldier, b: Soldier, frame: int) -> bool:
	var who := "man %d in frame %d" % [a.eid, frame]
	for f: String in ["visible", "view_lod", "_vis"]:
		if a.get(f) != b.get(f):
			check(false, "%s: %s is %s, in script %s" % [who, f, a.get(f), b.get(f)])
			return false
	for f: String in ["position", "_last_view_pos", "_body_pos"]:
		var at: Vector3 = a.get(f)
		var want: Vector3 = b.get(f)
		if at.is_finite() != want.is_finite() or (at.is_finite() and at.distance_to(want) > NEAR):
			check(false, "%s: %s is %s, in script %s" % [who, f, at, want])
			return false
	for f: String in ["view_scale", "_view_speed"]:
		if absf(float(a.get(f)) - float(b.get(f))) > NEAR:
			check(false, "%s: %s is %s, in script %s" % [who, f, a.get(f), b.get(f)])
			return false
	var drawn := a.transform * a.body_offset
	var wanted := b.transform * b.body_offset
	for axis in 3:
		if drawn.basis[axis].distance_to(wanted.basis[axis]) > NEAR:
			check(false, "%s: drawn facing %s, in script %s" % [who, drawn.basis, wanted.basis])
			return false
	return drawn.origin.distance_to(wanted.origin) <= NEAR


func test_a_mans_frame_is_the_same_in_his_body_as_in_script() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var ours: Array[Soldier] = []
	var twins: Array[Soldier] = []
	for i in MEN:
		var pos := Vector3(rng.randf_range(-150, 150), rng.randf_range(-3, 12), rng.randf_range(-150, 150))
		var yaw := rng.randf_range(-PI, PI)
		for men: Array[Soldier] in [ours, twins]:
			var s := _man(i + 1, pos, yaw)
			s.team = i % 2
			s.vis_mask = 3 if i % 5 else 2
			men.append(s)
	field.soldiers.assign(ours)
	var far := 0
	var close := 0
	var hidden := 0
	for frame in FRAMES:
		var dt := rng.randf_range(0.004, 0.05)
		# (the camera pans and climbs over them, so men come near and go far)
		camera.position = Vector3(sin(frame * 0.05) * 90.0, 30.0 + 50.0 * absf(sin(frame * 0.03)), 70.0)
		camera.look_at(Vector3(sin(frame * 0.05) * 60.0, 0, -20))
		if frame % 4 == 0:
			for i in MEN:
				var state := rng.randi()
				for s: Soldier in [ours[i], twins[i]]:
					var word := RandomNumberGenerator.new()
					word.seed = state
					_word(s, word)
		batch._view_men(dt)
		var blend := 1.0 - exp(-dt * 14.0)
		for i in MEN:
			twins[i]._view_process(dt, blend)
			if not _same(ours[i], twins[i], frame):
				return
			if not ours[i].visible:
				hidden += 1
			elif ours[i].view_scale < Soldier.VIEW_GROW:
				close += 1
			else:
				far += 1
	check(far > 1000 and close > 1000 and hidden > 1000, "men of every kind: %d far, %d near, %d hidden" % [far, close, hidden])


## A tick of the host's battle for a man, drawn from `rng`: most walk on and
## turn a little, some stop, jump, fall, vault or go out of sight.
func _tick(s: Soldier, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf_range(-0.6, 0.6)
	if rng.randf() < 0.1:
		turn = PI
	s.rotation.y += turn
	if rng.randf() < 0.7:
		s.position += Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.4, 0.4))
	if rng.randf() < 0.02:
		s.position += Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
	if rng.randf() < 0.1:
		s.act = [Soldier.Act.IDLE, Soldier.Act.WALK, Soldier.Act.VAULT, Soldier.Act.DIVE, Soldier.Act.CLIMB, Soldier.Act.ROPE][rng.randi() % 6]
	if rng.randf() < 0.03:
		s.life = rng.randi() % 6
	if rng.randf() < 0.05:
		s.vis_mask = rng.randi() % 4
	if rng.randf() < 0.01:
		s.team = rng.randi() % 3 - 1


## In a battle this computer runs itself his frame is run in his body too:
## drawn between his last two ticks, his boots trailing a little, the same as
## the script draws him.
func test_a_hosts_mans_frame_is_the_same_in_his_body_as_in_script() -> void:
	field.srv = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ours: Array[Soldier] = []
	var twins: Array[Soldier] = []
	for i in MEN:
		var pos := Vector3(rng.randf_range(-150, 150), rng.randf_range(-3, 12), rng.randf_range(-150, 150))
		var yaw := rng.randf_range(-PI, PI)
		for men: Array[Soldier] in [ours, twins]:
			var s := _man(i + 1, pos, yaw)
			s.srv = true
			s.team = i % 2
			s.vis_mask = 3 if i % 5 else 2
			men.append(s)
	field.soldiers.assign(ours)
	var rows_ours := field.soldier_rows().duplicate()
	var rows_twins := PackedInt32Array()
	for s: Soldier in twins:
		rows_twins.append(s.body.slot())
	var far := 0
	var close := 0
	var hidden := 0
	var between := 0
	for frame in FRAMES:
		var dt := rng.randf_range(0.004, 0.05)
		camera.position = Vector3(sin(frame * 0.05) * 90.0, 30.0 + 50.0 * absf(sin(frame * 0.03)), 70.0)
		camera.look_at(Vector3(sin(frame * 0.05) * 60.0, 0, -20))
		if frame % 4 == 0:
			for i in MEN:
				var state := rng.randi()
				for s: Soldier in [ours[i], twins[i]]:
					var step := RandomNumberGenerator.new()
					step.seed = state
					_tick(s, step)
			SoldierBody.ip_capture_all(rows_ours)
			SoldierBody.ip_capture_all(rows_twins)
		field.fraction = float(frame % 4) / 4.0 + rng.randf_range(0.0, 0.25)
		batch._view_men(dt)
		var blend := 1.0 - exp(-dt * 14.0)
		for i in MEN:
			twins[i]._view_process(dt, blend)
			if not _same(ours[i], twins[i], frame):
				return
			if not ours[i].visible:
				hidden += 1
			elif ours[i].view_scale < Soldier.VIEW_GROW:
				close += 1
			else:
				far += 1
			if not ours[i].body_offset.origin.is_zero_approx():
				between += 1
	check(far > 1000 and close > 1000 and hidden > 1000, "men of every kind: %d far, %d near, %d hidden" % [far, close, hidden])
	check(between > 1000, "men drawn between their ticks: %d" % between)


func test_a_far_mans_own_model_is_put_away_and_a_resting_body_left_alone() -> void:
	camera.position = Vector3(0, 20, 0)
	camera.look_at(Vector3(0, 0, -200))
	var s := _man(1, Vector3(0, 0, -200), 0.0)
	s.team = 0
	s.model = SoldierModel.new()
	s.add_child(s.model)
	field.soldiers.append(s)
	batch._view_men(0.02)
	check(s.view_lod and not s.model.visible, "far off he is the shared figure, not his own model")
	s.life = Soldier.Life.DEAD
	s.body.set_model_rests(true)
	batch._view_men(0.02)
	s.net_pos += Vector3(3, 0, 0)
	batch._view_men(0.02)
	eq(s.position, Vector3(0, 0, -200), "where a resting body lies between two looks at it")
	for i in 30:
		batch._view_men(0.02)
	check(s.position.x > 0.5, "a look half a second on moves it: at %s" % s.position)


func test_the_same_men_are_hidden_as_vehicles_would_be() -> void:
	MapDims.N = 64
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	var tm := TerrainMap.new(field)
	field.terrain = tm
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 60:
		tm.solid[rng.randi() % tm.solid.size()] = 1
		tm.woods[rng.randi() % tm.woods.size()] = 2
		tm.cov[rng.randi() % tm.cov.size()] = rng.randi() % 4
	for i in 400:
		field.soldiers.append(_man(i + 1, Vector3(rng.randf_range(-34, 34), 0, rng.randf_range(-34, 34)), 0.0))
	var eye := Vector3(20, 40, 50)
	batch.draw.begin()
	batch.draw.place(field.soldier_rows(), 1.0, 0, [] as Array[Plane], eye, true, false, tm.woods, tm.solid, tm.cov, {}, {}, true)
	var some := 0
	for s: Soldier in field.soldiers:
		var want := UnitSilhouette.may_be_hidden(tm, s.position, eye)
		some += int(want)
		check((SoldierDraw.hidden(s.body.slot()) > 0) == want, "a man at %s: hideable %s" % [s.position, want])
	check(some > 40 and some < 360, "some hidden and some not: %d of 400" % some)


## Where a host's man is drawn between his ticks is worked out in his body
## (SoldierBody.ip_offset): the same as the engine's own interpolate_with gave
## the script, and nowhere between a jump.
func test_between_two_ticks_is_where_the_engine_would_put_him() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var worst := 0.0
	for i in 200:
		var s := _man(i + 1, Vector3.ZERO, 0.0)
		var rows := PackedInt32Array([s.body.slot()])
		var a := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-PI, PI), rng.randf_range(-0.3, 0.3))),
				Vector3(rng.randf_range(-100, 100), rng.randf_range(-5, 5), rng.randf_range(-100, 100)))
		var b := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), a.basis.get_euler().y + rng.randf_range(-1.5, 1.5), 0.0)),
				a.origin + Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(-0.2, 0.2), rng.randf_range(-1.5, 1.5)))
		s.transform = a
		SoldierBody.ip_capture_all(rows)
		s.transform = b
		SoldierBody.ip_capture_all(rows)
		var f := rng.randf()
		var want := b.affine_inverse() * a.interpolate_with(b, f)
		var got := s.body.ip_offset(b, f)
		for axis in 3:
			worst = maxf(worst, got.basis[axis].distance_to(want.basis[axis]))
		worst = maxf(worst, got.origin.distance_to(want.origin))
	check(worst < NEAR, "within %s of the engine's: %s" % [NEAR, worst])
	var jumper := _man(999, Vector3.ZERO, 0.0)
	var his := PackedInt32Array([jumper.body.slot()])
	SoldierBody.ip_capture_all(his)
	jumper.position = Vector3(30, 0, 0)
	SoldierBody.ip_capture_all(his)
	eq(jumper.body.ip_offset(jumper.transform, 0.5), Transform3D.IDENTITY, "no blur across a jump")


## The distant men's groups (SoldierDraw.place) take each man's transform as
## that frame's view_men left it, rather than asking his node again: every
## man drawn far off stands in his group just where his node and his body's
## offset put him.
func test_the_distant_men_are_placed_where_their_frame_left_them() -> void:
	batch.prepare("rifleman", 0)
	for pose: Array in batch._warmup:
		batch._make_pose(pose[0], pose[1], pose[2], pose[3], pose[4])
	batch._warmup.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 300:
		var s := _man(i + 1, Vector3(rng.randf_range(-200, 200), rng.randf_range(-2, 6), rng.randf_range(-250, 50)), rng.randf_range(-PI, PI))
		s.team = 0
		s.vis_mask = 1
		field.soldiers.append(s)
	camera.position = Vector3(0, 40, 80)
	camera.look_at(Vector3(0, 0, -60))
	var placed := 0
	for frame in 20:
		for s: Soldier in field.soldiers:
			s.net_pos += Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
			s.net_yaw += rng.randf_range(-0.3, 0.3)
		batch._view_men(0.03)
		batch._place_men()
		# where each group's men should be, in the order the army has them
		var wanted := {}
		for s: Soldier in field.soldiers:
			if not s.visible or not s.view_lod:
				continue
			var key := Vector2i(floori(s.position.x / SoldierViewBatch.CELL), floori(s.position.z / SoldierViewBatch.CELL))
			if not wanted.has(key):
				wanted[key] = []
			(wanted[key] as Array).append(s.transform * s.body_offset)
		var got := {}
		for g: SoldierViewBatch.DrawGroup in batch.groups.values():
			if g.count == 0:
				continue
			var key := Vector2i(roundi(g.origin.x / SoldierViewBatch.CELL), roundi(g.origin.z / SoldierViewBatch.CELL))
			if not got.has(key):
				got[key] = []
			for i in g.count:
				var o := i * 12
				var b := g.buf
				(got[key] as Array).append(Transform3D(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]),
					Vector3(b[o + 2], b[o + 6], b[o + 10]), Vector3(b[o + 3], b[o + 7], b[o + 11]) + g.origin))
		# (squares out of the picture aren't drawn at all: every man who is
		# must be one of those far off in his square, where his node puts him)
		for key: Vector2i in got:
			var want: Array = wanted.get(key, [])
			for h: Transform3D in got[key]:
				var best := INF
				for xf: Transform3D in want:
					var d := h.origin.distance_to(xf.origin)
					for axis in 3:
						d = maxf(d, h.basis[axis].distance_to(xf.basis[axis]))
					best = minf(best, d)
				if best > NEAR:
					check(false, "frame %d: a man drawn at %s is %f off where any node puts him" % [frame, h.origin, best])
					return
				placed += 1
	check(placed > 1000, "enough men drawn far off: %d" % placed)


## The men the army's frame hands back to be posed are told they are in
## frame and how far off they are (Soldier.view_drawn_framed), so their
## posing needn't ask the camera again. What they are told must be what the
## script's own test finds, or the same men wouldn't be posed on the same
## frames: every man handed back, over a camera panning across a crowd.
func test_the_men_handed_back_to_pose_are_framed_as_the_script_would_frame_them() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var men: Array[Framed] = []
	for i in 400:
		var s := Framed.new()
		s.world = field
		s.eid = i + 1
		s.utype = "rifleman"
		var pos := Vector3(rng.randf_range(-120, 120), rng.randf_range(-2, 8), rng.randf_range(-160, 40))
		s.position = pos
		s.net_pos = pos
		s.net_yaw = rng.randf_range(-PI, PI)
		s.net_init = true
		s._last_view_pos = pos
		s.team = 0
		s.vis_mask = 1
		field.add_child(s)
		s.set_process(false)
		men.append(s)
	field.soldiers.assign(men)
	var asked := 0
	for frame in 40:
		camera.position = Vector3(sin(frame * 0.15) * 60.0, 8.0 + 20.0 * absf(sin(frame * 0.07)), 30.0)
		camera.look_at(Vector3(sin(frame * 0.11) * 50.0, 0, -50))
		for s: Framed in men:
			s.net_pos += Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5))
		batch._view_men(0.03)
		for s: Framed in men:
			if s.wrong != "":
				check(false, "frame %d: %s" % [frame, s.wrong])
				return
			asked += s.asked
			s.asked = 0
	check(asked > 1000, "enough men handed back to pose: %d" % asked)
