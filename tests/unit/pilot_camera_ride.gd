extends UnitTest
## A tank's camera over rough ground (PilotView._ride): the hull's height jumps
## as its middle goes over every crest and rut, and the camera, riding it on a
## spring and on the ground under the hull's whole length, keeps some of that
## motion but not the jolt, while still going up and down hills with the hull.

class Ground extends World:
	var shape := "ridge"

	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(p: Vector3) -> float:
		match shape:
			"slope":
				return p.z * -0.15  # climbing at 15% (she drives up the field, -z)
			"ruts":
				return 0.25 * sin(p.z * 2.2)  # washboard: half-metre ruts every 3 m
		return maxf(0.0, 1.0 - absf(p.z + 20.0))  # a sharp ridge a metre high, 2 m across


var ground: Ground
var tank: Vehicle
var view: PilotView


func _seat(shape: String, look: StringName) -> void:
	ground = Ground.new()
	ground.shape = shape
	add_child(ground)
	tank = Vehicle.new()
	tank.world = ground
	tank.vkind = "tank"
	tank.vdef = Defs.VEHICLES["tank"]
	view = PilotView.new()
	view.world = ground
	view.v = tank
	view.views = [PilotView.OUTSIDE, PilotView.SEAT, PilotView.SIGHT, PilotView.HATCH]
	view.view_i = view.views.find(look)


func _leave() -> void:
	view.free()
	tank.free()
	ground.queue_free()


## Drive up the field at `speed` for `secs`, the hull put on the ground under
## its middle as the game puts it: [hull heights, camera heights] each frame.
func _drive(speed: float, secs: float) -> Array:
	var dt := 1.0 / 60.0
	var hull := PackedFloat32Array()
	var cam := PackedFloat32Array()
	for i in int(secs / dt):
		tank.position = Vector3(0, 0, -float(i) * dt * speed)
		tank.position.y = ground.ground_y(tank.position)
		hull.append(tank.position.y)
		cam.append(view._ride(tank.position.y, dt))
	return [hull, cam]


## The hardest jolt in a run of heights: the largest change of vertical speed
## from one frame to the next (m/s per frame).
func _jolt(ys: PackedFloat32Array) -> float:
	var most := 0.0
	for i in range(2, ys.size()):
		most = maxf(most, absf(ys[i] - 2.0 * ys[i - 1] + ys[i - 2]) * 60.0)
	return most


func test_a_spring_settles_without_overshooting() -> void:
	var s := Vector2(0.0, 0.0)
	var most := 0.0
	for i in 120:
		s = PilotView.smooth_damp(s.x, s.y, 1.0, 0.2, 1.0 / 60.0)
		most = maxf(most, s.x)
	near(s.x, 1.0, 0.01, "settled on it within two seconds")
	check(most <= 1.0001, "never past it (%.4f)" % most)
	eq(PilotView.smooth_damp(0.3, 0.5, 1.0, 0.2, 0.0), Vector2(0.3, 0.5), "no time, no move")


func test_over_a_sharp_ridge_the_view_lifts_rather_than_jolts() -> void:
	for look: StringName in [PilotView.SEAT, PilotView.HATCH, PilotView.SIGHT, PilotView.OUTSIDE]:
		_seat("ridge", look)
		var run := _drive(8.0, 5.0)
		var hull_jolt := _jolt(run[0])
		var cam_jolt := _jolt(run[1])
		var hull_top := Array(run[0]).max() as float
		var cam_top := Array(run[1]).max() as float
		check(cam_jolt < hull_jolt * 0.25, "%s: the jolt over the crest is a quarter or less of the hull's (%.2f vs %.2f)" % [look, cam_jolt, hull_jolt])
		check(cam_top > 0.1 and cam_top < hull_top * 0.75, "%s: the view still rises over it, but less (%.2f m of %.2f)" % [look, cam_top, hull_top])
		near(run[1][run[1].size() - 1], 0.0, 0.02, "%s: and settles back down on the far side" % look)
		_leave()


func test_washboard_ruts_are_felt_not_thrown_about() -> void:
	for look: StringName in [PilotView.SEAT, PilotView.HATCH, PilotView.SIGHT]:
		_seat("ruts", look)
		var run := _drive(10.0, 4.0)
		var hull_jolt := _jolt(run[0])
		var cam_jolt := _jolt(run[1])
		check(cam_jolt < hull_jolt * 0.35 and cam_jolt > 0.0, "%s: ruts shake the view a third or less as much (%.2f vs %.2f)" % [look, cam_jolt, hull_jolt])
		_leave()


func test_up_a_hill_the_view_keeps_up_with_the_hull() -> void:
	for look: StringName in [PilotView.SEAT, PilotView.HATCH, PilotView.SIGHT, PilotView.OUTSIDE]:
		_seat("slope", look)
		var run := _drive(10.0, 4.0)
		var behind := absf(run[1][run[1].size() - 1] - run[0][run[0].size() - 1])
		check(behind < 0.45, "%s: climbing 1.5 m/s, the view is %.2f m off the hull" % [look, behind])
		_leave()
