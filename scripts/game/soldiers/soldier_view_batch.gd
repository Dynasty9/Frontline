class_name SoldierViewBatch
extends Node3D
## Distant men share baked poses of the same models used close up. Their
## simulation, selection and visibility still belong to each Soldier.

class DrawGroup:
	var mm: MultiMesh
	var rid: RID  # the MultiMesh as the renderer knows it
	var shown := 0  # how many men it was last told to draw
	var node: MultiMeshInstance3D
	var origin: Vector3
	var count := 0
	var last_used := 0.0
	## The men's transforms as the renderer takes them (12 floats a man, the
	## MultiMesh's own layout), sent in one call a frame (_send). Setting each
	## man's transform was a call into the renderer a man, the most of what
	## the distant men cost a frame; and the copy kept here means growing a
	## cell never reads its buffer back from the render thread (a stall).
	var buf := PackedFloat32Array()
	## Where this frame's men stand, how far a man's pose reaches from his feet,
	## and the box the renderer was last given (_fit).
	var feet := AABB()
	var reach := 0.0
	var box := AABB()

var world: World
const CELL := 64.0
## How much room a group's box is given round its men (metres), so that men on
## the move don't need a new one every frame, and how much larger than them it
## may be before it's drawn in again.
const BOX_ROOM := 1.0
const BOX_SLACK := 6.0
## How much sooner the distant men's shadows step down their levels of detail
## than the men the eye sees (a group's lod_bias): the sun draws every group
## again into each of its shadow maps. Half, not the far lighter bias hulls and
## houses cast at (ShadowProxies.SHADOW_LOD_BIAS): a man is thin, and at a
## a quarter his long shadow under a low sun is plainly thinner.
const SHADOW_BIAS := 0.5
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
## How long a frame may spend making men's own close-up models (some 4 ms a
## man), a step at a time (SoldierModel.step): it always makes one step.
const DETAIL_US := 1000
var _active: Array[DrawGroup] = []
## The shapes of men out of the camera's sight behind buildings and trees
## (UnitSilhouette), drawn from the same poses, close men's too.
var shape_groups := {}
## eid -> when to look again (plus one, so never zero), negative when nothing
## may stand between him and the camera: a man in the open needs no shape, and
## most men are. (One float a man: this is asked of every man every frame.)
var _hideable := {}
const HIDEABLE_EVERY := 0.4
## Of those, the men with another close in front of them (eid -> true).
var _crowded := {}
## The men by COMRADE_NEAR cell, as they stood at _by_place_at.
var _by_place := {}
var _by_place_at := -1.0
var _shapes_active: Array[DrawGroup] = []
var _expires_at := 0.0
## How long a frame may spend posing men past arm's length (Soldier._view_process),
## the time spent this frame, and where the men left waiting begin, so they go
## first next frame (an animation budget, as big battles in games keep).
const POSE_BUDGET_US := 3000
var _pose_spent := 0
var _pose_from := 0
## The camera this frame's men are drawn from, where it stands and its
## frustum's planes: read once for the whole army while the men are walked
## (_process), rather than by every man, since Camera3D.is_position_in_frustum
## works the frustum out afresh on each call. Null outside that walk.
var frame_cam: Camera3D
var frame_cam_pos := Vector3.ZERO
var frame_planes: Array[Plane] = []
## FL_DEBUG_DISTANT: the distant men's frame cost split into its steps, as
## extra rows beside "distant soldiers" (bake, place, hide test, send).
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
## is_position_in_frustum says, from the planes read once this frame).
func in_frame(p: Vector3) -> bool:
	for plane: Plane in frame_planes:
		if plane.is_point_over(p):
			return false
	return true


func may_pose() -> bool:
	return _pose_spent < POSE_BUDGET_US


func posed(usec: int) -> void:
	_pose_spent += usec


func warming() -> bool:
	return not _warmup.is_empty() or not _baking.is_empty()


## Whether a man may make the next step of his own model this frame: one
## step at least, more while the frame's DETAIL_US last. (A whole man in one
## frame was a stutter each time a squad walked up to the camera.) Men whose
## models aren't whole stand in the shared distant figures meanwhile.
func may_make_model() -> bool:
	var frame := Engine.get_process_frames()
	if frame != _detail_frame:
		_detail_frame = frame
		_detail_spent = 0
	return _detail_spent < DETAIL_US


## The time a step of a man's model took (may_make_model).
func made_model(usec: int) -> void:
	_detail_spent += usec


func _ready() -> void:
	process_priority = 10


func _process(dt: float) -> void:
	var started := Time.get_ticks_usec()
	# Keep individual smoothing and poses, but pay frame bookkeeping once per army.
	if world.has_view and world.soldier_view == self:
		var blend := 1.0 - exp(-dt * 14.0)
		var men := world.soldiers.size()
		var from := _pose_from if _pose_from < men else 0
		_pose_spent = 0
		_pose_from = -1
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
			if _pose_from < 0 and _pose_spent >= POSE_BUDGET_US:
				_pose_from = i + 1
		if _pose_from < 0:
			_pose_from = 0
		frame_cam = null
		world.vp("soldiers", started)
		started = Time.get_ticks_usec()
	# Bake one pose per frame while loading, rather than baking a whole new
	# stance for hundreds of men on the frame they first take cover.
	_bake_poses()
	var split := debug_split
	var t0 := Time.get_ticks_usec() if split else 0
	var hide_us := 0
	if split:
		world.vp("distant soldiers/bake", started)
	var previous_groups := _active
	_active = []
	for group: DrawGroup in previous_groups:
		group.count = 0
	var planes: Array[Plane] = []
	if world.cam:
		planes = world.cam.cam.get_frustum()
	var visible_cells := {}
	var previous_shapes := _shapes_active
	_shapes_active = []
	for group: DrawGroup in previous_shapes:
		group.count = 0
	var shapes := UnitSilhouette.enabled and not (world.photo != null and world.photo.active)
	var eye := Vector3.INF
	if shapes:
		UnitSilhouette.set_ground(world.terrain.landform if world.terrain else null)
		if world.cam:
			eye = world.cam.cam.global_position
	var now := world.time
	var walk_clock := int(now * 8.0)
	# (a squad stands together, so most men are in the cell of the man before)
	var last_cell := Vector2i.MAX
	var last_seen := true
	for s: Soldier in world.soldiers:
		# (the man the player is looking out of: his own eyes are inside him,
		# so the distant figure would stand round the lens)
		if not s.visible or s.gone or s.hide_model:
			continue
		var life := s.life
		# (a man riding is drawn sitting in his vehicle, and the dead lie as they fell)
		var shape := false
		if split:
			var th := Time.get_ticks_usec()
			shape = shapes and life != Soldier.Life.DEAD and s.riding == null and _may_be_hidden(s, eye)
			hide_us += Time.get_ticks_usec() - th
		elif shapes and life != Soldier.Life.DEAD and s.riding == null:
			# (the last look still holds for nearly every man: no call for those)
			var looked: float = _hideable.get(s.eid, 0.0)
			shape = looked > 0.0 if looked != 0.0 and now < absf(looked) - 1.0 else _may_be_hidden(s, eye)
		if not s.view_lod and not shape:
			continue
		var at := s.position
		var cell := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		if not planes.is_empty() and absf(at.y) < 60.0:
			if cell != last_cell:
				var seen: Variant = visible_cells.get(cell)
				if seen == null:
					seen = _cell_visible(cell, planes)
					visible_cells[cell] = seen
				last_cell = cell
				last_seen = seen
			if not last_seen:
				continue
		var posture := s.posture
		if life == Soldier.Life.DEAD or life == Soldier.Life.DOWNED:
			posture = Soldier.Post.PRONE
		if posture > Soldier.Post.PRONE:
			posture = Soldier.Post.STAND
		# By how he moves, not what he's doing: a man firing or reloading on the move
		# still strides, and one marked WALK while held at a door stands.
		var walking := life == Soldier.Life.ALIVE and s._view_speed > 0.25
		var frame := posmod(walk_clock + s.eid, 4) + 1 if walking else 0
		var team := s.team
		var teams: Variant = _types.get(s.utype)
		if teams == null or not (teams as Dictionary).has(team):
			prepare(s.utype, team)
			teams = _types[s.utype]
		var base: int = teams[team]
		var key := base + posture * 5 + frame
		if not poses.has(key):
			key = base
			if not poses.has(key):
				key = _stand_in.get(team, -1)
				if key < 0:
					continue
		var xform := s.transform * s.body_offset
		if s.view_lod:
			var group: DrawGroup = groups.get(Vector3i(cell.x, cell.y, key))
			if group == null:
				group = _group_for(key, cell)
			if group.count == 0:
				group.last_used = now
				_active.append(group)
			_place(group, xform)
		if shape:
			var outline := _shape_for(key, cell, team, _crowded.has(s.eid))
			if outline.count == 0:
				outline.last_used = now
				_shapes_active.append(outline)
			_place(outline, xform)
	if split:
		world.vp("distant soldiers/place", t0 + hide_us)
		world.vp("distant soldiers/hide test", Time.get_ticks_usec() - hide_us)
		t0 = Time.get_ticks_usec()
	for group: DrawGroup in previous_groups:
		if group.count == 0:
			_show(group)
	for group: DrawGroup in _active:
		_send(group)
	for group: DrawGroup in previous_shapes:
		if group.count == 0:
			_show(group)
	for group: DrawGroup in _shapes_active:
		_send(group)
	if split:
		world.vp("distant soldiers/send", t0)
		if Engine.get_process_frames() % 300 == 0:
			print("DISTANT groups %d shapes %d cached %d men %d" % [_active.size(), _shapes_active.size(), groups.size() + shape_groups.size(), world.soldiers.size()])
	# Old walking poses stay cached briefly, but need no per-frame visits.
	if world.time >= _expires_at:
		_expires_at = world.time + 1.0
		for eid: int in _hideable.keys():
			if world.time - (absf(float(_hideable[eid])) - 1.0) > 5.0:
				_hideable.erase(eid)
				_crowded.erase(eid)
		for drawn: Dictionary in [groups, shape_groups]:
			for key: Variant in drawn.keys():
				var group: DrawGroup = drawn[key]
				if group.count == 0 and world.time - group.last_used > 5.0:
					group.node.queue_free()
					drawn.erase(key)
	world.vp("distant soldiers", started)


static func _cell_visible(cell: Vector2i, planes: Array[Plane]) -> bool:
	# Keep a full neighbouring cell for edge shadows, but do not upload men
	# across the rest of the map merely for the renderer to discard them.
	var center := Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
	var extent := Vector3(CELL * 1.5, 64, CELL * 1.5)
	for plane: Plane in planes:
		if plane.distance_to(center) > plane.normal.abs().dot(extent):
			return false
	return true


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


func _group_for(pose: int, cell: Vector2i, shared := true) -> DrawGroup:
	var key := Vector3i(cell.x, cell.y, pose)
	if shared and groups.has(key):
		return groups[key]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = poses[pose]
	mm.instance_count = 16
	mm.visible_instance_count = 0
	# Separate spatial batches let culling and mesh LOD consider nearby men,
	# rather than the bounding box of every soldier of this type on the map.
	# (a box of its own from the start, so the renderer never works one out from
	# the men; _fit draws it in round them)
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
	if shared:
		ShadowProxies.cast_copies_through_proxy(node).lod_bias = node.lod_bias * SHADOW_BIAS
	add_child(node)
	var group := DrawGroup.new()
	group.mm = mm
	group.rid = mm.get_rid()
	group.buf.resize(mm.instance_count * 12)
	group.node = node
	group.origin = node.position
	group.box = mm.custom_aabb
	var shape := mm.mesh.get_aabb()
	group.reach = shape.position.abs().max(shape.end.abs()).length() * Soldier.VIEW_GROW
	group.last_used = world.time
	if shared:
		groups[key] = group
	return group


## A man (his transform as drawn) added to a group's MultiMesh this frame.
func _place(group: DrawGroup, xform: Transform3D) -> void:
	var slot: int = group.count
	var o := slot * 12
	if o + 12 > group.buf.size():
		# (resize keeps what's there: the men placed so far this frame)
		var grown := maxi(16, group.mm.instance_count * 2)
		while grown * 12 < o + 12:
			grown *= 2
		group.mm.instance_count = grown
		group.buf.resize(grown * 12)
	var b := xform.basis
	var p := xform.origin - group.origin
	var buf := group.buf
	buf[o] = b.x.x
	buf[o + 1] = b.y.x
	buf[o + 2] = b.z.x
	buf[o + 3] = p.x
	buf[o + 4] = b.x.y
	buf[o + 5] = b.y.y
	buf[o + 6] = b.z.y
	buf[o + 7] = p.y
	buf[o + 8] = b.x.z
	buf[o + 9] = b.y.z
	buf[o + 10] = b.z.z
	buf[o + 11] = p.z
	group.feet = group.feet.expand(p) if slot > 0 else AABB(p, Vector3.ZERO)
	group.count = slot + 1


## A group's men for this frame handed to the renderer, in one call.
static func _send(group: DrawGroup) -> void:
	RenderingServer.multimesh_set_buffer(group.rid, group.buf)
	_fit(group)
	_show(group)


## Keeps a group's box close round its men. The renderer takes one level of
## detail for the whole group, from the box's nearest point: with a box the size
## of the cell, three men at its far side were drawn as finely as if they stood
## 70 m nearer. And a box at a fixed height missed men up on a hill altogether.
static func _fit(group: DrawGroup) -> void:
	var men := group.feet.grow(group.reach)
	var spare := group.box.size - men.size
	if spare.x < BOX_SLACK and spare.y < BOX_SLACK and spare.z < BOX_SLACK and group.box.encloses(men):
		return
	group.box = men.grow(BOX_ROOM)
	RenderingServer.multimesh_set_custom_aabb(group.rid, group.box)


## How many of a group's men are drawn, told to the renderer only when it
## changes: most groups hold as many men as they did last frame.
static func _show(group: DrawGroup) -> void:
	if group.shown != group.count:
		group.shown = group.count
		group.mm.visible_instance_count = group.count


## The shapes of one side's men in one pose in one cell, washed in their
## side's colour where something hides them (UnitSilhouette).
func _shape_for(pose: int, cell: Vector2i, team: int, crowded: bool) -> DrawGroup:
	var key := Vector4i(cell.x, cell.y, pose, world.view_team + (10 if crowded else 0))
	if shape_groups.has(key):
		return shape_groups[key]
	var group := _group_for(pose, cell, false)
	group.node.material_override = UnitSilhouette.material(team, world.view_team, false, crowded)
	group.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shape_groups[key] = group
	return group


## Whether a building or the trees may stand between a man and the camera
## (UnitSilhouette.may_be_hidden), looked at a couple of times a second rather
## than every frame.
func _may_be_hidden(s: Soldier, eye: Vector3) -> bool:
	var seen: float = _hideable.get(s.eid, 0.0)
	if seen != 0.0 and world.time < absf(seen) - 1.0:
		return seen > 0.0
	var hideable := UnitSilhouette.may_be_hidden(world.terrain, s.position, eye)
	# (spread out over the frames: not every man at once)
	var again := world.time + HIDEABLE_EVERY * (0.75 + 0.5 * float(s.eid % 8) / 8.0) + 1.0
	_hideable[s.eid] = again if hideable else -again
	if hideable and _another_in_front(s, eye):
		_crowded[s.eid] = true
	else:
		_crowded.erase(s.eid)
	return hideable


## Whether another man stands close by between `s` and the camera at `eye`.
## (Looked up in a list of its own, made anew a couple of times a second:
## World.soldiers_near only knows where men are on the host.)
func _another_in_front(s: Soldier, eye: Vector3) -> bool:
	if not eye.is_finite():
		return false
	var size := UnitSilhouette.COMRADE_NEAR
	if _by_place_at < 0.0 or absf(world.time - _by_place_at) > HIDEABLE_EVERY:
		_by_place_at = world.time
		_by_place.clear()
		for man: Soldier in world.soldiers:
			if man.visible and not man.gone and man.riding == null:
				var place := Vector2i(floori(man.position.x / size), floori(man.position.z / size))
				if not _by_place.has(place):
					_by_place[place] = PackedVector3Array()
				var there: PackedVector3Array = _by_place[place]
				there.append(man.position)
				_by_place[place] = there
	var at := s.position
	var toward := Defs.flat(eye - at)
	var here := Vector2i(floori(at.x / size), floori(at.z / size))
	for x in range(here.x - 1, here.x + 2):
		for z in range(here.y - 1, here.y + 2):
			var men: PackedVector3Array = _by_place.get(Vector2i(x, z), PackedVector3Array())
			for pos in men:
				var gap := Defs.flat(pos - at)
				# (over a hand's breadth: not the man himself, moved a little since)
				if gap.length_squared() < size * size and gap.length_squared() > 0.09 and gap.dot(toward) > 0.0:
					return true
	return false
