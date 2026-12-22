extends MultiMeshInstance3D
## One draw call per belt. The contacting run travels backwards at ground speed.
var loop := Curve2D.new()
var phase := 0.0
var wheel_nodes: Array[Node3D] = []
var centers := PackedVector3Array()
var travel := PackedFloat32Array()
var shoe_width := 0.0
var printed_at := Vector3.INF
var printed_end := -1
var pitch := 0.0
var radii := PackedFloat32Array()
var half_thickness := 0.0
var turn_sign := 1.0
var rests_on_wheels := false
var free_spans := PackedVector2Array()
var dust: GeometryInstance3D
## What each road wheel bears on along the belt, worked out once: from the
## wheel (or fixed end) before it to the one after it, and whether the run
## beyond it sags to the next (a track with no return rollers).
var _from := PackedFloat32Array()
var _to := PackedFloat32Array()
var _sags := PackedByteArray()
## Where the shoes lie, worked out natively (TrackPose): a belt's every shoe is
## laid afresh each frame the tank moves, a millisecond a belt in script.
## Made as the belt first rolls, never in build(): a vehicle's model is built
## on a thread of its own, and the native library may only be used on the main one.
var _native: RefCounted
var _native_sought := false
var _colors := PackedColorArray()

func build(hull: PackedVector2Array, width: float, thickness: float, wheels: Array, unsupported_return: bool) -> void:
	shoe_width = width
	rests_on_wheels = unsupported_return
	loop.bake_interval = 0.07
	half_thickness = thickness * 0.5
	var middle := Vector2.ZERO
	for p in hull:
		loop.add_point(p)
		middle += p
	middle /= maxf(1.0, float(hull.size()))
	# The free spans of the return run between the rollers it rests on (each
	# as its two ends, nose first), which hang as VehicleTracks.shoes hangs
	# them; a longer run has rollers the outline leaves out.
	if not rests_on_wheels:
		for i in hull.size():
			var a := hull[i]
			var b := hull[(i + 1) % hull.size()]
			var span := absf(b.x - a.x)
			if span > 0.3 and span < VehicleTracks.SAG_SPAN and a.y + b.y > middle.y * 2.0 and absf(b.y - a.y) < 0.2 * span:
				free_spans.append(a if a.x < b.x else b)
				free_spans.append(b if a.x < b.x else a)
	# Geometry2D's lower edge runs toward +Z for a counterclockwise outline.
	turn_sign = -1.0 if Geometry2D.is_polygon_clockwise(hull) else 1.0
	for wheel: Node3D in wheels:
		if is_equal_approx(position.x, wheel.position.x):
			wheel_nodes.append(wheel)
			centers.append(wheel.position)
			radii.append(wheel.get_meta(&"radius"))
	travel.resize(centers.size())
	# Road wheels are stored nose to tail, then the fixed idler and sprocket.
	for i in centers.size() - 2:
		var prev := centers.size() - 2 if i == 0 else i - 1
		var next := centers.size() - 1 if i == centers.size() - 3 else i + 1
		_from.append(centers[prev].z)
		_to.append(centers[next].z)
		_sags.append(1 if rests_on_wheels and next == i + 1 and next < centers.size() - 2 else 0)
	var length := loop.get_baked_length()
	var count := roundi(length / (0.20 if rests_on_wheels else 0.166))
	pitch = length / count
	# The last wheel is the drive sprocket. One tooth engages one shoe,
	# so its effective rolling radius is set by the assembled belt.
	var teeth := int(wheel_nodes.back().get_meta(&"teeth", 0))
	if teeth > 0:
		radii[-1] = teeth * pitch / TAU
	var shoe := SurfaceTool.new()
	shoe.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color("51483d")
	var worn := Color("786e5d")
	var rubber := Color("302e29")
	# Steel the road wheels roll on and the ground wears is rubbed bright: the
	# inner face of each link or shoe and the guide horns' flanks.
	var rubbed := Color("8a857a")
	if rests_on_wheels:
		# A track without return rollers is the old Soviet single-pin steel
		# track (the T-55's): VehicleTracks' cast link with its grouser, the
		# hinge lugs that interleave with the next link's on the pin, and the
		# guide horn, polished bright by the road wheels it runs between.
		var link: Array = VehicleTracks._link(width, thickness, pitch, false, 0.0)
		_part(shoe, link[0], Transform3D.IDENTITY, steel, rubbed, Vector3.UP)
		_part(shoe, link[2], Transform3D.IDENTITY, worn)
		_finish(shoe, count, "single %.3f %.3f %.3f" % [width, thickness, pitch])
		return
	# Otherwise a western double-pin track (the Abrams' and Bradley's): each
	# shoe's body round its two pins with its two rubber pads; the end
	# connectors and the centre guide clamp the pins of the next shoe, so
	# they sit on the hinge between shoes. The projecting pin ends and the
	# pads give the silhouette a different shape on the bend. The running
	# surface meets the tyre; the centre guide passes between the paired
	# road wheels.
	# (`plain` is the same shoe with square edges, for its lighter versions, and
	# `heads` its pin heads as square studs: see _with_plain_levels)
	var plain := SurfaceTool.new()
	plain.begin(Mesh.PRIMITIVE_TRIANGLES)
	var heads := SurfaceTool.new()
	heads.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := Vector3(width * 0.92, thickness * 0.72, pitch * 0.91)
	_part(shoe, Res.box(body), Transform3D.IDENTITY, steel, rubbed, Vector3.UP)
	_part(plain, _square(body), Transform3D.IDENTITY, steel, rubbed, Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var pad := Vector3(width * 0.40, thickness * 0.30, pitch * 0.84)
		var xf := Transform3D(Basis(Vector3.UP,side * 0.09),Vector3(side * width * 0.226,-thickness * 0.45,0))
		_part(shoe,Res.box(pad),xf,rubber)
		_part(plain,_square(pad),xf,rubber)
		var end := Vector3(side * width * 0.47,0,pitch * 0.47)
		var connector := Vector3(width * 0.071,thickness * 0.64,pitch * 0.78)
		_part(shoe,Res.box(connector),Transform3D(Basis.IDENTITY,end),steel)
		_part(plain,_square(connector),Transform3D(Basis.IDENTITY,end),steel)
		var head := Res.cyl(thickness * 0.17,thickness * 0.19,width * 0.018,8)
		var stud := _square(Vector3(width * 0.018,thickness * HEAD * 0.88,thickness * HEAD * 0.88))  # (as wide as the round one looks)
		for pin: float in [-1.0,1.0]:
			var center := end + Vector3(side * width * 0.042,0,pin * pitch * 0.23)
			_part(shoe,head,Transform3D(Basis(Vector3.FORWARD,PI / 2),center),worn)
			_part(heads,stud,Transform3D(Basis.IDENTITY,center),worn)
	var base := PackedVector2Array([Vector2(-0.036,-pitch*0.27),Vector2(0.036,-pitch*0.27),Vector2(0.036,pitch*0.27),Vector2(-0.036,pitch*0.27)])
	var tip := PackedVector2Array([Vector2(-0.014,-pitch*0.11),Vector2(0.014,-pitch*0.11),Vector2(0.014,pitch*0.11),Vector2(-0.014,pitch*0.11)])
	var guide := VehicleModels.solid([VehicleModels.ring_y(base,thickness*0.32),VehicleModels.ring_y(tip,thickness*1.15)],"track_horn_%.3f_%.3f" % [pitch,thickness])
	for tool: SurfaceTool in [shoe, plain]:
		_part(tool,guide,Transform3D(Basis.IDENTITY,Vector3(0,0,pitch * 0.5)),steel,rubbed,Vector3.RIGHT)
	_finish(shoe, count, "double %.3f %.3f %.3f" % [width, thickness, pitch], plain, heads)


const SHOE_FLOATS := 16
## How wide a pin's head is, in thicknesses of the track.
const HEAD := 0.38
## How far off a shoe with square edges is, in thicknesses of the track: twice
## the bevel its body loses, as an edge's light goes with it.
const SQUARE_EDGES := 0.24
## Shoe meshes already made, by kind and size (see _finish).
static var _shoes := {}


## The shoe's material and the multimesh of `count` of them, posed. The shoe
## has lighter versions of its own: a belt is eighty-odd of them, a fifth of
## an Abrams' triangles, and from a few hundred metres off they were all drawn
## whole. Every belt of a size shares the one mesh. `plain` and `heads`: the
## double-pin shoe's plainer self (_with_plain_levels).
func _finish(shoe: SurfaceTool, count: int, key: String, plain: SurfaceTool = null, heads: SurfaceTool = null) -> void:
	var mesh: ArrayMesh = _shoes.get(key)
	if mesh == null:
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.metallic = 0.26
		mat.roughness = 0.83
		shoe.set_material(mat)
		shoe.index()
		mesh = ModelLod.with_levels(shoe.commit()) if plain == null else _with_plain_levels(shoe, plain, heads, half_thickness * 2.0)
		mesh.surface_set_material(0, mat)
		_shoes[key] = mesh
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = count
	for i in count:
		var shade := 0.85 + 0.15 * fposmod(i * 0.618, 1.0)
		_colors.append(Color(shade, shade, shade, 1))
	_pose()
	ShadowProxies.cast_copies_through_proxy(self)

## The shoe with two lighter versions the simplifier can't find. Most of its
## triangles are its boxes' bevelled edges, a centimetre across, and with every
## corner split at them the simplifier called a shoe without them 7 cm off, so
## to 56 m at High a tank's two belts drew three times its hull's triangles.
## First the bevels go and the round pin heads turn square, then the heads go
## too; of the simplifier's own, those lighter still follow. The square corners
## lie after the shoe's own, where only these two levels draw them.
static func _with_plain_levels(shoe: SurfaceTool, plain: SurfaceTool, heads: SurfaceTool, thickness: float) -> ArrayMesh:
	var arrays := shoe.commit_to_arrays()
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	importer.generate_lods(25.0, 60.0, [])
	var bare := _add_corners(arrays, plain)
	var studded := bare + _add_corners(arrays, heads)
	var levels := {thickness * SQUARE_EDGES: studded, thickness * HEAD: bare}
	for i in importer.get_surface_lod_count(0):
		var off := importer.get_surface_lod_size(0, i)
		var picked := importer.get_surface_lod_indices(0, i)
		if off > thickness * HEAD and picked.size() < bare.size():
			levels[off] = picked
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], levels)
	return out


## Puts a part's corners after those in `arrays`: its triangles over them.
static func _add_corners(arrays: Array, part: SurfaceTool) -> PackedInt32Array:
	part.index()
	var more := part.commit_to_arrays()
	var first := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	arrays[Mesh.ARRAY_VERTEX] = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array) + (more[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	arrays[Mesh.ARRAY_NORMAL] = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array) + (more[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	arrays[Mesh.ARRAY_COLOR] = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray) + (more[Mesh.ARRAY_COLOR] as PackedColorArray)
	var out := PackedInt32Array()
	for i: int in (more[Mesh.ARRAY_INDEX] as PackedInt32Array):
		out.append(first + i)
	return out


## A box with square edges (Res.box bevels them).
static func _square(size: Vector3) -> BoxMesh:
	var box := BoxMesh.new()
	box.size = size
	return box


## A part of the shoe in `color`; given a `rub` colour, its faces turned
## along `along` (either way, in the shoe's space) take that instead.
func _part(shoe: SurfaceTool, mesh: Mesh, xf: Transform3D, color: Color, rub := Color(0, 0, 0, 0), along := Vector3.UP) -> void:
	var triangles := Mats._flat(mesh,0)
	var points: PackedVector3Array = triangles[0]
	var normals: PackedVector3Array = triangles[1]
	for i in points.size():
		var n := xf.basis * normals[i]
		shoe.set_color(rub if rub.a > 0.0 and absf(n.normalized().dot(along)) > 0.6 else color)
		shoe.set_normal(n)
		shoe.add_vertex(xf * points[i])

func advance(distance: float, ground: Callable) -> void:
	phase = fposmod(phase + distance * turn_sign, loop.get_baked_length())
	var changed := not is_zero_approx(distance)
	for i in centers.size():
		var wheel := wheel_nodes[i]
		var center := centers[i]
		var radius := radii[i]
		wheel.rotation.x -= distance / radius
		if i >= centers.size() - 2:
			continue
		var sole := to_global(Vector3(0, center.y - radius - half_thickness * 2.0, center.z))
		var displacement := clampf((float(ground.call(sole)) - sole.y) / global_basis.y.y, -0.24, 0.24)
		changed = changed or absf(displacement - travel[i]) > 0.0001
		travel[i] = displacement
		wheel.position.y = center.y + displacement
	if changed:
		if not _native_sought:
			_seek_native()
		_pose()


func _seek_native() -> void:
	_native_sought = true
	if not ClassDB.class_exists("TrackPose"):
		return
	_native = ClassDB.instantiate("TrackPose")
	if not _native.call("set_run", loop.get_baked_points(), centers, free_spans, rests_on_wheels, pitch, _colors):
		_native = null


func print_ground(fx: Vfx, distance: float) -> void:
	if is_zero_approx(distance):
		return
	var end := centers.size() - 3 if distance > 0.0 else 0
	var contact := wheel_nodes[end].global_position
	if end != printed_end or not printed_at.is_finite() or Defs.flat(contact - printed_at).length_squared() > 4.0:
		printed_at = contact
		printed_end = end
	var delta := Defs.flat(contact - printed_at)
	var length := delta.length()
	var count := floori(length / pitch)
	if count > 0:
		var step := delta / length * pitch
		for i in count:
			printed_at += step
			printed_at.y = contact.y
			fx.tread_print(printed_at, -global_basis.z, shoe_width, pitch)


## Dust lifts where a shoe peels away from the soil. That end of the
## contact run changes on reversing, even on one side of a pivot turn.
func stir_dust(speed: float) -> void:
	if not dust:
		return
	var moving := absf(speed) > 0.65
	if moving:
		var i := centers.size() - 3 if speed > 0.0 else 0
		dust.position = Vector3(0, wheel_nodes[i].position.y - radii[i] + 0.05, centers[i].z)
	if moving != Vfx.is_emitting(dust):
		VehicleFx.set_dust(dust, moving)


func _point(offset: float) -> Vector2:
	var p := loop.sample_baked(fposmod(offset, loop.get_baked_length()))
	var top := smoothstep(0.18, 0.60, p.y)
	var lift := 0.0
	var sag := 0.0
	# The run on the ground follows the road wheels, blending into the two fixed
	# ends. The upper run stays on its rollers, so it needn't ask the wheels,
	# unless it has no rollers and rests on them.
	if top < 1.0 or rests_on_wheels:
		for i in _from.size():
			if p.x < _from[i] or p.x > _to[i]:
				continue
			var z := centers[i].z
			if p.x >= z and _sags[i] == 1:
				var span := _to[i] - z
				var fraction := (p.x - z) / span
				sag = 0.035 * span * sin(PI * fraction) * sin(PI * fraction)
			var edge := _from[i] if p.x < z else _to[i]
			lift += travel[i] * (1.0 - absf((p.x - z) / (edge - z)))
	# Over return rollers the run hangs about 2 cm a metre of free span.
	if top > 0.0:
		for j in range(0, free_spans.size(), 2):
			var a := free_spans[j]
			if p.x <= a.x:
				continue
			var b := free_spans[j + 1]
			if p.x < b.x:
				var fraction := (p.x - a.x) / (b.x - a.x)
				if absf(p.y - lerpf(a.y, b.y, fraction)) < 0.01:
					sag = 0.02 * (b.x - a.x) * sin(PI * fraction) * sin(PI * fraction)
					break
	p.y += lerpf(lift, lift - sag if rests_on_wheels else -sag, top)
	return p

## The exporter can sample the same rig without reading a GPU instance buffer.
func shoe_pose(index: int) -> Transform3D:
	var start := phase + index * pitch
	return _shoe_between(_point(start), _point(start + pitch))

func _shoe_between(a: Vector2, b: Vector2) -> Transform3D:
	var mid := (a + b) * 0.5
	var angle := atan2(a.y - b.y, b.x - a.x)
	return Transform3D(Basis(Vector3.RIGHT, angle), Vector3(0, mid.y, mid.x))

## The shoes as the renderer takes them, sent in one call: setting each shoe's
## transform was a call into the renderer a shoe.
func _pose() -> void:
	var shoes: PackedFloat32Array = _native.call("pose", phase, travel) if _native else _script_shoes()
	RenderingServer.multimesh_set_buffer(multimesh.get_rid(), shoes)


## TrackPose.pose in script, for a game without the native library (the
## browser's): each shoe's transform in three rows of four, then its colour.
func _script_shoes() -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(_colors.size() * SHOE_FLOATS)
	var a := _point(phase)
	var o := 0
	for color: Color in _colors:
		var b := _point(phase + (o / SHOE_FLOATS + 1) * pitch)
		# (_shoe_between's turn about the axle, from the way the shoe lies)
		var along := (b - a).normalized()
		buf[o] = 1.0
		buf[o + 5] = along.x
		buf[o + 6] = along.y
		buf[o + 7] = (a.y + b.y) * 0.5
		buf[o + 9] = -along.y
		buf[o + 10] = along.x
		buf[o + 11] = (a.x + b.x) * 0.5
		buf[o + 12] = color.r
		buf[o + 13] = color.g
		buf[o + 14] = color.b
		buf[o + 15] = color.a
		o += SHOE_FLOATS
		a = b
	return buf
