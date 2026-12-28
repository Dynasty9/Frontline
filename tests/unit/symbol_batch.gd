extends UnitTest
## SymbolBatch on its own: symbols grouped by atlas cell, each a quad over its
## cell, placed and tinted as asked; the pips in a batch of their own; a new
## refresh starting empty, and a rebuilt atlas dropping the old cells' quads.


func _atlas(w: int, h: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(w, h, false, Image.FORMAT_RGBA8))


func test_symbols_of_a_kind_share_a_batch_placed_and_tinted_as_asked() -> void:
	var b := SymbolBatch.new()
	var atlas := _atlas(128, 64)
	b.begin(atlas)
	b.add("inf", Rect2(64, 0, 64, 64), Vector2(100, 50), 32.0, Color(1, 1, 1, 0.5))
	b.add("inf", Rect2(64, 0, 64, 64), Vector2(200, 80), 40.0, Color(1, 1, 1, 1))
	b.add("armor", Rect2(0, 0, 64, 64), Vector2(10, 20), 32.0, Color(1, 1, 1, 1))
	eq(b._kinds.size(), 2, "one batch per atlas cell")
	var inf: Array = b._kinds["inf"]
	eq(inf[1], 2, "two infantry symbols")
	var buf: PackedFloat32Array = inf[2]
	var s := SymbolBatch.STRIDE
	eq([buf[s], buf[s + 3], buf[s + 5], buf[s + 7]], [40.0, 200.0, 40.0, 80.0], "the second sized and centred as asked")
	near(buf[11], 0.5, 0.001, "the first faded as asked")
	var uv: PackedVector2Array = (inf[0].mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	eq(uv[0], Vector2(0.5, 0.0), "its quad starts at its cell")
	eq(uv[2], Vector2(1.0, 1.0), "and ends at its cell's far corner")


func test_pips_batch_apart_and_a_refresh_starts_empty() -> void:
	var b := SymbolBatch.new()
	var atlas := _atlas(128, 64)
	b.begin(atlas)
	for i in 40:
		b.add_rect(Rect2(i * 5.0, 0, 4, 3), Color(1, 0, 0, 1))
	eq(b._plain[1], 40, "forty pips")
	var buf: PackedFloat32Array = b._plain[2]
	var s := SymbolBatch.STRIDE
	eq([buf[39 * s], buf[39 * s + 3], buf[39 * s + 5], buf[39 * s + 7]], [4.0, 197.0, 3.0, 1.5], "the last pip where it was put")
	b.add("inf", Rect2(0, 0, 64, 64), Vector2.ZERO, 32.0, Color.WHITE)
	b.begin(atlas)
	eq(b._plain[1], 0, "a new refresh has no pips")
	eq(b._kinds["inf"][1], 0, "and no symbols, but keeps its quads")
	b.begin(_atlas(256, 64))
	check(b._kinds.is_empty(), "a rebuilt atlas drops the old cells' quads")


func test_a_row_of_pips_is_the_rectangles_one_at_a_time() -> void:
	var colors := PackedColorArray([Color(0.92, 0.95, 0.9), Color(1, 0.32, 0.26), Color(0.32, 0.32, 0.3)])
	var one := SymbolBatch.new()
	var row := SymbolBatch.new()
	var atlas := _atlas(64, 64)
	one.begin(atlas)
	row.begin(atlas)
	# (enough squads to grow the buffer several times over)
	for squad in 30:
		var px := 13.25 + squad * 41.0
		var py := 200.5 - squad
		one.add_rect(Rect2(px - 0.5, py - 0.5, 5.0 * colors.size(), 4), Color(0, 0, 0, 0.6))
		row.add_rect(Rect2(px - 0.5, py - 0.5, 5.0 * colors.size(), 4), Color(0, 0, 0, 0.6))
		for pc: Color in colors:
			one.add_rect(Rect2(px, py, 4, 3), Color(pc.r, pc.g, pc.b, 0.7))
			px += 5.0
		row.add_row(Vector2(13.25 + squad * 41.0 + 2.0, py + 1.5), 5.0, Vector2(4, 3), colors, 0.7)
	eq(row._plain[1], one._plain[1], "as many rectangles")
	var a: PackedFloat32Array = one._plain[2]
	var b: PackedFloat32Array = row._plain[2]
	var worst := 0.0
	for i in int(one._plain[1]) * SymbolBatch.STRIDE:
		worst = maxf(worst, absf(a[i] - b[i]))
	near(worst, 0.0, 0.0001, "each where it was, its size and colour")
