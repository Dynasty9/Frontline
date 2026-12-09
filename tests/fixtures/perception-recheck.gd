extends Node3D

class Sight extends Combat:
	var queries := 0
	var smoke_checks := 0
	var physics: PhysicsDirectSpaceState3D
	func space() -> PhysicsDirectSpaceState3D:
		return physics
	func ray(a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
		queries += 1
		return super.ray(a, b, ex)
	func smoke_blocks(a: Vector3, b: Vector3) -> bool:
		smoke_checks += 1
		return super.smoke_blocks(a, b)

## Ground that rises between x = 4 and x = 6, as a hill would.
class Hill extends TerrainMap:
	var up := false
	func ray_ground(a: Vector3, b: Vector3) -> Dictionary:
		if up and minf(a.x, b.x) < 5.0 and maxf(a.x, b.x) > 5.0:
			return {"position": Vector3(5, 1, 0), "normal": Vector3.UP, "collider": null, "shape": -1}
		return {}

class Contact extends Entity:
	var height := 1.0
	func exposed_points() -> Array:
		return [position + Vector3.UP * height, position + Vector3.UP * (height + 0.5)]

## sees_pure (the worker threads' sight check) gives can_see_from's answer.
func same_as_pure(sight: Sight, eye: Vector3, enemy: Contact, ex: Array) -> void:
	var exclude: Array[RID] = []
	exclude.assign(ex + enemy.get_exclude())
	for still in [true, false]:
		var pure := sight.sees_pure(sight.physics, eye, enemy.exposed_points(), exclude, still)
		assert(pure == sight.can_see_from(eye, enemy, ex, still), "sees_pure agrees with can_see_from (still=%s)" % still)


func sync_physics() -> void:
	await get_tree().physics_frame
	await get_tree().process_frame

func _ready() -> void:
	var world := World.new()
	world.fires = Fires.new(world)
	var sight := Sight.new(world)
	sight.physics = get_world_3d().direct_space_state
	var enemy := Contact.new()
	enemy.position = Vector3(10, 0, 0)
	world.add_child(enemy)
	var wall := StaticBody3D.new()
	wall.collision_layer = Combat.MASK
	wall.position = Vector3(5, 1, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 4, 4)
	shape.shape = box
	wall.add_child(shape)
	add_child(wall)
	await sync_physics()
	var eye := Vector3(0, 1, 0)
	assert(not sight.can_see_from(eye, enemy, []))
	var before := sight.queries
	assert(not sight.can_see_from(eye, enemy, []) and sight.queries == before, "Unchanged blocking geometry should reuse its result")
	assert(not sight.can_see_from(eye, enemy, [], false), "Moving observers still test the wall")
	before = sight.queries
	enemy.height = 1.2
	sight.can_see_from(eye, enemy, [])
	assert(sight.queries > before, "A changed target posture must be checked")
	before = sight.queries
	sight.can_see_from(eye + Vector3.UP * 0.1, enemy, [])
	assert(sight.queries > before, "A changed observer position must be checked")
	assert(sight.can_see_from(eye, enemy, [wall.get_rid()]), "Changed exclusions must take effect immediately")
	assert(sight.can_see_from(eye, enemy, [wall.get_rid()], false), "Moving sight respects exclusions")
	same_as_pure(sight, eye, enemy, [])
	same_as_pure(sight, eye, enemy, [wall.get_rid()])
	assert(not sight.can_see_from(eye, enemy, []))
	wall.position.z = 10
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Moving a blocker must clear cached obstruction")
	assert(sight.can_see_from(eye, enemy, [], false), "Moving sight sees past moved blockers")
	wall.position.z = 0
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []), "Positive visibility is never cached")
	before = sight.queries
	box.margin = 0.2
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []) and sight.queries > before, "Changed collision margins invalidate obstruction")
	box.margin = 0.04
	await sync_physics()
	box.size.y = 0.1
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Resizing collision geometry must invalidate obstruction")
	box.size.y = 4
	wall.position.y = 1
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.collision_layer = 0
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Disabled collision layers must invalidate obstruction")
	wall.collision_layer = Combat.MASK
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.process_mode = Node.PROCESS_MODE_DISABLED
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Bodies removed from physics by process mode invalidate obstruction")
	wall.process_mode = Node.PROCESS_MODE_INHERIT
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	shape.disabled = true
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Disabled shapes must invalidate obstruction")
	shape.disabled = false
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.remove_child(shape)
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Opening a door removes its blocking shape immediately")
	wall.add_child(shape)
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.free()
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Freed blockers must not leave stale references")
	var hill := Hill.new(world)
	world.terrain = hill
	hill.up = true
	assert(not sight.can_see_from(eye, enemy, []), "Standing sight stops at a hill")
	assert(not sight.can_see_from(eye, enemy, [], false), "Moving sight stops at a hill too")
	hill.up = false
	assert(sight.can_see_from(eye, enemy, [], false), "Moving sight sees once the ground is clear")
	world.terrain = null
	world.fires.smokes.append([Vector3(5, 1, 0), 4.0])
	assert(not sight.can_see_from(eye, enemy, [], false), "Moving sight still checks smoke")
	same_as_pure(sight, eye, enemy, [wall.get_rid()] if is_instance_valid(wall) else [])
	assert(not sight.can_see_from(eye, enemy, []))
	# (a line through smoke costs no ray: the smoke is checked afresh each time instead)
	before = sight.smoke_checks
	assert(not sight.can_see_from(eye, enemy, []) and sight.smoke_checks > before, "Smoke obstruction must never be cached")
	assert(not sight._blocked_sight.has([eye, enemy.get_instance_id()]), "Smoke obstruction must never be cached")
	world.fires.smokes.clear()
	assert(sight.can_see_from(eye, enemy, [], false), "Moving sight sees immediately after smoke clears")
	same_as_pure(sight, eye, enemy, [])
	assert(sight.can_see_from(eye, enemy, []), "Dissipated smoke restores visibility immediately")
	world.free()
	print("PERCEPTION_RECHECK passed")
	while Music._task >= 0:
		await get_tree().process_frame
	get_tree().quit()
