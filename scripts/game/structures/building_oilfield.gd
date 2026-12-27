class_name BuildingOilfield
extends RefCounted
## An oil field in the desert, as a war leaves it: the broken wellheads the
## burning wells (OilFires) stand on, the flow lines running from them on their
## sleepers, storage tanks burst and blackened, the power line's steel towers,
## drums and tyres thrown about. Decor's pieces (the "oil_" kinds), each in a
## kit at its foot. Looks only.

const PIPE := Color(0.33, 0.27, 0.21)
const RUST := Color(0.3, 0.16, 0.09)
const BURNT := Color(0.07, 0.06, 0.055)
const GALV := Color(0.44, 0.43, 0.4)
const DRUMS: Array[Color] = [Color(0.2, 0.25, 0.3), Color(0.32, 0.17, 0.1), Color(0.27, 0.26, 0.2), Color(0.12, 0.11, 0.1)]
const SPAN := 12.0  # one length of pipe (m)
const TOWER := 19.0  # how tall a power tower stands (m)


static func make(k: BuildingKit, kind: String, ex: float, rng: RandomNumberGenerator) -> void:
	match kind:
		"oil_well":
			well(k, rng)
		"oil_pipe":
			pipe(k, ex, rng)
		"oil_tank":
			tank(k, ex, rng)
		"oil_tower":
			tower(k, ex, rng)
		"oil_drums":
			drums(k, rng)
		"oil_tyres":
			tyres(k, rng)


## A wellhead with its valves blown off: the casing stub, the flange the rest
## was bolted to, and the "Christmas tree" itself lying where it fell.
static func well(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	k.cyl(0.26, 0.3, 1.5, Vector3(0, 0.75, 0), "metal_dark", BURNT, Vector3.ZERO, 12)
	k.cyl(0.52, 0.52, 0.14, Vector3(0, 0.6, 0), "metal_dark", BURNT, Vector3.ZERO, 14)
	k.cyl(0.46, 0.46, 0.12, Vector3(0, 1.42, 0), "metal_dark", BURNT, Vector3(0.12, 0, 0.08), 14)
	var fallen := k.at_point(Vector3(2.6, 0.32, -1.7), Vector3(0.1, rng.randf() * TAU, PI * 0.47))
	fallen.cyl(0.2, 0.2, 2.3, Vector3.ZERO, "metal_dark", BURNT.lerp(RUST, 0.4), Vector3.ZERO, 10)
	for y: float in [-0.7, 0.0, 0.75]:
		fallen.cyl(0.34, 0.34, 0.1, Vector3(0, y, 0), "metal_dark", BURNT, Vector3.ZERO, 12)
		fallen.cyl(0.13, 0.13, 1.1, Vector3(0, y + 0.2, 0), "metal_dark", RUST.darkened(0.4), Vector3(PI * 0.5, 0, 0), 8)
		fallen.cyl(0.26, 0.26, 0.05, Vector3(0, y + 0.2, 0.6), "metal_dark", RUST.darkened(0.3), Vector3(PI * 0.5, 0, 0), 12)
	# what's left of the rig's steel, bent by the heat
	for i: int in 5:
		var a := rng.randf() * TAU
		var from := Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.6, 5.0)
		var knee := from + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.7, 2.2), rng.randf_range(-1.0, 1.0))
		k.beam(from, knee, 0.14, 0.1, "metal_dark", BURNT.lerp(RUST, rng.randf() * 0.5))
		k.beam(knee, knee + Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(-0.9, 0.3), rng.randf_range(-1.8, 1.8)), 0.12, 0.1, "metal_dark", BURNT)


## How a length of pipe lies whose ends are `a` (at -x) and `b` (at x) above
## its middle's foot.
static func lie(a: float, b: float) -> Transform3D:
	return Transform3D(Basis(Vector3(SPAN, b - a, 0) / SPAN, Vector3.UP, Vector3.BACK), Vector3(0, (a + b) * 0.5, 0))


## A length of flow line on two sleepers, along x: whole (0), or cut through by
## a bomb (1) with its ends bent up.
static func pipe(k: BuildingKit, broken: float, rng: RandomNumberGenerator) -> void:
	var half := SPAN * 0.5
	var col := Res.vary(PIPE, 0.05, rng)
	for x: float in [-half * 0.55, half * 0.55]:
		k.box(Vector3(0.34, 0.62, 1.2), Vector3(x, 0.12, 0), "concrete", Color(0.5, 0.46, 0.38))
	if broken < 0.5:
		k.rod(Vector3(-half, 0.7, 0), Vector3(half, 0.7, 0), 0.27, "metal", col, 12)
		k.cyl(0.35, 0.35, 0.16, Vector3(half, 0.7, 0), "metal_dark", col.darkened(0.3), Vector3(0, 0, PI * 0.5), 12)
		return
	for s: float in [-1.0, 1.0]:
		var bend := Vector3(s * half * 0.45, 0.7, 0)
		k.rod(Vector3(s * half, 0.7, 0), bend, 0.27, "metal", col, 12)
		k.rod(bend, bend + Vector3(-s * 1.7, rng.randf_range(0.5, 1.3), rng.randf_range(-0.9, 0.9)), 0.26, "metal_dark", BURNT, 12)


## A storage tank `wide` across: its plates blackened up one side and its lid
## fallen in.
static func tank(k: BuildingKit, wide: float, rng: RandomNumberGenerator) -> void:
	var r := wide * 0.5
	var tall := wide * 0.62
	const PLATES := 20
	var hot := rng.randf() * TAU
	for i: int in PLATES:
		var a := TAU * i / PLATES
		var near := 0.5 + 0.5 * cos(a - hot)
		var out := Vector3(cos(a), 0, sin(a))
		# (it sags in on itself where the fire was worst)
		var h := tall * (1.0 - 0.42 * pow(near, 3.0) - rng.randf_range(0.0, 0.04))
		var col := Color(0.52, 0.48, 0.41).lerp(BURNT.lerp(RUST, rng.randf() * 0.5), smoothstep(0.25, 0.8, near))
		k.box(Vector3(0.09, h, TAU * r / PLATES * 1.03), out * r * (1.0 - 0.07 * pow(near, 3.0)) + Vector3(0, h * 0.5, 0), "metal", col, Vector3(0, -a, 0))
	k.cyl(r * 0.97, r * 0.97, 0.12, Vector3(0, tall * 0.42, 0), "metal_dark", BURNT, Vector3(sin(hot) * 0.16, 0, -cos(hot) * 0.16), PLATES)
	for i: int in 9:
		k.box(Vector3(0.7, 0.05, 0.05), Vector3(r * -cos(hot), 0.5 + i * tall / 9.5, r * -sin(hot)) * Vector3(1.02, 1, 1.02), "metal_dark", GALV, Vector3(0, -hot + PI * 0.5, 0), false)


## A steel tower of the power line, its arms across z: standing (0), or cut
## down and lying along x (1).
static func tower(k: BuildingKit, down: float, rng: RandomNumberGenerator) -> void:
	var t := k if down < 0.5 else k.at_point(Vector3(0, 1.0, 0), Vector3(rng.randf_range(-0.1, 0.1), 0, -PI * 0.5 + 0.1))
	var col := GALV if down < 0.5 else GALV.lerp(RUST, 0.35)
	var levels: Array[float] = [0.0, 4.6, 8.8, 12.4, 15.4, TOWER]
	var width := func(y: float) -> float: return lerpf(1.9, 0.32, pow(y / TOWER, 0.8))
	for i: int in levels.size() - 1:
		var y0 := levels[i]
		var y1 := levels[i + 1]
		var w0: float = width.call(y0)
		var w1: float = width.call(y1)
		for c: int in 4:
			var a := Vector3(1 if c in [0, 3] else -1, 0, 1 if c < 2 else -1)
			var n := (c + 1) % 4
			var b := Vector3(1 if n in [0, 3] else -1, 0, 1 if n < 2 else -1)
			t.bar(a * w0 + Vector3(0, y0, 0), a * w1 + Vector3(0, y1, 0), 0.13, 0.13, "metal", col)
			t.bar(a * w0 + Vector3(0, y0, 0), b * w1 + Vector3(0, y1, 0), 0.07, 0.07, "metal", col, false)
			t.bar(b * w0 + Vector3(0, y0, 0), a * w1 + Vector3(0, y1, 0), 0.07, 0.07, "metal", col, false)
	for arm: Array in [[12.6, 4.4], [15.6, 3.6]]:
		for s: float in [-1.0, 1.0]:
			var tip := Vector3(0, float(arm[0]), s * float(arm[1]))
			t.bar(Vector3(0, float(arm[0]), 0), tip, 0.12, 0.12, "metal", col)
			t.bar(Vector3(0, float(arm[0]) + 1.4, 0), tip, 0.08, 0.08, "metal", col, false)
			t.cyl(0.1, 0.13, 1.0, tip + Vector3(0, -0.55, 0), "metal_dark", Color(0.2, 0.12, 0.09), Vector3.ZERO, 8, false)


## Oil drums: some standing together, some rolled away.
static func drums(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(5, 9):
		var a := rng.randf() * TAU
		var col := Res.vary(DRUMS[rng.randi() % DRUMS.size()], 0.06, rng)
		var over := i > 3
		var at := Vector3(cos(a), 0, sin(a)) * (rng.randf_range(1.6, 3.6) if over else 0.0) + (Vector3.ZERO if over else Vector3((i % 2) * 0.64, 0, (i / 2) * 0.64))
		var d := k.at_point(at + Vector3(0, 0.29 if over else 0.44, 0), Vector3(PI * 0.5 if over else 0.0, a if over else 0.0, 0))
		d.cyl(0.29, 0.29, 0.88, Vector3.ZERO, "metal", col, Vector3.ZERO, 12)
		for y: float in [-0.43, -0.15, 0.15, 0.43]:
			d.cyl(0.305, 0.305, 0.03, Vector3(0, y, 0), "metal", col.darkened(0.15), Vector3.ZERO, 12, false)


## Worn-out truck tyres, thrown down flat or leaning on each other.
static func tyres(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	for i: int in rng.randi_range(2, 5):
		var at := Vector3(rng.randf_range(-1.3, 1.3), 0.13 + (0.24 if i == 1 else 0.0), rng.randf_range(-1.3, 1.3)) if i > 1 else Vector3(0.1 * i, 0.13 + 0.25 * i, 0)
		k.part(BuildingKit.ring(0.27, 0.52), "rubber", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.1, 0.1), 0, rng.randf_range(-0.1, 0.1))), at), Color(0.06, 0.058, 0.055))
