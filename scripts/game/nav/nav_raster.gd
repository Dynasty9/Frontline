class_name NavRaster
extends RefCounted
## Whole-map cell data. Only the small cluster grids need A* search storage.

var side: int
var solid := PackedByteArray()
var weight := PackedFloat32Array()
## Cells that really changed since they were last asked about (HNav.mark_cell).
var changed := {}
var regions := PackedInt32Array()
var region_parent := PackedInt32Array()
## A spot closed in by walls is looked for this far round each end of a route
## (see disconnected; the same figures as native/src/cell_pockets.rs).
const POCKET_CELLS := 256
const POCKET_REACH := 31
## Without the extension (the browser) the script looks over fewer: each cell
## costs it a hundred times as much, and every route asks. Most pockets are a
## man's own place or two, and a bigger one is left to the full search.
const SCRIPT_CELLS := 24
## How many cells nearest_reached steps to at most (as in cell_pockets.rs).
const NEAREST_STEPS := 64
var _pockets: RefCounted = ClassDB.instantiate("CellPockets") if ClassDB.class_exists("CellPockets") else null

func _init(n: int) -> void:
	side = n
	solid.resize(n * n)
	weight.resize(n * n)
	weight.fill(1.0)

func is_in_boundsv(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < side and c.y < side

func is_point_solid(c: Vector2i) -> bool:
	return not is_in_boundsv(c) or solid[c.y * side + c.x] != 0

func set_point_solid(c: Vector2i, value: bool) -> void:
	assert(is_in_boundsv(c))
	var i := c.y * side + c.x
	var opened := solid[i] != 0 and not value
	if (solid[i] != 0) != value:
		changed[i] = true
	solid[i] = 1 if value else 0
	if opened and not regions.is_empty():
		if regions[i] < 0:
			regions[i] = region_parent.size()
			region_parent.append(region_parent.size())
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = c + d
			if is_in_boundsv(q) and not is_point_solid(q):
				region_parent[_region_root(regions[q.y * side + q.x])] = _region_root(regions[i])

## set_point_solid and set_point_weight_scale in one, for the cell at index i:
## the weight as it is now stored (to a float's precision), for HNav.mark_cell.
func set_cell(c: Vector2i, i: int, value: bool, w: float) -> float:
	assert(i == c.y * side + c.x and is_finite(w) and w >= 0.0)
	if solid[i] != 0 and not value:
		set_point_solid(c, false)  # (an opening joins regions: see there)
	elif value and solid[i] == 0:
		solid[i] = 1
		changed[i] = true
	var before := weight[i]
	weight[i] = w
	if weight[i] != before:
		changed[i] = true
	return weight[i]

func get_point_weight_scale(c: Vector2i) -> float:
	assert(is_in_boundsv(c))
	return weight[c.y * side + c.x]

func set_point_weight_scale(c: Vector2i, value: float) -> void:
	assert(is_in_boundsv(c) and is_finite(value) and value >= 0.0)
	var i := c.y * side + c.x
	var before := weight[i]
	weight[i] = value
	if weight[i] != before:
		changed[i] = true

## The explicit --bench-nav diagnostic still compares against a flat search.
func reference_grid() -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, side, side)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in side:
		for x in side:
			var i := y * side + x
			if solid[i] != 0:
				grid.set_point_solid(Vector2i(x, y), true)
			if weight[i] != 1.0:
				grid.set_point_weight_scale(Vector2i(x, y), weight[i])
	return grid


## Closed passages can leave false positives, never reject a newly opened route.
## The hierarchy still checks the actual obstacles; openings merge these coarse regions.
## (On a worker thread, one grid to a thread: see Nav.finalize. Each region
## takes the number of its first cell in reading order, however it's filled,
## so the four neighbours are written out rather than gathered in an array a
## cell: twelve million arrays on a big map. Typed, and kept as x and y so
## nothing divides whole numbers, as worker code must: see AGENTS.md.)
func build_regions() -> void:
	var labels := PackedInt32Array()
	labels.resize(side * side)
	labels.fill(-1)
	var parents := PackedInt32Array()
	var px := PackedInt32Array()
	var py := PackedInt32Array()
	for y0 in side:
		for x0 in side:
			var i := y0 * side + x0
			if solid[i] != 0 or labels[i] >= 0:
				continue
			var label := parents.size()
			parents.append(label)
			labels[i] = label
			px.append(x0)
			py.append(y0)
			while not px.is_empty():
				var last := px.size() - 1
				var x := px[last]
				var y := py[last]
				px.resize(last)
				py.resize(last)
				var j := y * side + x
				if x > 0 and solid[j - 1] == 0 and labels[j - 1] < 0:
					labels[j - 1] = label
					px.append(x - 1)
					py.append(y)
				if x < side - 1 and solid[j + 1] == 0 and labels[j + 1] < 0:
					labels[j + 1] = label
					px.append(x + 1)
					py.append(y)
				if y > 0 and solid[j - side] == 0 and labels[j - side] < 0:
					labels[j - side] = label
					px.append(x)
					py.append(y - 1)
				if y < side - 1 and solid[j + side] == 0 and labels[j + side] < 0:
					labels[j + side] = label
					px.append(x)
					py.append(y + 1)
	regions = labels
	region_parent = parents


func _region_root(label: int) -> int:
	while region_parent[label] != label:
		region_parent[label] = region_parent[region_parent[label]]
		label = region_parent[label]
	return label


## Whether there's surely no way from open cell a to open cell b. The regions
## know it of the map as it was laid out, but they only ever join up: a spot a
## wall has closed in since still counts as part of the country round it. A man
## told to go to one (his place behind the new wall) had the whole map searched
## for a way, 15 to 35 ms, and again every tick while the route graph caught up
## with the wall. So the few cells round each end are looked over first.
func disconnected(a: Vector2i, b: Vector2i) -> bool:
	if regions.is_empty():
		return false
	var ra := regions[a.y * side + a.x]
	var rb := regions[b.y * side + b.x]
	if ra < 0 or rb < 0 or _region_root(ra) != _region_root(rb):
		return true
	if _pockets:
		return _pockets.call("apart", solid, side, a, b)
	return a != b and (_closed_in(a, b) or _closed_in(b, a))


## True if all that can be reached from `from` is a pocket of a few cells and
## `to` isn't one of them (cell_pockets.rs does the same, for up to POCKET_CELLS).
func _closed_in(from: Vector2i, to: Vector2i, most := SCRIPT_CELLS) -> bool:
	# (most ends are out in the open: a long clear stretch along the row says
	# so in one look, and this is asked of every route)
	var i := from.y * side + from.x
	if from.x + POCKET_REACH + 1 < side and solid.slice(i, i + POCKET_REACH + 2).find(1) < 0:
		return false
	var found: Array[Vector2i] = [from]
	var seen: Dictionary[Vector2i, bool] = {from: true}
	var k := 0
	while k < found.size():
		var c := found[k]
		k += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q := c + d
			if is_point_solid(q):
				continue
			if q == to or absi(q.x - from.x) > POCKET_REACH or absi(q.y - from.y) > POCKET_REACH:
				return false
			if seen.has(q):
				continue
			if found.size() >= most:
				return false
			seen[q] = true
			found.append(q)
	return true


## The cell nearest `aim` that a short search from the open cell `from`
## reaches: always on from the open cell nearest `aim`, 64 cells at most. (A
## squad hemmed in by walls asks this for most of its men in a tick.)
func nearest_reached(from: Vector2i, aim: Vector2i) -> Vector2i:
	if _pockets:
		return _pockets.call("nearest", solid, side, from, aim)
	return _nearest_reached(from, aim)


## The search in script (cell_pockets.rs does the same, cell for cell). The
## grid is read here directly and each open cell keeps how far it is from
## `aim`, worked out once as it's found rather than at every step.
func _nearest_reached(from: Vector2i, aim: Vector2i) -> Vector2i:
	var best := from
	var bd := Vector2(from - aim).length_squared()
	var seen := {from.y * side + from.x: true}
	var open: Array[Vector2i] = [from]
	var near := PackedFloat64Array([bd])
	var steps := 0
	while not open.is_empty() and steps < NEAREST_STEPS:
		# (greedy: always on from the open cell nearest the place, the
		# first found of those as near)
		var bi := 0
		var bo := INF
		for i in near.size():
			var dq := near[i]
			if dq < bo:
				bo = dq
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		near.remove_at(bi)
		steps += 1
		if bo < bd:
			bd = bo
			best = c
			if c == aim:
				break
		for dz in range(-1, 2):
			var qz := c.y + dz
			if qz < 0 or qz >= side:
				continue  # (off the map counts as solid)
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var qx := c.x + dx
				if qx < 0 or qx >= side:
					continue
				var qi := qz * side + qx
				if seen.has(qi) or solid[qi] != 0:
					continue
				# (no cutting a corner between two solid cells)
				if dx != 0 and dz != 0 and (solid[c.y * side + qx] != 0 or solid[qz * side + c.x] != 0):
					continue
				seen[qi] = true
				var q := Vector2i(qx, qz)
				open.append(q)
				near.append(Vector2(q - aim).length_squared())
	return best
