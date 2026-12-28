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


## Stands, walks, runs and sidesteps all ways, upright and crouched, reloads,
## and does what's done lying down.
func _move_about(driver: RifleDriver) -> void:
	for crouching: bool in [false, true]:
		for speed: float in [0.0, 1.2, 4.0]:
			for eighth in 8:
				var velocity := Vector3(0, 0, -speed).rotated(Vector3.UP, TAU * eighth / 8.0)
				for step in 12:
					driver.advance(1.0 / 15.0, velocity, crouching, true)
	for step in 10:
		driver.advance(1.0 / 15.0, Vector3.ZERO, false, true, step / 10.0)
	for act: int in [Soldier.Act.IDLE, Soldier.Act.SHOOT, Soldier.Act.RELOAD]:
		for speed: float in [0.0, -1.0, 0.0, 1.0]:
			for step in 40:
				driver.advance_prone(1.0 / 10.0, Vector3(0, 0, speed), act, step / 40.0)
	while driver.recover_prone(1.0 / 15.0):
		pass


func test_no_table_is_left_to_make_when_men_move_about() -> void:
	if InfantryAssets.gameplay_model != InfantryAssets.SWAT:
		return  # (no animated character here)
	var first := _man(7)
	var tables: Dictionary = RifleDriver._bakes[first.skinned.model_asset]
	var made := tables.keys()
	for clip: String in RifleDriver.LOCOMOTION:
		check(tables.has(RifleDriver.PACK + clip), "%s is ready once the first man is built" % clip)
	_move_about(_man(38).rifle_driver)
	eq(tables.keys(), made, "no table made as a man stands, walks, runs, crouches, reloads and crawls")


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
		var a: PoseClip = early[RifleDriver.PACK + clip]
		var b := later._clip(RifleDriver.PACK + clip)
		check(a != b, "%s was made again" % clip)
		eq([a.length, a.frames, a.bones], [b.length, b.frames, b.bones], "%s: its size" % clip)
		check(_close(a, b), "%s: every bone's position and turn" % clip)


func _close(a: PoseClip, b: PoseClip) -> bool:
	var a_at := a.positions()
	var b_at := b.positions()
	var a_turns := a.turns()
	var b_turns := b.turns()
	for k in a_at.size():
		if a_at[k].distance_to(b_at[k]) > 0.000001 or a_turns[k].distance_to(b_turns[k]) > 0.000001:
			return false
	return a_at.size() == b_at.size() and a_at.size() == (a.frames + 1) * a.bones
