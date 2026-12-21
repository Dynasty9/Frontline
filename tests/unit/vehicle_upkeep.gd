extends UnitTest
## What a vehicle reads out of its kind once is what the table says, guns at
## rest are left alone only where laying them would change nothing.


func test_every_kind_reads_as_the_table_has_it() -> void:
	for kind: String in Defs.VEHICLES:
		var d: Dictionary = Defs.VEHICLES[kind]
		var v := Vehicle.new()
		v.vkind = kind
		v.vdef = d
		var is_weight := int(d.get("weight", 1))
		eq(v.base(), String(d.get("base", "tank")), kind + ": what it is")
		eq(v.is_heli(), bool(d.get("air", false)), kind + ": whether it flies")
		eq(v.is_boat(), d.get("base", "") == "boat", kind + ": whether it's a boat")
		eq(v.is_tracked(), bool(d.get("tracked", false)), kind + ": tracks or wheels")
		eq(v.weight(), is_weight, kind + ": its weight")
		eq(v.is_light(), d.get("base", "tank") in ["car", "spaa", "ugv"] and is_weight == 0, kind + ": whether it's light")
		eq(v._hull_size(), d.get("size", Vector3(2.3, 2.6, 6.0)), kind + ": its size")
		v.free()


func test_guns_at_rest_stay_where_laying_them_would_leave_them() -> void:
	for kind: String in Defs.VEHICLES:
		var v := Vehicle.new()
		v.vkind = kind
		v.vdef = Defs.VEHICLES[kind]
		v._slew_turret(0.0, 1.0 / 30.0, true)
		eq(v.turret_yaw, 0.0, kind + ": laid dead ahead from dead ahead")
		eq(v._traverse, 0.0, kind + ": and not turning")
		# told to face another way, or left with the guns off to one side, they turn
		v.order_face = 1.0
		v._turret_tick(1.0 / 30.0)
		if v.base() != "attack_heli":
			check(v.turret_yaw > 0.0, kind + ": turns to the way it's told to face")
		v.order_face = INF
		v.turret_yaw = 0.5
		v._traverse = 0.0
		v._turret_tick(1.0 / 30.0)
		check(v.turret_yaw < 0.5, kind + ": comes back to dead ahead")
		v.free()


## A slope that wheels and tracks can stand on, the steep half of it by tracks alone.
func _slope() -> World:
	var w := World.new()
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	var across := int(MapDims.SIZE / Landform.STEP) + 1
	var heights := PackedFloat32Array()
	heights.resize(across * across)
	for z in across:
		for x in across:
			heights[z * across + x] = x * Landform.STEP * (0.1 if z * 2 < across else 0.55)
	w.terrain.install_landform(heights)
	return w


func _parked(w: World, kind: String, at: Vector3) -> Vehicle:
	var v := Vehicle.new()
	v.world = w
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.position = Vector3(at.x, w.terrain.landform.height(at), at.z)
	return v


func test_one_at_rest_is_left_where_a_whole_move_would_leave_it() -> void:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := _slope()
	var dt := 1.0 / 30.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 200:
		var kind: String = ["tank", "truck"][k % 2]
		# (half of them stand on ground too steep for wheels, where no step is allowed)
		var at := Vector3(rng.randf_range(-27, 27), 0, rng.randf_range(-27, 27))
		var rests := _parked(w, kind, at)
		var moved := _parked(w, kind, at)
		rests.grounded_at = rests.position
		for v: Vehicle in [rests, moved]:
			v.rotation.y = float(k)
			v.driver._coast(dt)
		eq(rests.position, moved.position, "%s %d: where it stands" % [kind, k])
		eq(rests.speed, moved.speed, "%s %d: how fast it's going" % [kind, k])
		eq(rests.yaw_rate, moved.yaw_rate, "%s %d: how fast it's turning" % [kind, k])
		eq(rests.velocity, moved.velocity, "%s %d: the way it's going" % [kind, k])
		rests.free()
		moved.free()
	# still rolling or turning, or shoved off its spot, it's none of that
	var rolling := _parked(w, "tank", Vector3(4, 0, -12))
	rolling.grounded_at = rolling.position
	rolling.speed = 3.0
	rolling.yaw_rate = 0.4
	var from := rolling.position
	rolling.driver._coast(dt)
	check(rolling.position != from and rolling.speed < 3.0 and rolling.yaw_rate < 0.4, "one still rolling rolls on, slowing")
	rolling.free()
	var shoved := _parked(w, "tank", Vector3(4, 0, -12))
	shoved.grounded_at = shoved.position
	shoved.position += Vector3(1, 2, 0)
	shoved.driver._coast(dt)
	near(shoved.position.y, w.terrain.landform.height(shoved.position), 0.001, "one shoved off its spot is set down again")
	shoved.free()
	w.free()


func test_the_crew_watch_for_the_nearest_that_could_knock_it_out() -> void:
	var w := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 200:
		var s := Soldier.new()
		s.world = w
		s.eid = 1 + i
		s.team = [0, 1, 1, 1, -1][rng.randi_range(0, 4)]
		s.life = Soldier.Life.ALIVE if rng.randf() < 0.7 else Soldier.Life.DOWNED
		s.utype = ["rifleman", "at_soldier", "rpg", "medic"][rng.randi_range(0, 3)]
		s.rockets = 1 if rng.randf() < 0.2 else 0
		s.vis_mask = rng.randi_range(0, 3)
		s.position = Vector3(rng.randf_range(-150, 150), rng.randf_range(0, 4), rng.randf_range(-150, 150))
		w.soldiers.append(s)
	var me := Vehicle.new()
	me.world = w
	me.eid = 900
	me.team = 0
	me.vkind = "tank"
	me.vdef = Defs.VEHICLES.tank
	w.vehicles.append(me)
	w._rebuild_uhash()
	var found := 0
	for k in 60:
		me.position = Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(-120, 120))
		var reach := rng.randf_range(10, 120)
		var want: Soldier = null
		var nearest := reach
		for s in w.soldiers:
			var d := Defs.flat(s.position - me.position).length()
			if s.team == 1 and s.life == Soldier.Life.ALIVE and (s.rockets > 0 or s.utype in ["at_soldier", "rpg"]) and s.visible_to_team(0) and d < nearest:
				nearest = d
				want = s
		found += int(want != null)
		check(VehicleBrain._threat_near(me, reach) == want, "look %d: the nearest tank killer its side can see" % k)
	check(found > 30, "most looks found one")
	for s in w.soldiers:
		s.free()
	me.free()
	w.free()
