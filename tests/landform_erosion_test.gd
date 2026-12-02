extends Node

## The native rain (LandformErosion) must lay out the same hills as
## Landform._erode's own, to the bit, for the branching rain of a battle and
## the plain rain of a campaign.

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _eroded(native: bool, branching: bool) -> PackedFloat32Array:
	if native:
		OS.unset_environment("FL_GD_EROSION")
	else:
		OS.set_environment("FL_GD_EROSION", "1")
	var land := Landform.new(256)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	land.heights.resize(land.n * land.n)
	land.reserve.resize(land.n * land.n)
	for z in land.n:
		for x in land.n:
			var i := z * land.n + x
			land.heights[i] = 30.0 + sin(x * 0.21) * 18.0 + cos(z * 0.17) * 12.0 + rng.randf() * 3.0
			land.reserve[i] = clampf(rng.randf() * 1.4, 0.0, 1.0)
	land._erode(41, branching)
	OS.unset_environment("FL_GD_EROSION")
	return land.heights


func _ready() -> void:
	if not ClassDB.class_exists("LandformErosion"):
		print("LANDFORM_EROSION_TEST skipped: no native extension")
	else:
		for branching in [true, false]:
			var gd := _eroded(false, branching)
			var native := _eroded(true, branching)
			var moved := 0
			var start := _eroded(false, branching)
			check(gd == start, "The GDScript rain must repeat itself")
			var land := Landform.new(256)
			check(gd.size() == land.n * land.n, "The rain must keep the grid")
			check(native == gd, "The native rain must lay out the same hills as the GDScript rain (branching=%s)" % branching)
			for i in gd.size():
				if native[i] != gd[i]:
					moved += 1
			print("LANDFORM_EROSION branching=%s cells differing=%d" % [branching, moved])
	print("LANDFORM_EROSION_TEST failures=%d" % failures)
	get_tree().quit(1 if failures else 0)
