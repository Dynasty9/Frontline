class_name GpuPasses
extends Object
## The way to the classes that drive the graphics card themselves (the compute
## passes and the ground's colour cache). Godot leaves RenderingDevice and its
## RD* classes out of the browser build, so a script that names one doesn't
## compile there, nor does any script that names that script. The game reaches
## them by path instead, and only where they can run
## (tests/browser-scripts.test.mjs keeps it so).

const CINEMATIC := "res://scripts/game/rendering/cinematic_fx.gd"
const SSGI := "res://scripts/game/rendering/ssgi_fx.gd"
const CONTACT_SHADOW := "res://scripts/game/rendering/contact_shadow_fx.gd"
const GRASS_FIELD := "res://scripts/game/rendering/grass_field.gd"
const GROUND_CACHE := "res://scripts/game/rendering/ground_cache.gd"


## The graphics card's own interface, or null where there's none.
static func device() -> Object:
	if not ClassDB.class_exists(&"RenderingDevice"):
		return null
	return RenderingServer.call(&"get_rendering_device")


## Whether this renderer can run the compute passes (Forward+ with a device).
static func supported() -> bool:
	return device() != null and RenderingServer.get_current_rendering_method() == "forward_plus"


## The ground cache's class where this machine and preset use one, or null.
static func ground_cache() -> GDScript:
	if device() == null:
		return null
	var script: GDScript = load(GROUND_CACHE)
	return script if script.call(&"usable") else null


## The grass field's class where this machine can use it, or null.
static func grass_field() -> GDScript:
	if not supported():
		return null
	var script: GDScript = load(GRASS_FIELD)
	return script if script.call(&"usable") else null
