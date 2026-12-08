class_name WindowRooms
extends RefCounted
## The rooms seen through a house's windows (interior mapping, after van
## Dongen, "Interior Mapping", 2008, as Spider-Man and The Matrix Awakens fill
## their cities' windows). There is no room behind the glass, only the pane:
## the glass shader (Mats SURFACE_SHADER, `interior_rooms`) carries the eye's
## ray on through it into a box the size of a room and colours whatever face
## of it the ray reaches first, the floor, the ceiling, the back or a side
## wall, with a piece of furniture standing in it and perhaps a curtain half
## drawn. So a street of windows shows rooms by day, dim toward the back, and
## by night a lamp lit in some of them, for the cost of a few sums a pixel and
## not a single extra mesh.
##
## What the shader needs to know of the window rides on each pane's UV:
## where on the window the point is (metres from its middle, across and up),
## and packed in above those, the window's width and height and the room's
## depth (pack()). Every other kind of glass (a lantern's, a vehicle's, a
## shard left in a frame) has UVs under 16 and shows no room. Which room it
## is (its wallpaper, its furniture, its curtain) the shader works out from
## where the window's middle is, as layout() does here, so a window keeps its
## room from one frame to the next, on every screen, without a number drawn.

## How deep a room is when the builder says nothing: a house's front room.
const DEPTH := 3.75
## Shop windows look into the shop.
const SHOP_DEPTH := 5.0
## The UV packing: the point's place on the window sits in the low 16 m
## (offset by 8, so a window up to 16 m across), the window's size and the
## room's depth in the whole multiples of 16 above it.
const SPAN := 16.0
## The rooms as painted (tools/rooms/bake_rooms.gd): 16 rooms, 4 across and 4
## down by day, the same again below by night. 0-13 a house's, 14-15 shops.
## The browser's renderer has no texture to spare for it and draws the rooms
## from a few flat colours instead.
const ATLAS := "res://assets/rooms/rooms.jpg"
const ROOMS := 16
const HOUSE_ROOMS := 14
## How many wallpapers and furnishings layout() picks among (as the shader).
const WALLS := 8
const PROPS := 4

static var _panes := {}


## A pane of `cell` (width, height) whose middle is `off` from the window's
## middle, in a window of `size`, looking into a room `depth` deep: a sheet
## 12 mm thick facing +z whose outside face carries the room's UVs (see pack()),
## its inside face none (from inside the house there's no room to see beyond
## the glass, only the street). Cached: a town's windows come in a few sizes.
static func pane(cell: Vector2, off: Vector2, size: Vector2, depth: float) -> ArrayMesh:
	var key := "%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.2f" % [cell.x, cell.y, off.x, off.y, size.x, size.y, depth]
	var m: ArrayMesh = _panes.get(key)
	if m != null:
		return m
	var hx := cell.x * 0.5
	var hy := cell.y * 0.5
	var hz := 0.006
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	# (a box's six faces, as BoxMesh winds them: outside +z first)
	var faces := [
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), hz, true],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), hz, false],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), hx, false],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), hx, false],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), hy, false],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), hy, false],
	]
	var half := Vector3(hx, hy, hz)
	for f: Array in faces:
		var fn: Vector3 = f[0]
		var fu: Vector3 = f[1]
		var fv: Vector3 = f[2]
		var c := fn * float(f[3])
		var eu := fu * absf(fu.dot(half))
		var ev := fv * absf(fv.dot(half))
		var corners := [c - eu - ev, c + eu - ev, c + eu + ev, c - eu + ev]
		for i: int in [0, 2, 1, 0, 3, 2]:
			var p: Vector3 = corners[i]
			v.append(p)
			n.append(fn)
			uv.append(pack(off + Vector2(p.x, p.y), size, depth) if bool(f[4]) else Vector2.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Mats.keep_arrays(m, arrays)
	_panes[key] = m
	return m


## A point `at` on a window of `size` (metres from its middle), packed with the
## window's size and the room's depth into one UV (as the shader unpacks it):
## x = at.x + 8 + 16 * (half-width in quarter metres + 32 * depth in half metres),
## y = at.y + 8 + 16 * height in tenths of a metre.
static func pack(at: Vector2, size: Vector2, depth: float) -> Vector2:
	var qw := clampi(roundi(size.x * 2.0), 1, 31)
	var qd := clampi(roundi(depth * 2.0), 2, 40)
	var qh := clampi(roundi(size.y * 10.0), 1, 99)
	return Vector2(at.x + SPAN * 0.5 + SPAN * float(qw + 32 * qd), at.y + SPAN * 0.5 + SPAN * float(qh))


## The window, its size and the room's depth back out of a packed UV: [at,
## size, depth] (as the shader reads them).
static func unpack(uv: Vector2) -> Array:
	var kx := floorf(uv.x / SPAN)
	var ky := floorf(uv.y / SPAN)
	var qd := floorf(kx / 32.0)
	var qw := kx - 32.0 * qd
	return [Vector2(uv.x - SPAN * kx - SPAN * 0.5, uv.y - SPAN * ky - SPAN * 0.5), Vector2(qw * 0.5, ky * 0.1), qd * 0.5]


## Which room a window at `middle` (its middle, in the world) looks into, as
## the shader picks it: a hash of the half-metre cell the middle is in.
##   wall     which of WALLS wallpapers or paints
##   stripes  whether the paper is striped
##   prop     0 nothing, 1 a table, 2 a dresser or bookcase on the back wall, 3 a sofa
##   curtain  how far a curtain is drawn across (0..1 of the width; 0 open)
##   side     which side it's drawn from (-1 left, 1 right)
##   shift    where the room sits behind the window, -0.5..0.5 of the play either side
static func layout(middle: Vector3) -> Dictionary:
	var h := room_hash(middle)
	var c := (h >> 6) & 3
	return {
		"wall": h & 7,
		"stripes": (h >> 3) & 1 == 1,
		"prop": (h >> 4) & 3,
		"curtain": (0.15 + 0.3 * float((h >> 8) & 15) / 15.0) if c < 2 else 0.0,
		"side": -1 if c == 0 else 1,
		"shift": float((h >> 12) & 15) / 15.0 - 0.5,
	}


## The hash layout() reads (the shader's, bit for bit: 32-bit unsigned sums).
static func room_hash(middle: Vector3) -> int:
	const M := 0xFFFFFFFF
	var x := (floori(middle.x * 2.0 + 0.5) + 65536) & M
	var y := (floori(middle.y * 2.0 + 0.5) + 65536) & M
	var z := (floori(middle.z * 2.0 + 0.5) + 65536) & M
	var h := ((x * 1597334677) & M) ^ ((y * 2654435761) & M) ^ ((z * 3812015801) & M)
	h = ((h ^ (h >> 16)) * 2246822519) & M
	h ^= h >> 13
	h = ((h * 3266489917) & M)
	h ^= h >> 16
	return h
