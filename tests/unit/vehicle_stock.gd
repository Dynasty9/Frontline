extends UnitTest
## Parked cars and hulks are copied from a stock of finished models, by look,
## and the first of a look is built a piece at a time (VehicleModels.Build).
## None of that may change a model: a look must say everything a seed changes,
## a copy must be the model it copies, and a model built in pieces (its distant
## mesh worked out on a worker) must be the model built at once.

const CARS := ["hatchback", "suv", "offroad", "mb4wd", "hatchback_sport"]


func test_stocked_and_piecewise_vehicle_models_are_the_models_built_at_once() -> void:
	# 1. Every seed with the same look builds the same model.
	for kind: String in CARS:
		for is_burnt: bool in [false, true]:
			var seen := {}
			for rng_seed in range(1, 9):
				var look := VehicleModels.look(kind, -1, rng_seed, is_burnt)
				if look == "":
					return fail("%s has no look" % kind)
				var k := VehicleModels.build(kind, -1, rng_seed, is_burnt)
				var sig := signature(k.root)
				k.root.free()
				if seen.has(look) and seen[look] != sig:
					return fail("%s seeds with the look %s build different models" % [kind, look])
				seen[look] = sig
			if not is_burnt and seen.size() < 2:
				return fail("%s's look never changes with its seed" % kind)
	for kind: String in ["tank", "old_tank"]:
		var first := ""
		for rng_seed in [3, 41, 977]:
			var k := VehicleModels.build(kind, -1, rng_seed, true)
			var sig := signature(k.root)
			k.root.free()
			if first != "" and sig != first:
				return fail("burnt-out %s hulks differ by seed" % kind)
			first = sig
	if VehicleModels.look("tank", 0, 3, false) != "" or VehicleModels.look("tank", -1, 3, false) != "":
		return fail("a painted tank has a look: its seed and team mark it")

	# 2. A copy is the model it copies, its moving parts its own.
	for spec: Array in [["mb4wd", 5, false], ["tank", 7, true], ["old_tank", 7, true]]:
		var k := VehicleModels.build(spec[0], -1, spec[1], spec[2])
		var c := k.copy()
		if signature(c.root) != signature(k.root):
			return fail("a copy of %s isn't the same model" % spec[0])
		if k.turret and (c.turret == null or not c.root.is_ancestor_of(c.turret) or signature(c.turret) != signature(k.turret) or c.turret == k.turret):
			return fail("a copy of %s turns the original's turret" % spec[0])
		if c.engine_deck != k.engine_deck:
			return fail("a copy of %s lost its engine deck" % spec[0])
		k.root.free()
		c.root.free()
	var kept := VehicleModels.build("suv", -1, 2)
	VehicleModels.stock("test/look", kept)
	kept.root.free()  # (the stock keeps a copy of its own)
	var s1 := VehicleModels.stocked("test/look")
	var s2 := VehicleModels.stocked("test/look")
	if s1 == null or s1.root == s2.root or signature(s1.root) != signature(s2.root):
		return fail("the stock doesn't hand out copies")
	s1.root.free()
	s2.root.free()
	VehicleModels.clear_stock()

	# 3. Built a piece at a time, a frame apart, it's the model built at once
	# (its parts listed in slices too: VehicleModels.Sliced), a side's battle
	# wreck included.
	var worst := 0
	for spec: Array in [["hatchback", 11, false], ["mb4wd", 12, false], ["tank", 13, true], ["tank", 14, false, 0, true], ["btr", 15, false, 1, true]]:
		var team: int = spec[3] if spec.size() > 3 else -1
		var is_wreck: bool = spec[4] if spec.size() > 4 else false
		DistantMeshes._baked.clear()  # (each distant mesh made afresh: on the worker, then at once)
		var b := VehicleModels.start(spec[0], team, spec[1], spec[2], is_wreck)
		var frames := 0
		while true:
			var t := Time.get_ticks_usec()
			var finished := b.step(2000)
			worst = maxi(worst, Time.get_ticks_usec() - t)
			if finished:
				break
			frames += 1
			if frames > 20000:
				return fail("a piecewise %s never finishes" % spec[0])
			await get_tree().process_frame
		DistantMeshes._baked.clear()
		var whole := VehicleModels.build(spec[0], team, spec[1], spec[2], is_wreck)
		if signature(b.k.root) != signature(whole.root):
			return fail("%s built in pieces isn't the model built at once" % spec[0])
		b.k.root.free()
		whole.root.free()

	# 4. Begun in slices and then wanted at once (VehicleModels.finish_spares
	# as a battle starts): the slice's thread finishes it, and it's the model
	# built at once, not its parts listed twice over.
	DistantMeshes._baked.clear()
	var half := VehicleModels.start("tank", -1, 16, false)
	if half.step(300):
		return fail("a tank's parts listed in 0.3 ms: the test needs a slower start")
	half.step(-1)
	DistantMeshes._baked.clear()
	var at_once := VehicleModels.build("tank", -1, 16, false)
	if signature(half.k.root) != signature(at_once.root):
		return fail("a tank begun in slices and finished at once isn't the model built at once")
	half.k.root.free()
	at_once.root.free()
	VehicleModels.clear_stock()  # (the models it kept along the way)


## In a battle a tank's model is built in slices on a thread of its own, where
## the native library may not be touched: its tracks turn to it (TrackPose)
## only once they roll, on the main thread.
func test_a_tank_built_in_slices_rolls_its_tracks() -> void:
	if not SlicedBuild.allowed():
		return  # (the renderer on the main thread: no slicing; unit-sliced.test.mjs runs this)
	var b := VehicleModels.start("tank", 0, 3)
	for i in 3000:
		if b.step(4000):
			break
		await get_tree().process_frame
	if not b.done:
		return fail("the tank was never finished")
	add_child(b.k.root)
	for belt: Variant in b.k.belts:
		check(belt._native == null, "nothing native is made as the model is built")
		belt.advance(0.3, func(_p: Vector3) -> float: return 0.0)
		check(belt._native != null, "a belt is laid natively once it rolls")
	b.k.root.free()


## Everything about a model that draws: its nodes in order, where they are,
## their meshes' data, materials, shadows, distances and instance values.
func signature(n: Node) -> String:
	var out := PackedStringArray()
	_sign(n, out)
	return "\n".join(out)


func _sign(n: Node, out: PackedStringArray) -> void:
	var line := n.get_class()
	if n is Node3D:
		line += " %s %s" % [var_to_str((n as Node3D).transform), (n as Node3D).visible]
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		line += " shadow=%d range=%s-%s over=%s overlay=%s" % [gi.cast_shadow, gi.visibility_range_begin, gi.visibility_range_end, _mat(gi.material_override), _mat(gi.material_overlay)]
		for p: Dictionary in gi.get_property_list():
			if String(p.name).begins_with("instance_shader_parameters/"):
				line += " %s=%s" % [p.name, var_to_str(gi.get(p.name))]
		line += " meta=%s" % var_to_str(gi.get_meta(&"inst_vals", {}))
		line += " proxy=%s" % gi.has_meta(&"shadow_proxy")
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mesh := (n as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			line += " [%d %s %s]" % [si, hash(var_to_bytes(mesh.surface_get_arrays(si))), _mat(mesh.surface_get_material(si))]
			var lods = RenderingServer.mesh_get_surface(mesh.get_rid(), si).get("lods", [])
			line += " lods=%d" % hash(var_to_bytes(lods))
	out.append(line)
	for c in n.get_children():
		_sign(c, out)


func _mat(m: Material) -> String:
	return "-" if m == null else str(m.get_instance_id())


func fail(message: String) -> void:
	push_error(message)
	print("VEHICLE_STOCK failed: ", message)


## How many of a model's turret meshes have yet to be measured for laying the
## turret on the ground (WreckModel.corners_of).
func unmeasured(k: VehicleModels) -> int:
	var meshes := {}
	for mi: MeshInstance3D in k.turret.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and not mi.has_meta(&"shadow_proxy") and not mi.mesh.has_meta(&"corners"):
			meshes[mi.mesh] = true
	return meshes.size()


## A hulk's turret is measured as its look goes into the stock, not in the
## frame the first copy with its turret blown off comes into view.
func test_a_stocked_hulk_has_its_turret_measured() -> void:
	VehicleModels.clear_stock()
	var k := VehicleModels.build("old_tank", -1, 7, true, true)
	check(unmeasured(k) > 0, "a new hulk's turret isn't measured")
	VehicleModels.stock("test/hulk", k)
	var copy := VehicleModels.stocked("test/hulk")
	check(unmeasured(copy) == 0, "a copy's turret is measured already")
	copy.root.free()
	k.root.free()
	VehicleModels.clear_stock()


class Hulk extends Structure:
	var unmeasured_at := -1
	var count: Callable

	func _vehicle_ready(k: VehicleModels) -> void:
		unmeasured_at = count.call(k)
		k.root.free()


## A battle's wreck gets its model once its turret is measured, a mesh a
## frame, if the turret was blown off; one that kept its turret needn't wait.
func test_a_wreck_s_turret_is_measured_before_the_wreck_is_shown() -> void:
	for blown: bool in [true, false]:
		var w := World.new()
		var view := StructureView.new()
		view.world = w
		w.add_child(view)
		var hulk := Hulk.new()
		hulk.world = w
		hulk.count = unmeasured
		hulk.turret_off = blown
		hulk.model = Node3D.new()
		hulk.add_child(hulk.model)
		w.add_child(hulk)
		view.build_vehicle(hulk, "slammer", 0, 5, false, "#5", true)
		var build: VehicleModels.Build = view._vehicle_jobs[0][1]
		build.step(-1)
		var waiting := unmeasured(build.k)
		check(waiting > 0, "the turret has meshes to measure")
		var frames := 0
		while not view._vehicle_jobs.is_empty() and frames < 100:
			view._build_vehicles()
			frames += 1
		check(frames == (waiting + 1 if blown else 1), "a mesh a frame, and only for a turret blown off (%d frames, %d meshes, blown %s)" % [frames, waiting, blown])
		check(hulk.unmeasured_at == (0 if blown else waiting), "the wreck has its model with its turret measured")
		w.free()
