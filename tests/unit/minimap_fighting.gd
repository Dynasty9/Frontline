extends UnitTest
class FightingMap extends HudMinimap:
	func _draw_content(_ph := -1) -> void:
		_draw_fighting(hud.world, 1.0)

func test_large_map_fighting_markers_keep_distant_cells_separate_and_filter() -> void:
	var hud := Hud.new()
	var map := FightingMap.new()
	map.hud = hud
	map.size = Vector2(240, 240)
	add_child(map)
	var ok := true
	for metres in [2048, 3072]:
		MapDims.configure(metres)
		# (a battle of its own for each size: the world keeps its men's rows
		# as they join it, so it isn't handed a second set of the same number)
		var world := World.new()
		hud.world = world
		var base := -MapDims.HALF + 12.0
		for pos in [Vector3(base + 24, 0, base), Vector3(base, 0, base + 1536), Vector3(base + 25, 0, base)]:
			var s := Soldier.new()
			s.position = pos
			s.flags = Soldier.F_SHOOTING
			world.soldiers.append(s)
		map.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		ok = ok and map._fight.size() == 2
		world.soldiers[0].visible = false
		world.soldiers[2].life = Soldier.Life.DEAD
		map.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		ok = ok and map._fight.size() == 1 and map._fight.values()[0] == world.soldiers[1].position
		for s in world.soldiers: s.free()
		world.soldiers.clear()
		world.free()
	map.free()
	hud.free()
	MapDims.configure(1024)
	check(ok, "fighting markers keep distant cells apart and drop hidden or dead soldiers")


## The men alive and firing are found in their rows in one native call
## (SoldierBody.firing): each patch must be where the first man seen firing in
## it stands, in the same order, as when the script went over every man.
func test_the_patches_are_those_found_going_over_every_man() -> void:
	MapDims.configure(1024)
	var world := World.new()
	var hud := Hud.new()
	hud.world = world
	var map := FightingMap.new()
	map.hud = hud
	map.size = Vector2(240, 240)
	add_child(map)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lives: Array[int] = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD, Soldier.Life.HIDDEN]
	for i: int in 300:
		var s := Soldier.new()
		# (a few patches, so many men share each, firing or not, in any order)
		s.position = Vector3(rng.randf_range(-120.0, 120.0), 0.0, rng.randf_range(-120.0, 120.0))
		s.team = i % 2
		s.life = lives[rng.randi() % lives.size()]
		s.flags = (Soldier.F_SHOOTING if rng.randf() < 0.4 else 0) | (rng.randi() % 8)
		s.visible = rng.randf() < 0.8
		world.soldiers.append(s)
	map.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	var want := {}
	for s: Soldier in world.soldiers:
		if not s.visible or s.life != Soldier.Life.ALIVE or (s.flags & Soldier.F_SHOOTING) == 0:
			continue
		var key := Vector2i(floori((s.position.x + MapDims.HALF) / 24.0), floori((s.position.z + MapDims.HALF) / 24.0))
		if not want.has(key):
			want[key] = s.position
	check(want.size() > 10, "the men make a fair number of patches (%d)" % want.size())
	check(map._fight.keys() == want.keys(), "the same patches in the same order (%d against %d)" % [map._fight.size(), want.size()])
	var same := true
	for key: Variant in want:
		if not map._fight.has(key) or map._fight[key] != want[key]:
			same = false
	check(same, "each patch is where the first man firing in it stands")
	for s: Soldier in world.soldiers:
		s.free()
	map.free()
	hud.free()
	world.free()
