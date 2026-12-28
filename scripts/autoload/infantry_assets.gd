extends Node
## Mount the shipped characters before choosing a model for the battle.

const BASE := "res://assets/local_mocap/FBX/"
const CLIPS := {
	"idle": "Animation/Rifle/Animation/Root_Motion/W2_Stand_Aim_Idle_v2.fbx",
	"walk": "Animation/Rifle/Animation/In-Place/W2_Walk_Aim_F_Loop_IPC.fbx",
	"jog": "Animation/Rifle/Animation/In-Place/W2_Jog_Aim_F_Loop_IPC.fbx",
	"relax": "Animation/Rifle/Animation/Root_Motion/W2_Stand_Aim_To_Relaxed.fbx",
	"relaxed": "Animation/Rifle/Animation/Root_Motion/W2_Stand_Relaxed_Idle_v2.fbx",
	"crouch": "Animation/Mobility/IPC/MOB1_CrouchWalk_F_IPC.fbx",
}

const MIXAMO_BASE := "res://assets/local_mocap/mixamo/"
const MIXAMO_CLIPS := {
	"idle": "basic_shooter/rifle aiming idle.fbx",
	"walk": "basic_shooter/walking.fbx",
	"jog": "basic_shooter/rifle run.fbx",
	"relax": "basic_shooter/rifle aiming idle.fbx",
	"relaxed": "basic_shooter/rifle aiming idle.fbx",
	"crouch": "Rifle Crouch Walk.fbx",
}
const SWAT := MIXAMO_BASE + "Swat.fbx"
const SOLDIER := "res://assets/local_mocap/character/Soldier.glb"
const MANNEQUIN := BASE + "MotusMan/MotusMan_v55.fbx"
const Rifle := preload("res://scripts/game/soldiers/rifle_asset.gd")
## The texture packs the website serves beside its browser build (tools/web_packs.gd)
const WEB_PACKS: Array[String] = ["terrain", "town", "foliage", "vfx", "sky", "vehicles", "rooms", "water", "scans", "gear", "animals"]
var gameplay_model := ""
## The character and rifle scenes, held once loaded. A loaded resource stays in
## Godot's cache only while something holds it, and an instance doesn't: every
## soldier who came near enough to be drawn in full read his character (twice)
## and his rifle back from disk, a fifth of a second and more of the frame.
static var _held := {}


static func scene(path: String) -> PackedScene:
	var held: PackedScene = _held.get(path)
	if held == null:
		held = load(path) as PackedScene
		if held != null:
			_held[path] = held
	return held


func _init() -> void:
	if "tests/mocap/pack_infantry.gd" in OS.get_cmdline_args():
		return
	# The website's browser build leaves the characters out and carries the big
	# texture folders as thumbnails, so one vehicle's model is a small download:
	# its page fetches what the visitor's choice needs and puts it beside the
	# game before it starts (.github/scripts/viewer_build.py). Whatever arrived
	# is mounted here, before any script has loaded a texture.
	var packs := OS.get_environment("FL_WEB_PACKS") if OS.has_environment("FL_WEB_PACKS") else ("." if OS.has_feature("web") else "")
	if not packs.is_empty():
		# (the voices too, which are sounds rather than textures)
		for pack: String in WEB_PACKS + ["voice"]:
			if FileAccess.file_exists(packs.path_join(pack + ".pck")):
				ProjectSettings.load_resource_pack(packs.path_join(pack + ".pck"))
	var characters := "res://assets/infantry/infantry.zip"
	if not packs.is_empty() and not FileAccess.file_exists(characters):
		characters = packs.path_join("infantry.zip")
		if not FileAccess.file_exists(characters):
			# (not asked for: the soldiers are the articulated ones)
			return
	if not ProjectSettings.load_resource_pack(characters, false):
		push_error("Could not mount Frontline infantry assets")
	# Apple’s native OpenGL driver drops the animated skin while still drawing its props.
	# The original articulated soldiers remain visible on this backend.
	if OS.has_feature("macos") and RenderingServer.get_current_rendering_driver_name() == "opengl3":
		return
	gameplay_model = select_model(OS.get_cmdline_user_args(), ResourceLoader.exists)


static func select_model(args: PackedStringArray, exists: Callable) -> String:
	if not exists.call(Rifle.SCENE):
		return ""
	var prefer_legacy := "--skinned-units" in args and "--swat-units" not in args and "--swat" not in args
	for model: String in ([SOLDIER, SWAT] if prefer_legacy else [SWAT, SOLDIER]):
		if not exists.call(model):
			continue
		var mixamo := model == SWAT
		if not mixamo and not exists.call(MANNEQUIN):
			continue
		var base := MIXAMO_BASE if mixamo else BASE
		var clips := MIXAMO_CLIPS if mixamo else CLIPS
		if clips.values().all(func(path: String) -> bool: return exists.call(base + path)):
			return model
	return ""
