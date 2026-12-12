extends Node
## Keeps the OpenGL (Compatibility) renderer drawing on the main thread.
##
## The project draws on a thread of its own (rendering/driver/threads/
## thread_model = Separate), which Forward+ handles well. Godot's OpenGL
## renderer does not: on it a battle crashed within its first frames, inside
## the engine's drawing thread ("FATAL: Index p_index = 0 is out of bounds",
## every run on Mesa's llvmpipe), while the main menu and an empty scene were
## fine. A PC lands on OpenGL when its graphics can't run Vulkan (Godot falls
## back) or when asked to (--rendering-method gl_compatibility). The thread
## model is read once at start-up and a project setting can't depend on the
## renderer, so the game starts itself again with --render-thread safe, before
## anything else loads. The browser build is set to Safe in project.godot.
##
## FL_GL_RENDER_THREAD=1 keeps the separate thread on OpenGL (to test it).
##
## It also readies the stand-in (dummy) renderer the tests run on for its
## render thread: see warm_dummy_meshes.

## How many meshes (and multimeshes) the stand-in renderer makes room for at
## start (warm_dummy_meshes): more than a test battle holds at once.
const DUMMY_MESHES := 262144
const DUMMY_MULTIMESHES := 16384


func _init() -> void:
	if is_dummy_with_render_thread():
		warm_dummy_meshes()
	if not needs_restart(OS.has_feature("web"), RenderingServer.get_current_rendering_method(),
			RenderingServer.is_on_render_thread(), OS.get_cmdline_args(), OS.has_environment("FL_GL_RENDER_THREAD")):
		return
	var args := PackedStringArray(["--render-thread", "safe"])
	args.append_array(OS.get_cmdline_args())
	var user := OS.get_cmdline_user_args()
	if not user.is_empty():
		args.append("--")
		args.append_array(user)
	print("OpenGL renderer: starting again with drawing on the main thread")
	if OS.create_process(OS.get_executable_path(), args) <= 0:
		push_error("Could not start again with --render-thread safe")
		return
	# Gone at once: a quit() would still let the other autoloads and the main
	# scene run (and start the battle) before the engine got round to it.
	OS.kill(OS.get_process_id())


## Whether this start should be replaced by one with --render-thread safe.
static func needs_restart(web: bool, method: String, on_render_thread: bool, args: PackedStringArray, keep: bool) -> bool:
	if web or keep or method != "gl_compatibility":
		return false
	if on_render_thread:
		return false  # (already drawing on the main thread)
	return not args.has("--render-thread")


## Whether this is the stand-in renderer (--headless, or --rendering-driver
## dummy: the tests) drawing on a thread of its own.
static func is_dummy_with_render_thread() -> bool:
	if RenderingServer.is_on_render_thread():
		return false
	return DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() == "dummy"


## Makes the stand-in renderer's mesh lists as long as a battle will need, now,
## so they never grow later. Its lists aren't safe from two threads: a new
## mesh's slot is taken on the thread that makes it (the main thread, a worker)
## while the render thread looks meshes up in the same list, and when the list
## grew it moved, so a lookup at that moment read freed memory: now and then a
## test lost a mesh's surface or crashed (signal 11, "The caller thread can't
## call propagate_notification()"). Made and freed on the render thread itself,
## the slots stay, and taking a free one doesn't move the list. The real
## renderers' lists are thread-safe and don't need it.
static func warm_dummy_meshes() -> void:
	RenderingServer.call_on_render_thread(_fill_and_free.bind(DUMMY_MESHES, DUMMY_MULTIMESHES))
	RenderingServer.force_sync()  # (nothing else makes a mesh till it's done)


static func _fill_and_free(meshes: int, multimeshes: int) -> void:
	var made: Array[RID] = []
	made.resize(meshes + multimeshes)
	for i in meshes:
		made[i] = RenderingServer.mesh_create()
	for i in multimeshes:
		made[meshes + i] = RenderingServer.multimesh_create()
	for rid in made:
		RenderingServer.free_rid(rid)
