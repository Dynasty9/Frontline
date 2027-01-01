class_name RoomStands
extends RefCounted
## What of a room's furniture stops a man walking through it in person: where
## each piece stands on the floor. Worked out from the house alone, never from
## its model, so a battle's host, which draws nothing, has every piece where
## the players see it (BuildingInteriors lays them out from the same numbers).

## How near a piece the middle of him gets (m): a tall one fills his eyes, a
## low one he leans over.
const TALL := 0.36
const LOW := 0.25
const NEAR := 4.5  # how far off a floor or a wall may have its middle, past its own radius, and still be looked at

static var _known := {}  # a structure's id and looks -> its pieces


## The stream a wall's furniture is picked from: of what two walls that share
## a model have in common, and the same with and without a picture to draw.
static func wall_stream(st: Structure) -> RandomNumberGenerator:
	var out := RandomNumberGenerator.new()
	out.seed = hash([roundi(st.size.x * 100.0), roundi(st.size.y), st.ends, st.shop]) ^ 0x40e5c1
	return out


## The stream a floor's table and shelving are laid out from.
static func floor_stream(st: Structure) -> RandomNumberGenerator:
	var out := RandomNumberGenerator.new()
	out.seed = ((st.look if st.look > 0 else st.eid) * 7919 + st.variant) ^ 0x7ab1e5
	return out


## The pieces at `st` (a house's wall or floor), each [its middle and turn on
## the map, half its width and depth, how near he gets].
static func of(st: Structure) -> Array:
	if st.skind != StructureKind.HOUSE_WALL and st.skind != StructureKind.FLOOR:
		return []
	var key := [st.eid, st.variant, st.position, st.yaw]
	if _known.has(key):
		return _known[key]
	if _known.size() > 400:
		_known.clear()
	var at := Transform3D(Basis(Vector3.UP, st.yaw), st.position)
	var out := []
	if st.skind == StructureKind.FLOOR:
		_on_floor(st, at, out)
	elif st.variant == 0 and not BuildingMaterials.house(int(st.size.y)) in ["timber", "church"]:
		# (the room's side of the wall, looking into it, as HouseModel has it)
		var room := at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.2))
		var home := wall_stream(st)
		if st.shop:
			_add(out, room, Vector2(0, 0.25), Vector2(maxf(st.size.x * 0.5 - BuildingInteriors.REACH, 0.0), 0.25), TALL)
		elif home.randf() < 0.8:
			var piece := BuildingInteriors.choose(st.size.x, home)
			var tall: bool = piece.kind in [&"wardrobe", &"bookcase", &"kitchen"]
			_add(out, room, Vector2(piece.x, piece.d * 0.5), Vector2(piece.w, piece.d) * 0.5, TALL if tall else LOW)
	_known[key] = out
	return out


static func _on_floor(st: Structure, at: Transform3D, out: Array) -> void:
	var home := floor_stream(st)
	if st.variant == 0 and st.size.x > 4.5 and st.size.z > 4.5 and home.randf() < 0.75:
		home.randi()  # (its wood)
		var t := at * BuildingInteriors.table_at(st.size, home)
		_add(out, t, Vector2.ZERO, BuildingInteriors.TABLE * 0.5, LOW)
	elif st.variant == 3 and st.entry >= 0:
		var turn: float = BuildingInteriors.SHOP_TURN[clampi(st.entry, 0, 3)]
		var size := Vector3(st.size.z, st.size.y, st.size.x) if st.entry >= 2 else st.size
		var shop := at * Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		for r: Rect2 in BuildingInteriors.shop_plan(size, home.seed):
			_add(out, shop, r.get_center(), r.size * 0.5, LOW)


static func _add(out: Array, room: Transform3D, c: Vector2, half: Vector2, near: float) -> void:
	out.append([room * Transform3D(Basis.IDENTITY, Vector3(c.x, 0, c.y)), half, near])


## `step` as the furniture round him lets him take it, sliding along what's in
## his way. A piece he's already in lets him out.
static func beside(pos: Vector3, step: Vector3, world: World) -> Vector3:
	if world.structures_near(pos, 0.6, true).is_empty():
		return step  # (no house's floor under him)
	for st: Structure in world.structures_near(pos, NEAR):
		for piece: Array in of(st):
			step = past(pos, step, piece[0], piece[1] + Vector2.ONE * float(piece[2]))
	return step


## `step` past one piece: its middle and turn `at`, `reach` how far out from
## that he's kept, either way.
static func past(pos: Vector3, step: Vector3, at: Transform3D, reach: Vector2) -> Vector3:
	var back := at.affine_inverse()
	var from := back * pos
	var to := back * (pos + step)
	if absf(to.x) >= reach.x or absf(to.z) >= reach.y:
		return step
	# (the face he came in by is the one he's still outside of)
	if absf(from.x) >= reach.x:
		to.x = signf(from.x) * reach.x
	elif absf(from.z) >= reach.y:
		to.z = signf(from.z) * reach.y
	elif Vector2(to.x, to.z).length() >= Vector2(from.x, from.z).length():
		return step  # (in it already, on his way out)
	else:
		return Vector3.ZERO
	return Vector3((at * to).x - pos.x, step.y, (at * to).z - pos.z)
