extends UnitTest
## A map painted in place (scars, wear, craters) reaches the graphics card a
## few layers a frame (TerrainTexture.flush). What bakes from it (GroundCache)
## is told once the layer is there, with the part of it that was marked, and
## not before: a tile baked in between read the old map and kept it.

var _told: Array[Rect2i] = []


func test_a_layer_says_what_was_marked_once_it_is_uploaded() -> void:
	var img := Image.create(TerrainTexture.TILE * 2, TerrainTexture.TILE * 2, false, Image.FORMAT_R8)
	var tex := TerrainTexture.new(img)
	tex.uploaded.connect(func(rect: Rect2i) -> void: _told.append(rect))
	tex.mark_dirty(Rect2i(10, 10, 4, 4))
	tex.mark_dirty(Rect2i(20, 30, 2, 2))
	eq(_told.size(), 0, "nothing told while only marked")
	tex.flush(4)
	eq(_told.size(), 1, "one layer marked, one told")
	eq(_told[0], Rect2i(10, 10, 12, 22), "the marks within it, merged")
	_told.clear()
	# (across a layer's edge: each layer tells its own part, border sample and all)
	var t := TerrainTexture.TILE
	tex.mark_dirty(Rect2i(t - 2, 5, 4, 1))
	tex.flush(4)
	eq(_told.size(), 2, "both layers told")
	var whole := Rect2i()
	for r in _told:
		check(r.has_area(), "a told part is somewhere")
		whole = r if not whole.has_area() else whole.merge(r)
	eq(whole, Rect2i(t - 2, 5, 4, 1), "together, what was marked")
	_told.clear()
	tex.flush(4)
	eq(_told.size(), 0, "nothing left to tell")
