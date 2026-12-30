class_name OilFires
extends Node3D
## (view) Blown oil wells on fire round a battlefield (Missions.wells): each a
## roaring jet of flame out of a broken wellhead, the black smoke of it leaning
## away downwind for hundreds of metres, its glow in the dusty air, and for
## those near enough to walk up to, its light on the ground and the lake of
## crude round it.
##
## The far ones stand past the edge of the map, where a sandstorm's own fog has
## closed in long before. A fire that size is still seen through it, dimmer and
## browner the further off, so these are drawn without the scene's fog and
## given that veil themselves (VEIL_FROM, VEIL_SPAN). Looks only: every player's
## game puts them up from the mission's own list.

const VEIL_FROM := 80.0  # metres of air that hide nothing
const VEIL_SPAN := 1300.0  # and how much further until two thirds are hidden
const SMOKE_LIFE := 30.0  # how long a billow is followed (s)
const LAMP_RANGE := 3.4  # how far a near one lights the ground, against its height
const REFRESH := 0.25

const FLAME := preload("res://scripts/shaders/vfx/oil_flame.gdshader")
const GLOW := preload("res://scripts/shaders/vfx/oil_glow.gdshader")
const POOL := preload("res://scripts/shaders/vfx/oil_pool.gdshader")

var world: World
var _wells: Array = []  # [where, how tall its flame stands (m)]
var _flame_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _pool_mat: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _t := 0.0


func _init(w: World, wells: Array) -> void:
	world = w
	_wells = wells
	name = "OilFires"


func _ready() -> void:
	var vfx: Vfx = world.fx.vfx
	_flame_mat = _material(FLAME)
	_glow_mat = _material(GLOW)
	_glow_mat.render_priority = -1
	_pool_mat = _material(POOL)
	_pool_mat.set_shader_parameter("noise_tex", vfx.noise_tex)
	_smoke_mat = vfx.flare_smoke_mat.duplicate()
	var sh := Shader.new()
	sh.code = veiled(vfx.flare_smoke_mat.shader.code)
	_smoke_mat.shader = sh
	_light_up()
	for i: int in _wells.size():
		_well(i)


## The battle's smoke shader, but out of the scene's fog and seen through the
## dust like the flames.
static func veiled(code: String) -> String:
	code = code.replace("render_mode unshaded,", "render_mode unshaded, fog_disabled,")
	code = code.replace("instance uniform vec3 local_light", "uniform vec3 veil_col = vec3(0.4, 0.3, 0.2);\nuniform float veil_from = 80.0;\nuniform float veil_span = 700.0;\nuniform vec3 veil_glow = vec3(0.0);\ninstance uniform vec3 local_light")
	return code.replace("	ALBEDO = color;", "	float veil_sun = pow(max(dot(normalize(VERTEX), normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz)), 0.0), 8.0);\n	ALBEDO = mix(veil_col + veil_glow * veil_sun, color, exp(-max(length(VERTEX) - veil_from, 0.0) / veil_span));")


func _material(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


## Whether a place is on the map, where a player can stand beside it.
static func near(p: Vector3) -> bool:
	return absf(p.x) < MapDims.HALF - 4.0 and absf(p.z) < MapDims.HALF - 4.0


func _well(i: int) -> void:
	var p: Vector3 = _wells[i][0]
	var tall: float = _wells[i][1]
	var by := near(p)
	var lim := MapDims.HALF - 6.0
	var foot := Vector3(p.x, world.ground_y(Vector3(clampf(p.x, -lim, lim), 0, clampf(p.z, -lim, lim))), p.z)
	var seed_of := fposmod(i * 0.618034, 1.0)
	if not by:
		foot.y -= tall * 0.1  # (its foot lies behind the last rise, not on the haze over it)
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0, 0.5, 0)
	# (the jet out of the pipe, and where the fallen crude burns round its foot)
	var fires := [[Vector3(0, 1.4 if by else 0.0, 0), Vector2(tall * 0.8, tall)]]
	if by:
		fires.append_array([[Vector3(0.17, 0, 0.06) * tall, Vector2(tall * 0.5, tall * 0.2)], [Vector3(-0.13, 0, 0.14) * tall, Vector2(tall * 0.38, tall * 0.13)], [Vector3(-0.05, 0, -0.18) * tall, Vector2(tall * 0.44, tall * 0.16)]])
	for k: int in fires.size():
		var f := _mesh(quad, _flame_mat, foot + (fires[k][0] as Vector3))
		var size: Vector2 = fires[k][1]
		f.scale = Vector3(size.x, size.y, 1.0)
		f.extra_cull_margin = tall
		f.sorting_offset = 4.0
		Mats.set_inst(f, &"seed", seed_of + k * 0.31)
		Mats.set_inst(f, &"tall", size.y)
		Mats.set_inst(f, &"pooled", 1.0 if k > 0 else 0.0)
	var halo := _mesh(QuadMesh.new(), _glow_mat, foot + Vector3(0, tall * 0.5, 0))
	halo.scale = Vector3(tall * 7.0, tall * 5.0, 1.0)
	halo.extra_cull_margin = tall * 4.0
	Mats.set_inst(halo, &"seed", seed_of)
	_smoke(foot + Vector3(0, tall * 0.52, 0), tall, by)
	if not by:
		return
	_pool(foot, tall, seed_of)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.5, 0.18)
	lamp.omni_range = tall * LAMP_RANGE
	lamp.omni_attenuation = 1.1
	lamp.light_specular = 0.6
	lamp.set_meta(&"seed", seed_of)
	add_child(lamp)
	lamp.global_position = foot + Vector3(0, tall * 0.4, 0)
	_lamps.append(lamp)


func _mesh(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = at
	return m


## The smoke: black and solid off the flame, thrown up by the heat, then taken
## by the wind and drawn out as it thins.
func _smoke(at: Vector3, tall: float, by: bool) -> void:
	var vfx: Vfx = world.fx.vfx
	var look: Dictionary = Vfx.SMOKE_LOOKS[Vfx.SMOKE_FUEL]
	var k := tall / 30.0
	# (no two wells burn alike: one roars straight up, the next is laid over by
	# the wind and drags its smoke along the desert)
	var bend := lerpf(0.75, 1.9, fposmod(absf(at.x) * 0.37 + absf(at.z) * 0.61, 1.0))
	var pm := vfx._pm(Vector3(0.12 * bend, 1.0, 0.05 * bend), 9.0, 9.0 * k, 14.0 * k, Vector3(Fires.WIND.x * bend, 0.05, Fires.WIND.z * bend) * 0.62 * k, 58.0 * k, 80.0 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.2 * k
	pm.damping_min = 0.24 * k
	pm.damping_max = 0.34 * k
	pm.angular_velocity_min = -5.0
	pm.angular_velocity_max = 5.0
	pm.lifetime_randomness = 0.2
	# (a share of the full size: a curve is held to 1)
	pm.scale_curve = vfx._curve([Vector2(0, 0.3), Vector2(0.12, 0.52), Vector2(0.5, 0.82), Vector2(1, 1.0)])
	var c0: Color = look.c0
	var c1: Color = look.c1
	pm.color_ramp = vfx._ramp([0.0, 0.03, 0.55, 1.0], [Color(c0, 0.0), Color(c0, 1.0), Color(c0.lerp(c1, 0.7), 0.8), Color(c1, 0.0)])
	var s := vfx._sys(maxi(16, int((190 if by else 140) * clampf(Settings.fx_mult(), 0.6, 1.0))), SMOKE_LIFE, pm, _smoke_mat)
	s.one_shot = false
	s.explosiveness = 0.0
	s.randomness = 0.08  # (an even stream: gaps in it cut the column into beads)
	s.preprocess = SMOKE_LIFE
	s.visibility_aabb = AABB(Vector3(-90, -20, -90) * k, Vector3(560, 420, 360) * k)
	s.emitting = true
	Mats.set_inst(s, &"soot", 0.75)
	# (never over 1: past it a solid puff takes away what is behind it, and the
	# column breaks into black and pale patches)
	Mats.set_inst(s, &"smoke_density", 1.0)
	Mats.set_inst(s, &"frame_end", 52.0)
	Mats.set_inst(s, &"local_light", Vector3(1.0, 0.33, 0.07))
	var node := Vfx.part(s)
	add_child(node)
	node.global_position = at


## The lake of crude round a near one, laid over the ground's own shape.
func _pool(foot: Vector3, tall: float, seed_of: float) -> void:
	const CELLS := 20
	var wide := tall * 1.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in CELLS + 1:
		for x: int in CELLS + 1:
			var uv := Vector2(x, z) / CELLS
			var off := Vector3((uv.x - 0.5) * wide, 0, (uv.y - 0.5) * wide)
			off.y = world.ground_y(foot + off) - foot.y + 0.07
			st.set_uv(uv)
			st.set_normal(Vector3.UP)
			st.add_vertex(off)
	for z: int in CELLS:
		for x: int in CELLS:
			var a := z * (CELLS + 1) + x
			for v: int in [a, a + 1, a + CELLS + 1, a + 1, a + CELLS + 2, a + CELLS + 1]:
				st.add_index(v)
	var pool := _mesh(st.commit(), _pool_mat, foot)
	pool.sorting_offset = -40.0  # (on the ground: under every cloud over it)
	Mats.set_inst(pool, &"seed", seed_of)


## The dust's colour as the light turns, and the sun's on the smoke.
func _light_up() -> void:
	var at: Atmosphere = world.atmo
	if at == null or at.env == null:
		return
	var f := at.env.fog_light_color.srgb_to_linear() * at.env.fog_light_energy
	var veil := Vector3(f.r, f.g, f.b)
	# (the storm glows toward the sun, and so must the dust in front of a fire
	# that side, or its smoke stands out as a brown cut-out)
	var s := at.sun.light_color.srgb_to_linear() * at.sun.light_energy * at.env.fog_sun_scatter
	var glow := Vector3(s.r, s.g, s.b)
	for m: ShaderMaterial in [_flame_mat, _smoke_mat]:
		Mats.set_shared(m, &"veil_col", veil)
		Mats.set_shared(m, &"veil_glow", glow)
		Mats.set_shared(m, &"sun_dir", world.fx.vfx.flare_smoke_mat.get_shader_parameter("sun_dir"))
	for m: ShaderMaterial in [_flame_mat, _smoke_mat, _glow_mat]:
		Mats.set_shared(m, &"veil_from", VEIL_FROM)
		Mats.set_shared(m, &"veil_span", VEIL_SPAN)
	for key: String in ["sun_dir", "sun_col", "sun_energy", "amb_col", "amb_energy"]:
		Mats.set_shared(_smoke_mat, StringName(key), world.fx.vfx.flare_smoke_mat.get_shader_parameter(key))


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = REFRESH
		_light_up()
	var now := world.time
	for l: OmniLight3D in _lamps:
		var ph := float(l.get_meta(&"seed")) * 40.0
		l.light_energy = 16.0 * world.fx.vfx.fire_light * (0.84 + 0.09 * sin(now * 6.1 + ph) + 0.05 * sin(now * 13.7 + ph * 2.0) + 0.04 * sin(now * 23.0))
