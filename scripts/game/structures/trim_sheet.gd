class_name TrimSheet
extends RefCounted
## The trim sheet: one picture of strips, each as long as the sheet and
## repeating along it, of the worn edges a building is finished with (chipped
## cast concrete, bolted and welded plate, rubbed steel angle). A part laid
## with it is a plain box or a few flat faces whose UVs run a strip along
## them, so its rounded arris, chips, bolts and rust are in the picture and
## cost no triangles. All of it is one surface (the "trim" preset), however
## many strips a building shows, tinted part by part like any other.
## The picture is drawn by tools/bake_trim_sheet.py.

## The surface parts are drawn in (a MaterialPresets kind).
const KIND := "trim"
## The sheet's size in pixels; a pixel is drawn as a millimetre.
const SHEET := Vector2(2048, 1024)
## Where each strip lies down the sheet: its top and its height, in pixels
## (as tools/bake_trim_sheet.py prints them).
const STRIPS := {
	"edge": Vector2(6, 160),  # a slab's edge or a cast frame, both arrises chipped, the ties' plugged holes
	"lintel": Vector2(178, 150),  # chipped along its foot, a bar showing, a crack
	"sill": Vector2(340, 100),  # a sill's nose, rain run down it
	"arris": Vector2(452, 60),  # a corner knocked about all along
	"cap": Vector2(524, 130),  # a top out in the rain: pitted, damp
	"plate": Vector2(666, 150),  # a plate bolted along its edge, lapped over the next
	"weld": Vector2(828, 40),  # a bead between two plates
	"angle": Vector2(880, 70),  # a steel angle's leg, screwed back
	"bar": Vector2(962, 50),  # a flat bar, rubbed along its edges
}
## How many places along the sheet a part may start from: two sills of a size
## side by side needn't be chipped alike, and a town still shares its meshes.
const STARTS := 4

static var _meshes := {}


## Which of the STARTS a part at `p` in kit `k` takes: by where it stands, so
## it draws no random number and is the same every time.
static func start(k: BuildingKit, p: Vector3) -> int:
	var at := (k.sink.at * k.to_model(p) * 20.0).round()
	return posmod(hash(Vector3i(at)), STARTS)


## A box of `size` centred on `p`, its long faces (x or y, whichever is
## longer) laid with `strip`, its top with `top` (the same strip if none):
## what BuildingKit.box() is to a plain surface, in an eighth of the corners.
static func board(k: BuildingKit, size: Vector3, p: Vector3, strip: String, col: Color, top := "", rot := Vector3.ZERO, shadow := true) -> void:
	k.part(board_mesh(size, strip, top if top != "" else strip, start(k, p)), KIND, Mats.place(p, rot), col, shadow)


static func board_mesh(size: Vector3, strip: String, top: String, from := 0) -> ArrayMesh:
	var key := "%.3f,%.3f,%.3f|%s|%s|%d" % [size.x, size.y, size.z, strip, top, from]
	var m: ArrayMesh = _meshes.get(key)
	if m != null:
		return m
	var faces := Faces.new()
	var h := size * 0.5
	var u := float(from) / STARTS
	var upright := size.y > size.x
	for side: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN]:
		# (each face's two directions: along the strip, and across it from its
		# top edge to its foot)
		var along := Vector3.UP if upright else Vector3.RIGHT
		if absf(side.dot(along)) > 0.5:
			along = Vector3.RIGHT if upright else Vector3.BACK
		var down := along.cross(side)
		if down.y > 0.5 or (side == Vector3.UP and down.z < 0.0):
			down = -down
		var a := along * h
		var d := down * h
		var c := side * h
		faces.quad(c - a - d, c + a - d, c + a + d, c - a + d, side, top if side == Vector3.UP else strip, u)
	m = faces.mesh()
	_meshes[key] = m
	return m


## The band of flat faces between two outlines of as many corners, `lower` at
## height `y0` and `upper` at `y1` (in plan: x and z), a strip run right round
## it: the edge of a roof slab.
static func band_mesh(key: String, y0: float, lower: PackedVector2Array, y1: float, upper: PackedVector2Array, strip: String) -> ArrayMesh:
	key = "band|" + key
	var m: ArrayMesh = _meshes.get(key)
	if m != null:
		return m
	var faces := Faces.new()
	var mid := Res.average(lower)
	var u := 0.0
	for i in lower.size():
		var j := (i + 1) % lower.size()
		var foot_a := Vector3(lower[i].x, y0, lower[i].y)
		var foot_b := Vector3(lower[j].x, y0, lower[j].y)
		var top_a := Vector3(upper[i].x, y1, upper[i].y)
		var top_b := Vector3(upper[j].x, y1, upper[j].y)
		var out := (foot_b - foot_a).cross(top_a - foot_a).normalized()
		if out.dot(foot_a + foot_b - Vector3(mid.x, y0, mid.y) * 2.0) < 0.0:
			out = -out
		u += faces.quad(top_a, top_b, foot_b, foot_a, out, strip, u)
	m = faces.mesh()
	_meshes[key] = m
	return m


## Flat faces gathered into one mesh.
class Faces:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()

	## A face with its corners at `a` and `b` along the strip's top edge and
	## `c` and `d` back along its foot, seen from `out`, begun `u` along the
	## sheet. The strip is stretched to the face's width and as much along it,
	## so its bolts stay round. Returns how much of the sheet it ran over.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, strip: String, u: float) -> float:
		var row: Vector2 = STRIPS[strip]
		var wide := maxf(((a + b) - (c + d)).length() * 0.5, 0.001)
		var run := func(p: Vector3) -> float: return (p - a).dot((b - a).normalized()) / wide * row.y / SHEET.x
		# (half a pixel in from the strip's border)
		var v0 := (row.x + 0.5) / SHEET.y
		var v1 := (row.x + row.y - 0.5) / SHEET.y
		var corners: Array[Vector3] = [a, b, c, d]
		var at: Array[Vector2] = [Vector2(u, v0), Vector2(u + run.call(b), v0), Vector2(u + run.call(c), v1), Vector2(u + run.call(d), v1)]
		# (wound the way Godot draws front faces: see BuildingKit._tri)
		var order: Array[int] = [0, 1, 2, 0, 2, 3]
		if (b - a).cross(c - a).dot(out) > 0.0:
			order = [0, 2, 1, 0, 3, 2]
		for i in order:
			v.append(corners[i])
			n.append(out)
			uv.append(at[i])
		return at[1].x - u

	func mesh() -> ArrayMesh:
		var arrays := MeshArrays.surface(v, n)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		return MeshArrays.kept_mesh(arrays)
