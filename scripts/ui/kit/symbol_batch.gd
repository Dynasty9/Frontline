class_name SymbolBatch
extends RefCounted
## Map symbols and strength pips drawn as MultiMeshes: one draw call for every
## symbol of a kind on screen, and one for every pip, rather than a textured
## quad or a rectangle each, interleaved with the rings and names between
## them (which kept Godot's 2D renderer from batching them). The overlay
## still works out where each goes (it nudges crowded symbols apart and
## remembers what's under the cursor), then hands them here and draws them
## with draw(), at the point in its own drawing where they belong.

## The atlas's cells, one quad mesh each (its UVs on that cell), and the
## instances of it this refresh: key -> [MultiMesh, count, buffer]
var _kinds := {}
var _atlas: Texture2D
var _plain: Array = [null, 0, PackedFloat32Array()]  # untextured rectangles (the pips)

const STRIDE := 12  # a 2D transform (8 floats) and a colour (4)


## Starts a refresh: no symbols, no pips.
func begin(atlas: Texture2D) -> void:
	if atlas != _atlas:
		_atlas = atlas
		_kinds.clear()  # (a rebuilt atlas: its cells' UVs may have moved)
	for k: Variant in _kinds:
		_kinds[k][1] = 0
	_plain[1] = 0


## A symbol: the atlas cell `cell` (in atlas pixels) drawn `size` pixels
## square, centred on `c`.
func add(key: String, cell: Rect2, c: Vector2, size: float, col: Color) -> void:
	var kind: Array = _kinds.get(key, [])
	if kind.is_empty():
		var tex := Vector2(_atlas.get_size())
		kind = [_multimesh(_quad(Rect2(cell.position / tex, cell.size / tex))), 0, PackedFloat32Array()]
		_kinds[key] = kind
	_put(kind, Vector2(size, size), c, col)


## A plain rectangle (a pip, or the dark strip under a row of them).
func add_rect(r: Rect2, col: Color) -> void:
	if _plain[0] == null:
		_plain[0] = _multimesh(_quad(Rect2(0, 0, 1, 1)))
	_put(_plain, r.size, r.get_center(), col)


## A row of `colors.size()` plain rectangles `size` large, the first centred
## on `c` and each after it `step` further along, each its colour at `alpha`
## (a squad's pips: as add_rect for each, in one call).
func add_row(c: Vector2, step: float, size: Vector2, colors: PackedColorArray, alpha: float) -> void:
	if _plain[0] == null:
		_plain[0] = _multimesh(_quad(Rect2(0, 0, 1, 1)))
	var n: int = _plain[1]
	var count := colors.size()
	var buf: PackedFloat32Array = _plain[2]
	_plain[2] = PackedFloat32Array()  # (as in _put)
	if buf.size() < (n + count) * STRIDE:
		buf.resize(maxi(16, (n + count) * 2) * STRIDE)
	var i := n * STRIDE
	var x := c.x
	for col: Color in colors:
		buf[i] = size.x
		buf[i + 1] = 0.0
		buf[i + 2] = 0.0
		buf[i + 3] = x
		buf[i + 4] = 0.0
		buf[i + 5] = size.y
		buf[i + 6] = 0.0
		buf[i + 7] = c.y
		buf[i + 8] = col.r
		buf[i + 9] = col.g
		buf[i + 10] = col.b
		buf[i + 11] = alpha
		i += STRIDE
		x += step
	_plain[2] = buf
	_plain[1] = n + count


## Draws the symbols on `ci` (with the atlas), here in its drawing order.
func draw_symbols(ci: CanvasItem) -> void:
	for k: Variant in _kinds:
		_flush(ci, _kinds[k], _atlas)


## Draws the plain rectangles on `ci`, here in its drawing order.
func draw_rects(ci: CanvasItem) -> void:
	_flush(ci, _plain, null)


static func _put(kind: Array, size: Vector2, c: Vector2, col: Color) -> void:
	var n: int = kind[1]
	var buf: PackedFloat32Array = kind[2]
	# (taken out of the list while it's written: a packed array is copied on
	# its first write while anything else holds it too, and with the list
	# still holding it every symbol or pip copied the whole buffer)
	kind[2] = PackedFloat32Array()
	if buf.size() < (n + 1) * STRIDE:
		buf.resize(maxi(16, (n + 1) * 2) * STRIDE)
	var i := n * STRIDE
	# (Transform2D in a MultiMesh buffer: x.x, y.x, -, origin.x, x.y, y.y, -, origin.y)
	buf[i] = size.x
	buf[i + 1] = 0.0
	buf[i + 2] = 0.0
	buf[i + 3] = c.x
	buf[i + 4] = 0.0
	buf[i + 5] = size.y
	buf[i + 6] = 0.0
	buf[i + 7] = c.y
	buf[i + 8] = col.r
	buf[i + 9] = col.g
	buf[i + 10] = col.b
	buf[i + 11] = col.a
	kind[2] = buf
	kind[1] = n + 1


static func _flush(ci: CanvasItem, kind: Array, tex: Texture2D) -> void:
	var n: int = kind[1]
	if n == 0 or kind[0] == null:
		return
	var mm: MultiMesh = kind[0]
	var buf: PackedFloat32Array = kind[2]
	var cap := buf.size() / STRIDE
	if mm.instance_count != cap:
		mm.instance_count = cap
	mm.buffer = buf
	mm.visible_instance_count = n
	ci.draw_multimesh(mm, tex)


static func _multimesh(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = mesh
	return mm


## A unit square centred on the origin (y down), its UVs over `uv`.
static func _quad(uv: Rect2) -> ArrayMesh:
	var v := PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	var t := PackedVector2Array([uv.position, Vector2(uv.end.x, uv.position.y), uv.end, Vector2(uv.position.x, uv.end.y)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = t
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am
