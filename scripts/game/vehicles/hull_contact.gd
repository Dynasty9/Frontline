class_name HullContact
extends RefCounted
## (host) A ground vehicle's hull meeting the world as it moves: the ground
## it may drive on, the walls it may only graze, what it crushes or shoves
## down, and a boat running aground. Whoever moves it (VehicleDriver, a
## player's PilotDrive) moves it through here.

const GRAZE := 0.12  # (m) how far into a wall the hull may go before it's stopped
const SCRAPE := 1.5  # (m/s) how fast it may still go, scraping along another vehicle
const WALLS := ["tall_wall", "house_wall", "concrete_wall"]  # what a light vehicle doesn't knock down

var last_block := 0  # the building it was last stopped by
var _v: Vehicle
var _squeeze_eid := 0  # (while squeeze_t lasts) the building it's let through, to get unstuck
var squeeze_t := 0.0  # (counted down by Vehicle.sim)
## Where the tick's move began, if the hull is known to touch nothing on it
## (VehicleDriver._down_the_road): settle has nothing to look for.
var clear_from := Vector3.INF
var met: Vehicle = null  # the vehicle its last move ran up against, if it did


func _init(v: Vehicle) -> void:
	_v = v


## Stuck against the building it was last stopped by: let it work through
## that one for a few seconds.
func squeeze_past() -> void:
	_squeeze_eid = last_block
	squeeze_t = 6.0


## The tick's move, as far as the ground lets it: a boat runs aground, and a
## ground vehicle scrapes along whatever it meets instead of stopping dead.
func move_by(step: Vector3, dt: float) -> void:
	var v := _v
	v.velocity = step
	var np := v.position + v.velocity * dt
	if v.world.nav == null:
		# (a pilot's own computer, moving her ahead of the host's word: it has
		# no map of what's in the way, and the host says what she runs into)
		np.y = WaterMap.LEVEL if v.is_boat() else v.world.terrain.landform.height(np)
		if Defs.in_map(np, 4.0):
			v.position = np
		return
	if v.is_boat():
		np.y = WaterMap.LEVEL
		v.boat_hull.grounded = not v.world.nav.boat_ok(np)
		if not v.boat_hull.grounded:
			v.position = np
		else:
			# aground / against the bank: it takes the way off her
			v.speed *= 0.4
			v.boat_hull.sway *= 0.4
			v.yaw_rate *= 0.5
		return
	np.y = v.world.terrain.landform.height(np)
	if v.world.nav.can_step(v.position, np, true, v.is_tracked()) or _in_blocked_cell(np):
		v.position = np
		v.grounded_at = np
	else:
		# scrape along whatever we hit instead of stopping dead
		var sx := v.position + Vector3(v.velocity.x * dt, 0, 0)
		var sz := v.position + Vector3(0, 0, v.velocity.z * dt)
		if absf(v.velocity.x) > absf(v.velocity.z) and v.world.nav.can_step(v.position, sx, true, v.is_tracked()):
			v.position = sx
		elif v.world.nav.can_step(v.position, sz, true, v.is_tracked()):
			v.position = sz
		elif v.world.nav.can_step(v.position, sx, true, v.is_tracked()):
			v.position = sx
		v.speed *= 0.6


## Standing in a cell the vehicle grid calls blocked (shoved there by a
## blast, a building put up round it, a wreck left beside it), every step
## from it is into blocked cells too, and it could never move again: it
## sat there for the rest of the battle. It may drive while it's in one,
## as long as it stays on the map, off ground too steep for it and out of
## deep water; the hull sweep
## (settle) still keeps it out of the walls themselves.
func _in_blocked_cell(np: Vector3) -> bool:
	var v := _v
	if v.world.nav.vkind_at(v.position, v.is_tracked()) != Nav.SOLID or not Defs.in_map(np, 4.0):
		return false
	# (ground too steep for it is still too steep: that's not shoved into)
	var t: TerrainMap = v.world.terrain
	if not t.vehicle_slopes.is_empty() and t.vehicle_slopes[t.idx_of(np)] > (Nav.TRACK_SLOPE if v.is_tracked() else Nav.WHEEL_SLOPE):
		return false
	var water: WaterMap = v.world.terrain.world.water
	return water == null or not water.too_deep(np)


## After a tick's move: the whole hull, not just its middle, has to fit where
## it went. The route keeps the middle of a vehicle a pad's width off every
## wall (Nav.PAD_VEH), but a lorry is three times as long as that: steering
## round a corner or nosing up to a building, the cab or the tailboard went
## through the wall, and wedged there. Only heavy tracked hulls were swept;
## now every ground vehicle is (`crush`: it flattens what it meets).
func settle(before: Vector3, before_yaw: float, crush: bool) -> void:
	_settle_among_walls(before, before_yaw, crush)
	_settle_among_vehicles(before, before_yaw)


## ... nor may it end up inside another vehicle. The driver steers round those
## he sees and keeps his distance behind them, but swinging his tail out, or
## closing up on one that stops, the hulls still met, and one drove on through
## the other. Now it slides along the other's side, or stops against it; one
## that is into another already may work its way out.
func _settle_among_vehicles(before: Vector3, before_yaw: float) -> void:
	var v := _v
	met = null
	var to := v.position
	if to == before and v.rotation.y == before_yaw:
		return
	var size := v._hull_size()
	var half := Vector2(size.x, size.z) * 0.5
	var let_by := _squeeze_eid if squeeze_t > 0.0 else 0
	v.world.note_traffic()
	var traffic := v.world.vehicle_traffic
	var hit: Array = traffic.pressed(v, before, before_yaw, to, v.rotation.y, half, GRAZE, let_by)
	if hit.is_empty():
		return
	met = hit[0]
	last_block = met.eid
	var aside: Vector3 = to + (hit[1] as Vector3)
	var tracks := v.is_tracked()
	if (v.world.nav.can_step(before, aside, true, tracks) or _in_blocked_cell(aside)) \
			and traffic.pressed(v, before, before_yaw, aside, v.rotation.y, half, GRAZE, let_by).is_empty():
		var fwd := Defs.dir_of(v.rotation.y)
		var meant := (to - before).dot(fwd)
		var kept := clampf((aside - before).dot(fwd) / meant, 0.0, 1.0) if absf(meant) > 0.0001 else 0.0
		# (its engine still pushes: taken down by that much each tick it came
		# to a stand, and never scraped by)
		v.speed = 0.0 if kept < 0.05 else signf(v.speed) * maxf(absf(v.speed) * kept, minf(absf(v.speed), SCRAPE))
		v.position = aside
		resolve(before, before_yaw, false)  # (nor aside into a wall or a wreck)
		return
	v.position = before
	v.rotation.y = before_yaw
	v.speed = 0.0
	v.yaw_rate = 0.0
	v.velocity = Vector3.ZERO


func _settle_among_walls(before: Vector3, before_yaw: float, crush: bool) -> void:
	if clear_from == before:
		clear_from = Vector3.INF
		return
	var v := _v
	var end_p := v.position
	var end_yaw := v.rotation.y
	var end_speed := v.speed
	var end_turn := v.yaw_rate
	if resolve(before, before_yaw, crush) and before != end_p and before_yaw != end_yaw:
		# Turning and moving at once, the hull caught something (the end
		# of a bridge's parapet, a wall's corner): a driver still has the
		# turn on the spot, or the straight move, whichever clears it.
		# Stopping dead for the pair of them, he never got either and
		# sat there nosed against it.
		var held_p := v.position
		var held_yaw := v.rotation.y
		v.position = before
		v.rotation.y = end_yaw
		if not resolve(before, before_yaw, crush):
			v.yaw_rate = end_turn
		else:
			v.position = end_p
			v.rotation.y = before_yaw
			if not resolve(before, before_yaw, crush):
				v.speed = end_speed
			else:
				v.position = held_p
				v.rotation.y = held_yaw


## Sweep the corners as well as the centre. A long tick, reversing or pivoting
## can all put a track into a wall before the vehicle's navigation cell
## changes. True if it was stopped (put back where it was).
func resolve(start: Vector3, start_yaw: float, crush := true) -> bool:
	var v := _v
	var size := v._hull_size()
	var half := Vector2(size.x, size.z) * 0.5
	var travel := v.position.distance_to(start)
	var turn := wrapf(v.rotation.y - start_yaw, -PI, PI)
	var steps := maxi(1, ceili((travel + absf(turn) * half.length()) / 0.5))
	var nearby := StructureSearch.touching(v.world, start, v.position, start_yaw, turn, steps, half, half.length() + travel * 0.5)
	if nearby.is_empty():
		return false
	var previous := start
	var previous_yaw := start_yaw
	var crushed: Array[Structure] = []
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var next := start.lerp(v.position, t)
		var c := Vector2(next.x, next.z)
		var heading := start_yaw + turn * t
		crushed.clear()
		for st: Structure in nearby:
			if st.gone or not Defs.obb_overlap(c, half, heading, Vector2(st.position.x, st.position.z), st.foot, st.yaw):
				continue
			var friendly := st.team == v.team and st.is_player_building()
			if st.smashable and not st.indestructible and not friendly:
				# (on wheels it doesn't roll over it: it shoves it down, as
				# _smash has it, or the route takes it round)
				if crush and st.skind != StructureKind.RUBBLE:
					crushed.append(st)
				continue
			if squeeze_t > 0.0 and st.eid == _squeeze_eid:
				continue
			for part: Variant in st.nav_parts():
				# (a hull grazing a wall isn't stopped by it: only one that
				# would go a hand's breadth into it)
				if part.v != Nav.SOLID or Defs.obb_depth(c, half, heading, part.c, part.h, part.yaw) <= GRAZE:
					continue
				if crush and not st.indestructible and not friendly and st.skind in [StructureKind.BARRACKS, StructureKind.FACTORY, StructureKind.RESEARCH, StructureKind.MEDIC_TENT, StructureKind.DOCK]:
					crushed.append(st)
					break
				# A vehicle already into a solid (put down there, swung into it
				# turning, a building gone up round it) may work its way out,
				# or along it, so long as it gets no further in. (Moving its
				# middle away from the solid's was all it was allowed, and a
				# lorry with its tailboard in the corner of the FOB it had
				# come to, its road running past the FOB, could do neither:
				# it sat there.)
				var old := Vector2(previous.x, previous.z)
				var was := Defs.obb_depth(old, half, previous_yaw, part.c, part.h, part.yaw)
				if was > GRAZE and Defs.obb_depth(c, half, heading, part.c, part.h, part.yaw) <= was + 0.001:
					continue
				last_block = st.eid
				v.position = previous
				v.rotation.y = previous_yaw
				v.speed = 0.0
				v.yaw_rate = 0.0
				v.velocity = Vector3.ZERO
				return true
		for st in crushed:
			if st.smashable:
				st.smash(v)
			else:
				st.take_damage(st.hp, v)
			v.world.stat("smash")
		previous = next
		previous_yaw = heading
	return false


## (each few ticks on the move) Walls, fences and the like it's driving into
## go down; a pickup that rams one takes a knock for it.
func smash() -> void:
	var v := _v
	if v.speed < 0.5 and v.weight() < 2:
		return
	var hs := v._hull_size()
	var half := Vector2(hs.x * 0.5, hs.z * 0.5 + 0.3)
	var c := Vector2(v.position.x, v.position.z)
	for st in StructureSearch.touching(v.world, v.position, v.position, v.rotation.y, 0.0, 1, half, 5.0):
		if st.gone or not st.smashable:
			continue
		if st.team == v.team and st.is_player_building():
			continue
		if Defs.obb_overlap(c, half, v.rotation.y, Vector2(st.position.x, st.position.z), st.foot, st.yaw):
			if v.is_light() and st.skind in WALLS:
				continue
			st.smash(v)
			v.world.stat("smash")
			if v.is_light() and int(v.vdef.armor) == 0:
				v.take_damage(15.0, null)  # a pickup doesn't ram walls for free
