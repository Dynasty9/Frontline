extends SceneTree
## Copied into an empty project by tracy_smoke.py. No game autoloads or assets.
## Keep the same camera and one mesh for the entire run. Write after sampling
## so even a slow console can't turn a print into a slow frame.

var _pre := 0
var _post := 0
var _draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _before_draw() -> void:
	_pre = Time.get_ticks_usec()


func _after_draw() -> void:
	_post = Time.get_ticks_usec()
	_draws += 1


func _run() -> void:
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	root.add_child(box)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position.z = 3.0
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-30, -45, 0)
	root.add_child(light)
	RenderingServer.frame_pre_draw.connect(_before_draw)
	RenderingServer.frame_post_draw.connect(_after_draw)
	for i in 24:
		await process_frame
	var rows := []
	for i in 180:
		var draws := _draws
		var start := Time.get_ticks_usec()
		box.rotation.y = i * 0.02
		await process_frame
		var end := Time.get_ticks_usec()
		rows.append([i, end - start, _pre - start, _post - _pre, end - _post, _draws - draws])
	for row: Array in rows:
		print("SMOKE,", ",".join(row))
	quit()
