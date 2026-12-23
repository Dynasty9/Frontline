class_name ModelBench
extends RefCounted
## FL_MODEL_BENCH=N (env): once a player's view has loaded the battle, builds the
## models of up to N of each kind of scenery again (the first N of the kind by
## entity number), times each build, and checks that the way it was built
## before a speed-up (old_way) makes the very same meshes: the two ways take
## turns, FL_MODEL_BENCH_ROUNDS times (default 4), in the one process, so the
## comparison is fair on a busy machine, and every build of a piece must hash
## the same.
##   MODELBENCH house_wall n=150 old=6.02 ms new=3.10 ms (-48%) same
## FL_MODEL_BENCH_LOOP=S: then over and over for S seconds (for a profiler).

const KINDS: Array[String] = ["house_wall", "roof", "floor", "low_wall", "rubble", "car", "wreck", "depot", "tree", "church", "fob"]

## Build as before the speed-ups being measured (a builder that has a faster
## way checks this).
static var old_way := false


static func run(world: Node) -> void:
	var n := int(OS.get_environment("FL_MODEL_BENCH"))
	if n <= 0:
		return
	var picked := _pick(world, n)
	StructureModelShare.shared.clear()  # (the shared models made again, their meshes noted as the bench builds them)
	var rounds := maxi(1, int(OS.get_environment("FL_MODEL_BENCH_ROUNDS")) if OS.has_environment("FL_MODEL_BENCH_ROUNDS") else 4)
	var total_old := 0
	var total_new := 0
	for kind: String in KINDS:
		var list: Array = picked.get(kind, [])
		if list.is_empty():
			continue
		var us_old := 0
		var us_new := 0
		var hashes := {}
		var lines := {}
		var same := true
		for r in rounds * 2:
			old_way = r % 2 == 0
			for st: Structure in list:
				var t0 := Time.get_ticks_usec()
				var was: Array[String] = []
				if lines.has(st.eid):
					was.assign(lines[st.eid])
				var h := _rebuild(st)
				lines[st.eid] = tree_lines(st.model)
				if hashes.has(st.eid) and hashes[st.eid] != h and same:
					var now: Array[String] = lines[st.eid]
					for ln: String in was:
						if not ln in now:
							print("MODELBENCH   was: " + ln)
					for ln: String in now:
						if not ln in was:
							print("MODELBENCH   now: " + ln)
				if old_way:
					us_old += Time.get_ticks_usec() - t0
				else:
					us_new += Time.get_ticks_usec() - t0
				if hashes.has(st.eid) and hashes[st.eid] != h:
					if same:
						print("MODELBENCH differs: %s eid=%d (%s)" % [kind, st.eid, "old" if old_way else "new"])
					same = false
				hashes[st.eid] = h
		old_way = false
		total_old += us_old
		total_new += us_new
		var old_ms := us_old / 1000.0 / rounds / list.size()
		var new_ms := us_new / 1000.0 / rounds / list.size()
		print("MODELBENCH %-10s n=%d old=%.2f ms new=%.2f ms (%+.0f%%) %s" % [kind, list.size(), old_ms, new_ms, (new_ms / maxf(old_ms, 0.0001) - 1.0) * 100.0, "same" if same else "DIFFERENT"])
	print("MODELBENCH all old=%.1f ms new=%.1f ms a round" % [total_old / 1000.0 / rounds, total_new / 1000.0 / rounds])
	var until := Time.get_ticks_msec() + int(OS.get_environment("FL_MODEL_BENCH_LOOP")) * 1000
	while Time.get_ticks_msec() < until:
		await world.get_tree().process_frame
		for kind: String in picked:
			for st: Structure in (picked[kind] as Array).slice(0, maxi(1, n / 10)):
				_rebuild(st)


## The first `n` pieces of each kind, by entity number (the same in any run of a seed).
static func _pick(world: Node, n: int) -> Dictionary:
	var picked := {}
	var ids: Array = world.entities.keys()
	ids.sort()
	for id: int in ids:
		var st := world.entities[id] as Structure
		if st == null or st.gone or not st.skind in KINDS:
			continue
		var list: Array = picked.get(st.skind, [])
		if list.size() < n:
			list.append(st)
			picked[st.skind] = list
	return picked


## Builds a piece's model again and returns its hash (the new model stays:
## the build keeps hold of some of its pieces). The time includes the hash,
## a small share next to the build, the same for both ways.
static func _rebuild(st: Structure) -> int:
	var old := st.model
	if old != null:
		st.remove_child(old)
	st.model = null
	Mats.bench = true
	st._build_model()
	Mats.bench = false
	if old != null:
		old.queue_free()
	return tree_hash(st.model)


## Every mesh under `root`: where it is, its arrays and its materials' looks.
static func tree_hash(root: Node) -> int:
	return hash(tree_lines(root))


## The same, a line a node (to show where two builds differ).
static func tree_lines(root: Node) -> Array[String]:
	var out: Array[String] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		var h := 0
		if node is Node3D:
			h = hash([h, (node as Node3D).transform, (node as Node3D).visible, node.get_meta(&"inst_own", {})])
		if node is GeometryInstance3D:
			var gi := node as GeometryInstance3D
			h = hash([h, gi.cast_shadow, gi.visibility_range_begin, gi.visibility_range_end, _mat_hash(gi.material_override)])
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			var mm := (node as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			h = hash([h, mm.instance_count, mm.buffer])
		if mesh != null:
			if mesh.has_meta(&"bench_h"):
				h = hash([h, int(mesh.get_meta(&"bench_h"))])
			elif mesh is PrimitiveMesh:
				h = hash([h, (mesh as PrimitiveMesh).get_mesh_arrays()])
			else:
				h = hash([h, mesh.get_surface_count(), mesh.get_aabb()])
			for si in mesh.get_surface_count():
				h = hash([h, _mat_hash(mesh.surface_get_material(si))])
		out.append("%s %s %d" % [_place(root, node), node.get_class(), h])
	return out


## Where a node is under root, by its place among its parent's children at
## each step (a copy's nodes don't keep the engine's made-up names).
static func _place(root: Node, node: Node) -> String:
	var out := ""
	while node != root:
		out = "/%d%s" % [node.get_index(), out]
		node = node.get_parent()
	return "." + out


## A material by what it looks like (the same material, or an equal one).
static func _mat_hash(m: Material) -> int:
	if m == null:
		return 0
	if m is StandardMaterial3D:
		var sm := m as StandardMaterial3D
		return hash([sm.albedo_color, sm.albedo_texture.get_instance_id() if sm.albedo_texture else 0, sm.roughness, sm.metallic, sm.vertex_color_use_as_albedo, sm.transparency, sm.cull_mode])
	if m is ShaderMaterial:
		var shm := m as ShaderMaterial
		if shm.shader == null:
			return 1
		var params := []
		for p: Dictionary in shm.shader.get_shader_uniform_list():
			var v: Variant = shm.get_shader_parameter(String(p.name))
			params.append(v.get_instance_id() if v is Object else v)
		return hash([shm.shader.get_instance_id(), params])
	return m.get_instance_id()
