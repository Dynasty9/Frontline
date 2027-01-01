class_name Vantage
extends RefCounted
## High places a man can climb and fight from: the roof of the parish
## church's tower behind its battlements, the gallery of a town's clock tower
## under its little roof, the catwalk round a water tower's tank, the deck
## of a radar mast, and the flat roof of a house with a ladder up its back
## wall ("roof_ladder": the ladder, standing where the roof stands and sized
## as it is). Whoever gets up first holds it, whichever side built it:
## a man up there sees and shoots over the hedges, walls and roofs that hide
## the ground from a man on it (his eyes are where he stands; Vision and the
## sight lines take them from there), and sees further the higher he is.
##
## A man goes up as a crewman goes to his gun (Soldier "man", with `mounted`
## the tower): to the foot of the stairs or the ladder, up it (stairs inside
## the stone, out of sight; a ladder up the steelwork, in plain view), and
## out to a place of his own at the parapet facing out. He comes down when
## he's given somewhere else to be. If the tower comes down under him, he
## comes down with it.
##
## The places are the structure's, one man each (Structure.perched, on the
## host); a side can't climb into a tower the other side's men already hold.

const KINDS: Array[String] = ["church", "clocktower", "water_tower", "radar", "roof_ladder"]

## How fast a man gets up (and down) stairs or a ladder with his kit, m/s.
const CLIMB_RATE := 1.4
## How far a man sees from up there: a man on the ground sees Soldier.SIGHT;
## every metre of height adds SIGHT_PER_M of view over what hid it, to SIGHT_MOST.
const SIGHT_PER_M := 3.6
const SIGHT_MOST := 130.0

## The clock tower: its shaft (square, to the gallery floor), the gallery's
## parapet and the posts at its corners, the roof over them.
const CLOCK_W := 3.6
const CLOCK_GALLERY := 16.3
const CLOCK_PARAPET := 0.95
const CLOCK_EAVES := 18.8
## The water tower's catwalk round the foot of its tank (BuildingLandmarks).
const WATER_CATWALK := 9.45
const WATER_TANK_R := 2.3
## The radar mast: its deck, the deck's half width, the legs' half spread at
## the ground and at the deck, and the shelter on the deck under the antenna.
const RADAR_DECK := 12.5
const RADAR_HALF := 1.95
const RADAR_FOOT := 2.4
const RADAR_HEAD := 1.55
const RADAR_HUT := Vector3(1.5, 1.6, 1.5)


static func is_vantage(e: Variant) -> bool:
	return e is Structure and (e as Structure).skind in KINDS and not (e as Structure).gone


## How high the floor up there is over the structure's foot.
static func floor_h(st: Structure) -> float:
	match st.skind:
		StructureKind.CHURCH:
			return st.size.y + 0.3  # (the cornice's top: the leads behind the battlements)
		StructureKind.CLOCKTOWER:
			return CLOCK_GALLERY
		StructureKind.WATER_TOWER:
			return WATER_CATWALK
		StructureKind.RADAR:
			return RADAR_DECK
		StructureKind.ROOF_LADDER:
			return st.size.y + 0.2  # (the deck's top, inside the parapet)
	return 0.0


## How many men it holds up there: one at the middle of each face.
static func spot_count(_st: Structure) -> int:
	return 4


## Place `i` up there, in the structure's own frame: [where his feet are,
## the way he faces (out over the parapet)].
static func spot_local(st: Structure, i: int) -> Array:
	var a := i * PI * 0.5
	var out := Vector3(sin(a), 0, cos(a))
	if st.skind == StructureKind.ROOF_LADDER:
		# a man at the middle of each side of the roof, inside the parapet
		var rx := maxf(0.4, st.size.x * 0.5 - 0.6)
		var rz := maxf(0.4, st.size.z * 0.5 - 0.6)
		return [Vector3(out.x * rx, floor_h(st), out.z * rz), out]
	var r := 0.0
	match st.skind:
		StructureKind.CHURCH:
			# between the spire's foot and the battlements (the spire's
			# octagon is narrowest square to the faces)
			r = st.size.x * 0.5 - 0.42
		StructureKind.CLOCKTOWER:
			r = CLOCK_W * 0.5 - 0.45
		StructureKind.WATER_TOWER:
			r = WATER_TANK_R + 0.36
		StructureKind.RADAR:
			r = RADAR_HALF - 0.35
	return [out * r + Vector3(0, floor_h(st), 0), out]


## Place `i` in the world.
static func spot(st: Structure, i: int) -> Vector3:
	return st.position + Basis(Vector3.UP, st.yaw) * (spot_local(st, i)[0] as Vector3)


## The way a man at place `i` faces, in the world.
static func facing(st: Structure, i: int) -> Vector3:
	return Basis(Vector3.UP, st.yaw) * (spot_local(st, i)[1] as Vector3)


## Does he climb a ladder in the open (true), or stairs inside the stone?
static func ladder(st: Structure) -> bool:
	return st.skind in [StructureKind.WATER_TOWER, StructureKind.RADAR, StructureKind.ROOF_LADDER]


## Where the climb starts, in the structure's frame: the foot of the tower's
## stairs (the church's: in the porch under it; the clock tower's: at its
## door), or of the ladder.
static func _foot_local(st: Structure) -> Vector3:
	match st.skind:
		StructureKind.CLOCKTOWER:
			return Vector3(0, 0, -(CLOCK_W * 0.5 + 0.7))
		StructureKind.WATER_TOWER:
			return Vector3(BuildingLandmarks.WATER_FOOT + 0.45, 0, 0.2)
		StructureKind.RADAR:
			return Vector3(0, 0, -(RADAR_FOOT + 0.55))
		StructureKind.ROOF_LADDER:
			return Vector3(roof_ladder_x(st), 0, st.size.z * 0.5 + 0.7)
	return Vector3.ZERO


## The water tower's ladder up its +x leg and the radar mast's up its -z face:
## [the middle of its foot, of its head, how many rungs between].
const WATER_LADDER := [Vector3(2.7, 0.6, 0.2), Vector3(2.6, 9.4, 0.2), 28]
const RADAR_LADDER := [Vector3(0, 0.3, -(RADAR_FOOT + 0.12)), Vector3(0, RADAR_DECK + 0.05, -(RADAR_HEAD + 0.12)), 38]
## The roof ladder's rungs: how far apart, and how far off the wall (m).
const ROOF_RUNG := 0.3
const ROOF_LADDER_OFF := 0.38


## The rungs of its ladder, in the world: [the lowest one's middle, its x along
## the rung to the right of a man facing it and its z out towards him; from
## each to the next one up; how many]. Empty: it has stairs.
static func rungs(st: Structure) -> Array:
	var lowest := Vector3.ZERO
	var step := Vector3(0, ROOF_RUNG, 0)
	var count := 0
	var out := Vector3.BACK
	match st.skind:
		StructureKind.WATER_TOWER, StructureKind.RADAR:
			var l: Array = WATER_LADDER if st.skind == StructureKind.WATER_TOWER else RADAR_LADDER
			count = l[2]
			step = ((l[1] as Vector3) - (l[0] as Vector3)) / count
			lowest = l[0] + step * 0.5
			out = Vector3.RIGHT if st.skind == StructureKind.WATER_TOWER else Vector3.FORWARD
		StructureKind.ROOF_LADDER:
			lowest = Vector3(roof_ladder_x(st), ROOF_RUNG, st.size.z * 0.5 + ROOF_LADDER_OFF)
			count = int((floor_h(st) + 0.75 + 0.35) / ROOF_RUNG)
		_:
			return []
	var b := Basis(Vector3.UP, st.yaw)
	return [Transform3D(b * Basis(Vector3.UP.cross(out), Vector3.UP, out), st.position + b * lowest), b * step, count]


## Where a man stands to start up it (and comes out at the bottom), on the ground.
static func foot(st: Structure) -> Vector3:
	var p := st.position + Basis(Vector3.UP, st.yaw) * _foot_local(st)
	if st.world != null:
		p.y = st.world.ground_y(p)
	return p


## Coming down goes this much quicker than going up (sliding the rails,
## taking the stairs two at a time).
const DOWN_FASTER := 2.0


## How long the climb takes, s.
static func climb_time(st: Structure) -> float:
	return floor_h(st) / CLIMB_RATE + 1.0


## Where he is `t` (0 to 1) of the way up, in the world, and the way he faces
## on the stairs or the ladder.
static func climb_point(st: Structure, t: float, i: int) -> Vector3:
	var b := Basis(Vector3.UP, st.yaw)
	var h := floor_h(st)
	var f := _foot_local(st)
	var top: Vector3 = spot_local(st, i)[0]
	var at := Vector3.ZERO
	match st.skind:
		StructureKind.WATER_TOWER, StructureKind.RADAR, StructureKind.ROOF_LADDER:
			# up the ladder, leaning in with the legs, then along the catwalk,
			# across the deck or over the parapet to his place
			var head := Vector3(f.x, h, f.z)
			if st.skind == StructureKind.WATER_TOWER:
				head = Vector3(BuildingLandmarks.WATER_HEAD + 1.25, h, 0.2)
			elif st.skind == StructureKind.RADAR:
				head = Vector3(0, h, -(RADAR_HEAD + 0.55))
			var up := 0.88
			if t < up:
				var k := t / up
				at = Vector3(lerpf(f.x, head.x, k), h * k, lerpf(f.z, head.z, k))
			else:
				at = head.lerp(top, (t - up) / (1.0 - up))
		_:
			# in at the door, up the stairs inside, out onto the leads
			var into := 0.08
			if t < into:
				at = f.lerp(Vector3.ZERO, t / into)
			elif t < 0.94:
				at = Vector3(0, h * (t - into) / (0.94 - into), 0)
			else:
				at = Vector3(0, h, 0).lerp(top, (t - 0.94) / 0.06)
	return st.position + b * at


## Where along a house's back wall its roof ladder stands (clear of the
## scupper and downpipe a flat roof drains by: BuildingRoofs.flat).
static func roof_ladder_x(st: Structure) -> float:
	return st.size.x * 0.3


## Does a flat roof get a ladder up its back wall? About half of those over a
## house of any height do, picked from where it stands (the map's random
## numbers stay as they were).
static func roof_gets_ladder(pos: Vector3, eaves: float, w: float, d: float) -> bool:
	return eaves >= 2.9 and w >= 5.0 and d >= 4.0 and posmod(int(absf(pos.x) * 5.7 + absf(pos.z) * 11.3), 10) < 5


## How far a man sees from `height` metres up.
static func sight(height: float) -> float:
	return clampf(Soldier.SIGHT + height * SIGHT_PER_M, Soldier.SIGHT, SIGHT_MOST)


## How far a man up there sees.
static func sight_from(st: Structure) -> float:
	return sight(floor_h(st))


## The side whose men are up there (or on their way), -1 if nobody's.
static func held_by(st: Structure) -> int:
	for s: Variant in st.perched:
		if _holds(st, s):
			return (s as Soldier).team
	return -1


static func _holds(st: Structure, s: Variant) -> bool:
	return s is Soldier and is_instance_valid(s) and not (s as Soldier).gone and (s as Soldier).life == Soldier.Life.ALIVE \
		and (s as Soldier).mounted == st


## A free place up there for a man of `team`, -1 if there's none (all taken,
## or the other side holds it).
static func free_spot(st: Structure, team: int) -> int:
	if not is_vantage(st):
		return -1
	if st.perched.size() != spot_count(st):
		st.perched.resize(spot_count(st))
	var holder := held_by(st)
	if holder >= 0 and holder != team:
		return -1
	for i in st.perched.size():
		if not _holds(st, st.perched[i]):
			return i
	return -1


## How many places are free for `team`.
static func room(st: Structure, team: int) -> int:
	if free_spot(st, team) < 0:
		return 0
	var n := 0
	for i in st.perched.size():
		if not _holds(st, st.perched[i]):
			n += 1
	return n


## `s` takes place `i` (free_spot's).
static func claim(st: Structure, s: Soldier, i: int) -> void:
	if st.perched.size() != spot_count(st):
		st.perched.resize(spot_count(st))
	st.perched[i] = s


static func leave(st: Structure, s: Soldier) -> void:
	for i in st.perched.size():
		if st.perched[i] == s:
			st.perched[i] = null


## The tower's down: everyone up it comes down with the masonry or the
## steelwork, and lands hurt if he lands alive.
static func fall_all(st: Structure) -> void:
	for s: Variant in st.perched.duplicate():
		if _holds(st, s):
			var m := s as Soldier
			var h := m.position.y - st.world.ground_y(m.position)
			m.release_mount()
			if h > 2.0:
				m.take_damage(minf(25.0 + h * 5.0, 150.0), null, Vector3.UP, "explosion")
				st.world.stat("vantage_fall")
	st.perched.clear()


## Who of a squad is most use up there: a machine gunner, then a rifleman;
## the medic and the specialists last.
static func climber(s: Soldier) -> int:
	if s.utype in Soldier.MG_TYPES:
		return 3
	if s.utype in ["rifleman", "fighter", "commander", "r_commander"]:
		return 2
	if s.udef.get("medic", false) or s.udef.get("engineer", false) or s.is_bearer():
		return 0
	return 1


## How near a squad holding its ground must be to a tower to put a man up it.
const SQUAD_REACH := 40.0


## (host) An AI squad holding ground with a tower beside it puts a man up it,
## its best shot, to watch over the ground and shoot over what hides it from
## the rest: one man a squad, while the tower has room and nobody of the
## other side holds it, and while it's quiet (a lookout goes up before the
## fight, not in the middle of it). (A player's squads go up when they're told to.)
static func squad_tick(q: Squad) -> void:
	var w := q.world
	if q.owner >= 0 or w.time < q.vantage_t or w.vantages.is_empty():
		return
	q.vantage_t = w.time + 6.0 + float(q.sid % 5)
	if q.drill != "" or not (q.order in [SquadOrder.HOLD, SquadOrder.DEFEND, SquadOrder.MOVE]):
		return
	if w.time - q.alert_t < 20.0:
		return  # (in a fight, or just out of one: nobody spends twelve seconds on the stairs)
	var alive := q.alive_members()
	if alive.size() < 2:
		return
	for m: Soldier in alive:
		if m.perch >= 0 or m._down != null or m.is_moving():
			return  # (one up already, or still on the way to the ground)
	if q.order == SquadOrder.MOVE and Defs.flat(q.order_pos - q.centroid()).length() > 10.0:
		return
	var st := nearest_free(w, q.centroid(), SQUAD_REACH, q.team)
	if st == null:
		return
	var best: Soldier = null
	for m: Soldier in alive:
		if m.task != "" or m.mounted != null or m.ctl_peer != 0 or not m.can_take_orders() or climber(m) == 0:
			continue
		if best == null or climber(m) > climber(best) or (climber(m) == climber(best) and m.eid < best.eid):
			best = m
	if best == null:
		return
	best.start_man(st)
	q.vantage_t = w.time + 30.0
	w.stat("vantage_ai")


## The nearest tower with room for a man of `team` within `reach` of `p`, or null.
static func nearest_free(w: World, p: Vector3, reach: float, team: int) -> Structure:
	var best: Structure = null
	var bd := reach
	for st: Structure in w.vantages:
		if st.gone or not st.built:
			continue
		var d := Defs.flat(foot(st) - p).length()
		if d < bd and free_spot(st, team) >= 0:
			bd = d
			best = st
	return best
