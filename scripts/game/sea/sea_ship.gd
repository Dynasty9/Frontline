class_name SeaShip
extends RefCounted
## A ship stays on her course when the captain changes views. Each gun and
## launcher trains, reloads and takes damage independently.

enum Orders { PATROL, COURSE, HOLD, WITHDRAW }
const DAMAGE_CONTROL := 70.0
const REPAIR_TIME := 28.0

var spec: SeaSpec
var index: int
var team: int
var owner := 0
var manual := false
var orders := Orders.PATROL
var waypoint := Vector3.ZERO
var course := PackedVector3Array()
var target := -1
var locked := false
var free_aim := false
## With a point lock, aim is in the target's frame. Free aim uses world metres.
var point_lock := false
var aim := Vector3.ZERO
var correction := Vector3.ZERO
var ammo := 0
var selected_tubes := false
var narrow := false
var auto_fire := false
var throttle := 3
var rudder_goal := 0.0
var pos: Vector3
var yaw: float
var knots: float
var rudder := 0.0
var velocity := Vector3.ZERO
var pose: Transform3D
var previous: Transform3D
var grounded := false
var backing := 0.0
var hp: float
var sunk_at := -1.0
var spotted := false
var bloom := 0.0
var fired_at := -100.0
var smoke_cd := 0.0
var smoke_left := 2
var control_cd := 0.0
var guard := 0.0
var repair_cd := 0.0
var healing := 0.0
var repair_left := 3
var recoverable := 0.0
var engine := 0.0
var steering := 0.0
var train := PackedFloat32Array()
var raise_gun := PackedFloat32Array()
var loads := PackedFloat32Array()
var disabled := PackedFloat32Array()
var bearing := PackedByteArray()
var fires := PackedFloat32Array([0, 0, 0, 0])
var floods := PackedFloat32Array([0, 0])
var damage_taken := PackedFloat32Array([0, 0, 0, 0])
var last_attacker := -1
var shots := 0
var hits := 0
var citadels := 0
var torpedo_hits := 0
var damage_done := 0.0
var kills := 0
var logbook: Array[Array] = []


func _init(key: String, number: int, side: int, p: Vector3, heading: float) -> void:
	spec = SeaSpec.of(key)
	index = number
	team = side
	pos = p
	yaw = heading
	hp = spec.hp
	knots = 0.6 * spec.speed
	velocity = heading_vector() * knots * SeaSpec.TRAVEL
	update_pose(0)
	previous = pose
	for m: SeaSpec.Mount in spec.mounts:
		train.append(m.rest)
	raise_gun.resize(train.size())
	loads.resize(train.size())
	disabled.resize(train.size())
	bearing.resize(train.size())
	if spec.role == SeaRegister.DD and spec.shells.back().kind == SeaSpec.HE:
		ammo = spec.shells.size() - 1


static func yaw_to(delta: Vector3) -> float:
	return atan2(-delta.x, -delta.z)


func heading_vector() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func update_pose(time: float) -> void:
	var phase := time * 0.93 + 2.0 * index
	var heel := -rudder * minf(1.0, absf(knots) / spec.speed) * 0.067
	var roll := sin(phase) * 0.009 + heel + (0.03 if (floods[0] + floods[1]) > 0 else 0.0)
	var pitch := 0.003 * sin(phase * 0.78)
	pose = Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), pos + Vector3.UP * sin(phase * 0.81) * 0.25)


func steer(dt: float, water: SeaChart, time: float) -> void:
	var speed := clampf(throttle * 0.25, -0.25, 1.0) * spec.speed
	if engine > 0:
		speed *= 0.35
	speed *= 1.0 - 0.17 * absf(rudder) - (0.15 if (floods[0] + floods[1]) > 0.0 else 0.0)
	var accel := 30.0 if spec.role == SeaRegister.BB else (9.0 if spec.role == SeaRegister.DD else 19.0)
	knots = move_toward(knots, speed, spec.speed * dt / accel)
	rudder = move_toward(rudder, rudder_goal if steering <= 0.0 else 0.0, dt / spec.shift)
	previous = pose
	var old_yaw := yaw
	yaw = wrapf(yaw + knots * SeaSpec.TRAVEL * rudder * dt / spec.radius, -PI, PI)
	velocity = heading_vector() * knots * SeaSpec.TRAVEL
	var dest := pos + velocity * dt
	var reach := heading_vector() * (spec.length - spec.beam) * 0.5
	grounded = not water.clear_keel(dest + reach, dest - reach, spec.beam * 0.52, spec.draft)
	if grounded:
		yaw = old_yaw
		knots = 0.0
		velocity = Vector3.ZERO
		if not manual:
			backing = 10.0 if throttle >= 0 else 0.0
	else:
		pos = dest
	update_pose(time)


func ready(i: int) -> bool:
	return bearing[i] > 0 and loads[i] <= 0.0 and disabled[i] <= 0.0


func battery() -> Array:
	return range(spec.torpedo_start,spec.mounts.size()) if selected_tubes else range(spec.main_count)


func main_shell() -> SeaSpec.Shell:
	return spec.shells[ammo]


func range_m() -> float:
	return float(spec.torpedo[3]) * 1000.0 if selected_tubes else spec.reach


func total_fire() -> int:
	var n := 0
	for seconds: float in fires:
		if seconds > 0:
			n += 1
	return n


func damage_control() -> bool:
	if control_cd > 0.0 or hp <= 0.0:
		return false
	control_cd = DAMAGE_CONTROL
	guard = 15.0 if spec.role == SeaRegister.BB else 6.0
	engine = 0
	steering = 0
	disabled.fill(0)
	fires.fill(0)
	floods.fill(0)
	return true


func repair() -> bool:
	if repair_left < 1 or repair_cd > 0 or recoverable < 1 or hp <= 0.0:
		return false
	repair_left -= 1
	repair_cd = 100.0
	healing = REPAIR_TIME
	return true


## Section saturation applies only to an ordinary penetration. Flooding,
## fire, citadel hits and shells passing straight through keep their own rules.
func take_hit(hit: SeaArmor.Impact, shell: SeaSpec.Shell, rng: RandomNumberGenerator) -> float:
	var region := clampi(int((hit.entry.z / spec.length + 0.5) * 4.0), 0, 3)
	var loss := float(hit.damage)
	if hit.result == SeaArmor.PEN:
		var sat := damage_taken[region] / spec.hp
		loss *= 0.30 if sat > 0.35 else (0.50 if sat > 0.17 else 1.0)
		damage_taken[region] += loss
	if guard <= 0:
		if shell != null and shell.kind == SeaSpec.HE and rng.randf() < shell.chance * (1.0 - 0.05 * spec.tier):
			fires[region] = maxf(fires[region], 60.0 if spec.role == SeaRegister.BB else 30.0)
		if hit.result == SeaArmor.TUBE:
			var protected_belt := hit.entry.z > spec.hull().fore and hit.entry.z < spec.hull().aft
			var reduction := spec.tds if protected_belt else 0.0
			if rng.randf() < 0.77 * (1.0 - reduction):
				floods[region / 2] = 40.0
		if loss > 0.0:
			if hit.mount >= 0:
				disabled[hit.mount] = 25.0
			if hit.module in [SeaArmor.ENGINE, SeaArmor.BOILER]:
				engine = 26.0
			elif hit.module == SeaArmor.HELM:
				steering = 19.0
	if hit.result == SeaArmor.TUBE and hit.entry.z > spec.hull().fore and hit.entry.z < spec.hull().aft:
		loss *= 1.0 - spec.tds
	loss = minf(hp, loss)
	recoverable += loss * (0.1 if hit.result in [SeaArmor.VITAL, SeaArmor.TUBE] else 0.5)
	hp -= loss
	return loss


## Returns the actual damage dealt by fires and floods, even on the last tick.
func sustain(dt: float) -> float:
	for i: int in loads.size():
		disabled[i] = maxf(0.0, disabled[i] - dt)
		if disabled[i] <= 0.0:
			loads[i] = maxf(0.0, loads[i] - dt)
	control_cd = maxf(0.0, control_cd - dt)
	repair_cd = maxf(0.0, repair_cd - dt)
	smoke_cd = maxf(0.0, smoke_cd - dt)
	backing = maxf(0.0, backing - dt)
	engine = maxf(0.0, engine - dt)
	steering = maxf(0.0, steering - dt)
	guard = maxf(0.0, guard - dt)
	bloom = maxf(0.0, bloom - dt)
	if healing > 0:
		var restored := minf(minf(spec.hp - hp, recoverable), minf(dt, healing) * spec.hp * 0.005)
		healing -= dt
		recoverable -= restored
		hp += restored
	var loss := 0.0
	for i: int in fires.size():
		loss += 0.003 * minf(fires[i], dt)
		fires[i] = maxf(0, fires[i] - dt)
	for i: int in floods.size():
		loss += (0.005 if spec.role == SeaRegister.BB else 0.0025) * minf(floods[i], dt)
		floods[i] = maxf(0, floods[i] - dt)
	loss = minf(hp, loss * spec.hp)
	hp -= loss
	recoverable += loss
	return loss


## Public contact data contains no orders, private timers or target identity.
func state(friend: bool) -> Array:
	var row := [index, pos, yaw, knots, rudder, hp, train, raise_gun, fires, sunk_at, spotted, fired_at]
	if friend:
		row.append_array([owner, manual, target, locked, free_aim, aim, correction, ammo, selected_tubes,
			auto_fire, throttle, orders, waypoint, course, loads, bearing, disabled, control_cd, guard, repair_cd, healing,
			repair_left, recoverable, smoke_cd, smoke_left, engine, steering, floods, damage_done, shots, hits, citadels, torpedo_hits, kills, grounded,
			narrow, point_lock])
	return row


func read_state(a: Array, time: float) -> void:
	pos = a[1]
	yaw = a[2]
	knots = a[3]
	rudder = a[4]
	hp = a[5]
	train = a[6]
	raise_gun = a[7]
	fires = a[8]
	sunk_at = a[9]
	spotted = a[10]
	fired_at = a[11]
	velocity = heading_vector() * knots * SeaSpec.TRAVEL
	if a.size() > 12:
		owner = a[12]
		manual = a[13]
		target = a[14]
		locked = a[15]
		free_aim = a[16]
		aim = a[17]
		correction = a[18]
		ammo = a[19]
		selected_tubes = a[20]
		auto_fire = a[21]
		throttle = a[22]
		orders = a[23]
		waypoint = a[24]
		course = a[25]
		loads = a[26]
		bearing = a[27]
		disabled = a[28]
		control_cd = a[29]
		guard = a[30]
		repair_cd = a[31]
		healing = a[32]
		repair_left = a[33]
		recoverable = a[34]
		smoke_cd = a[35]
		smoke_left = a[36]
		engine = a[37]
		steering = a[38]
		floods = a[39]
		damage_done = a[40]
		shots = a[41]
		hits = a[42]
		citadels = a[43]
		torpedo_hits = a[44]
		kills = a[45]
		grounded = a[46]
		narrow = a.size() > 47 and a[47]
		point_lock = a.size() > 48 and a[48]
	update_pose(time)
	previous = pose
