extends UnitTest
## The cosmetic physics ground's tiles (PhysicsFx._tile_heights): worked out in
## the native extension, they must hold the very heights the script's sums give,
## shell holes, map edges and trench cuts included.


func test_native_tile_heights_match_the_script_to_the_bit() -> void:
	if not ClassDB.class_exists("LandformRowsNative"):
		print("GROUND_TILES_TEST skipped: no native extension")
		return
	var world := World.new()
	world.has_view = false
	world.terrain = TerrainMap.new(world)
	var fx := PhysicsFx.new(world)
	check(PhysicsFx._native_tiles(), "the native tiles are used when the extension is there")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# ragged ground: shell holes of every size, some over tile and map edges
	for i in 60:
		var at := Vector3(rng.randf_range(-MapDims.HALF, MapDims.HALF), 0, rng.randf_range(-MapDims.HALF, MapDims.HALF))
		world.terrain._stamp_crater(at, rng.randf_range(0.5, 6.0))
	for at: Vector3 in [Vector3(-MapDims.HALF + 32, 0, -MapDims.HALF + 16), Vector3(MapDims.HALF - 1, 0, MapDims.HALF - 1), Vector3(-MapDims.HALF, 0, 0)]:
		world.terrain._stamp_crater(at, 4.0)
	var last := MapDims.N / PhysicsFx.GROUND_TILE - 1
	var keys: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(last, last), Vector2i(0, last), Vector2i(last, 0)]
	for i in 40:
		keys.append(Vector2i(rng.randi_range(0, last), rng.randi_range(0, last)))
	# a trench cut across some of them
	var mn := int(TrenchNet.N)
	var mask := PackedByteArray()
	mask.resize(mn * mn)
	for z in range(0, 200):
		for x in range(100, 900):
			mask[z * mn + x] = 255 if (x + z) % 3 != 0 else 140
	var cut := 0
	for masked in [false, true]:
		fx._mask = mask if masked else PackedByteArray()
		var differing := 0
		for key: Vector2i in keys:
			var native := fx._tile_heights(key)
			var scripted := fx._tile_heights_gd(key)
			eq(native.size(), scripted.size(), "a tile's samples")
			for k in mini(native.size(), scripted.size()):
				if native[k] != scripted[k]:
					differing += 1
		eq(differing, 0, "samples that differ from the script's (trench mask %s)" % masked)
	# the cut samples really are cut: those keys under the mask
	var cuts: PackedInt32Array = PhysicsFx._tiles_native.tile_cuts(mask, mn, TrenchNet.RES, 0, 0, PhysicsFx.GROUND_TILE + 1)
	cut = cuts.size()
	check(cut > 0, "the corner tile has trench-cut samples to test")
	fx.free()
	world.free()
