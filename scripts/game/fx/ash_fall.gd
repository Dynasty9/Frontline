class_name AshFall
extends MultiMeshInstance3D
## Ash falling round a fire that has got a good hold: grey flakes turning over
## as they come down on the wind, a few with their edges still alight. One
## batch of flakes for the whole battle, in the air round the camera and shown
## only near a big fire (ash_fall.gdshader does the rest), so what it costs has
## a ceiling however much is burning. From a commander's height a flake is far
## smaller than a pixel, and none are drawn. Looks only.

const FLAKES := 2600
## The most fires it reckons with at once (the shader's `fires`): the nearest.
const FIRES := 6
## How far from a fire the camera may be and still see its ash.
const SEEN := 45.0
## How big a fire must be (its "k" times how hard it burns) to put up ash.
const LEAST := 0.5

var vfx: Vfx
var _wait := 0.0


func _init(effects: Vfx) -> void:
	vfx = effects
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var flake := QuadMesh.new()
	flake.size = Vector2.ONE
	multimesh.mesh = flake
	multimesh.instance_count = FLAKES
	for i: int in FLAKES:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	var m := ShaderMaterial.new()
	m.shader = load("res://scripts/shaders/vfx/ash_fall.gdshader")
	m.set_shader_parameter(&"wind", Fires.WIND)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (the shader puts the flakes round the camera, wherever this stands)
	custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)
	visible = false


## Whether this computer draws it: the browser and the lowest effects go without.
static func wanted() -> bool:
	return not Vfx.gl and Settings.fx_mult() > 0.4


## Which fires are near enough, a few times a second.
func tick(dt: float) -> void:
	_wait -= dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		visible = false
		return
	var m := material_override as ShaderMaterial
	if _wait <= 0.0:
		_wait = 0.25
		var near := near_fires(vfx.fire_views.fire_sources(), cam.global_position) if wanted() else []
		visible = not near.is_empty()
		if visible:
			_tell(m, near)
	if visible:
		# (ahead of the eye rather than round it: what's behind isn't seen)
		m.set_shader_parameter(&"middle", cam.global_position - cam.global_basis.z * 7.0)


## Draws it for a moment with no ash in it, so that its shader is ready before
## the first fire needs it.
func prewarm() -> void:
	if wanted():
		_wait = 2.0
		visible = true


func _tell(m: ShaderMaterial, near: Array) -> void:
	var at := PackedVector4Array()
	var share := PackedFloat32Array()
	for f: Array in near:
		var p: Vector3 = f[1]
		at.append(Vector4(p.x, p.y, p.z, f[2]))
		share.append(f[3])
	at.resize(FIRES)
	share.resize(FIRES)
	m.set_shader_parameter(&"fires", at)
	m.set_shader_parameter(&"share", share)
	m.set_shader_parameter(&"count", near.size())
	m.set_shader_parameter(&"noise_tex", vfx.noise_tex)
	m.set_shader_parameter(&"light", Vector3(vfx.fragment_light.r, vfx.fragment_light.g, vfx.fragment_light.b))
	m.set_shader_parameter(&"fire_light", vfx.fire_light)


## The fires whose ash can be seen from `eye`, nearest first, each [how far,
## where, how far its ash carries, how thick it falls], out of
## FireViews.fire_sources.
static func near_fires(sources: Array, eye: Vector3) -> Array:
	var out: Array = []
	for s: Array in sources:
		var where: Vector3 = s[0]
		var big := float(s[1]) * float(s[2])
		# (burning fuel goes up as soot, with hardly a flake in it)
		if big < LEAST:
			continue
		var away := where.distance_to(eye)
		if away > SEEN:
			continue
		var thick := clampf(big * 0.55, 0.0, 1.0) * (0.35 if int(s[3]) == Vfx.SMOKE_FUEL else 1.0)
		out.append([away, where, 7.0 + 5.0 * minf(big, 2.6), thick])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return out.slice(0, FIRES)
