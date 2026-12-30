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
const SMOKE_LONG := 15.0  # how far its smoke is followed, against its flame's height
const SMOKE_STEPS := 48
const LAMP_RANGE := 3.4  # how far a near one lights the ground, against its height
const REFRESH := 0.25

const FLAME := preload("res://scripts/shaders/vfx/oil_flame.gdshader")
const GLOW := preload("res://scripts/shaders/vfx/oil_glow.gdshader")
const SMOKE := preload("res://scripts/shaders/vfx/oil_smoke.gdshader")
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
	_smoke_mat = _material(SMOKE)
	_light_up()
	for i: int in _wells.size():
		_well(i)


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
	else:
		# (the burning ground round a far one is all that sets it down on the
		# plain: seen from the air, a bare jet hung in the haze on its point)
		fires.append_array([[Vector3.ZERO, Vector2(tall * 1.1, tall * 0.2)], [Vector3(0.1, 0, 0.3) * tall, Vector2(tall * 0.7, tall * 0.13)]])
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
	_smoke(foot + Vector3(0, tall * 0.5, 0), tall, seed_of)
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
func _smoke(at: Vector3, tall: float, seed_of: float) -> void:
	var m := _mesh(smoke_ribbon(tall, seed_of), _smoke_mat, at)
	m.extra_cull_margin = tall * 6.0
	Mats.set_inst(m, &"seed", seed_of)
	Mats.set_inst(m, &"speed", tall * 0.42)


## The way a fire's smoke goes, as a ribbon for oil_smoke.gdshader to draw it
## on. No two wells burn alike: one roars straight up, the next is laid over by
## the wind and drags its smoke along the desert.
static func smoke_ribbon(tall: float, seed_of: float) -> ArrayMesh:
	var bend := lerpf(0.55, 1.5, seed_of)
	var wind := Fires.WIND.normalized()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p := Vector3.ZERO
	var step := tall * SMOKE_LONG / SMOKE_STEPS
	var widths := 0.0
	for i: int in SMOKE_STEPS + 1:
		var age := float(i) / SMOKE_STEPS
		# (up off the fire, then over with the wind, never quite level)
		var lean := lerpf(0.12, 1.32, 1.0 - exp(-age * 4.5 * bend))
		var go := Vector3.UP * cos(lean) + wind * sin(lean)
		var half := tall * (0.13 + 2.3 * pow(age, 0.85))
		for side: int in 2:
			st.set_uv(Vector2(side, widths))
			st.set_uv2(Vector2(half, age))
			st.set_normal(go)
			st.add_vertex(p)
		p += go * step
		widths += step / half
	for i: int in SMOKE_STEPS:
		for v: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + v)
	return st.commit()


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
