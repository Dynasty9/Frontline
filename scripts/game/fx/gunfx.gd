class_name GunFx
extends Node3D
## Gunfire, drawn on the GPU: tracers, muzzle flashes, the smoke and brass a
## gun throws out, and what a round does to whatever it hits - earth spurting
## up, stone chips and grit, sandbag dust, splinters, leaves, sparks off
## steel, a splash. Each kind of thing is one MultiMesh drawn in one call: a
## shot writes a few instances into a ring and the vertex shader flies them
## from there (drag, gravity, wind, coming down on the ground), so nothing is
## moved from script once it has been spawned, however heavy the fire.

## Muzzle look per weapon sound, roughly to life: a rifle's flash is a hand's
## breadth of flame, a .50's a forearm's, an autocannon's a man's height.
## [flash radius, flame length, flame width, flash life, light, smoke, brass
## size (0: none), recoil kick, tracer share, tracer speed, tracer width]
const MUZZLE := {
	"pistol": [0.07, 0.15, 0.07, 0.03, 0.4, 0.12, 0.75, 0.55, 0.0, 380.0, 0.025],
	"rifle": [0.1, 0.3, 0.11, 0.035, 0.8, 0.22, 1.0, 1.0, 0.3, 800.0, 0.045],
	"smg": [0.09, 0.22, 0.09, 0.03, 0.6, 0.18, 0.85, 0.65, 0.15, 420.0, 0.04],
	"mg": [0.14, 0.42, 0.15, 0.04, 1.0, 0.35, 1.0, 0.85, 0.65, 780.0, 0.055],
	"minigun": [0.17, 0.55, 0.16, 0.03, 1.0, 0.3, 0.9, 0.3, 0.8, 820.0, 0.05],
	"hmg": [0.26, 0.8, 0.28, 0.045, 1.8, 0.7, 1.6, 1.3, 0.5, 850.0, 0.075],
	"gmg": [0.22, 0.38, 0.24, 0.05, 1.3, 0.8, 0.0, 1.0, 0.0, 240.0, 0.04],
	"ac": [0.5, 1.4, 0.5, 0.06, 2.6, 1.3, 2.1, 1.0, 0.8, 950.0, 0.1],
}
## Tracer colours: a burning red for the Coalition's rounds, a hotter orange
## for the Rebels' (green Soviet-pattern tracer read as a laser on screen),
## a hot orange for anyone else's. Kept below white: blown out, a streak
## loses its hot head and reads as a beam.
const TRACER_COLS := [Color(1.0, 0.2, 0.03, 4.0), Color(1.0, 0.36, 0.04, 3.6)]
const TRACER_HOT := Color(1.0, 0.45, 0.14, 8.5)
const STREAK := Color(1.0, 0.92, 0.78, 0.55)  # a round without a tracer, close by
const HOT := Color(1.0, 0.58, 0.24, 1.0)
## A muzzle flash's light in the volumetric fog, by day and by night (see Fx.BURST_FOG).
const MUZZLE_FOG := Vector2(0.5, 6.0)
const BRASS := Color(0.74, 0.52, 0.2, 1.0)
const LINK := Color(0.2, 0.2, 0.19, 1.0)  # a belt's steel links, blackened

var world: World
var vfx: Vfx
var now := 0.0  # the effects clock: game time, as the shaders see it
var shots := 0
var last_tracer := false  # whether the last round flown was a tracer
var _dt := 1.0 / 60.0
var _mats: Array[ShaderMaterial] = []
var _sorted: Array[MultiMeshInstance3D] = []  # see-through layers, sorted as if at the camera's focus
var _tr: Ring  # tracers, and the faint streak of the odd round without one
var _fl: Ring  # muzzle flashes and flames, glints where rounds strike steel
var _pf: Ring  # smoke, dust, spray, mist
var _sp: Ring  # sparks
var _gr: Ring  # grit: earth, stone, sand and splinters flung out fast, smeared by their speed
var _ch: Ring  # clods, chips, splinters, leaves
var _ej: Ring  # curved curtains of earth, animated entirely on the GPU
var _ld: Ring  # the dust a shell leaves hanging over the ground, long after its cloud is gone
var _br: Ring  # brass, which lies where it falls a good while
var _mk: Ring  # the marks rounds leave: pocks in walls, holes in the earth
var _lights: Array = []  # [light, energy]
var _light_i := 0


## A fixed number of instances, written round and round: the oldest one goes
## when a new one is wanted.
class Ring:
	var mm: MultiMesh
	var mi: MultiMeshInstance3D
	var i := 0

	func put(xf: Transform3D, col: Color, cd: Color) -> void:
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, col)
		mm.set_instance_custom_data(i, cd)
		i += 1
		if i >= mm.instance_count:
			i = 0


func _ready() -> void:
	# (before anything else this frame, so what's spawned now starts now)
	process_priority = -100
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var fx := Settings.fx_mult()
	_tr = _ring(quad, TRACER_SHADER, int(480 * maxf(fx, 0.6)), true, 0.6)
	_fl = _ring(quad, FLASH_SHADER, 200, true, 0.8)
	_pf = _ring(quad, PUFF_SHADER, int(3200 * maxf(fx, 0.5)), true, 0.0)
	_sp = _ring(quad, SPARK_SHADER, int(700 * maxf(fx, 0.5)), true, 0.7)
	_gr = _ring(quad, SPARK_SHADER.replace("blend_add", "blend_mix"), int(1400 * maxf(fx, 0.5)), true, 0.1)
	(_gr.mi.material_override as ShaderMaterial).set_shader_parameter("grit", true)
	_ch = _ring(_shard_mesh(), CHUNK_SHADER, int(1100 * maxf(fx, 0.5)), false, 0.0)
	var curtain := PlaneMesh.new()
	curtain.orientation = PlaneMesh.FACE_Z
	curtain.size = Vector2.ONE
	curtain.subdivide_depth = 8
	var ejecta_shader: Shader = load("res://scripts/shaders/blast_ejecta.gdshader")
	_ej = _ring(curtain, ejecta_shader.code, int(180 * maxf(fx, 0.5)), true, 0.15)
	(_ej.mi.material_override as ShaderMaterial).set_shader_parameter("noise_tex", vfx.noise_tex)
	_br = _ring(box, "", 700, false, 0.0, box, (_ch.mi.material_override as ShaderMaterial))
	# (a ring of its own: a barrage's flying earth and smoke would overwrite
	# the shared puffs' ring in seconds, and the haze would blink out)
	_ld = _ring(quad, PUFF_SHADER, int(900 * maxf(fx, 0.5)), true, -0.05)
	var mark_shader: Shader = load("res://scripts/shaders/bullet_mark.gdshader")
	_mk = _ring(quad, mark_shader.code, int(600 * maxf(fx, 0.5)), true, -0.2)
	for m in [_fl, _pf, _ld]:
		(m.mi.material_override as ShaderMaterial).set_shader_parameter("noise_tex", vfx.noise_tex)
	copy_lighting()
	for i in (0 if Vfx.gl else 10):  # (no lights in the browser build: see Fx)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.66, 0.34)
		l.light_energy = 0.0
		l.light_specular = 0.25
		l.omni_attenuation = 1.6
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = MUZZLE_FOG.y  # (a flash blooms in mist, haze and smoke: set by the light, see light())
		l.visible = false
		l.add_to_group(&"fx_light")
		l.set_meta(&"air_flash", true)  # (AirLights hears of its flashes as they happen)
		add_child(l)
		_lights.append([l, 0.0])


## A broken bit of anything: a lump with no two faces square to each other,
## which CHUNK_SHADER stretches into a clod, a chip, a splinter or a leaf.
## (A box, tumbling, reads as confetti.)
static func _shard_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7411
	var pts := PackedVector3Array()
	# two rings of five and a point at each end, every one knocked off true
	pts.append(Vector3(rng.randf_range(-0.12, 0.12), 0.5, rng.randf_range(-0.12, 0.12)))
	for ring in 2:
		var y := 0.2 - 0.42 * ring
		for i in 5:
			var a := (float(i) + 0.5 * ring) / 5.0 * TAU + rng.randf_range(-0.25, 0.25)
			var r := rng.randf_range(0.36, 0.5)
			pts.append(Vector3(cos(a) * r, y + rng.randf_range(-0.09, 0.09), sin(a) * r))
	pts.append(Vector3(rng.randf_range(-0.1, 0.1), -0.5, rng.randf_range(-0.1, 0.1)))
	var tris := PackedInt32Array()
	for i in 5:
		var j := (i + 1) % 5
		tris.append_array(PackedInt32Array([0, 1 + j, 1 + i, 1 + i, 1 + j, 6 + i, 1 + j, 6 + j, 6 + i, 11, 6 + i, 6 + j]))
	# flat faces: each triangle its own corners and normal
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	for t in range(0, tris.size(), 3):
		var a3 := pts[tris[t]]
		var b3 := pts[tris[t + 1]]
		var c3 := pts[tris[t + 2]]
		var n := (c3 - a3).cross(b3 - a3).normalized()
		if n.dot(a3 + b3 + c3) < 0.0:
			var sw := b3
			b3 = c3
			c3 = sw
			n = -n
		vs.append_array(PackedVector3Array([a3, b3, c3]))
		ns.append_array(PackedVector3Array([n, n, n]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _ring(mesh: Mesh, code: String, cap: int, see_through: bool, sort_bias: float, share_mesh: Mesh = null, share_mat: ShaderMaterial = null) -> Ring:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = share_mesh if share_mesh else mesh
	mm.instance_count = cap
	# Every instance starts spent. The Compatibility renderer hands a new
	# MultiMesh whatever its memory last held, and the ones not fired yet
	# drew from it: a white shape at the map's middle, which came and went as
	# other meshes were made. (Forward+ clears it; this makes them agree.)
	var spent := PackedFloat32Array()
	spent.resize(cap * (12 + 4 + 4))  # transform, colour, custom data
	spent.fill(0.0)
	mm.buffer = spent
	# (the instances carry flight data, not transforms: the box is the map)
	var big := AABB(Vector3(-MapDims.HALF - 300.0, -100.0, -MapDims.HALF - 300.0), Vector3((MapDims.HALF + 300.0) * 2.0, 400.0, (MapDims.HALF + 300.0) * 2.0))
	mm.custom_aabb = big
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = big
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := share_mat
	if mat == null:
		var sh := Shader.new()
		sh.code = code
		mat = ShaderMaterial.new()
		mat.shader = sh
		_mats.append(mat)
	mi.material_override = mat
	if see_through:
		mi.sorting_use_aabb_center = false
		mi.set_meta("bias", sort_bias)
		_sorted.append(mi)
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	var r := Ring.new()
	r.mm = mm
	r.mi = mi
	return r


## Copies the sun and sky light the smoke is lit by (Vfx.apply_lighting).
func copy_lighting() -> void:
	if vfx == null or vfx.smoke_mat == null:
		return
	var pm := _pf.mi.material_override as ShaderMaterial
	for k: String in ["sun_dir", "sun_col", "sun_energy", "amb_col", "amb_energy"]:
		var v = vfx.smoke_mat.get_shader_parameter(k)
		if v != null:
			pm.set_shader_parameter(k, v)
	pm.set_shader_parameter("wind", Fires.WIND)
	(_gr.mi.material_override as ShaderMaterial).set_shader_parameter("light", vfx.fragment_light)
	(_ej.mi.material_override as ShaderMaterial).set_shader_parameter("light", vfx.fragment_light)


func stats_text() -> String:
	return "shots %d" % shots


## When a thing spawned now starts on the effects clock: the server fires
## during the physics step, before this frame's clock has moved on.
func _t0() -> float:
	return now + (_dt if Engine.is_in_physics_frame() else 0.0)


func _process(dt: float) -> void:
	var _t0u := Time.get_ticks_usec()
	_dt = dt
	now += dt
	for m in _mats:
		m.set_shader_parameter("now", now)
	var fd := 0.0
	if world.cam and world.cam.cam.current:
		fd = world.cam.cam.global_position.distance_to(world.cam.focus_pos)
	(_tr.mi.material_override as ShaderMaterial).set_shader_parameter("focus_d", fd)
	# the see-through layers sort against the other smoke and flames as if
	# they stood where the camera is looking
	if world.cam:
		var cp := world.cam.cam.global_position
		var d0 := cp.length()
		var df := cp.distance_to(world.cam.focus_pos)
		for mi in _sorted:
			mi.sorting_offset = d0 - df + float(mi.get_meta("bias"))
	for e in _lights:
		if float(e[1]) > 0.0:
			e[1] = float(e[1]) * exp(-dt * 38.0) - dt * 0.5
			var l: OmniLight3D = e[0]
			if float(e[1]) <= 0.02:
				e[1] = 0.0
				l.visible = false
			else:
				l.light_energy = e[1]
	world.vp("gunfx", _t0u)


func _air() -> AirLights:
	return world.atmo.air.lights if world.atmo and world.atmo.air else null


func ground_y(p: Vector3) -> float:
	return world.ground_y(p)


static func _jit(r: float) -> Vector3:
	return Vector3(randf_range(-r, r), randf_range(-r, r), randf_range(-r, r))


# --- the primitives -------------------------------------------------------------

## A glowing streak flying from `from` to `to`: `length` of it lit at once,
## `speed` metres a second. col.a is its brightness.
func tracer(from: Vector3, to: Vector3, col: Color, length := 6.0, width := 0.04, speed := 520.0, delay := 0.0, ignition := 0.0) -> void:
	if from.distance_squared_to(to) < 0.0025 or speed <= 0.0:
		return
	_tr.put(Transform3D(Basis(to - from, Vector3(length, width, speed), Vector3.ZERO), from), col, Color(_t0() + delay, ignition, randf(), 0.0))
	var air := _air()
	if air:
		air.tracer(from, to, col, length, speed, _t0() + delay, ignition)


## A burst of light facing the camera (a muzzle seen end-on, a glint).
func flash(p: Vector3, radius: float, life: float, col: Color, delay := 0.0) -> void:
	_fl.put(Transform3D(Basis(Vector3.ZERO, Vector3(radius, 0.0, 0.0), Vector3.ZERO), p), col, Color(_t0() + delay, maxf(life, _dt * 1.6), randf(), 0.0))


## A tongue of flame thrown out along `axis` (its length), `width` across.
func flame(p: Vector3, axis: Vector3, width: float, life: float, col: Color, delay := 0.0) -> void:
	_fl.put(Transform3D(Basis(axis, Vector3(width, 0.0, 1.0), Vector3.ZERO), p), col, Color(_t0() + delay, maxf(life, _dt * 1.6), randf(), 0.0))


## A puff of smoke, dust, spray or mist. v: its speed at birth, which drag
## eats away; r0/r1: its radius at birth and at the end; rise: how fast it
## climbs on its own (smoke) and grav how fast it falls back (thrown earth,
## water); wind_k: how much the wind carries it; heat: for how many seconds
## it's still burning gas, glowing before it cools into smoke.
func puff(p: Vector3, v: Vector3, r0: float, r1: float, life: float, col: Color, drag := 2.0, rise := 0.0, grav := 0.0, wind_k := 1.0, delay := 0.0, heat := 0.0) -> void:
	# (as chunk(): a colour chosen by eye, brought into the linear light
	# Forward+ shades in, or all smoke and dust draws pale as chalk)
	if not Vfx.gl:
		var a := col.a
		col = col.srgb_to_linear()
		col.a = a
	_pf.put(Transform3D(Basis(v, Vector3(r0, r1, drag), Vector3(rise, wind_k, heat)), p), col, Color(_t0() + delay, life, randf(), grav))


## A hot spark flying off on `v`, smeared along its path, gone when it
## comes down to floor_y.
func spark(p: Vector3, v: Vector3, life: float, col: Color, width := 0.012, streak := 0.02, drag := 1.2, grav := 9.8, floor_y := -100.0, delay := 0.0) -> void:
	_sp.put(Transform3D(Basis(v, Vector3(streak, width, drag), Vector3(grav, floor_y, 0.0)), p), col, Color(_t0() + delay, life, randf(), 0.0))


## A grain of earth, grit or a splinter flung off fast, smeared along its
## path (as spark(), but solid and dark).
func grit(p: Vector3, v: Vector3, life: float, col: Color, width := 0.02, streak := 0.03, drag := 1.2, floor_y := -100.0, delay := 0.0) -> void:
	_gr.put(Transform3D(Basis(v, Vector3(streak, width, drag), Vector3(9.8, floor_y, 0.0)), p), col, Color(_t0() + delay, life, randf(), 0.0))


## A bit of something knocked off and thrown (a box `ext` big, tumbling at
## `spin`), lying where it lands on floor_y until `life` is up. Brass is
## metal and lies about longer (its own ring); the rest is earth, stone, wood.
func chunk(p: Vector3, v: Vector3, ext: Vector3, life: float, col: Color, floor_y: float, spin := 12.0, drag := 0.3, delay := 0.0, brass := false) -> void:
	# (an instance's colour is taken as it stands: Forward+ works in linear
	# light, so a colour chosen by eye has to be brought there first, or every
	# clod comes out pale as chalk)
	if not Vfx.gl:
		col = col.srgb_to_linear()
	(_br if brass else _ch).put(Transform3D(Basis(v, Vector3(1.0, spin, drag), ext), p), Color(col.r, col.g, col.b, 1.0 if brass else 0.0), Color(_t0() + delay, life, randf(), floor_y))


## Fragments are mostly dark, fast flecks, not a spray of burning stars.
## Shared instance rings animate the flight and delayed landing puffs entirely
## on the GPU, including on WebGL; a barrage creates no per-fragment nodes.
func blast_fragments(p: Vector3, size: float, kind: String, ground: bool, detail: float, cloud: BlastFlipbooks.Blast = null) -> void:
	var q := Settings.fx_mult() * detail
	var k := sqrt(maxf(size, 0.1))
	var n := int((28.0 if kind == "frag" else 54.0 * k) * q)
	var gy := ground_y(p)
	for i in n:
		var a := randf() * TAU
		var y := randf_range(0.08 if ground else -0.75, 0.9)
		var h := sqrt(1.0 - y * y)
		var dir := Vector3(cos(a) * h, y, sin(a) * h)
		var speed := randf_range(24.0, 65.0) * k
		grit(p + Vector3(0, 0.08, 0), dir * speed, randf_range(0.16, 0.38), Color(0.22, 0.21, 0.19, 0.85), 0.012 * k, 0.007, 1.4, gy)
	if kind != "fuel":
		# A few of the casing's splinters show for an instant, white-hot.
		for i in int((7.0 if kind == "frag" else 13.0 * k) * q):
			var a := randf() * TAU
			var y := randf_range(0.03 if ground else -0.7, 0.75)
			var h := sqrt(1.0 - y * y)
			spark(p + Vector3(0, 0.1, 0), Vector3(cos(a) * h, y, sin(a) * h) * randf_range(26.0, 62.0) * k, randf_range(0.08, 0.22), Color(1.0, 0.42, 0.1, 0.42), 0.014 * k, 0.007, 2.6, 9.8, gy)
	if kind != "fuel" and detail >= 0.5:
		# Embers: burning grains of the charge and the earth it lit, lobbed up
		# out of the fire and hanging a moment as they go from yellow to red.
		for i in int((5.0 if kind == "frag" else 14.0 * k) * q):
			var a := randf() * TAU
			var out := randf_range(0.6, 3.2) * k
			spark(p + Vector3(0, 0.3 * k, 0) + _jit(0.3 * k), Vector3(cos(a) * out, randf_range(2.5, 7.5) * k, sin(a) * out), randf_range(0.5, 1.2), Color(1.0, 0.38, 0.08, 0.5), 0.028 * k, 0.006, 1.8, 5.0, gy, randf_range(0.0, 0.12))
	if not ground or detail < 0.5:
		return
	if kind == "he" and size >= 0.9:
		_smoking_debris(p, size, q, gy)
		# The blast wave runs out along the ground ahead of the cloud, lifting
		# the dust off it in a ring that is gone in a second.
		var wave_n := int(16.0 * q)
		for i in wave_n:
			var angle := (float(i) + randf()) / float(wave_n) * TAU
			var outward := Vector3(cos(angle), 0.0, sin(angle))
			var at := p + outward * 0.8 * k
			at.y = ground_y(at) + 0.12
			puff(at, outward * randf_range(15.0, 22.0) * k, 0.3 * k, randf_range(0.8, 1.15) * k, randf_range(0.7, 1.05), Color(SOIL.r, SOIL.g, SOIL.b, 0.2), 4.2, 0.05, 0.0, 0.3)
		# And when the cloud has gone, the charge's smoke still hangs and drifts.
		var heavy := size >= 2.0
		for i in int((7.0 if heavy else 5.0) * q):
			# (out of the top of the cloud, and carried no faster than it is)
			var late := randf_range(0.7, 1.6)
			# (and the colour of the smoke it came out of, not a white ball beside it)
			puff(p + Vector3(0, randf_range(1.2, 3.0) * k, 0) + _jit(0.5 * k) + Fires.WIND * (late * 0.5), Vector3(0, 0.6, 0) + _jit(0.35), 0.9 * k, randf_range(2.0, 3.0) * k * (1.4 if heavy else 1.0), randf_range(11.0, 18.0) if heavy else randf_range(5.0, 8.5), Color(0.36, 0.33, 0.29, 0.14 if heavy else 0.12), 1.0, 0.3, 0.0, 1.0, late)
	# A burning vehicle throws fragments, but its fuel cloud does not drive
	# the same dense fountain of soil as a shell detonating in the ground.
	var earth := 0.5 if kind == "fuel" else 1.0
	# A low, fast skirt joins the rising cloud to the ground; drag quickly
	# spends its initial impulse. Reuse the shared smoke ring, even in a barrage.
	for i in int(10.0 * q * earth):
		var angle := float(i) / maxf(floor(10.0 * q * earth), 1.0) * TAU + randf_range(-0.15, 0.15)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var skirt_k := k * (0.45 if kind == "frag" else (0.52 if size < 0.75 else 1.0))
		var at := p + outward * 0.4 * skirt_k
		at.y = ground_y(at) + 0.18 * skirt_k
		var velocity := outward * randf_range(7.0, 11.0) * skirt_k
		var wall_angle := 0.0
		var clearance := 0.0
		if cloud and cloud.face_count:
			var travel := at - p + velocity / 3.5 + Fires.WIND * 0.35 * 1.8
			var face := cloud.skirt_face(Vector2(travel.x, travel.z), 1.4 * skirt_k, at.y - cloud.mesh.global_position.y)
			if face != Vector4.ZERO:
				wall_angle = -(atan2(face.y, face.x) + TAU)
				clearance = face.z - (at.x - p.x) * face.x - (at.z - p.z) * face.y
		puff(at, velocity, 0.22 * skirt_k, 1.4 * skirt_k, randf_range(1.2, 1.8), Color(SOIL.r, SOIL.g, SOIL.b, 0.26), 3.5, 0.12, clearance, 0.35, 0.0, wall_angle)
	var earth_color := Color(0.25, 0.19, 0.13, 1.0)  # (warm and solid: thin and dark over grass it read as foliage)
	# Custom MultiMesh colors have no source_color conversion. Match the
	# authored dark soil in Forward+'s linear output and Compatibility's sRGB.
	if not Vfx.gl:
		earth_color = earth_color.srgb_to_linear()
	var jets := int((5.0 if kind == "frag" else 9.0) * q * earth)
	for i in jets:
		var azimuth := (float(i) / maxf(float(jets), 1.0) + randf_range(-0.045, 0.045)) * TAU
		var up := 0.97 if i == 0 else randf_range(0.42, 0.92)
		var radial := sqrt(1.0 - up * up)
		var velocity := Vector3(cos(azimuth) * radial, up, sin(azimuth) * radial) * randf_range(12.0, 25.0) * (0.55 if kind == "frag" else k) * sqrt(earth)
		var width := randf_range(0.7, 1.4) * k * (0.55 if kind == "frag" else 1.0) * sqrt(earth)
		_ej.put(Transform3D(Basis(velocity, Vector3(width, randf_range(1.3, 2.3), gy), Vector3.ZERO), p), earth_color, Color(_t0(), randf_range(0.55, 0.85), randf(), 0.0))
	if kind == "he" and size >= 0.8:
		_earth_column(p, size, q, gy, earth_color)
		_hanging_dust(p, size, q, gy)
	# Resolve slower clods' landing positions at spawn; scheduling dust on
	# the same clock keeps it after the landing without a per-frame update.
	for i in int((7.0 if kind == "frag" else 18.0 * k) * q * earth):
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(3.0, 7.0), randf_range(4.0, 9.0), sin(a) * randf_range(3.0, 7.0)) * k * sqrt(earth)
		var s := randf_range(0.035, 0.1) * k
		var floor_y := gy
		var t := 0.0
		var at := p
		# Match CHUNK_SHADER's exponential drag, then refine for the height
		# where this clod will land rather than assuming a flat map.
		for refine in 2:
			var lo := log(1.0 + 0.3 * v.y / 9.8) / 0.3
			var hi := 8.0
			for step in 12:
				t = (lo + hi) * 0.5
				var reach := (1.0 - exp(-0.3 * t)) / 0.3
				var y := p.y + 0.08 - 9.8 / 0.3 * t + (v.y + 9.8 / 0.3) * reach
				if y > floor_y + s * 0.35:
					lo = t
				else:
					hi = t
			at = p + Vector3(v.x, 0.0, v.z) * ((1.0 - exp(-0.3 * t)) / 0.3)
			floor_y = ground_y(at)
		chunk(p + Vector3(0, 0.08, 0), v, Vector3(s, s * 0.7, s * 1.3), t + 3.0, SOIL_GRIT, floor_y, 18.0, 0.3)
		puff(Vector3(at.x, floor_y + 0.06, at.z), Vector3.UP * 0.35, 0.06 * k, 0.35 * k, 0.9, Color(SOIL.r, SOIL.g, SOIL.b, 0.22), 2.0, 0.0, 0.0, 0.6, t)


## How fast earth must leave the ground to climb `height` metres against
## the drag the ejecta and puff shaders give it (speed fading as exp(-drag t),
## gravity undamped): found by halving, as there's no closed form, and
## kept (to a quarter metre) since a barrage asks the same few again and again.
static var _speeds := {}
static func _launch_speed(height: float, drag: float) -> float:
	var key := Vector2i(roundi(height * 4.0), roundi(drag * 100.0))
	var known: float = _speeds.get(key, -1.0)
	if known >= 0.0:
		return known
	height = key.x * 0.25
	var lo := 1.0
	var hi := 120.0
	for i in 18:
		var v := (lo + hi) * 0.5
		# (the top of its climb: where what's left of its speed equals gravity's pull)
		var t0 := 0.0
		var t1 := 12.0
		for j in 14:
			var t := (t0 + t1) * 0.5
			if v * exp(-drag * t) > 9.8 * t:
				t0 = t
			else:
				t1 = t
		var top := v * (1.0 - exp(-drag * t0)) / drag - 4.9 * t0 * t0
		if top < height:
			lo = v
		else:
			hi = v
	_speeds[key] = (lo + hi) * 0.5
	return (lo + hi) * 0.5


## A shell bursting in the ground throws its crater up as a column: a dark,
## dense fountain of earth standing far taller than the dust round its foot
## (ten metres and more for a field gun's shell), its sheets peeling off as
## they climb, the top opening and leaning off on the wind. Then it comes
## back down: the heavy earth first, in sheets off the top, then a long rain
## of grit and clods pattering down out of it for a second or two. That
## climb and fall is what tells the eye how much ground went up.
func _earth_column(p: Vector3, size: float, q: float, gy: float, earth_color: Color) -> void:
	var k := sqrt(maxf(size, 0.1))
	# (no two alike: some shells throw a tall narrow spike, some a squat bush)
	var tall := randf_range(0.8, 1.2)
	var height := 6.5 * pow(size, 0.95) * tall
	var lean := Fires.WIND * 0.12 + _jit(0.06)
	lean.y = 0.0
	const SHEET_DRAG := 0.55
	var sheets := int((5.0 + 3.0 * k) * q)
	for i in sheets:
		var a := randf() * TAU
		# the core goes straight up; the sheets round it splay out
		var splay := randf_range(0.02, 0.14 if i < 3 else 0.32) / tall
		var dir := (Vector3(cos(a) * splay, 1.0, sin(a) * splay) + lean).normalized()
		var top := height * (randf_range(0.85, 1.0) if i < 3 else randf_range(0.45, 0.85))
		var v := dir * _launch_speed(top, SHEET_DRAG) / maxf(dir.y, 0.5)
		var width := randf_range(0.9, 1.6) * k * (1.15 if i < 3 else 1.0)
		var life := randf_range(2.3, 3.1) * (0.8 + 0.2 * k)
		var shade := earth_color * randf_range(0.75, 1.05)
		shade.a = randf_range(0.8, 0.95)
		_ej.put(Transform3D(Basis(v, Vector3(width, SHEET_DRAG, gy), Vector3.ZERO), p + _jit(0.2 * k)), shade, Color(_t0(), life, randf(), randf_range(0.45, 0.6)))
	# Sheets of loose earth climb with it and come down off the top, wider
	# and softer than the column, and settle as dust where they land.
	const FALL_DRAG := 0.7
	for i in int((5.0 + 4.0 * k) * q):
		var a := randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a)) * randf_range(0.6, 2.6) * k
		var top := height * randf_range(0.5, 0.95)
		var v := out + Vector3.UP * _launch_speed(top, FALL_DRAG) + lean * 10.0
		var col := Color(SOIL_GRIT.r, SOIL_GRIT.g, SOIL_GRIT.b, randf_range(0.42, 0.6))
		puff(p + Vector3(0, 0.4 * k, 0), v, 0.45 * k, randf_range(1.2, 1.9) * k, randf_range(2.4, 3.2), col, FALL_DRAG, 0.0, 9.8, 0.6, randf_range(0.0, 0.08))
	# And the rain of grit out of it: thrown up with the column, falling back
	# through and round it, still coming down after the column has thinned.
	# (dark: grit's colour goes to the shader as it stands, and a soil colour
	# chosen by eye draws as pale streaks in Forward+'s linear light; short
	# streaks, or the falling grit reads as rain)
	var grit_col := SOIL_GRIT * 0.7 if Vfx.gl else (SOIL_GRIT * 0.7).srgb_to_linear()
	grit_col.a = 0.9
	for i in int((16.0 + 14.0 * k) * q):
		var a := randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a)) * randf_range(0.5, 3.5) * k
		var v := out + Vector3.UP * _launch_speed(height * randf_range(0.4, 1.0), 0.8) + lean * 10.0
		grit(p + Vector3(0, 0.2, 0) + _jit(0.3 * k), v, randf_range(2.2, 3.4), grit_col, randf_range(0.025, 0.045) * k, 0.015, 0.8, gy, randf_range(0.0, 0.1))


## When the column has fallen and the cloud has gone, its finest dust is
## still in the air: a pale brown veil over the crater that the wind carries
## off and thins over half a minute. A barrage leaves the field under a haze
## of it, as the eye expects of ground that has been shelled.
func _hanging_dust(p: Vector3, size: float, q: float, gy: float) -> void:
	var k := sqrt(maxf(size, 0.1))
	var heavy := size >= 2.0
	for i in int((5.0 + 3.0 * size) * q):
		var a := randf() * TAU
		var r := randf_range(0.5, 3.5) * k
		var at := Vector3(p.x + cos(a) * r, gy + randf_range(0.6, 2.8) * k, p.z + sin(a) * r)
		var life := randf_range(18.0, 30.0) * (1.2 if heavy else 1.0)
		var col := Color(SOIL.r * 0.92, SOIL.g * 0.92, SOIL.b * 0.92, randf_range(0.13, 0.2))
		var late := randf_range(0.6, 1.8)
		_ld_puff(at, Vector3(cos(a), 0.0, sin(a)) * randf_range(0.3, 0.9) + Vector3.UP * 0.25, 1.4 * k, randf_range(3.8, 5.8) * k * (1.3 if heavy else 1.0), life, col, 0.6, 0.06, late)


## A puff in the long-lived dust's own ring (puff() for the rest).
func _ld_puff(p: Vector3, v: Vector3, r0: float, r1: float, life: float, col: Color, drag: float, rise: float, delay: float) -> void:
	if not Vfx.gl:
		var a := col.a
		col = col.srgb_to_linear()
		col.a = a
	_ld.put(Transform3D(Basis(v, Vector3(r0, r1, drag), Vector3(rise, 1.0, 0.0)), p), col, Color(_t0() + delay, life, randf(), 0.0))


## The bigger pieces a shell throws out of the ground go off in long arcs,
## each trailing the dust and smoke that streams off it, and thump down well
## clear of the crater. All of it is laid out now and left to the GPU: the
## piece, a glow on it while it's hot, and its trail as puffs timed along the
## path it will fly.
func _smoking_debris(p: Vector3, size: float, q: float, gy: float) -> void:
	var k := sqrt(maxf(size, 0.1))
	const DRAG := 0.3
	var from := p + Vector3(0, 0.15, 0)
	for i in int(clampf(1.0 + 1.6 * size, 2.0, 5.0) * q):
		var a := randf() * TAU
		var up := randf_range(0.5, 0.9)
		var h := sqrt(1.0 - up * up)
		var v := Vector3(cos(a) * h, up, sin(a) * h) * randf_range(10.0, 17.0) * k
		var vt := Vector3(0, -9.8 / DRAG, 0)
		var t := 0.0
		var at := from
		var floor_y := gy
		var fade := randf_range(0.5, 0.9)
		while t < 2.8:
			t += 0.1
			at = from + vt * t + (v - vt) * ((1.0 - exp(-DRAG * t)) / DRAG)
			if at.y < gy - 2.0 or (at.y < gy + 1.5 and at.y <= ground_y(at) + 0.05):
				floor_y = ground_y(at)
				break
			puff(at, _jit(0.25), 0.08 * k, randf_range(0.3, 0.46) * k, randf_range(1.3, 2.0), Color(0.47, 0.42, 0.35, 0.55 * exp(-t * fade)), 2.0, 0.2, 0.0, 0.8, t)
		var s := randf_range(0.07, 0.13) * k
		chunk(from, v, Vector3(s, s * 0.7, s * 1.2), t + 6.0, Color(0.2, 0.17, 0.13), floor_y, 13.0, DRAG)
		spark(from, v, minf(t, randf_range(0.45, 0.8)), Color(1.0, 0.42, 0.1, 0.42), 0.017 * k, 0.008, DRAG, 9.8, floor_y)
		puff(Vector3(at.x, floor_y + 0.08, at.z), Vector3.UP * 0.5, 0.1 * k, 0.6 * k, 1.1, Color(SOIL.r, SOIL.g, SOIL.b, 0.3), 2.0, 0.0, 0.0, 0.6, t)


## A flash lighting up what's round it for a moment (the same gun firing
## again keeps its light).
func light(p: Vector3, energy: float, rng_m: float) -> void:
	if Settings.fx_mult() < 0.5:
		return
	# (the gun's own smoke and the air round it catch the flash, in the browser too)
	var air := _air()
	if air:
		air.flash(p, HOT, energy * (vfx.fire_light if vfx else 1.0), rng_m * 1.5, 38.0)
	if _lights.is_empty():
		return  # (the browser build: no lights)
	var e: Array = []
	for x in _lights:
		if float(x[1]) > 0.0 and (x[0] as OmniLight3D).global_position.distance_squared_to(p) < 4.0:
			e = x
			break
	if e.is_empty():
		e = _lights[_light_i]
		_light_i = (_light_i + 1) % _lights.size()
	var l: OmniLight3D = e[0]
	var k := vfx.fire_light if vfx else 1.0
	# (a muzzle's bloom in the air: a glint by day, a small glow after dark)
	l.light_volumetric_fog_energy = lerpf(MUZZLE_FOG.x, MUZZLE_FOG.y, darkness())
	e[1] = maxf(float(e[1]), energy * k)
	l.global_position = p
	l.omni_range = rng_m
	l.light_energy = e[1]
	l.visible = true


# --- guns --------------------------------------------------------------------------

const SMOKE := Color(0.62, 0.61, 0.58)  # propellant smoke
const SOIL := Color(0.6, 0.53, 0.42)  # dry earth thrown up as dust (fine dust shows paler than the ground)
const SOIL_GRIT := Color(0.3, 0.25, 0.18)


## A round leaving a muzzle at p, fired along dir. What you really see is a
## flash a hand's breadth across that's gone in a frame - a hot core and a
## short jet of flame, split into petals by the flash hider (or thrown out
## sideways by a heavy gun's muzzle brake) - the burning gas that follows the
## round out, glowing for an instant and cooling to a breath of smoke, a
## moment's light on what's round it, the case spinning out of the ejection
## port, and dust blown up off the ground under a gun fired low. A mounted
## gun passes its receiver (`breech`), where its cases and, belt-fed, their
## links leave it; `brass` false keeps them inside (a coaxial gun's).
func muzzle(p: Vector3, dir: Vector3, kind: String, cam_d: float, breech := Vector3.INF, brass := true) -> void:
	shots += 1
	var m: Array = MUZZLE.get(kind, MUZZLE.rifle)
	var fx := Settings.fx_mult()
	var rk := minf(read_k(cam_d), 2.6)  # (a flash is a light: it reads sooner than dust)
	var fr: float = m[0] * rk * 1.5
	var fl: float = m[1] * rk * 1.3
	var fw: float = m[2] * rk
	var life: float = m[3] * 1.4  # (held two frames: one reads as a flicker)
	var s: float = m[5]
	var k := randf_range(0.75, 1.3)
	if cam_d < 3.5:
		return  # (a gun fired from right by the lens: its flash would only blot the view)
	flame(p, dir * fl * randf_range(0.6, 1.4), fw * k, life, HOT)
	# (close in, a flash this size and bright fills the view: it's the
	# flame that should read, the flash only light round it)
	flash(p + dir * fr * 0.5, fr * k * (0.55 if cam_d < 30.0 else 0.8), life * 0.8, HOT)
	# a white-hot core where the gas leaves the bore, the heart of the flash
	flash(p + dir * fr * 0.2, fr * k * 0.45, life * 0.5, Color(1.0, 0.86, 0.62, 1.0))
	if cam_d > 140.0:
		return
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	if fl > 0.7:
		# a heavy gun's muzzle brake throws the gas out to the sides
		var sl := fl * randf_range(0.3, 0.45)
		flame(p + dir * 0.03, (side + dir * 0.35).normalized() * sl, fw * 0.6, life * 0.8, HOT)
		flame(p + dir * 0.03, (-side + dir * 0.35).normalized() * sl, fw * 0.6, life * 0.8, HOT)
	else:
		# the flash hider's prongs split it into a star of petals, never twice
		# the same: three or four, turned any way, each its own length
		var r0 := randf() * TAU
		var np := 3 + int(randf() < 0.5)
		for i in np:
			var pd := (dir + side.rotated(dir, r0 + i * TAU / float(np) + randf_range(-0.3, 0.3)) * randf_range(0.5, 0.9)).normalized()
			flame(p, pd * fl * randf_range(0.2, 0.5), fw * randf_range(0.3, 0.5), life * 0.6, HOT)
	if cam_d < 90.0:
		light(p + dir * 0.3, float(m[4]) * 2.2, 4.0 + float(m[4]) * 4.0)
	if cam_d < 110.0 and randf() < fx:
		# the gas behind the round: burning for an instant, then smoke
		puff(p + dir * 0.05, dir * randf_range(2.0, 4.0) * sqrt(s) + _jit(0.2), 0.02 + 0.03 * s, 0.08 + 0.22 * s, randf_range(0.35, 0.6), Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.3 + 0.15 * minf(s, 1.5)), 8.0, 0.15, 0.0, 0.5, 0.0, 0.03 + 0.03 * s)
		if randf() < 0.75:
			# the haze that hangs round a gun and builds over a burst
			puff(p + dir * 0.25 * sqrt(s), dir * randf_range(0.6, 1.4) * sqrt(s) + _jit(0.15), 0.03 + 0.06 * s, (0.35 + 0.6 * s) * randf_range(0.8, 1.2) * sqrt(rk), randf_range(1.8, 3.0), Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.1 + 0.07 * minf(s, 1.5)), 2.5, 0.25)
	if s >= 0.6 and cam_d < 110.0 and randf() < fx:
		# a heavy gun's blast: a thick grey cloud out of the muzzle that hangs
		puff(p + dir * 0.4, dir * randf_range(3.0, 5.0) + _jit(0.3), 0.15 * s, (0.7 + 0.5 * s) * sqrt(rk), randf_range(1.6, 2.6), Color(SMOKE.r, SMOKE.g, SMOKE.b, 0.22), 4.0, 0.25)
	var gy := ground_y(p)
	var fd := Defs.flat(dir)
	if cam_d < 100.0 and p.y - gy < (0.5 if fl < 0.7 else 1.6) and fd.length() > 0.3 and randf() < 0.6 * fx:
		# fired low, the blast lifts the dust off the ground in front
		fd = fd.normalized()
		puff(Vector3(p.x, gy + 0.08, p.z) + fd * 0.4 * sqrt(s), fd * randf_range(1.5, 3.0) * sqrt(s) + Vector3(0, 0.2, 0), 0.06 + 0.06 * s, (0.35 + 0.5 * s) * randf_range(0.8, 1.2), randf_range(1.4, 2.2), Color(SOIL.r, SOIL.g, SOIL.b, 0.22), 2.6, 0.1)
	var bs: float = m[6]
	if bs > 0.0 and brass and cam_d < (48.0 if not breech.is_finite() else 60.0 + 12.0 * bs) and randf() < fx:
		var right := side
		var bv := right * randf_range(1.8, 3.0) + Vector3(0, randf_range(1.6, 2.6), 0) - dir * randf_range(0.2, 0.9)
		var port := p - dir * (0.35 + 0.1 * bs) + right * 0.05
		if breech.is_finite():
			# out of the receiver's port, kicked clear to the right and up (a
			# heavy gun's cases drop out underneath and tumble off the deck)
			port = breech + right * 0.06 * bs
			bv = (right * randf_range(1.4, 2.6) + Vector3(0, randf_range(0.8, 2.0), 0)) / sqrt(bs) - dir * randf_range(0.1, 0.5)
		chunk(port, bv, Vector3(0.011, 0.011, 0.04) * bs * 2.4 * sqrt(rk), randf_range(16.0, 26.0), BRASS, gy, 26.0 / sqrt(bs), 0.4, 0.0, true)
		if breech.is_finite() and kind in ["mg", "hmg"] and randf() < 0.6:
			# the belt's link, freed as its round is stripped, falls out the left
			chunk(breech - right * 0.05 * bs, -right * randf_range(0.6, 1.4) + Vector3(0, randf_range(0.2, 0.8), 0), Vector3(0.02, 0.004, 0.012) * bs, randf_range(12.0, 20.0), LINK, gy, 18.0, 0.5, 0.0, true)


## How much bigger than life a flash or a strike is drawn at `cam_d` metres
## from the camera: true size within 22 m, three times at 45 m, the
## battle camera's usual distance (four at most), or a rifle's flash and the dust of a round going
## in are a pixel or two and the firefight can't be seen.
static func read_k(cam_d: float) -> float:
	return clampf(1.0 + (cam_d - 22.0) / 11.0, 1.0, 4.0)


## 0 by day, 1 at night (from how much a fire lights up its surroundings).
func darkness() -> float:
	return clampf(((vfx.fire_light if vfx else 0.8) - 0.8) / 1.8, 0.0, 1.0)


## The round in flight: one in so many is a tracer, in its side's colour - a
## bright streak at night, a dimmer, shorter one by day (the others can't be
## seen at all). Returns how long the round takes to get there.
func round_flight(from: Vector3, to: Vector3, kind: String, team: int, cam_d: float) -> float:
	var m: Array = MUZZLE.get(kind, MUZZLE.rifle)
	var speed: float = m[9]
	var dist := from.distance_to(to)
	last_tracer = randf() < float(m[8])
	if kind == "gmg":
		_grenade_round(from, to, flight_time(kind, dist))
	elif not last_tracer and float(m[8]) > 0.0 and cam_d < 90.0:
		# the rest of the belt has no tracer, but near the eye a round still
		# shows as a faint pale flick through the air (the shock and heat
		# shimmer of it going by), enough to see where every round went
		var v := dist / maxf(flight_time(kind, dist), 0.001)
		tracer(from, to, STREAK, v * 0.014, float(m[10]) * 0.6, v, 0.0, 3.0)
	elif last_tracer:
		var col: Color = TRACER_COLS[team] if team >= 0 and team < TRACER_COLS.size() else TRACER_HOT
		var dark := darkness()
		# (by day a tracer is still plain to see, a hot orange-red dash going
		# away; it's at dusk and after that it turns into a streak of light)
		col.a *= lerpf(1.0, 0.55, dark)  # (in the dark a bright one burns out white on the eye: dimmer keeps it red)
		# (lit for the length it covers while the eye holds it, a sixtieth or so)
		# (what the eye holds of it: the ground it covers in most of a frame, a dim
		# fading trail behind the bright head, so it can be followed from the
		# gun to where it strikes rather than jumping across the view)
		var lit := 0.06 * lerpf(1.25, 1.0, dark) * randf_range(0.85, 1.15) * (1.6 if kind == "minigun" else 1.0)
		var ign := 6.0 if kind in ["rifle", "mg", "hmg", "minigun"] else 0.0
		var cart: Array = Ballistics.CARTRIDGES.get(Ballistics.sound_cart(kind), [])
		if cart.is_empty() or dist < ARC_MIN:
			if not cart.is_empty():
				speed = dist / maxf(Ballistics.time(cart, dist), 0.001)  # (its mean speed over the distance)
			tracer(from, to, col, speed * lit, float(m[10]), speed, 0.0, ign)
		else:
			_tracer_arc(cart, from, to, col, lit, float(m[10]), ign)
	return flight_time(kind, dist)


## Past this far a tracer is drawn as the curve it flies, not a straight line.
const ARC_MIN := 150.0
const ARC_STEP := 150.0
const ARC_MOST := 4


## A tracer flown out along its real curve: up over the straight line
## from muzzle to strike (the gunner held high for the range, and the round
## rises and falls back onto it), slowing as the air takes its speed, and
## dark once its compound has burned out (a 5.56 mm tracer at ~800 m, a .50's
## at ~1.6 km: the round flies on unseen). A few straight pieces, each
## leaving where and when the last one gets to.
func _tracer_arc(cart: Array, from: Vector3, to: Vector3, col: Color, lit: float, width: float, ign: float) -> void:
	var dist := from.distance_to(to)
	var dir := (to - from) / dist
	var burn: float = cart[3]
	var seen := minf(dist, burn) if burn > 0.0 else dist
	var n := clampi(ceili(seen / ARC_STEP), 1, ARC_MOST)
	var top := Ballistics.height(cart, dist)
	var a := from
	var ta := 0.0
	for i in n:
		var x := seen * float(i + 1) / float(n)
		var b := from + dir * x + Vector3.UP * (Ballistics.height(cart, x) - top * x / dist)
		var tb := Ballistics.time(cart, x)
		var v := a.distance_to(b) / maxf(tb - ta, 0.001)
		tracer(a, b, col, v * lit, width, v, ta, ign if i == 0 else 0.0)
		a = b
		ta = tb


## How long a round of this gun's look takes to go `dist` metres (what the eye
## is shown: its burst waits for it, see Combat): slowing as it goes
## (Ballistics), a little over a second to a rifle's 800 m.
static func flight_time(kind: String, dist: float) -> float:
	var cart: Array = Ballistics.CARTRIDGES.get(Ballistics.sound_cart(kind), [])
	if not cart.is_empty():
		return minf(Ballistics.time(cart, dist), 2.5)
	var m: Array = MUZZLE.get(kind, MUZZLE.rifle)
	return minf(dist / float(m[9]), 2.5)


## A 40 mm grenade from a grenade machine gun has no tracer, but it's slow and
## fat enough to be seen: a dark blur lobbing out to where it bursts, a little
## above the straight line (it drops a hand's breadth or two over its range).
const GRENADE_ROUND := Color(0.025, 0.027, 0.02, 1.0)  # (linear: near black against the sky or the ground)
func _grenade_round(from: Vector3, to: Vector3, t: float) -> void:
	if t < 0.02:
		return
	# (the throw that comes down on `to` after t under gravity; the shader's
	# drag, at its least, takes a hair off the speed)
	var v := (to - from) / t + Vector3(0, 9.8 * t * 0.5, 0)
	grit(from, v * 1.004, t + _dt, GRENADE_ROUND, 0.045, 0.004, 0.05)


## An aircraft's decoy flares. Each dispenser under the wings kicks out a
## stick of pellets of magnesium and Teflon, down and out to the side. They
## leave at the aircraft's own speed, but they're light for their size, so
## the air stops them in a second or two and they sink, white-hot, for three
## or four seconds. The smoke they burn into is dense and white, and it hangs
## where they were, a great drooping arc behind the aircraft for each pellet,
## spreading and drifting on the wind long after the flares have gone out.
## The pellets fly on the spark shader's own path (drag, then a slow fall),
## and the trail is laid along that same path, each puff born as the pellet
## passes.
const DECOY_DRAG := 2.0  # (1/s: a pellet sinks at about 5 m/s once the air has it)
const DECOY_HEAD := Color(1.0, 0.96, 0.88, 1.0)
const DECOY_SMOKE := Color(0.9, 0.9, 0.88, 0.62)
const DECOY_PELLETS := 3  # a stick from each side


## Where something light thrown from o at v0 is t seconds on, and how fast
## it's going, when the air slows it at `k` (1/s) as it falls: SPARK_SHADER's
## path, so smoke laid along it is laid where the spark is drawn.
static func drag_at(o: Vector3, v0: Vector3, k: float, t: float) -> Vector3:
	var vt := Vector3(0, -9.8 / k, 0)
	return o + vt * t + (v0 - vt) * ((1.0 - exp(-k * t)) / k)


static func drag_vel(v0: Vector3, k: float, t: float) -> Vector3:
	var vt := Vector3(0, -9.8 / k, 0)
	return vt + (v0 - vt) * exp(-k * t)


func decoys(at: Vector3, vel: Vector3, cam_d: float) -> void:
	var fly := Defs.flat(vel)
	var back := -fly.normalized() if fly.length() > 1.0 else Vector3.ZERO
	var side := back.cross(Vector3.UP) if back != Vector3.ZERO else Vector3.RIGHT
	# (puffs closer together near the camera; fewer on low effects settings)
	var gap := clampf(cam_d / 120.0, 1.1, 3.0) / maxf(Settings.fx_mult(), 0.5)
	for s: float in [-1.0, 1.0]:
		for i in DECOY_PELLETS:
			var d := i * 0.11 + randf() * 0.03 + (0.05 if s > 0.0 else 0.0)
			# (where the aircraft is when this one goes: it fired a moment ago)
			var o := at + vel * d + side * s * 2.2 + Vector3(0, -0.6, 0)
			var kick := (Vector3.DOWN * 0.9 + side * s * (0.75 + randf() * 0.35) + back * 0.15 + _jit(0.2)).normalized()
			var v0 := vel + kick * randf_range(28.0, 38.0)
			var burn := randf_range(2.8, 3.8)
			flash(o, 1.6, 0.07, HOT, d)
			spark(o, v0, burn, DECOY_HEAD, 0.55, 0.012, DECOY_DRAG, 9.8, -100.0, d)
			# the trail: a puff wherever the pellet has gone `gap` metres on
			var t := 0.02
			var n := 0
			while t < burn and n < 70:
				var p := drag_at(o, v0, DECOY_DRAG, t)
				var v := drag_vel(v0, DECOY_DRAG, t)
				var fade := 1.0 - smoothstep(0.75, 1.0, t / burn)  # (thinner as it burns out)
				var c := DECOY_SMOKE
				c.a *= fade
				puff(p, v * 0.06, 0.6 + 0.12 * t, randf_range(2.4, 3.4), randf_range(13.0, 18.0), c, 2.5, 0.22, 0.0, 1.0, d + t, 0.09)
				t += clampf(gap / maxf(v.length(), 1.0), 0.004, 0.25)
				n += 1


## A white phosphorus round bursting (a mortar's smoke round): the burster
## throws the phosphorus out in burning lumps, each arcing up and out and
## falling back, white-hot and trailing a thick rope of white smoke behind
## it, the "octopus"; the ropes thicken and run together into the cloud
## (the smoke screen the round leaves, Projectile "smoke"), while lumps
## that have come down go on burning in the grass for a while.
const WP_DRAG := 1.3
const WP_SMOKE := Color(0.95, 0.95, 0.93, 0.72)
const WP_HEAD := Color(1.0, 0.97, 0.9, 1.0)
func wp_burst(p: Vector3, cam_d: float) -> void:
	var gy := ground_y(p)
	flash(p + Vector3(0, 0.8, 0), 3.6, 0.09, WP_HEAD)
	light(p + Vector3(0, 1.5, 0), 5.0, 22.0)
	# (the burst itself: a dense white ball, a little dirt)
	for i in 6:
		puff(p + Vector3(0, 0.6, 0) + _jit(0.6), _jit(4.0) + Vector3(0, 3.0, 0), 0.8, randf_range(3.5, 4.5), randf_range(7.0, 10.0), WP_SMOKE, 3.0, 0.3, 0.0, 1.0, 0.0, 0.05)
	var q := Settings.fx_mult()
	var arms := int(round(13.0 * clampf(q, 0.5, 1.0)))
	var gap := clampf(cam_d / 110.0, 0.8, 2.5) / maxf(q, 0.5)
	for a in arms:
		var yaw := TAU * (a + randf() * 0.7) / arms
		var el := randf_range(0.45, 1.25)  # (rad: from low and flat to steep)
		var v0 := Vector3(cos(yaw) * cos(el), sin(el), sin(yaw) * cos(el)) * randf_range(16.0, 30.0)
		var o := p + Vector3(0, 0.5, 0)
		# (phosphorus burns till it's gone: a lump is alight all the way down,
		# and goes on burning where it lands)
		var land := 0.1
		while land < 4.0 and drag_at(o, v0, WP_DRAG, land).y > gy:
			land += 0.05
		spark(o, v0, land, WP_HEAD, 0.16, 0.02, WP_DRAG, 9.8, -100.0, 0.0)
		var t := 0.03
		var n := 0
		while t < land and n < 24:
			var c := WP_SMOKE
			c.a *= 1.0 - 0.5 * t / land
			puff(drag_at(o, v0, WP_DRAG, t), drag_vel(v0, WP_DRAG, t) * 0.05, 0.3 + 0.08 * t, randf_range(1.6, 2.4), randf_range(8.0, 12.0), c, 2.5, 0.35, 0.0, 1.0, t, 0.08)
			t += clampf(gap / maxf(drag_vel(v0, WP_DRAG, t).length(), 1.0), 0.01, 0.2)
			n += 1
		if land < 4.0:
			var down := drag_at(o, v0, WP_DRAG, land)
			down.y = gy + 0.08
			var glow := randf_range(5.0, 9.0)
			spark(down, Vector3(0, 0.001, 0), glow, WP_HEAD, 0.1, 0.0, 1.0, 0.0, -100.0, land)
			var wisp := WP_SMOKE
			wisp.a = 0.4
			for j in 3:
				puff(down + Vector3(0, 0.2, 0), Vector3(0, 0.6, 0), 0.2, randf_range(0.8, 1.3), randf_range(5.0, 7.0), wisp, 2.0, 0.5, 0.0, 1.0, land + j * glow / 3.0, 0.0)


## What a round does to what it hit (Fx.HIT_*), at p, `back` pointing back
## along its path, `cal` its weight (1: a rifle round), shown after `delay`
## (when it gets there). Real ones are small and quick: a fast cone of fine
## stuff blown out of the hole, dense for an instant, grains and a few bigger
## bits arcing clear, and a thin haze left drifting.
func impact(kind: int, p: Vector3, back: Vector3, cal: float, cam_d: float, delay := 0.0) -> void:
	var q := clampf(1.3 - cam_d / 140.0, 0.3, 1.0) * Settings.fx_mult()
	var mark_cal := cal
	cal *= 2.0 * read_k(cam_d)  # (over life size, to read from where the camera is)
	var gy := ground_y(p)
	var sc := sqrt(cal)
	var sv := sqrt(mark_cal * 1.1)  # (what's thrown out flies at its real speed, however big it's drawn)
	var up := Vector3.UP
	var ng := maxi(2, int(9.0 * q * sv))  # grains
	if kind == Fx.HIT_STONE or kind == Fx.HIT_SAND or kind == Fx.HIT_WOOD:
		# (a wall stands upright: its face looks back level the way the round came)
		var fn := Vector3(back.x, 0.0, back.z)
		mark(kind, p, fn if fn.length_squared() > 0.04 else Vector3.UP, mark_cal, cam_d, delay)
	match kind:
		Fx.HIT_DIRT:
			mark(kind, Vector3(p.x, gy, p.z), Vector3.UP, mark_cal, cam_d, delay)
			# (into the water it's a spout: Fx._shot)
			# the crown of soil and dust thrown up out of the hole, a little back
			# the way the round came, falling back as it spreads
			var d := (up + back * 0.4).normalized()
			for i in maxi(3, int(6.0 * q * sc + 0.5)):
				# (the first of them the wet dark earth from the hole itself, the
				# rest the drier soil round it: a dark core that reads on any ground)
				var dk := 0.32 if i == 0 else 0.85
				puff(p + Vector3(0, 0.03, 0), (d + _jit(0.22)).normalized() * randf_range(3.5, 8.5) * sv, 0.05 * cal, randf_range(0.24, 0.38) * cal, randf_range(0.6, 1.0), Color(SOIL.r * dk, SOIL.g * dk, SOIL.b * dk, 0.88), 7.0, 0.05, 1.2, 0.4, delay)
			# the spike: a thin jet of earth straight up out of the hole, the
			# first thing the eye catches of a round going in
			for i in 4:
				puff(p + Vector3(0, 0.05, 0), (up * 3.0 + back * 0.3 + _jit(0.25)).normalized() * randf_range(10.0, 16.0) * sv, 0.04 * cal, randf_range(0.16, 0.24) * cal, randf_range(0.45, 0.7), Color(SOIL.r * 0.62, SOIL.g * 0.62, SOIL.b * 0.62, 0.92), 9.0, 0.0, 3.0, 0.2, delay)
			# the blast skirting out low along the ground round the hole
			var r0 := randf() * TAU
			for i in 4:
				var sd := Vector3(cos(r0 + i * TAU / 4.0), 0.12, sin(r0 + i * TAU / 4.0))
				puff(p + Vector3(0, 0.04, 0), sd * randf_range(2.5, 4.0) * sv, 0.05 * cal, randf_range(0.22, 0.32) * cal, randf_range(0.7, 1.1), Color(SOIL.r * 0.75, SOIL.g * 0.75, SOIL.b * 0.75, 0.6), 6.0, 0.03, 0.0, 0.5, delay)
			# and the dust it leaves hanging, drifting off on the wind
			puff(p + Vector3(0, 0.25, 0), d * 0.6 + _jit(0.2), 0.1 * cal, randf_range(0.45, 0.65) * cal, randf_range(3.0, 4.5), Color(SOIL.r * 0.7, SOIL.g * 0.7, SOIL.b * 0.7, 0.55), 2.0, 0.12, 0.0, 1.0, delay + 0.03)
			for i in ng:
				grit(p + Vector3(0, 0.02, 0), (d + _jit(0.45)).normalized() * randf_range(2.5, 6.5) * sv, randf_range(0.5, 0.8), Color(SOIL_GRIT.r, SOIL_GRIT.g, SOIL_GRIT.b, 0.85), 0.013 * sc, 0.02, 1.6, gy, delay)
			for i in int(3.0 * q * cal + 2.0):
				var ce := randf_range(0.03, 0.06) * sc
				chunk(p + Vector3(0, 0.03, 0), (d + _jit(0.5)) * randf_range(2.0, 4.5) * sv, Vector3(ce, ce * 0.8, ce), randf_range(5.0, 9.0), Color(0.2, 0.16, 0.11) * randf_range(0.8, 1.15), gy, 14.0, 0.4, delay)
		Fx.HIT_STONE:
			# grit and stone dust blown hard back off the face, chips flying, now
			# and then a spark struck off it
			var d := (back + up * 0.2).normalized()
			for i in maxi(2, int(3.0 * q * sc + 0.5)):
				puff(p + back * 0.05, (d + _jit(0.3)).normalized() * randf_range(3.0, 6.5) * sv, 0.03 * cal, randf_range(0.2, 0.32) * cal, randf_range(0.6, 1.0), Color(0.58, 0.57, 0.54, 0.75), 8.0, 0.05, 0.6, 0.4, delay)
			puff(p + back * 0.15, back * 0.5 + _jit(0.2), 0.08 * cal, randf_range(0.4, 0.6) * cal, randf_range(1.6, 2.4), Color(0.57, 0.56, 0.54, 0.28), 2.0, 0.14, 0.0, 1.0, delay + 0.03)
			for i in ng:
				grit(p + back * 0.03, (d + _jit(0.55)).normalized() * randf_range(3.5, 8.0) * sv, randf_range(0.35, 0.65), Color(0.42, 0.41, 0.39, 0.85), 0.012 * sc, 0.02, 1.8, gy, delay)
			for i in int(2.0 * q * cal + 0.8):
				var ce := randf_range(0.03, 0.06) * sc
				chunk(p + back * 0.05, (d + _jit(0.7)) * randf_range(2.5, 5.5) * sv, Vector3(ce, ce * 0.6, ce * 0.9), randf_range(6.0, 10.0), Color(0.42, 0.41, 0.38) * randf_range(0.8, 1.2), gy, 18.0, 0.35, delay)
			flash(p + back * 0.04, 0.16 * sc, 0.09, Color(1.0, 0.82, 0.55, 1.0), delay)
			if randf() < 0.55 + 0.15 * cal:
				for i in randi_range(4, 7):
					spark(p + back * 0.03, (d + _jit(0.9)).normalized() * randf_range(5.0, 11.0), randf_range(0.12, 0.3), HOT, 0.018, 0.03, 2.0, 9.8, gy, delay)
		Fx.HIT_SAND:
			# sandbags and packed earth: a dry burst of sand and dust, no chips
			var d := (back * 0.8 + up * 0.6).normalized()
			for i in maxi(2, int(3.0 * q * sc + 0.5)):
				puff(p + back * 0.05, (d + _jit(0.32)).normalized() * randf_range(2.5, 5.5) * sv, 0.04 * cal, randf_range(0.24, 0.38) * cal, randf_range(0.6, 1.0), Color(0.22, 0.19, 0.14, 0.9) if i == 0 else Color(0.5, 0.43, 0.32, 0.82), 7.0, 0.05, 1.0, 0.4, delay)
			puff(p + back * 0.15, back * 0.4 + _jit(0.2), 0.1 * cal, randf_range(0.4, 0.6) * cal, randf_range(1.6, 2.4), Color(0.55, 0.5, 0.4, 0.28), 2.0, 0.12, 0.0, 1.0, delay + 0.03)
			for i in ng:
				grit(p + back * 0.03, (d + _jit(0.5)).normalized() * randf_range(2.5, 6.0) * sv, randf_range(0.45, 0.75), Color(0.3, 0.25, 0.17, 0.9), 0.011 * sc, 0.02, 2.0, gy, delay)
		Fx.HIT_WOOD:
			# splinters torn out and a puff of pale sawdust
			var d := (back + up * 0.3).normalized()
			for i in maxi(2, ng / 2):
				grit(p + back * 0.03, (d + _jit(0.6)).normalized() * randf_range(3.0, 7.0) * sv, randf_range(0.45, 0.8), Color(0.62, 0.5, 0.33, 0.9), 0.011 * sc, 0.025, 1.5, gy, delay)
			puff(p + back * 0.06, (d + _jit(0.3)).normalized() * randf_range(1.5, 3.5) * sv, 0.03 * cal, randf_range(0.18, 0.28) * cal, randf_range(0.8, 1.2), Color(0.6, 0.5, 0.36, 0.42), 6.0, 0.08, 0.4, 0.6, delay)
			for i in int(3.0 * q * cal + 1.0):
				var ln := randf_range(0.06, 0.14) * sc
				chunk(p + back * 0.05, (d + _jit(0.7)) * randf_range(2.5, 5.5) * sv, Vector3(ln * 0.18, ln * 0.18, ln), randf_range(6.0, 10.0), Color(0.62, 0.47, 0.29) * randf_range(0.75, 1.15), gy, 16.0, 0.5, delay)
		Fx.HIT_LEAVES:
			# leaves and twigs shot off, fluttering down; a puff of green dust
			for i in maxi(2, ng / 2):
				grit(p, (back + _jit(0.8)).normalized() * randf_range(2.0, 4.5), randf_range(0.3, 0.55), Color(0.2, 0.27, 0.1, 0.85), 0.011, 0.025, 2.5, gy, delay)
			puff(p + back * 0.1, back * 0.9 + _jit(0.4), 0.05 * cal, randf_range(0.3, 0.45) * cal, randf_range(1.0, 1.6), Color(0.32, 0.34, 0.2, 0.28), 3.0, 0.08, 0.0, 0.8, delay)
			for i in int(5.0 * q * cal + 2.0):
				var lf := randf_range(0.05, 0.09)
				var g := randf_range(0.7, 1.2)
				chunk(p + _jit(0.2), (back * randf_range(1.0, 2.5) + _jit(1.3) + up * 1.0), Vector3(lf, lf * 0.08, lf * 0.75), randf_range(6.0, 10.0), Color(0.18 * g, 0.26 * g, 0.08 * g), gy, 5.0, 3.6, delay)
		Fx.HIT_METAL:
			# sparks sprayed off the plate, a white-hot glint, a wisp of smoke
			var rd := (back + _jit(0.5)).normalized()
			flash(p + back * 0.04, 0.2 * sc, 0.09, Color(1.0, 0.82, 0.55, 1.0), delay)
			for i in maxi(5, int(12.0 * q * sc + 0.5)):
				spark(p + back * 0.03, (rd + _jit(0.85)).normalized() * randf_range(4.0, 13.0) * sv, randf_range(0.2, 0.6), HOT, 0.02, 0.04, 1.6, 9.8, gy, delay)
			puff(p + back * 0.08, back * 0.5 + _jit(0.25), 0.03, randf_range(0.18, 0.28) * cal, randf_range(0.8, 1.2), Color(0.42, 0.41, 0.4, 0.22), 3.5, 0.25, 0.0, 0.8, delay)
			if cam_d < 100.0:
				for i in int(2.0 * q * sc):
					var chip := randf_range(0.008, 0.02) * sc
					chunk(p + back * 0.04, (rd + _jit(0.6)).normalized() * randf_range(3.0, 7.0) * sv, Vector3(chip, chip * 0.3, chip * 1.6), 2.0, Color(0.25, 0.26, 0.27), gy, 25.0, 0.7, delay)
		Fx.HIT_FLESH:
			# a quick dark mist, most of it out the far side
			puff(p, (-back * randf_range(1.5, 3.0) + _jit(0.3)) * sc, 0.03, randf_range(0.16, 0.24) * sv, randf_range(0.25, 0.35), Color(0.3, 0.03, 0.02, 0.65), 8.0, 0.0, 2.0, 0.2, delay)
			puff(p, back * randf_range(0.5, 1.0) + _jit(0.2), 0.02, randf_range(0.1, 0.14) * sv, randf_range(0.2, 0.3), Color(0.34, 0.04, 0.03, 0.5), 8.0, 0.0, 1.0, 0.2, delay)
			for i in int(3.0 * q + 1.0):
				grit(p, (-back + _jit(0.6)).normalized() * randf_range(2.0, 4.0), randf_range(0.25, 0.5), Color(0.26, 0.02, 0.015, 0.85), 0.01, 0.02, 1.0, gy, delay)


## How long a round's mark stays on what it struck (s), and the colours of
## the face round it: the earth it threw out, darker and damp; stone chipped
## back to its pale insides; sand; splintered wood, bright under the weather.
const MARK_LIFE := 120.0
const MARK_COLS := {
	Fx.HIT_DIRT: Color(0.11, 0.09, 0.065, 0.7),
	Fx.HIT_STONE: Color(0.8, 0.78, 0.74, 0.75),
	Fx.HIT_SAND: Color(0.38, 0.32, 0.22, 0.6),
	Fx.HIT_WOOD: Color(0.78, 0.64, 0.44, 0.8),
}


## The mark a round leaves where it struck: laid flat on the face it hit
## (`n`, out of it), a hand's breadth of chipped stone or thrown-out earth
## round a dark hole, bigger the bigger the round. Only near the camera
## (nobody sees a pock at 200 m).
func mark(kind: int, p: Vector3, n: Vector3, cal: float, cam_d: float, delay := 0.0) -> void:
	if cam_d > 140.0 or not MARK_COLS.has(kind):
		return
	var col: Color = MARK_COLS[kind]
	if not Vfx.gl:
		var a := col.a
		col = col.srgb_to_linear()
		col.a = a
	var nn := n.normalized()
	var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
	t = t.rotated(nn, randf() * TAU)
	var b := nn.cross(t)
	# (a little over life size from the battle camera, or it's a pixel)
	var size := (0.26 if kind == Fx.HIT_DIRT else 0.17) * sqrt(cal) * randf_range(0.8, 1.25) * pow(read_k(cam_d), 0.8)
	var deep := 0.55 if kind == Fx.HIT_DIRT else 0.85
	_mk.put(Transform3D(Basis(t * size, b * size, nn), p + nn * 0.012), col, Color(_t0() + delay, MARK_LIFE, randf(), deep))


## A ricochet: the round skips off in a new direction, glowing if it was a
## tracer, and throws sparks where it struck.
func ricochet(p: Vector3, dir: Vector3, bright: bool, delay := 0.0) -> void:
	var d := dir.normalized()
	var to := p + d * randf_range(10.0, 22.0) + Vector3(0, randf_range(1.0, 6.0), 0)
	if bright:
		var col := TRACER_HOT
		col.a *= lerpf(0.4, 1.0, darkness())
		tracer(p, to, col, 3.0, 0.03, 450.0, delay)
	for i in randi_range(3, 5):
		spark(p, (d + _jit(0.7)).normalized() * randf_range(4.0, 10.0), randf_range(0.1, 0.3), HOT, 0.009, 0.018, 1.6, 9.8, ground_y(p), delay)
	flash(p, 0.08, 0.03, Color(1.0, 0.82, 0.55, 1.0), delay)


## A 30 mm round from an attack plane's gun striking the ground. Most of the
## belt is armour-piercing incendiary and the rest high explosive, and
## neither makes a fireball: the round goes in at seven hundred metres a
## second and the earth comes straight back up out of the hole in a thin
## spike, with a white spark where the incendiary or the little charge goes
## off, grit and clods thrown wide, now and then a round skipping off. Seventy
## a second walking along the ground, it's a running zipper of sparks and
## spikes, and the dust of them hangs low behind in one long brown wall that
## the wind takes away slowly.
func cannon_strike(p: Vector3, cam_d: float) -> void:
	var q := clampf(1.3 - cam_d / 220.0, 0.35, 1.0) * Settings.fx_mult()
	var gy := ground_y(p)
	var base := Vector3(p.x, gy + 0.05, p.z)
	var up := Vector3.UP
	var he := randf() < 0.25
	# the spark: the incendiary's white, the charge's a touch more yellow and bigger
	flash(base + up * 0.3, 0.8 if he else 0.5, 0.06 if he else 0.04, Color(1.0, 0.8, 0.5, 1.0) if he else Color(1.0, 0.93, 0.8, 1.0))
	for i in (5 if he else 3):
		spark(base + up * 0.15, (up * randf_range(0.3, 1.0) + _jit(0.9)).normalized() * randf_range(6.0, 16.0), randf_range(0.08, 0.25), HOT, 0.01, 0.02, 1.8, 9.8, gy)
	# the spike: earth driven straight back up, each part of it stopped by the
	# air at its own height and falling back as it spreads
	var lean := _jit(0.22)
	lean.y = 0.0
	# (fresh, damp earth: darker than the dust it settles into)
	var earth := SOIL.lerp(SOIL_GRIT, 0.45)
	for i in maxi(4, int(9.0 * q + 0.5)):
		var k := randf()
		puff(base + up * 0.1, (up + lean + _jit(0.1)).normalized() * lerpf(8.0, 26.0, k), 0.2, lerpf(1.3, 0.6, k), randf_range(1.1, 1.8), Color(earth.r, earth.g, earth.b, 0.85), 4.5, 0.0, 3.0, 0.4)
	# and the skirt of it, kicked out low round the hole
	for i in 3:
		puff(base + up * 0.15, (_jit(1.0) * Vector3(1, 0, 1)).normalized() * randf_range(3.0, 6.0) + up * 1.5, 0.3, randf_range(0.9, 1.4), randf_range(1.2, 2.0), Color(SOIL.r, SOIL.g, SOIL.b, 0.6), 4.0, 0.1, 0.5, 0.6)
	for i in maxi(3, int(9.0 * q)):
		grit(base, (up * randf_range(0.6, 1.0) + _jit(0.55)).normalized() * randf_range(5.0, 13.0), randf_range(0.6, 1.1), Color(SOIL_GRIT.r, SOIL_GRIT.g, SOIL_GRIT.b, 0.9), 0.016, 0.03, 1.2, gy)
	for i in int(2.0 * q + 0.6):
		var ce := randf_range(0.04, 0.07)
		chunk(base, (up + _jit(0.6)) * randf_range(4.0, 8.0), Vector3(ce, ce * 0.8, ce), randf_range(6.0, 10.0), Color(0.2, 0.16, 0.11) * randf_range(0.8, 1.15), gy, 14.0, 0.4)
	# the dust left hanging, low and wide: run together, a wall
	for i in 2:
		puff(base + up * 0.7 + _jit(0.6), _jit(0.8) + up * 0.4, 0.6, randf_range(2.8, 4.2), randf_range(10.0, 15.0), Color(SOIL.r, SOIL.g, SOIL.b, 0.4), 1.6, 0.1, 0.0, 1.0, randf_range(0.05, 0.3))
	if randf() < 0.1:
		var d := (_jit(1.0) + up * 0.4)
		d.y = absf(d.y)
		ricochet(base + up * 0.1, d, false)


## One 25 or 30 mm high-explosive round from an IFV's cannon: a few dozen
## grams of explosive, so not a little fireball but a crack - a hard yellow-white
## flash gone in a frame, a tight ball of black smoke punched out of it that
## greys as it opens and drifts, its fragments spraying out low and fast, and on
## the ground a short fan of earth kicked up round it. Burst in the air (an
## airburst over a trench, or on a man) it is the black puff and the fragments
## alone: what the gunner sees through his sight as a round "on".
func autocannon_burst(p: Vector3, cam_d: float, in_air: bool) -> void:
	var q := clampf(1.3 - cam_d / 220.0, 0.35, 1.0) * Settings.fx_mult()
	var rk := clampf(read_k(cam_d) * 0.6, 1.0, 2.2)  # (drawn bigger from far off, to read)
	var gy := ground_y(p)
	var up := Vector3.UP
	var at := p if in_air else Vector3(p.x, gy + 0.12, p.z)
	flash(at + up * 0.15, 0.75 * rk, 0.06, Color(1.0, 0.88, 0.62, 1.0))
	flash(at + up * 0.15, 1.6 * rk, 0.09, Color(1.0, 0.72, 0.42, 0.25))
	# the fragments: the shell's case breaking up, out fast and low, a few of
	# them still glowing; in the air they go every way
	for i in maxi(3, int(8.0 * q)):
		var d := _jit(1.0)
		if not in_air:
			d.y = absf(d.y) * 0.35 + 0.05
		spark(at + up * 0.1, d.normalized() * randf_range(14.0, 30.0), randf_range(0.05, 0.14), HOT, 0.008, 0.02, 2.5, 9.8, gy)
	# the black ball: detonation smoke, sooty and dense at first, opening
	# out and thinning to grey as the wind takes it
	var soot := Color(0.09, 0.08, 0.07, 0.95)
	for i in 3 + int(2.0 * q):
		puff(at + up * 0.4 + _jit(0.2), _jit(2.2) + up * 1.2, 0.2, randf_range(1.2, 1.7), randf_range(1.8, 2.8), soot, 5.0, 0.4, 0.0, 0.8)
	puff(at + up * 0.7, up * 0.6 + _jit(0.3), 0.4, randf_range(2.0, 2.6), randf_range(3.5, 5.0), Color(0.24, 0.23, 0.21, 0.55), 2.0, 0.3, 0.0, 1.0, 0.08)
	if in_air:
		return
	# the earth it throws: a fan of it, and a dark column straight up out of
	# the hole, so a burst walking along the ground reads as a line of them
	var earth := SOIL.lerp(SOIL_GRIT, 0.5)
	for i in 3:
		puff(at, (up * 4.0 + _jit(0.5)).normalized() * randf_range(14.0, 22.0), 0.25 * rk, randf_range(0.8, 1.2) * rk, randf_range(1.0, 1.5), Color(earth.r * 0.6, earth.g * 0.6, earth.b * 0.6, 0.9), 5.0, 0.0, 3.0, 0.3)
	for i in maxi(2, int(3.0 * q + 0.5)):
		var ce := randf_range(0.05, 0.1) * rk
		chunk(at + up * 0.1, (up + _jit(0.8)).normalized() * randf_range(5.0, 10.0), Vector3(ce, ce * 0.8, ce), randf_range(5.0, 9.0), Color(0.2, 0.16, 0.11) * randf_range(0.8, 1.15), gy, 14.0, 0.4)
	for i in maxi(2, int(5.0 * q + 0.5)):
		var d := (up + _jit(0.75)).normalized()
		puff(at, d * randf_range(7.0, 15.0), 0.2 * rk, randf_range(0.7, 1.05) * rk, randf_range(0.9, 1.4), Color(earth.r, earth.g, earth.b, 0.85), 4.5, 0.0, 3.0, 0.4)
	for i in maxi(3, int(10.0 * q)):
		grit(at, (up * randf_range(0.4, 1.0) + _jit(0.8)).normalized() * randf_range(4.0, 11.0), randf_range(0.5, 1.0), Color(SOIL_GRIT.r, SOIL_GRIT.g, SOIL_GRIT.b, 0.9), 0.014, 0.03, 1.2, gy)
	# and the dust it leaves, settling round a blackened scrape
	puff(at + up * 0.3, _jit(0.6) + up * 0.3, 0.5 * rk, randf_range(1.8, 2.6) * rk, randf_range(5.0, 8.0), Color(SOIL.r, SOIL.g, SOIL.b, 0.35), 1.6, 0.1, 0.0, 1.0, 0.15)


## A shell or a rocket striking armour plate: for an instant the steel at
## the strike is white-hot, and what it throws off is burning metal - a
## shower of sparks fanning out from the plate, the heavier drops of it
## arcing away and going out as they fall, and a puff of grey smoke and
## scale knocked off the hull.
func plate_strike(p: Vector3, normal: Vector3, cam_d: float) -> void:
	var fx := Settings.fx_mult() * clampf(1.4 - cam_d / 160.0, 0.35, 1.0)
	var n := normal.normalized() if normal.length() > 0.01 else Vector3.UP
	var gy := ground_y(p)
	flash(p + n * 0.1, 0.55, 0.07, Color(1.0, 0.86, 0.6, 1.0))
	flash(p + n * 0.1, 1.3, 0.11, Color(1.0, 0.7, 0.4, 0.25))
	for i in int(22.0 * fx):
		# the fan off the plate: fast, short-lived, close to its surface
		var d := (n * randf_range(0.15, 1.0) + _jit(1.0)).normalized()
		spark(p + n * 0.05, d * randf_range(9.0, 26.0), randf_range(0.12, 0.35), HOT, 0.012, 0.016, 2.2, 9.8, gy)
	for i in int(9.0 * fx):
		# the drops of burning steel: slower, falling in arcs, cooling as they go
		var d := (n + Vector3(0, 0.5, 0) + _jit(0.8)).normalized()
		spark(p + n * 0.05, d * randf_range(4.0, 10.0), randf_range(0.6, 1.25), Color(1.0, 0.5, 0.18, 0.9), 0.016, 0.01, 0.5, 9.8, gy)
	for i in int(3.0 * fx) + 1:
		puff(p + n * 0.15, n * randf_range(1.5, 4.0) + _jit(0.8), 0.12, randf_range(0.5, 0.9), randf_range(1.0, 1.8), Color(0.45, 0.45, 0.45, 0.4), 4.0, 0.3, 0.0, 0.8)


## A tank's main gun: a flash of fire the size of a car, gone in a blink, the
## burning gas rolling out ahead in a fireball that turns to smoke, flecks of
## burning propellant, a great cloud left hanging in front of the gun and,
## close to the ground, the blast driving a ring of dust out from under it
## that hides the tank for a moment.
func cannon_blast(p: Vector3, dir: Vector3, cam_d: float) -> void:
	var fx := Settings.fx_mult()
	flash(p + dir * 1.4, 2.0, 0.06, HOT)
	flame(p, dir * randf_range(3.5, 4.5), 1.6, 0.07, HOT)
	light(p + dir * 1.5, 7.0, 18.0)
	if cam_d > 200.0:
		return
	# the fireball: it's out at full size within a frame or two, burning,
	# and the smoke it turns into takes over from it
	for i in int(6 * fx) + 3:
		puff(p + dir * randf_range(0.6, 2.6) + _jit(0.35), (dir + _jit(0.35)) * randf_range(4.0, 10.0), 0.8, randf_range(1.4, 2.0), randf_range(0.4, 0.6), Color(0.5, 0.48, 0.45, 0.85), 6.0, 0.4, 0.0, 0.6, randf_range(0.0, 0.02), randf_range(0.14, 0.22))
	# the smoke left hanging in front of the gun
	for i in int(9 * fx) + 3:
		puff(p + dir * randf_range(0.8, 3.0), dir * randf_range(3.0, 9.0) + _jit(2.0), 0.9, randf_range(1.9, 3.0), randf_range(3.5, 5.5), Color(0.6, 0.58, 0.55, 0.34), 2.2, 0.3, 0.0, 1.0, randf_range(0.04, 0.12))
	for i in int(10 * fx) + 3:
		spark(p + dir * 0.4, (dir + _jit(0.3)).normalized() * randf_range(14.0, 32.0), randf_range(0.2, 0.5), HOT, 0.025, 0.012, 2.4, 3.0)
	var gy := ground_y(p)
	var f := Defs.flat(dir)
	if p.y - gy < 4.5 and f.length() > 0.2:
		f = f.normalized()
		for i in int(14 * fx) + 5:
			var a := randf_range(-2.0, 2.0)
			var d := f.rotated(Vector3.UP, a)
			var gp := Vector3(p.x, gy + 0.35, p.z) + f * 1.2 + d * randf_range(0.3, 1.5)
			puff(gp, d * randf_range(5.0, 12.0) * (1.25 - absf(a) / 3.0) + Vector3(0, randf_range(0.3, 1.2), 0), 0.6, randf_range(1.8, 3.2), randf_range(3.0, 5.0), Color(SOIL.r, SOIL.g, SOIL.b, 0.5), 2.6, 0.18, 0.0, 1.0, randf_range(0.0, 0.06))
	if vfx and fx >= 0.6:
		vfx._shockwave(p + dir * 0.8, 0.45)


## A rocket or missile leaving its launcher: flame out of both ends of the
## tube, the back-blast's burning gas turning to a cloud of smoke and kicking
## up the ground behind it.
func launch_blast(p: Vector3, dir: Vector3, cam_d: float) -> void:
	var fx := Settings.fx_mult()
	var d := dir.normalized()
	flame(p, d * 0.7, 0.3, 0.05, HOT)
	flash(p + d * 0.15, 0.3, 0.04, HOT)
	var bp := p - d * 1.0
	flame(bp, -d * randf_range(1.6, 2.4), 0.8, 0.07, HOT)
	flash(bp - d * 0.3, 0.6, 0.05, HOT)
	light(bp, 3.5, 9.0)
	if cam_d > 160.0:
		return
	for i in int(3 * fx) + 2:
		puff(bp - d * randf_range(0.0, 0.5), (-d + _jit(0.25)) * randf_range(6.0, 12.0), 0.2, randf_range(0.6, 1.0), randf_range(0.8, 1.2), Color(0.55, 0.53, 0.5, 0.7), 5.0, 0.3, 0.0, 0.6, 0.0, randf_range(0.06, 0.1))
	for i in int(6 * fx) + 3:
		puff(bp - d * randf_range(0.0, 0.6), (-d + _jit(0.3)) * randf_range(5.0, 13.0), 0.25, randf_range(1.0, 1.8), randf_range(2.4, 3.6), Color(0.64, 0.62, 0.58, 0.32), 3.0, 0.25)
	for i in int(2 * fx) + 1:
		puff(p + d * 0.3, (d + _jit(0.4)) * randf_range(2.0, 4.0), 0.12, randf_range(0.4, 0.7), randf_range(1.4, 2.2), Color(0.66, 0.64, 0.6, 0.25), 3.0, 0.25)
	var gy := ground_y(bp)
	if bp.y - gy < 2.5:
		var f := Defs.flat(-d)
		f = f.normalized() if f.length() > 0.2 else Vector3.BACK
		for i in int(6 * fx) + 2:
			var g := f.rotated(Vector3.UP, randf_range(-1.1, 1.1))
			puff(Vector3(bp.x, gy + 0.2, bp.z) + g * randf_range(0.3, 1.2), g * randf_range(3.0, 8.0) + Vector3(0, 0.4, 0), 0.3, randf_range(1.1, 1.8), randf_range(2.2, 3.2), Color(SOIL.r, SOIL.g, SOIL.b, 0.32), 2.6, 0.15)


## A mortar round leaving the tube: a bark of flame straight up, the gas
## cooling into a puff of smoke, dust blown out round the base plate.
func mortar_blast(p: Vector3, cam_d: float) -> void:
	var fx := Settings.fx_mult()
	var up := Vector3.UP
	flame(p, up * randf_range(1.0, 1.4), 0.4, 0.05, HOT)
	flash(p + up * 0.25, 0.4, 0.04, HOT)
	light(p + up * 0.5, 3.0, 8.0)
	if cam_d > 160.0:
		return
	for i in 2:
		puff(p + up * 0.25, (up + _jit(0.2)) * randf_range(4.0, 8.0), 0.12, randf_range(0.4, 0.6), randf_range(0.7, 1.0), Color(0.55, 0.53, 0.5, 0.65), 5.0, 0.3, 0.0, 0.6, 0.0, 0.06)
	for i in int(3 * fx) + 2:
		puff(p + up * 0.3, (up + _jit(0.25)) * randf_range(3.0, 7.0), 0.2, randf_range(0.8, 1.4), randf_range(2.4, 3.4), Color(0.64, 0.62, 0.58, 0.32), 2.8, 0.3)
	var gy := ground_y(p)
	for i in int(6 * fx) + 2:
		var g := Vector3.FORWARD.rotated(up, randf() * TAU)
		puff(Vector3(p.x, gy + 0.15, p.z) + g * 0.4, g * randf_range(2.5, 5.0) + Vector3(0, 0.3, 0), 0.25, randf_range(0.7, 1.2), randf_range(1.8, 2.6), Color(SOIL.r, SOIL.g, SOIL.b, 0.28), 2.8, 0.12)


## Draws each layer once out of sight, so their shaders are compiled during
## loading rather than at the first shot.
func prewarm(at: Vector3) -> void:
	var p := at + Vector3(0, -40.0, 0)
	tracer(p, p + Vector3(5, 0, 0), TRACER_HOT)
	flash(p, 0.3, 0.05, HOT)
	flame(p, Vector3(1, 0, 0), 0.3, 0.05, HOT)
	puff(p, Vector3.ZERO, 0.2, 0.5, 0.2, Color(0.5, 0.5, 0.5, 0.5), 2.0, 0.0, 0.0, 1.0, 0.0, 0.1)
	spark(p, Vector3.UP, 0.2, HOT)
	grit(p, Vector3.UP, 0.2, Color(0.2, 0.2, 0.2, 1.0))
	_ej.put(Transform3D(Basis(Vector3(1, 3, 0), Vector3(0.2, 2.0, p.y - 1.0), Vector3.ZERO), p), Color(0.2, 0.16, 0.1, 0.1), Color(_t0(), 0.2, 0.0, 0.0))
	_ld_puff(p, Vector3.ZERO, 0.2, 0.5, 0.2, Color(0.5, 0.5, 0.5, 0.5), 1.0, 0.0, 0.0)
	chunk(p, Vector3.UP, Vector3(0.05, 0.05, 0.05), 0.2, Color(0.2, 0.2, 0.2), p.y - 1.0)
	chunk(p, Vector3.UP, Vector3(0.01, 0.01, 0.04), 0.2, BRASS, p.y - 1.0, 10.0, 0.4, 0.0, true)


# --- shaders ------------------------------------------------------------------------
# Every instance carries its own flight in place of a transform (basis
# columns and origin, see the primitives above), its colour, and in its
# custom data [birth time, life, seed, extra]. Dead ones are folded up behind
# the camera, where nothing is drawn.

const TRACER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform float focus_d = 50.0;  // how far the camera stands from what it looks at
varying vec4 v_col;
varying float v_k;
varying vec2 v_lw;  // the streak's length behind the head, and the room left in front of it (in widths)

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 span = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // length lit, width, speed
	float total = length(span);
	float age = now - INSTANCE_CUSTOM.x;
	float run = prm.z * age;
	float head = min(total, run);
	float ignition = INSTANCE_CUSTOM.y;
	float tail = clamp(run - prm.x, min(ignition, total), total);
	// in the first frame or so it's drawn, back toward where it lit: what
	// the eye holds of a round leaving the gun (a fast one is already tens of
	// metres out by the first frame that shows it), but still capped, or it
	// reads as a beam
	bool leaving = age < 0.05;
	if (leaving) {
		tail = min(ignition, head);
	}
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (total > 0.05 && head > tail) {
		// never longer on the screen than MAX_PX: a round crossing the view
		// fast is a short comet, not a line drawn across half of it
		vec3 d0 = span / total;
		// a round coming at the camera: draw it only up to 2.5 m in front of
		// the lens (past that it's flown by), or its last stretch projects
		// across the whole view as a beam and the cap below can't see it
		float zh = -(VIEW_MATRIX * vec4(from + d0 * head, 1.0)).z;
		float zt = -(VIEW_MATRIX * vec4(from + d0 * tail, 1.0)).z;
		// (either end: a round flying away from a gun behind the camera has
		// its tail there)
		if (PROJECTION_MATRIX[3][3] < 0.5 && (zh < 2.5 || zt < 2.5)) {
			if (zh < 2.5 && zt < 2.5) {
				head = tail;  // (all of it by the camera: not drawn)
			} else if (zh < 2.5) {
				head = tail + (head - tail) * (zt - 2.5) / max(zt - zh, 1e-4);
			} else {
				tail = head - (head - tail) * (zh - 2.5) / max(zh - zt, 1e-4);
			}
		}
		vec4 ch = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(from + d0 * head, 1.0));
		vec4 ct = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(from + d0 * tail, 1.0));
		if (ch.w > 0.01 && ct.w > 0.01) {
			float lpx = length((ch.xy / ch.w - ct.xy / ct.w) * VIEWPORT_SIZE * 0.5);
			float max_px = (leaving ? 0.34 : 0.26) * VIEWPORT_SIZE.y;
			if (lpx > max_px) {
				tail = head - (head - tail) * max_px / lpx;
			}
		}
	}
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_k = 0.0;
	v_lw = vec2(1.0);
	if (age >= 0.0 && run > ignition && tail < total - 0.01 && total > 0.05) {
		vec3 dir = span / total;
		vec3 ph = from + dir * head;
		// never thinner than a few pixels, however far off: it dims instead
		float depth = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-(VIEW_MATRIX * vec4(ph, 1.0)).z, 0.1);
		float px = depth * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		float w = max(prm.y, px * 4.2);
		v_k = clamp(prm.y / w, 0.4, 1.0);
		// a round that has flown on past the fight toward the camera fades out
		// before the foreground: drawn there it's a long bright line across the
		// bottom of the view that ends nowhere near any strike the eye can see
		// (only from the battle camera: through a man's or a gunner's own
		// eyes focus_d is 0 and nothing fades)
		if (focus_d > 0.0 && PROJECTION_MATRIX[3][3] < 0.5) {
			v_k *= smoothstep(0.35 * focus_d, 0.7 * focus_d, depth);
		}
		// from a little in front of the head (room for its glow) back to the
		// end of the tail
		float ahead = 2.5 * w;
		float len = head - tail;
		v_lw = vec2(len / w, ahead / w);
		vec3 p = ph + dir * mix(ahead, -len, UV.y);
		vec3 side = cross(dir, p - cam);
		float sl = length(side);
		side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
		// wide at the head, narrowing to the tail
		wp = p + side * (UV.x - 0.5) * w * mix(4.0, 2.0, UV.y);
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	// a burning head, round, with a soft glow round it, and behind it the
	// streak the eye keeps of where it was a moment ago, thinning and dimming
	// to nothing: a comet, not a bar of light. Measured in widths, so the
	// head stays round however long the streak.
	float xw = (UV.x * 2.0 - 1.0) * mix(2.0, 1.0, UV.y);
	float yw = UV.y * (v_lw.x + v_lw.y) - v_lw.y;  // widths behind the head (in front of it: negative)
	float r2 = xw * xw + yw * yw;
	float t = clamp(yw / max(v_lw.x, 0.001), 0.0, 1.0);
	// (a hair-thin line, brightest just behind the head and gone by the tail;
	// the head barely wider than the line, with only a breath of glow: a big
	// ball on an even bar reads as a blaster bolt)
	float trail = exp(-xw * xw / 0.1) * (1.0 - t) * (1.0 - t) * (1.0 - t) * step(0.0, yw);
	float ball = exp(-r2 / 0.18);
	float glow = exp(-r2 / 1.5);
	vec3 c = v_col.rgb * (trail * 0.5 + ball + glow * 0.12) + vec3(1.0, 0.7, 0.4) * ball * ball * 0.2;
	ALBEDO = c * v_col.a * v_k;
	ALPHA = 1.0;
}
"""

const FLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform float intensity = 5.0;
varying vec4 v_col;
varying float v_k;
varying float v_seed;
varying float v_kind;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // radius (a flame: its width), -, 0 a burst / 1 a flame
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_seed = INSTANCE_CUSTOM.z;
	v_kind = prm.z;
	v_k = 0.0;
	if (age >= 0.0 && age <= life) {
		float u = age / max(life, 1e-4);
		v_k = pow(1.0 - u, 1.3);
		if (prm.z < 0.5) {
			float a = v_seed * 6.2831;
			// a flash is so bright it still twinkles a few pixels wide from far
			// off, however small it really is
			float px = length(o - cam) * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
			float rad = max(prm.x, px * 3.0);
			v_k *= mix(1.0, clamp(prm.x / rad, 0.0, 1.0), 0.5);
			vec2 q = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0 * rad * (0.85 + 0.35 * u);
			q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
			// drawn a little towards the camera, so the gun doesn't cut through it
			vec3 tc = normalize(cam - o);
			wp = o + tc * min(rad * 0.5, 0.3) + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
		} else {
			float len = length(axis);
			vec3 dir = axis / max(len, 1e-4);
			float grow = 0.65 + 0.35 * min(u * 3.0, 1.0);
			vec3 p = o + dir * UV.y * len * grow;
			vec3 side = cross(dir, p - cam);
			float sl = length(side);
			side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
			wp = p + side * (UV.x - 0.5) * prm.x;
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float g;
	vec3 c;
	if (v_kind < 0.5) {
		// the burst: a white-hot point in a ragged ball of orange gas
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float n = texture(noise_tex, vec2(ang * 0.159 + v_seed * 3.0, r * 0.25 + v_seed * 7.0)).r;
		float rr = r * (0.75 + 0.6 * n);
		g = exp(-r * r * 36.0) * 2.0 + exp(-rr * rr * 5.0) * 0.55;
		g *= 1.0 - smoothstep(0.7, 1.0, r);
		c = mix(v_col.rgb, vec3(1.0, 0.92, 0.74), exp(-r * r * 28.0));
	} else {
		// the flame: a narrow jet at the muzzle blooming into a ragged lick of
		// fire a little way out, torn away at the tip
		float x = UV.x * 2.0 - 1.0;
		float v = UV.y;
		float n = texture(noise_tex, vec2(UV.x * 0.35 + v_seed * 5.1, v * 0.5 + v_seed * 2.3)).r;
		float n2 = texture(noise_tex, vec2(UV.x * 0.9 + v_seed * 1.7, v * 1.6 - v_seed * 4.0)).g;
		float prof = mix(0.3, 1.0, smoothstep(0.0, 0.4, v)) * sqrt(1.0 - smoothstep(0.45, 1.0, v));
		float edge = prof * (0.5 + 0.8 * n);
		float d = abs(x) + (n2 - 0.5) * 0.45 * v;
		float body = 1.0 - smoothstep(edge * 0.25, edge, d);
		float core = (1.0 - smoothstep(0.0, edge * 0.4, d)) * (1.0 - smoothstep(0.05, 0.5, v));
		g = body * (0.4 + 0.6 * (1.0 - v)) * (0.6 + 0.7 * n) + core * 1.3;
		c = mix(v_col.rgb * vec3(1.0, 0.85, 0.75), vec3(1.0, 0.92, 0.75), clamp(core, 0.0, 1.0));
	}
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	float soft = clamp((-vp.z / vp.w + VERTEX.z) / 0.2, 0.0, 1.0);
	ALBEDO = c * g * v_k * intensity * v_col.a * soft;
	ALPHA = 1.0;
}
"""

## Smoke and dust as a little volume on a sprite: a density field from
## warped noise (dense at the heart, wispy and torn at the edges), shaded by
## how much of itself lies between each point and the sun, so it's lit on
## one side and in its own shadow on the other the way real smoke is - and,
## for a moment, hot gas glowing through it before it cools.
const PUFF_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.0;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.8;
varying vec4 v_col;
varying float v_u;
varying float v_seed;
varying float v_heat;
varying float wall_clearance;
varying vec3 v_ls;  // towards the sun in the sprite's own frame: across it, and (z) towards the camera
varying vec3 v_air;  // the battle's lights on this puff (AirLights)
varying vec3 v_al;  // and where they come from, in the sprite's own frame
#include "res://scripts/game/fx/air_lights.gdshaderinc"

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 sz = MODEL_MATRIX[1].xyz;  // radius at birth, radius at the end, drag
	vec3 mo = MODEL_MATRIX[2].xyz;  // rise, wind share, seconds it's still burning gas
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_seed = INSTANCE_CUSTOM.z;
	v_u = 1.0;
	v_heat = 0.0;
	wall_clearance = 1.0;
	v_ls = vec3(0.0, 0.0, 1.0);
	v_air = vec3(0.0);
	v_al = vec3(0.0, 0.0, 1.0);
	if (age >= 0.0 && age < life) {
		float u = age / life;
		float k = max(sz.z, 0.05);
		vec3 p = o + v0 * ((1.0 - exp(-k * age)) / k) + wind * (mo.y * age);
		vec2 wall_normal = vec2(cos(-mo.z), sin(-mo.z));
		if (mo.z < 0.0) {
			// A skirt puff uses the heat slot for its wall angle, gravity for
			// clearance. Lose wall-normal movement on contact, retain the slide.
			p.xz -= wall_normal * max(0.0, dot(p.xz - o.xz, wall_normal) - INSTANCE_CUSTOM.w);
		}
		p.y += mo.x * age - (mo.z < 0.0 ? 0.0 : 0.5 * INSTANCE_CUSTOM.w * age * age);
		// it opens out fast, then slows as the air takes it
		float s = mix(sz.x, sz.y, 1.0 - pow(1.0 - u, 3.0));
		p.y = max(p.y, o.y - 0.3 + s * 0.3);
		float a = v_seed * 6.2831 + (v_seed - 0.5) * 1.4 * age;
		vec2 rc = vec2(cos(a), sin(a));
		vec2 q = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0 * s;
		q = vec2(q.x * rc.x - q.y * rc.y, q.x * rc.y + q.y * rc.x);
		wp = p + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
		if (mo.z < 0.0) wall_clearance = INSTANCE_CUSTOM.w - dot(wp.xz - o.xz, wall_normal);
		v_u = u;
		v_heat = mo.z > 0.0 ? pow(clamp(1.0 - age / mo.z, 0.0, 1.0), 1.5) : 0.0;
		vec3 lv = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
		v_ls = vec3(lv.x * rc.x + lv.y * rc.y, -lv.x * rc.y + lv.y * rc.x, lv.z);
		int nl = int(air_light_info.x);
		if (nl > 0) {
			vec3 ad;
			v_air = air_light(p, nl, ad) * air_light_info.w;
			vec3 av = mat3(VIEW_MATRIX) * ad;
			float al = length(av);
			av = al > 1e-5 ? av / al : vec3(0.0, 0.0, 1.0);
			v_al = vec3(av.x * rc.x + av.y * rc.y, -av.x * rc.y + av.y * rc.x, av.z);
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

// how thick the smoke is at p (-1..1 across the sprite)
float density(vec2 p, float u, float seed) {
	vec2 b = vec2(seed * 5.31, seed * 9.17);
	vec2 flow = vec2(u * 0.09, u * 0.06);
	vec3 w = texture(noise_tex, p * 0.18 + b + flow).rgb;
	// the outline itself is warped, so no two come out round
	vec2 pw = p + (w.rb - 0.5) * (0.55 + 0.35 * u);
	float n1 = texture(noise_tex, pw * 0.3 + b * 1.3 - flow).r;
	float n2 = texture(noise_tex, pw * 0.75 + b * 2.1 + flow * 1.5).g;
	float n = clamp((n1 * 0.65 + n2 * 0.35 - 0.5) * 1.8 + 0.5, 0.0, 1.0);
	float fall = 1.0 - smoothstep(0.1, 0.95, length(pw));
	// a dense heart going wispy as it spreads, eaten away from the edges in;
	// (and nothing may reach the quad's edges)
	return clamp(fall * (0.15 + 1.5 * n) - u * 0.45 * (1.0 - n), 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, length(p)));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float d = density(p, v_u, v_seed);
	// the smoke between here and the sun: sampled towards it across the
	// sprite, or (the sun behind or before it) its own thickness here. Seen
	// from the sun's side it's lit all over; from the far side the thick of
	// it is in its own shadow and only the thin edges glow.
	float ds = density(p + v_ls.xy * 0.45, v_u, v_seed);
	float thick = mix(ds, d, abs(v_ls.z) * 0.6);
	float lit = exp(-thick * mix(2.4, 0.35, v_ls.z * 0.5 + 0.5));
	float rim = pow(max(-v_ls.z, 0.0), 2.0) * (1.0 - smoothstep(0.0, 0.45, d)) * 0.6;
	// (the thick of it a little darker: it shades itself from the sky too)
	vec3 col = v_col.rgb * (sun_col * sun_energy * (lit * 0.9 + rim) + amb_col * amb_energy) * (1.0 - 0.22 * d * d);
	if (v_air.r + v_air.g + v_air.b > 1e-3) {
		// a flash, a fire or a tracer close by: lit through from its side, the
		// thin edges glowing where it's behind
		float da = density(p + v_al.xy * 0.45, v_u, v_seed);
		float la = exp(-mix(da, d, abs(v_al.z) * 0.6) * mix(2.0, 0.4, v_al.z * 0.5 + 0.5));
		col += v_col.rgb * v_air * (0.35 + la);
	}
	float fade = smoothstep(0.0, 0.03, v_u) * (1.0 - smoothstep(0.25, 1.0, v_u));
	float a = smoothstep(0.0, 0.85, d) * v_col.a * fade * smoothstep(0.0, 0.18, wall_clearance);
	if (v_heat > 0.0) {
		// burning gas: hottest in the thick of it, going sooty as it cools
		float h = v_heat * smoothstep(0.04, 0.5, d);
		vec3 fire = mix(vec3(0.55, 0.1, 0.02), vec3(1.0, 0.42, 0.08), smoothstep(0.1, 0.45, h));
		fire = mix(fire, vec3(1.0, 0.85, 0.55), smoothstep(0.5, 0.85, h));
		col *= mix(1.0, 0.5, v_heat * (1.0 - h));
		col = mix(col, fire * (0.8 + 7.0 * h * h), smoothstep(0.02, 0.25, h));
		a = clamp(a + h * 0.5 * v_col.a, 0.0, 1.0);
	}
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	a *= clamp((-vp.z / vp.w + VERTEX.z) / 0.35, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

const SPARK_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform float intensity = 7.0;
uniform bool grit = false;  // solid grains, not glowing sparks (drawn blend_mix)
uniform vec3 light = vec3(1.0);
varying vec4 v_col;
varying float v_k;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // streak (seconds of its path it smears over), width, drag
	vec3 gf = MODEL_MATRIX[2].xyz;   // gravity, the ground it dies on
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_k = 0.0;
	if (age >= 0.0 && age < life) {
		float k = max(prm.z, 0.05);
		vec3 vt = vec3(0.0, -gf.x / k, 0.0);
		float e = exp(-k * age);
		vec3 p = o + vt * age + (v0 - vt) * ((1.0 - e) / k);
		vec3 v = vt + (v0 - vt) * e;
		if (p.y > gf.y) {
			float sp = length(v);
			vec3 dir = sp > 1e-3 ? v / sp : vec3(0.0, 1.0, 0.0);
			float len = max(sp * prm.x, prm.y * 2.0);
			vec3 a = p - dir * len * UV.y;
			vec3 side = cross(dir, a - cam);
			float sl = length(side);
			side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
			float depth = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-(VIEW_MATRIX * vec4(a, 1.0)).z, 0.1);
			float px = depth * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
			// (a spark is a point of light: it stays bright a few pixels across
			// from the battle camera, where a grain of dirt only dims)
			float w = max(prm.y, px * (grit ? 1.2 : 2.2));
			float u = age / life;
			v_k = clamp(prm.y / w, grit ? 0.3 : 0.75, 1.0) * (grit ? 1.0 - smoothstep(0.7, 1.0, u) : 1.0 - u * u);
			wp = a + side * (UV.x - 0.5) * w * 2.0;
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	if (grit) {
		ALBEDO = v_col.rgb * light;
		ALPHA = clamp((1.0 - smoothstep(0.3, 1.0, abs(x))) * v_col.a * min(v_k * 1.6, 1.0) * (1.0 - UV.y * 0.6), 0.0, 1.0);
	} else {
		float core = exp(-x * x * 5.0);
		// (a spark cools as it flies: yellow-white at its head while it is
		// new, orange, then a dull red as it goes out)
		vec3 c = mix(vec3(1.0, 0.2, 0.04), v_col.rgb, smoothstep(0.05, 0.6, v_k));
		c = mix(c, vec3(1.0, 0.92, 0.75), (1.0 - UV.y) * 0.35 * v_k * v_k);
		ALBEDO = c * core * (1.0 - UV.y * 0.7) * v_k * intensity * v_col.a;
		ALPHA = 1.0;
	}
}
"""

const CHUNK_SHADER := """
shader_type spatial;
render_mode cull_back, skip_vertex_transform;
uniform float now = 0.0;
varying float v_metal;

vec3 at_time(vec3 o, vec3 v0, float k, float t, float flutter, float seed) {
	vec3 vt = vec3(0.0, -9.8 / k, 0.0);
	vec3 p = o + vt * t + (v0 - vt) * ((1.0 - exp(-k * t)) / k);
	// a leaf side-slips and see-saws as it falls
	p.xz += vec2(sin(t * 5.3 + seed * 40.0), cos(t * 4.1 + seed * 23.0)) * flutter * min(t * 2.0, 1.0);
	return p;
}

mat3 axis_angle(vec3 ax, float a) {
	float c = cos(a);
	float s = sin(a);
	float t = 1.0 - c;
	return mat3(vec3(t * ax.x * ax.x + c, t * ax.x * ax.y + s * ax.z, t * ax.x * ax.z - s * ax.y),
		vec3(t * ax.x * ax.y - s * ax.z, t * ax.y * ax.y + c, t * ax.y * ax.z + s * ax.x),
		vec3(t * ax.x * ax.z + s * ax.y, t * ax.y * ax.z - s * ax.x, t * ax.z * ax.z + c));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // -, spin, drag
	vec3 ext = MODEL_MATRIX[2].xyz;  // its size
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z;
	float fy = INSTANCE_CUSTOM.w;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	vec3 nrm = vec3(0.0, 1.0, 0.0);
	v_metal = COLOR.a;
	if (age >= 0.0 && age < life) {
		float k = max(prm.z, 0.05);
		float flutter = prm.z > 2.0 ? 0.05 * prm.z : 0.0;
		float rest = min(min(ext.x, ext.y), ext.z) * 0.5;
		float tl = age;
		vec3 p = at_time(o, v0, k, age, flutter, seed);
		if (p.y < fy + rest) {
			// down: find when it landed, and leave it lying there
			float lo = 0.0;
			float hi = age;
			for (int i = 0; i < 9; i++) {
				float m = 0.5 * (lo + hi);
				if (at_time(o, v0, k, m, flutter, seed).y < fy + rest) {
					hi = m;
				} else {
					lo = m;
				}
			}
			tl = hi;
			p = at_time(o, v0, k, tl, flutter, seed);
			p.y = fy + rest;
		}
		vec3 ax = normalize(fract(sin(vec3(seed * 127.1, seed * 311.7, seed * 74.7)) * 43758.5453) - 0.5 + 1e-3);
		mat3 R = axis_angle(ax, seed * 6.2831 + prm.y * tl);
		float shrink = 1.0 - smoothstep(0.85, 1.0, age / life);
		wp = p + R * (VERTEX * ext * shrink);
		nrm = R * normalize(NORMAL / max(ext, vec3(1e-4)));
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * nrm);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.95, 0.3, v_metal);
	METALLIC = v_metal * 0.9;
}
"""
