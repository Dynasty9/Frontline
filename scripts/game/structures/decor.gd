class_name Decor
extends Node3D
## Street furniture and set dressing (world.decor), built on each client from
## the list the server generated: sidewalks and curbs, street lights, utility
## poles and their sagging wires, benches, bins, hydrants, signs, a bus stop,
## the square's fountain or statue and market stalls, playground kit, fences,
## vegetable patches, washing lines, hay bales, a water tower, what a farm
## keeps round its yard (troughs, ploughs and harrows, churn stands, hen
## houses, barrows), and the litter of a front line (BuildingFront).
##
## Parts are baked into merged meshes per 32 m chunk (so they still cull), the
## wires are drawn as lines and the lamp lenses glow; at dusk and at night the
## street lights cast real light.

const CHUNK := 32.0
const PAINT := [Color(0.78, 0.2, 0.14), Color(0.2, 0.42, 0.75), Color(0.92, 0.72, 0.18), Color(0.25, 0.6, 0.3), Color(0.85, 0.42, 0.12)]
const CANVAS := [Color(0.62, 0.2, 0.16), Color(0.2, 0.36, 0.55), Color(0.28, 0.46, 0.3), Color(0.8, 0.7, 0.42), Color(0.36, 0.34, 0.3)]
## What a blast or a vehicle can knock down, with the box it falls as
## (size, and how heavy it is).
const BREAKABLE := {
	"lamp": [Vector3(0.35, 6.3, 0.35), 160.0], "lamp_deco": [Vector3(0.4, 4.8, 0.4), 120.0],
	"pole": [Vector3(0.35, 8.4, 0.35), 400.0], "sign_stop": [Vector3(0.8, 2.4, 0.15), 25.0],
	"sign_town": [Vector3(2.0, 2.3, 0.15), 40.0], "bench": [Vector3(1.9, 0.9, 0.6), 60.0],
	"bin": [Vector3(0.5, 0.9, 0.5), 20.0], "hydrant": [Vector3(0.35, 0.7, 0.35), 90.0],
	"mailbox": [Vector3(0.3, 1.25, 0.45), 15.0], "bus_stop": [Vector3(3.3, 2.4, 1.6), 300.0],
	"bins": [Vector3(1.3, 1.0, 0.75), 25.0], "pots": [Vector3(1.2, 0.5, 0.45), 15.0],
	"bike": [Vector3(0.5, 1.0, 1.7), 15.0], "garden_set": [Vector3(1.7, 1.0, 1.7), 30.0], "kennel": [Vector3(0.75, 0.85, 0.95), 40.0],
	"wares": [Vector3(1.6, 1.0, 1.0), 30.0], "graves": [Vector3(3.6, 1.1, 0.5), 120.0], "shed": [Vector3(2.4, 2.3, 1.9), 120.0], "trampoline": [Vector3(3.3, 0.9, 3.3), 40.0],
	"planter": [Vector3(1.2, 1.1, 1.2), 400.0], "bollard": [Vector3(0.22, 1.05, 0.22), 60.0],
	"stall": [Vector3(2.6, 2.3, 1.5), 80.0], "fence": [Vector3(2.0, 1.1, 0.15), 40.0],
	"clothesline": [Vector3(4.0, 1.9, 0.9), 20.0], "flagpole": [Vector3(0.2, 8.0, 0.2), 60.0],
	"transformer": [Vector3(1.2, 1.45, 0.7), 400.0], "hay": [Vector3(2.7, 1.3, 1.3), 200.0],
	"swing": [Vector3(3.5, 2.5, 1.6), 150.0], "slide": [Vector3(3.2, 1.9, 0.8), 120.0],
	"climber": [Vector3(2.0, 1.9, 2.0), 120.0], "seesaw": [Vector3(3.4, 0.7, 0.4), 60.0],
	"roundabout": [Vector3(2.2, 1.0, 2.2), 150.0], "statue": [Vector3(1.8, 4.5, 1.8), 2000.0],
	"spring_rider": [Vector3(1.1, 1.1, 0.35), 40.0],
	"traffic_light": [Vector3(0.5, 3.4, 0.5), 120.0], "phone_box": [Vector3(1.0, 2.6, 1.0), 300.0],
	"post_box": [Vector3(0.55, 1.4, 0.55), 200.0], "ad_column": [Vector3(1.4, 2.9, 1.4), 600.0],
	"hoarding": [Vector3(5.0, 3.8, 0.6), 150.0], "street_name": [Vector3(0.9, 2.6, 0.9), 20.0],
	"trough": [Vector3(2.0, 0.75, 0.62), 150.0], "plough": [Vector3(2.5, 1.2, 1.2), 300.0],
	"harrow": [Vector3(2.4, 0.3, 1.6), 200.0], "churn_stand": [Vector3(2.5, 1.7, 1.0), 80.0],
	"hen_house": [Vector3(3.6, 1.6, 3.0), 40.0], "barrow": [Vector3(0.7, 0.7, 1.5), 20.0],
	"sign_park": [Vector3(0.5, 2.6, 0.15), 25.0], "pay_station": [Vector3(0.5, 1.75, 0.4), 120.0],
	"fuel_island": [Vector3(5.2, 2.2, 1.2), 600.0], "fuel_pylon": [Vector3(1.8, 6.5, 0.5), 500.0],
	"fuel_kit": [Vector3(1.6, 1.6, 0.8), 60.0],
}

var world: Variant
var _entries: Array = []  # [kind, pos, yaw, extra, chunk key, broken]
var _chunks := {}  # key -> Node3D
var _chunk_items := {}  # key -> [entry index]
var _hash := {}  # 8 m cell -> [entry index] of breakable pieces
var _dirty := {}  # chunks to rebuild
var _wire_items: Array = []  # [a pole pos, b pole pos (or a house), kind, args]
var _wire_mi: MeshInstance3D
var _wires := PackedVector3Array()  # line pairs
var _fine_bake: Mats.Bake
var _glow: SurfaceTool  # the chunk being built
var _glow_n := 0
var _lights: Array = []
var _chunk_lights := {}  # key -> [positions]
var _veh_t := 0.0
var _vpos := {}  # vehicle -> where it was at the last check
var rng := RandomNumberGenerator.new()


## The seed of the `i`th piece's look (its generator is reseeded with it before
## the piece is built, every time it is), so a piece looks the same every
## rebuild, and a view can tell what a piece will look like.
static func piece_seed(i: int) -> int:
	return 90210 + i * 7919


## lazy: a joining player's (whose loading screen waits on it): only what the
## camera sees is built before the battle is shown, the rest of the map's over
## the frames after it (see _build_some). A host builds it all at once, as
## part of laying out its map.
func build(w: Variant, entries: Array, lazy := false) -> void:
	world = w
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(1.0, 0.92, 0.75)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.82, 0.55)
	for i in entries.size():
		var e: Array = entries[i]
		var kind: String = e[0]
		var pos: Vector3 = e[1]
		var key := Vector2i(floori(pos.x / CHUNK), floori(pos.z / CHUNK))
		_entries.append([kind, pos, float(e[2]), e[3], key, false])
		match kind:
			"wire":
				_wire_items.append([pos, (e[3] as Array)[0], "wire", [pos, float(e[2]), e[3]]])
				continue
			"drop":
				_wire_items.append([pos - Vector3(0, 7.0, 0), e[3], "drop", [pos, e[3]]])
				continue
		if not _chunk_items.has(key):
			_chunk_items[key] = []
		_chunk_items[key].append(i)
		_chunk_lo[key] = (_chunk_lo[key] as Vector3).min(pos) if _chunk_lo.has(key) else pos
		_chunk_hi[key] = (_chunk_hi[key] as Vector3).max(pos) if _chunk_hi.has(key) else pos
		if BREAKABLE.has(kind):
			var hk := Vector2i(floori(pos.x / 8.0), floori(pos.z / 8.0))
			if not _hash.has(hk):
				_hash[hk] = []
			_hash[hk].append(i)
	var t0 := Time.get_ticks_usec()
	for key: Vector2i in _chunk_items:
		if lazy:
			_todo[key] = true
		else:
			_build_chunk(key)
	if OS.has_environment("FL_DEBUG_DECOR"):
		print("DECOR built in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	_build_wires()
	_apply_mood()
	if OS.has_environment("FL_DEBUG_FENCES"):
		# where to find a few bays of each kind of fence (and gates), to frame them
		var seen := {}
		for e: Variant in _entries:
			if e[0] == "fence" and e[3] is Vector3:
				var c := int((e[3] as Vector3).z)
				var key := "%d%s" % [BuildingFences.style_of(c), "g" if c & BuildingFences.GATE else ""]
				seen[key] = seen.get(key, 0) + 1
				if seen[key] <= 3:
					print("FENCE %s at %s yaw %.2f" % [key, str((e[1] as Vector3).round()), float(e[2])])
		var steep: Array = []
		for e: Variant in _entries:
			if e[0] == "fence" and e[3] is Vector3:
				var ax := Basis(Vector3.UP, float(e[2])).x * (e[3] as Vector3).x * 0.5
				var rise := absf(world.terrain.landform.height((e[1] as Vector3) + ax) - world.terrain.landform.height((e[1] as Vector3) - ax))
				if steep.is_empty() or rise > float(steep[0]):
					steep = [rise, e[1], e[2], (e[3] as Vector3).z]
		print("FENCES %s steepest %s" % [seen, str(steep)])
	if OS.has_environment("FL_DEBUG_DECOR"):
		var mis := 0
		var surfs := 0
		var counts := {}
		for e: Variant in _entries:
			counts[e[0]] = counts.get(e[0], 0) + 1
		for c: Variant in _chunks.values():
			for m in (c as Node).get_children():
				if m is MeshInstance3D and (m as MeshInstance3D).mesh:
					mis += 1
					surfs += (m as MeshInstance3D).mesh.get_surface_count()
		print("DECOR chunks=%d mis=%d surfaces=%d entries=%d %s" % [_chunks.size(), mis, surfs, _entries.size(), counts])


## (Re)builds one chunk: every piece still standing, merged per material.
func _build_chunk(key: Vector2i) -> void:
	_finish_open()
	_chunk_begin(key)
	_chunk_run(-1)


## The chunk part built, if there is one, finished here and now: the next
## thing made (another chunk, a fallen piece) uses the same tools.
func _finish_open() -> void:
	if _cur_open:
		_chunk_run(-1)
		_todo.erase(_cur_key)
		_apply_mood_chunk(_cur_key)


var _debug := OS.has_environment("FL_DEBUG_DECOR")
var _cur_open := false  # a chunk is part built (_chunk_begin .. _chunk_run)
var _cur_steps: Array[Callable] = []  # its merged meshes still to make, once its pieces are laid out
var _cur_key := Vector2i.ZERO
var _cur_node: Node3D
var _cur_i := 0  # the next of its pieces to make
var _cur_wires := PackedVector3Array()  # the wires between the poles, kept aside meanwhile
var _cur_old: Node3D = null  # the chunk it takes over from once it's whole (one built again)
var _cur_skipped := {}  # its pieces left out as fallen (entry index -> true)
# Once the battle is on, a chunk's pieces are laid out in slices of time
# (SlicedBuild), the chunk kept off the scene till it's whole: a single fence
# bay of barbed wire and scrap, or of security fencing, was 40-90 ms of one
# frame on the PC (Tracy), and no budget can split a piece from outside it.
var _cur_slice: SlicedBuild = null


func _chunk_begin(key: Vector2i) -> void:
	# (a chunk new to the view once the battle is on is kept out of sight till
	# it's whole, then faded in: a damaged one built again is built out of
	# sight too, a frame's worth at a time, the old one standing meanwhile,
	# and takes over from it in one frame once it's whole)
	_cur_fade = not _chunks.has(key) and world != null and world.loaded and StructureView._fade_on
	_cur_old = _chunks.get(key) as Node3D
	_cur_skipped = {}
	var n := Node3D.new()
	n.visible = not _cur_fade and _cur_old == null
	if not _slices():
		add_child(n)  # (else once it's whole: see _cur_slice)
	_chunks[key] = n
	_glow = SurfaceTool.new()
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	_glow_n = 0
	_lights = []
	_cur_wires = _wires
	_wires = PackedVector3Array()  # clotheslines belong to the chunk
	_bake = Mats.Bake.new()
	_fine_bake = Mats.Bake.new()
	_cur_open = true
	_cur_key = key
	_cur_node = n
	_cur_i = 0


## Gets on with the chunk begun, piece by piece, till the clock (in
## microseconds, Time.get_ticks_usec) reads `until` (-1: to the end). True
## once it's whole (or none was under way).
func _chunk_run(until: int) -> bool:
	if not _cur_open:
		return true
	var key := _cur_key
	var n := _cur_node
	var items: Array = _chunk_items[key]
	while not _cur_steps.is_empty():
		if until >= 0 and Time.get_ticks_usec() >= until:
			return false
		Mats.steps_block = until < 0
		var st := Time.get_ticks_usec()
		var done: Variant = (_cur_steps.front() as Callable).call()
		Mats.steps_block = false
		if _debug and Time.get_ticks_usec() - st > 8000:
			print("DECOR slow step %.1f ms %s" % [(Time.get_ticks_usec() - st) / 1000.0, (_cur_steps.front() as Callable).get_method()])
		if done is bool and not done:
			return false  # (its mesh is being made on a worker: Mats.MeshJob)
		_cur_steps.pop_front()
		if _cur_steps.is_empty():
			_cur_open = false
			_cur_node = null
			if n.get_parent() == null:
				add_child(n)
			_chunk_lights[key] = _lights
			if is_instance_valid(_cur_old):
				_cur_old.queue_free()
				n.visible = true
			_cur_old = null
			if _cur_fade:
				_fade_in(n)
			_launch_held(key)
			return true
	if until >= 0 and Time.get_ticks_usec() >= until:
		return false
	if _cur_slice != null or (until >= 0 and _cur_i < items.size() and n.get_parent() == null and _slices()):
		if _cur_slice == null:
			_cur_slice = SlicedBuild.new(_lay_out.bind(n, items))
		if not _cur_slice.slice(maxi(until - Time.get_ticks_usec(), 500) if until >= 0 else -1):
			return false
		_cur_slice = null
	_lay_out(n, items, until)
	if _cur_i < items.size():
		return false
	# The pieces are all laid out: their merged meshes follow, a step at a
	# time against the same clock (a chunk's merging and shadow proxy, done at
	# once, were 30-80 ms frames in a battle in Tracy)
	var fine := Node3D.new()
	fine.name = "FineStones"
	n.add_child(fine)
	_cur_steps = _bake.commit_steps(n)
	_cur_steps.append_array(_fine_bake.commit_steps(fine))
	_fine_bake = null
	_bake = null
	_cur_steps.append(_finish_fine.bind(fine))
	var wires := _wires
	_wires = _cur_wires
	_cur_wires = PackedVector3Array()
	if not wires.is_empty():
		_cur_steps.append(func() -> void: n.add_child(_lines_mi(wires)))
	if _glow_n > 0:
		var glow := _glow
		_cur_steps.append(func() -> void:
			var gm := MeshInstance3D.new()
			gm.mesh = glow.commit()
			gm.material_override = _glow_mat
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(gm))
	return _chunk_run(until)


## The begun chunk's pieces laid out, from the next on, till the clock
## reads `until` (-1: all of them; in slices, SlicedBuild hands back
## meanwhile at its own points).
func _lay_out(n: Node3D, items: Array, until := -1) -> void:
	while _cur_i < items.size():
		if until >= 0 and Time.get_ticks_usec() >= until:
			return
		var i: int = items[_cur_i]
		_cur_i += 1
		var e: Array = _entries[i]
		if e[5]:
			_cur_skipped[i] = true
			continue
		var h := Node3D.new()
		h.position = e[1]
		h.rotation.y = e[2]
		n.add_child(h)
		_at = Transform3D.IDENTITY * h.transform
		rng.seed = piece_seed(i)  # the same look every rebuild
		var pt := Time.get_ticks_usec()
		_make(h, e[0], e[3])
		if _debug and Time.get_ticks_usec() - pt > 8000 and _cur_slice == null:
			print("DECOR slow piece %.1f ms %s at %.1f s (%s, piece %d of %d%s)" % [(Time.get_ticks_usec() - pt) / 1000.0, e[0], float(world.time),
				"in the tree" if n.get_parent() != null else "out of the tree", _cur_i, items.size(), ", rebuilt" if _cur_old != null else ""])


## Whether pieces are laid out in slices now (see _cur_slice).
func _slices() -> bool:
	var yes: bool = world != null and world.loaded and not world.srv and SlicedBuild.allowed()
	if _debug and world != null and world.loaded and not _said_slices:
		_said_slices = true
		print("DECOR slices %s (server %s, sliced builds enabled %s, on the render thread %s, thread model %d, %s)" % [yes, world.srv, SlicedBuild.enabled,
			RenderingServer.is_on_render_thread(), int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)), Engine.get_version_info().string])
	return yes


var _said_slices := false


func _exit_tree() -> void:
	if _cur_slice != null:
		_cur_slice.finish()
		_cur_slice = null


func _notification(what: int) -> void:
	# a chunk part built when the decor goes (the battle left, the decor
	# freed) isn't hung under it yet while it's built in slices: free it too
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_cur_node) and _cur_node.get_parent() == null:
		_cur_node.free()


## A chunk's fine stones fade out a little way off (once they're made).
static func _finish_fine(fine: Node3D) -> void:
	for child in fine.get_children():
		var mesh := child as MeshInstance3D
		mesh.visibility_range_end = 180.0
		mesh.visibility_range_end_margin = 20.0
		mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF  # dissolve, not pop


## A new chunk, whole now, shown and faded in (it was kept out of sight
## while it was built: see _chunk_begin).
func _fade_in(n: Node3D) -> void:
	_cur_fade = false
	var parts: Array = []  # [part, the transparency it has of its own]
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		var gi := node as GeometryInstance3D
		if gi != null and gi.transparency < 1.0:
			parts.append([gi, gi.transparency])
			gi.transparency = 1.0
	n.visible = true
	_fading.append([Time.get_ticks_msec(), parts])


## Chunks fading in (see _chunk_begin): [when it began (msec), [part, its own transparency]...].
var _fading: Array = []
var _cur_fade := false


func _fade_step() -> void:
	var now := Time.get_ticks_msec()
	for i in range(_fading.size() - 1, -1, -1):
		var entry: Array = _fading[i]
		var f := clampf((now - int(entry[0])) / StructureView.FADE_MS, 0.0, 1.0)
		var shown := f * f * (3.0 - 2.0 * f)
		for part: Array in entry[1]:
			if is_instance_valid(part[0]):
				(part[0] as GeometryInstance3D).transparency = lerpf(1.0, float(part[1]), shown)
		if f >= 1.0:
			_fading.remove_at(i)


# --- what a joining player builds as it comes into view -----------------------------------

## A joining player's chunks still to be built. Building the whole map's held
## the loading screen still for seconds (a town, its farms and every road's
## verges: five hundred chunks), most of it nowhere near the first view. So
## the loading screen waits only for the chunks the camera sees (warming),
## and the rest follow over the battle's first half minute, the nearest
## first and a little each frame, a chunk going on from where the last
## frame left it; whatever comes into view meanwhile goes to the front.
var _todo := {}  # chunk key -> true
var _order: Array[Vector2i] = []  # those, the next to build last
var _view_n := 0  # how many at the end of _order the camera sees
var _order_xf := Transform3D()  # the camera they were put in order for
var _order_frame := -100
var _order_stale := true
var _asked := false  # the world has asked whether the view is built: the camera is where it will be
var _chunk_lo := {}  # chunk key -> the least and the greatest of its pieces' positions
var _chunk_hi := {}
const LOADING_BUDGET_US := 12000  # a frame's building behind the loading screen (StructureView's)
const VISIBLE_BUDGET_US := 6000  # of chunks in view
const IDLE_BUDGET_US := 2000  # of the rest
const REBUILD_BUDGET_US := 4000  # of damaged chunks built again


## A frame's building while the battle loads: StructureView's share, till
## the scenery the loading screen waits for is built, then most of the frame.
func _loading_budget() -> int:
	if world.structure_view != null and world.structure_view.near_built:
		return maxi(LOADING_BUDGET_US * 3, world.load_spare_us)
	return LOADING_BUDGET_US


## (loading) Whether chunks the camera sees are still to be built.
func warming() -> bool:
	if _todo.is_empty():
		return false
	_asked = true
	_put_in_order(true)
	return _view_n > 0


## The chunks to build, those in view after the rest and the nearest the
## camera's focus last in each (the next is taken off the end): each one's
## place packed into a whole number with its distance and sorted natively.
## Done again when the camera has moved, not more often than every tenth
## frame unless `now`.
func _put_in_order(now := false) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var xf := camera.global_transform if camera else Transform3D.IDENTITY
	if not _order_stale and xf == _order_xf:
		return
	var frame := Engine.get_process_frames()
	if not now and not _order_stale and frame < _order_frame + 10:
		return
	_order_xf = xf
	_order_frame = frame
	_order_stale = false
	var focus: Vector3 = world.cam.focus_pos if world.cam else xf.origin
	var planes: Array[Plane] = []
	if camera:
		planes = camera.get_frustum()
	var keys: Array[Vector2i] = []
	var packed := PackedInt64Array()
	_view_n = 0
	for key: Vector2i in _todo:
		if _cur_open and key == _cur_key:
			continue  # (under way: it's finished before any other is begun)
		# (the pieces stand inside the chunk; a lamp or a pole rises ten metres
		# over it, and a fence bay or a hoarding reaches a few past its edge)
		var lo: Vector3 = _chunk_lo[key] - Vector3(6, 2, 6)
		var hi: Vector3 = _chunk_hi[key] + Vector3(6, 12, 6)
		var seen := camera != null and StructureView.intersects_view((lo + hi) * 0.5, (hi - lo) * 0.5, planes)
		if seen:
			_view_n += 1
		var mid := Vector3((key.x + 0.5) * CHUNK, focus.y, (key.y + 0.5) * CHUNK)
		var far := 0x3fffffff - mini(int(mid.distance_squared_to(focus)), 0x3fffffff)
		packed.append(((1 if seen else 0) << 54) | (far << 24) | keys.size())
		keys.append(key)
	packed.sort()
	_order.clear()
	for k in packed:
		_order.append(keys[k & 0xffffff])


## A frame's worth of the chunks still to be built.
func _build_some() -> void:
	var loading: bool = not world.srv and not world.loaded
	if loading and not world.focused and not _asked:
		return  # (the camera isn't yet where the battle opens)
	var t0 := Time.get_ticks_usec()
	_put_in_order()
	while true:
		var seen := _view_n > 0
		if loading and not seen and not _cur_open:
			return  # (the rest once the battle is on)
		var until := t0 + (_loading_budget() if loading else (VISIBLE_BUDGET_US if seen else IDLE_BUDGET_US))
		if not _cur_open:
			if _order.is_empty() or Time.get_ticks_usec() >= until:
				return
			var key: Vector2i = _order.pop_back()
			_view_n = maxi(0, _view_n - 1)
			if not _todo.has(key):
				continue
			_chunk_begin(key)
		if not _chunk_run(until):
			return
		_todo.erase(_cur_key)
		_apply_mood_chunk(_cur_key)


## A frame's worth of building the damaged chunks again, out of sight; each
## takes over from its old self once it's whole (see _chunk_begin).
func _rebuild_some() -> void:
	var until := Time.get_ticks_usec() + REBUILD_BUDGET_US
	while true:
		if not _cur_open:
			if _dirty.is_empty():
				return
			var key: Vector2i = _dirty.keys()[0]
			_dirty.erase(key)
			if _todo.has(key) or not _chunk_items.has(key):
				continue  # (one not built yet is built without what fell, in its turn)
			_chunk_begin(key)
		if not _chunk_run(until):
			return
		_todo.erase(_cur_key)
		_apply_mood_chunk(_cur_key)
		if Time.get_ticks_usec() >= until:
			return


func _lens(h: Node3D, size: Vector3, p: Vector3) -> void:
	var xf: Transform3D = h.transform * Transform3D(Basis.IDENTITY, p)
	# (the box's triangles as Mats keeps them on the CPU: SurfaceTool.append_from
	# read the box back from the renderer, 20-30 ms a street lamp in a battle)
	var flat: Array = Mats._flat(Res.box(size), 0)
	var points: PackedVector3Array = flat[0]
	var normals: PackedVector3Array = flat[1]
	var nb := xf.basis.inverse().transposed()
	for i in points.size():
		_glow.set_normal((nb * normals[i]).normalized())
		_glow.add_vertex(xf * points[i])
	_glow_n += 1
	_lights.append(xf.origin + Vector3(0, -0.25, 0))


# --- knocking things down ---------------------------------------------------------------

## A blast throws down whatever stands close: lamps and poles topple away from
## it (taking their wires down), benches and bins tumble.
func blast(p: Vector3, size: float) -> void:
	var r := 1.5 + size * 2.6
	for i: Variant in _near(p, r):
		var e: Array = _entries[i]
		var d := Defs.flat((e[1] as Vector3) - p)
		var dist := d.length()
		if dist > r:
			continue
		var away := d.normalized() if dist > 0.1 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		var pw := (1.0 - dist / r) * size
		_knock(i, away * (2.0 + pw * 6.0) + Vector3.UP * (1.5 + pw * 5.0), away)


func _near(p: Vector3, r: float) -> Array:
	var out := []
	for cx in range(floori((p.x - r) / 8.0), floori((p.x + r) / 8.0) + 1):
		for cz in range(floori((p.z - r) / 8.0), floori((p.z + r) / 8.0) + 1):
			var a: Variant = _hash.get(Vector2i(cx, cz))
			if a == null:
				continue
			for i: Variant in a:
				if not _entries[i][5]:
					out.append(i)
	return out


func _knock(i: int, vel: Vector3, dir: Vector3) -> void:
	var e: Array = _entries[i]
	if e[5]:
		return
	e[5] = true
	var key: Vector2i = e[4]
	if not _todo.has(key) or (_cur_open and _cur_key == key):
		_dirty[key] = true  # (one still to be built is built without it)
	var kind: String = e[0]
	world.stat("decor_down")
	# the piece itself falls under physics, built from chunk tools of its
	# own (a chunk part built keeps its own, and goes on from where it was)
	if world.phys:
		var keep_bake := _bake
		var keep_fine := _fine_bake
		var keep_glow := _glow
		var keep_glow_n := _glow_n
		var keep_lights := _lights
		var keep_at := _at
		var keep_seed := rng.seed
		var keep_state := rng.state
		var h := Node3D.new()
		add_child(h)
		rng.seed = piece_seed(i)
		_glow = SurfaceTool.new()  # a fallen lamp is dark
		_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lights = []
		var keep := _wires
		_wires = PackedVector3Array()
		_bake = Mats.Bake.new(true)
		_fine_bake = _bake
		_at = Transform3D.IDENTITY
		_make(h, kind, e[3])
		_bake.commit(h)
		if not _wires.is_empty():
			h.add_child(_lines_mi(_wires))  # built at the origin, like the piece
		_wires = keep
		_bake = keep_bake
		_fine_bake = keep_fine
		_glow = keep_glow
		_glow_n = keep_glow_n
		_lights = keep_lights
		_at = keep_at
		rng.seed = keep_seed
		rng.state = keep_state
		var xf := Transform3D(Basis(Vector3.UP, float(e[2])), e[1])
		var spec: Array = BREAKABLE[kind]
		var sz: Vector3 = spec[0]
		if kind == "fence" and e[3] is Vector3:
			sz = Vector3((e[3] as Vector3).x, (e[3] as Vector3).y, 0.15)
		# tall things topple over from the base rather than fly
		var tall := sz.y > 3.0
		var spin := dir.cross(Vector3.UP) * (-1.6 if tall else randf_range(-6.0, 6.0))
		if tall:
			vel = dir * 1.5 + Vector3.UP * 0.5
		var fall := [i, h, xf, vel, spin, sz, float(spec[1])]
		if _chunks.has(key):
			# (its chunk still draws it standing, till the chunk built again
			# without it takes over: it falls then, not alongside its double)
			h.visible = false
			if not _held.has(key):
				_held[key] = []
			(_held[key] as Array).append(fall)
		else:
			_fall(fall)
	# poles take their wires with them
	if kind == "pole":
		var pp: Vector3 = e[1]
		var changed := false
		for wi: Variant in _wire_items:
			if wi.size() > 4:
				continue
			if Defs.flat((wi[0] as Vector3) - pp).length() < 0.6 or Defs.flat((wi[1] as Vector3) - pp).length() < 0.6:
				wi.append(true)
				changed = true
		if changed:
			if _cur_open:
				# (the network's wires are kept aside while a chunk is built,
				# its clotheslines in _wires: see _chunk_begin)
				var clotheslines := _wires
				_build_wires()
				_cur_wires = _wires
				_wires = clotheslines
			else:
				_build_wires()


## Fallen pieces waiting for their chunk to be built again without them:
## chunk key -> [[entry index, model, where it stood, velocity, spin, size, mass]...].
var _held := {}


func _fall(f: Array) -> void:
	var h: Node3D = f[1]
	if not is_instance_valid(h):
		return
	h.visible = true
	world.phys.prop(h, f[2], f[3], f[4], f[5], f[6])


## The chunk built again: what it left out falls now.
func _launch_held(key: Vector2i) -> void:
	var waiting: Array = _held.get(key, [])
	if waiting.is_empty():
		return
	var rest: Array = []
	for f: Array in waiting:
		if _cur_skipped.has(f[0]):
			_fall(f)
		else:
			rest.append(f)  # (fell after this build had laid it out: the next one)
	if rest.is_empty():
		_held.erase(key)
	else:
		_held[key] = rest


func _process(dt: float) -> void:
	var lt := Time.get_ticks_usec()
	_process_inner(dt)
	if World.load_prof:
		World.lacc("street furniture (decor)", lt)
	if world != null and world.loaded:
		# (counted, so a slow frame of it is named in the hitch log rather
		# than put down to drawing or the OS)
		world.vp("street furniture", lt)


func _process_inner(dt: float) -> void:
	_mood_t -= dt
	if _mood_t <= 0.0:
		_mood_t = 1.0
		if world and world.atmo and world.atmo.light_rev != _rev:
			_rev = world.atmo.light_rev
			_apply_mood()
	if not _fading.is_empty():
		_fade_step()
	if not _todo.is_empty():
		var t0 := Time.get_ticks_usec()
		_build_some()
		if _debug and world.loaded:
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			if ms > 8.0:
				print("DECOR slow frame %.1f ms at %.1f s (%d chunks to go)" % [ms, float(world.time), _todo.size()])
	# damaged chunks built again, a frame's worth at a time (a couple of
	# whole chunks a frame were 20-60 ms frames when shells fell in a town)
	if not _dirty.is_empty() or (_cur_open and _cur_old != null):
		_rebuild_some()
	# vehicles flatten what they drive over
	_veh_t -= dt
	if _veh_t <= 0.0 and world:
		_veh_t = 0.1
		if _vpos.size() > 64:
			_vpos.clear()
		for v: Variant in world.vehicles:
			if v.gone or v.is_air() or not v.model:
				continue
			var was: Vector3 = _vpos.get(v, v.position)
			_vpos[v] = v.position
			if Defs.flat(v.position - was).length() < 0.05:
				continue
			var hs: Vector3 = v._hull_size()
			var fwd := Defs.dir_of(v.rotation.y)
			for i: Variant in _near(v.position, maxf(hs.x, hs.z) * 0.6):
				var e: Array = _entries[i]
				var rel := Defs.flat((e[1] as Vector3) - v.position)
				if absf(rel.dot(fwd)) < hs.z * 0.55 and absf(rel.dot(fwd.cross(Vector3.UP))) < hs.x * 0.55 + 0.2:
					_knock(i, fwd * 2.0 + Vector3.UP * 0.6, fwd)
					world.stat("decor_crushed")


## The chunk (or the fallen piece) being built: every part of it is merged, so
## the parts go straight into its merged meshes (the town has thousands), and
## where the piece being made stands in it.
var _bake: Mats.Bake = null
var _at := Transform3D.IDENTITY


## One part with a procedural surface, optionally tinted to a colour, placed
## in the piece (`xf`, else at p turned by rot).
## cut: paving, holed where the ground under it is cratered or dug out.
func _m(mesh: Mesh, kind: String, p: Vector3, col: Variant = null, rot := Vector3.ZERO, shadow := true, cut := false, xf: Variant = null) -> void:
	var local: Transform3D = xf if xf is Transform3D else Mats.place(p, rot)
	if cut and (mesh is BoxMesh or mesh is BevelMesh):
		mesh = _paving_mesh(mesh, local)
	var tn: Color = Mats.tint_for(kind, col) if col is Color else Color(1, 1, 1)
	_bake.part(mesh, Mats.paving(kind) if cut else Mats.get_mat(kind), local,
		tn if tn != Color(1, 1, 1) else (null as Variant), shadow, _at)


## A crossroads corner with its kerb turned on a radius: the corner square
## of sidewalk with a quarter circle taken out of the inside, asphalt in the
## bite, and kerbstones laid round the curve. `ex` is the square's size, its
## signs giving which corner of the crossroads it is; ex.y is the radius.
func _walk_corner(ex: Vector3) -> void:
	var sx := signf(ex.x)
	var sz := signf(ex.z)
	var w := absf(ex.x)
	var r := ex.y
	# (a, b): metres out from the square's road corner, along x and along z
	var at := func(a: float, b: float, y: float) -> Vector3:
		return Vector3(sx * (a - w * 0.5), y, sz * (b - w * 0.5))
	var centre := Vector2(r, r)
	var arc := PackedVector2Array()  # from (r, 0) round to (0, r), bulging toward the road
	var steps := 12
	for i in steps + 1:
		var angle := PI * 1.5 - PI * 0.5 * float(i) / steps
		arc.append(centre + Vector2(cos(angle), sin(angle)) * r)
	var walk := PackedVector2Array([Vector2(w, w), Vector2(w, 0.0)])
	walk.append_array(arc)
	walk.append(Vector2(0.0, w))
	_m(_fan_mesh(walk, 0.12, at, w), "pavement", Vector3.ZERO, null, Vector3.ZERO, false, true)
	var bite := PackedVector2Array([Vector2.ZERO])
	bite.append_array(arc)
	# (how far each point is from the curve's middle: the snow ploughed off the
	# street lies round the curve as it does along a straight kerb)
	var mark := func(v: Vector3) -> Vector2:
		return Vector2(v.x * sx + w * 0.5 - r, v.z * sz + w * 0.5 - r) - Vector2.ONE * STREET_MARK
	_m(_marked(_fan_mesh(bite, 0.04, at, -1.0), mark), "asphalt", Vector3.ZERO, null, Vector3.ZERO, false, true)
	# The road's own gutter runs on along its edge where the kerb has curved
	# away; lay the junction's asphalt over that stretch of it too.
	# (as far out as a ploughed bank of snow reaches)
	for strip: PackedVector2Array in [PackedVector2Array([Vector2(-0.9, -0.04), Vector2(0.0, -0.04), Vector2(0.0, r), Vector2(-0.9, r)]),
			PackedVector2Array([Vector2(-0.04, -0.9), Vector2(r, -0.9), Vector2(r, 0.0), Vector2(-0.04, 0.0)])]:
		_m(_marked(_fan_mesh(strip, 0.04, at, -1.0), mark), "asphalt", Vector3.ZERO, null, Vector3.ZERO, false, true)
	for i in 8:
		var a0 := PI * 1.5 - PI * 0.5 * float(i) / 8.0
		var a1 := PI * 1.5 - PI * 0.5 * float(i + 1) / 8.0
		var mid := (a0 + a1) * 0.5
		var p2 := centre + Vector2(cos(mid), sin(mid)) * (r - 0.09)
		var tangent := Vector2(-sin(mid), cos(mid))
		var along := Vector2(sx * tangent.x, sz * tangent.y)
		_m(Res.box(Vector3(r * absf(a1 - a0) * 1.04, 0.17, 0.18)), "curbstone", at.call(p2.x, p2.y, 0.085), null, Vector3(0, atan2(-along.y, along.x), 0), false, true)
	var rest := w - r
	if rest > 0.01:
		_m(Res.box(Vector3(rest, 0.17, 0.18)), "curbstone", at.call(r + rest * 0.5, 0.09, 0.085), null, Vector3.ZERO, false, true)
		_m(Res.box(Vector3(rest, 0.17, 0.18)), "curbstone", at.call(0.09, r + rest * 0.5, 0.085), null, Vector3(0, PI * 0.5, 0), false, true)


## A flat piece of paving `top` metres up, fanned from its first point round
## the rest (every point of the outline must be in sight of the first), laid
## on the ground as _paving_mesh lays a box. When `back` is positive, the
## square's two far edges (a = back and b = back) step down to the ground,
## where the walk meets the lots. `at` turns outline coordinates into the
## piece's own.
func _fan_mesh(outline: PackedVector2Array, top: float, at: Callable, back: float) -> ArrayMesh:
	var geology: Landform = world.terrain.landform
	var to_piece := _at.basis.inverse()
	# (plain Arrays: a lambda gets a copy of a packed array, but shares an Array)
	var vertices: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var lay := func(c: Vector2, y: float, normal: Vector3) -> void:
		var v: Vector3 = at.call(c.x, c.y, y)
		var point := _at * v
		v.y += geology.height(point) - _at.origin.y
		vertices.append(v)
		if normal == Vector3.ZERO:
			var dx: float = geology.height(point - Vector3(0.2, 0, 0)) - geology.height(point + Vector3(0.2, 0, 0))
			var dz: float = geology.height(point - Vector3(0, 0, 0.2)) - geology.height(point + Vector3(0, 0, 0.2))
			normal = Vector3(dx, 0.4, dz).normalized()
		normals.append(to_piece * normal)
	# Godot draws the face whose corners run clockwise as seen from in front.
	var facing := func(c0: Vector2, y0: float, c1: Vector2, y1: float, c2: Vector2, y2: float, toward: Vector3) -> bool:
		var p0: Vector3 = at.call(c0.x, c0.y, y0)
		var p1: Vector3 = at.call(c1.x, c1.y, y1)
		var p2: Vector3 = at.call(c2.x, c2.y, y2)
		return (p1 - p0).cross(p2 - p0).dot(toward) < 0.0
	for i in range(1, outline.size() - 1):
		var c0: Vector2 = outline[0]
		var c1: Vector2 = outline[i]
		var c2: Vector2 = outline[i + 1]
		if not facing.call(c0, top, c1, top, c2, top, Vector3.UP):
			var swap := c1
			c1 = c2
			c2 = swap
		for c: Vector2 in [c0, c1, c2]:
			lay.call(c, top, Vector3.ZERO)
	if back > 0.0:
		for edge: Variant in [[Vector2(back, 0.0), Vector2(back, back), Vector3(1, 0, 0)], [Vector2(0.0, back), Vector2(back, back), Vector3(0, 0, 1)]]:
			var e0: Vector2 = edge[0]
			var e1: Vector2 = edge[1]
			var axis: Vector3 = edge[2]
			# out of the square, through its far edge
			var out: Vector3 = at.call(back + axis.x, back + axis.z, 0.0) - at.call(back, back, 0.0)
			var quad := [[e0, top], [e1, top], [e1, 0.0], [e0, top], [e1, 0.0], [e0, 0.0]]
			if not facing.call(e0, top, e1, top, e1, 0.0, out):
				quad = [[e0, top], [e1, 0.0], [e1, top], [e0, top], [e0, 0.0], [e1, 0.0]]
			for q: Variant in quad:
				lay.call(q[0], q[1], out)
	return Res.triangles(PackedVector3Array(vertices), PackedVector3Array(normals))


## A subdivided box's arrays, kept by its size and subdivisions, and a copy
## of every array in it, not just of the Array: with the packed arrays shared,
## the kept ones were changed by the meshes made from them (the town came out
## different), so each caller gets its own.
static var _grids := {}


static func _grid_arrays(grid: BoxMesh) -> Array:
	var key := Vector4(grid.size.x, grid.size.y, grid.size.z, grid.subdivide_width * 4096 + grid.subdivide_depth)
	var kept: Array = _grids.get(key, [])
	if kept.is_empty():
		if _grids.size() >= 4096:
			_grids.clear()  # (a long run's worth: start again)
		kept = box_grid(grid.size, grid.subdivide_width, grid.subdivide_depth)
		_grids[key] = kept
	var out := []
	for a: Variant in kept:
		out.append(a.duplicate() if a != null else null)
	return out


## The arrays Godot's BoxMesh makes (BoxMesh::create_mesh_array: no height
## subdivisions, no second UVs), the same points in the same order, made here.
## Asking a BoxMesh for its arrays reads them back from the rendering server,
## which waits for it: with paving in a few hundred sizes, building a town's
## decor during a battle stalled frames for tens of milliseconds at a time.
static func box_grid(size: Vector3, sw: int, sd: int) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var start := size * -0.5
	var third := 1.0 / 3.0
	# front and back, then right and left (one row each top and bottom of the
	# box), then top and bottom: two faces' points a row at a time, interleaved
	for side: int in 3:
		var rows := 1 if side < 2 else sd + 1
		var cols := sw if side != 1 else sd
		var this := points.size()
		var prev := 0
		for j: int in rows + 1:
			var v := j / (2.0 * rows)
			for i: int in cols + 2:
				var u := i / (3.0 * (cols + 1.0))
				var a := float(i) / (cols + 1.0)
				var x := start.x + size.x * a
				var z := start.z + size.z * a
				var y := start.y + size.y * j
				match side:
					0:
						points.append(Vector3(x, -y, -start.z))
						normals.append(Vector3.BACK)
						tangents.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
						uvs.append(Vector2(u, v))
						points.append(Vector3(-x, -y, start.z))
						normals.append(Vector3.FORWARD)
						tangents.append_array(PackedFloat32Array([-1.0, 0.0, 0.0, 1.0]))
						uvs.append(Vector2(2.0 * third + u, v))
					1:
						points.append(Vector3(-start.x, -y, -z))
						normals.append(Vector3.RIGHT)
						tangents.append_array(PackedFloat32Array([0.0, 0.0, -1.0, 1.0]))
						uvs.append(Vector2(third + u, v))
						points.append(Vector3(start.x, -y, z))
						normals.append(Vector3.LEFT)
						tangents.append_array(PackedFloat32Array([0.0, 0.0, 1.0, 1.0]))
						uvs.append(Vector2(u, 0.5 + v))
					_:
						var zr := start.z + size.z * j / (sd + 1.0)
						points.append(Vector3(-x, -start.y, -zr))
						normals.append(Vector3.UP)
						tangents.append_array(PackedFloat32Array([-1.0, 0.0, 0.0, 1.0]))
						uvs.append(Vector2(third + u, 0.5 + v))
						points.append(Vector3(x, start.y, -zr))
						normals.append(Vector3.DOWN)
						tangents.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
						uvs.append(Vector2(2.0 * third + u, 0.5 + v))
				if i > 0 and j > 0:
					var i2 := i * 2
					indices.append_array(PackedInt32Array([prev + i2 - 2, prev + i2, this + i2 - 2, prev + i2, this + i2, this + i2 - 2,
						prev + i2 - 1, prev + i2 + 1, this + i2 - 1, prev + i2 + 1, this + i2 + 1, this + i2 - 1]))
			prev = this
			this = points.size()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _paving_mesh(box: Mesh, local: Transform3D, lowered := Vector2.INF, rows := 2.0) -> ArrayMesh:
	var grid := BoxMesh.new()
	grid.size = Res.box_size(box)
	grid.subdivide_width = maxi(0, ceili(grid.size.x / 2.0) - 1)
	if lowered.is_finite():
		grid.subdivide_width = 2
	grid.subdivide_depth = maxi(0, ceili(grid.size.z / rows) - 1)
	var arrays := _grid_arrays(grid)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var xf := _at * local
	var inverse_basis := xf.basis.inverse()
	for i in vertices.size():
		var grade := 0.0
		if lowered.is_finite():
			var column := roundi((vertices[i].x / grid.size.x + 0.5) * 3.0)
			if column == 1 or column == 2:
				vertices[i].x = clampf(lowered[column - 1], -grid.size.x * 0.5, grid.size.x * 0.5)
			var shoulder := maxf(lowered.x - vertices[i].x, vertices[i].x - lowered.y)
			vertices[i].y -= (grid.size.y - 0.03) * clampf(1.0 - shoulder / 0.6, 0.0, 1.0)
			if shoulder > 0.001 and shoulder < 0.601:
				grade = signf(vertices[i].x - (lowered.x + lowered.y) * 0.5) * (grid.size.y - 0.03) / 0.6
		var point := xf * vertices[i]
		vertices[i].y += world.terrain.landform.height(point) - _at.origin.y
		# Keep slab edges hard; smoothing box corners produces dark triangular patches.
		if absf(normals[i].y) > 0.5:
			var geology: Landform = world.terrain.landform
			var dx: float = geology.height(point - Vector3(0.2, 0, 0)) - geology.height(point + Vector3(0.2, 0, 0))
			var dz: float = geology.height(point - Vector3(0, 0, 0.2)) - geology.height(point + Vector3(0, 0, 0.2))
			normals[i] = inverse_basis * (Vector3(dx, 0.4, dz) - xf.basis.x * grade * 0.4).normalized() * signf(normals[i].y)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshArrays.keep_arrays(mesh, arrays)
	return mesh


## The asphalt and paint laid over the streets tell their material where on
## the street each point is, in their UVs, so ploughed snow lies on them as it
## does on the road round them (Mats "street_plough"). Three kinds of mark,
## told apart by bands far wider than any piece:
##  - a junction: metres from its middle, in a band that says which ways a
##    street runs off it and which of the two is a main street;
##  - a corner's curve: metres from the middle of its curve, less STREET_MARK;
##  - paint: 0, and metres to the kerb less STREET_MARK.
## (Everything else has a box's own UVs, 0 to 1: the middle of a street.)
const STREET_MARK := 64.0
const STREET_BAND := 32.0


static func _kerb_mark(kerb: float) -> Vector2:
	return Vector2(0.0, kerb - STREET_MARK)


## The band a junction's marks lie in, `s` its size as TownGen lays it.
static func _junction_mark(s: Vector3) -> Vector2:
	var arms := floori(s.y)
	if arms <= 0:
		arms = 15  # (a battle saved before the junctions said which)
	var wide := TownGen.ROAD_HW * 2.0 + TownGen.PARK_LANE
	return Vector2(1.0 + arms, 1.0 + (1.0 if s.x > wide else 0.0) + (2.0 if s.z > wide else 0.0)) * STREET_BAND


static func _marks(vertices: PackedVector3Array, mark: Callable) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	uvs.resize(vertices.size())
	for i in vertices.size():
		uvs[i] = mark.call(vertices[i])
	return uvs


## `mesh` with each point's place on the street in its UVs.
static func _marked(mesh: ArrayMesh, mark: Callable) -> ArrayMesh:
	var arrays: Array = mesh.get_meta(&"src")
	arrays[Mesh.ARRAY_TEX_UV] = _marks(arrays[Mesh.ARRAY_VERTEX], mark)
	return MeshArrays.kept_mesh(arrays)


## Road paint the cars run over more in some places than others: a paving
## box (`size`, placed by `local`) whose vertex alpha says how much more worn
## the paint is there (`wear` of the vertex in the box, 0 to 1: the pattern
## wears it through and greys it with rubber), tinted `col`. Its material
## keeps the vertex colours (Mats.vc_variant), so it merges with the rest.
## `lengthwise`: rows of vertices every half metre along it (z), so the wear
## can change along a short line. `mark`: where on the street each point is
## (_marked).
func _worn_paint(size: Vector3, local: Transform3D, col: Color, wear: Callable, lengthwise := false, mark := Callable()) -> void:
	var box: Mesh = Res.box(size)
	if lengthwise:
		var grid := BoxMesh.new()
		grid.size = size
		box = grid
	var mesh := _paving_mesh(box, local, Vector2.INF, 0.5 if lengthwise else 2.0)
	var arrays: Array = mesh.get_meta(&"src")
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	# (the colour as the merge stores a tint: see Mats._append)
	var tn := Mats.tint_for("road_paint", col)
	if not Mats.per_material:
		tn = tn.srgb_to_linear()
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	for i in vertices.size():
		colors[i] = Color(tn.r, tn.g, tn.b, 1.0 - clampf(float(wear.call(vertices[i])), 0.0, 1.0))
	arrays[Mesh.ARRAY_COLOR] = colors
	if mark.is_valid():
		arrays[Mesh.ARRAY_TEX_UV] = _marks(vertices, mark)
	var worn := ArrayMesh.new()
	worn.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshArrays.keep_arrays(worn, arrays)
	_bake.part(worn, Mats.vc_variant(Mats.paving("road_paint")), local, null, false, _at)


## An oil stain soaked into the road at `c` (in the piece), `radius` across
## (x and z) and as thick as `strength` at its heart: a ragged disc whose
## vertex alpha falls from the heart to nothing at its rim, laid on the
## ground, the pattern breaking up its edge (Mats "oil").
func _stain(c: Vector3, radius: Vector2, strength: float) -> void:
	const SEGMENTS := 12
	var phase := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
	var amp := Vector3(rng.randf_range(0.08, 0.2), rng.randf_range(0.05, 0.16), rng.randf_range(0.03, 0.1))
	var xf := _at * Transform3D(Basis.IDENTITY, c)
	var at := func(a: float, k: float) -> Vector3:
		var r := k * (1.0 + amp.x * sin(a + phase.x) + amp.y * sin(2.0 * a + phase.y) + amp.z * sin(3.0 * a + phase.z))
		var v := Vector3(cos(a) * radius.x * r, 0.0, sin(a) * radius.y * r)
		v.y = world.terrain.landform.height(xf * v) - _at.origin.y - c.y + 0.047
		return v
	var heart: Vector3 = at.call(0.0, 0.0)
	var mid := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in SEGMENTS:
		var a := TAU * i / SEGMENTS
		mid.append(at.call(a, 0.45))
		rim.append(at.call(a, 1.0))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var heavy := Color(1, 1, 1, strength)
	var thin := Color(1, 1, 1, strength * 0.75)
	var none := Color(1, 1, 1, 0.0)
	for i in SEGMENTS:
		var j := (i + 1) % SEGMENTS
		verts.append_array([heart, mid[i], mid[j], mid[i], rim[j], mid[j], mid[i], rim[i], rim[j]])
		cols.append_array([heavy, thin, thin, thin, none, thin, thin, none, none])
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshArrays.keep_arrays(mesh, arrays)
	_bake.part(mesh, Mats.paving("oil"), Transform3D(Basis.IDENTITY, c), null, false, _at)


func _leaf(r: float, p: Vector3, col: Color, shadow := true) -> void:
	_bake.part(Res.foliage_cards(false), Mats.leaf_cards(false), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), p), col, shadow, _at)


## A straight member between two local points (legs, braces, chains, rails).
func _beam(a: Vector3, b: Vector3, t: float, kind: String, col: Variant = null, shadow := true) -> void:
	var d := b - a
	var span := d.length()
	if span < 0.001:
		return
	var y := d / span
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_m(Res.box(Vector3(t, span, t)), kind, Vector3.ZERO, col, Vector3.ZERO, shadow, false, Transform3D(Basis(x, y, z), (a + b) * 0.5))


func _make(h: Node3D, kind: String, ex: Variant) -> void:
	match kind:
		"road_gravel":
			_make_road_gravel()
		"road_marker":
			_m(Res.box(Vector3(0.12, 0.95, 0.16)), "paint", Vector3(0, 0.475, 0), Color(0.73, 0.72, 0.65))
			_m(Res.box(Vector3(0.125, 0.22, 0.165)), "metal_dark", Vector3(0, 0.73, 0), Color(0.06, 0.065, 0.06))
			for side: float in [-1.0, 1.0]:
				_m(Res.box(Vector3(0.01, 0.1, 0.07)), "paint", Vector3(side * 0.067, 0.73, 0), Color(0.82, 0.25, 0.06) if side > 0 else Color(0.85, 0.86, 0.78), Vector3.ZERO, false)
		"alpine_stones":
			_make_alpine_stones(ex)
		"desert_stones":
			_make_alpine_stones(ex, Color(0.6, 0.54, 0.44))
		"oil_well", "oil_pipe", "oil_tank", "oil_tower", "oil_drums", "oil_tyres":
			var small := kind in ["oil_drums", "oil_tyres"]
			var ok := BuildingKit.baked(_fine_bake if small else _bake, rng, _at)
			if kind == "oil_pipe":
				# (each length runs from the ground at one end to the ground at the
				# other, so they meet)
				var end := Vector3(BuildingOilfield.SPAN * 0.5, 0, 0)
				ok = ok.moved(BuildingOilfield.lie(world.ground_y(_at * -end) - _at.origin.y, world.ground_y(_at * end) - _at.origin.y))
			BuildingOilfield.make(ok, kind, float(ex), rng)
		"desert_scrub":
			# camel thorn: a low cushion of dry twigs
			BuildingFront.scrub(BuildingKit.baked(_bake, rng, _at), float(ex), rng)
		"alpine_scrub":
			var factor := float(ex)
			for i in rng.randi_range(3, 6):
				var p := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * factor
				p.y = world.ground_y(_at * p) - _at.origin.y - 0.08
				var r := rng.randf_range(0.22, 0.55) * factor
				_leaf(r, p + Vector3(0, r * 0.35, 0), Res.vary(Color(0.19, 0.25, 0.10), 0.1, rng), false)
		"yard":
			var size: Vector3 = ex
			_m(Res.box(size), "turf", Vector3(0, size.y * 0.5, 0), null, Vector3.ZERO, false, true)
		"walk":
			var s: Vector3 = ex
			_m(Res.box(s), "pavement", Vector3(0, s.y * 0.5, 0), null, Vector3.ZERO, false, true)
		"curb":
			var s: Vector3 = ex
			_m(Res.box(s), "curbstone", Vector3(0, s.y * 0.5, 0), null, Vector3.ZERO, false, true)
		"walk_corner":
			_walk_corner(ex)
		"walk_crossing", "curb_crossing":
			var s: Vector3 = ex[0]
			var local := Transform3D(Basis.IDENTITY, Vector3(0, s.y * 0.5, 0))
			var mesh := _paving_mesh(Res.box(s), local, ex[1])
			_m(mesh, "pavement" if kind == "walk_crossing" else "curbstone", local.origin, null, Vector3.ZERO, false, true)
		"junction":
			var s: Vector3 = ex
			# (2 mm thick: its sides mustn't draw an outline on the road)
			var local := Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0))
			var middle := _junction_mark(s)
			var mark := func(v: Vector3) -> Vector2:
				return Vector2(v.x, v.z) + middle
			_m(_marked(_paving_mesh(Res.box(Vector3(s.x, 0.002, s.z)), local), mark), "asphalt", local.origin, null, Vector3.ZERO, false, true)
		"zebra":
			_make_zebra(ex)
		"bays":
			_make_bays(ex)
		"lane_edge":
			# the solid line down a main street marking its parking lane off from
			# the traffic (TownGen._lane_lines), as worn as the bays' paint, and
			# more in places, where cars pulling in and out run over it
			var phase := Vector2(rng.randf() * TAU, rng.randf() * TAU)
			var wear := func(v: Vector3) -> float:
				return 0.05 + 0.2 * sin(v.x * 0.55 + phase.x) + 0.15 * sin(v.x * 1.7 + phase.y)
			_worn_paint(Vector3(float(ex), 0.01, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, 0.044, 0)), Color(0.74, 0.73, 0.69), wear)
		"street_wide":
			pass  # (how wide a main street is: the road itself is drawn that wide, Atmosphere.make_road_mesh)
		"stop_line":
			# where the traffic stops at a junction or the lights (TownGen.
			# crossings): a broad bar across its lane, the paint as old as the
			# lane lines'
			_m(Res.box(Vector3(float(ex), 0.01, 0.3)), "road_paint", Vector3(0, 0.044, 0), Color(0.86, 0.86, 0.82), Vector3.ZERO, false, true)
		"tactile":
			_make_tactile(ex)
		"buildout":
			_make_buildout(ex)
		"sign_park":
			# (BuildingKerbside)
			BuildingKerbside.parking_sign(BuildingKit.baked(_bake, rng, _at))
		"pay_station":
			# (BuildingKerbside)
			BuildingKerbside.pay_station(BuildingKit.baked(_bake, rng, _at))
		"lamp":
			_make_lamp(h, ex)
		"lamp_deco":
			# the square's lanterns (BuildingKerbside)
			BuildingKerbside.lantern_post(BuildingKit.baked(_bake, rng, _at))
			_lens(h, Vector3(0.26, 0.42, 0.26), Vector3(0, 4.3, 0))
		"pole":
			# the overhead line's timber pole, now and then with its transformer
			# (BuildingUtility; the wires are strung from its insulators below)
			BuildingUtility.pole(BuildingKit.baked(_bake, rng, _at), ex == 1, rng)
			if ex is int and ex == BuildingNest.ON_POLE:
				# out in the country a big bird has built on its crossarm
				# (BuildingNest): the heap in the chunk, the loose sticks in
				# its fine detail, which fades out a little way off
				BuildingNest.nest(BuildingKit.baked(_bake, rng, _at), BuildingKit.baked(_fine_bake, rng, _at), _at.origin)
		"hydrant":
			# (BuildingKerbside)
			BuildingKerbside.hydrant(BuildingKit.baked(_bake, rng, _at))
		"bin":
			# (BuildingStreet)
			BuildingStreet.litter_bin(BuildingKit.baked(_bake, rng, _at))
		"bench":
			_bench(Vector3.ZERO)
		"sign_stop":
			# (BuildingKerbside)
			BuildingKerbside.stop_sign(BuildingKit.baked(_bake, rng, _at), rng)
		"sign_town":
			# (BuildingStreet)
			BuildingStreet.town_sign(BuildingKit.baked(_bake, rng, _at), rng)
		"bus_stop":
			# (BuildingStreet)
			BuildingStreet.bus_shelter(BuildingKit.baked(_bake, rng, _at), rng)
		"fuel_canopy":
			# a filling station's canopy over its pumps (BuildingRoadside): its
			# brand, and its size along the road and deep
			var fc: Vector3 = ex
			BuildingRoadside.canopy(BuildingKit.baked(_bake, rng, _at), int(fc.x), fc.y, fc.z, rng)
		"fuel_island":
			BuildingRoadside.island(BuildingKit.baked(_bake, rng, _at), int(ex), rng)
			# (where the cars stand to fill up, the drips of years)
			for z: float in [-1.9, 1.9]:
				for i: int in rng.randi_range(1, 2):
					_stain(Vector3(rng.randf_range(-2.0, 2.0), 0, z + rng.randf_range(-0.3, 0.3)), Vector2(rng.randf_range(0.5, 1.0), rng.randf_range(0.35, 0.6)), rng.randf_range(0.3, 0.6))
		"fuel_pylon":
			BuildingRoadside.pylon(BuildingKit.baked(_bake, rng, _at), int(ex), rng)
		"fuel_shopfront":
			# the station shop's brand fascia and door canopy: its brand, its width
			var sf: Vector2 = ex
			BuildingRoadside.shopfront(BuildingKit.baked(_bake, rng, _at), int(sf.x), sf.y)
		"fuel_kit":
			# a forecourt's odds and ends: its brand, which
			var fk2: Vector2 = ex
			BuildingRoadside.kit(BuildingKit.baked(_bake, rng, _at), int(fk2.x), int(fk2.y), rng)
		"forecourt":
			_make_forecourt(ex)
		"planter":
			# (BuildingStreet)
			BuildingStreet.planter(BuildingKit.baked(_bake, rng, _at), rng)
		"bollard":
			# a cast-iron bollard where the square meets the streets (BuildingFittings)
			BuildingFittings.bollard(BuildingKit.baked(_bake, rng, _at), Vector3.ZERO)
		"fountain":
			_make_fountain(h)
		"statue":
			# the war memorial (BuildingSquare): a bronze soldier on his
			# pedestal, or (1) an obelisk
			BuildingSquare.memorial(BuildingKit.baked(_bake, rng, _at), ex == 1, rng)
		"flagpole":
			_m(Res.cyl(0.045, 0.07, 8.0, 8), "steel", Vector3(0, 4.0, 0))
			# the town's own colours
			_m(Res.box(Vector3(1.6, 1.0, 0.02)), "fabric", Vector3(0.84, 7.25, 0), Color(0.86, 0.85, 0.8))
			_m(Res.box(Vector3(0.5, 1.0, 0.03)), "fabric", Vector3(0.29, 7.25, 0), Color(0.2, 0.42, 0.3))
			_m(Res.box(Vector3(1.1, 0.16, 0.03)), "fabric", Vector3(1.09, 7.25, 0), Color(0.62, 0.16, 0.12))
		"stall":
			# a market stall (BuildingSquare): its striped canopy, the produce
			BuildingSquare.stall(BuildingKit.baked(_bake, rng, _at), int(ex) if ex != null else 0, rng)
		"transformer":
			# the electricity board's cabinet (BuildingKerbside)
			BuildingKerbside.cabinet(BuildingKit.baked(_bake, rng, _at))
		"awning":
			# a shop's front (BuildingShops): its fascia and name, the awning
			var a3: Vector3 = ex
			# (a3.y the house's colour index and one, so the fascia matches the
			# shopfront under it: 0 for none)
			BuildingShops.front(BuildingKit.baked(_bake, rng, _at), a3.x, int(a3.z), rng, int(a3.y) - 1)
		"wares":
			# what the shop puts out on the pavement
			BuildingShops.wares(BuildingKit.baked(_bake, rng, _at), int(ex), rng)
		"fence":
			_fence(ex)
		"garden":
			_make_garden(ex)
		"clothesline":
			for x: float in [-2.0, 2.0]:
				_m(Res.box(Vector3(0.07, 1.9, 0.07)), "wood", Vector3(x, 0.95, 0))
				_m(Res.box(Vector3(0.06, 0.06, 0.9)), "wood", Vector3(x, 1.85, 0))
			for z: float in [-0.35, 0.35]:
				_sag(h.transform * Vector3(-2.0, 1.85, z), h.transform * Vector3(2.0, 1.85, z), 0.15)
				for i in rng.randi_range(2, 3):
					_m(Res.box(Vector3(rng.randf_range(0.4, 0.7), rng.randf_range(0.5, 0.75), 0.02)), "fabric", Vector3(-1.4 + i * 1.1 + rng.randf_range(-0.2, 0.2), 1.45, z), CANVAS[rng.randi() % CANVAS.size()].lightened(0.25), Vector3.ZERO, false)
		"bins", "pots", "woodpile", "garden_set", "kennel", "bike", "shed", "trampoline", "graves":
			_make_yard_item(kind, ex)
		"traffic_light", "phone_box", "post_box", "ad_column", "hoarding", "street_name", "belongings":
			_make_street_item(kind, ex)
		"front_clods", "front_rubbish", "front_tubes", "front_tools", "front_sacks", "front_planks", "front_logs", "front_boxes", "front_sheet", \
		"front_net", "front_tarp", "front_roof", "front_stump", "front_fallen", "front_brush", "front_pole", "front_scrub":
			_make_front_item(h, kind, ex)
		"trough", "plough", "harrow", "churn_stand", "hen_house", "barrow":
			_make_farm_item(kind, ex)
		"mailbox":
			# a farm's or a cottage's mailbox on its post (BuildingKerbside)
			BuildingKerbside.mailbox(BuildingKit.baked(_bake, rng, _at), [Color(0.2, 0.35, 0.25), Color(0.6, 0.15, 0.12), Color(0.15, 0.25, 0.45), Color(0.12, 0.12, 0.12)][rng.randi() % 4], rng.randf() < 0.3)
		"soft":
			# a playground's poured rubber floor and its edging (BuildingPlay),
			# worn where its equipment stands (the lot, a metre wider and
			# deeper, laid out as TownGen lays it; y says which way into the lot
			# runs here)
			var s2: Vector3 = ex
			var lot := Vector2(s2.x + 1.0, s2.z + 1.0)
			BuildingPlay.surfacing(BuildingKit.baked(_bake, rng, _at), lot.x, lot.y, TownGen.playground_layout(lot.x, lot.y), -1.0 if s2.y < 0.0 else 1.0, rng)
		"swing":
			# (BuildingPlay)
			BuildingPlay.swings(BuildingKit.baked(_bake, rng, _at), PAINT[rng.randi() % PAINT.size()], rng.randf() < 0.6)
		"slide":
			# (BuildingPlay)
			# (its panels never the frame's colour)
			var frame := rng.randi() % PAINT.size()
			BuildingPlay.slide(BuildingKit.baked(_bake, rng, _at), PAINT[frame], PAINT[(frame + 1 + rng.randi() % (PAINT.size() - 1)) % PAINT.size()])
		"climber":
			# (BuildingPlay)
			BuildingPlay.climber(BuildingKit.baked(_bake, rng, _at), PAINT[rng.randi() % PAINT.size()])
		"seesaw":
			# (BuildingPlay)
			BuildingPlay.seesaw(BuildingKit.baked(_bake, rng, _at), PAINT[rng.randi() % PAINT.size()])
		"sandbox":
			# (BuildingPlay)
			BuildingPlay.sandpit(BuildingKit.baked(_bake, rng, _at), rng)
		"roundabout":
			# (BuildingPlay)
			# (its deck in two of the colours, a different pair from town to town)
			var deck := rng.randi() % PAINT.size()
			BuildingPlay.roundabout(BuildingKit.baked(_bake, rng, _at), [PAINT[deck], PAINT[(deck + 1 + rng.randi() % (PAINT.size() - 1)) % PAINT.size()]])
		"spring_rider":
			# (BuildingPlay)
			BuildingPlay.spring_rider(BuildingKit.baked(_bake, rng, _at), int(ex) if ex != null else 0, rng)
		"water_tower":
			# the town's water tower (BuildingLandmarks)
			BuildingLandmarks.water_tower(BuildingKit.baked(_bake, rng, _at), rng)
		"hay":
			# round bales by a farm (BuildingFarm): straw, or now and then silage
			# wrapped in film
			BuildingFarm.bales(BuildingKit.baked(_bake, rng, _at), int(ex) if ex != null else 1, rng.randf() < 0.35, rng)
		"drive":
			var d2: Vector3 = ex
			_m(Res.box(Vector3(d2.x, 0.03, d2.z)), "concrete_floor", Vector3(0, 0.015, 0), Color(0.46, 0.45, 0.42), Vector3.ZERO, false, true)
			# Saw-cut joints let the concrete shrink in slabs instead of cracking at random.
			var slabs := maxi(1, ceili(d2.z / 3.0))
			for joint in range(1, slabs):
				_m(Res.box(Vector3(d2.x, 0.004, 0.018)), "concrete_floor", Vector3(0, 0.032, -d2.z * 0.5 + joint * d2.z / slabs), Color(0.18, 0.17, 0.15), Vector3.ZERO, false, true)
		"path":
			var p2: Vector3 = ex
			_m(Res.box(Vector3(p2.x, 0.03, p2.z)), "pavement", Vector3(0, 0.02, 0), Color(0.56, 0.53, 0.47), Vector3.ZERO, false, true)
		"pave":
			var pv: Vector3 = ex
			_m(Res.box(Vector3(pv.x, 0.1, pv.z)), "square_paving", Vector3(0, 0.05, 0), Color(0.56, 0.535, 0.49), Vector3.ZERO, false, true)
		"lot_pave":
			_make_lot_pave(ex)
		"road_seal":
			_make_road_seal(ex)
		"crop":
			pass  # (the ground paints a field: FieldMap)


func _make_road_gravel() -> void:
	var coarse := _bake
	_bake = _fine_bake
	for i in 28:
		var p := Vector3(rng.randf_range(-2.4, 2.4), 0, rng.randf_range(-0.28, 0.28))
		var r := rng.randf_range(0.025, 0.065)
		var shape := Vector3(1.3, 0.45, 0.9) * r
		p.y = world.ground_y(_at * p) - _at.origin.y + shape.y * 0.2
		_m(Res.alpine_stone(i), "alpine_stone", Vector3.ZERO, Res.vary(Color(0.36, 0.35, 0.32), 0.18, rng), Vector3.ZERO, false, false,
			Mats.place(p, Vector3(0.1, rng.randf() * TAU, -0.15), shape))
	_bake = coarse


func _make_alpine_stones(ex: Variant, tone := Color(0.32, 0.335, 0.35)) -> void:
	var factor := float(ex)
	var coarse := _bake
	for i in 16:
		var fine := i >= 6
		_bake = _fine_bake if fine else coarse
		var p := Vector3(rng.randf_range(-1.8, 1.8), 0, rng.randf_range(-1.8, 1.8)) * factor
		var r := rng.randf_range(0.08, 0.20) if fine else rng.randf_range(0.28, 0.85)
		r *= factor
		var shape := Vector3(1.7, 0.35, 1.1) if i % 3 == 0 else Vector3(1.0, 0.8, 0.9)
		p.y = world.ground_y(_at * p) - _at.origin.y + r * shape.y * 0.25
		_m(Res.alpine_stone(i), "alpine_stone", Vector3.ZERO, Res.vary(tone, 0.12, rng), Vector3.ZERO, false, false,
			Mats.place(p, Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, 0.15), shape * r))
	_bake = coarse


func _make_zebra(ex: Variant) -> void:
	var wd := float(ex)
	var n := maxi(6, roundi(wd / 0.9))  # (stripes about as wide as the gaps between them, however wide the street)
	# The centre line stops short of a crossing: the same asphalt as the
	# road (it's laid in world space, so it joins without a seam) over it.
	# (2 mm thick: its sides mustn't show as lines on the road)
	_m(Res.box(Vector3(6.6, 0.002, 0.5)), "asphalt", Vector3(0, 0.035, 0), null, Vector3.ZERO, false, true)
	for i in n:
		var z := -wd * 0.5 + (i + 0.5) * wd / n
		var local := Transform3D(Basis.IDENTITY, Vector3(0, 0.044, z))
		# (its street's kerbs are a hand's breadth past the outer stripes: TownGen)
		var mark := func(v: Vector3) -> Vector2:
			return _kerb_mark(wd * 0.5 + 0.2 - absf(z + v.z))
		_m(_marked(_paving_mesh(Res.box(Vector3(2.6, 0.01, wd / n * 0.5)), local), mark), "road_paint", local.origin, Color(0.95, 0.95, 0.93), Vector3.ZERO, false, true)


func _make_bays(ex: Variant) -> void:
	# A parking bay in a main street's parking lane (TownGen.kerbside),
	# the lane's width: the line across its near end, and its far end too
	# when it's the last of its run, from the lane's own line (`ex.y` says
	# which side that is) to a hand short of the kerb. (The paint is older
	# than the zebras', and some lines older than others.) Every car that
	# has parked here ran its wheels over the end of the line by the lane,
	# so it's worn most there; and they have dripped oil, a faint stain
	# spread down the bay where they stand and darker drips under their
	# engines, and the grit and leaves the rain washes to the kerb lie in
	# the gutter along it.
	var bay: Vector3 = ex
	var paint := Color(0.74, 0.73, 0.69)
	var lane_side := bay.y * TownGen.BAY_W * 0.5
	for x: float in ([-0.5, 0.5] if bay.z > 0.5 else [-0.5]):
		var age := rng.randf_range(0.0, 0.25)
		var run_over := rng.randf_range(0.3, 0.65)
		var wear := func(v: Vector3) -> float:
			var t := clampf(1.0 - absf(v.z + bay.y * 0.125 - lane_side) / 1.4, 0.0, 1.0)
			return age + run_over * t * t
		_worn_paint(Vector3(0.1, 0.01, TownGen.BAY_W - 0.25), Transform3D(Basis.IDENTITY, Vector3(bay.x * x, 0.044, bay.y * 0.125)), paint, wear, true,
			func(v: Vector3) -> Vector2: return _kerb_mark(TownGen.BAY_W * 0.5 + 0.125 + v.z * bay.y))
	var middle := -bay.y * 0.1  # (a car stands nearer the kerb than the lane)
	if rng.randf() < 0.9:
		_stain(Vector3(rng.randf_range(-0.4, 0.4), 0.0, middle + rng.randf_range(-0.1, 0.1)), Vector2(rng.randf_range(2.3, 2.9), rng.randf_range(0.75, 0.95)), rng.randf_range(0.16, 0.26))
	_stain(Vector3(rng.randf_range(-0.3, 0.3), 0.0, -lane_side * 0.82), Vector2(bay.x * 0.55, rng.randf_range(0.22, 0.32)), rng.randf_range(0.22, 0.34))
	for i: Variant in [0, 1, 1, 2, 2, 3][rng.randi() % 6]:
		var r := rng.randf_range(0.12, 0.38)
		var end := 1.0 if rng.randf() < 0.5 else -1.0
		_stain(Vector3(end * rng.randf_range(0.5, 1.8), 0.0, middle + rng.randf_range(-0.3, 0.3)), Vector2(r * rng.randf_range(0.8, 1.4), r * rng.randf_range(0.7, 1.1)), rng.randf_range(0.65, 1.0))


func _make_tactile(ex: Variant) -> void:
	# blistered paving behind a dropped kerb at a zebra (TownGen.
	# crossings): buff slabs 0.4 m square on the lowered pavement, each
	# studded with six rows of six domes (Mats "tactile" draws them, on
	# a grid fixed in the world: the slabs are laid on that grid, at
	# most a few centimetres off where the pad was put, so every slab
	# has its rows whole)
	var pad: Vector3 = ex
	var nx := maxi(1, roundi(pad.x / 0.4))
	var nz := maxi(1, roundi(pad.z / 0.4))
	var corner := _at * Vector3(-pad.x * 0.5, 0.0, -pad.z * 0.5)
	var snap := Vector3(roundf(corner.x * 15.0) / 15.0 - corner.x, 0.0, roundf(corner.z * 15.0) / 15.0 - corner.z)
	var shift := _at.basis.inverse() * snap
	shift.y = 0.0
	for i in nx:
		for j in nz:
			var c := Vector3((i + 0.5) * pad.x / nx - pad.x * 0.5, 0.0, (j + 0.5) * pad.z / nz - pad.z * 0.5) + shift
			var tone := Res.vary(Color(0.6, 0.53, 0.4), 0.025, rng)
			_m(Res.box(Vector3(pad.x / nx - 0.012, 0.016, pad.z / nz - 0.012)), "tactile", c + Vector3(0, 0.038, 0), tone, Vector3.ZERO, false, true)


func _make_buildout(ex: Variant) -> void:
	# a kerb build-out across a main street's parking lane at the end of
	# a run of bays (TownGen._buildouts): the pavement brought out to
	# the lane's line and kerbed on its three sides (`ex.z` says which
	# way, in its frame, the road lies), and in it the street tree's pit
	# under a cast-iron grate of bars
	var bo: Vector3 = ex
	_m(Res.box(Vector3(bo.x, 0.12, bo.y)), "pavement", Vector3(0, 0.06, 0), null, Vector3.ZERO, false, true)
	_m(Res.box(Vector3(bo.x, 0.17, 0.18)), "curbstone", Vector3(0, 0.085, bo.z * (bo.y * 0.5 - 0.09)), null, Vector3.ZERO, false, true)
	for x: float in [-1.0, 1.0]:
		_m(Res.box(Vector3(0.18, 0.17, bo.y - 0.18)), "curbstone", Vector3(x * (bo.x * 0.5 - 0.09), 0.085, -bo.z * 0.09), null, Vector3.ZERO, false, true)
	_m(Res.box(Vector3(1.0, 0.01, 1.0)), "earth", Vector3(0, 0.118, 0), Color(0.16, 0.12, 0.08), Vector3.ZERO, false)
	var iron := Color(0.14, 0.13, 0.12)
	for e: float in [-0.48, 0.48]:
		_m(Res.box(Vector3(1.0, 0.025, 0.05)), "steel", Vector3(0, 0.125, e), iron, Vector3.ZERO, false)
		_m(Res.box(Vector3(0.05, 0.025, 1.0)), "steel", Vector3(e, 0.125, 0), iron, Vector3.ZERO, false)
	for i in 7:
		var z := -0.36 + i * 0.12
		if absf(z) < 0.2:
			for x: float in [-0.3, 0.3]:
				_m(Res.box(Vector3(0.26, 0.02, 0.035)), "steel", Vector3(x, 0.124, z), iron, Vector3.ZERO, false)
		else:
			_m(Res.box(Vector3(0.9, 0.02, 0.035)), "steel", Vector3(0, 0.124, z), iron, Vector3.ZERO, false)


func _make_lamp(h: Node3D, ex: Variant) -> void:
	# a street lamp (BuildingKerbside): a village's on a wooden pole, or a
	# town's steel column; its lens glows where its head hangs
	var lk := BuildingKit.baked(_bake, rng, _at)
	if ex == 1:
		BuildingKerbside.pole_lamp(lk)
		_lens(h, Vector3(0.36, 0.04, 0.36), Vector3(1.0, 5.33, 0))
	else:
		BuildingKerbside.column(lk)
		_lens(h, Vector3(0.52, 0.04, 0.24), Vector3(1.44, 6.05, 0))


func _make_fountain(h: Node3D) -> void:
	# the square's fountain (BuildingStreet), its water drawn on its own
	BuildingStreet.fountain(BuildingKit.baked(_bake, rng, _at))
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.1, 0.18, 0.19)
	water.roughness = 0.05
	water.metallic_specular = 0.9
	Res.mi(h, Res.cyl(2.25, 2.25, 0.04, 24), water, Vector3(0, 0.44, 0), Vector3.ZERO, false)
	Res.mi(h, Res.cyl(0.92, 0.92, 0.03, 20), water, Vector3(0, 1.88, 0), Vector3.ZERO, false)
	Res.mi(h, Res.cyl(0.46, 0.46, 0.03, 16), water, Vector3(0, 2.68, 0), Vector3.ZERO, false)


func _make_garden(ex: Variant) -> void:
	var g: Vector3 = ex
	_m(Res.box(Vector3(g.x, 0.05, g.z)), "earth", Vector3(0, 0.025, 0), null, Vector3.ZERO, false)
	var rows := maxi(1, int(g.z / 0.75))
	var per := maxi(1, int(g.x / 0.55))
	var leaf: Color = [Color(0.3, 0.5, 0.2), Color(0.42, 0.55, 0.22), Color(0.25, 0.42, 0.25)][rng.randi() % 3]
	for r in rows:
		for k in per:
			if rng.randf() < 0.85:
				_leaf(rng.randf_range(0.15, 0.24), Vector3(-g.x * 0.5 + (k + 0.5) * g.x / per, 0.13, -g.z * 0.5 + (r + 0.5) * g.z / rows), leaf, false)


func _make_yard_item(kind: String, ex: Variant) -> void:
	# what people keep round their houses (BuildingYards)
	var yk := BuildingKit.baked(_bake, rng, _at)
	match kind:
		"bins":
			BuildingYards.bins(yk, int(ex) / 10, BuildingYards.BIN_COLS[int(ex) % 10 % BuildingYards.BIN_COLS.size()])
		"pots":
			BuildingYards.pots(yk, int(ex), rng)
		"woodpile":
			BuildingYards.woodpile(yk, float(ex), rng)
		"garden_set":
			BuildingYards.garden_set(yk, rng, int(ex) == 1)
		"kennel":
			BuildingYards.kennel(yk, [Color(0.45, 0.32, 0.2), Color(0.25, 0.35, 0.25), Color(0.6, 0.55, 0.45)][rng.randi() % 3])
		"bike":
			BuildingYards.bicycle(yk, BuildingYards.BIKE_COLS[int(ex) % BuildingYards.BIKE_COLS.size()])
		"graves":
			BuildingYards.graves(yk, int(ex), rng)
		"shed":
			BuildingYards.shed(yk, BuildingYards.SHEDS[int(ex) % BuildingYards.SHEDS.size()], rng)
		"trampoline":
			BuildingYards.trampoline(yk, BuildingYards.PADS[int(ex) % BuildingYards.PADS.size()])


func _make_street_item(kind: String, ex: Variant) -> void:
	# the street's furniture beyond its lamps and poles (BuildingStreet)
	var sk := BuildingKit.baked(_bake, rng, _at)
	match kind:
		"traffic_light":
			BuildingStreet.traffic_light(sk, float(ex), rng)
		"phone_box":
			BuildingStreet.phone_box(sk, [Color(0.7, 0.1, 0.08), Color(0.22, 0.3, 0.24), Color(0.42, 0.44, 0.46)][int(ex) % 3], rng)
		"post_box":
			BuildingStreet.post_box(sk)
		"ad_column":
			BuildingStreet.ad_column(sk, rng)
		"hoarding":
			BuildingStreet.hoarding(sk, float(ex), rng)
		"street_name":
			BuildingStreet.street_name(sk, rng)
		"belongings":
			BuildingStreet.belongings(sk, rng)


func _make_farm_item(kind: String, ex: Variant) -> void:
	# a farmyard's kit (BuildingFarm)
	var fk := BuildingKit.baked(_bake, rng, _at)
	match kind:
		"trough":
			BuildingFarm.trough(fk, rng)
		"plough":
			BuildingFarm.plough(fk, rng)
		"harrow":
			BuildingFarm.harrow(fk, rng)
		"churn_stand":
			BuildingFarm.churn_stand(fk, rng)
		"hen_house":
			BuildingFarm.hen_house(fk, rng)
		"barrow":
			BuildingFarm.barrow(fk, int(ex) if ex != null else 0)


## A country road sealed where it passes a filling station: asphalt over the
## gravel `ex.x` long and `ex.z` wide, its ends ragged where the gravel takes
## over again, a dashed centre line and the edge lines.
func _make_road_seal(ex: Variant) -> void:
	# (along the road its local x, TownGen.yaw_along)
	var rs: Vector3 = ex
	var white := Color(0.92, 0.92, 0.88)
	_m(Res.box(Vector3(rs.x - 4.0, 0.035, rs.z)), "asphalt", Vector3(0, 0.02, 0), null, Vector3.ZERO, false, true)
	# (its ends laid in short, uneven tongues: the seal gave out unevenly)
	for e: float in [-1.0, 1.0]:
		var bands := 5
		for i: int in bands:
			var z := -rs.z * 0.5 + (i + 0.5) * rs.z / bands
			var reach := rng.randf_range(0.4, 2.0)
			_m(Res.box(Vector3(reach, 0.034, rs.z / bands + 0.05)), "asphalt", Vector3(e * ((rs.x - 4.0) * 0.5 + reach * 0.5 - 0.02), 0.019, z), null, Vector3.ZERO, false, true)
	var dashes := int((rs.x - 8.0) / 6.0)
	for i: int in dashes:
		var x := -(rs.x - 8.0) * 0.5 + (i + 0.5) * (rs.x - 8.0) / dashes
		_m(Res.box(Vector3(3.0, 0.01, 0.12)), "road_paint", Vector3(x, 0.042, 0), white, Vector3.ZERO, false, true)
	for sz: float in [-1.0, 1.0]:
		_m(Res.box(Vector3(rs.x - 8.0, 0.01, 0.1)), "road_paint", Vector3(0, 0.042, sz * (rs.z * 0.5 - 0.35)), white, Vector3.ZERO, false, true)


func _make_front_item(h: Node3D, kind: String, ex: Variant) -> void:
	# what lies about a front line (BuildingFront): the small things with the
	# fine work, which isn't drawn from far off
	var small := kind in ["front_clods", "front_rubbish", "front_tubes", "front_tools", "front_sacks"]
	var k := BuildingKit.baked(_fine_bake if small else _bake, rng, _at)
	match kind:
		"front_clods":
			BuildingFront.clods(k, ex, rng)
		"front_rubbish":
			BuildingFront.rubbish(k, rng)
		"front_tubes":
			BuildingFront.tubes(k, rng)
		"front_tools":
			BuildingFront.tools(k, rng)
		"front_sacks":
			BuildingFront.sacks(k, rng)
		"front_planks":
			BuildingFront.planks(k, rng)
		"front_logs":
			BuildingFront.logs(k, rng)
		"front_boxes":
			BuildingFront.boxes(k, rng)
		"front_sheet":
			BuildingFront.sheet(k, rng)
		"front_net":
			BuildingFront.cover(h, k, false, rng)
		"front_tarp":
			BuildingFront.cover(h, k, true, rng)
		"front_roof":
			BuildingFront.roof(k, float(ex), rng)
		"front_stump":
			BuildingFront.stump(k, float(ex), rng)
		"front_fallen":
			BuildingFront.fallen(k, float(ex), rng)
		"front_brush":
			BuildingFront.brush(k, rng)
		"front_pole":
			# (the thin ones between the planted trees)
			BuildingFront.trunk(k, float(ex), rng.randf_range(0.05, 0.085), 1.0 if rng.randf() < 0.55 else rng.randf_range(0.25, 0.75), rng)
		"front_scrub":
			BuildingFront.scrub(k, float(ex), rng)


func _make_lot_pave(ex: Variant) -> void:
	var lp: Vector3 = ex
	_m(Res.box(Vector3(lp.x, 0.04, lp.z)), "asphalt", Vector3(0, 0.025, 0), null, Vector3.ZERO, false, true)
	var slots := int(lp.x / 2.6)
	for i in slots + 1:
		var x := -lp.x * 0.5 + i * 2.6 + (lp.x - slots * 2.6) * 0.5
		_m(Res.box(Vector3(0.08, 0.005, 4.6)), "road_paint", Vector3(x, 0.05, lp.y * 2.6), Color(0.94, 0.94, 0.9), Vector3.ZERO, false, true)
	# kerbed on its three open sides; the side on the street is the way in
	for side: float in [-1.0, 1.0]:
		_m(Res.box(Vector3(0.15, 0.12, lp.z)), "curbstone", Vector3(side * (lp.x * 0.5 - 0.075), 0.06, 0), null, Vector3.ZERO, false, true)
	_m(Res.box(Vector3(lp.x, 0.12, 0.15)), "curbstone", Vector3(0, 0.06, lp.y * (lp.z * 0.5 - 0.075)), null, Vector3.ZERO, false, true)


## A filling station's apron (RoadsideStops._fuel lays the station out; the
## apron is BuildingRoadside.APRON_Z in from the road's verge line, which is
## `b` here): asphalt, kerbed along the back and sides, the kerbed verge
## islands along the road with the ways in and out between them, their
## arrows, the parking bays, the drain across it, the tank fills.
func _make_forecourt(ex: Variant) -> void:
	var fo: Vector3 = ex
	var b := Vector3(0, 0, -BuildingRoadside.APRON_Z)
	var white := Color(0.94, 0.94, 0.9)
	var yellow := Color(0.9, 0.72, 0.12)
	_m(Res.box(Vector3(fo.x, 0.04, fo.z)), "asphalt", Vector3(0, 0.025, 0), null, Vector3.ZERO, false, true)
	for side: float in [-1.0, 1.0]:
		_m(Res.box(Vector3(0.15, 0.12, fo.z)), "curbstone", Vector3(side * (fo.x * 0.5 - 0.075), 0.06, 0), null, Vector3.ZERO, false, true)
	_m(Res.box(Vector3(fo.x, 0.12, 0.15)), "curbstone", Vector3(0, 0.06, fo.z * 0.5 - 0.075), null, Vector3.ZERO, false, true)
	# the verge islands along the road, grassed inside their kerbs: a way in
	# on the left, out on the right
	for isl: Vector2 in [Vector2(-14.0, -10.0), Vector2(-3.0, 3.0), Vector2(11.0, 14.0)]:
		var cx := (isl.x + isl.y) * 0.5
		var wd := isl.y - isl.x
		_m(Res.box(Vector3(wd, 0.16, 1.4)), "curbstone", b + Vector3(cx, 0.08, -0.8), null, Vector3.ZERO, false, true)
		_m(Res.box(Vector3(wd - 0.3, 0.02, 1.1)), "turf", b + Vector3(cx, 0.165, -0.8), Color(0.42, 0.5, 0.26), Vector3.ZERO, false)
	for arrow: Vector3 in [Vector3(-6.6, 2.4, 1.0), Vector3(7.2, 2.4, -1.0)]:
		var tip := b + Vector3(arrow.x, 0.045, arrow.y + arrow.z * 1.2)
		_m(Res.box(Vector3(0.18, 0.01, 2.0)), "road_paint", b + Vector3(arrow.x, 0.044, arrow.y - arrow.z * 0.1), white, Vector3.ZERO, false, true)
		for s2: float in [-1.0, 1.0]:
			var r := Vector3(0, s2 * 0.6 * arrow.z, 0)
			_m(Res.box(Vector3(0.18, 0.01, 0.9)), "road_paint", tip - Basis.from_euler(r) * Vector3(0, 0, 0.4 * arrow.z), white, r, false, true)
	# the bays: before the shop's front, along the back
	for i: int in 4:
		_m(Res.box(Vector3(0.1, 0.01, 4.6)), "road_paint", b + Vector3(6.0 + i * 2.5, 0.044, 10.9), white, Vector3.ZERO, false, true)
		_m(Res.box(Vector3(0.1, 0.01, 4.6)), "road_paint", b + Vector3(-11.0 + i * 2.5, 0.044, 19.5), white, Vector3.ZERO, false, true)
	# the pavement along the shop's front
	_m(Res.box(Vector3(11.0, 0.12, 1.5)), "pavement", b + Vector3(5.0, 0.06, 13.95), null, Vector3.ZERO, false, true)
	_m(Res.box(Vector3(11.0, 0.13, 0.15)), "curbstone", b + Vector3(5.0, 0.065, 13.25), null, Vector3.ZERO, false, true)
	# the drain across the apron between the canopy and the shop
	_m(Res.box(Vector3(19.0, 0.012, 0.32)), "metal_dark", b + Vector3(-4.0, 0.046, 12.3), Color(0.12, 0.12, 0.12), Vector3.ZERO, false)
	# the tank fills beside the canopy, boxed in yellow
	BuildingRoadside.fills(BuildingKit.baked(_bake, rng, _at).at_point(b + Vector3(-12.2, 0, 7.5)), 4)
	for z: float in [5.0, 10.0]:
		_m(Res.box(Vector3(1.6, 0.01, 0.12)), "road_paint", b + Vector3(-12.2, 0.044, z), yellow, Vector3.ZERO, false, true)
	for x: float in [-13.0, -11.4]:
		_m(Res.box(Vector3(0.12, 0.01, 5.0)), "road_paint", b + Vector3(x, 0.044, 7.5), yellow, Vector3.ZERO, false, true)
	# stains where the cars wait to park
	for i: int in 3:
		_stain(b + Vector3(7.25 + i * 2.5, 0, 11.5), Vector2(0.6, 0.9), rng.randf_range(0.15, 0.4))


func _bench(o: Vector3) -> void:
	for x: float in [-0.8, 0.8]:
		_m(Res.box(Vector3(0.06, 0.45, 0.42)), "metal_dark", o + Vector3(x, 0.225, 0), null, Vector3.ZERO, false)
		_m(Res.box(Vector3(0.05, 0.45, 0.05)), "metal_dark", o + Vector3(x, 0.66, 0.21), null, Vector3.ZERO, false)
	for k in 3:
		_m(Res.box(Vector3(1.9, 0.04, 0.11)), "wood", o + Vector3(0, 0.46, -0.15 + k * 0.14), null, Vector3.ZERO, false)
	for k in 2:
		_m(Res.box(Vector3(1.9, 0.1, 0.035)), "wood", o + Vector3(0, 0.62 + k * 0.17, 0.22), null, Vector3(-0.15, 0, 0), false)


## A bay of fence (BuildingFences: the style, its run's variant and flags are
## packed in extra.z), climbing with the ground between its two posts.
func _fence(ex: Variant) -> void:
	var f: Vector3 = ex
	var y0 := 0.0
	var y1 := 0.0
	if _at != Transform3D.IDENTITY:  # (not a bay knocked down and falling)
		var geology: Landform = world.terrain.landform
		y0 = geology.height(_at * Vector3(-f.x * 0.5, 0, 0)) - _at.origin.y
		y1 = geology.height(_at * Vector3(f.x * 0.5, 0, 0)) - _at.origin.y
	BuildingFences.bay(BuildingKit.baked(_bake, rng, _at), f.x, f.y, int(f.z), y0, y1)


# --- wires ----------------------------------------------------------------------------

func _build_wires() -> void:
	_wires = PackedVector3Array()
	for wi: Variant in _wire_items:
		if wi.size() > 4:
			continue  # its pole is down
		var args: Array = wi[3]
		if wi[2] == "wire":
			_wire(args[0], args[1], args[2])
		else:
			_sag(args[0], args[1], 0.35)
	if _wire_mi:
		_wire_mi.queue_free()
		_wire_mi = null
	if _wires.is_empty():
		return
	_wire_mi = _lines_mi(_wires)
	add_child(_wire_mi)


var _line_mat: StandardMaterial3D


func _lines_mi(v: PackedVector3Array) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	if not _line_mat:
		_line_mat = StandardMaterial3D.new()
		_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_line_mat.albedo_color = Color(0.03, 0.03, 0.03)
		# (a line is drawn a pixel wide however far off: a distant street's wires
		# ran together into one thick black band across the country, where a real
		# wire is long gone from sight)
		_line_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		_line_mat.distance_fade_min_distance = 260.0
		_line_mat.distance_fade_max_distance = 50.0
	mi.material_override = _line_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _wire(a: Vector3, yaw_a: float, ex: Variant) -> void:
	var b: Vector3 = ex[0]
	var yaw_b := float(ex[1])
	var ba := Basis(Vector3.UP, yaw_a)
	var bb := Basis(Vector3.UP, yaw_b)
	var flip := -1.0 if (ba * Vector3.BACK).dot(bb * Vector3.BACK) < 0.0 else 1.0
	for z: float in [-0.8, 0.0, 0.8]:
		_sag(a + ba * Vector3(0, 7.66, z), b + bb * Vector3(0, 7.66, z * flip), 0.15 + a.distance_to(b) * 0.018)


func _sag(a: Vector3, b: Vector3, sag: float) -> void:
	var pts := BuildingWire.catenary(a, b, sag, 10)
	for i in range(1, pts.size()):
		_wires.append(pts[i - 1])
		_wires.append(pts[i])


## Lamp lenses glow (each chunk has its own glow mesh); at dusk, dawn and
## night the street lights cast real light (shadowless, so cheap). Follows
## changes of mood.
var _glow_mat: StandardMaterial3D
var _light_nodes := {}  # chunk key -> [OmniLight3D]
var _rev := -1  # the atmosphere's light_rev the lamps were last set for
var _lit := 0.0  # how bright the street lights burn now (0: off)
var _mood_t := 0.0
## How brightly the lamp lenses glow, and the street lights burn (none in
## daylight), by mood: blended while time passes, so they come on at dusk.
const LENS_GLOW := {"night": 6.0, "rain_night": 6.0, "dusk": 3.0, "rain_dusk": 4.0, "dawn": 3.0}
const STREET_LIGHT := {"night": 5.0, "rain_night": 5.0, "dusk": 2.2, "rain_dusk": 2.8, "dawn": 2.2}
## The street lights go off and on at this strength, as one mood blends into
## the next while time passes: well into the dusk, not with the sun still high.
const LIGHTS_ON := 1.8
## How strongly a lamp glows in a halo of the wet air round it, by mood: the
## rain after dark, when every drop near the bulb scatters its light (the dry
## night's air is too clear for more than the volumetric fog's faint glow).
const HALO := {"rain_dusk": 0.35, "rain_night": 0.5}
const HALO_SIZE := 4.5  # (metres across)
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float k = 0.0;
uniform vec3 col : source_color = vec3(1.0, 0.8, 0.55);
void vertex() {
	// (always turned to the eye)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	// a bright core falling off fast, then a wide faint skirt: the light the
	// drops nearest the bulb scatter, and the rest further out
	float r = length(UV * 2.0 - 1.0);
	float g = (exp(-r * r * 30.0) * 0.5 + exp(-r * 5.0) * 0.12) * (1.0 - smoothstep(0.7, 1.0, r));
	// (none right at the lens, where it would fog the whole view)
	g *= smoothstep(1.5, 5.0, -VERTEX.z);
	vec3 c = col * g * k;
	if (OUTPUT_IS_SRGB) { c = mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }
	ALBEDO = c;
}
"""
var _halo_mat: ShaderMaterial
var _halo_mesh: QuadMesh
var _halo := 0.0


func _apply_mood() -> void:
	var atmo: Atmosphere = world.atmo
	_glow_mat.emission_energy_multiplier = atmo.by_mood(LENS_GLOW, 0.25) if atmo else 0.25
	var lit := atmo.by_mood(STREET_LIGHT, 0.0) if atmo else 0.0
	if lit < LIGHTS_ON:
		lit = 0.0
	var was_on := _lit > 0.0
	var had_halo := _halo > 0.0
	_lit = lit
	_halo = (atmo.by_mood(HALO, 0.0) if atmo else 0.0) * lit / 5.0
	if _halo_mat:
		_halo_mat.set_shader_parameter("k", _halo)
	if was_on == (lit > 0.0) and had_halo == (_halo > 0.0):
		# (on still, or off still: only brighter or dimmer)
		for key: Variant in _light_nodes:
			for l: OmniLight3D in _light_nodes[key]:
				l.light_energy = lit
		return
	for key: Variant in _chunk_lights:
		_apply_mood_chunk(key)


## A halo for a lamp in the wet air (one shared mesh and material).
func _halo_quad() -> MeshInstance3D:
	if _halo_mat == null:
		_halo_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = HALO_SHADER
		_halo_mat.shader = sh
		_halo_mesh = QuadMesh.new()
		_halo_mesh.size = Vector2(HALO_SIZE, HALO_SIZE)
	_halo_mat.set_shader_parameter("k", _halo)
	var q := MeshInstance3D.new()
	q.mesh = _halo_mesh
	q.material_override = _halo_mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.extra_cull_margin = HALO_SIZE
	return q


func _apply_mood_chunk(key: Vector2i) -> void:
	for l: Variant in _light_nodes.get(key, []):
		(l as Node).queue_free()
	_light_nodes[key] = []
	if _lit <= 0.0:
		return
	for p: Variant in _chunk_lights.get(key, []):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.8, 0.55)
		l.light_energy = _lit
		l.omni_range = 15.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 40.0  # (a soft halo in the night's damp air, not a wash over the town: AirLayers)
		l.position = p
		l.add_to_group(&"fx_light")
		l.add_to_group(&"probe_light")  # (its glow lights the probes round it: LightProbes)
		add_child(l)
		_light_nodes[key].append(l)
		if _halo > 0.0 and world.get("has_view") == true:
			l.add_child(_halo_quad())
