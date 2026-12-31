extends SceneTree
## Writes every part of both rifles and of their kits as bare triangles in the
## rifle's own frame, for tools/weapons/hold_rifle.py to close hands round.
##
##   godot --headless --path . --script tools/weapons/list_parts.gd -- OUT.json

const FROM := "res://assets/arms/first_person/%s/"


func _initialize() -> void:
	var out := {}
	for rifle: String in ["m4", "m4_kit", "akm", "akm_kit"]:
		var folder := FROM % rifle
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".res"):
				continue
			var numbers := []
			for v in (load(folder + file) as Mesh).get_faces():
				numbers.append_array([snappedf(v.x, 0.00001), snappedf(v.y, 0.00001), snappedf(v.z, 0.00001)])
			out[rifle + "/" + file.get_basename()] = numbers
	var to := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	to.store_string(JSON.stringify(out))
	to.close()
	quit()
