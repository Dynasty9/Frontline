extends UnitTest
## The tables a man's pose is read from (RifleDriver._clip): one for each clip,
## made once for every man who wears the model. Making one means going through
## the whole clip, up to 16 ms of a frame in a battle, so the first man, built
## behind the loading screen, makes all those that moving about needs.

const RifleDriver := preload("res://scripts/game/soldiers/rifle_animation_controller.gd")

var _world: World
var _bakes_before: Dictionary
var _setups_before: Dictionary


func before_each() -> void:
	_world = World.new()
	_bakes_before = RifleDriver._bakes.duplicate()
	_setups_before = RifleDriver._setups.duplicate()
	RifleDriver._bakes.clear()
	RifleDriver._setups.clear()


func after_each() -> void:
	RifleDriver._bakes.assign(_bakes_before)
	RifleDriver._setups.assign(_setups_before)
	_world.free()


func _man(rng_seed: int) -> SoldierModel:
	var m := SoldierModel.new()
	m.host_world = _world
	add_child(m)
	m.build("rifleman", 0, rng_seed)
	return m


## Stands, walks, runs and sidesteps all ways, upright and crouched, and reloads.
func _move_about(driver: RifleDriver) -> void:
	for crouching: bool in [false, true]:
		for speed: float in [0.0, 1.2, 4.0]:
			for eighth in 8:
				var velocity := Vector3(0, 0, -speed).rotated(Vector3.UP, TAU * eighth / 8.0)
				for step in 12:
					driver.advance(1.0 / 15.0, velocity, crouching, true)
	for step in 10:
		driver.advance(1.0 / 15.0, Vector3.ZERO, false, true, step / 10.0)


func test_no_table_is_left_to_make_when_men_move_about() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return  # (no animated character here)
	var first := _man(7)
	var tables: Dictionary = RifleDriver._bakes[first.skinned.model_asset]
	var made := tables.keys()
	for clip: String in RifleDriver.LOCOMOTION:
		check(tables.has(RifleDriver.PACK + clip), "%s is ready once the first man is built" % clip)
	_move_about(_man(38).rifle_driver)
	eq(tables.keys(), made, "no table made as a man stands, walks, runs, crouches and reloads")


## Whoever makes a table, and however he stood before it, it holds the same
## poses, so men look as they did when each was made at its first use.
func test_a_table_is_the_same_whoever_makes_it() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return
	var early: Dictionary = RifleDriver._bakes.get_or_add(_man(7).skinned.model_asset, {}).duplicate()
	var later := _man(38).rifle_driver
	_move_about(later)
	RifleDriver._bakes.clear()
	later._clips.clear()
	for clip: String in RifleDriver.LOCOMOTION:
		var a: RifleDriver.Baked = early[RifleDriver.PACK + clip]
		var b := later._clip(RifleDriver.PACK + clip)
		check(a != b, "%s was made again" % clip)
		eq([a.length, a.frames, a.bones], [b.length, b.frames, b.bones], "%s: its size" % clip)
		check(a.pos == b.pos and a.rot == b.rot, "%s: every bone's position and turn" % clip)
		# (the whole transforms carry the bone's scale, which is 1 but for what
		# rounding his last pose left in it)
		var off := 0
		for k in a.poses.size():
			var one := a.poses[k]
			var two := b.poses[k]
			for apart: Vector3 in [one.basis.x - two.basis.x, one.basis.y - two.basis.y, one.basis.z - two.basis.z, one.origin - two.origin]:
				if apart.length() > 0.000001:
					off += 1
		eq(off, 0, "%s: transforms more than a millionth apart" % clip)
