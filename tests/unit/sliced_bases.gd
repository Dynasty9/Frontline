extends UnitTest
## A side's base buildings (a barracks, a factory, a field hospital...) go up
## during a battle, so their models are built a slice of time a frame, as the
## scenery's are (Structure.can_slice_model), and come out the same as they do
## built at once. These run with Godot's render thread on (SLICED, lib/unit.mjs).


func _base(kind: String) -> Structure:
	var st := Structure.new()
	st.skind = kind
	st.team = 0
	st.eid = 41
	var s: Vector2 = Defs.BUILDINGS[kind].size
	st.size = Vector3(s.x, 3.0, s.y)
	st.foot = Vector2(st.size.x * 0.5, st.size.z * 0.5)
	st._define_parts()
	return st


## Every mesh under `n`, in order: where it stands and a hash of what it's made of.
func _meshes(n: Node, xf := Transform3D.IDENTITY) -> Array:
	var out := []
	for c in n.get_children():
		var at := xf
		if c is Node3D:
			at = xf * (c as Node3D).transform
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			var mi := c as MeshInstance3D
			out.append([at, mi.cast_shadow, mi.mesh.get_surface_count(), mi.mesh.get_aabb(), int(mi.mesh.get_meta(&"bench_h", 0)), mi.material_override])
		out.append_array(_meshes(c, at))
	return out


func test_base_buildings_are_built_in_slices_and_come_out_the_same() -> void:
	if not SlicedBuild.allowed():
		return  # (the renderer on the main thread: no slicing; unit-sliced.test.mjs runs this)
	var was := Mats.bench
	Mats.bench = true
	for kind: String in Structure.BASE_WORKS:
		var whole := _base(kind)
		whole._build_model()
		var st := _base(kind)
		check(st.can_slice_model(), "a side's %s can be built in slices" % kind)
		var slices := 1
		while not st.build_model_step(500):
			check(st.model == null, "%s: the frame sees no half-made model" % kind)
			slices += 1
		check(st.model != null and st.model.get_parent() == st, "%s: its model is in place once it's whole" % kind)
		check(slices > 1, "%s: built over more than one frame" % kind)
		eq(_meshes(st.model), _meshes(whole.model), "%s: the same meshes as built at once" % kind)
		whole.free()
		st.free()
	Mats.bench = was


func test_a_building_captured_while_its_model_is_built_flies_the_new_flag() -> void:
	if not SlicedBuild.allowed():
		return
	var world := World.new()
	world.has_view = true
	var st := _base("barracks")
	st.world = world
	check(not st.build_model_step(500), "the model is still under way")
	st.apply_props({"team": 1})
	while not st.build_model_step(500):
		pass
	eq((st._flag.material_override as StandardMaterial3D).albedo_color, Res.mat(st._flag_color(), 0.8).albedo_color, "the flag's colour is its new owner's")
	st.free()
	world.free()


func test_the_host_leaves_a_base_put_up_in_battle_to_be_built_in_slices() -> void:
	if not SlicedBuild.allowed():
		return
	var world := World.new()
	world.has_view = true
	var st := _base("barracks")
	st.world = world
	st.srv = true
	world.loaded = false
	check(not st._sliced_on_host(), "while the map is made, the host builds it at once")
	world.loaded = true
	check(st._sliced_on_host(), "once the battle is on, the host builds a side's barracks in slices too")
	st.team = -1
	check(not st._sliced_on_host(), "not a piece of nobody's")
	st.team = 0
	st.skind = StructureKind.MG_NEST
	check(not st._sliced_on_host(), "not a work whose parts move each frame")
	st.free()
	world.free()
