class_name SeaGuns
extends RefCounted
## Sight, AI and guns all use the same time of flight. Shots coast
## independently after release. Targets can turn out from under a salvo.

class Round:
	var number: int
	var shooter: int
	var shell: SeaSpec.Shell # null for a torpedo
	var secondary: bool
	var visible := false
	var origin: Vector3
	var pos: Vector3
	var velocity: Vector3
	var gravity: float
	var age := 0.0
	var limit: float

var rounds: Array[Round] = []
var serial := 0
var director := true


func solution(b: SeaBattle, s: SeaShip, tube: bool, secondary := false) -> Vector3:
	if s.free_aim and not secondary:
		return s.aim
	if s.target < 0:
		return s.pos + s.heading_vector() * 5000.0
	var target := b.ships[s.target]
	var local := s.point_lock and not secondary
	var base := target.pose * s.aim if local else target.pos
	if tube:
		base.y = 0
	var point := base
	var shell := s.spec.mounts[s.spec.main_count].shell if secondary else s.main_shell()
	if tube and s.manual and director:
		var speed := float(s.spec.torpedo[2])*SeaSpec.TRAVEL
		point += target.velocity*intercept(base-s.pos,target.velocity,speed)
	else:
		for _pass: int in 3:
			var dist := point.distance_to(s.pos)
			var seconds := dist / (float(s.spec.torpedo[2]) * SeaSpec.TRAVEL) if tube else shell.flight(dist)
			point = base + target.velocity * seconds
	if not tube and not local:
		point.y = target.spec.freeboard * (0.44 if shell.kind == SeaSpec.AP else 0.9)
	if not secondary:
		point += (point - s.pos).normalized().cross(Vector3.UP) * s.correction.x
		point.y += s.correction.y
	return point


## Solve |offset + velocity*t| = speed*t. Three iterations suit shells,
## but can miss by a ship length on a fast receding torpedo target.
static func intercept(offset: Vector3, velocity: Vector3, speed: float) -> float:
	var r2 := offset.length_squared()
	var closing := -offset.dot(velocity)
	var d := closing*closing + r2*(speed*speed-velocity.length_squared())
	if d<=0 or closing+sqrt(d)<=0.001:
		return sqrt(r2)/speed
	return r2/(closing+sqrt(d))


static func line_of_fire(s: SeaShip, m: SeaSpec.Mount, delta: Vector3, distance: float, inv: Basis) -> Vector3:
	var shell := s.main_shell() if m.type == SeaSpec.Battery.MAIN else m.shell
	var tangent := 0.0 if m.type == SeaSpec.Battery.TORPEDO else tan(shell.fall(distance))
	return inv * (delta + Vector3.UP * distance * tangent)


func lay(b: SeaBattle, s: SeaShip, instant := false, dt := SeaBattle.DT) -> void:
	var spec := s.spec
	if s.target < 0 and not s.free_aim:
		s.bearing.fill(0)
		return
	var primary := solution(b, s, false)
	var tube_point := Vector3.ZERO
	var secondary := Vector3.ZERO
	var close := spec.secondary_count > 0 and s.target >= 0 and s.pos.distance_to(b.ships[s.target].pos) < spec.secondary_range
	if close:
		secondary = solution(b, s, false, true)
	if not spec.torpedo.is_empty():
		tube_point = solution(b, s, true)
	var inv := s.pose.basis.transposed()
	for i: int in spec.mounts.size():
		var m := spec.mounts[i]
		s.bearing[i] = 0
		if s.disabled[i] > 0.0 or (m.type == SeaSpec.Battery.SECONDARY and not close):
			continue
		var tubes := m.type == SeaSpec.Battery.TORPEDO
		var main := m.type == SeaSpec.Battery.MAIN
		var dest := primary if main else (tube_point if tubes else secondary)
		var delta := dest - s.pose * m.pos
		var distance := Vector2(delta.x, delta.z).length()
		var local := line_of_fire(s,m,delta,distance,inv)
		var wanted := SeaShip.yaw_to(local)
		var rate := spec.traverse if main else 0.62
		s.train[i] = m.train(s.train[i], wanted, TAU if instant else rate * dt)
		var pitch := 0.0 if tubes else m.elevate(wanted, atan2(local.y, Vector2(local.x, local.z).length()))
		var move := move_toward(s.raise_gun[i], pitch, PI if instant else 0.19 * dt)
		s.raise_gun[i] = 0.0 if tubes else m.elevate(s.train[i], move)
		var reach := spec.reach if main else (float(spec.torpedo[3]) * 1000 if tubes else spec.secondary_range)
		var mechanical := m.train(s.train[i],wanted,TAU) if m.gyro else wanted
		s.bearing[i] = int(distance > 30 and distance <= reach and m.covers(wanted) and
			absf(angle_difference(mechanical, s.train[i])) < 0.012 and absf(pitch - s.raise_gun[i]) < 0.012)
		if dt == 0.0 or instant or not s.ready(i) or main:
			continue
		if tubes:
			if not s.manual and s.target >= 0 and distance < 6800 and not b.chart.blocked(s.pos, dest):
				_launch(b, s, i, dest)
		else:
			_shoot(b, s, i, dest)


func salvo(b: SeaBattle, s: SeaShip, one: bool, mount := -1) -> bool:
	var start := s.spec.torpedo_start if s.selected_tubes else 0
	var end := s.spec.mounts.size() if s.selected_tubes else s.spec.main_count
	var fired := false
	for i: int in range(start, end):
		if (mount >= 0 and mount != i) or not s.ready(i):
			continue
		var dest := solution(b, s, s.selected_tubes)
		if s.selected_tubes:
			_launch(b, s, i, dest)
		else:
			_shoot(b, s, i, dest)
		fired = true
		if one:
			break
	return fired


func _round(s: SeaShip, origin: Vector3) -> Round:
	var round_shot := Round.new()
	serial += 1
	round_shot.number = serial
	round_shot.shooter = s.index
	round_shot.origin = origin
	round_shot.pos = origin
	rounds.append(round_shot)
	return round_shot


func _shoot(b: SeaBattle, s: SeaShip, i: int, dest: Vector3) -> void:
	var m := s.spec.mounts[i]
	var main := m.type == SeaSpec.Battery.MAIN
	var shell := s.main_shell() if main else m.shell
	s.loads[i] = m.reload
	if main:
		s.fired_at = b.time
		s.bloom = 20.0
		s.shots += m.barrels
	var center := s.pose * m.muzzle(0, s.train[i], s.raise_gun[i])
	var dist := center.distance_to(dest)
	var spread := s.spec.dispersion(dist) / (2.0 * s.spec.sigma) if main else Vector2(0.019, 0.009) * dist
	var lateral := (dest - center).normalized().cross(Vector3.UP)
	var airborne := maxf(0.04, shell.flight(dist))
	var apex := maxf(0.05, dist * tan(shell.fall(dist)) * 0.25)
	for gun: int in m.barrels:
		var muzzle := s.pose * m.muzzle(gun, s.train[i], s.raise_gun[i])
		var r := _round(s, muzzle)
		r.shell = shell
		r.secondary = not main
		var drift := lateral * clampf(b.rng.randfn(), -2.0, 2.0) * spread.x
		drift.y = clampf(b.rng.randfn(), -2.0, 2.0) * spread.y
		r.velocity = (dest + drift - muzzle + Vector3.UP * 4.0 * apex) / airborne
		r.gravity = 8.0 * apex / (airborne * airborne)
		r.limit = airborne * 1.5 + 1.0
		r.visible = s.spotted
	var flash := center.lerp(s.pose * m.muzzle(m.barrels-1, s.train[i], s.raise_gun[i]),0.5)
	b.effect.emit([SeaBattle.Fx.GUN, s.index, flash, i, (dest - flash).normalized()])


## The chart plots these exact outgoing tracks, including the port/starboard
## offset of the bank. Old orders and the crew use the original wide fan.
static func course(s: SeaShip, m: SeaSpec.Mount, dest: Vector3, gun: int) -> Vector3:
	var bearing := SeaShip.yaw_to(dest - s.pose * m.pos)
	return Vector3.FORWARD.rotated(Vector3.UP,bearing-spread_angle(s)*(gun-(m.barrels-1)*.5))


static func spread_angle(s: SeaShip) -> float:
	return .012 if s.manual and s.narrow else .029


## Where each track crosses the range of the intercept, in metres
## to either side of the solution. Start at the actual tube mouths.
static func spread_at(s: SeaShip, bank: int, aim: Vector3) -> PackedFloat32Array:
	var m := s.spec.mounts[bank]
	var axis := (aim - s.pose*m.pos).slide(Vector3.UP).normalized()
	var right := axis.cross(Vector3.UP)
	var offsets := PackedFloat32Array()
	for j: int in m.barrels:
		var heading := course(s,m,aim,j)
		var start := s.pose*m.muzzle(j,s.train[bank],0) - aim
		var distance := -start.dot(axis) / maxf(.1,heading.dot(axis))
		offsets.append((start+heading*distance).dot(right))
	return offsets


func _launch(b: SeaBattle, s: SeaShip, i: int, dest: Vector3) -> void:
	var m := s.spec.mounts[i]
	s.loads[i] = m.reload
	var start := s.pose * m.pos
	var speed := float(s.spec.torpedo[2]) * SeaSpec.TRAVEL
	for gun: int in m.barrels:
		var dir := course(s,m,dest,gun)
		var r := _round(s, s.pose * m.muzzle(gun, s.train[i], 0))
		r.velocity = dir * speed
		# The ejected torpedo clears the side and settles at running depth.
		r.velocity.y = -(r.origin.y + 0.75) * speed / 18.0
		r.limit = float(s.spec.torpedo[3]) * 1000.0 / speed
	b.effect.emit([SeaBattle.Fx.LAUNCH, s.index, start, i])


func advance(b: SeaBattle) -> void:
	var dt := SeaBattle.DT
	for i: int in range(rounds.size() - 1, -1, -1):
		var r := rounds[i]
		r.age += dt
		var dest := r.pos + r.velocity * dt
		dest.y -= 0.5 * r.gravity * dt * dt
		r.velocity.y -= r.gravity * dt
		if not r.shell and dest.y < -0.75:
			dest.y = -0.75
			r.velocity.y = 0.0
		if _intersect(b, r, dest) or r.age >= r.limit:
			rounds.remove_at(i)
		else:
			r.pos = dest


## Compare all intersections in travel order. Endpoints use the two different
## poses of a turning target. Gun, hull and island checks share this segment.
func _intersect(b: SeaBattle, r: Round, dest: Vector3) -> bool:
	var source := b.ships[r.shooter]
	var tube := r.shell == null
	var rock := b.chart.landfall(r.pos, dest)
	var sea := r.pos.y / (r.pos.y - dest.y) if not tube and dest.y < 0.0 else INF
	var nearest := minf(sea, rock)
	var struck: SeaShip
	var hits: Array[SeaArmor.Strike]
	var local: Vector3
	var dir: Vector3
	for s: SeaShip in b.ships:
		if s.hp <= 0 or s.team == source.team:
			continue
		var dist2 := s.pos.distance_squared_to(dest)
		if not r.visible:
			var detect_range := float(source.spec.torpedo[6]) * 1000.0 if tube else 4000.0
			r.visible = dist2 < detect_range * detect_range
		if dist2 > 300 * 300 or minf(r.pos.y, dest.y) > 40.0:
			continue
		var origin := s.previous.inverse() * r.pos
		var step := s.pose.inverse() * dest - origin
		if s.spec.hull().bounds.intersects_segment(origin, origin + step) == null:
			continue
		var plates := s.spec.hull().trace(s.spec, origin, step.normalized(), s.train, (SeaArmor.HULL | SeaArmor.INSIDE) if tube else SeaArmor.EXTERIOR | SeaArmor.INSIDE)
		if not plates.is_empty() and step.length() > 0.0:
			var t := plates[0].t / step.length()
			if t < nearest and t <= 1.0:
				struck = s
				local = origin
				dir = step.normalized()
				hits = plates
				nearest = t
	if nearest > 1:
		return false
	var point := r.pos.lerp(dest, nearest)
	if struck == null or (tube and r.age < 1.0):
		b.effect.emit([SeaBattle.Fx.SPLASH if sea <= rock else SeaBattle.Fx.ROCK, source.index, point, float(source.spec.caliber) if tube else r.shell.caliber])
		return true
	var hit: SeaArmor.Impact
	if tube:
		hit = SeaArmor.Impact.new()
		hit.result = SeaArmor.TUBE
		hit.damage = int(source.spec.torpedo[4])
		hit.entry = local + dir * hits[0].t
		hit.region = hits[0].plate.title
		hit.route.append("Armed torpedo")
		hit.route.append(hit.region)
		source.torpedo_hits += 1
	else:
		hit = struck.spec.hull().resolve(struck.spec, r.shell, local, dir, hits, r.origin.distance_to(point), b.rng)
		if not r.secondary:
			source.hits += 1
		if hit.result == SeaArmor.VITAL:
			source.citadels += 1
	var damage := struck.take_hit(hit, r.shell, b.rng)
	if damage > 0.0:
		struck.last_attacker = r.shooter
		source.damage_done += damage
	var report := [b.time, source.index, struck.index, "TORP" if tube else r.shell.kind, hit.result, roundi(damage), hit.report(), r.secondary]
	record(source, report)
	record(struck, report)
	# Cosmetic contacts follow the moving hull. The report and orders stay
	# independent of the renderer, including on hosts without a view.
	var face := hits[0].plate
	var gun := face.mount if face.group == SeaArmor.GUNS else -1
	var normal := face.normal.rotated(Vector3.UP,struck.train[gun]) if gun >= 0 else face.normal
	if normal.dot(dir) > 0.0:
		normal = -normal
	var spray := dir.bounce(normal) if hit.result == SeaArmor.BOUNCE else normal
	var contact := [SeaBattle.Fx.STRIKE, struck.index, point, report, hit.entry, spray,
		0.0 if tube else r.shell.caliber, gun]
	if hit.result == SeaArmor.OVER:
		var exit := hits[-1].plate
		contact.append_array([hit.end,exit.mount if exit.group == SeaArmor.GUNS else -1])
	elif hit.result == SeaArmor.VITAL:
		contact.append(hit.end)
	b.effect.emit(contact)
	return true


static func record(s: SeaShip, report: Array) -> void:
	s.logbook.append(report)
	if s.logbook.size() > 48:
		s.logbook.pop_front()
