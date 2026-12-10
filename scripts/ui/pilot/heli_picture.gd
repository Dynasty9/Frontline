class_name HeliPicture
extends RefCounted
## The tactical picture an attack helicopter's crew fly with: every unit her
## side knows of near her, friend and enemy, as her helmet display and her
## radar page draw them.
##
## Friends come over the data link (blue-force tracking), enemies as her side
## has them: seen by its men, found by its radars, her own included. Each
## vehicle is one contact; men are one contact a squad, where the squad's men
## that are known stand. Enemies are ranked as her fire-control computer
## ranks them, most dangerous to her first (air defence, then aircraft, then
## armour...), nearer before further: number one is the next to shoot.
##
## Kept up a few times a second, not every frame: the drawing reads the list.

enum Kind { TRACKED, WHEELED, AIR_DEFENCE, HELO, UAV, BOAT, INFANTRY }

const EVERY := 0.2  # s between refreshes
const REACH := 1500.0  # m: how far out the picture goes
const MEN_REACH := 700.0  # m: squads of men further than this are left off (they'd clutter the glass)
const MOST := 64
const MOVING := 0.6  # m/s
## What each kind is to a helicopter: how soon it must be dealt with.
const THREAT := {Kind.AIR_DEFENCE: 6.0, Kind.HELO: 5.0, Kind.TRACKED: 4.0, Kind.UAV: 3.0, Kind.WHEELED: 2.5, Kind.BOAT: 2.0, Kind.INFANTRY: 1.0}
## The short name the symbology gives each kind.
const CODE := {Kind.TRACKED: "TRK", Kind.WHEELED: "WHL", Kind.AIR_DEFENCE: "ADU", Kind.HELO: "HEL", Kind.UAV: "UAV", Kind.BOAT: "BOAT", Kind.INFANTRY: "INF"}

## Each contact: {"pos": Vector3, "kind": Kind, "hostile": bool, "id": int
## (a vehicle's eid, or minus a squad's sid), "name": String, "moving": bool,
## "fcr": bool (her own radar has it), "range": float, "pri": int (an enemy's
## place in the firing order, from 1; 0 for a friend), "men": int}
var contacts: Array[Dictionary] = []
var hostiles := 0
var friends := 0
var nts: Dictionary = {}  # the next to shoot (empty: no enemy known)

var _t := 0.0
var _was := {}  # id -> where it was at the last refresh (for whether it moves)
var _was_t := 0.0


## Brings the picture up to date if it's due (`dt`: the frame's time).
func tick(v: Vehicle, dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = EVERY
	refresh(v)


## The picture from scratch, round `v`.
func refresh(v: Vehicle) -> void:
	contacts.clear()
	hostiles = 0
	friends = 0
	nts = {}
	if v == null or v.world == null:
		return
	var w := v.world
	var side := v.team
	var at := v.position
	var dt := maxf(w.time - _was_t, 0.05)
	var now_at := {}
	var fwd := Defs.dir_of(v.rotation.y)
	var fcr := HeliRadar.reach(v)
	var dome := HeliRadar.mast(v)
	for e: Vehicle in w.vehicles_near(at, REACH):
		if e == v or e.gone or e.team < 0 or not e.visible_to_team(side):
			continue
		var hostile := e.team != side
		var c := {"pos": e.center_point(), "kind": kind_of(e), "hostile": hostile, "id": e.eid, "name": e.display_name(),
			"range": at.distance_to(e.position), "pri": 0, "men": 0, "fcr": false}
		c.moving = _moved(c.id, e.position, dt) or HeliRadar.moving(e)
		if hostile and fcr > 0.0 and v.is_air() and HeliRadar.in_cover(v, e, fwd, fcr):
			c.fcr = w.terrain == null or w.terrain.ray_ground(dome, e.center_point()).is_empty()
		now_at[c.id] = e.position
		contacts.append(c)
	# men, a contact a squad, where its known men are
	var squads := {}
	for s: Soldier in w.soldiers_near(at, MEN_REACH):
		if s.gone or s.life != Soldier.Life.ALIVE or s.team < 0 or s.squad == null or not s.visible_to_team(side):
			continue
		var g: Array = squads.get(s.squad.sid, [])
		if g.is_empty():
			squads[s.squad.sid] = g
		g.append(s)
	for sid: int in squads:
		var men: Array = squads[sid]
		var sum := Vector3.ZERO
		for s: Soldier in men:
			sum += s.position
		var mid := sum / float(men.size()) + Vector3.UP * 1.0
		var first: Soldier = men[0]
		var c := {"pos": mid, "kind": Kind.INFANTRY, "hostile": first.team != side, "id": -sid, "name": "%d men" % men.size(),
			"range": at.distance_to(mid), "pri": 0, "men": men.size(), "fcr": false}
		c.moving = _moved(c.id, mid, dt)
		now_at[c.id] = mid
		contacts.append(c)
	_was = now_at
	_was_t = w.time
	contacts.sort_custom(_before)
	if contacts.size() > MOST:
		contacts.resize(MOST)
	for c: Dictionary in contacts:
		if c.hostile:
			hostiles += 1
			c.pri = hostiles
		else:
			friends += 1
	for c: Dictionary in contacts:
		if c.pri == 1:
			nts = c
			break


## What a vehicle is, to the symbology.
static func kind_of(e: Vehicle) -> Kind:
	if e.is_heli():
		return Kind.UAV if e.base() == "uav" else Kind.HELO
	if e.is_boat():
		return Kind.BOAT
	if e.base() == "spaa" or e.vdef.has("sam") or bool(e.vdef.get("aa", false)):
		return Kind.AIR_DEFENCE
	if e.is_tracked():
		return Kind.TRACKED
	return Kind.WHEELED


## The firing order: enemies before friends, then the most dangerous to a
## helicopter, then the nearest.
static func _before(a: Dictionary, b: Dictionary) -> bool:
	if a.hostile != b.hostile:
		return a.hostile
	var ta: float = THREAT[a.kind]
	var tb: float = THREAT[b.kind]
	if ta != tb:
		return ta > tb
	return float(a.range) < float(b.range)


func _moved(id: int, p: Vector3, dt: float) -> bool:
	if not _was.has(id):
		return false
	var before: Vector3 = _was[id]
	return Defs.flat(p - before).length() / dt > MOVING
