class_name FootGrid
extends RefCounted
## Where a man can stand and step, as a player's own copy of the battle can
## tell it. The routes (Nav) are the host's alone: a client is never sent
## them, and weighing a whole map for the sake of an order's preview would be
## seconds of its loading. But it has all the routes' infantry grid is made of:
## the slopes, the water and every structure's parts. So the ground under the
## cursor is worked out here from those, a 16 m square at a time as it's first
## asked about, by the sums Nav._raster and Nav._recompute do for the host. The
## preview then places a squad as the host will when the order arrives
## (TerrainMap.slots). Only a fire's heat is missing: the host's own.

const T := 16  # cells along a square's side
const SHIFT := 4

var terrain: TerrainMap
var kinds := PackedByteArray()  # Nav.FREE / LOW / SLOW / SOLID, where its square is known
var _known := PackedByteArray()  # per square: worked out since the last change
var _side := 0  # squares along the map's side
var _any := false


func _init(tm: TerrainMap) -> void:
	terrain = tm
	_side = (Nav.N + T - 1) >> SHIFT
	kinds.resize(Nav.N * Nav.N)
	_known.resize(_side * _side)


## A structure went up, came down or changed shape: every square is worked out
## again when it's next asked about (only those near the cursor ever are).
func clear() -> void:
	if _any:
		_known.fill(0)
		_any = false


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x + Nav.H), 0, Nav.N - 1), clampi(floori(p.z + Nav.H), 0, Nav.N - 1))


func center(c: Vector2i) -> Vector3:
	return Vector3(c.x - Nav.H + 0.5, 0.0, c.y - Nav.H + 0.5)


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < Nav.N and c.y < Nav.N


func _kind(x: int, z: int) -> int:
	var sq := (z >> SHIFT) * _side + (x >> SHIFT)
	if _known[sq] == 0:
		_fill(x >> SHIFT, z >> SHIFT)
		_known[sq] = 1
		_any = true
	return kinds[z * Nav.N + x]


func kind_at(p: Vector3) -> int:
	var c := cell_of(p)
	return _kind(c.x, c.y)


func walkable(p: Vector3) -> bool:
	var water: Variant = terrain.world.water
	return kind_at(p) != Nav.SOLID and (not water or not water.too_deep(p))


## One square's cells: the slope and the water under each, and the parts of
## the structures that reach into it (padded as Nav._raster pads them).
func _fill(sx: int, sz: int) -> void:
	var n := Nav.N
	var h := Nav.H
	var x0 := sx << SHIFT
	var z0 := sz << SHIFT
	var x1 := mini(x0 + T, n) - 1
	var z1 := mini(z0 + T, n) - 1
	var world: Variant = terrain.world
	var water: Variant = world.water
	var slopes := terrain.slopes
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var idx := z * n + x
			var k := Nav.FREE
			if not slopes.is_empty() and slopes[idx] > Nav.INF_SLOPE:
				k = Nav.SOLID
			elif water and water.cell_too_deep(Vector3(x - h + 0.5, 0.0, z - h + 0.5)):
				k = Nav.SOLID
			kinds[idx] = k
	var mid := Vector3((x0 + x1 + 1) * 0.5 - h, 0.0, (z0 + z1 + 1) * 0.5 - h)
	for st: Variant in world.structures_near(mid, T * 0.75 + Nav.PAD_INF):
		for part: Dictionary in st.nav_parts():
			var ik: int = part.i
			if ik == Nav.FREE:
				continue
			var c: Vector2 = part.c
			var hi: Vector2 = (part.h as Vector2) + Vector2(Nav.PAD_INF, Nav.PAD_INF)
			var yaw: float = part.yaw
			var ex := absf(cos(yaw)) * hi.x + absf(sin(yaw)) * hi.y
			var ez := absf(sin(yaw)) * hi.x + absf(cos(yaw)) * hi.y
			var axes: Array = Defs._axes(yaw)
			var along: Vector2 = axes[0]
			var across: Vector2 = axes[1]
			for z in range(maxi(z0, floori(c.y - ez + h)), mini(z1, floori(c.y + ez + h)) + 1):
				for x in range(maxi(x0, floori(c.x - ex + h)), mini(x1, floori(c.x + ex + h)) + 1):
					var d := Vector2(x - h + 0.5, z - h + 0.5) - c
					if absf(d.dot(along)) <= hi.x and absf(d.dot(across)) <= hi.y:
						var idx := z * n + x
						kinds[idx] = maxi(kinds[idx], ik)


## Nav.nearest_walkable, for a man on foot.
func nearest_walkable(p: Vector3) -> Vector3:
	var c := cell_of(p)
	var water: Variant = terrain.world.water
	var deep: bool = water != null and water.too_deep(p)
	if not deep and _kind(c.x, c.y) != Nav.SOLID:
		return p
	return center(_nearest_free(c, Nav.N if deep else 9))


func _nearest_free(c: Vector2i, radius: int) -> Vector2i:
	var water: Variant = terrain.world.water
	for r in range(1, radius + 1):
		for dx in range(-r, r + 1):
			for dz: int in [-r, r]:
				# (the water asked first: far out at sea no square is worked out
				# for the sake of cells nobody could stand in anyway)
				var a := Vector2i(c.x + dx, c.y + dz)
				if _in_bounds(a) and not (water and water.too_deep(center(a))) and _kind(a.x, a.y) != Nav.SOLID:
					return a
				var b := Vector2i(c.x + dz, c.y + dx)
				if _in_bounds(b) and not (water and water.too_deep(center(b))) and _kind(b.x, b.y) != Nav.SOLID:
					return b
	return c


## Nav._line_free for a man on foot (named as there: TerrainMap asks whichever
## of the two this copy of the battle has).
func _line_free(a: Vector3, b: Vector3, _vehicle := false, _tracks := false) -> bool:
	var d := b - a
	var steps := int(d.length() / 0.5) + 1
	var water: Variant = terrain.world.water
	var mind_trench: bool = terrain.trench[terrain.idx_of(a)] > 0 and terrain.trench[terrain.idx_of(b)] > 0
	var previous := cell_of(a)
	var previous_point := a
	for s in range(1, steps + 1):
		var p := b if s == steps else a + d * (float(s) / steps)
		var c := cell_of(p)
		if c.x != previous.x and c.y != previous.y:
			var side := _corner_side(previous_point, p, previous, c)
			if side != 1 and _kind(c.x, previous.y) != Nav.FREE:
				return false
			if side != 0 and _kind(previous.x, c.y) != Nav.FREE:
				return false
		if s == steps:
			break
		previous = c
		previous_point = p
		if _kind(c.x, c.y) != Nav.FREE:
			return false
		if water and water.too_deep(p):
			return false
		if mind_trench and terrain.trench[terrain.idx_of(p)] == 0:
			return false
	return true


func _corner_side(p0: Vector3, p1: Vector3, a: Vector2i, b: Vector2i) -> int:
	var tx := (float(maxi(a.x, b.x)) - Nav.H - p0.x) / (p1.x - p0.x)
	var tz := (float(maxi(a.y, b.y)) - Nav.H - p0.z) / (p1.z - p0.z)
	if absf(tx - tz) < 0.0001:
		return 2
	return 0 if tx < tz else 1
