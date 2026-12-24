extends "res://scripts/main.gd"
## Place one parked vehicle in an ordinary offline scenario, using the
## actual terrain, lighting and game camera. Standard screenshot flags apply.
## --showcase-models=KIND:SEED:X:Z:YAW,... stands models there instead (YAW in
## degrees, team from a sixth field), for the parked cars and vans nobody drives.
var _showcase_spawned := false

func _process(dt: float) -> void:
	super._process(dt)
	if _showcase_spawned or world == null or not world.is_node_ready():
		return
	_showcase_spawned = true
	if args.has("showcase-models"):
		_stand_models(String(args["showcase-models"]))
		return
	var coords := String(args.get("showcase-pos", "-20,-10")).split(",")
	var x := float(coords[0])
	var z := float(coords[1])
	var vehicle: Node3D = world.spawn("vehicle", {"vkind": String(args.get("showcase-vehicle", "truck")), "team": int(args.get("showcase-team", "0")), "owner": -1, "pos": Vector3(x, world.ground_y(Vector3(x, 0, z)), z), "yaw": 0.0})
	# A supply truck without a route immediately returns home and despawns.
	vehicle.route = PackedVector3Array([vehicle.position + Vector3(0, 0, -100)])
	# Keep the review vehicle parked without modifying the shared definition.
	vehicle.vdef = vehicle.vdef.duplicate()
	vehicle.vdef["speed"] = 0.0
	world.cam.focus(vehicle.position)
	print("VEHICLE_WORLD_SHOWCASE spawned at ", vehicle.position)


func _stand_models(list: String) -> void:
	# (loaded here, not named: naming the class above main.gd's own scripts
	# changes their load order, and the ground's shader loses its snow)
	var models: GDScript = load("res://scripts/game/vehicles/models/vehicle_models.gd")
	for each: String in list.split(","):
		var parts := each.split(":")
		var model: Variant = models.call(&"build", parts[0], int(parts[5]) if parts.size() > 5 else -1, int(parts[1]))
		var at := Vector3(float(parts[2]), 0, float(parts[3]))
		at.y = world.ground_y(at)
		model.root.position = at
		model.root.rotation.y = deg_to_rad(float(parts[4]))
		world.add_child(model.root)
	print("VEHICLE_WORLD_SHOWCASE stood ", list)
