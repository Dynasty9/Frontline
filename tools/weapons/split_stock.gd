extends SceneTree
## Takes the stock off a rifle packed before its stock was a part of its own, into
## stock.res beside its body, its colours and wear as they were. Once only: a
## rifle packed since comes with it apart (m4.py, akm.py).
##
##   godot --headless --path . --script tools/weapons/split_stock.gd

const LooseRounds := preload("res://tools/weapons/loose_rounds.gd")
## How far back (m, behind the bore's face) a piece must wholly lie to be the stock's.
const BEHIND := {"m4": 0.08, "akm": 0.067}


func _initialize() -> void:
	for rifle: String in BEHIND:
		var folder := "res://assets/arms/first_person/%s/" % rifle
		if FileAccess.file_exists(folder + "stock.res"):
			continue
		var mesh: Mesh = load(folder + "body.res")
		var arrays := mesh.surface_get_arrays(0)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var boxes := LooseRounds.pieces(arrays)
		var body := PackedInt32Array()
		var stock := PackedInt32Array()
		var seen := {}
		for i in range(0, corners.size(), 3):
			var box: AABB = boxes[corners[i]]
			# (but not the small holes of the M4's tube, nor the button behind the AKM's cover)
			var off := box.position.z >= float(BEHIND[rifle]) and box.size.z > 0.006
			if not seen.has(box):
				seen[box] = true
				if box.end.z > 0.03:
					print("%s %s  z %.3f to %.3f  y %.3f to %.3f  x %.3f to %.3f" % [rifle, "STOCK" if off else "body ", box.position.z, box.end.z, box.position.y, box.end.y, box.position.x, box.end.x])
			(stock if off else body).append_array(corners.slice(i, i + 3))
		if OS.get_cmdline_user_args().has("--look"):
			continue
		LooseRounds.keep(arrays, body, folder + "body.res", mesh.resource_name)
		LooseRounds.keep(arrays, stock, folder + "stock.res", rifle + " stock")
	quit()
