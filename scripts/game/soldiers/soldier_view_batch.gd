class_name SoldierViewBatch
extends Node3D
## Distant men share baked poses of the same models used close up. Their
## simulation, selection and visibility still belong to each Soldier.
##
## What every man costs every frame is run natively: his own frame, for most
## men (SoldierBody.view_men), and placing the distant ones and the shapes
## (SoldierDraw). This makes what they are drawn with: the poses and the groups.

## The men in one pose in one square of the map. Who they are, where they stand
## and the box round them are SoldierDraw's.
class DrawGroup:
	var draw: SoldierDraw
	var id := 0
	var mm: MultiMesh
	var node: MultiMeshInstance3D
	var origin: Vector3
	var count: int:
		get:
			return draw.count(id)
	var last_used: float:
		get:
			return draw.last_used(id)
	## The men's transforms as the renderer takes them (12 floats a man, the
	## MultiMesh's own layout), sent in one call a frame. Setting each man's
	## transform was a call into the renderer a man, the most of what the
	## distant men cost a frame; and the copy kept there means growing a
	## cell never reads its buffer back from the render thread (a stall).
	var buf: PackedFloat32Array:
		get:
			return draw.buffer(id)
	## The box the renderer was last given.
	var box: AABB:
		get:
			return draw.bounds(id)

var world: World
const CELL := 64.0
## How much sooner the distant men's shadows step down their levels of detail
## than the men the eye sees (a group's lod_bias): the sun draws every group
## again into each of its shadow maps. Half, not the far lighter bias hulls and
## houses cast at (ShadowProxies.SHADOW_LOD_BIAS): a man is thin, and at a
## a quarter his long shadow under a low sun is plainly thinner.
const SHADOW_BIAS := 0.5
var draw := SoldierDraw.new()
var groups := {}
var poses := {}
var prototypes := {}
var _types := {}
var _pose_team := {}  # pose -> the side whose men it draws (their key colour: Mats.MAN_KEYS)
var _next_pose := 0
var _warmup: Array = []
## Poses whose distant meshes are being made on a worker: [key, Mats job,
## team, a standing-still pose].
## Making one (welding and simplifying its levels of detail) took 10 to 25 ms,
## a pose a frame, fifteen poses for every new kind of man to come into the
## battle: a run of slow frames each time reinforcements of a new kind arrived.
var _baking: Array = []
const BAKING_MAX := 4
## Under the loading screen there is no frame to keep smooth, and the screen
## waits for the last pose: taking one a frame, the ninety poses of a battle's
## opening squads (a few milliseconds each to pose and gather) took ninety
## frames, most of them after everything else had arrived. So a frame there
## poses as many as fit this long, and the workers take them as they come.
var loading_pose_us := 12000
const LOADING_BAKING_MAX := 32
## Team -> a pose that is ready (another kind's standing still) for men whose
## own aren't yet: a few pixels tall at that range, for a few frames.
var _stand_in := {}
var _detail_frame := -1
var _detail_spent := 0
var _detail_turn := 0  # the man (instance id) whose step comes before the others' this frame
var _detail_next := 0  # the nearest to ask this frame: next frame's turn
var _detail_far := INF
var _detail_man := 0  # the man asking, and how far he counts as being
var _detail_man_far := INF
## How long a frame may spend making men's own close-up models (some 4 ms a
## man), a step at a time (SoldierModel.step): it always makes one step.
const DETAIL_US := 1000
## The shapes of men out of the camera's sight behind buildings and trees
## (UnitSilhouette), drawn from the same poses, close men's too.
var shape_groups := {}
var _expires_at := 0.0
## How long a frame may spend posing men past arm's length (Soldier._view_process),
## the time spent this frame, and where the men left waiting begin, so they go
## first next frame (an animation budget, as big battles in games keep).
const POSE_BUDGET_US := 3000
var _pose_spent := 0
var _pose_from := 0
## (SoldierBody.view_men's answer, VIEW_*)
const VIEW_WHAT := 24
const VIEW_WHOLE := 1
## (SoldierDraw.place's answer: a man whose kind has no poses yet, or a group of
## men, where another number is a group of shapes)
const LACKS_KIND := 0x7fffffff
const LACKS_MEN := -0x80000000
## The camera this frame's men are drawn from, where it stands and its
## frustum's planes: read once for the whole army while the script walks the
## men itself (_view_men, in a battle this computer runs), rather than by every
## man, since Camera3D.is_position_in_frustum works the frustum out afresh on
## each call. Null outside that walk.
var frame_cam: Camera3D
var frame_cam_pos := Vector3.ZERO
var frame_planes: Array[Plane] = []
## FL_DEBUG_DISTANT: the distant men's frame cost split into its steps, as
## extra rows beside "distant soldiers" (bake, place, send).
static var debug_split := OS.get_environment("FL_DEBUG_DISTANT") != ""


func prepare(unit: String, team: int) -> void:
	if not _types.has(unit):
		_types[unit] = {}
	var teams: Dictionary = _types[unit]
	if teams.has(team):
		return
	var base := _next_pose
	_next_pose += 15
	teams[team] = base
	for posture in 3:
		for frame in 5:
			_pose_team[base + posture * 5 + frame] = team
			_warmup.append([base + posture * 5 + frame, unit, team, posture, frame])


## Whether a point is inside this frame's view (as the camera's own
## is_position_in_frustum says, from the planes read once this frame), or no
## further than `reach` out of it.
func in_frame(p: Vector3, reach := 0.0) -> bool:
	return within(frame_planes, p, reach)


## Whether `p` is inside a camera's planes (Camera3D.get_frustum), or no
## further than `reach` outside any of them.
static func within(planes: Array[Plane], p: Vector3, reach: float) -> bool:
	for plane: Plane in planes:
		if plane.distance_to(p) > reach:
			return false
	return true


func may_pose() -> bool:
	return _pose_spent < POSE_BUDGET_US


func posed(usec: int) -> void:
	_pose_spent += usec


func warming() -> bool:
	return not _warmup.is_empty() or not _baking.is_empty()


## Whether a man `far` from the camera may make the next step of his own model
## this frame: one step at least, more while the frame's DETAIL_US last. (A
## whole man in one frame was a stutter each time a squad walked up to the
## camera.) Men whose models aren't whole stand in the shared distant figures
## meanwhile, plain grey up close: so the nearest who asked last frame goes
## first. Taken as they came in the army, the man in front of the lens waited
## for everyone on the field behind him.
func may_make_model(man: Soldier, far: float, begun: bool) -> bool:
	var frame := Engine.get_process_frames()
	if frame != _detail_frame:
		_detail_frame = frame
		_detail_spent = 0
		_detail_turn = _detail_next
		_detail_next = 0
		_detail_far = INF
	var id := man.get_instance_id()
	# (one half made is finished before a man about as near is begun)
	_detail_man = id
	_detail_man_far = far * 0.7 if begun else far
	if _detail_turn == id:
		_detail_turn = 0
		return true
	if _detail_turn == 0 and _detail_spent < DETAIL_US:
		return true
	_ask_next()
	return false


## The time the step he was allowed took (may_make_model), and whether he's
## whole now, or in line for the next.
func made_model(usec: int, whole: bool) -> void:
	_detail_spent += usec
	if not whole:
		_ask_next()


func _ask_next() -> void:
	if _detail_man_far < _detail_far:
		_detail_far = _detail_man_far
		_detail_next = _detail_man


func _ready() -> void:
	process_priority = 10


func _process(dt: float) -> void:
	var started := Time.get_ticks_usec()
	# Keep individual smoothing and poses, but pay frame bookkeeping once per army.
	if world.has_view and world.soldier_view == self:
		_view_men(dt)
		world.vp("soldiers", started)
		started = Time.get_ticks_usec()
	# Bake one pose per frame while loading, rather than baking a whole new
	# stance for hundreds of men on the frame they first take cover.
	_bake_poses()
	var split := debug_split
	var t0 := Time.get_ticks_usec() if split else 0
	if split:
		world.vp("distant soldiers/bake", started)
	_place_men()
	if split:
		world.vp("distant soldiers/place", t0)
		t0 = Time.get_ticks_usec()
	draw.send()
	if split:
		world.vp("distant soldiers/send", t0)
		if Engine.get_process_frames() % 300 == 0:
			print("DISTANT groups %d cached %d men %d" % [draw.active().size(), groups.size() + shape_groups.size(), world.soldiers.size()])
	# Old walking poses stay cached briefly, but need no per-frame visits.
	if world.time >= _expires_at:
		_expires_at = world.time + 1.0
		for drawn: Dictionary in [groups, shape_groups]:
			for key: Variant in drawn.keys():
				var group: DrawGroup = drawn[key]
				if group.count == 0 and world.time - group.last_used > 5.0:
					draw.remove(group.id)
					group.node.queue_free()
					drawn.erase(key)
	world.vp("distant soldiers", started)


## Each man's frame. Watching a battle hosted elsewhere, most men's is run in
## their bodies, which leaves the script the men drawn close up; in one this
## computer runs itself, the script does them all.
func _view_men(dt: float) -> void:
	var blend := 1.0 - exp(-dt * 14.0)
	var men := world.soldiers.size()
	var from := _pose_from if _pose_from < men else 0
	_pose_spent = 0
	_pose_from = -1
	if world.srv:
		frame_cam = get_viewport().get_camera_3d()
		if frame_cam != null:
			frame_cam_pos = frame_cam.global_position
			frame_planes = frame_cam.get_frustum()
		for k in men:
			var i := from + k
			if i >= men:
				i -= men
			var soldier: Soldier = world.soldiers[i]
			if not soldier.gone:
				soldier._view_process(dt, blend)
			_mark_waiting(i)
		frame_cam = null
	else:
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			for soldier: Soldier in world.soldiers:
				if not soldier.gone:
					soldier._view_process(dt, blend)
		else:
			var grow := Vector3(Soldier.VIEW_GROW, Soldier.VIEW_GROW_NEAR, Soldier.VIEW_GROW_FAR)
			var left := SoldierBody.view_men(world.soldier_rows(), from, dt, blend, world.view_team, camera.global_position, camera.get_frustum(), Soldier.view_plain, grow)
			for due in left:
				var i := due & 0xffffff
				var soldier: Soldier = world.soldiers[i]
				if due >> VIEW_WHAT == VIEW_WHOLE:
					soldier._view_process(dt, blend)
				else:
					soldier.view_drawn(dt, camera)
				_mark_waiting(i)
	if _pose_from < 0:
		_pose_from = 0


## Once the frame's posing time is spent, the men after man `i` go first next frame.
func _mark_waiting(i: int) -> void:
	if _pose_from < 0 and _pose_spent >= POSE_BUDGET_US:
		_pose_from = i + 1


## Every distant man, and every shape, put in his group for this frame. What
## the groups lack (a new kind's poses, a group for a square men have just
## walked into) is made, and they are placed again: once or twice a second.
func _place_men() -> void:
	var planes: Array[Plane] = []
	var eye := Vector3.INF
	var shapes := UnitSilhouette.enabled and not (world.photo != null and world.photo.active)
	if world.cam:
		planes = world.cam.cam.get_frustum()
	if shapes:
		UnitSilhouette.set_ground(world.terrain.landform if world.terrain else null)
		if world.cam:
			eye = world.cam.cam.global_position
	var tm := world.terrain
	var woods := tm.woods if tm else PackedByteArray()
	var solid := tm.solid if tm else PackedByteArray()
	var cover := tm.cov if tm else PackedByteArray()
	var rows := world.soldier_rows()
	draw.begin()
	# (first the kinds, then the groups they need; the third time it's all there)
	for attempt in 3:
		var lacks := draw.place(rows, world.time, world.view_team, planes, eye, shapes, UnitSilhouette.everyone, woods, solid, cover, poses, _stand_in, attempt == 2)
		if lacks.is_empty():
			return
		for k in range(0, lacks.size(), 4):
			_make_lacking(lacks[k], lacks[k + 1], lacks[k + 2], lacks[k + 3])


## What SoldierDraw.place lacks: the poses of a man's kind (his place in the
## list), or a group for a square and a pose.
func _make_lacking(x: int, z: int, pose: int, whose: int) -> void:
	if x == LACKS_KIND:
		var s: Soldier = world.soldiers[z]
		prepare(s.utype, s.team)
		s.body.set_view_pose((_types[s.utype] as Dictionary)[s.team], s.team)
	elif whose == LACKS_MEN:
		_group_for(pose, Vector2i(x, z))
	else:
		var crowded := whose > world.view_team
		_shape_for(pose, Vector2i(x, z), int(_pose_team[pose]), crowded)


## The poses that are ready taken in, and the next one begun on a worker.
func _bake_poses() -> void:
	for i in range(_baking.size() - 1, -1, -1):
		var job: Dictionary = _baking[i][1]
		if DistantMeshes.bake_done(job):
			var key: int = _baking[i][0]
			poses[key] = DistantMeshes.bake_result(job)
			var team: int = _baking[i][2]
			if _baking[i][3] and not _stand_in.has(team):
				_stand_in[team] = key
			_baking.remove_at(i)
	var loading := world != null and world.has_view and not world.loaded
	var most := LOADING_BAKING_MAX if loading else BAKING_MAX
	var started := Time.get_ticks_usec()
	while not _warmup.is_empty() and _baking.size() < most:
		var pose: Array = _warmup.pop_front()
		var groups_v := _pose_groups(pose[0], pose[1], pose[2], pose[3], pose[4])
		_baking.append([pose[0], DistantMeshes.bake_groups_later(groups_v, true), pose[2], int(pose[3]) == 0 and int(pose[4]) == 0])
		if not loading or Time.get_ticks_usec() - started >= loading_pose_us:
			break


func _exit_tree() -> void:
	# (a distant mesh still being worked out on a worker is waited for)
	for baking: Array in _baking:
		DistantMeshes.bake_result(baking[1])
	_baking.clear()


## A pose made here and now (the tests: play bakes them on workers).
func _make_pose(key: int, unit: String, team: int, posture: int, frame: int) -> void:
	poses[key] = DistantMeshes._bake_groups(_pose_groups(key, unit, team, posture, frame))


## The prototype of every kind of man either side fields, built behind the
## loading screen: building one is 10 to 30 ms, and it came on the frame that
## kind first came into sight (the first mortarman, the first drone operator).
func prime_kinds() -> void:
	for key: String in _kinds():
		_prototype(key.get_slice("/", 0), int(key.get_slice("/", 1)))


## Every kind of man on the side he fights for, as "unit/team".
static func _kinds() -> PackedStringArray:
	var kinds := PackedStringArray()
	for unit: String in Defs.UNITS:
		var side := int((Defs.UNITS[unit] as Dictionary).get("team", -1))
		for team in 2:
			if side < 0 or side == team:
				kinds.append("%s/%d" % [unit, team])
	return kinds


## Prototypes made ahead of a battle, out of the tree, while the menu is up
## (warm_prototypes): the next battle's view takes them as its own.
static var _spares := {}


## The kinds' prototypes built while the menu is up, one a call: a man's
## model is a dozen milliseconds and there are twenty kinds, a quarter of a
## second of every battle's loading screen. They hang on nothing of the
## battle. True once there's one of each.
static func warm_prototypes() -> bool:
	for key: String in _kinds():
		if not _spares.has(key):
			_spares[key] = _build_prototype(null, key.get_slice("/", 0), int(key.get_slice("/", 1)))
			return false
	return true


## A kind's prototype, built under `parent` (or out of the tree, with none).
static func _build_prototype(parent: Node, unit: String, team: int) -> SoldierModel:
	var prototype := SoldierModel.new()
	if parent != null:
		parent.add_child(prototype)
	# Its parts keep their triangles as they're merged (Mats.keep_flat), so
	# gathering them for each pose never reads them back from the graphics
	# card: another dozen milliseconds, those were.
	var kept := Mats.keep_flat
	Mats.keep_flat = true
	prototype.build(unit, team, 71)
	Mats.keep_flat = kept
	prototype.visible = false
	return prototype


## The hidden model a kind of man's distant poses are taken from.
func _prototype(unit: String, team: int) -> SoldierModel:
	var key := "%s/%d" % [unit, team]
	var prototype: SoldierModel = prototypes.get(key)
	if prototype == null:
		prototype = _spares.get(key)
		if prototype != null:
			_spares.erase(key)
			add_child(prototype)
		else:
			prototype = _build_prototype(self, unit, team)
		prototypes[key] = prototype
	return prototype


## The prototype of that kind of man in that pose, as the parts its distant
## mesh is made of (DistantMeshes.bake_mesh in two halves).
func _pose_groups(_key: int, unit: String, team: int, posture: int, frame: int) -> Dictionary:
	var prototype := _prototype(unit, team)
	# Settle the stance, then sample a walk cycle at a repeatable phase.
	for i in 4:
		prototype.pose(0.25, Soldier.Life.ALIVE, posture, Soldier.Act.IDLE, 0.0, false, false)
	if frame > 0:
		for i in frame * 2:
			prototype.pose(0.0625, Soldier.Life.ALIVE, posture, Soldier.Act.WALK, 2.6, false, false)
	var groups_v := {}
	Mats.collect(prototype, Transform3D.IDENTITY, groups_v, [], [], true, true, true)
	return groups_v


func _group_for(pose: int, cell: Vector2i) -> DrawGroup:
	var key := Vector3i(cell.x, cell.y, pose)
	if not groups.has(key):
		groups[key] = _make_group(pose, cell)
	return groups[key]


## A new group for the men of `pose` in the square `cell`; with `shape`, for the
## shapes of some of them, whose number is `whose`.
func _make_group(pose: int, cell: Vector2i, shape := false, whose := 0) -> DrawGroup:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = poses[pose]
	mm.instance_count = 16
	mm.visible_instance_count = 0
	# Separate spatial batches let culling and mesh LOD consider nearby men,
	# rather than the bounding box of every soldier of this type on the map.
	# (a box of its own from the start, so the renderer never works one out from
	# the men; SoldierDraw draws it in round them)
	mm.custom_aabb = AABB(Vector3(-3, -4, -3), Vector3(CELL + 6, 16, CELL + 6))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	# (the poses are men: lifted from afar as their own models are)
	node.material_override = DistantMeshes.distant_man_material(_pose_team.get(pose, -1))
	# (a man far off is drawn larger than life, so his group keeps that much more detail)
	node.lod_bias = Soldier.VIEW_GROW
	node.position = Vector3(cell.x * CELL, 0, cell.y * CELL)
	# (an outline casts no shadow, so only the men themselves need a twin that does;
	# it shares their MultiMesh, so placing them and fitting their box moves both)
	if not shape:
		ShadowProxies.cast_copies_through_proxy(node).lod_bias = node.lod_bias * SHADOW_BIAS
	add_child(node)
	var group := DrawGroup.new()
	group.mm = mm
	group.node = node
	group.origin = node.position
	group.draw = draw
	# (how far a man's pose reaches from his feet, for the box round them)
	var drawn := mm.mesh.get_aabb()
	var reach := drawn.position.abs().max(drawn.end.abs()).length() * Soldier.VIEW_GROW
	group.id = draw.add(mm, mm.instance_count, mm.custom_aabb, group.origin, reach, cell, pose, shape, whose, world.time)
	return group


## The shapes of one side's men in one pose in one cell, washed in their
## side's colour where something hides them (UnitSilhouette).
func _shape_for(pose: int, cell: Vector2i, team: int, crowded: bool) -> DrawGroup:
	var whose := world.view_team + (10 if crowded else 0)
	var key := Vector4i(cell.x, cell.y, pose, whose)
	if shape_groups.has(key):
		return shape_groups[key]
	var group := _make_group(pose, cell, true, whose)
	group.node.material_override = UnitSilhouette.material(team, world.view_team, false, crowded)
	group.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shape_groups[key] = group
	return group
