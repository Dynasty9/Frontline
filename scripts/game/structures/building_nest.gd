class_name BuildingNest
extends RefCounted

## A big bird's stick nest built on a country power pole's crossarm (Decor
## "pole" with the extra ON_POLE), as ospreys and eagles build them out where
## there are no tall trees: a bulky platform of sticks a metre and a half
## across, heaped over the crossarm and the insulators with the wires running
## through it, ragged at the edge, sticks poking out every way and trailing
## down under the arm, a shallow cup on top lined with dry grass, and the
## birds' droppings streaked down the pole.
##
## Two kits: `coarse` takes the solid heap (what still reads from far off),
## `fine` the loose sticks, which Decor fades out a little way off with the
## chunk's other fine detail.

const ON_POLE := 2  # the Decor "pole" extra that says it carries a nest
const STICK := Color(0.36, 0.3, 0.23)
const GREY := Color(0.46, 0.43, 0.38)  # sticks out in the weather for years
const LINING := Color(0.56, 0.5, 0.38)
const WHITEWASH := Color(0.62, 0.61, 0.57)  # (weathered, never fresh paint)
## The crossarm's top, in the pole's frame: what the heap is built on.
const BED := BuildingUtility.ARM + 0.055
## Where the nest's cup is, in the pole's frame: what a bird stands in.
const CUP := Vector3(0.0, BED + 0.3, 0.0)
const R := 0.8  # the heap's reach from the pole
## The heap's outline from its underside up and over into the cup: [how far
## out (share of R), how high above the crossarm].
const PROFILE := [[0.18, -0.34], [0.5, -0.2], [0.86, 0.02], [1.0, 0.2], [0.9, 0.33], [0.62, 0.35], [0.42, 0.31], [0.0, 0.28]]  # (a shallow cup: a bird stands up on it, not down in it)


static func nest(coarse: BuildingKit, fine: BuildingKit, seed_from: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(seed_from.x * 10.0), roundi(seed_from.z * 10.0)))
	# the heap: a lumpy, lopsided mass of sticks over the crossarm, hanging
	# down below it and dished on top
	coarse.part(_heap(rng), "bark", Transform3D(Basis(), Vector3(0.0, BED, 0.0)), Res.vary(STICK, 0.05, rng))
	# the cup, lined with dry grass
	coarse.cyl(0.4, 0.34, 0.05, CUP + Vector3(0.0, -0.035, 0.0), "straw", Res.vary(LINING, 0.06, rng), Vector3.ZERO, 9, false)
	# the birds' droppings streaked down the pole under the nest
	var down := rng.randf_range(0.3, 0.8)
	fine.plate(Vector3(0.005, down, 0.025), Vector3(BuildingUtility.radius(BED - 0.5) + 0.003, BED - 0.38 - down * 0.5, rng.randf_range(-0.04, 0.04)), "paint", WHITEWASH)
	# the sticks it's built of: laid round the heap's sides and across the
	# rim, crossing every which way and sticking out past it, and some trailing
	# down under the crossarm
	for i in 120:
		var a := rng.randf() * TAU
		var f := rng.randf_range(1.0, PROFILE.size() - 3.0)
		var lo: Array = PROFILE[int(f)]
		var hi: Array = PROFILE[int(f) + 1]
		var w := f - int(f)
		var rr := lerpf(float(lo[0]), float(hi[0]), w) * R * _wobble(a, rng.seed) + rng.randf_range(-0.03, 0.05)
		var c := Vector3(cos(a) * rr, BED + lerpf(float(lo[1]), float(hi[1]), w), sin(a) * rr)
		var around := Vector3(-sin(a), 0.0, cos(a))
		var slope := Vector3(cos(a) * (float(hi[0]) - float(lo[0])) * R, float(hi[1]) - float(lo[1]), sin(a) * (float(hi[0]) - float(lo[0])) * R).normalized()
		var tilt := rng.randf_range(-1.1, 1.1)
		var along := (around * cos(tilt) + slope * sin(tilt)).normalized()
		_stick(fine, c, along, rng.randf_range(0.45, 1.05), rng.randf_range(0.008, 0.02), rng)
	for i in 22:
		var a := rng.randf() * TAU
		var rr := R * rng.randf_range(0.55, 0.9) * _wobble(a, rng.seed)
		var c := Vector3(cos(a) * rr, BED + rng.randf_range(0.26, 0.36), sin(a) * rr)
		var along := Vector3(-sin(a), 0.0, cos(a)).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		along.y = rng.randf_range(-0.12, 0.12)
		_stick(fine, c, along.normalized(), rng.randf_range(0.5, 0.95), rng.randf_range(0.01, 0.022), rng)
	for i in 12:
		var a := rng.randf() * TAU
		var top := Vector3(cos(a) * R * rng.randf_range(0.3, 0.7), BED + rng.randf_range(-0.25, -0.05), sin(a) * R * rng.randf_range(0.3, 0.7))
		var dn := Vector3(cos(a) * rng.randf_range(0.15, 0.6), -1.0, sin(a) * rng.randf_range(0.15, 0.6)).normalized()
		var ln := rng.randf_range(0.3, 0.7)
		_stick(fine, top + dn * ln * 0.45, dn, ln, rng.randf_range(0.007, 0.015), rng)


## How far out the heap bulges at angle `a` round the pole, as a share of its
## outline: a few slow lumps, so no two nests have the same shape.
static func _wobble(a: float, s: int) -> float:
	var p := float(s % 1000) * 0.37
	return 1.0 + 0.09 * sin(a * 2.0 + p) + 0.06 * sin(a * 3.0 + p * 1.7) + 0.04 * sin(a * 5.0 + p * 2.3)


## The heap: the outline (PROFILE) turned round the pole, bulging in and out
## (_wobble) and up and down a little, so it reads as a pile, not a drum.
static func _heap(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	var rings: Array = []
	for ri in PROFILE.size():
		var ring: Array[Vector3] = []
		for k in seg:
			var a := TAU * k / seg
			var pr: Array = PROFILE[ri]
			var out := float(pr[0]) * R * _wobble(a, rng.seed)
			var y := float(pr[1]) + (rng.randf_range(-0.04, 0.04) if ri > 0 and ri < PROFILE.size() - 1 else 0.0)
			ring.append(Vector3(cos(a) * out, y, sin(a) * out))
		rings.append(ring)
	for ri in rings.size() - 1:
		var r0: Array[Vector3] = rings[ri]
		var r1: Array[Vector3] = rings[ri + 1]
		for k in seg:
			var k1 := (k + 1) % seg
			for v: Vector3 in [r0[k], r1[k1], r1[k], r0[k], r0[k1], r1[k1]]:  # (wound to face out)
				st.set_uv(Vector2(atan2(v.z, v.x) * 0.4, v.y))
				st.add_vertex(v)
	# (and its underside closed)
	var bottom: Array[Vector3] = rings[0]
	for k in seg:
		for v: Vector3 in [Vector3(0.0, float(PROFILE[0][1]) - 0.04, 0.0), bottom[k], bottom[(k + 1) % seg]]:
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)
	st.generate_normals()
	# (kept with its arrays: the chunk's bake joins it without reading it back
	# from the renderer, a stall)
	return MeshArrays.kept_mesh(st.commit_to_arrays())


## A stick `ln` long and `r` thick centred on `c`, lying along `d`: one unit
## cylinder stretched (BuildingKit.rod would cache a mesh per length).
static func _stick(k: BuildingKit, c: Vector3, d: Vector3, ln: float, r: float, rng: RandomNumberGenerator) -> void:
	var b := BuildingKit.aim(d) * Basis.from_scale(Vector3(r, ln, r))
	k.part(Res.cyl(1.0, 1.0, 1.0, 4), "bark", Transform3D(b, c), Res.vary(STICK.lerp(GREY, rng.randf()), 0.1, rng), false)


## Where a bird sits on the nest of the pole standing at `pos`, turned `yaw`
## (Decor's frame for it), and the heading it sits facing: along the line,
## one way or the other, off to the side of the pole's top.
static func perch(pos: Vector3, yaw: float, side: float) -> Transform3D:
	var b := Basis(Vector3.UP, yaw)
	var at := pos + b * (CUP + Vector3(0.0, 0.02, 0.4 * side))
	return Transform3D(Basis(Vector3.UP, yaw - PI * 0.5 * side), at)
