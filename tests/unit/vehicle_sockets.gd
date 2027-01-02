extends UnitTest
## The guns' muzzles the simulation fires from (VehicleSockets, a table baked
## from the models by tests/fixtures/vehicle-sockets.tscn) against the models
## themselves, every vehicle and weapon: at rest, and with the hull turned,
## pitched and rolled and the turret swung round, which shows up a mistake in
## what moves with what.


func test_every_weapons_socket_sits_on_its_models_muzzle() -> void:
	var kinds: Array = Defs.VEHICLES.keys()
	for kind: String in ["ac130", "blackfish_armed", "xian", "greyhawk", "a10", "wipeout"]:
		if kind not in kinds:
			kinds.append(kind)
	var sockets_seen := 0
	for kind: String in kinds:
		var k := RosterModels.of(kind)
		var holder := Node3D.new()
		add_child(holder)
		holder.add_child(k.root)
		var tips := {"mg": k.mg_tip, "gun": k.gun_tip}
		tips.merge(k.weapon_tips)
		for weapon: String in tips:
			var tip: Node3D = tips[weapon]
			if tip:
				sockets_seen += 1
				check(VehicleSockets.point(kind, weapon).distance_to(tip.global_position) < 0.0001, kind + " " + weapon + " socket drifted")
		# nonzero hull and turret headings expose parent-space and scale errors
		holder.transform = Transform3D(Basis.from_euler(Vector3(0.17, 1.2, -0.22)), Vector3(20, 12, -8))
		var yaw := k.turret.rotation.y if k.turret else 0.0
		if k.turret:
			k.turret.rotation.y = 1.1
		for weapon: String in tips:
			var tip: Node3D = tips[weapon]
			if tip:
				var point := holder.to_global(VehicleSockets.point(kind, weapon, 1.1))
				check(point.distance_to(tip.global_position) < 0.001, kind + " " + weapon + " rotated socket drifted")
		if k.turret:
			k.turret.rotation.y = yaw
		RosterModels.done(k)
		holder.free()
	check(sockets_seen > 50, "the whole roster's guns were checked (%d)" % sockets_seen)
