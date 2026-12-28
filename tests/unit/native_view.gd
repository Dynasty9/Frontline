extends UnitTest
## A man's frame on a client is run in his body (SoldierBody.view_men), and
## only a man drawn close up needs the script's (Soldier._view_process) for
## the rest of it. Both must show the same: men in every state a snapshot may
## give them are followed for a few seconds, one twin each way.

const MEN := 600
const FRAMES := 90
const NEAR := 0.0005


class Field extends World:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


## A man whose own model is never made (its posing is the script's alone).
class Plain extends Soldier:
	func _make_model_step(_view_camera: Camera3D) -> bool:
		return false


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
