class_name BenchRiders
extends RefCounted
## (view) The men on a Little Bird's outside benches: in every picture of one
## going in they sit along both sides with their boots over the skids and their
## rifles across their laps, and an empty bench says there's nobody aboard. As
## many are shown as there are men in her, up to what the benches hold; they're
## gone as they go down the ropes.

const NEAR := 130.0  # past this they're a few pixels, and left out (m)
const EVERY_FRAME := 45.0  # nearer than this they're posed every frame (m)
const HIPS := 0.93  # how high a standing man's hips are, till he's been measured (m)
const KNEE_OUT := 0.46  # where a sitting man's boots hang, out from his hips ...
const BOOTS_DOWN := 0.47  # ... and below them (m)

var men: Array[SoldierModel] = []
var _hips := PackedFloat32Array()  # how high each one's hips are as he holds himself now
var _v: Vehicle
var _skip := 0
var _waited := 0.0


func _init(vehicle: Vehicle) -> void:
	_v = vehicle


## Her model was built afresh, and the men on the old one went with it.
func clear() -> void:
	men.clear()
	_hips.clear()


func tick(dt: float) -> void:
	var seats := _v._vm.bench_seats
	if seats.is_empty():
		return
	var aboard := 0
	for squad: Array in _v.pax:
		aboard += int(squad[1])
	var camera := _v.get_viewport().get_camera_3d()
	var far := camera.global_position.distance_to(_v.global_position) if camera != null else INF
	var shown := mini(aboard, seats.size()) if far < NEAR and _v.team >= 0 else 0
	while men.size() < shown:
		men.append(_sit_down(men.size()))
		_hips.append(HIPS)
		_pose(men.size() - 1, seats[men.size() - 1], 0.0)
		_skip = 99  # (posed at once: never seen standing up through the bench)
	for i: int in men.size():
		men[i].visible = i < shown
	_waited += dt
	_skip += 1
	if shown == 0 or _skip < (1 if far < EVERY_FRAME else 3):
		return
	for i: int in shown:
		_pose(i, seats[i], _waited)
	_skip = 0
	_waited = 0.0


func _sit_down(i: int) -> SoldierModel:
	var man := SoldierModel.new()
	man.host_world = _v.world
	_v.model.add_child(man)
	man.build("rifleman", _v.team, _v.eid * 17 + i)
	return man


## He holds himself as a man standing with his rifle ready does, from the hips
## up; his legs are bent over the edge of the bench.
func _pose(i: int, seat: Transform3D, dt: float) -> void:
	var man := men[i]
	man.transform = seat.translated_local(Vector3(0, -_hips[i], 0))
	man.pose(dt, Soldier.Life.ALIVE, Soldier.Post.STAND, Soldier.Act.IDLE, 0.0, false, false)
	if man.skinned == null:
		for leg: Array in [[man.thigh_l, man.shin_l], [man.thigh_r, man.shin_r]]:
			(leg[0] as Node3D).rotation = Vector3(1.4, 0, 0)
			(leg[1] as Node3D).rotation = Vector3(-1.35, 0, 0)
		return
	# (aiming, he stands with his knees bent, and his hips come down with them:
	# taken for a man at attention he sank through the bench)
	_hips[i] = (man.to_local(man.skinned.joint("LeftUpLeg").origin).y + man.to_local(man.skinned.joint("RightUpLeg").origin).y) * 0.5
	var facing := man.global_basis.orthonormalized()
	for side: String in ["Left", "Right"]:
		var hip := man.skinned.joint(side + "UpLeg").origin
		man.skinned.solve_limb(side + "UpLeg", side + "Leg", side + "Foot", hip + facing * Vector3(0, -BOOTS_DOWN, -KNEE_OUT), facing * Vector3(0, 1, -0.6))
