extends UnitTest
## The clouds' map of the sky is drawn a strip a frame: a strip asked for in a
## frame that is never drawn (the window minimized) is still waited for, or the
## map is called whole with black in it.


## (without a screen, as the tests run, no frame is ever drawn)
func test_no_strip_is_passed_over_while_nothing_is_drawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var dome := CloudDome.new()
	tree.root.add_child(dome)
	var drawn := Engine.get_frames_drawn()
	dome.step(Vector3.ZERO, true, 1.0 / 30.0)
	var asked := [dome._rect.position, dome._rect.size, dome._strip]
	for i in 10:
		await tree.process_frame
		dome.step(Vector3.ZERO, true, 1.0 / 30.0)
	assert(Engine.get_frames_drawn() == drawn, "nothing is drawn meanwhile")
	assert([dome._rect.position, dome._rect.size, dome._strip] == asked, "it waits for the part it asked for")
	dome.queue_free()
