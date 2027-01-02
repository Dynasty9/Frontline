class_name SceneryModels
extends RefCounted
## The models of the scenery that stands about a map (Structure): low garden
## walls and compound walls, floors, rubble heaps, parked cars, stone fords.
## (view) The ford's stones: broken quarry stone packed across the bed and up
## the aprons, their tops graded level just clear of the water, a ragged edge
## of bigger ones up- and downstream holding the rest in place. The same stone as
## the banks' rip rap, darkened where the river wets it.
static func stone_ford(job: StructureModelJob) -> void:
	var st := job.st
	var atmo: Atmosphere = st.world.atmo if st.world != null else null
	# (the banks' material stands each stone on the ground as it is now; where
	# there is none the transform says how high the ground was)
	var bank: ShaderMaterial = atmo.riprap_view.material if atmo != null and atmo.riprap_view != null else null
	var laid := ford_stones(st, job.rng, bank != null)
	for m in RipRapView.SHAPES:
		var xfs: Array[Transform3D] = laid[0][m]
		var cols: Array[Color] = laid[1][m]
		if xfs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bank == null
		mm.use_custom_data = bank != null
		mm.mesh = RipRapView.stone(m)
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			if bank != null:
				mm.set_instance_custom_data(i, cols[i])
			else:
				# (against the picture's own middling colour: RipRapView's shader)
				mm.set_instance_color(i, Color(cols[i].r / 0.339, cols[i].g / 0.313, cols[i].b / 0.269).linear_to_srgb())
		# (the shader moves the stones up or down with the ground)
		var bounds := Structure.bounds_of(mm.mesh, xfs).grow(0.3)
		bounds.position.y -= 4.0
		bounds.size.y += 8.0
		mm.custom_aabb = bounds
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if bank != null:
			mi.material_override = bank
		else:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.albedo_texture = Pictures.of("res://assets/scans/stones_color.jpg")
			mat.roughness = 0.95
			mi.material_override = mat
		# (a hand's breadth of stone: lost in the river's own colour from a few
		# hundred metres, and casting nothing worth a shadow)
		mi.visibility_range_end = 300.0
		mi.visibility_range_end_margin = 30.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		st.model.add_child(mi)


const CROWN := 0.08  # how far a ford's stones stand out of the ground they're bedded in (m)
const TOP := 0.48  # how high above its middle a stone's top is, for its size (Res.alpine_stone)


## Where a ford's stones lie, in its own space: [their transforms, their
## colours], each by shape of stone. With `over_ground` a transform's height is
## above the ground (as RipRapView's shader wants it), else as the world has it.
static func ford_stones(st: Structure, rng: RandomNumberGenerator, over_ground: bool) -> Array:
	var xfs: Array = []
	var cols: Array = []
	for m in RipRapView.SHAPES:
		var none: Array[Transform3D] = []
		var plain: Array[Color] = []
		xfs.append(none)
		cols.append(plain)
	var hx := st.size.x * 0.5
	var hz := st.size.z * 0.5
	var b := Basis(Vector3.UP, st.yaw)
	var tm: TerrainMap = st.world.terrain if st.world != null else null
	var z := -hz
	while z <= hz:
		var x := -hx
		while x <= hx:
			var edge := absf(x) > hx - 0.6
			var s := rng.randf_range(0.42, 0.58) * (1.3 if edge else 1.0)
			var size := Vector3(s * rng.randf_range(0.9, 1.15), s * (rng.randf_range(0.8, 1.0) if edge else rng.randf_range(0.52, 0.66)), s * rng.randf_range(0.8, 1.1))
			var lp := Vector3(x + rng.randf_range(-0.16, 0.16), 0.0, z + rng.randf_range(-0.16, 0.16))
			var wp := st.position + b * lp
			var gy: float = tm.deform_at(wp) if tm != null else st.position.y
			# (bedded in the ground, the river's bed built up under them where
			# they cross it (StructureBridges.raise_ford), and only their crowns
			# showing: a wheel or a boot stands on the stone, not in it)
			var lift := CROWN - size.y * TOP * (0.7 if edge else 0.85)
			var orient := Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14))) * Basis.from_scale(size)
			var m := rng.randi() % RipRapView.SHAPES
			(xfs[m] as Array[Transform3D]).append(Transform3D(orient, Vector3(lp.x, lift - st.position.y + (0.0 if over_ground else gy), lp.z)))
			var col := RipRapView.PALETTE[rng.randi() % RipRapView.PALETTE.size()] * rng.randf_range(0.85, 1.18)
			(cols[m] as Array[Color]).append(Color(col.r, col.g, col.b, rng.randf()))
			x += 0.55
		z += 0.55
	return [xfs, cols]


## A compound wall: cast in panels, capped, wire along the top.
static func tall_wall(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	if PeriodDress.on != "":
		BuildingCoastTown.yard_wall(st._kit(rng), st.parts[0].s, rng)
		return
	# a compound wall: cast in panels, capped, wire along the top
	var p: Dictionary = st.parts[0]
	var tk := st._kit(rng)
	var top := BuildingWalls.coping(tk, p.s.x, p.s.z, p.s.y, "concrete", p.color)
	for sd: float in [-1.0, 1.0]:
		BuildingWalls.joints(tk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, p.s.y, 2.0, p.color)
	# new bright wire on some compounds, rusted brown on the older ones
	BuildingWire.topping(tk, p.s.x, top, 1.0, 3, "clean" if rng.randf() < 0.5 else "rust")


## A heap of broken masonry where a house's wall came down.
static func rubble(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	# a heap of broken masonry over the boxes it covers with: where a
	# house's wall came down (its colour index one up in size.y, see
	# _rubble_of), what that wall was built of
	var made := ""
	var brick := Color(0.5, 0.29, 0.22)
	var face: Variant = null
	if st.size.y >= 1.0:
		var hci := int(st.size.y) - 1
		var hmat := BuildingMaterials.house(hci)
		var hcol := BuildingMaterials.house_color(hci, Structure.HOUSE_COLORS[hci % Structure.HOUSE_COLORS.size()])
		made = BuildingMaterials.value(hmat, "finish", "")
		brick = MaterialPresets.COMMON_BRICK if made == "render" else hcol
		face = hcol if made == "render" else (null as Variant)
	BuildingWeathering.heap(st._kit(rng), st.size.x, maxf(1.0, st.size.z), rng, made, brick, face)


## A parked car (or a farm's tractor), burnt out from variant 6 on.
static func car(job: StructureModelJob) -> void:
	var st := job.st
	# parked cars: the island's own (hatchbacks, SUVs, pickups, 4x4s)
	# (variant 5: a farm's tractor, parked in its yard; 6 on, burnt out)
	var civ_key: String = "tractor" if st.variant % 6 == 5 else ["hatchback", "suv", "offroad", "mb4wd", "hatchback_sport"][st._car_kind()]
	if civ_key in VmCiv.KEYS:
		st._vehicle_model(civ_key, -1, st.eid, st.variant >= 6)
	else:
		var ck := VehicleModels.build_car(st._car_kind(), st.parts[0].color, st.variant >= 6)
		st.model.add_child(ck.root)


## A low wall's model (_build_model).
static func low_wall(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var p: Dictionary = st.parts[0]
	if st.variant % 3 == 1:
		# a hedge: one continuous mass of overlapping leaf lumps, a little
		# uneven along the top, the odd shoot sticking up
		var n := maxi(3, int(st.size.x / 0.45))
		var hc := Res.vary(p.color, 0.06, rng)
		for i in n:
			var x := (float(i) + 0.5) / n * st.size.x - st.size.x * 0.5
			var r := rng.randf_range(0.5, 0.6)
			# (drawn in this order: the colour, then where it sits)
			var lmesh := Res.sphere(0.55, 8)
			var lmat := Res.mat(Res.vary(hc, 0.05, rng))
			st._skinned(lmesh, lmat, Vector3(x, 0.6 + rng.randf_range(-0.04, 0.07), rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1.15, 1.12, 0.84) * (r / 0.55), true)
			if rng.randf() < 0.18:
				var smesh := Res.sphere(0.3, 6)
				var smat := Res.mat(Res.vary(hc, 0.05, rng).lightened(0.06))
				st._skinned(smesh, smat, Vector3(x, 1.2, rng.randf_range(-0.15, 0.15)), Vector3.ZERO, Vector3(0.8, 1.3, 0.8), true)
	else:
		# a garden wall of field stone finished with stones on edge, or
		# of brick on a darker base course under a brick-on-edge coping
		st._bx(p.p, p.s, p.color)
		var lk := st._kit(rng)
		var lm := "brick" if st.variant % 3 == 2 else "fieldstone"
		BuildingWalls.coping(lk, p.s.x, p.s.z, p.s.y, lm, p.color)
		var wear := RandomNumberGenerator.new()
		wear.seed = rng.seed ^ 0x77ea7e12
		if wear.randf() < 0.5:
			for sd: float in [-1.0, 1.0]:
				BuildingWeathering.weeds(lk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, [], wear, 0.06)
		if lm == "brick":
			for sd: float in [-1.0, 1.0]:
				BuildingWalls.plinth(lk.at_point(Vector3(0, 0, sd * p.s.z * 0.5), Vector3(0, 0.0 if sd > 0.0 else PI, 0)), p.s.x, 0.22, lm, p.color)


## A floor slab's model (_build_model).
static func floor_slab(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	# a rug in most houses' main room, lying flat
	# (a ruin's charred, under what fell on it)
	if st.size.x > 3.0 and st.size.z > 3.0 and rng.randf() < 0.65 and st.variant != 2 and st.variant != 3:
		var fabric: Color = BuildingFurnishings.FABRICS[rng.randi() % BuildingFurnishings.FABRICS.size()]
		BuildingFurnishings.rug(st._kit(rng), Vector3(rng.randf_range(-0.6, 0.6), 0.06, rng.randf_range(-0.5, 0.5)),
			Vector2(minf(st.size.x * 0.4, 3.0), minf(st.size.z * 0.4, 2.2)), fabric.lerp(Color(0.1, 0.09, 0.08), 0.72) if st.variant == 1 else fabric)
	# a ruin: its roof burned and fell in on the floor
	if st.variant == 1 and st.size.x > 3.0 and st.size.z > 3.0:
		BuildingWeathering.ruin(st._kit(rng), st.size, 0.06, rng)
	# a barn: straw over its floor
	if st.variant == 2:
		BuildingWeathering.straw(st._kit(rng), st.size, 0.06, rng)
	# a church: flagstones, pews, the altar
	if st.variant == 3:
		ChurchModel.nave_floor(st, rng)
	# a lived-in room big enough for it: the table and its chairs (a
	# stream of its own, so the rug lies where it did)
	var home := RandomNumberGenerator.new()
	home.seed = rng.seed ^ 0x7ab1e5
	if st.variant == 0 and st.size.x > 4.5 and st.size.z > 4.5 and home.randf() < 0.75:
		BuildingInteriors.table(st._kit(home), st.size, BuildingInteriors.WOODS[home.randi() % BuildingInteriors.WOODS.size()], home)
	# a shop's: its shelving, its counter, its stock
	if st.variant == 3:
		BuildingInteriors.shop(st._kit(home), st.size, home, st.entry)
	# a barn's: the hay, the stalls, the cart, the bench (clear of the
	# wall its door is in)
	if st.variant == 2:
		BuildingFarm.barn(st._kit(home), st.size, st.entry, home)


## Stores stacked as they came off the lorry: framed crates and ammunition
## boxes, each load on its pallet, inside the boxes the parts give for cover.
static func crates(job: StructureModelJob) -> void:
	BuildingCargo.stack(job.st._kit(job.rng), job.st.variant, job.rng)
