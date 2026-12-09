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


func _init() -> void:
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
