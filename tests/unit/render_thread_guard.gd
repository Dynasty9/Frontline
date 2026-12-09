extends UnitTest
## When the game starts itself again to keep the OpenGL renderer drawing on the
## main thread (RenderThreadGuard): only OpenGL on the desktop, only once.

const Guard := preload("res://scripts/autoload/render_thread_guard.gd")


func test_only_opengl_on_the_desktop_with_a_drawing_thread_starts_again() -> void:
	var none := PackedStringArray()
	assert(Guard.needs_restart(false, "gl_compatibility", false, none, false), "OpenGL with a drawing thread starts again")
	assert(not Guard.needs_restart(false, "forward_plus", false, none, false), "Forward+ keeps its drawing thread")
	assert(not Guard.needs_restart(false, "mobile", false, none, false))
	assert(not Guard.needs_restart(false, "", false, none, false), "nor does headless")
	assert(not Guard.needs_restart(true, "gl_compatibility", false, none, false), "the browser is set to Safe already")
	assert(not Guard.needs_restart(false, "gl_compatibility", true, none, false), "already drawing on the main thread")
	assert(not Guard.needs_restart(false, "gl_compatibility", false, PackedStringArray(["--render-thread", "separate"]), false),
		"a thread model asked for on the command line is kept (and the restart can't loop)")
	assert(not Guard.needs_restart(false, "gl_compatibility", false, none, true), "FL_GL_RENDER_THREAD keeps the thread")
