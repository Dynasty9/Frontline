class_name GameScripts
extends RefCounted
## The game's own classes - World and the eighty-odd scripts it reaches that the
## menu doesn't need: soldiers, vehicles, structures, the AI, the HUD - compile
## on a worker thread while the title plays, instead of before the first frame.
## GDScript compiles every class a script names when that script loads (a type,
## a static call, a constant: all of them), so the autoloads, main.gd and the
## menu never name one: they load these by path, through here.

const WORLD := "res://scripts/game/core/world.gd"
const TERRAIN := "res://scripts/game/map/terrain.gd"
const FIELD_MANUAL := "res://scripts/ui/field_manual.gd"
const STATS_PANEL := "res://scripts/ui/stats/stats_panel.gd"


## A browser has no worker for this. Let the first screen that needs game
## classes load its dependencies when it opens.
static func compile_in_background() -> void:
	if ResourceLoader.has_cached(WORLD):
		# compiled already, so something the title or the menu loads names one
		# of them, and the launch waits for them all again: say so (in a
		# development run, which fails a test run)
		if OS.is_debug_build():
			push_error("The game's classes compiled before the menu: a script on the way to it names one (load it through GameScripts)")
		return
	if OS.has_feature("web"):
		return
	if ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(WORLD)


## One of them, compiled: if the compile behind the title is still going (a
## battle started, or the Field Manual opened, within seconds of the launch),
## this waits for it to finish.
static func load_script(path: String) -> Script:
	if ResourceLoader.load_threaded_get_status(WORLD) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(WORLD)
	return load(path)


## Whether the battle's own script compiled, and so whether a battle can begin
## at all. (A checkout run without the native extension built, or with an old
## one, is missing classes that the scripts name.)
static func battle_compiles() -> bool:
	var world_script := load_script(WORLD)
	return world_script != null and world_script.can_instantiate()


## The game is closing: lets a compile still going behind the title finish
## first. Quitting cuts the loader's threads off mid-compile, and every class
## it was part-way through then fails on its preloads (a hundred script errors,
## and a failed run, for a quit in the first seconds after the launch).
static func finish_compile() -> void:
	if ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(WORLD)


## Whether they're compiled (and so whether asking for one waits).
static func compiled() -> bool:
	return ResourceLoader.has_cached(WORLD) or ResourceLoader.load_threaded_get_status(WORLD) == ResourceLoader.THREAD_LOAD_LOADED


## The files the first battle's view will read, held once read (a loaded
## resource stays in memory only while something holds it).
static var _assets := PackedStringArray()
static var _asked := 0
static var _held := {}
static var _assets_done := false
const ASSETS_AT_ONCE := 4


## While the menu is up and the game's classes are compiled: gets ready what
## every battle's view needs and none of it hangs on the battle, so a battle
## started later doesn't wait for it behind the loading screen. The files a
## view reads the first time (World.view_assets) are read on the loader's
## threads, a few at a time; the opening convoys' models (World.warm_models)
## are built a piece a frame, for `budget_us` of it. Called every frame; it
## does nothing until the compile is done, and nothing once all is ready.
static func warm_view(budget_us: int) -> void:
	if OS.has_feature("web") or not compiled() or not battle_compiles():
		return
	var world_script := load_script(WORLD)
	if not _assets_done:
		if _assets.is_empty():
			_assets = world_script.call("view_assets")
		var loading := 0
		for i in _asked:
			var path := _assets[i]
			if _held.has(path):
				continue
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				loading += 1
			else:
				_held[path] = ResourceLoader.load_threaded_get(path)
		while _asked < _assets.size() and loading < ASSETS_AT_ONCE:
			ResourceLoader.load_threaded_request(_assets[_asked])
			_asked += 1
			loading += 1
		_assets_done = _asked == _assets.size() and loading == 0
	world_script.call("warm_models", budget_us)


## A battle's view is built: it holds what it read of these itself.
static func view_built() -> void:
	for i in _asked:
		if not _held.has(_assets[i]):
			ResourceLoader.load_threaded_get(_assets[i])  # (asked for and not yet taken: the loader lets go of it)
	_held.clear()
	_assets_done = _assets_done or _asked > 0
