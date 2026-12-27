class_name BuildingFront
extends RefCounted
## What a front line that has stood for months is littered with: the clods of
## the spoil, cut logs and planks brought up for the next dugout, ammunition
## boxes emptied and thrown out over the back, the tubes the rounds came in,
## water bottles and tins, groundsheets, spades and stakes; nets and
## tarpaulins on poles over a stretch of trench, to hide it from drones; logs
## laid across another with the earth heaped back on top; and in the
## windbreaks, trunks snapped off by splinters and the tops lying where they
## fell.
##
## Decor's pieces (the "front_" kinds), each in a kit at its foot. Looks only:
## none of it is cover, and nobody trips on it.

const EARTH := [Color(0.305, 0.25, 0.182), Color(0.29, 0.238, 0.174), Color(0.32, 0.262, 0.19), Color(0.278, 0.23, 0.168)]
const BARK := Color(0.27, 0.22, 0.17)
const HEARTWOOD := Color(0.5, 0.41, 0.31)  # (fresh-split timber shows pale from a long way off)
const BOARD := [Color(0.38, 0.32, 0.25), Color(0.46, 0.38, 0.28), Color(0.3, 0.26, 0.21)]
const BOX_GREEN := [Color(0.24, 0.27, 0.17), Color(0.28, 0.29, 0.18), Color(0.2, 0.235, 0.16)]
const TUBE := [Color(0.22, 0.24, 0.17), Color(0.3, 0.28, 0.2), Color(0.12, 0.13, 0.12)]
const BOTTLE := [Color(0.52, 0.66, 0.74), Color(0.62, 0.72, 0.76), Color(0.36, 0.55, 0.7), Color(0.7, 0.74, 0.74)]
const TIN := [Color(0.55, 0.54, 0.5), Color(0.5, 0.36, 0.18), Color(0.35, 0.36, 0.34)]
const SHEET := [Color(0.24, 0.22, 0.18), Color(0.28, 0.255, 0.21), Color(0.2, 0.205, 0.2), Color(0.25, 0.215, 0.17)]
const RAG := [Color(0.5, 0.48, 0.42), Color(0.32, 0.34, 0.26), Color(0.66, 0.65, 0.61)]
const SACK := Color(0.5, 0.45, 0.35)

## The nets over the line: half their span, where their poles stand, and how
## high they hang (WorksModels.net_mesh): high enough at the edge for a man in
## the trench to see out under it.
const NET := [2.4, 1.75, 1.9, 1.6, 1.05]


## The strips a net is garnished with, after a season out in the mud.
const GARNISH := [
	[Color(0.26, 0.26, 0.19), Color(0.22, 0.21, 0.16), Color(0.28, 0.235, 0.175), Color(0.17, 0.165, 0.135)],
	[Color(0.3, 0.265, 0.2), Color(0.25, 0.225, 0.17), Color(0.24, 0.24, 0.18), Color(0.19, 0.17, 0.135)],
]


static func _pick(from: Array, rng: RandomNumberGenerator, by := 0.06) -> Color:
	return Res.vary(from[rng.randi() % from.size()], by, rng)


## The lumps the diggers threw out, `spots` each (x, height, z) with its size
## packed after it: two entries a clod. Half sunk where they landed.
static func clods(k: BuildingKit, spots: PackedVector3Array, rng: RandomNumberGenerator) -> void:
	for i: int in spots.size() >> 1:
		var r := spots[i * 2 + 1].x
		var shape := Vector3(rng.randf_range(0.9, 1.6), rng.randf_range(0.55, 0.8), rng.randf_range(0.8, 1.25)) * r
		# (sunk by half: it fell soft, and rain has settled it since)
		k.part(Res.clod(rng.randi() % 4, r > 0.13), "earth", Mats.place(spots[i * 2] - Vector3.UP * r * 0.22,
			Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)), shape), _pick(EARTH, rng, 0.03), r > 0.13)


## Boards thrown down: off a pallet, or waiting to go on a dugout's roof.
static func planks(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(3, 6):
		var size := Vector3(rng.randf_range(0.9, 2.1), 0.035, rng.randf_range(0.12, 0.2))
		k.box(size, Vector3(rng.randf_range(-0.35, 0.35), 0.03 + i * 0.028, rng.randf_range(-0.4, 0.4)), "wood", _pick(BOARD, rng),
			Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.5, 0.5), rng.randf_range(-0.07, 0.07)))


## Logs cut in the windbreak, dragged up and dropped by the trench.
static func logs(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(2, 4):
		var r := rng.randf_range(0.09, 0.15)
		var half := rng.randf_range(0.9, 1.5)
		var at := Vector3(rng.randf_range(-0.2, 0.2), r * 0.8 + (0.22 if i == 3 else 0.0), (i % 3 - 1) * 0.31)
		var along := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)) * Vector3(half, rng.randf_range(-0.04, 0.04), 0)
		_log(k, at - along, at + along, r, rng)


static func _log(k: BuildingKit, a: Vector3, b: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var up := BuildingKit.aim(b - a)
	k.part(Res.cyl(1.0, 1.12, 1.0, 9), "bark", Transform3D(up * Basis.from_scale(Vector3(r, a.distance_to(b), r)), (a + b) * 0.5), Res.vary(BARK, 0.06, rng))
	# (the sawn ends, pale)
	for e: Vector3 in [a, b]:
		k.part(Res.cyl(1.0, 1.0, 1.0, 9), "wood", Transform3D(up * Basis.from_scale(Vector3(r * 0.93, 0.02, r * 0.93)), e), Res.vary(HEARTWOOD, 0.06, rng), false)


## Ammunition boxes: stacked, or emptied, the lid thrown open and the packing
## lying about.
static func boxes(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var size := Vector3(rng.randf_range(0.75, 1.05), 0.24, 0.36)
	var col := _pick(BOX_GREEN, rng, 0.04)
	var stacked := rng.randi_range(1, 3)
	for i: int in stacked:
		BuildingFittings.crate(k, Vector3(rng.randf_range(-0.05, 0.05), i * 0.245, rng.randf_range(-0.04, 0.04)), size, col, rng.randf_range(-0.12, 0.12), "wood_painted")
	if rng.randf() < 0.75:
		_open_box(k.at_point(Vector3(rng.randf_range(-0.3, 0.3), 0, 0.75), Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.9, 0.9), rng.randf_range(-0.1, 0.1))), size, col, rng)


static func _open_box(k: BuildingKit, size: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var inside := col.lerp(HEARTWOOD, 0.45).darkened(0.25)
	k.plate(Vector3(size.x, 0.02, size.z), Vector3(0, 0.02, 0), "wood", inside)
	for s: float in [-1.0, 1.0]:
		k.plate(Vector3(size.x, size.y, 0.02), Vector3(0, size.y * 0.5, s * (size.z * 0.5 - 0.01)), "wood_painted", col, Vector3.ZERO, true)
		k.plate(Vector3(0.02, size.y, size.z - 0.04), Vector3(s * (size.x * 0.5 - 0.01), size.y * 0.5, 0), "wood_painted", col)
	k.plate(Vector3(size.x, 0.02, size.z), Vector3(0, size.y + 0.05, size.z * 0.5 + 0.13), "wood_painted", col, Vector3(rng.randf_range(-1.35, -0.9), 0, 0), true)


## The card and steel tubes mortar bombs and rockets come in, and spent cases.
static func tubes(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var col := _pick(TUBE, rng, 0.03)
	for i: int in rng.randi_range(5, 10):
		var r := rng.randf_range(0.045, 0.065)
		k.cyl(r, r, rng.randf_range(0.5, 0.75), Vector3(rng.randf_range(-0.6, 0.6), r + (0.1 if i > 6 else 0.0), rng.randf_range(-0.5, 0.5)), "paint", col,
			Vector3(PI * 0.5, rng.randf_range(-0.7, 0.7), rng.randf_range(-0.06, 0.06)), 8)
	for i: int in rng.randi_range(0, 4):
		k.cyl(0.055, 0.062, 0.42, Vector3(rng.randf_range(-0.8, 0.8), 0.055, rng.randf_range(-0.7, 0.7)), "bronze", Color(0.45, 0.34, 0.16), Vector3(PI * 0.5, rng.randf() * TAU, 0), 9)


## A few weeks' rubbish: bottles, tins, wrappers and a rag or two.
static func rubbish(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(5, 11):
		var p := Vector3(rng.randfn(0.0, 0.45), 0.035, rng.randfn(0.0, 0.35))
		var yaw := rng.randf() * TAU
		var u := rng.randf()
		if u < 0.45:
			var b := k.at_point(p, Vector3(PI * 0.5, yaw, 0))
			var col := _pick(BOTTLE, rng, 0.04)
			b.cyl(0.036, 0.036, 0.2, Vector3.ZERO, "film", col, Vector3.ZERO, 8, false)
			b.cyl(0.013, 0.034, 0.05, Vector3(0, 0.125, 0), "film", col, Vector3.ZERO, 8, false)
			b.cyl(0.015, 0.015, 0.02, Vector3(0, 0.16, 0), "film", Color(0.2, 0.4, 0.65), Vector3.ZERO, 6, false)
		elif u < 0.7:
			k.cyl(0.038, 0.038, 0.1, p, "steel", _pick(TIN, rng), Vector3(PI * 0.5 if rng.randf() < 0.7 else 0.0, yaw, 0), 9, false)
		else:
			_crumpled(k, p - Vector3(0, 0.03, 0), Vector2(rng.randf_range(0.14, 0.34), rng.randf_range(0.1, 0.24)), 0.05, "film" if u < 0.86 else "canvas", _pick(RAG, rng), yaw, rng)


## A sheet lying in folds over whatever it was left on.
static func _crumpled(k: BuildingKit, at: Vector3, size: Vector2, rise: float, kind: String, col: Color, yaw: float, rng: RandomNumberGenerator) -> void:
	k.part(_sheet(rng.randi() % 5), kind, Mats.place(at, Vector3(0, yaw, 0), Vector3(size.x, rise, size.y)), col, rise > 0.1)


const FOLDS := 9  # corners along a crumpled sheet's side

static var _sheets := {}


## One of a few shapes a dropped sheet falls in: a metre square, a metre high
## at its highest fold, its edges ragged and lying on the ground.
static func _sheet(shape: int) -> ArrayMesh:
	if _sheets.has(shape):
		return _sheets[shape]
	var noise := FastNoiseLite.new()
	noise.seed = 71 + shape
	noise.frequency = 1.9
	noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	noise.fractal_octaves = 3
	var pts: Array[PackedVector3Array] = []
	for j: int in FOLDS:
		var row := PackedVector3Array()
		for i: int in FOLDS:
			var u := Vector2(float(i), float(j)) / (FOLDS - 1) * 2.0 - Vector2.ONE
			var in_from_edge := clampf((1.0 - maxf(absf(u.x), absf(u.y))) * 2.2, 0.0, 1.0)
			var y := (0.5 + 0.5 * noise.get_noise_2d(u.x, u.y)) * (0.12 + 0.88 * in_from_edge)
			var drawn := Vector2(noise.get_noise_2d(u.x + 9.0, u.y), noise.get_noise_2d(u.x, u.y + 9.0)) * 0.16
			row.append(Vector3(u.x * 0.5 + drawn.x, y, u.y * 0.5 + drawn.y))
		pts.append(row)
	_sheets[shape] = _cloth(pts)
	return _sheets[shape]


## A grid of points as cloth: smooth, and seen from both sides.
static func _cloth(pts: Array[PackedVector3Array]) -> ArrayMesh:
	var rows := pts.size()
	var cols := pts[0].size()
	var normals: Array[PackedVector3Array] = []
	for j: int in rows:
		var row := PackedVector3Array()
		for i: int in cols:
			var du := pts[j][mini(i + 1, cols - 1)] - pts[j][maxi(i - 1, 0)]
			var dv := pts[mini(j + 1, rows - 1)][i] - pts[maxi(j - 1, 0)][i]
			var q := dv.cross(du).normalized()
			row.append(q if q.y >= 0.0 else -q)
		normals.append(row)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j: int in rows - 1:
		for i: int in cols - 1:
			for t: Array in [[Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1)], [Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]]:
				var a: Vector2i = t[0]
				var b: Vector2i = t[1]
				var c: Vector2i = t[2]
				for side: float in [1.0, -1.0]:
					Res.tri(v, n, pts[a.y][a.x], pts[b.y][b.x], pts[c.y][c.x], normals[a.y][a.x] * side, normals[b.y][b.x] * side, normals[c.y][c.x] * side)
	return Res.triangles(v, n)


## Stores under a groundsheet, or the sheet alone where they were used up.
static func sheet(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var over := rng.randf() < 0.55
	if over:
		BuildingFittings.crate(k, Vector3(0.05, 0, 0), Vector3(0.9, 0.26, 0.5), _pick(BOX_GREEN, rng, 0.04), 0.1, "wood_painted")
	_crumpled(k, Vector3(0, 0.02, 0), Vector2(rng.randf_range(1.5, 2.2), rng.randf_range(1.1, 1.6)), 0.5 if over else 0.2, "canvas", _pick(SHEET, rng), rng.randf() * TAU, rng)


## A spade left standing in the spoil, and stakes and wire waiting to be put out.
static func tools(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var foot := Vector3(rng.randf_range(-0.3, 0.3), -0.1, 0)
	var top := foot + Vector3(rng.randf_range(-0.35, 0.35), 1.18, rng.randf_range(-0.3, 0.3))
	var shaft := (top - foot).normalized()
	k.rod(foot + shaft * 0.3, top, 0.017, "wood", _pick(BOARD, rng), 6)
	k.rod(top - Vector3(0.07, 0, 0), top + Vector3(0.07, 0, 0), 0.015, "wood", _pick(BOARD, rng), 6, false)
	k.part(BuildingKit.plain(Vector3(0.21, 0.29, 0.012)), "steel", Transform3D(BuildingKit.aim(shaft), foot + shaft * 0.2), Color(0.24, 0.22, 0.2))
	for i: int in rng.randi_range(2, 5):
		var a := Vector3(0.45 + rng.randf_range(-0.05, 0.3), 0.04 + i * 0.03, rng.randf_range(-0.6, -0.4))
		k.rod(a, a + Vector3(rng.randf_range(-0.15, 0.15), 0.0, 1.15), 0.024, "bark", BARK, 6)
	if rng.randf() < 0.5:
		k.part(Res.torus(0.17, 0.25), "wire_rust", Mats.place(Vector3(-0.6, 0.07, 0.2), Vector3(0.08, 0, 0.1)), null)


## Empty sandbags and full ones that slid off the parapet.
static func sacks(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(2, 5):
		var p := Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.4, 0.4))
		if rng.randf() < 0.6:
			k.part(Res.dome(0.5, 10), "sandbag", Mats.place(p + Vector3(0, 0.07, 0), Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)), Vector3(0.62, 0.24, 0.38)), Res.vary(SACK, 0.05, rng))
		else:
			_crumpled(k, p, Vector2(0.6, 0.4), 0.08, "canvas", Res.vary(SACK, 0.06, rng), rng.randf() * TAU, rng)


# --- over the trench ----------------------------------------------------------------------

## A stretch of trench hidden from above, the poles stood on its banks: a net
## (`h`: its mesh hangs there on its own, in the netting's own material), or a
## tarpaulin pulled over a ridge pole against the rain.
static func cover(h: Node3D, k: BuildingKit, tarp: bool, rng: RandomNumberGenerator) -> void:
	var pole: float = NET[1] if not tarp else 1.7
	var wide := pole if not tarp else 1.4
	var eave: float = NET[3]
	var tops: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var foot := Vector3(corner.x * pole + rng.randf_range(-0.12, 0.12), -0.2, corner.y * wide + rng.randf_range(-0.12, 0.12))
		var top := Vector3(corner.x * pole, eave + rng.randf_range(0.02, 0.12), corner.y * wide)
		_pole(k, foot, top + Vector3(0, 0.1, 0), rng)
		tops.append(top)
	if not tarp:
		# cross poles lashed over the uprights carry the net
		_pole(k, tops[0] + Vector3(-0.25, 0, 0), tops[1] + Vector3(0.25, 0, 0), rng)
		_pole(k, tops[3] + Vector3(-0.25, 0, 0), tops[2] + Vector3(0.25, 0, 0), rng)
		var net := MeshInstance3D.new()
		net.mesh = WorksModels.net_mesh(rng.randi() % 3, NET[0], pole, NET[2], eave, NET[4])
		net.material_override = Mats.netting_tent(float(NET[0]) * 2.0)
		var garnish: Array = GARNISH[rng.randi() % GARNISH.size()]
		for i: int in 4:
			Mats.set_inst(net, [&"tint", &"net_b", &"net_c", &"net_d"][i], garnish[i])
		net.visibility_range_end = 260.0
		h.add_child(net)
		return
	var ridge: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		var top := Vector3(s * pole, eave + 0.42, 0.0)
		ridge.append(top)
		_pole(k, tops[0] + Vector3((s + 1.0) * pole, 0, 0), tops[3] + Vector3((s + 1.0) * pole, 0, 0), rng)
		_pole(k, Vector3(s * pole, eave, 0), top, rng)
	_pole(k, ridge[0] - Vector3(0.3, 0, 0), ridge[1] + Vector3(0.3, 0, 0), rng)
	# the sheet hangs in bellies between the poles, its edge pulled about
	var pts: Array[PackedVector3Array] = []
	const ALONG := 13
	const ACROSS := 11
	for j: int in ACROSS:
		var row := PackedVector3Array()
		var t := float(j) / (ACROSS - 1) * 2.0 - 1.0
		for i: int in ALONG:
			var u := float(i) / (ALONG - 1) * 2.0 - 1.0
			var y := lerpf(eave + 0.54, eave + 0.09, pow(absf(t), 1.15))
			y -= 0.3 * (1.0 - u * u) * (0.12 + absf(t)) + 0.05 * sin(u * 7.0 + t * 3.0) * absf(t) + 0.11 * sin(PI * absf(t)) * (0.6 + 0.4 * sin(u * 4.0))
			var ragged := 0.09 * sin(u * 11.0 + t * 4.0) * (1.0 if absf(t) > 0.95 else 0.0)
			row.append(Vector3(u * (pole + 0.3), y - (0.2 if absf(t) > 0.95 else 0.0), t * (wide + 0.25) + ragged))
		pts.append(row)
	k.part(_cloth(pts), "canvas", Transform3D.IDENTITY, _pick(SHEET, rng))


static func _pole(k: BuildingKit, a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.032, 0.048)
	k.part(Res.cyl(0.8, 1.1, 1.0, 7), "bark", Transform3D(BuildingKit.aim(b - a) * Basis.from_scale(Vector3(r, a.distance_to(b), r)), (a + b) * 0.5), Res.vary(BARK.lightened(0.06), 0.06, rng))


## A stretch roofed against splinters: logs side by side across the trench on
## a bearer along each bank, a sheet over them and the earth heaped back.
static func roof(k: BuildingKit, long: float, rng: RandomNumberGenerator) -> void:
	var y := 0.66
	for s: float in [-1.0, 1.0]:
		_log(k, Vector3(-long * 0.5 - 0.2, y - 0.2, s * 1.12), Vector3(long * 0.5 + 0.2, y - 0.2, s * 1.12), 0.12, rng)
		for x: float in [-long * 0.5, 0.0, long * 0.5]:
			k.cyl(0.08, 0.09, 0.7, Vector3(x, 0.12, s * 1.12), "bark", BARK, Vector3.ZERO, 7)
	var x := -long * 0.5
	while x < long * 0.5:
		var r := rng.randf_range(0.085, 0.115)
		var skew := rng.randf_range(-0.05, 0.05)
		_log(k, Vector3(x + skew, y, -rng.randf_range(1.45, 1.75)), Vector3(x - skew, y, rng.randf_range(1.45, 1.75)), r, rng)
		x += r * 2.05
	_crumpled(k, Vector3(0, y + 0.06, 0), Vector2(long + 0.5, 2.9), 0.1, "canvas", Color(0.2, 0.185, 0.15), 0.0, rng)
	k.part(_mound(), "earth", Mats.place(Vector3(0, y + 0.02, 0), Vector3.ZERO, Vector3(long * 0.54, 0.46, 1.3)), EARTH[0])
	var spots := PackedVector3Array()
	for i: int in 26:
		var u := Vector2(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.85, 0.85))
		var h := maxf(0.0, 1.0 - u.length_squared())
		spots.append(Vector3(u.x * long * 0.54, y + 0.03 + 0.4 * h, u.y * 1.3))
		spots.append(Vector3(rng.randf_range(0.07, 0.17), 0, 0))
	clods(k, spots, rng)


static var _mound_mesh: ArrayMesh = null


## A heap of thrown earth, 2 across and 1 high, uneven all over.
static func _mound() -> ArrayMesh:
	if _mound_mesh != null:
		return _mound_mesh
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 1.3
	var pts: Array[PackedVector3Array] = []
	const SIDE := 15
	for j: int in SIDE:
		var row := PackedVector3Array()
		for i: int in SIDE:
			var u := Vector2(float(i), float(j)) / (SIDE - 1) * 2.0 - Vector2.ONE
			# (the square of points drawn in to a round-cornered heap)
			var q := Vector2(u.x * sqrt(1.0 - u.y * u.y * 0.35), u.y * sqrt(1.0 - u.x * u.x * 0.35))
			var h := maxf(0.0, 1.0 - pow(maxf(absf(u.x), absf(u.y)), 2.2))
			row.append(Vector3(q.x, pow(h, 0.7) * (0.8 + 0.45 * noise.get_noise_2d(u.x * 2.0, u.y * 2.0)), q.y))
		pts.append(row)
	_mound_mesh = _cloth(pts)
	return _mound_mesh


# --- the windbreaks -----------------------------------------------------------------------

## A trunk `tall` metres up snapped by a splinter: the stump, its top a crown
## of split wood, bark stripped down one side.
static func stump(k: BuildingKit, tall: float, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.14, 0.24)
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12)).normalized()
	_limb(k, Vector3(0, -0.15, 0), lean * tall, r * 1.35, r, rng)
	_splinters(k, lean * tall, lean, r, rng)
	for i: int in int(tall / 0.9):
		var from := lean * tall * rng.randf_range(0.45, 0.95)
		var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.9), rng.randf_range(-1, 1)).normalized()
		_branch(k, from, out, rng.randf_range(0.4, 1.3), r * 0.36, 1, rng)
	if tall > 1.2:
		var strip := lean * tall * 0.72 + Vector3(r * 0.93, 0, 0)
		k.part(BuildingKit.plain(Vector3(0.04, tall * 0.36, r * 1.1)), "wood", Transform3D(BuildingKit.aim(lean), strip), Res.vary(HEARTWOOD, 0.05, rng), false)


## The torn end of a trunk: long shards of pale wood standing round it.
static func _splinters(k: BuildingKit, at: Vector3, along: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var frame := BuildingKit.aim(along)
	# (highest on the side that tore last)
	var side := rng.randf() * TAU
	for i: int in 13:
		var a := rng.randf() * TAU
		var off := frame * Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.25, 0.85)
		var tip := (along + frame * Vector3(cos(a), 0, sin(a)) * rng.randf_range(-0.1, 0.3)).normalized()
		var ln := rng.randf_range(0.06, 0.22) + 0.34 * pow(maxf(cos(a - side), 0.0), 2.0) * rng.randf()
		k.part(Res.cyl(0.25, 1.0, 1.0, 4), "wood", Transform3D(BuildingKit.aim(tip) * Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(r * rng.randf_range(0.18, 0.5), ln, r * 0.14)), at + off + tip * (ln * 0.5 - 0.06)), Res.vary(HEARTWOOD, 0.07, rng))


static func _limb(k: BuildingKit, a: Vector3, b: Vector3, r0: float, r1: float, rng: RandomNumberGenerator) -> void:
	# (tapered by the nearest of a few shared shapes, so a wood of them makes few meshes)
	var taper := snappedf(clampf(r1 / r0, 0.2, 1.0), 0.2)
	k.part(Res.cyl(taper, 1.0, 1.0, 7), "bark", Transform3D(BuildingKit.aim(b - a) * Basis.from_scale(Vector3(r0, a.distance_to(b), r0)), (a + b) * 0.5), Res.vary(BARK, 0.05, rng), r0 > 0.03)


## A limb that bends as it goes, forking `forks` times.
static func _branch(k: BuildingKit, from: Vector3, dir: Vector3, long: float, r: float, forks: int, rng: RandomNumberGenerator) -> void:
	var p := from
	var d := dir
	for i: int in 3:
		var next := p + d * long / 3.0
		next.y = maxf(next.y, 0.02)
		_limb(k, p, next, r * (1.0 - i * 0.27), r * (0.73 - i * 0.25), rng)
		p = next
		d = (d + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.25, 0.3), rng.randf_range(-0.4, 0.4))).normalized()
		if forks > 0:
			_branch(k, p, (d + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.2, 0.6), rng.randf_range(-0.9, 0.9))).normalized(), long * 0.5, r * 0.5, forks - 1, rng)


## The top of a tree lying where it came down, along +x from its torn butt.
static func fallen(k: BuildingKit, long: float, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(0.13, 0.21)
	var butt := Vector3(-long * 0.5, r * 0.8 + rng.randf_range(0.0, 0.35), 0)
	var mid := Vector3(0.0, r * 0.7, rng.randf_range(-0.2, 0.2))
	var tip := Vector3(long * 0.5, 0.16, rng.randf_range(-0.5, 0.5))
	_limb(k, butt, mid, r, r * 0.8, rng)
	_limb(k, mid, tip, r * 0.8, r * 0.35, rng)
	_splinters(k, butt, (butt - mid).normalized(), r, rng)
	for i: int in rng.randi_range(5, 8):
		var t := rng.randf_range(0.1, 1.0)
		var out := Vector3(rng.randf_range(0.3, 1.0), rng.randf_range(0.0, 0.9), rng.randf_range(-1.0, 1.0)).normalized()
		_bough(k, mid.lerp(tip, t), out, rng.randf_range(0.9, 2.2), r * 0.38, rng)


## Brush and broken boughs heaped or lying about.
static func brush(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(5, 9):
		var a := rng.randf() * TAU
		var at := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.03, 0.2), rng.randf_range(-0.9, 0.9))
		var dir := Vector3(cos(a), rng.randf_range(-0.02, 0.28), sin(a)).normalized()
		_branch(k, at, dir, rng.randf_range(0.7, 1.7), rng.randf_range(0.014, 0.035), 1, rng)
		if i % 2 == 0:
			_spray(k, at, dir, rng.randf_range(0.8, 1.5), rng)


const TWIG := [Color(0.145, 0.108, 0.074), Color(0.12, 0.095, 0.07), Color(0.16, 0.115, 0.076)]
const THORN := [Color(0.2, 0.13, 0.07), Color(0.17, 0.115, 0.066), Color(0.215, 0.15, 0.085)]  # (low scrub sees mostly sky, which greys it)


## A tree of a shelterbelt out of leaf, `tall` metres of it and `r` thick at the
## foot: planted close, so it has gone up straight and slim with its boughs in
## the top half, rising steeply. `broken` (0..1) is how far up a shell took the
## top off, 1 a tree still whole; most have lost their boughs on one side.
static func trunk(k: BuildingKit, tall: float, r: float, broken: float, rng: RandomNumberGenerator) -> void:
	const PARTS := 7
	var lean := rng.randf_range(0.0, 0.07) if rng.randf() < 0.8 else rng.randf_range(0.12, 0.3)
	var way := rng.randf() * TAU
	var up := (Vector3.UP + Vector3(cos(way), 0, sin(way)) * lean).normalized()
	var at := Vector3(0, -0.2, 0)
	var spine := PackedVector3Array([at])
	for i: int in PARTS:
		at += up * tall / PARTS
		up = (up + Vector3(rng.randf_range(-0.09, 0.09), 0.03, rng.randf_range(-0.09, 0.09))).normalized()
		spine.append(at)
	var stop := broken * PARTS
	for i: int in PARTS:
		if i >= stop:
			break
		var end := spine[i].lerp(spine[i + 1], minf(1.0, stop - i))
		_limb(k, spine[i], end, r * (1.12 if i == 0 else _girth(float(i) / PARTS)), r * _girth(minf(i + 1.0, stop) / PARTS), rng)
	# the side the shells burst on: its boughs shot away to stubs
	var hit := rng.randf() * TAU
	var bare := rng.randf_range(0.6, 2.0)
	var angle := rng.randf() * TAU
	for i: int in rng.randi_range(9, 13):
		angle += 2.4 + rng.randf_range(-0.5, 0.5)
		var u := rng.randf_range(0.3, 0.97)
		if u > broken - 0.03:
			continue
		var from := _along(spine, u)
		var out := Vector3(cos(angle), 0, sin(angle))
		var thick := maxf(0.018, r * _girth(u) * rng.randf_range(0.3, 0.5))
		var long := (0.7 + (1.0 - u) * tall * 0.32) * rng.randf_range(0.7, 1.25)
		var rise := (out + Vector3.UP * rng.randf_range(0.7, 1.5)).normalized()
		if absf(angle_difference(angle, hit)) < bare or rng.randf() < 0.12:
			_limb(k, from, from + rise * rng.randf_range(0.12, 0.5), thick, thick * 0.8, rng)
			continue
		_bough(k, from, rise, long, thick, rng)
	if broken >= 1.0:
		for i: int in 3:
			_spray(k, _along(spine, 0.8 + 0.09 * i), (up + Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))).normalized(), rng.randf_range(0.8, 1.2), rng)
		return
	var top := _along(spine, broken)
	var girth := r * _girth(broken)
	_torn(k, top, (top - _along(spine, broken - 0.08)).normalized(), girth, rng)
	if rng.randf() < 0.2 and top.y > 2.5:
		# (the top still hangs by its bark, its twigs on the ground)
		var swing := Vector3(cos(hit), 0, sin(hit))
		var foot := top * Vector3(1, 0, 1) + swing * top.y * rng.randf_range(0.7, 1.1) + Vector3(0, 0.3, 0)
		_limb(k, top + Vector3(0, 0.05, 0), foot, girth * 0.9, girth * 0.4, rng)
		var down := (foot - top).normalized()
		for i: int in 5:
			var side := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.0, 0.8), rng.randf_range(-0.8, 0.8))
			_bough(k, top.lerp(foot, rng.randf_range(0.45, 1.0)), (down * Vector3(1, 0.1, 1) + side).normalized(), rng.randf_range(0.8, 1.7), girth * 0.3, rng)


## How thick a trunk still is `u` of the way up it, against its foot.
static func _girth(u: float) -> float:
	return lerpf(1.0, 0.24, pow(u, 1.15))


static func _along(spine: PackedVector3Array, u: float) -> Vector3:
	var x := clampf(u, 0.0, 1.0) * (spine.size() - 1)
	var i := mini(int(x), spine.size() - 2)
	return spine[i].lerp(spine[i + 1], x - i)


## A bough in two bends, its side shoots left and right by turns, twigs on
## the ends of them. The wood that shows against the sky is modelled, for a
## crown of twig cards alone looks like dead leaves.
static func _bough(k: BuildingKit, from: Vector3, dir: Vector3, long: float, r: float, rng: RandomNumberGenerator) -> void:
	var knee := from + dir * long * 0.5
	var on := (dir + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.45), rng.randf_range(-0.3, 0.3))).normalized()
	var tip := knee + on * long * 0.5
	_limb(k, from, knee, r, r * 0.7, rng)
	_limb(k, knee, tip, r * 0.7, r * 0.32, rng)
	_spray(k, knee.lerp(tip, 0.35), on, clampf(long * 0.75, 0.6, 1.7), rng)
	var across := dir.cross(Vector3.UP).normalized()
	var turn := 1.0 if rng.randf() < 0.5 else -1.0
	var shoots := clampi(int(long * 2.2), 2, 5)
	for i: int in shoots:
		var u := 0.3 + 0.6 * (i + rng.randf()) / shoots
		var foot := from.lerp(knee, u * 2.0) if u < 0.5 else knee.lerp(tip, u * 2.0 - 1.0)
		var way := (on + across * turn * rng.randf_range(0.6, 1.3) + Vector3.UP * rng.randf_range(0.0, 0.6)).normalized()
		var reach := long * (1.1 - u) * rng.randf_range(0.45, 0.8)
		var bend := foot + way * reach * 0.55
		var end := bend + (way + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.1, 0.6), rng.randf_range(-0.4, 0.4))).normalized() * reach * 0.45
		var thick := maxf(0.011, r * (1.0 - 0.6 * u) * 0.5)
		_limb(k, foot, bend, thick, thick * 0.75, rng)
		_limb(k, bend, end, thick * 0.75, thick * 0.4, rng)
		if rng.randf() < 0.65:
			_spray(k, foot.lerp(bend, 0.6), (end - foot).normalized(), clampf(reach, 0.45, 1.2), rng)
		turn = -turn


static func _spray(k: BuildingKit, at: Vector3, dir: Vector3, size: float, rng: RandomNumberGenerator, tones := TWIG) -> void:
	var pose := BuildingKit.aim(dir) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size * rng.randf_range(0.8, 1.15), size, size))
	k.part_with(Res.twig_spray(), Mats.twigs(), Transform3D(pose, at), _pick(tones, rng))


## A trunk torn through by a shell: long shards left standing on the side that
## gave last, and the bark stripped from the pale wood down that side.
static func _torn(k: BuildingKit, at: Vector3, along: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var frame := BuildingKit.aim(along)
	var side := rng.randf() * TAU
	for i: int in 9:
		var a := side + (rng.randf_range(-0.8, 0.8) if i < 5 else rng.randf() * TAU)
		var out := frame * Vector3(cos(a), 0, sin(a))
		var tip := (along + out * rng.randf_range(-0.06, 0.12)).normalized()
		var ln := r * (rng.randf_range(2.0, 6.0) if i < 5 else rng.randf_range(0.8, 2.2))
		k.part(Res.cyl(0.12, 1.0, 1.0, 5), "wood", Transform3D(BuildingKit.aim(tip) * Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(r * rng.randf_range(0.2, 0.34), ln, r * rng.randf_range(0.5, 0.85))),
			at + out * r * 0.55 + tip * (ln * 0.5 - 0.1)), Res.vary(HEARTWOOD, 0.08, rng))
	var face := frame * Vector3(cos(side), 0, sin(side))
	for i: int in 3:
		var ln := rng.randf_range(0.7, 2.6)
		var off := (face + frame * Vector3(-sin(side), 0, cos(side)) * (i - 1) * 0.55).normalized()
		k.part(Res.cyl(1.0, 0.3, 1.0, 5), "wood", Transform3D(frame * Basis.from_scale(Vector3(r * 0.5, ln, r * 0.5)), at + off * r * 0.6 - along * ln * 0.5), Res.vary(HEARTWOOD, 0.08, rng), false)


## The scrub a shelterbelt stands in: suckers and thorn a man can't see through
## from ten metres, bare in November.
static func scrub(k: BuildingKit, tall: float, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(7, 11):
		var a := rng.randf() * TAU
		var foot := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 1.0) + Vector3(0, -0.08, 0)
		var dir := Vector3(cos(a) * rng.randf_range(0.0, 0.5), 1.0, sin(a) * rng.randf_range(0.0, 0.5)).normalized()
		_spray(k, foot, dir, tall * rng.randf_range(0.55, 1.1), rng, THORN)
	if rng.randf() < 0.5:
		var stem := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var top := stem + Vector3(rng.randf_range(-0.4, 0.4), tall * rng.randf_range(1.2, 1.9), rng.randf_range(-0.4, 0.4))
		_limb(k, stem, top, 0.028, 0.014, rng)
		_spray(k, stem.lerp(top, 0.6), (top - stem).normalized(), tall * 0.9, rng)
