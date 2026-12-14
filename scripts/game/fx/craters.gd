class_name Craters
extends RefCounted
## Shell craters as they look: a crater decal where the ground can't be dug
## (the terrain digs the bowl itself where it can), the grass scorched round
## it, and clods of earth that land round the rim once the thrown earth has
## come back down. Vfx owns the nodes and ticks this every frame.

## How many clods lie about at once (the oldest are taken up first).
const MAX_CLODS := 2400

## The effects these belong to: their nodes are its children.
var vfx: Vfx
var _late_clods: Array = []  # [pos, size, t] clods that land once the debris comes down
var _craters: Array = []
var _clods: MultiMeshInstance3D
var _clod_n := 0


func _init(owner: Vfx) -> void:
	vfx = owner


## Crater decal: churned dark soil in a bowl with a raised, broken rim. The
## normal map gives the bowl its depth from above; the albedo darkens the
## exposed earth.
static func paint(out: Dictionary) -> void:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(n, n, false, Image.FORMAT_RGB8)
	var fn := FastNoiseLite.new()
	fn.frequency = 0.08
	fn.fractal_octaves = 4
	var hgt := PackedFloat32Array()
	hgt.resize(n * n)
	for y in n:
		for x in n:
			var p := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var nz := fn.get_noise_2d(x, y)
			var r := p.length() * (1.0 + nz * 0.12)
			var bowl := -(1.0 - clampf(r / 0.72, 0.0, 1.0) ** 2) * 0.9
			var rim := exp(-pow((r - 0.8) / 0.11, 2.0)) * 0.45
			hgt[y * n + x] = bowl + rim + nz * 0.08
	for y in n:
		for x in n:
			var p2 := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var r2 := p2.length()
			var hx := hgt[y * n + mini(x + 1, n - 1)] - hgt[y * n + maxi(x - 1, 0)]
			var hy := hgt[mini(y + 1, n - 1) * n + x] - hgt[maxi(y - 1, 0) * n + x]
			var nv := Vector3(-hx * 3.0, -hy * 3.0, 1.0).normalized()
			nrm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
			var nz2 := fn.get_noise_2d(x * 2.0 + 50.0, y * 2.0)
			var inner := 1.0 - smoothstep(0.55, 0.8, r2)
			var a := clampf((1.0 - smoothstep(0.82, 1.0, r2 + nz2 * 0.15)), 0.0, 1.0)
			var v := lerpf(0.2, 0.11, inner) + nz2 * 0.03
			img.set_pixel(x, y, Color(v * 1.15, v * 0.95, v * 0.72, a * (0.75 + 0.25 * inner)))
	img.generate_mipmaps()
	nrm.generate_mipmaps()
	out["crater"] = img
	out["crater_nrm"] = nrm


## A permanent crater where a shell hit open ground, with clods of earth thrown around it.
func add(p: Vector3, size: float) -> void:
	if vfx.world and vfx.world.terrain and vfx.world.terrain.deform_img:
		# the ground mesh is dug out by the terrain heights: just the thrown clods and the scorched grass
		_late_clods.append([p, size, 0.9 + 0.35 * size])
		if vfx.world.atmo and vfx.world.atmo.grass:
			vfx.world.atmo.grass.scar(p, 0.9 + 0.95 * size, 1.0)
		return
	var d := 1.4 + 1.5 * size
	var dc := Decal.new()
	dc.texture_albedo = vfx.crater_tex
	dc.texture_normal = vfx.crater_nrm
	dc.size = Vector3(d, 1.2, d)
	dc.upper_fade = 0.3
	dc.lower_fade = 0.3
	dc.normal_fade = 0.2
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 190.0
	dc.distance_fade_length = 40.0
	dc.cull_mask = Res.GROUND_DECAL_LAYER
	vfx.add_child(dc)
	dc.global_position = Vector3(p.x, vfx.world.ground_y(p) if vfx.world else p.y, p.z)
	dc.rotation.y = randf() * TAU
	_craters.append(dc)
	if _craters.size() > 260:
		_craters.pop_front().queue_free()
	# the clods land once the thrown earth has come back down
	_late_clods.append([p, size, 0.9 + 0.35 * size])
	if vfx.world and vfx.world.atmo and vfx.world.atmo.grass:
		vfx.world.atmo.grass.scar(p, 0.9 + 0.95 * size, 1.0)


## A crater's clods round p (`size` its blast), in one shared MultiMesh.
func _add_clods(p: Vector3, size: float) -> void:
	if _clods == null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = Res.alpine_stone(1)
		mm.instance_count = MAX_CLODS
		mm.visible_instance_count = 0
		_clods = MultiMeshInstance3D.new()
		_clods.multimesh = mm
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 1.0
		_clods.material_override = m
		_clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		vfx.add_child(_clods)
	var mm2 := _clods.multimesh
	var cnt := int(12 + 16 * size * Settings.fx_mult())
	for i in cnt:
		var a := randf() * TAU
		# most close to the rim, a few thrown far out
		var r := (0.7 + 0.75 * size) * (randf_range(0.7, 1.6) if randf() < 0.75 else randf_range(1.6, 4.5))
		var s := randf_range(0.07, 0.22) * (0.7 + size * 0.4) * (1.0 if r < 3.0 * size else 0.6)
		var b := Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)).scaled(Vector3(0.68, 0.32, 0.46) * s)
		var slot := _clod_n % MAX_CLODS
		var cp := Vector3(p.x + cos(a) * r, 0.0, p.z + sin(a) * r)
		var gy: float = vfx.world.ground_y(cp) if vfx.world else p.y
		mm2.set_instance_transform(slot, Transform3D(b, Vector3(cp.x, gy + s * 0.045, cp.z)))
		var k := randf_range(0.7, 1.1)
		mm2.set_instance_color(slot, Color(0.21 * k, 0.16 * k, 0.115 * k))  # (wet earth, darker than the dry soil it lands on)
		_clod_n += 1
	mm2.visible_instance_count = mini(_clod_n, MAX_CLODS)


## Clods thrown up by a blast land once the debris comes down.
## Thrown earth comes down: each crater's clods land when their time is up.
func tick(dt: float) -> void:
	for i in range(_late_clods.size() - 1, -1, -1):
		var lc: Array = _late_clods[i]
		lc[2] -= dt
		if lc[2] <= 0.0:
			_add_clods(lc[0], lc[1])
			_late_clods.remove_at(i)
