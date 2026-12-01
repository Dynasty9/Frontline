extends "res://scripts/main.gd"
## Ten vehicles parked in a block beside a road are sent together 230 m
## down it, through a 12 m gap between two walls. They form a column, keep
## their distance, go through the gap one after another, and fan out at the
## end. (Each to its own route, they jostled: 1,196 ticks with two moving
## vehicles under 6 m apart, against 544 in column.)

const KINDS := ["humvee", "ifv", "btr", "tank", "humvee", "technical", "ifv", "btr", "tank", "humvee"]
const GAP := 12.0  # between the walls
var vehs: Array = []
var start_time := 0.0
var close := 0  # ticks with two moving vehicles nearer than 6 m
var where := [0, 0, 0]  # of those: leaving the park, on the way, at the end
var unstick0 := 0
var arrived := {}
var dest := Vector3(0, 0, -170)


func _process(dt: float) -> void:
	super._process(dt)
	if not world or not world.rules or world.time < 0.05:
		return
	if vehs.is_empty():
		_setup()
		start_time = world.time
		unstick0 = int(world.stats.get("veh_unstick", 0))
	var t: float = world.time - start_time
	for a in vehs.size():
		var va = vehs[a]
		for b in range(a + 1, vehs.size()):
			var vb = vehs[b]
			if Defs.flat(va.position - vb.position).length() < 6.0 and (absf(va.speed) > 1.0 or absf(vb.speed) > 1.0):
				close += 1
				var z: float = (va.position.z + vb.position.z) * 0.5
				where[0 if z > 35.0 else (2 if z < -130.0 else 1)] += 1
		if not arrived.has(va.eid) and va.position.z < -140.0 and not va.is_moving():
			arrived[va.eid] = t
	if t < 90.0 and arrived.size() < vehs.size():
		return
	set_process(false)
	var last := 0.0
	for k in arrived:
		last = maxf(last, float(arrived[k]))
	var unstuck := int(world.stats.get("veh_unstick", 0)) - unstick0
	print("  arrived %d/%d, the last at %.1f s; %d close-pass ticks (leaving %d, on the way %d, at the end %d); hung up %d times; columns %d" % [arrived.size(), vehs.size(), last, close, where[0], where[1], where[2], unstuck, int(world.stats.get("convoy", 0))])
	assert(arrived.size() == vehs.size(), "every vehicle gets there")
	assert(int(world.stats.get("convoy", 0)) >= 1, "they went as a column")
	assert(where[1] < 60, "on the way they keep their distance")
	assert(close < 800, "and jostle far less than each on its own route")
	assert(unstuck <= 1, "and nobody hangs up at the gap")
	print("VEHICLE_COLUMN passed")
	get_tree().quit()


func _setup() -> void:
	# the road runs north-south along x = 0 (see the convoy scenario)
	var track := PackedVector3Array()
	for i in 30:
		track.append(Vector3(0, 0, 150 - i * 12.0))
	world.roads[2] = [track]
	world._rebuild_roads()
	# walls either side of it from z = 0 to -40, 12 m apart (narrow bridges:
	# solid, and nothing knocks them down)
	for sx in [-1.0, 1.0]:
		var inner := GAP * 0.5 + 1.0
		world.spawn("structure", {"skind": "bridge", "pos": Vector3(sx * inner, 0, -20), "yaw": 0.0, "size": Vector3(2.0, 0.5, 40)})
		world.spawn("structure", {"skind": "bridge", "pos": Vector3(sx * (inner + 40.0), 0, -20), "yaw": PI * 0.5, "size": Vector3(2.0, 0.5, 82)})
	for i in KINDS.size():
		var p := Vector3(22.0 + (i % 2) * 12.0, 0, 50.0 + (i / 2) * 14.0)
		var v = world.spawn("vehicle", {"vkind": KINDS[i], "team": 0, "owner": -1, "pos": p, "yaw": 0.0})
		v.scan_t = 60.0
		vehs.append(v)
	world.get_tree().create_timer(0.5, true, true).timeout.connect(func():
		var ids := []
		for v in vehs:
			ids.append(v.eid)
		world.execute_cmd(-1, {"t": "move", "vehicles": ids, "pos": dest}))
