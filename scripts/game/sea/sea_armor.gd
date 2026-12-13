class_name SeaArmor
extends RefCounted
## Plates are in the ship's frame or in the rotating mount's frame. The
## inspector, rendered hull and shot trace consume the same polygons.

const HULL := 1
const DECK := 2
const WORKS := 4
const GUNS := 8
const INSIDE := 16
const MACHINERY := 32
const EXTERIOR := HULL | DECK | WORKS | GUNS
const ALL := EXTERIOR | INSIDE | MACHINERY
const BOUNCE := "Ricochet"
const STOP := "Shatter"
const PEN := "Penetration"
const OVER := "Overpenetration"
const VITAL := "Citadel"
const TUBE := "Torpedo"
const ENGINE := "Engine room"
const BOILER := "Boiler room"
const HELM := "Steering gear"
const MAGAZINE := "Magazine"

class Plate:
	var code := 0
	var tag := ""
	var citadel := false
	var group: int
	var title: String
	var mm: int
	var v: PackedVector3Array
	var normal: Vector3
	var mount := -1

	func _init(layer: int, label: String, thick: int, points: PackedVector3Array, index: int) -> void:
		group = layer
		title = label
		mm = thick
		mount = index
		v = points
		normal = (v[1] - v[0]).cross(v[2] - v[0]).normalized()

	func cut(p: Vector3, direction: Vector3) -> float:
		var dot := direction.dot(normal)
		if absf(dot) < 0.00001:
			return INF
		var t := (v[0] - p).dot(normal) / dot
		if t < 0.0:
			return INF
		var point := p + direction * t
		var prev := v[-1]
		for corner: Vector3 in v:
			if (corner - prev).cross(point - prev).dot(normal) < -0.0001:
				return INF
			prev = corner
		return t


class Strike:
	var plate: Plate
	var t: float
	var angle: float

	func _init(surface: Plate, distance: float, heading: Vector3) -> void:
		plate = surface
		t = distance
		angle = rad_to_deg(acos(clampf(absf(heading.dot(surface.normal)), 0, 1)))

	func deflection(shell: SeaSpec.Shell) -> float:
		if shell.kind == SeaSpec.HE or shell.overmatches(plate.mm) or angle <= shell.glance:
			return 0.0
		return 1.0 if angle >= shell.bounce else inverse_lerp(shell.glance, shell.bounce, angle)

	func resistance(shell: SeaSpec.Shell) -> float:
		if shell.kind != SeaSpec.AP or shell.overmatches(plate.mm):
			return plate.mm
		return plate.mm / maxf(0.1, cos(deg_to_rad(maxf(0, angle - shell.norm))))


class Impact:
	var result := STOP
	var region := ""
	var route := PackedStringArray()
	var module := ""
	var mount := -1
	var entry: Vector3
	var end: Vector3
	var damage := 0

	func report() -> String:
		return " → ".join(route)


class Zone:
	var box: AABB
	var mask := 0
	var plates: Array[Plate] = []


var zones: Array[Zone] = []
var outline := PackedVector2Array()
var extents: AABB
var bounds: AABB
var fixed: Array[Plate] = []
var turrets: Array[Array] = []
var fore: float
var aft: float
var roof: float
var has_citadel: bool
var magazines: Array[AABB] = []
var engines: AABB
var boilers: AABB
var steering: AABB
var bridge_height: float


func _init(s: SeaSpec) -> void:
	has_citadel = s.role != SeaRegister.DD
	fore = -0.32*s.length
	aft = 0.32*s.length
	var size := Vector3(s.beam+2,80,s.length+2)
	bounds = AABB(-0.5 * size, size)
	SeaLayout.plates(s,self)
	_survey(s)
	bridge_height = extents.end.y - s.freeboard
	_rooms(s)
	_index_faces()


## Only the rails and the miniature plan use the sampled sheer.
func _survey(s: SeaSpec) -> void:
	var cit := AABB()
	var found := false
	for surface: Plate in fixed:
		for v: Vector3 in surface.v:
			extents = extents.expand(v)
			if surface.citadel:
				cit = cit.expand(v) if found else AABB(v,Vector3.ZERO)
				found = true
	if found and has_citadel:
		fore = cit.position.z
		aft = cit.end.z
		roof = cit.end.y
	bounds = bounds.merge(extents)
	for i: int in turrets.size():
		var r := 0.0
		for surface: Plate in turrets[i]:
			for v: Vector3 in surface.v:
				r = maxf(r, v.length())
		bounds = bounds.merge(AABB(s.mounts[i].pos, Vector3.ZERO).grow(r))
	outline.resize(101)
	for surface: Plate in fixed:
		if surface.group != DECK or surface.normal.y < 0.6:
			continue
		var prev := surface.v[-1]
		for v: Vector3 in surface.v:
			if absf(prev.z - v.z) > 0.0001:
				var a := (prev.z - extents.position.z) * 100.0 / extents.size.z
				var b := (v.z - extents.position.z) * 100.0 / extents.size.z
				for i: int in range(ceili(minf(a,b)), floori(maxf(a,b)) + 1):
					var pt := prev.lerp(v, inverse_lerp(a, b, i))
					if pt.y > 0.6 and absf(pt.x) >= outline[i].x:
						outline[i] = Vector2(absf(pt.x), pt.y)
			prev = v
	for i: int in 101:
		if outline[i].x < 0.04:
			var z := s.length * (0.01*i - 0.5)
			outline[i] = Vector2(s.half_width(z),s.deck_y(z))


func sheer(z: float) -> Vector2:
	var f := clampf((z - extents.position.z) / extents.size.z * 100, 0, 100)
	return outline[floori(f)].lerp(outline[ceili(f)],f - floorf(f))


## Bin by centroid but bound the complete face. Long sloping decks, narrow
## bands and shared edges cannot disappear between longitudinal bins.
func _index_faces() -> void:
	var bins: Dictionary[Vector3i, Zone] = {}
	for surface: Plate in fixed:
		var center := (surface.v[0] + surface.v[1] + surface.v[2]) / 3.0
		var cell := Vector3i((center / Vector3(10,6,14)).floor())
		if not bins.has(cell):
			var created := Zone.new()
			created.box = AABB(center, Vector3.ZERO)
			bins[cell] = created
			zones.append(created)
		var zone: Zone = bins[cell]
		for v: Vector3 in surface.v:
			zone.box = zone.box.expand(v)
		zone.mask |= surface.group
		zone.plates.append(surface)
	for zone: Zone in zones:
		zone.box = zone.box.grow(0.001)


## The axis-aligned room volumes describe what a burst can disable.
## Machinery occupies the space between magazines, under the stacks.
func _rooms(s: SeaSpec) -> void:
	var floor_y := -s.draft * 0.68
	var tall := maxf(roof, 1.0) - floor_y
	var machinery_start := s.stacks.front() as float
	machinery_start -= s.length * 0.048
	var split := minf(aft - 0.09 * s.length, float(s.stacks.back()) + s.length * 0.025)
	if s.family == "Kongō":
		# Turret III sits just aft of the engines, well forward of IV.
		split = s.mounts[2].pos.z - s.mounts[2].radius - 0.09 * s.length
	var width := s.beam * 0.53
	engines = AABB(Vector3(-width * 0.5, floor_y, split), Vector3(width, tall, 0.09 * s.length))
	boilers = AABB(Vector3(-width * 0.5, floor_y, machinery_start), Vector3(width, tall, split - machinery_start))
	steering = AABB(Vector3(-width * 0.21, -s.draft * 0.38, s.length * 0.395), Vector3(width * 0.42, s.draft * 0.6, s.length * 0.064))
	for room: Array in [[ENGINE, engines], [BOILER, boilers], [HELM, steering]]:
		_box(MACHINERY, room[0], 0, room[1])
	for i: int in s.main_count:
		var m := s.mounts[i]
		var r := m.radius
		var box := AABB(Vector3(m.pos.x - r, floor_y, m.pos.z - r), Vector3(r * 2, tall, r * 2))
		magazines.append(box)
		_box(MACHINERY, MAGAZINE, 0, box, i)


func _box(layer: int, label: String, mm: int, box: AABB, index := -1) -> void:
	for face: Array in [[0,4,5,1], [2,3,7,6], [0,1,3,2], [4,6,7,5], [0,2,6,4], [1,5,7,3]]:
		fixed.append(Plate.new(layer,label,mm,[box.get_endpoint(face[0]),box.get_endpoint(face[1]),
				box.get_endpoint(face[2]),box.get_endpoint(face[3])],index))


func trace(s: SeaSpec, from: Vector3, direction: Vector3, train: PackedFloat32Array, mask := EXTERIOR | INSIDE) -> Array[Strike]:
	var hits: Array[Strike] = []
	for zone: Zone in zones:
		if zone.mask & mask and zone.box.intersects_ray(from, direction) != null:
			_ray(zone.plates, from, direction, mask, hits)
	if mask & GUNS:
		for i: int in turrets.size():
			var m := s.mounts[i]
			var offset := from - m.pos
			if offset.cross(direction).length_squared() > pow(maxf(5.0, m.radius * 2.5), 2):
				continue
			var yaw := train[i] if i < train.size() else m.rest
			var start := offset.rotated(Vector3.UP, -yaw)
			var heading := direction.rotated(Vector3.UP, -yaw)
			_ray(turrets[i], start, heading, GUNS, hits)
	hits.sort_custom(func(a: Strike, b: Strike) -> bool: return a.t < b.t)
	return hits


static func _ray(faces: Array, from: Vector3, dir: Vector3, mask: int, hits: Array[Strike]) -> void:
	for p: Plate in faces:
		if not (p.group & mask) or (p.tag != "" and p.mm == 0):
			continue
		var t := p.cut(from, dir)
		if t < INF:
			hits.append(Strike.new(p, t, dir))


func vital(p: Vector3) -> bool:
	if not has_citadel or p.z < fore or p.z > aft or p.y > roof:
		return false
	var above := false
	var below := false
	for zone: Zone in zones:
		if p.z < zone.box.position.z or p.z > zone.box.end.z or p.x < zone.box.position.x or p.x > zone.box.end.x:
			continue
		for surface: Plate in zone.plates:
			if surface.citadel:
				above = above or surface.cut(p, Vector3.UP) < INF
				below = below or surface.cut(p, Vector3.DOWN) < INF
				if above and below:
					return true
	return false


func module_at(p: Vector3) -> String:
	for box: AABB in magazines:
		if box.has_point(p):
			return MAGAZINE
	if engines.has_point(p):
		return ENGINE
	if boilers.has_point(p):
		return BOILER
	return HELM if steering.has_point(p) else ""


## Use real speed after entry. A fuse can arm and burst between 30 Hz ticks.
## Never award a citadel simply for passing the first plate on the broadside.
func resolve(s: SeaSpec, shell: SeaSpec.Shell, origin: Vector3, dir: Vector3, strikes: Array[Strike], metres: float, rng: RandomNumberGenerator) -> Impact:
	var hit := Impact.new()
	var penetration := shell.penetration(metres)
	var first := strikes[0]
	hit.entry = origin + dir * first.t
	hit.region = first.plate.title
	hit.end = hit.entry
	var burst := INF
	var last := -INF
	for strike: Strike in strikes:
		if strike.t >= burst:
			hit.end = origin + dir * burst
			hit.result = VITAL if vital(hit.end) else PEN
			hit.route.append("burst %.1f m" % (burst - first.t))
			break
		if strike.t - last < 0.003:
			continue # shared edge of two triangles
		var surface := strike.plate
		hit.end = origin + dir * strike.t
		hit.route.append("%s %d mm / %d°" % [surface.title, surface.mm, roundi(strike.angle)])
		var chance := strike.deflection(shell)
		if chance >= 1.0 or (chance > 0.0 and rng.randf() < chance):
			hit.result = PEN if last >= 0 else BOUNCE
			hit.route.append("deflected")
			break
		var effective := strike.resistance(shell)
		if penetration < effective:
			hit.result = PEN if last >= 0 else STOP
			hit.route.append("stopped")
			break
		hit.mount = surface.mount if surface.mount >= 0 else hit.mount
		if shell.kind != SeaSpec.AP:
			hit.result = PEN
			hit.route.append("impact")
			break
		penetration = maxf(0.0, penetration - effective)
		if burst == INF and effective >= shell.arm:
			var speed := shell.impact(metres) * sqrt(maxf(0.16, penetration / shell.penetration(metres)))
			burst = strike.t + speed * shell.fuse
		last = strike.t
		hit.result = OVER
	if hit.result == OVER:
		hit.route.append("exit")
	hit.module = module_at(hit.end)
	if hit.module != "":
		hit.route.append(hit.module)
	if hit.result == VITAL:
		hit.damage = shell.damage
	elif hit.result == PEN:
		hit.damage = roundi(shell.damage * 0.33)
	elif hit.result == OVER:
		hit.damage = roundi(shell.damage * 0.1)
	if s.role == SeaRegister.DD and shell.caliber >= 280 and shell.kind != SeaSpec.HE:
		hit.damage = mini(hit.damage, roundi(shell.damage * 0.1))
	return hit
