extends UnitTest
## The script's shoes (the browser's: it has no native library) lie where the
## belt's shape, its wheels' travel and its sag put them. The script passes over
## what can't bear on a shoe, which comes out as asking everything of every shoe did.

const KINDS := ["tank", "old_tank"]  # on return rollers; resting on its road wheels


## track_belt.gd's _point as it was: every wheel and every free span asked of every shoe.
func _point_before(belt: Variant, offset: float) -> Vector2:
	var loop: Curve2D = belt.loop
	var centers: PackedVector3Array = belt.centers
	var spans: PackedVector2Array = belt.free_spans
	var p := loop.sample_baked(fposmod(offset, loop.get_baked_length()))
	var lift := 0.0
	var sag := 0.0
	for i in centers.size() - 2:
		var prev := centers.size() - 2 if i == 0 else i - 1
		var next := centers.size() - 1 if i == centers.size() - 3 else i + 1
		var z := centers[i].z
		if p.x >= centers[prev].z and p.x <= centers[next].z:
			if belt.rests_on_wheels and p.x >= z and next == i + 1 and next < centers.size() - 2:
				var span := centers[next].z - z
				var fraction := (p.x - z) / span
				sag = 0.035 * span * sin(PI * fraction) * sin(PI * fraction)
			var edge := centers[prev].z if p.x < z else centers[next].z
			lift += float(belt.travel[i]) * (1.0 - absf((p.x - z) / (edge - z)))
	for j in range(0, spans.size(), 2):
		var a := spans[j]
		var b := spans[j + 1]
		if p.x > a.x and p.x < b.x:
			var fraction := (p.x - a.x) / (b.x - a.x)
			if absf(p.y - lerpf(a.y, b.y, fraction)) < 0.01:
				sag = 0.02 * (b.x - a.x) * sin(PI * fraction) * sin(PI * fraction)
				break
	var top := smoothstep(0.18, 0.60, p.y)
	p.y += lerpf(lift, lift - sag if belt.rests_on_wheels else -sag, top)
	return p


func test_every_shoe_lies_where_it_did() -> void:
	var bumps := func(p: Vector3) -> float: return 0.12 * sin(p.z * 1.7 + p.x)
	for kind: String in KINDS:
		var model := VehicleModels.build(kind, 1, 2)
		add_child(model.root)
		check(not model.belts.is_empty(), kind + " has tracks")
		for belt: Variant in model.belts:
			for step: float in [0.0, 0.13, 0.07, -0.31, 2.4]:
				belt.advance(step, bumps)
				var start: float = belt.phase
				var pitch: float = belt.pitch
				var shoes: PackedFloat32Array = belt._script_shoes()
				var count: int = belt.multimesh.instance_count
				eq(shoes.size(), count * 16, kind + ": a transform and a shade a shoe")
				for i in count:
					var a := _point_before(belt, start + i * pitch)
					var b := _point_before(belt, start + (i + 1) * pitch)
					near(belt._point(start + i * pitch), a, 0.00001, "%s: shoe %d's hinge" % [kind, i])
					var was: Transform3D = belt._shoe_between(a, b)
					var o := i * 16
					var now := Transform3D(Vector3(shoes[o], shoes[o + 4], shoes[o + 8]), Vector3(shoes[o + 1], shoes[o + 5], shoes[o + 9]),
						Vector3(shoes[o + 2], shoes[o + 6], shoes[o + 10]), Vector3(shoes[o + 3], shoes[o + 7], shoes[o + 11]))
					near(now.origin, was.origin, 0.00001, "%s: shoe %d's place" % [kind, i])
					for axis in 3:
						near(now.basis[axis], was.basis[axis], 0.0005, "%s: shoe %d's turn" % [kind, i])
					var shade := 0.85 + 0.15 * fposmod(i * 0.618, 1.0)
					near(Vector3(shoes[o + 12], shoes[o + 13], shoes[o + 14]), Vector3.ONE * shade, 0.00001, "%s: shoe %d's shade" % [kind, i])
					eq(shoes[o + 15], 1.0, "%s: shoe %d is solid" % [kind, i])
		model.root.free()
