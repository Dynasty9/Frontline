extends Node3D

class Sight extends Combat:
	var queries := 0
	var smoke_checks := 0
	var physics: PhysicsDirectSpaceState3D
	func space() -> PhysicsDirectSpaceState3D:
		return physics
	# (every look that goes to the physics aims the query first, once for each
	# line or target asked about)
	func _aim(a: Vector3, b: Vector3, ex: Array) -> void:
		queries += 1
		super._aim(a, b, ex)
	func smoke_blocks(a: Vector3, b: Vector3) -> bool:
		smoke_checks += 1
		return super.smoke_blocks(a, b)
	# (a look the native library takes asks its own rays and smoke tests)
	func rays() -> int:
		return queries + (_sight.rays() if _sight else 0)
	func smoke_tests() -> int:
		return smoke_checks + (_sight.smoke_tests() if _sight else 0)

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
	var before := sight.rays()
	assert(not sight.can_see_from(eye, enemy, []) and sight.rays() > before, "Every look asks the physics afresh")
	before = sight.rays()
	enemy.height = 1.2
	sight.can_see_from(eye, enemy, [])
	assert(sight.rays() > before, "A changed target posture must be checked")
	before = sight.rays()
	sight.can_see_from(eye + Vector3.UP * 0.1, enemy, [])
	assert(sight.rays() > before, "A changed observer position must be checked")
	assert(sight.can_see_from(eye, enemy, [wall.get_rid()]), "Changed exclusions must take effect immediately")
	assert(not sight.can_see_from(eye, enemy, []))
	wall.position.z = 10
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Moving a blocker opens the line")
	wall.position.z = 0
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []), "Putting it back closes the line again")
	before = sight.rays()
	box.margin = 0.2
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []) and sight.rays() > before, "A changed collision margin is looked at afresh")
	box.margin = 0.04
	await sync_physics()
	box.size.y = 0.1
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "Shrinking the wall opens the line")
	box.size.y = 4
	wall.position.y = 1
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.collision_layer = 0
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "A wall off the sight layers hides nothing")
	wall.collision_layer = Combat.MASK
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	wall.process_mode = Node.PROCESS_MODE_DISABLED
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "A wall taken out of the physics hides nothing")
	wall.process_mode = Node.PROCESS_MODE_INHERIT
	await sync_physics()
	assert(not sight.can_see_from(eye, enemy, []))
	shape.disabled = true
	await sync_physics()
	assert(sight.can_see_from(eye, enemy, []), "A disabled shape hides nothing")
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
	assert(sight.can_see_from(eye, enemy, []), "A freed wall hides nothing")
	var hill := Hill.new(world)
	world.terrain = hill
	hill.up = true
	assert(not sight.can_see_from(eye, enemy, []), "Standing sight stops at a hill")
	hill.up = false
	assert(sight.can_see_from(eye, enemy, []), "Sight comes back once the ground is clear")
	world.terrain = null
	world.fires.smokes.append([Vector3(5, 1, 0), 4.0])
	sight.smoke_changed()
	assert(not sight.can_see_from(eye, enemy, []))
	# (a line through smoke costs no ray: the smoke is checked afresh each time instead)
	before = sight.smoke_tests()
	assert(not sight.can_see_from(eye, enemy, []) and sight.smoke_tests() > before, "Smoke is checked afresh each look")
	world.fires.smokes.clear()
	sight.smoke_changed()
	assert(sight.can_see_from(eye, enemy, []), "Dissipated smoke restores visibility immediately")
	world.free()
	print("PERCEPTION_RECHECK passed")
	while Music._task >= 0:
		await get_tree().process_frame
	get_tree().quit()
