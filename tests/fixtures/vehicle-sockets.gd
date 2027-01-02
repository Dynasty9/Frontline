extends Node
## Regenerates the authority's geometry-only socket table (VehicleSocketData)
## from the procedural models. tests/unit/vehicle_sockets.gd holds the table to
## the models.
func _ready() -> void:
	TestRun.watch()
	var layouts := {}
	var keys: Array = Defs.VEHICLES.keys()
	for key in ["ac130", "blackfish_armed", "xian", "greyhawk", "a10", "wipeout"]:
		if key not in keys:
			keys.append(key)
	for kind: String in keys:
		var k := VehicleModels.build(kind, 0, 0)
		add_child(k.root)
		var sockets := {"mg": k.mg_tip, "gun": k.gun_tip}
		sockets.merge(k.weapon_tips)
		var entries := {}
		for weapon: String in sockets:
			var tip: Node3D = sockets[weapon]
			if tip == null:
				continue
			var pt := tip.global_position
			var item := {"point": [pt.x, pt.y, pt.z]}
			if k.turret and k.turret.is_ancestor_of(tip):
				var pivot := k.turret.global_position
				item["pivot"] = [pivot.x, pivot.y, pivot.z]
			entries[weapon] = item
		layouts[kind] = entries
		k.root.free()
	var file := FileAccess.open("res://scripts/game/vehicles/models/vehicle_socket_data.gd", FileAccess.WRITE)
	file.store_string("class_name VehicleSocketData\nextends RefCounted\n## Generated from procedural model markers; regenerate with vehicle-sockets.tscn.\nconst LAYOUTS := " + JSON.stringify(layouts, "\t", true, true) + "\n")
	print("VEHICLE_SOCKETS wrote models=%d" % layouts.size())
	get_tree().quit()
