class_name VehiclePhotoBody
extends RefCounted
## Vehicle bodies modelled whole, with textures of their own, rather than
## assembled from parts: the shell the running gear, weapons and kit are then
## fitted to. A body is one mesh instance with its own levels of detail, left
## out of the parts' merge (Mats.collect takes only the shared surfaces).

const SHADER := "res://scripts/shaders/vehicle_photo_body.gdshader"

## Each body: its mesh and pictures, the colour of the paint in them (which the
## vehicle's own takes the place of), how high the road's dust climbs it (see
## the shader's dust_reach) and its panes, corner by corner, set into the
## middle of their frames, which hide their edges ("sides" are mirrored).
const BODIES := {
	# (its bed floor 0.885 m up, its axles at z -1.65 and 1.4, its roof at 1.82 m)
	"pickup": {
		"mesh": preload("res://assets/vehicles/pickup/body.res"),
		"color": preload("res://assets/vehicles/pickup/body_color.jpg"),
		"normal": preload("res://assets/vehicles/pickup/body_normal.png"),
		"surface": preload("res://assets/vehicles/pickup/body_surface.jpg"),
		"paint_was": Color(0.86, 0.835, 0.775), "dust_reach": Vector2(0.45, 1.05),
		"panes": [
			[Vector3(-0.74, 1.27, -1.0), Vector3(0.74, 1.27, -1.0), Vector3(0.6, 1.73, -0.55), Vector3(-0.6, 1.73, -0.55)],
			[Vector3(0.74, 1.27, 0.84), Vector3(-0.74, 1.27, 0.84), Vector3(-0.61, 1.73, 0.82), Vector3(0.61, 1.73, 0.82)],
		],
		"sides": [[Vector3(0.775, 1.24, -0.9), Vector3(0.775, 1.24, 0.78), Vector3(0.64, 1.73, 0.76), Vector3(0.64, 1.73, -0.47)]],
	},
}

static var _shader: Shader
static var _materials := {}  # look -> ShaderMaterial, shared by every vehicle with it
static var _glass := {}  # body -> its panes in one sheet


## The body `key` (see BODIES) on the hull, in paint `col`, `up` metres higher
## than it was made. `extras` sets the shader's own touches (primer_door,
## sand_daubs) for vehicles that have them.
static func add(k: VehicleModels, key: String, col: Color, extras := {}, up := 0.0) -> void:
	var mesh: ArrayMesh = BODIES[key].mesh
	var at := Vector3(0, up, 0)
	var body := MeshInstance3D.new()
	body.name = "PhotoBody"
	body.mesh = mesh
	body.position = at
	k.root.add_child(body)
	Mats.set_material(body, _material(key, extras, k.burnt))
	Mats.set_inst(body, &"tint", col)
	# (its shadow from the same mesh, stepping down its detail sooner)
	ShadowProxies.cast_through_proxy(body, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var shadow := ShadowProxies.shadow_proxy_of(mesh)
	shadow.position = at
	k.root.add_child(shadow)
	if not k.wreck:
		VehicleCab.mesh_glass(k, k.root, _panes(key), at)


static func _material(key: String, extras: Dictionary, burnt: bool) -> ShaderMaterial:
	var look := "%s/%s/%s" % [key, extras, burnt]
	if _materials.has(look):
		return _materials[look]
	if _shader == null:
		var source: String = (load(SHADER) as Shader).code
		_shader = CloudShadow.make(Mats.code(source.replace("// RAIN_COVER", Mats.RAIN_COVER)))
	var body: Dictionary = BODIES[key]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("body_color", body.color)
	m.set_shader_parameter("body_normal", body.normal)
	m.set_shader_parameter("body_surface", body.surface)
	m.set_shader_parameter("noise_tex", Mats.noise_tex())
	m.set_shader_parameter("paint_was", body.paint_was)
	m.set_shader_parameter("dust_reach", body.dust_reach)
	m.set_shader_parameter("burnt", burnt)
	for touch: String in extras:
		m.set_shader_parameter(touch, extras[touch])
	m.set_meta(&"takes_snow", true)
	_materials[look] = m
	return m


## A body's panes in one sheet.
static func _panes(key: String) -> ArrayMesh:
	if _glass.has(key):
		return _glass[key]
	var body: Dictionary = BODIES[key]
	var panes: Array = (body.panes as Array).duplicate()
	for side: Array in body.sides:
		panes.append(side)
		panes.append(side.map(func(p: Vector3) -> Vector3: return Vector3(-p.x, p.y, p.z)))
	var all := AABB(panes[0][0], Vector3.ZERO)
	for pane: Array in panes:
		for p: Vector3 in pane:
			all = all.expand(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pane: Array in panes:
		var middle: Vector3 = (pane[0] + pane[2]) * 0.5
		var face: Vector3 = (pane[1] - pane[0]).cross(pane[3] - pane[0]).normalized()
		if face.dot(middle - all.get_center()) < 0.0:
			face = -face
		for i: int in [0, 1, 2, 0, 2, 3]:
			var at: Vector3 = pane[i]
			# (leaning out toward the edges, as pressed glass curves: VehicleGlazing.CROWN)
			st.set_normal((face + (at - middle).normalized() * VehicleGlazing.CROWN).normalized())
			st.add_vertex(at)
	_glass[key] = ModelLod.with_levels(st.commit())
	return _glass[key]
