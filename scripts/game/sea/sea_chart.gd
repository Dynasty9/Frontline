class_name SeaChart
extends RefCounted
## The sea is sparse. Use the same chart size on every peer without building
## forty kilometres of one-metre land cells. Positions below are real metres.

const CELL_M := 20.0
const ZONE_RADIUS := 1450.0
var half: float = MapDims.SIZES[1] * CELL_M * 0.5
var zones: Array[Vector3] = []
var islands: Array[Island] = []


class Island:
	var center: Vector3
	var radius: float
	var peak: float
	var phase: float

	func shore(angle: float) -> float:
		return radius * (0.78 + 0.13 * cos(angle * 2.0 + phase) + 0.064 * sin(5.0 * angle) + 0.025 * sin(angle * 11.0 + phase))

	func elevation(p: Vector3) -> float:
		var q := p - center
		var r := Vector2(q.x, q.z).length() / shore(atan2(q.z, q.x))
		if r > 1.0:
			return maxf(-400.0, (1.0 - r) * radius * 0.15)
		var ridges := 0.72 + sin(q.z * 0.008 + cos(q.x * 0.003)) * 0.12 + sin(q.x * 0.016 + q.z * 0.006) * 0.07
		return pow(1.0 - r, 0.65) * peak * ridges


func _init(map_seed: int, fleet: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	if fleet:
		for x: int in [-4900, 0, 4900]:
			zones.append(Vector3(x, 0, 0))
		for sign_side: int in [-1, 1]:
			_island(2550 * sign_side, -800 * sign_side, 1190, 360, rng)
			_island(2000 * sign_side, 3050 * sign_side, 660, 210, rng)
			_island(7500 * sign_side, 800 * sign_side, 1350, 490, rng)
	# Tall, broken coastlines frame the approaches without closing the lanes.
	for i: int in 14:
		var angle := i * TAU / 14.0 + rng.randf_range(-0.22, 0.22)
		var radius := half * rng.randf_range(0.61, 0.96)
		_island(cos(angle) * radius, sin(angle) * radius, rng.randf_range(1200, 3150), rng.randf_range(420, 1450), rng)


func _island(x: float, z: float, radius: float, height: float, rng: RandomNumberGenerator) -> void:
	var land := Island.new()
	land.center = Vector3(x, 0, z)
	land.radius = radius
	land.peak = height
	land.phase = rng.randf() * TAU
	islands.append(land)


func clear_keel(a: Vector3, b: Vector3, clearance: float, draft: float) -> bool:
	if maxf(maxf(absf(a.x), absf(a.z)), maxf(absf(b.x), absf(b.z))) + clearance > half:
		return false
	for land: Island in islands:
		if a.distance_squared_to(land.center) > pow(land.radius + 420, 2):
			continue
		var q := Geometry3D.get_closest_point_to_segment(land.center, a, b)
		if land.elevation(q.move_toward(land.center, clearance)) >= -draft:
			return false
	return true


func blocked(a: Vector3, b: Vector3) -> bool:
	for land: Island in islands:
		var q := Geometry3D.get_closest_point_to_segment(land.center, a, b)
		if q.distance_squared_to(land.center) > land.radius * land.radius:
			continue
		if land.elevation(q) > 7.0:
			return true
	return false


## The first coast touched by a shell or torpedo, in fractions of this tick.
func landfall(a: Vector3, b: Vector3) -> float:
	var lowest := minf(a.y, b.y)
	var first := INF
	for land: Island in islands:
		if land.peak < lowest or b.distance_squared_to(land.center) > pow(land.radius + 120, 2):
			continue
		if land.elevation(b) < b.y:
			continue
		var lo := 0.0
		var hi := 1.0
		for _i: int in 7:
			var t := (hi + lo) * 0.5
			var point := a.lerp(b, t)
			if land.elevation(point) >= point.y:
				hi = t
			else:
				lo = t
		first = minf(first, hi)
	return first


## Steer on the near tangent until the line to the goal is clear. Leave room
## to swing the stern around a headland, even at full speed.
func route(pos: Vector3, goal: Vector3, turn: float) -> Vector3:
	var best := INF
	var way := goal
	for land: Island in islands:
		var offset := land.center - pos
		var d := offset.length()
		var margin := land.radius + turn * 0.65
		if d > best or d > margin + 3.0 * turn or (goal - pos).dot(offset) < 0.0:
			continue
		var q := Geometry3D.get_closest_point_to_segment(land.center, pos, goal)
		if q.distance_squared_to(land.center) > margin * margin:
			continue
		best = d
		var right := offset.normalized().cross(Vector3.UP)
		var side := 1.0 if (goal - pos).dot(right) >= 0.0 else -1.0
		var angle := asin(minf(0.998, margin / maxf(1.0, d))) + 0.08
		way = pos + (offset.normalized() * cos(angle) + side * right * sin(angle)) * 2.5 * turn
	return way
