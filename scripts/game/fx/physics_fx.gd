class_name PhysicsFx
extends Node3D
## Real physics for things the battle doesn't hinge on, run on every client:
## ragdolls for the dead, chunks of earth, brick and timber thrown by blasts,
## and wrecks, cars and crates tossed through the air. The server sends the
## impulses and, for anything that changes the battlefield (a wreck, a car
## blown across the street), where it ends up: the flight is physics, then it
## settles onto that spot so every player sees the same battlefield.
##
## The ground is a 1 m heightfield with the trench network cut into it, so a
## body or a clod thrown into a trench falls in. Bodies collide with every wall,
## house and sandbag (layer L_COVER) and with each other.

const L_RAGDOLL := 16
const L_GROUND := 32
const MAX_RAGDOLLS := 16
## Of those, how many at once have their nerves (BodyReflexes), and how near the
## camera (m): past that, no one can tell a man catching his balance from one falling.
const MAX_DRIVEN := 8
const DRIVEN_NEAR := 90.0
const MAX_CHUNKS := 90
const GROUND_TILE := 32
const GROUND_RADIUS := 6

var world: Variant
var ground: StaticBody3D
var _ground_tiles := {}
var _ground_dirty := {}
var _ground_center := Vector2i(-999, -999)
## The native extension's sums for the ground tiles (_native_tiles), if it's there.
static var _tiles_native: RefCounted
static var _tiles_native_checked := false
var _mat: PhysicsMaterial
var _chunk_mat: PhysicsMaterial
var ragdolls: Array = []
var _chunks: Array = []  # [body, kind, prev, curr, t, life, shape scale, colour]
## Pieces thrown since the last frame or physics step, which have no body yet:
## [position, size, colour, velocity, life, stone variant]. A street coming down
## throws over a thousand in one frame, and only the newest MAX_CHUNKS are ever
## kept. A body each, most of them freed again before anyone saw them, held that
## frame up for over a tenth of a second.
var _thrown: Array = []
## The chunks are drawn as one MultiMesh per shape (CHUNK_BOX, or a stone
## variant), each instance its own size and colour: up to MAX_CHUNKS clods and
## splinters lying about cost a handful of draw calls rather than one each, and
## one more each per shadow cascade they fall in.
const CHUNK_BOX := 4
var _chunk_draw: Array[MultiMeshInstance3D] = []
var _chunks_moved := true  # (a chunk came, went, moved or shrank: refill the instances)
var _tosses: Array = []  # [body, model, owner, final local transform, prev, curr, t, offset, blend from, wreck flight time, launch position]


func _init(w: Variant) -> void:
	world = w


func _ready() -> void:
	_mat = PhysicsMaterial.new()
	_mat.friction = 0.9
	_mat.bounce = 0.05
	_chunk_mat = PhysicsMaterial.new()
	_chunk_mat.friction = 0.8
	_chunk_mat.bounce = 0.25
	ground = StaticBody3D.new()
	ground.collision_layer = L_GROUND
	ground.collision_mask = 0
	ground.physics_material_override = _mat
	var cs := CollisionShape3D.new()
	# A distant cosmetic fragment can fall out of the active tiles without
	# falling forever. Detailed collision around the camera sits above this.
	var fallback := WorldBoundaryShape3D.new()
	fallback.plane = Plane(Vector3.UP, -2.0)
	cs.shape = fallback
	ground.add_child(cs)
	add_child(ground)


var _mask := PackedByteArray()


## Cuts the trench network into the ground (called when the network changes);
## only the area that changed (metres) is redone, all of it when that is empty.
func update_ground(mask: PackedByteArray, area := Rect2()) -> void:
	_mask = mask
	for key: Vector2i in _ground_tiles:
		var bounds := Rect2(Vector2(key * GROUND_TILE) - Vector2.ONE * MapDims.HALF, Vector2.ONE * GROUND_TILE)
		if not area.has_area() or bounds.grow(1.0).intersects(area):
			_ground_dirty[key] = true


## Follows the shell holes (rect in terrain height samples).
func update_deform(r: Rect2i) -> void:
	var area := Rect2(Vector2(r.position) / TerrainMap.DRES - Vector2.ONE * MapDims.HALF, Vector2(r.size) / TerrainMap.DRES)
	update_ground(_mask, area)


func _update_ground_tiles() -> void:
	if world.cam == null:
		return
	var focus: Vector3 = world.cam.focus_pos
	var center := Vector2i(floori((focus.x + MapDims.HALF) / GROUND_TILE), floori((focus.z + MapDims.HALF) / GROUND_TILE))
	if center != _ground_center:
		_ground_center = center
		var wanted := {}
		for radius in GROUND_RADIUS + 1:
			for z in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if maxi(absi(x), absi(z)) != radius:
						continue
					var key := center + Vector2i(x, z)
					if key.x < 0 or key.y < 0 or key.x >= MapDims.N / GROUND_TILE or key.y >= MapDims.N / GROUND_TILE:
						continue
					wanted[key] = true
					if not _ground_tiles.has(key):
						_ground_dirty[key] = true
		for key: Variant in _ground_tiles.keys():
			if not wanted.has(key):
				(_ground_tiles[key].body as StaticBody3D).queue_free()
				_ground_tiles.erase(key)
		for key: Variant in _ground_dirty.keys():
			if not wanted.has(key):
				_ground_dirty.erase(key)
	for i in mini(2, _ground_dirty.size()):
		var key: Vector2i = _ground_dirty.keys()[0]
		_ground_dirty.erase(key)
		_rebuild_ground_tile(key)


func _rebuild_ground_tile(key: Vector2i) -> void:
	var tile: Dictionary = _ground_tiles.get(key, {})
	if tile.is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = L_GROUND
		body.collision_mask = 0
		body.physics_material_override = _mat
		body.position = Vector3((key.x + 0.5) * GROUND_TILE - MapDims.HALF, 0, (key.y + 0.5) * GROUND_TILE - MapDims.HALF)
		var shape := HeightMapShape3D.new()
		shape.map_width = GROUND_TILE + 1
		shape.map_depth = GROUND_TILE + 1
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
		tile = {"body": body, "shape": shape}
		_ground_tiles[key] = tile
	(tile.shape as HeightMapShape3D).map_data = _tile_heights(key)


## A tile's heights, every whole metre: the ground (World.ground_y) where a
## trench is dug, the deformed ground elsewhere. The deformed ground's sums are
## done in the native extension when it's there (LandformRowsNative.tile_heights,
## the same sums in the same precision, so the same heights to the bit), else by
## _tile_heights_gd. In script the sums were about 0.2 ms of a tile's 0.3 to
## 0.4, natively about 25 us, and a camera panning over the battle brings a new
## row of thirteen tiles every 32 m, built two a frame.
func _tile_heights(key: Vector2i) -> PackedFloat32Array:
	var side := GROUND_TILE + 1
	var tm: TerrainMap = world.terrain
	if tm == null or not _native_tiles():
		return _tile_heights_gd(key)
	var x0 := key.x * GROUND_TILE
	var z0 := key.y * GROUND_TILE
	var data: PackedFloat32Array = _tiles_native.tile_heights(tm.dh, TerrainMap.DN, float(TerrainMap.DRES), MapDims.HALF, TerrainMap.H, x0, z0, side)
	if data.size() != side * side:
		return _tile_heights_gd(key)
	if not _mask.is_empty():
		var cuts: PackedInt32Array = _tiles_native.tile_cuts(_mask, int(TrenchNet.N), TrenchNet.RES, x0, z0, side)
		for i: int in cuts:
			var wx := x0 + i % side
			var wz := z0 + i / side
			data[i] = world.ground_y(Vector3(wx - MapDims.HALF, 0, wz - MapDims.HALF))
	return data


## Whether the tiles' sums go to the native extension (FL_GD_GROUND_TILES keeps
## them in script, to compare the two).
static func _native_tiles() -> bool:
	if not _tiles_native_checked:
		_tiles_native_checked = true
		if ClassDB.class_exists("LandformRowsNative") and not OS.has_environment("FL_GD_GROUND_TILES"):
			_tiles_native = ClassDB.instantiate("LandformRowsNative")
	return _tiles_native != null


## The same heights in script, with TerrainMap.deform_at's sums written out and
## their column and row terms worked out once a tile (the same sums, so the same
## heights to the bit). A call or two a sample was nearly 3 ms a tile.
func _tile_heights_gd(key: Vector2i) -> PackedFloat32Array:
	var side := GROUND_TILE + 1
	var data := PackedFloat32Array()
	data.resize(side * side)
	var tm: TerrainMap = world.terrain
	if tm == null:
		data.fill(0.0)
		return data
	var dh := tm.dh
	var dn := TerrainMap.DN
	var dres := TerrainMap.DRES
	var cols := PackedInt32Array()
	var col_t := PackedFloat64Array()
	cols.resize(side)
	col_t.resize(side)
	for x in side:
		var fx: float = (float(key.x * GROUND_TILE + x) - MapDims.HALF + TerrainMap.H) * dres - 0.5
		cols[x] = clampi(floori(fx), 0, dn - 2)
		col_t[x] = clampf(fx - cols[x], 0.0, 1.0)
	var n := int(TrenchNet.N)
	var masked := not _mask.is_empty()
	for z in side:
		var wz := key.y * GROUND_TILE + z
		var fz: float = (float(wz) - MapDims.HALF + TerrainMap.H) * dres - 0.5
		var z0 := clampi(floori(fz), 0, dn - 2)
		var tz := clampf(fz - z0, 0.0, 1.0)
		var row := z0 * dn
		var pz := clampi(wz * TrenchNet.RES, 0, n - 1) * n
		for x in side:
			var wx := key.x * GROUND_TILE + x
			if masked and _mask[pz + clampi(wx * TrenchNet.RES, 0, n - 1)] > 150:
				data[z * side + x] = world.ground_y(Vector3(wx - MapDims.HALF, 0, wz - MapDims.HALF))
				continue
			var i := row + cols[x]
			var tx := col_t[x]
			data[z * side + x] = lerpf(lerpf(dh[i], dh[i + 1], tx), lerpf(dh[i + dn], dh[i + dn + 1], tx), tz)
	return data


func _mask_all() -> int:
	return Defs.L_COVER | L_GROUND | L_RAGDOLL


# --- ragdolls -------------------------------------------------------------------------

## `part`: where the round met him (NervousSystem.Part), if the host knew.
func ragdoll(s: Soldier, impulse: Vector3, kind: int, travel := Vector3.ZERO, part := -1) -> void:
	if not Settings.get_v("ragdolls") or s.model == null or not s.visible or s.model.ragdoll != null:
		return
	# (he was down already, and lies as he is: his nerves go, if he still had them)
	if s.model.skinned and s.model.skinned.fallen:
		s.model.skinned.expire()
		return
	var away := _from_camera(s)
	if away > 170.0:
		return
	# Duplicate death effects must not consume a slot or freeze another corpse.
	if s.model.skinned and s.model.skinned.dead: return
	_make_room()
	if s.model.skinned:
		var skin := s.model.skinned
		skin.last_velocity = travel
		var nerves: NervousSystem = null
		if _may_drive(away):
			if part < 0:
				part = NervousSystem.pick(NervousSystem.KILLED, NervousSystem.roll(s.eid, 0))
			nerves = NervousSystem.new(part as NervousSystem.Part, true, s.eid)
			if s.model.was_down():
				nerves.expire()
			world.stat("driven_ragdoll")
		skin.kill(impulse, kind, nerves)
		_keep(skin)
		return
	var r := Ragdoll.new()
	add_child(r)
	r.setup(s.model, impulse, kind, _mat, L_RAGDOLL, _mask_all(), travel)
	ragdolls.append(r)


## A man just put down, not killed: he goes down under his own nerves, if he's
## near enough to see it. True if he does (otherwise he's laid down by his pose).
func collapse(s: Soldier) -> bool:
	if not Settings.get_v("ragdolls") or s.model == null or s.model.skinned == null or s.model.skinned.dead or s.model.crew or not _may_drive(_from_camera(s)):
		return false
	var skin := s.model.skinned
	var part := NervousSystem.pick(NervousSystem.DOWNED, NervousSystem.roll(s.eid, 0))
	var blow := Vector3.ZERO
	if not skin.last_hit.is_empty() and Time.get_ticks_msec() - int(skin.last_hit[2]) < 1500:
		blow = Defs.flat(skin.last_hit[1]).normalized() * 0.8
	_make_room()
	skin.fall_wounded(blow, NervousSystem.new(part, false, s.eid))
	_keep(skin)
	world.stat("driven_collapse")
	return true


func _from_camera(s: Soldier) -> float:
	var camera := s.get_viewport().get_camera_3d() if s.is_inside_tree() else null
	return camera.global_position.distance_to(s.global_position) if camera != null else 0.0


func _may_drive(away: float) -> bool:
	if away > DRIVEN_NEAR:
		return false
	var n := 0
	for r: Variant in ragdolls:
		if is_instance_valid(r) and r is SkinnedRagdoll and (r as SkinnedRagdoll).driven():
			n += 1
	return n < MAX_DRIVEN


func _keep(skin: SkinnedRifleman) -> void:
	skin.ragdoll.set_collision_layers(L_RAGDOLL, _mask_all())
	ragdolls.append(skin.ragdoll)
	world.stat("skinned_ragdoll")


## The oldest lies still for good, to let another fall.
func _make_room() -> void:
	while ragdolls.size() >= MAX_RAGDOLLS:
		var old: Variant = ragdolls.pop_front()
		if is_instance_valid(old):
			old.finish()


# --- chunks ---------------------------------------------------------------------------

## Earth and stones thrown out of a crater: they arc, bounce, roll and lie there.
func blast_chunks(p: Vector3, size: float) -> void:
	var n := int(clampf(size * 3.0, 2.0, 9.0) * clampf(Settings.fx_mult(), 0.3, 1.0))
	for i in n:
		var s := randf_range(0.07, 0.2) * (0.8 + size * 0.25)
		var a := randf() * TAU
		var out := randf_range(2.5, 7.0) * sqrt(size)
		var v := Vector3(cos(a) * out, randf_range(5.0, 11.0) * sqrt(size), sin(a) * out)
		var col := Color(0.2, 0.16, 0.12) if randf() < 0.75 else Color(0.29, 0.28, 0.26)
		_chunk(p + Vector3(cos(a) * 0.6, 0.4, sin(a) * 0.6), Vector3(s, s * 0.7, s * 0.85), col, v, randf_range(14.0, 30.0), i)
	# and whatever else was lying close by gets thrown about
	var r := 2.0 + size * 3.0
	for rd: Variant in ragdolls:
		if is_instance_valid(rd) and not rd.done and rd.bodies.has("torso") and (rd.bodies.torso as RigidBody3D).global_position.distance_to(p) < r:
			rd.push(p, size * 4.0)
	for c: Variant in _chunks:
		var b: RigidBody3D = c[0]
		if b.global_position.distance_to(p) < r:
			b.freeze = false
			b.sleeping = false
			var d := b.global_position - p
			b.apply_central_impulse((d.normalized() + Vector3.UP) * size * 2.5 * b.mass / maxf(1.0, d.length()))
	# (the same push for those with no body yet, this blast's own among them)
	for c: Array in _thrown:
		var d: Vector3 = (c[0] as Vector3) - p
		if d.length() < r:
			c[3] = (c[3] as Vector3) + (d.normalized() + Vector3.UP) * size * 2.5 / maxf(1.0, d.length())


## Pieces of a wall, a crate or a vehicle when it's destroyed.
func debris(p: Vector3, col: Color, n: int) -> void:
	for i in mini(n, 14):
		var s := randf_range(0.14, 0.42)
		var v := Vector3(randf_range(-5, 5), randf_range(3, 9), randf_range(-5, 5))
		_chunk(p + Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.0), randf_range(-0.6, 0.6)), Vector3(s, s * 0.55, s * 0.8), col.darkened(randf_range(0.0, 0.3)), v, randf_range(20.0, 40.0))


func _chunk(p: Vector3, size: Vector3, col: Color, v: Vector3, life: float, stone_variant := -1) -> void:
	if _thrown.size() >= MAX_CHUNKS:
		_thrown.pop_front()
	_thrown.append([p, size, col, v, life, stone_variant])


## Gives the pieces thrown since the last time their bodies, the oldest lying
## about making way for them.
func _launch_thrown() -> void:
	if _thrown.is_empty():
		return
	for i in _chunks.size() + _thrown.size() - MAX_CHUNKS:
		(_chunks.pop_front()[0] as RigidBody3D).queue_free()
	for c: Array in _thrown:
		_launch(c[0], c[1], c[2], c[3], c[4], c[5])
	_thrown.clear()


func _launch(p: Vector3, size: Vector3, col: Color, v: Vector3, life: float, stone_variant: int) -> void:
	var b := RigidBody3D.new()
	b.mass = maxf(0.5, size.x * size.y * size.z * 1600.0)
	b.physics_material_override = _chunk_mat
	b.collision_layer = L_RAGDOLL
	b.collision_mask = _mask_all()
	b.gravity_scale = 2.0
	b.continuous_cd = true
	b.angular_damp = 0.4
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), p)
	b.linear_velocity = v
	b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	# The drawn piece follows the body and shrinks at the end: a stone keeps its
	# own shape (a unit stone scaled to the box), a splinter is a unit box.
	var kind := posmod(stone_variant, CHUNK_BOX) if stone_variant >= 0 else CHUNK_BOX
	var shape_scale := size * 0.5 if stone_variant >= 0 else size
	_chunks.append([b, kind, b.global_transform, b.global_transform, 0.0, life, shape_scale, col])
	_chunks_moved = true


## The mesh a chunk of this kind is drawn with.
static func chunk_mesh(kind: int) -> Mesh:
	if kind != CHUNK_BOX:
		return Res.alpine_stone(kind)
	if _unit_box == null:
		# (cut edges about as wide, scaled to a splinter, as Res.box gave each size)
		_unit_box = BevelMesh.make(Vector3.ONE, 0.1)
	return _unit_box


static var _unit_box: Mesh


## Where a chunk is drawn this frame, its size and end-of-life shrink included.
func chunk_transform(c: Array) -> Transform3D:
	var xf: Transform3D = c[3] if (c[0] as RigidBody3D).freeze else (c[2] as Transform3D).interpolate_with(c[3], Engine.get_physics_interpolation_fraction())
	var shrink := 1.0
	if float(c[4]) > float(c[5]):
		shrink = maxf(clampf(1.0 - (float(c[4]) - float(c[5])) / 2.0, 0.0, 1.0), 0.01)
	return Transform3D(xf.basis.orthonormalized() * Basis.from_scale(c[6] as Vector3 * shrink), xf.origin)


## Refills each shape's MultiMesh from the chunks lying about (only when one
## came, went or moved), with a box around them so it's culled like the nodes were.
func _draw_chunks() -> void:
	if _chunk_draw.is_empty():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true  # (each clod's colour, as Res.mat took it)
		m.roughness = 0.9
		for kind: int in CHUNK_BOX + 1:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = chunk_mesh(kind)
			mm.instance_count = MAX_CHUNKS
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = m
			add_child(mi)
			_chunk_draw.append(mi)
	if not _chunks_moved:
		return
	_chunks_moved = false
	var counts: Array[int] = []
	var boxes: Array[AABB] = []
	counts.resize(_chunk_draw.size())
	boxes.resize(_chunk_draw.size())
	for c: Array in _chunks:
		var kind: int = c[1]
		var mm := _chunk_draw[kind].multimesh
		var xf := chunk_transform(c)
		mm.set_instance_transform(counts[kind], xf)
		mm.set_instance_color(counts[kind], c[7])
		var near := AABB(xf.origin, Vector3.ZERO).grow(1.0)
		boxes[kind] = near if counts[kind] == 0 else boxes[kind].merge(near)
		counts[kind] += 1
	for kind: int in _chunk_draw.size():
		var mm := _chunk_draw[kind].multimesh
		mm.visible_instance_count = counts[kind]
		_chunk_draw[kind].visible = counts[kind] > 0
		if counts[kind] > 0:
			mm.custom_aabb = boxes[kind]


# --- tossed props -----------------------------------------------------------------------

## Throws a structure's model through the air from where it was, then sets it
## down where the server says it ended up. `size` is the model's bounding box.
func toss(who: Node3D, model: Node3D, from_xf: Transform3D, vel: Vector3, spin: Vector3, size: Vector3, mass: float) -> void:
	if model == null or not who.visible:
		return
	if world.cam and world.cam.cam.global_position.distance_to(who.global_position) > 200.0:
		return
	var final_local := model.transform
	var b := RigidBody3D.new()
	b.mass = mass
	b.physics_material_override = _mat
	b.collision_layer = L_RAGDOLL
	b.collision_mask = L_GROUND | Defs.L_COVER
	b.gravity_scale = 2.0
	b.continuous_cd = true
	b.angular_damp = 0.5
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size * 0.92
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	# the body's centre sits half a height up from the model's base
	var off := Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5, 0))
	# The cover collider is already at the landing spot. It belongs to
	# this same prop and must not shove its airborne model away.
	var st := who as Structure
	if st != null and st.body.is_valid():
		PhysicsServer3D.body_add_collision_exception(b.get_rid(), st.body)
	b.global_transform = from_xf * off
	b.linear_velocity = vel
	b.angular_velocity = spin
	model.global_transform = from_xf
	# VehicleKnockout._toss_plan fixes both the horizontal endpoint and the flight
	# time. Settle during descent, before the model appears parked.
	var flight := 2.0 * vel.y / 19.6 if st != null and st.skind == StructureKind.WRECK else 0.0
	_tosses.append([b, model, who, final_local, b.global_transform, b.global_transform, 0.0, off, from_xf, flight, from_xf.origin])


## A loose prop (a lamp post, a bench) thrown or toppled: it falls under
## physics and stays where it ends up (the oldest go after a while).
var _props: Array = []  # [body, model, prev, curr, t, offset]
const MAX_PROPS := 40


func prop(model: Node3D, from_xf: Transform3D, vel: Vector3, spin: Vector3, size: Vector3, mass: float) -> void:
	while _props.size() >= MAX_PROPS:
		var old: Array = _props.pop_front()
		(old[0] as Node).queue_free()
		(old[1] as Node).queue_free()
	var b := RigidBody3D.new()
	b.mass = mass
	b.physics_material_override = _mat
	b.collision_layer = L_RAGDOLL
	b.collision_mask = _mask_all()
	b.gravity_scale = 2.0
	b.continuous_cd = true
	b.angular_damp = 0.6
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	add_child(b)
	var off := Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5, 0))
	b.global_transform = from_xf * off
	b.linear_velocity = vel
	b.angular_velocity = spin
	if model.get_parent() != self:
		model.reparent(self)
	model.global_transform = from_xf
	_props.append([b, model, b.global_transform, b.global_transform, 0.0, off])


# --- stepping --------------------------------------------------------------------------

func _physics_process(_dt: float) -> void:
	_launch_thrown()  # (before the step, so they fly from the tick they were thrown in)
	for r: Variant in ragdolls:
		if is_instance_valid(r):
			r.capture()
	for c: Variant in _chunks:
		var b: RigidBody3D = c[0]
		c[2] = c[3]
		c[3] = b.global_transform
	for e: Variant in _tosses:
		var b2: RigidBody3D = e[0]
		e[4] = e[5]
		e[5] = b2.global_transform
	for pr: Variant in _props:
		var b3: RigidBody3D = pr[0]
		if not b3.freeze:
			pr[2] = pr[3]
			pr[3] = b3.global_transform


func _process(dt: float) -> void:
	var terrain_started := Time.get_ticks_usec()
	_update_ground_tiles()
	world.vp("cosmetic terrain collision", terrain_started)
	var bodies_started := Time.get_ticks_usec()
	_launch_thrown()
	var a := Engine.get_physics_interpolation_fraction()
	_tick_ragdolls(dt, a)
	_tick_chunks(dt)
	_draw_chunks()
	_tick_props(dt, a)
	_tick_tosses(dt, a)
	world.vp("cosmetic bodies", bodies_started)


## Ragdolls: each steps its own bones, and finished ones go.
func _tick_ragdolls(dt: float, a: float) -> void:
	for i in range(ragdolls.size() - 1, -1, -1):
		var r: Variant = ragdolls[i]
		if not is_instance_valid(r) or r.done:
			ragdolls.remove_at(i)
			continue
		r.update(dt, a)


## Broken chunks: those at rest stop being simulated, and old ones go.
func _tick_chunks(dt: float) -> void:
	for i in range(_chunks.size() - 1, -1, -1):
		var c: Array = _chunks[i]
		var b: RigidBody3D = c[0]
		c[4] = float(c[4]) + dt
		if not b.freeze:
			_chunks_moved = true
			# at rest: stop simulating it, it just lies there
			if float(c[4]) > 1.0 and (b.sleeping or b.linear_velocity.length() < 0.05):
				b.freeze = true
				c[3] = b.global_transform
		if float(c[4]) > float(c[5]):
			_chunks_moved = true
			if float(c[4]) - float(c[5]) >= 2.0:
				b.queue_free()
				_chunks.remove_at(i)


## Props knocked flying follow their bodies until they settle.
func _tick_props(dt: float, a: float) -> void:
	for pr: Variant in _props:
		var b4: RigidBody3D = pr[0]
		if b4.freeze:
			continue
		pr[4] = float(pr[4]) + dt
		(pr[1] as Node3D).global_transform = (pr[2] as Transform3D).interpolate_with(pr[3], a) * (pr[5] as Transform3D).affine_inverse()
		if float(pr[4]) > 1.0 and (b4.sleeping or b4.linear_velocity.length() < 0.05) or float(pr[4]) > 8.0:
			b4.freeze = true
			(pr[1] as Node3D).global_transform = b4.global_transform * (pr[5] as Transform3D).affine_inverse()


## Things a vehicle tossed aside fly, then settle onto where the battle has them.
func _tick_tosses(dt: float, a: float) -> void:
	for i in range(_tosses.size() - 1, -1, -1):
		var e: Array = _tosses[i]
		var b2: RigidBody3D = e[0]
		var model: Node3D = e[1]
		var who: Variant = e[2]
		# (a despawned prop stays valid a while, out of the tree: a road bulldozed it)
		if not is_instance_valid(who) or not is_instance_valid(model) or not (who as Node).is_inside_tree():
			b2.queue_free()
			_tosses.remove_at(i)
			continue
		e[6] = float(e[6]) + dt
		var t: float = e[6]
		var off: Transform3D = e[7]
		var final_xf: Transform3D = (who as Node3D).global_transform * (e[3] as Transform3D)
		var flight: float = e[9]
		if flight > 0.0:
			var u := minf(t / flight, 1.0)
			var pose := (e[4] as Transform3D).interpolate_with(e[5], a) * off.affine_inverse()
			pose = pose.interpolate_with(final_xf, smoothstep(0.5, 1.0, u))
			var travel := (e[10] as Vector3).lerp(final_xf.origin, u)
			pose.origin.x = travel.x
			pose.origin.z = travel.z
			model.global_transform = pose
			if u == 1.0:
				model.transform = e[3]
				b2.queue_free()
				_tosses.remove_at(i)
		elif t < 2.6 and not (t > 1.0 and b2.sleeping):
			model.global_transform = (e[4] as Transform3D).interpolate_with(e[5], a) * off.affine_inverse()
			e[8] = model.global_transform
		else:
			# settle onto where the battle has it
			e[8] = (e[8] as Transform3D).interpolate_with(final_xf, clampf(dt * 5.0, 0.0, 1.0))
			model.global_transform = e[8]
			if (e[8] as Transform3D).origin.distance_to(final_xf.origin) < 0.03 or t > 4.5:
				model.transform = e[3]
				b2.queue_free()
				_tosses.remove_at(i)
