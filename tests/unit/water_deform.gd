extends UnitTest
## The water's deformation layer (WaterView): where it's laid, and what a wake hands it.

func test_layer_span_holds_while_the_camera_hovers() -> void:
	var nearby := WaterView.deform_span(60.0, 0.0)
	assert(WaterView.DEFORM_SPANS.has(nearby), "A span from the table")
	assert(nearby >= 60.0 * 2.4 + 80.0, "The layer takes in what the camera sees")
	assert(WaterView.deform_span(70.0, nearby) == nearby, "A little nearer or farther keeps the span")
	assert(WaterView.deform_span(55.0, nearby) == nearby, "A little nearer or farther keeps the span")
	assert(WaterView.deform_span(300.0, nearby) > nearby, "Pulled back past it, the layer grows")
	var far := WaterView.deform_span(300.0, 0.0)
	assert(WaterView.deform_span(40.0, far) < far, "Come in to half of it, the layer shrinks")
	assert(WaterView.deform_span(1e4, 0.0) == WaterView.DEFORM_SPANS[-1], "Never wider than the widest")


func test_layer_corner_moves_by_whole_texels() -> void:
	var look := Vector3(0.3, -0.7, -0.2).normalized()
	for step in 60:
		var eye := Vector3(123.4 + step * 0.037, 60.0, -45.6 + step * 0.051)
		var f := WaterView.deform_frame(eye, look, 256.0, 1024)
		var corner: Vector2 = f[0]
		var texel: float = f[1]
		assert(is_equal_approx(texel, 0.25))
		assert(absf(corner.x / texel - roundf(corner.x / texel)) < 1e-3 and absf(corner.y / texel - roundf(corner.y / texel)) < 1e-3, "The corner sits on a whole texel, so a wake doesn't shimmer as the camera pans")
		# where she looks at the water lies in the middle of the layer
		var reach := WaterView.deform_reach(eye, look)
		var at := Vector2(eye.x + look.x * reach, eye.z + look.z * reach)
		assert((at - corner - Vector2(128, 128)).length() < 1.0, "The layer is centred where the camera looks")


func test_low_camera_keeps_the_layer_close() -> void:
	# looking out level over the sea, the layer stays under the camera rather
	# than out at the horizon, where a texel would cover nothing worth drawing
	var reach := WaterView.deform_reach(Vector3(0, WaterMap.LEVEL + 10.0, 0), Vector3(0, -0.01, -1).normalized())
	assert(reach <= 10.0 * 3.0 + 80.0 + 0.01)
	assert(is_equal_approx(WaterView.deform_reach(Vector3(0, WaterMap.LEVEL + 50.0, 0), Vector3.DOWN), 50.0), "Straight down: the water under her")


func test_wake_sample_carries_what_the_layer_draws() -> void:
	var wk := WaterView.Wake.new()
	var stern := Vector3(10, 0, 20)
	var bow := Vector3(10, 0, 12)
	var side := Vector3(1, 0, 0)
	wk.start(stern, bow, side)
	wk.put(3, stern, bow, side, 12.0, 1.4, 40.0, 0.6)
	var a := 3 * WaterView.Wake.PER
	for i in WaterView.Wake.PER:
		var at := stern if i < 3 else bow
		assert(wk.verts[a + i] == Vector2(at.x, at.z), "The wash is laid from the stern, the arms from the bow")
		assert(wk.c0[(a + i) * 4] == 1.0 and wk.c0[(a + i) * 4 + 1] == 0.0, "Which way was starboard")
		assert(wk.c0[(a + i) * 4 + 2] == (0.0 if i < 3 else (-1.0 if i < 5 else 1.0)), "Which strip: the wash, the port arm, the starboard arm")
		assert(is_equal_approx(wk.c0[(a + i) * 4 + 3], 1.4), "Her half-beam")
		assert(wk.c1[(a + i) * 2] == 25.0 and is_equal_approx(wk.c1[(a + i) * 2 + 1], 0.6), "Her speed (capped) and how hard she's going")
		assert(wk.uvs[a + i].y == 12.0, "When it was laid")
	wk.commit()
	assert(wk.mesh.get_surface_count() == 1)
	var format := wk.mesh.surface_get_format(0)
	assert(format & Mesh.ARRAY_FORMAT_CUSTOM0 and format & Mesh.ARRAY_FORMAT_CUSTOM1, "The canvas shader reads the sample from the custom channels")
	assert(format & Mesh.ARRAY_FLAG_USE_2D_VERTICES, "Drawn on the layer's canvas")


func test_a_torpedo_leaves_a_track_and_no_bow_wave() -> void:
	var wk := WaterView.Wake.new()
	wk.under = true
	wk.put(3, Vector3(0, 0, 8), Vector3.ZERO, Vector3.RIGHT, 12.0, 0.35, 22.0, 0.8)
	var a := 3 * WaterView.Wake.PER
	for i in WaterView.Wake.PER:
		if i < 3:
			assert(wk.uvs[a + i].y == 12.0, "The wash is laid as a boat's is")
		else:
			assert(wk.uvs[a + i].y > 1e6, "The arms of the V are never laid: she runs under the water")


func test_surface_reads_the_layer_at_every_quality() -> void:
	for wq in 4:
		var w := WaterView.WATER_SHADER.replace("__WQ__", str(wq))
		assert(w.contains("uniform sampler2D deform_tex") and w.contains("dfm.g") and w.contains("dslope"), "The surface takes its wakes from the layer")
	assert(WaterView.WAKE_SHADER.contains("shader_type canvas_item") and WaterView.SPLASH_SHADER.contains("shader_type canvas_item"), "Wakes and splashes are drawn into the layer, not over the water")
	assert(not WaterView.PATCH_SHADER.contains("foam_tex"), "Only oil is still laid over the surface")
