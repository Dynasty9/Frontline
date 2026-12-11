class_name LandmarkModels
extends RefCounted
## The models of the landmarks a map is read by (Structure): the clock tower,
## the water tower, the radar mast and the ladders up onto flat roofs.
static func radar(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	# (the antenna turns on its pedestal: a piece of its own, see _view_process)
	st._spin = Node3D.new()
	st._spin.name = "Spin"
	st._spin.position = Vector3(0, Vantage.RADAR_DECK + Vantage.RADAR_HUT.y + 0.58, 0)
	st._spin.rotation.y = rng.randf() * TAU
	st.model.add_child(st._spin)
	BuildingLandmarks.radar_mast(st._kit(rng), BuildingKit.nodes(st._spin, rng), rng)


## A clock tower (variant: its masonry, brick or stone, and the tint of it).
static func clocktower(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var brick := st.variant % 2 == 0
	var wall: Color = Color(0.56, 0.33, 0.25) if brick else BuildingMaterials.house_color(st.variant, ChurchModel.DRESS)
	BuildingLandmarks.clock_tower(st._kit(rng), Res.vary(wall, 0.04, rng), brick, rng)


## A water tower on its legs.
static func water_tower(job: StructureModelJob) -> void:
	BuildingLandmarks.water_tower(job.st._kit(job.rng), job.rng)


## A ladder up the back wall (+z) from the ground to over the parapet.
static func roof_ladder(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var lk := st._kit(rng).at_point(Vector3(Vantage.roof_ladder_x(st), 0, st.size.z * 0.5 + 0.2))
	BuildingRailing.wall_ladder(lk, st.size.y + 0.2, 0.75, rng)
