class_name GrenadeWatch
extends RefCounted
## Where the hand grenades lie, by patch of ground. Every man who thinks looks
## out for one within a few metres of him, and at the height of a big fight
## there are dozens, nearly all of them somewhere else: he's handed those on or
## about his own patch rather than measuring his way to each.
##
## The list is drawn up at the first look of a tick. Grenades fly, roll and go
## off after the men have had their turn (World._simulate), and one thrown or
## taken off the field meanwhile has it drawn up again (changed).
##
## It notes too whether any mortar bomb is in the air: a man listens for the
## ones coming down near him (Soldier._react_shells) only then, rather than
## going over every round in flight to find there isn't one.

const REACH := 7.6  # how near one has to be for a man to mind it (7.5 m), and a hair
const PATCH := 16.0
const _NONE: Array = []

var _world: World
var _patches := {}  # patch -> the grenades within REACH of any of it, in the order of World.projectiles
var _none := true  # there isn't one on the field
var _tick := -1  # the tick it was drawn up in (-1: out of date)
var _shells := false  # a mortar bomb is in the air


func _init(world: World) -> void:
	_world = world


## A grenade came, went or was put somewhere else during the men's turn.
func changed() -> void:
	_tick = -1


## Every grenade within REACH of p on the ground, and others not much farther
## off, in the order they were thrown. Some may be in a man's hand.
func about(p: Vector3) -> Array:
	if _tick != _world.sim_ticks:
		_draw_up()
	if _none:
		return _NONE
	return _patches.get(Vector2i(floori(p.x / PATCH), floori(p.z / PATCH)), _NONE)


## Whether a mortar bomb is in the air. Rounds are fired, change kind and
## leave the field only through World, which says so (changed), so the answer
## drawn up at the first look of a tick holds all through the men's turn.
func shells_up() -> bool:
	if _world.projectiles.is_empty():
		return false
	if _tick != _world.sim_ticks:
		_draw_up()
	return _shells


func _draw_up() -> void:
	_tick = _world.sim_ticks
	_patches.clear()
	_shells = false
	for g in _world.projectiles:
		if g.ptype != ProjectileKind.FRAG:
			if g.ptype == ProjectileKind.MORTAR:
				_shells = true
			continue
		var at := g.position
		var x1 := floori((at.x + REACH) / PATCH)
		var z1 := floori((at.z + REACH) / PATCH)
		for x in range(floori((at.x - REACH) / PATCH), x1 + 1):
			for z in range(floori((at.z - REACH) / PATCH), z1 + 1):
				var k := Vector2i(x, z)
				if _patches.has(k):
					(_patches[k] as Array).append(g)
				else:
					_patches[k] = [g]
	_none = _patches.is_empty()
