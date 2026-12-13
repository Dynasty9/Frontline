class_name SeaBattle
extends RefCounted
## No economy or land objectives at sea. The host advances the clock in
## identical steps whether played live, headless or from a list of orders.

signal effect(event: Array)

enum Cmd { TAKE, CREW, THROTTLE, RUDDER, TARGET, AIM, CORRECT, FIRE, ONE, AUTO, AMMO, TUBES,
	CONTROL, REPAIR, SMOKE, MOVE, APPEND, HOLD, PATROL, WITHDRAW, LEAVE, SPREAD, POINT }
enum Fx { GUN, SPLASH, ROCK, STRIKE, LAUNCH, SINK }
const DT := 1.0 / 30.0
const TIME_LIMIT := 900
const SCORE_LIMIT := 1000
const POINTS := 3
const ONGOING := -1
const DRAW := 2
const SCREEN := 480.0
const PRESETS := {
	"DE": ["bismarck", "prinz_eugen", "z_23"],
	"UK": ["prince_of_wales", "belfast", "cossack"],
	"US": ["wisconsin", "baltimore", "laffey"],
	"JP": ["yamato", "atago", "fuyutsuki"],
	"FR": ["richelieu", "algerie", "le_fantasque"],
	"IT": ["vittorio_veneto", "zara", "aviere"],
	"SU": ["oktyabrskaya_revolutsiya", "molotov", "gnevny"],
	"CA": ["king_george_v", "uganda", "haida"],
	"NL": ["prince_of_wales", "de_ruyter", "jervis"]
}
const DUELS := {"hood": "bismarck", "bismarck": "prince_of_wales", "prince_of_wales": "bismarck", "warspite": "giulio_cesare",
	"giulio_cesare": "warspite", "duke_of_york": "scharnhorst", "scharnhorst": "duke_of_york"}

var ships: Array[SeaShip] = []
var chart: SeaChart
var guns := SeaGuns.new()
var tick := 0
var time := 0.0
var winner := ONGOING
var reason := ""
var score := PackedInt32Array([0, 0])
var zone_owner := PackedInt32Array([-1, -1, -1])
var progress := PackedFloat32Array([0, 0, 0])
var contested := PackedByteArray([0, 0, 0])
var screens: Array[Vector4] = [] # X, Z, expiry, team
var fleet: bool
var rng := RandomNumberGenerator.new()


## Pair the same role and nearest individual tier.
static func opponent(id: String) -> String:
	if DUELS.has(id):
		return DUELS[id]
	if id == SeaRegister.HERITAGE:
		return "bretagne"
	var s := SeaSpec.of(id)
	var other := ""
	var best := INF
	var preferred: String = {"DE":"UK", "US":"JP", "UK":"DE", "JP":"US", "FR":"IT", "IT":"FR", "SU":"DE", "NL":"JP","CA":"DE","NZ":"JP","AU":"JP","PL":"DE"}.get(s.navy, "UK")
	for key: String in SeaRegister.SHIPS:
		var rival := SeaSpec.of(key)
		if rival.navy == s.navy or rival.category() != s.category() or SeaRegister.SPECIAL.has(key):
			continue
		var weight := absf(rival.tier - s.tier) + absf(rival.hp - s.hp) / s.hp
		if preferred != rival.navy:
			weight += 1.3
		if weight < best:
			best = weight
			other = key
	return other


## The preset wins ties. A historical fleet keeps its operating navy even
## when that navy has no hull at the flagship's tier.
static func division(id: String, escorts: bool, picks: Array = []) -> Array[String]:
	var group: Array[String] = [id]
	if escorts and id != SeaRegister.HERITAGE:
		var lead := SeaSpec.of(id)
		for key: String in PRESETS.get(lead.navy, PRESETS.UK):
			var preset := SeaSpec.of(key)
			if preset.category() == lead.category():
				continue
			var nearest := preset
			for hull: String in SeaRegister.SHIPS:
				var alt := SeaSpec.of(hull)
				if alt.category() != preset.category() or alt.navy != preset.navy:
					continue
				if group.size() <= picks.size() and hull == picks[group.size()-1]:
					nearest = alt
					break
				if not SeaRegister.SPECIAL.has(hull) and absi(alt.tier - lead.tier) < absi(nearest.tier - lead.tier):
					nearest = alt
			group.append(nearest.id)
	return group


func _init(flagship: String, rival: String, escorts: bool, map_seed: int, picks: Array = []) -> void:
	var a := SeaSpec.of(flagship)
	var b := SeaSpec.of(rival if SeaRegister.SHIPS.has(rival) else opponent(a.id))
	fleet = escorts and a.id != SeaRegister.HERITAGE and b.id != SeaRegister.HERITAGE
	chart = SeaChart.new(map_seed, fleet)
	rng.seed = map_seed
	for team: int in 2:
		for key: String in division(a.id if team == 0 else b.id, fleet, picks.slice(2*team, 2*team+2)):
			var origin := Vector3(0, 0, minf(4850, minf(a.reach, b.reach) * 0.38))
			var angle := 0.75
			var role := SeaSpec.of(key).category()
			if fleet:
				origin.z = 6890.0
				if role == SeaRegister.CA:
					origin = Vector3(-4360, 0, 5580)
					angle = 0.32
				elif role == SeaRegister.DD:
					origin = Vector3(4750, 0, 4340)
					angle = -0.16
			elif role == SeaRegister.DD:
				origin.z = minf(origin.z, 3170)
			var ship := SeaShip.new(key, ships.size(), team, origin if team == 0 else -origin, angle + team * PI)
			ships.append(ship)
	update_contacts()
	for ship: SeaShip in ships:
		_acquire(ship)
		guns.lay(self, ship, true)


func visible_to(ship: SeaShip, side: int) -> bool:
	return side < 0 or ship.team == side or ship.spotted or ship.hp <= 0 or winner != ONGOING


func owns(peer: int) -> int:
	for ship: SeaShip in ships:
		if ship.owner == peer and ship.hp > 0.0:
			return ship.index
	return -1


## Only the host resolves the sending peer's side. Validate every command,
## including bounds and ownership, here so playback follows the same path.
func issue(peer: int, team: int, index: int, op: int, arg := Vector3.ZERO) -> bool:
	if peer < 1 or team < 0 or index < 0 or index >= ships.size() or winner != ONGOING:
		return false
	var s := ships[index]
	if team != s.team or (s.owner != 0 and s.owner != peer) or not arg.is_finite() or arg.length() > chart.half * 2:
		return false
	if op == Cmd.LEAVE:
		s.manual = false
		s.owner = 0
		s.free_aim = false
		s.point_lock = false
		return true
	if s.hp <= 0.0:
		return false
	var n := int(arg.x)
	match op:
		Cmd.TAKE:
			for ally: SeaShip in ships:
				if ally.owner == peer and ally != s:
					ally.owner = 0
					ally.manual = false
					ally.free_aim = false
					ally.point_lock = false
			s.owner = peer
			s.manual = true
			s.rudder_goal = 0.0
		Cmd.CREW:
			s.manual = false
			s.free_aim = false
			s.point_lock = false
		Cmd.TARGET:
			if n < 0 or n >= ships.size() or ships[n].team == team or not ships[n].spotted or ships[n].hp <= 0:
				return false
			s.target = n
			s.locked = true
			s.free_aim = false
			s.point_lock = false
			s.correction = Vector3.ZERO
		Cmd.MOVE, Cmd.APPEND:
			if not chart.clear_keel(arg, arg, s.spec.beam, s.spec.draft):
				return false
			var dest := Vector3(arg.x, 0, arg.z)
			if op == Cmd.APPEND and s.orders == SeaShip.Orders.COURSE and s.course.size() < 8:
				s.course.append(dest)
			else:
				s.waypoint = dest
				s.course.clear()
			s.orders = SeaShip.Orders.COURSE
			s.manual = false
		Cmd.HOLD, Cmd.PATROL, Cmd.WITHDRAW:
			s.orders = SeaShip.Orders.HOLD if op == Cmd.HOLD else (SeaShip.Orders.WITHDRAW if op == Cmd.WITHDRAW else SeaShip.Orders.PATROL)
			s.waypoint = s.pos + Vector3(0, 0, 4200.0 if team == 0 else -4200.0)
			s.course.clear()
			s.manual = false
		Cmd.CONTROL:
			return s.damage_control()
		Cmd.REPAIR:
			return s.repair()
		Cmd.SMOKE:
			return _smoke(s)
		_:
			if not s.manual or s.owner != peer:
				return false
			match op:
				Cmd.THROTTLE: s.throttle = clampi(n, -1, 4)
				Cmd.RUDDER: s.rudder_goal = clampf(arg.x, -1.0, 1.0)
				Cmd.AMMO:
					if n < 0 or n >= s.spec.shells.size():
						return false
					s.ammo = n
					s.selected_tubes = false
				Cmd.TUBES:
					if s.spec.torpedo.is_empty():
						return false
					s.selected_tubes = not s.selected_tubes
				Cmd.SPREAD:
					if s.spec.torpedo.is_empty() or int(s.spec.torpedo[0]) < 2:
						return false
					s.narrow = not s.narrow
					s.selected_tubes = true
				Cmd.AUTO: s.auto_fire = not s.auto_fire
				Cmd.AIM:
					s.point_lock = false
					s.free_aim = true
					s.aim = Vector3(arg.x, clampf(arg.y, 0.0, 42.0), arg.z)
				Cmd.CORRECT:
					s.free_aim = false
					s.point_lock = false
					s.correction = arg.clamp(Vector3(-300,-15,0), Vector3(300,32,0))
				Cmd.POINT:
					if not s.locked or s.target < 0 or not ships[s.target].spotted or ships[s.target].hp <= 0:
						return false
					var spec := ships[s.target].spec
					if absf(arg.z) > 0.6*spec.length or absf(arg.x) > spec.beam or arg.y < -spec.draft or arg.y > 65:
						return false
					s.point_lock = true
					s.free_aim = false
					s.aim = arg
					s.correction = Vector3.ZERO
				Cmd.FIRE, Cmd.ONE:
					if arg.y > 0 and (s.target+1 != arg.y or ships[s.target].hp <= 0):
						return false
					if n < 0 or (n != 0 and op != Cmd.ONE):
						return false
					# A target or ammunition switch can arrive in the same tick.
					guns.lay(self, s, false, 0.0)
					return guns.salvo(self, s, op == Cmd.ONE, n-1)
				_: return false
	return true


func step() -> void:
	if winner != ONGOING:
		return
	tick += 1
	time = tick * DT
	if tick % 6 == 1:
		update_contacts()
	for ship: SeaShip in ships:
		if ship.hp <= 0:
			continue
		var loss := ship.sustain(DT)
		if ship.last_attacker >= 0:
			ships[ship.last_attacker].damage_done += loss
		if tick % 9 == ship.index:
			_acquire(ship)
			if not ship.manual:
				_captain(ship)
		ship.steer(DT, chart, time)
	_collisions()
	for ship: SeaShip in ships:
		if ship.hp > 0:
			guns.lay(self, ship)
			var gunner := ship.auto_fire if ship.manual else _open_fire(ship)
			if gunner and (ship.target >= 0 or ship.free_aim):
				guns.salvo(self, ship, false)
	guns.advance(self)
	adjudicate()


func update_contacts() -> void:
	for i: int in range(screens.size() - 1, -1, -1):
		if screens[i].z < time:
			screens.remove_at(i)
	for s: SeaShip in ships:
		s.spotted = false
		if s.hp <= 0:
			continue
		var range_m := maxf(s.spec.detect, s.spec.reach if s.bloom > 0 else 0.0)
		for lookout: SeaShip in ships:
			if lookout.team == s.team or lookout.hp <= 0:
				continue
			var d := lookout.pos.distance_to(s.pos)
			if d <= 2000 or (d <= range_m and not chart.blocked(lookout.pos, s.pos) and not _screened(s, lookout)):
				s.spotted = true
				break
	# Contact is shared, but an unseen enemy cannot remain a live fire solution.
	for s: SeaShip in ships:
		if s.target >= 0 and not ships[s.target].spotted:
			s.target = -1
			s.locked = false
			s.point_lock = false


func _screened(s: SeaShip, lookout: SeaShip) -> bool:
	for screen: Vector4 in screens:
		var center := Vector3(screen.x, 0, screen.y)
		var point := Geometry3D.get_closest_point_to_segment(center, lookout.pos, s.pos)
		if point.distance_to(center) < SCREEN:
			return s.bloom <= 0 or lookout.pos.distance_to(s.pos) > s.spec.detect * 0.62
	return false


func _smoke(s: SeaShip) -> bool:
	if s.spec.role != SeaRegister.DD or s.smoke_cd > 0.0 or s.smoke_left <= 0:
		return false
	s.smoke_cd = 110.0
	s.smoke_left -= 1
	for i: int in 3:
		var p := s.pos + s.heading_vector() * SCREEN * float(i - 1)
		screens.append(Vector4(p.x, p.z, time + 54.0, s.team))
	return true


## An unspotted destroyer screens and sends torpedoes. Opening fire
## early gives the other fleet the first shot at its most fragile ship.
func _open_fire(s: SeaShip) -> bool:
	return not fleet or (time > 5.0 and (s.spotted or s.spec.role != SeaRegister.DD or s.locked or time > 600.0))


func _acquire(s: SeaShip) -> void:
	if s.target >= 0 and s.locked and ships[s.target].spotted and ships[s.target].hp > 0:
		return
	var best := INF
	var index := -1
	for e: SeaShip in ships:
		if e.team == s.team or not e.spotted or e.hp <= 0:
			continue
		var d := s.pos.distance_to(e.pos)
		if chart.blocked(s.pos, e.pos):
			d += 14000
		if e.index == s.target:
			d *= 0.8
		if d < best:
			index = e.index
			best = d
	if s.target != index:
		s.correction = Vector3.ZERO
		s.point_lock = false
	s.target = index


func _captain(s: SeaShip) -> void:
	var enemy := ships[s.target] if s.target >= 0 else null
	if s.total_fire() > 0 or s.floods[0] + s.floods[1] > 0 or s.steering > 0 or s.engine > 0:
		s.damage_control()
	if s.recoverable > s.spec.hp * 0.11 or s.hp < s.spec.hp * 0.27:
		s.repair()
	if s.hp < s.spec.hp * 0.46 and s.spotted:
		_smoke(s)
	s.free_aim = false
	s.point_lock = false
	s.selected_tubes = false
	s.correction = Vector3.ZERO
	if enemy != null:
		var sideways := absf((s.pos - enemy.pos).normalized().dot(enemy.heading_vector()))
		var prefer_he := enemy.spec.role == SeaRegister.DD or (sideways > 0.75 and not s.spec.shells[0].overmatches(enemy.spec.ends))
		prefer_he = prefer_he or s.spec.shells[0].penetration(s.pos.distance_to(enemy.pos)) < enemy.spec.belt
		s.ammo = 0
		if prefer_he and s.spec.shells.size() > 1 and s.spec.shells[0].kind == SeaSpec.AP:
			s.ammo = 1
	if s.backing > 0:
		s.throttle = -1
		s.rudder_goal = 0.35 if s.index % 2 == 0 else -0.35
		return
	var goal := s.waypoint
	s.throttle = 4
	match s.orders:
		SeaShip.Orders.HOLD:
			s.throttle = 0
			s.rudder_goal = 0.0
			return
		SeaShip.Orders.COURSE, SeaShip.Orders.WITHDRAW:
			if s.pos.distance_to(goal) < s.spec.radius * 0.6:
				if s.course.is_empty():
					s.orders = SeaShip.Orders.HOLD
				else:
					s.waypoint = s.course[0]
					s.course.remove_at(0)
			elif s.course.is_empty() and s.pos.distance_to(goal) < s.spec.radius * 1.7:
				s.throttle = 2
		SeaShip.Orders.PATROL:
			goal = _patrol(s, enemy)
	goal = chart.route(s.pos, goal, s.spec.radius)
	var direction := (goal - s.pos).normalized()
	for other: SeaShip in ships:
		if other == s or other.hp <= 0 or not visible_to(other, s.team):
			continue
		var offset := other.pos - s.pos
		var reach := s.spec.radius * 1.8
		if offset.length() < reach and offset.dot(s.heading_vector()) > 0:
			direction -= offset.normalized() * (1.3 - offset.length() / reach)
			direction += s.heading_vector().cross(Vector3.UP) * 0.35
	direction = _clear_shore(s, direction)
	var error := angle_difference(s.yaw, SeaShip.yaw_to(direction))
	# Start unwinding before the bow gets there. Big ships take seconds
	# to put the rudder amidships.
	var coast := s.rudder * absf(s.rudder) * s.spec.shift * 0.5 * s.knots * SeaSpec.TRAVEL / s.spec.radius
	s.rudder_goal = clampf((error - coast) * 2.5, -1, 1)


## A new target can put the route tangent across the bow. Inside the turning
## circle keep the island on the same beam until we can safely change sides.
func _clear_shore(s: SeaShip, direction: Vector3) -> Vector3:
	var forward := s.heading_vector()
	for island: SeaChart.Island in chart.islands:
		var out := s.pos - island.center
		var room := (out.length() - island.radius) / s.spec.radius
		if room > 1.65:
			continue
		out = out.normalized()
		if forward.dot(out) > 0.4 or (room > 0.65 and forward.dot(out) > -0.42):
			continue
		var tangent := out.cross(Vector3.UP)
		if tangent.dot(forward) < 0.0:
			tangent = -tangent
		if forward.dot(out) < -0.42:
			s.throttle = mini(s.throttle, 2)
		if direction.dot(out) < 0.3 or direction.dot(tangent) < 0:
			return tangent + out * clampf(0.72 - room, 0.05, 0.78)
	return direction


func _patrol(s: SeaShip, enemy: SeaShip) -> Vector3:
	# Destroyers scout and secure the zones. Heavy ships support from
	# outside the torpedo lanes before closing on a depleted fleet.
	var guard_range := 13500.0 if s.spec.role == SeaRegister.BB else 10700.0
	var covering := enemy != null and s.spec.role != SeaRegister.DD and time < 590 and s.pos.distance_to(enemy.pos) < guard_range
	if fleet and not covering:
		var own_zone := -1
		var best := INF
		for i: int in chart.zones.size():
			if zone_owner[i] == s.team and not contested[i]:
				continue
			var cost := s.pos.distance_to(chart.zones[i])
			if cost < best:
				best = cost
				own_zone = i
		if own_zone >= 0:
			var zone := chart.zones[own_zone]
			if best > SeaChart.ZONE_RADIUS * 1.15:
				return zone
			s.throttle = 2
			var outward := (s.pos - zone).normalized()
			var tangent := outward.cross(Vector3.UP)
			if tangent.dot(s.heading_vector()) < 0.0:
				tangent = -tangent
			return zone + (tangent + 0.64 * outward) * s.spec.radius
	if enemy == null:
		return Vector3.ZERO
	var distance := s.pos.distance_to(enemy.pos)
	var ideal := minf(s.spec.reach * 0.81, guard_range if covering and fleet else (6800.0 if s.spec.role == SeaRegister.BB else 4800.0))
	var closing := clampf((distance - ideal) / ideal, -0.8, 0.85)
	var dir := (enemy.pos - s.pos).normalized()
	var side := 1.0 if s.heading_vector().dot(dir.cross(Vector3.UP)) > 0 else -1.0
	if distance < ideal:
		s.throttle = 3
	# Zigzag and present an angled belt between salvos. Returning to a
	# crossing course unblocks the rear battery for another broadside.
	var weave := 0.55 * sin(time * 0.076 + 1.8 * s.index) if covering and fleet else 0.0
	return s.pos + dir.rotated(Vector3.UP, -side * (1.51 - closing * 1.8 + weave)) * 5500.0


func _collisions() -> void:
	for a: SeaShip in ships:
		if a.hp <= 0:
			continue
		for i: int in range(a.index + 1, ships.size()):
			var b := ships[i]
			if b.hp <= 0 or a.pos.distance_squared_to(b.pos) > 310.0 * 310.0:
				continue
			var da := a.heading_vector() * (a.spec.length - a.spec.beam) * 0.5
			var db := b.heading_vector() * (b.spec.length - b.spec.beam) * 0.5
			var pair := Geometry3D.get_closest_points_between_segments(a.pos + da, a.pos - da, b.pos + db, b.pos - db)
			var gap := (a.spec.beam + b.spec.beam) * 0.46 - pair[0].distance_to(pair[1])
			if gap <= 0:
				continue
			var normal := (pair[0] - pair[1]).normalized()
			if normal.length_squared() < 0.1:
				normal = (a.pos - b.pos).normalized()
			var impact := maxf(0, (b.velocity - a.velocity).dot(normal))
			if a.team != b.team and impact > 9:
				var damage := minf(b.spec.hp, a.spec.hp) * minf(1.0, impact / 65.0)
				for s: SeaShip in [a, b]:
					var attacker := b if s == a else a
					var loss := minf(damage, s.hp)
					s.hp -= loss
					attacker.damage_done += loss
					s.last_attacker = attacker.index
			for ship: SeaShip in [a, b]:
				ship.pos += normal * gap * (0.52 if ship == a else -0.52)
				ship.knots *= 0.45
				ship.update_pose(time)


func adjudicate() -> void:
	var alive := [0, 0]
	for ship: SeaShip in ships:
		if ship.hp > 0:
			alive[ship.team] += 1
		elif ship.sunk_at < 0:
			ship.sunk_at = time
			effect.emit([Fx.SINK, ship.index, ship.pos])
			if ship.last_attacker >= 0:
				ships[ship.last_attacker].kills += 1
			score[1 - ship.team] += 100
	if alive[0] == 0 or alive[1] == 0:
		winner = DRAW if alive[0] == alive[1] else (0 if alive[0] else 1)
		reason = "Fleet destroyed"
		return
	for i: int in chart.zones.size():
		var present := 0
		for ship: SeaShip in ships:
			if ship.hp > 0 and ship.pos.distance_squared_to(chart.zones[i]) < SeaChart.ZONE_RADIUS * SeaChart.ZONE_RADIUS:
				present |= 1 << ship.team
		contested[i] = int(present == 3)
		if present in [1, 2]:
			var to := 1.0 if present == 1 else -1.0
			progress[i] = move_toward(progress[i], to, DT / 26.0)
			if progress[i] == to:
				zone_owner[i] = present - 1
			elif progress[i] * to >= 0.0:
				zone_owner[i] = -1
		if tick % 150 == 0 and zone_owner[i] >= 0 and not contested[i]:
			score[zone_owner[i]] += POINTS
	if time >= TIME_LIMIT or maxi(score[0], score[1]) >= SCORE_LIMIT:
		winner = DRAW if score[0] == score[1] else (0 if score[0] > score[1] else 1)
		reason = "Time limit" if time >= TIME_LIMIT else "Sea control"
