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
