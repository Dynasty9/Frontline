class_name WaterMap
extends RefCounted
## Rivers, ponds and the sea. The server lays the water out (a handful of
## shapes: a coastline, river centre-lines, ponds, fords and the bridge spans
## over them); every peer rasterizes the same shapes into the terrain - the
## ground kinds (deep water nobody can cross on foot, shallows men and
## vehicles can wade), the riverbed and sea floor carved into the ground
## heights - and the view draws the water surface over it.

const LEVEL := -0.45  # the water's surface
const MAX_WADE_DEPTH := 0.55
const WADE := LEVEL - MAX_WADE_DEPTH  # a bed above this is shallow enough to wade (a ford, the edge of a beach)
const COAST_REACH := 50.0  # furthest headland plus the strip of beach above the water
const RIVER_FLOW := 0.45  # how fast a river runs in mid-stream (m/s)

var world: Variant
var _tm: TerrainMap  # the world's ground, typed: the queries below run for every man every tick
var coast := {}  # {"x": mean shoreline x (the sea is east of it), "s": seed}
var rivers: Array = []  # [{"pts": PackedVector3Array, "w": width}]
var ponds: Array = []  # [{"c": Vector3, "r": radius, "s": seed}]
var fords: Array = []  # [Vector3]: shallow across the river here
var bridges: Array = []  # [[a, b, half width]]: road decks over the water (nothing carved under them)
## A fen's bogs: sodden peat and reed bed, not water, but no ground a truck can
## cross. [{"c": Vector3, "r": radius, "s": seed, "k": how long against how wide, "a": which way it runs}]
var bogs: Array = []
var deck := PackedByteArray()  # (1 m cells) on a bridge deck
var riprap: RipRap  # the stone armouring the banks (worked out of the shapes above with the ground kinds)
var mask: Image  # (view) R depth, G shore, B sea (vs fresh water), A water
var version := 0


func _init(w: Variant) -> void:
	world = w
	_tm = w.terrain


func is_empty() -> bool:
	return coast.is_empty() and rivers.is_empty() and ponds.is_empty() and bogs.is_empty()


func to_dict() -> Dictionary:
	return {"coast": coast, "rivers": rivers, "ponds": ponds, "fords": fords, "bridges": bridges, "bogs": bogs}


func from_dict(d: Dictionary) -> void:
	coast = d.get("coast", {})
	rivers = d.get("rivers", [])
	ponds = d.get("ponds", [])
	fords = d.get("fords", [])
	bridges = d.get("bridges", [])
	bogs = d.get("bogs", [])


# --- the shapes ----------------------------------------------------------------------

## Where the shoreline runs at z (the sea is east of it): a long, irregular
## curve of bays and headlands.
func coast_x(z: float) -> float:
	if coast.is_empty():
		return INF
	var s := float(coast.s)
	if coast.has("mirror"):
		z = absf(z)  # (a premade map mirrored across its middle: the same shore both sides)
	return float(coast.x) + 22.0 * sin(z * 0.0105 + s) + 9.0 * sin(z * 0.031 + s * 2.3) + 4.0 * sin(z * 0.077 + s * 0.7)


## The way the water's moving at p, and how fast: a river runs south (as the
## water is drawn: see water_view.gd), fastest in mid-stream and slack under
## the banks; the sea and the ponds lie still.
func current_at(p: Vector3) -> Vector3:
	for r: Variant in rivers:
		var pts: PackedVector3Array = r.pts
		var hw: float = float(r.w) * 0.5
		var best := hw
		var flow := Vector3.ZERO
		for si in pts.size() - 1:
			var a := pts[si]
			var b := pts[si + 1]
			if p.z < minf(a.z, b.z) - hw or p.z > maxf(a.z, b.z) + hw or p.x < minf(a.x, b.x) - hw or p.x > maxf(a.x, b.x) + hw:
				continue
			var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var t := clampf(((p.x - a.x) * ab.x + (p.z - a.z) * ab.z) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := Vector2(p.x - a.x - ab.x * t, p.z - a.z - ab.z * t).length()
			if d < best:
				best = d
				flow = ab.normalized() * (-1.0 if ab.z > 0.0 else 1.0)
		if flow != Vector3.ZERO:
			return flow * RIVER_FLOW * (1.0 - (best / hw) * (best / hw))
	return Vector3.ZERO


# --- rasterizing -----------------------------------------------------------------------

var _mbytes := PackedByteArray()

## A pass over the water (paint_kinds, carve) is cut into bands of rows, each
## written by a task of its own on the worker threads. A sample is only ever
## written by its own band, and there by every shape that reaches it in the
## same order as ever (the sea, the rivers segment by segment, the ponds), so
## the ground comes out the same however the bands are shared out.
const BANDS := 32


## One band of a pass: the shapes, the arrays it writes (shared, each band
## its own rows of them), and the samples it changed. It goes row by row, and
## on each row shape by shape over the stretch the shape reaches (the work for
## each sample is written out in the loops, not called for: a call per sample
## is most of the cost, and on the worker threads it hardly gets any quicker).
class Raster:
	extends RefCounted
	var res := 1
	var n := 0
	var h := 0.0
	var carving := false  # carve (heights) rather than paint_kinds (kinds, mask)
	var view := false  # (paint) the mask too
	var listing := false  # list the samples changed, each once
	var z_lo := 0
	var z_hi := 0
	var sea := false
	var sea_x0 := 0  # the sea's first column
	var coast := PackedFloat64Array()  # the shoreline (coast_x) on each row
	var riv_pts: Array = []  # PackedVector3Array per river
	var riv_hw := PackedFloat64Array()
	var fords := PackedVector3Array()
	var pond_c := PackedVector3Array()
	var pond_r := PackedFloat64Array()
	var pond_s := PackedFloat64Array()
	var dh := PackedFloat32Array()
	var base := PackedByteArray()
	var deck := PackedByteArray()
	var mbytes := PackedByteArray()
	var span := PackedByteArray()  # under a bridge deck (see WaterMap._decks)
	var quays := PackedByteArray()
	var seen := PackedByteArray()
	var changed := PackedInt32Array()
	# (WaterMap's and TerrainMap's constants, as the band's own)
	var level := 0.0
	var wade := 0.0
	var k_water := 0
	var k_shallow := 0
	var k_road := 0
	# one shape's stretch of the row: how far in from its waterline each
	# sample is, the bed there, and whether the shape reaches it at all
	var into := PackedFloat64Array()
	var bed := PackedFloat64Array()
	var hit := PackedByteArray()
	var row_z := 0.0  # the row's z in the world (m)

	func run() -> void:
		into.resize(n)
		bed.resize(n)
		hit.resize(n)
		# the river's segments (all the rivers', in order): the box each reaches
		var sx0 := PackedInt32Array()
		var sx1 := PackedInt32Array()
		var sz0 := PackedInt32Array()
		var sz1 := PackedInt32Array()
		var sg := PackedFloat64Array()  # ax, az, abx, abz, ll, hw
		var sford := PackedByteArray()
		for ri in riv_pts.size():
			var pts: PackedVector3Array = riv_pts[ri]
			var hw := riv_hw[ri]
			var reach := hw + 5.0
			for si in pts.size() - 1:
				var a := pts[si]
				var b := pts[si + 1]
				sx0.append(maxi(0, floori((minf(a.x, b.x) - reach + h) * res)))
				sx1.append(mini(n - 1, ceili((maxf(a.x, b.x) + reach + h) * res)))
				sz0.append(maxi(0, floori((minf(a.z, b.z) - reach + h) * res)))
				sz1.append(mini(n - 1, ceili((maxf(a.z, b.z) + reach + h) * res)))
				var abx := b.x - a.x
				var abz := b.z - a.z
				sg.append(a.x)
				sg.append(a.z)
				sg.append(abx)
				sg.append(abz)
				sg.append(maxf(abx * abx + abz * abz, 0.0001))
				sg.append(hw)
				# a ford raises the bed within 10 m of it: only a segment that comes
				# that near one need look
				var by_ford := 0
				for f: Vector3 in fords:
					if f.x > minf(a.x, b.x) - reach - 12.0 and f.x < maxf(a.x, b.x) + reach + 12.0 and f.z > minf(a.z, b.z) - reach - 12.0 and f.z < maxf(a.z, b.z) + reach + 12.0:
						by_ford = 1
				sford.append(by_ford)
		for z in range(z_lo, z_hi):
			var wz := (z + 0.5) / res - h
			row_z = wz
			var row := z * n
			if sea:
				# east of the shoreline, a beach behind it
				var cx := coast[z]
				for x in range(sea_x0, n):
					var t := (x + 0.5) / res - h - cx
					into[x] = t
					hit[x] = 1 if t >= -14.0 else 0
				_beds(sea_x0, n - 1, -3.2, 9.0, 14.0)
				_write(row, sea_x0, n - 1, true, 14.0)
			for s in sx0.size():
				if z < sz0[s] or z > sz1[s]:
					continue
				var ax := sg[s * 6]
				var az := sg[s * 6 + 1]
				var abx := sg[s * 6 + 2]
				var abz := sg[s * 6 + 3]
				var ll := sg[s * 6 + 4]
				var hw := sg[s * 6 + 5]
				var x0 := sx0[s]
				var x1 := sx1[s]
				for x in range(x0, x1 + 1):
					var wx := (x + 0.5) / res - h
					var t := clampf(((wx - ax) * abx + (wz - az) * abz) / ll, 0.0, 1.0)
					var dx := wx - ax - abx * t
					var dz := wz - az - abz * t
					var it := hw - sqrt(dx * dx + dz * dz)
					into[x] = it
					hit[x] = 0 if it < -5.0 else 1
				_beds(x0, x1, -2.3, 3.0, 5.0)
				if sford[s] == 1:
					for x in range(x0, x1 + 1):
						if hit[x] == 0:
							continue
						var wx := (x + 0.5) / res - h
						var b := bed[x]
						for f: Vector3 in fords:
							var fd := Vector2(wx - f.x, wz - f.z).length()
							if fd < 10.0:
								b = maxf(b, lerpf(-0.8, b, smoothstep(6.0, 10.0, fd)))
						bed[x] = b
				_write(row, x0, x1, false, 5.0)
			for pi in pond_c.size():
				var c := pond_c[pi]
				var pr := pond_r[pi]
				var ps := pond_s[pi]
				var rr := pr * 1.3 + 6.0
				if z < maxi(0, floori((c.z - rr + h) * res)) or z > mini(n - 1, ceili((c.z + rr + h) * res)):
					continue
				var x0 := maxi(0, floori((c.x - rr + h) * res))
				var x1 := mini(n - 1, ceili((c.x + rr + h) * res))
				for x in range(x0, x1 + 1):
					var wx := (x + 0.5) / res - h
					var rel := Vector2(wx - c.x, wz - c.z)
					var ang := rel.angle()
					var it := pr * (1.0 + 0.18 * sin(ang * 3.0 + ps) + 0.1 * sin(ang * 5.0 + ps * 1.7)) - rel.length()  # (the pond's edge, wavy)
					into[x] = it
					hit[x] = 1 if it >= -6.0 else 0
				_beds(x0, x1, -2.0, 4.0, 6.0)
				_write(row, x0, x1, false, 6.0)

	## The ground `into` metres in from the waterline (negative: up the bank),
	## over a stretch of the row: the bank sloping down to the water, a shelf
	## you can wade, then the deep.
	const MARGIN := 1.25  # how far either side of the waterline the ground is shaped as one slope (m)

	func _beds(x0: int, x1: int, deep: float, shelf: float, bank: float) -> void:
		var top := level + 0.07
		var lip := level - 0.05
		var edge := wade - 0.05
		for x in range(x0, x1 + 1):
			if hit[x] == 0:
				continue
			var t := into[x]
			if t <= 0.0:
				bed[x] = lerpf(top, 0.0, clampf(-t / bank, 0.0, 1.0))
			elif t < shelf:
				bed[x] = lerpf(lip, edge, t / shelf)
			else:
				bed[x] = lerpf(edge, deep, clampf((t - shelf) / 8.0, 0.0, 1.0))
			if carving and absf(t) < MARGIN:
				# (the ground as it's shaped, not as it's reckoned: the kinds and the
				# mask keep the step at the waterline, which says plainly what is
				# water; cut into the ground, a step a hand high would put the
				# water's edge on the grid's squares, a saw's teeth along every bank.
				# So the bank runs down into the water in one slope, and unevenly,
				# which sets the waterline wandering a stride either way: little
				# bays and points, no two banks' alike)
				var wx := (x + 0.5) / res - h
				var slope := lerpf(lerpf(top, 0.0, MARGIN / bank), lerpf(lip, edge, MARGIN / shelf), (t + MARGIN) / (2.0 * MARGIN))
				var k := 1.0 - absf(t) / MARGIN
				bed[x] = slope + k * (0.05 * sin(wx * 0.83 + row_z * 0.31) * sin(row_z * 0.97 - wx * 0.22) + 0.022 * sin(wx * 2.9 + row_z * 2.1) + 0.012 * sin(wx * 5.3 - row_z * 4.7))

	## One shape's say over a stretch of the row. Carving, the ground heights:
	## only ever lowered, nothing under a bridge. Painting, the ground kinds
	## (and, with a view, the mask); a cell whose kind changes is listed, and its
	## cover and routes are worked out again once the pass is over.
	func _write(row: int, x0: int, x1: int, salt: bool, bank: float) -> void:
		if carving:
			for x in range(x0, x1 + 1):
				if hit[x] == 0:
					continue
				var b := bed[x]
				var i := row + x
				if b < dh[i] and (b < level or span[i] == 0):
					dh[i] = b
					if seen[i] == 0:
						seen[i] = 1
						changed.append(i)
			return
		for x in range(x0, x1 + 1):
			if hit[x] == 0:
				continue
			var b := bed[x]
			var i := row + x
			var on_bridge := b < level and span[i] == 1
			var was: int = base[i]
			if on_bridge:
				deck[i] = 1
				if was >= k_water:
					base[i] = k_road
			elif b < wade:
				base[i] = k_water
			elif b < level and was != k_water:
				base[i] = k_shallow
			if base[i] != was and seen[i] == 0:
				seen[i] = 1
				changed.append(i)
			if not view or (on_bridge and quays[i] == 1):
				continue  # (a quay is solid down to the seabed; a bridge has water under it)
			# the mask: the deepest water, the most shore
			var j := i * 4
			var t := into[x]
			var depth := int(clampf((level - b) / 3.0, 0.0, 1.0) * 255.0)
			var shore := 255 if t > 0.0 else int(clampf(1.0 + t / bank, 0.0, 1.0) * 255.0)
			mbytes[j] = maxi(mbytes[j], depth)
			mbytes[j + 1] = maxi(mbytes[j + 1], shore)
			if salt:
				mbytes[j + 2] = 255
			if b < level:
				mbytes[j + 3] = 255


## Runs a pass at `res` samples per metre over the terrain's arrays, band by
## band on the worker threads, and returns the samples it changed (paint:
## whose kind changed; carve, with a view: that were lowered).
func _pass(res: int, carving: bool, span: PackedByteArray, quays: PackedByteArray) -> PackedInt32Array:
	var tm: Variant = world.terrain
	var n := MapDims.N * res
	var h := MapDims.HALF
	var listing: bool = not carving or tm.deform_img != null
	var seen := PackedByteArray()
	if listing:
		seen.resize(n * n)
		seen.fill(0)
	var cxs := PackedFloat64Array()
	var x0 := 0
	if not coast.is_empty():
		cxs.resize(n)
		for z in n:
			cxs[z] = coast_x((z + 0.5) / res - h)
		x0 = maxi(0, floori((float(coast.x) - COAST_REACH + h) * res))
	var rpts: Array = []
	var rhw := PackedFloat64Array()
	for r: Variant in rivers:
		rpts.append(r.pts)
		rhw.append(float(r.w) * 0.5)
	var fps := PackedVector3Array()
	for f: Vector3 in fords:
		fps.append(f)
	var pc := PackedVector3Array()
	var pr := PackedFloat64Array()
	var pz := PackedFloat64Array()
	for p: Variant in ponds:
		pc.append(p.c)
		pr.append(float(p.r))
		pz.append(float(p.s))
	# What the bands write, each made this pass's own here and now: written
	# while something else still shares it, an array is copied first, and the
	# bands must not all start doing that at once. The terrain's heights and
	# kinds are copied outright, and what the bands changed in the copy is
	# written back into the terrain's own once they are done, on this thread
	# alone: the terrain's arrays are read meanwhile on other threads (a client
	# lays its ground on a worker while its view hands the heights to native
	# code each frame), and each such read shares them again for a moment; a
	# band writing just then copied the array under the others' feet, a crash
	# now and then (water.gd's _write, signal 11). (Written back, not swapped
	# for the copy: what holds the terrain's arrays keeps seeing them.)
	# (a duplicate shares the original's memory till it's first written: so it
	# is written here, on this thread, and is the bands' own from then on)
	var dh: PackedFloat32Array = tm.dh.duplicate() if carving else PackedFloat32Array()
	var base: PackedByteArray = PackedByteArray() if carving else tm.base.duplicate()
	var dk := deck
	var mb := _mbytes
	if carving:
		dh[0] = dh[0]
	else:
		base[0] = base[0]
		dk[0] = dk[0]
		if not mb.is_empty():
			mb[0] = mb[0]
	if carving and not listing:
		# (the samples lowered are listed all the same, to be written back)
		seen.resize(n * n)
		seen.fill(0)
	seen[0] = seen[0]
	var rows := ceili(float(n) / BANDS)
	var bands: Array = []
	for b in BANDS:
		var r := Raster.new()
		r.res = res
		r.n = n
		r.h = h
		r.carving = carving
		r.view = not _mbytes.is_empty()
		r.listing = listing
		r.z_lo = mini(n, b * rows)
		r.z_hi = mini(n, (b + 1) * rows)
		r.sea = not coast.is_empty()
		r.sea_x0 = x0
		r.coast = cxs
		r.riv_pts = rpts
		r.riv_hw = rhw
		r.fords = fps
		r.pond_c = pc
		r.pond_r = pr
		r.pond_s = pz
		r.dh = dh
		r.base = base
		r.deck = dk
		r.mbytes = mb
		r.span = span
		r.quays = quays
		r.seen = seen
		r.level = LEVEL
		r.wade = WADE
		r.k_water = TerrainMap.WATER
		r.k_shallow = TerrainMap.SHALLOW
		r.k_road = TerrainMap.ROAD
		bands.append(r)
	var task := WorkerThreadPool.add_group_task(func(b: int) -> void: (bands[b] as Raster).run(), bands.size(), -1, true, "Water")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var changed := PackedInt32Array()
	for r: Raster in bands:
		changed.append_array(r.changed)
	if carving:
		var to_dh: PackedFloat32Array = tm.dh
		for i in changed:
			to_dh[i] = dh[i]
		if not listing:
			return PackedInt32Array()
	else:
		var to_base: PackedByteArray = tm.base
		for i in changed:
			to_base[i] = base[i]
	return changed


## The samples (`res` per metre) a bridge deck covers, with `pad` metres to
## spare (_in_bridge, asked only round each bridge); with `quays`, those a
## quay covers (_quay) instead.
func _decks(res: int, pad: float, quays := false) -> PackedByteArray:
	var n := MapDims.N * res
	var h := MapDims.HALF
	var out := PackedByteArray()
	out.resize(n * n)
	out.fill(0)
	for br: Variant in bridges:
		if quays and not (br.size() > 3 and br[3] == "quay"):
			continue
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		# (the deck runs 2% past each end, and its sides lie within its half width)
		var r := float(br[2]) + pad + 1.0 + 0.03 * Defs.flat(b - a).length()
		for z in range(maxi(0, floori((minf(a.z, b.z) - r + h) * res)), mini(n - 1, ceili((maxf(a.z, b.z) + r + h) * res)) + 1):
			var wz := (z + 0.5) / res - h
			for x in range(maxi(0, floori((minf(a.x, b.x) - r + h) * res)), mini(n - 1, ceili((maxf(a.x, b.x) + r + h) * res)) + 1):
				var wx := (x + 0.5) / res - h
				if out[z * n + x] == 0 and (_quay(wx, wz) if quays else _in_bridge(wx, wz, pad)):
					out[z * n + x] = 1
	return out


func _quay(wx: float, wz: float) -> bool:
	for br: Variant in bridges:
		if br.size() > 3 and br[3] == "quay":
			var a: Vector3 = br[0]
			var b: Vector3 = br[1]
			var t := ((wx - a.x) * (b.x - a.x) + (wz - a.z) * (b.z - a.z)) / maxf(Defs.flat(b - a).length_squared(), 0.0001)
			if t >= -0.02 and t <= 1.02 and Defs.dist_point_segment(Vector3(wx, 0, wz), a, b) < float(br[2]) + 0.6:
				return true
	return false


## Height of a bridge deck under p (where there's one), else INF.
func deck_y(p: Vector3) -> float:
	return 0.06 if on_deck(p) else INF


func _in_bridge(wx: float, wz: float, pad := 0.0) -> bool:
	for br: Variant in bridges:
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var ll := maxf(abx * abx + abz * abz, 0.0001)
		var t := ((wx - a.x) * abx + (wz - a.z) * abz) / ll
		if t < -0.02 or t > 1.02:
			continue
		var dx := wx - a.x - abx * t
		var dz := wz - a.z - abz * t
		if sqrt(dx * dx + dz * dz) < float(br[2]) + pad:
			return true
	return false


## The ground kinds - deep water and shallows, the decks of the bridges - and
## (view) the water's mask: R how deep (0-1 over 3 m), G sand or mud along the
## shore, B the sea (salt, surf) rather than fresh water, A water.
func paint_kinds() -> void:
	var tm: Variant = world.terrain
	if tm == null or is_empty():
		return
	var n := MapDims.N
	deck.resize(n * n)
	deck.fill(0)
	_mbytes = PackedByteArray()
	if world.has_view:
		_mbytes.resize(n * n * 4)
	var changed := _pass(1, false, _decks(1, 0.0), _decks(1, 0.6, true))
	# the banks' rip rap, from the shapes as they stand now (the bridges too)
	riprap = RipRap.plan(self)
	changed.append_array(riprap.paint(tm, deck))
	changed.append_array(paint_bogs())
	if OS.has_environment("FL_DEBUG_WATER"):
		print("RIPRAP painted: %d patches, %d cells" % [riprap.centres.size(), tm.riprap.count(1)])
	# the cells whose kind changed: their cover and routes, from what they are now
	tm.refresh_cells(changed)
	if world.has_view:
		mask = Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, _mbytes)
	_mbytes = PackedByteArray()
	version += 1


## How far in from a bog's ragged edge (m) the peat is soft all through: the
## edge itself is firm turf going soggy (the view's fringe), not yet bog.
const BOG_FRINGE := 5.0


## The bogs rasterized into the terrain's bog layer, from their shapes, as
## every peer does: 255 deep in, falling to 0 across BOG_FRINGE at the edge
## (TerrainMap.BOG_SOFT and up is soft going). Open water, roads and bridge
## decks are never bog. Returns the cells whose going changed.
func paint_bogs() -> PackedInt32Array:
	var tm := world.terrain as TerrainMap
	var changed := PackedInt32Array()
	if tm == null:
		return changed
	if bogs.is_empty() and _bog_rects.is_empty():
		return changed
	var n := MapDims.N
	var h := MapDims.HALF
	var was := tm.bog.duplicate()
	tm.bog.fill(0)
	var rects := _bog_rects
	_bog_rects = []
	for b: Dictionary in bogs:
		var c: Vector3 = b.c
		var r := float(b.r)
		var sd := float(b.s)
		var stretch := float(b.get("k", 1.0))
		var yaw := float(b.get("a", 0.0))
		var along := Vector2(cos(yaw), sin(yaw))
		var reach := r * stretch * 1.45 + BOG_FRINGE
		var x0 := clampi(floori(c.x - reach + h), 0, n - 1)
		var x1 := clampi(ceili(c.x + reach + h), 0, n - 1)
		var z0 := clampi(floori(c.z - reach + h), 0, n - 1)
		var z1 := clampi(ceili(c.z + reach + h), 0, n - 1)
		_bog_rects.append(Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1))
		for z in range(z0, z1 + 1):
			for x in range(x0, x1 + 1):
				var rel := Vector2(x + 0.5 - h - c.x, z + 0.5 - h - c.z)
				# (in the bog's own frame, squeezed along its length into a circle)
				var q := Vector2(rel.dot(along) / stretch, rel.dot(Vector2(-along.y, along.x)))
				var ang := q.angle()
				var edge := r * (1.0 + 0.22 * sin(ang * 3.0 + sd) + 0.12 * sin(ang * 5.0 + sd * 1.7) + 0.06 * sin(ang * 11.0 + sd * 2.3))
				var into := edge - q.length()
				if into <= 0.0:
					continue
				var i := z * n + x
				var k: int = tm.base[i]
				if k == TerrainMap.ROAD or k >= TerrainMap.WATER or (not deck.is_empty() and deck[i] == 1):
					continue
				tm.bog[i] = maxi(tm.bog[i], mini(255, roundi(into / BOG_FRINGE * 255.0)))
	# (only where a bog lies, or lay: the rest of the map can't have changed)
	var seen := {}
	for rect: Rect2i in rects + _bog_rects:
		for z in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var i := z * n + x
				if (was[i] >= TerrainMap.BOG_SOFT) != (tm.bog[i] >= TerrainMap.BOG_SOFT) and not seen.has(i):
					seen[i] = true
					changed.append(i)
	return changed


var _bog_rects: Array[Rect2i] = []  # where the bogs were painted last (paint_bogs)


## A bridge's deck laid over the water (`on`: built, or mended) or taken off
## it (dropped into the river): the cells of the box centred on `c`, `half`
## its half width and half length, turned to `yaw` (a Structure's frame). The
## water under a deck is still the river's, carved to its bed, so what a cell
## is once the deck is off is read off how deep it is there: deep water, or a
## shallow a man can wade. Every peer does this for itself
## (StructureBridges.sync_deck), from the same ground, so it comes out the same everywhere.
## Returns how many cells changed.
func set_deck(c: Vector3, half: Vector2, yaw: float, on: bool) -> int:
	var tm := world.terrain as TerrainMap
	if tm == null or deck.is_empty():
		return 0
	var n := MapDims.N
	var h := MapDims.HALF
	var cs := cos(yaw)
	var sn := sin(yaw)
	# (the deck runs a little past each end onto the banks: see _in_bridge)
	var hl := half.y * 1.03 + 0.5
	var r := Vector2(half.x, hl).length() + 1.0
	var changed := PackedInt32Array()
	for z in range(maxi(0, floori(c.z - r + h)), mini(n - 1, ceili(c.z + r + h)) + 1):
		for x in range(maxi(0, floori(c.x - r + h)), mini(n - 1, ceili(c.x + r + h)) + 1):
			var dx := x + 0.5 - h - c.x
			var dz := z + 0.5 - h - c.z
			# (into the bridge's frame: Basis(UP, -yaw))
			if absf(dx * cs - dz * sn) > half.x or absf(dx * sn + dz * cs) > hl:
				continue
			var i := z * n + x
			var was: int = tm.base[i]
			if on:
				if deck[i] == 1 or (was != TerrainMap.WATER and was != TerrainMap.SHALLOW):
					continue
				deck[i] = 1
				tm.base[i] = TerrainMap.ROAD
			else:
				if deck[i] == 0:
					continue
				deck[i] = 0
				var bed := tm.deform_at(tm.center(i))
				if bed < WADE:
					tm.base[i] = TerrainMap.WATER
				elif bed < LEVEL:
					tm.base[i] = TerrainMap.SHALLOW
			changed.append(i)
	if changed.is_empty():
		return 0
	tm.refresh_cells(changed)
	version += 1
	# (the host's boats: a fallen span opens the river under it to them, and a
	# deck closes it)
	if world.nav != null and world.nav.has_boats:
		world.nav.boats_under(changed, self)
	return changed.size()


## The riverbeds, the sea floor and the banks, carved into the ground heights.
func carve() -> void:
	var tm: Variant = world.terrain
	if tm == null or is_empty():
		return
	var changed := _pass(TerrainMap.DRES, true, _decks(TerrainMap.DRES, 0.6), PackedByteArray())
	if tm.deform_img:
		_carved = changed
		if OS.get_thread_caller_id() == OS.get_main_thread_id():
			show_carved()
	# (the wet cells, in the map's order as before: deep and shallow each found
	# by the array's own search, whichever comes next, not a million cells read)
	var kinds: PackedByteArray = tm.base
	var deep := kinds.find(TerrainMap.WATER)
	var ford := kinds.find(TerrainMap.SHALLOW)
	while deep >= 0 or ford >= 0:
		if ford < 0 or (deep >= 0 and deep < ford):
			tm._nav_refresh(deep)
			deep = kinds.find(TerrainMap.WATER, deep + 1)
		else:
			tm._nav_refresh(ford)
			ford = kinds.find(TerrainMap.SHALLOW, ford + 1)
	version += 1


## (view) The cells carve lowered that the heights' texture doesn't show yet.
var _carved := PackedInt32Array()


## (view) The heights' texture, where carve lowered them: all of them written
## into its data at once and the data handed back whole. One pixel at a time
## (most of a million of them on a map with a coast and a river) it was nine
## tenths of a second of a joining player's loading screen. The texture's
## other half, the undisturbed geology, stays as the landform wrote it. On
## the main thread only, which reads the image as it draws: a carve on a
## worker (ClientLoad._ground_job) leaves this for whoever takes its work over.
func show_carved() -> void:
	var tm: Variant = world.terrain
	var img: Image = tm.deform_img if tm != null else null
	if img == null or _carved.is_empty():
		_carved = PackedInt32Array()
		return
	var pixels := img.get_data().to_float32_array()
	var dh: PackedFloat32Array = tm.dh
	for i in _carved:
		pixels[i + i] = dh[i]
	img.set_data(TerrainMap.DN, TerrainMap.DN, false, Image.FORMAT_RGF, pixels.to_byte_array())
	_carved = PackedInt32Array()
	tm.deform_dirty.clear()
	tm.deform_dirty.append(Rect2i(0, 0, TerrainMap.DN, TerrainMap.DN))


# --- queries -------------------------------------------------------------------------------

## Water a man would have to swim (a boat's water).
func deep_at(p: Vector3) -> bool:
	return _tm.base[_tm.idx_of(p)] == TerrainMap.WATER


## Any water here (deep or shallow).
func wet_at(p: Vector3) -> bool:
	var b: int = _tm.base[_tm.idx_of(p)]
	return b == TerrainMap.WATER or b == TerrainMap.SHALLOW


func on_deck(p: Vector3) -> bool:
	return not deck.is_empty() and deck[_tm.idx_of(p)] == 1


func on_deck_i(i: int) -> bool:
	return not deck.is_empty() and deck[i] == 1


## A dry bank or bridge is safe even where the underlying river is deep.
## (Every man asks this of the ground under him several times a tick, so the
## cell is found once.)
func depth_at(p: Vector3) -> float:
	var i := _tm.idx_of(p)
	var b: int = _tm.base[i]
	if (b != TerrainMap.WATER and b != TerrainMap.SHALLOW) or on_deck_i(i):
		return 0.0
	return maxf(0.0, LEVEL - _tm.deform_at(p))


func too_deep(p: Vector3) -> bool:
	var i := _tm.idx_of(p)
	# Deep-labelled cells also stay blocked while a water layout is being carved.
	# (Dry ground, nearly every cell asked about, is answered first.)
	var b: int = _tm.base[i]
	if b != TerrainMap.WATER and b != TerrainMap.SHALLOW:
		return false
	if on_deck_i(i):
		return false
	if b == TerrainMap.WATER:
		return true
	return LEVEL - _tm.deform_at(p) > MAX_WADE_DEPTH + 0.001


## The shallow cells cell_too_deep would call too deep, all of them at once:
## its sums for a cell of shallows (the bed under its middle and its four
## corners, TerrainMap.deform_at), read straight from the ground's heights
## rather than through two dozen calls a cell. A map has fifteen thousand
## cells of shallows, and laying it out asks about every one.
func fords_too_deep() -> PackedInt32Array:
	var out := PackedInt32Array()
	var tm: Variant = world.terrain
	var base: PackedByteArray = tm.base
	var dh: PackedFloat32Array = tm.dh
	var n: int = TerrainMap.N
	var h: float = TerrainMap.H
	var dn: int = TerrainMap.DN
	var res: int = TerrainMap.DRES
	var decked := not deck.is_empty()
	var i := base.find(TerrainMap.SHALLOW)
	while i >= 0:
		if not (decked and deck[i] == 1):
			var c := Vector3(i % n - h + 0.5, 0.0, i / n - h + 0.5)  # (TerrainMap.center)
			for k in 5:
				var p := c + _FORD_PROBES[k]
				var fx := (p.x + h) * res - 0.5
				var fz := (p.z + h) * res - 0.5
				var x0 := clampi(floori(fx), 0, dn - 2)
				var z0 := clampi(floori(fz), 0, dn - 2)
				var tx := clampf(fx - x0, 0.0, 1.0)
				var tz := clampf(fz - z0, 0.0, 1.0)
				var j := z0 * dn + x0
				var bed := lerpf(lerpf(dh[j], dh[j + 1], tx), lerpf(dh[j + dn], dh[j + dn + 1], tx), tz)
				if maxf(0.0, LEVEL - bed) > MAX_WADE_DEPTH + 0.001:
					out.append(i)
					break
		i = base.find(TerrainMap.SHALLOW, i + 1)
	return out


const _FORD_PROBES: Array[Vector3] = [Vector3.ZERO, Vector3(-0.45, 0, -0.45), Vector3(0.45, 0, -0.45), Vector3(-0.45, 0, 0.45), Vector3(0.45, 0, 0.45)]


## Shore cells must be safe at their edges too, or a route can hug a submerged bank.
func cell_too_deep(p: Vector3) -> bool:
	if on_deck(p):
		return false
	if too_deep(p):
		return true
	if not wet_at(p):
		return false
	for offset: Vector3 in [Vector3(-0.45, 0, -0.45), Vector3(0.45, 0, -0.45), Vector3(-0.45, 0, 0.45), Vector3(0.45, 0, 0.45)]:
		if too_deep(p + offset):
			return true
	return false
