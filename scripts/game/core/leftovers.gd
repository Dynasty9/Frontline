class_name Leftovers
extends RefCounted
## (server) What a battle leaves lying about has a life: it goes in time, and
## never piles up past a cap however long and heavy the fight. Here: the
## wrecks and the dead. (The rest looks after itself where it's made: a guided
## missile's wires (GuideWire), dropped rifles, debris and scorch marks (Fx,
## Vfx, PhysicsFx), embers and smoke, each with its own life and cap.)
##
## Wrecks. The wrecks the fighting leaves don't stay for good. Once a burnt-out
## hull has stood a while, cold, with nobody sheltering behind it, it settles
## into the ground over a few seconds in a cloud of dust and is gone: its cover,
## its place on the routes and its model with it. A battle that has left more
## than MAX_STANDING of them recycles the oldest first, whatever their state, so
## a long, heavy fight never piles up hulks without end.
##
## Only wrecks a vehicle left in this battle (those with a wreck_finish) are
## recycled: the hulks the map is laid out with are scenery and stay.
##
## Everything is decided on the host from the battle's own clock, in the order
## the wrecks were made, so a seeded battle and its replay recycle the same ones
## at the same moments. The players see only the "recycle" prop: when it began
## (Structure._sink_view lowers the model from that alone).

const LIFE := 300.0  # seconds a wreck stands before it may be recycled
const MAX_STANDING := 24  # wrecks standing at once, before the oldest go regardless
const SINK_S := 12.0  # seconds it takes to settle into the ground
const CHECK_S := 2.0  # how often the yard looks round
const CLEAR := 2.5  # (metres past its footprint) a man this close is sheltering behind it
## The dead. A man killed is taken away after Soldier.DEAD_LIFE;
## a battle with more than MAX_BODIES lying at once clears the longest dead
## first (never one a man is carrying or a stretcher is coming for).
const MAX_BODIES := 120

var world: World
var wrecks: Array[Structure] = []  # oldest first: every battle wreck still standing or settling
var _t := 0.0


func _init(w: World) -> void:
	world = w


## A vehicle's wreck has just been made (Structure.on_spawned).
func add(st: Structure) -> void:
	wrecks.append(st)


func tick(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = CHECK_S
	var standing: Array[Structure] = []
	for i in range(wrecks.size() - 1, -1, -1):
		var st := wrecks[i]
		if st.gone:
			wrecks.remove_at(i)
		elif st.recycle_t >= 0.0:
			if world.time >= st.recycle_t + SINK_S:
				wrecks.remove_at(i)
				world.despawn(st)
				world.stat("wreck_recycled")
		else:
			standing.push_front(st)
	_bodies()
	var over := standing.size() - MAX_STANDING
	for st in standing:
		if over > 0:
			over -= 1
			start(st)
		elif world.time - float(st.wreck_finish.get("since", world.time)) >= LIFE and st.burn <= 0.0 and st.cook_left <= 0 and not _sheltering(st):
			start(st)


## It begins to settle into the ground (every player sees it go from now).
func start(st: Structure) -> void:
	if st.gone or st.recycle_t >= 0.0:
		return
	var d := {"recycle": world.time}
	st.apply_props(d)  # (and a host with a view of its own starts lowering it)
	st.net_dirty = true
	world.push_props(st, d)
	var half := Vector3(st.size.x, maxf(st.size.y, 1.2), st.size.z) * 0.5
	world.fx_event([Fx.COLLAPSE, st.position + Vector3(0, half.y * 0.5, 0), half * Vector3(1.0, 0.5, 1.0), st.yaw, Color(0.36, 0.33, 0.29)])
	world.stat("wreck_recycle_start")


## Someone is lying up against it: it is left for now.
func _sheltering(st: Structure) -> bool:
	for s in world.soldiers_near(st.position, st.radius + CLEAR):
		if not s.gone and s.life == Soldier.Life.ALIVE:
			return true
	return false


## How many battle wrecks are standing (not settling).
func standing_count() -> int:
	var n := 0
	for st in wrecks:
		if not st.gone and st.recycle_t < 0.0:
			n += 1
	return n


## Past MAX_BODIES, the longest dead are cleared away (oldest first; the same
## ones on every run of a seed: dead_t, then the order they were made).
func _bodies() -> void:
	var dead: Array[Soldier] = []
	for s: Soldier in world.soldiers:
		if not s.gone and s.life == Soldier.Life.DEAD:
			dead.append(s)
	if dead.size() <= MAX_BODIES:
		return
	dead.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.dead_t < b.dead_t or (a.dead_t == b.dead_t and a.eid < b.eid))
	var over := dead.size() - MAX_BODIES
	for s in dead:
		if over <= 0:
			break
		if s.stretcher_claimed or not s.carried_by.is_empty():
			continue
		world.despawn(s)
		world.stat("body_cleared")
		over -= 1
