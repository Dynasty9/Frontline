extends RefCounted
## Licensed rifle data is built locally; only the loader belongs in source control.
const SCENE := "res://assets/local_mocap/runtime/m4.scn"

static func instantiate() -> Node3D:
	if not ResourceLoader.exists(SCENE):
		push_error("Run tests/mocap/bake_rifle.gd to build the licensed rifle resource.")
		return null
	# (by path: the infantry assets preload this script, and pack checks run
	# without the autoloads)
	var scene: PackedScene = load("res://scripts/autoload/infantry_assets.gd").scene(SCENE)
	return scene.instantiate() if scene != null else null
