extends SceneTree
## Writes every part of the rifles, the shotgun, the pistol and the grenades, of their kits and a helicopter's stick as
## bare triangles in their own frames, for tools/weapons/hold_rifle.py to close hands round.
##
##   godot --headless --path . --script tools/weapons/list_parts.gd -- OUT.json

const FROM := "res://assets/arms/first_person/%s/"
const STICK := "res://assets/vehicles/cockpits/stick/body.res"


func _initialize() -> void:
	var out := {}
	for rifle: String in ["m4", "m4_kit", "akm", "akm_kit", "shotgun", "pistol", "m110", "svd", "m67", "f1"]:
		var folder := FROM % rifle
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".res"):
				continue
			out[rifle + "/" + file.get_basename()] = _corners(load(folder + file))
	# (about the place on it VehicleInterior puts his fist)
	out["stick"] = _corners(load(STICK), Vector3(0.0, 0.02, 0.0))
	var to := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	to.store_string(JSON.stringify(out))
	to.close()
	quit()


func _corners(mesh: Mesh, off := Vector3.ZERO) -> Array:
	var numbers := []
	for v in mesh.get_faces():
		var at := v + off
		numbers.append_array([snappedf(at.x, 0.00001), snappedf(at.y, 0.00001), snappedf(at.z, 0.00001)])
	return numbers
