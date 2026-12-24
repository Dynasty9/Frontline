class_name VehiclePhotoBody
extends RefCounted
## Vehicle bodies modelled whole, with textures of their own, rather than
## assembled from parts: the shell the running gear, weapons and kit are then
## fitted to. A body is one mesh instance with its own levels of detail, left
## out of the parts' merge (Mats.collect takes only the shared surfaces).

const SHADER := "res://scripts/shaders/vehicle_photo_body.gdshader"

static var _shader: Shader
static var _materials := {}  # look -> ShaderMaterial, shared by every truck with it
static var _pickup_glass: ArrayMesh


## The double-cab pickup's body (assets/vehicles/pickup): bonnet, open cab with
## its seats and dash, ribbed bed with the tailgate shut, lamps, bumpers and
## mirrors, in paint `col`. Its bed floor is 0.885 m up, its axles at z -1.65
## and 1.4, its roof at 1.82 m.
static func pickup(k: VehicleModels, col: Color, primer_door: bool, sand_daubs: bool) -> void:
	var mesh: ArrayMesh = preload("res://assets/vehicles/pickup/body.res")
	var body := MeshInstance3D.new()
	body.name = "PhotoBody"
	body.mesh = mesh
	k.root.add_child(body)
	Mats.set_material(body, _pickup_material(primer_door, sand_daubs, k.burnt))
	Mats.set_inst(body, &"tint", col)
	# (its shadow from the same mesh, stepping down its detail sooner)
	ShadowProxies.cast_through_proxy(body, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	k.root.add_child(ShadowProxies.shadow_proxy_of(mesh))
	if not k.wreck:
		VehicleCab.mesh_glass(k, k.root, _glass())


static func _pickup_material(primer_door: bool, sand_daubs: bool, burnt: bool) -> ShaderMaterial:
	var look := "%s/%s/%s" % [primer_door, sand_daubs, burnt]
	if _materials.has(look):
		return _materials[look]
	if _shader == null:
		var source: String = (load(SHADER) as Shader).code
		_shader = CloudShadow.make(Mats.code(source.replace("// RAIN_COVER", Mats.RAIN_COVER)))
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("body_color", preload("res://assets/vehicles/pickup/body_color.jpg"))
	m.set_shader_parameter("body_normal", preload("res://assets/vehicles/pickup/body_normal.png"))
	m.set_shader_parameter("body_surface", preload("res://assets/vehicles/pickup/body_surface.jpg"))
	m.set_shader_parameter("noise_tex", Mats.noise_tex())
	m.set_shader_parameter("primer_door", primer_door)
	m.set_shader_parameter("sand_daubs", sand_daubs)
	m.set_shader_parameter("burnt", burnt)
	m.set_meta(&"takes_snow", true)
	_materials[look] = m
	return m


## The cab's panes in one sheet, set into the middle of its pillars, which
## hide their edges: the windscreen, the back window and one pane a side
## running behind the door pillar.
static func _glass() -> ArrayMesh:
	if _pickup_glass != null:
		return _pickup_glass
	var panes := [
		[Vector3(-0.74, 1.27, -1.0), Vector3(0.74, 1.27, -1.0), Vector3(0.6, 1.73, -0.55), Vector3(-0.6, 1.73, -0.55)],
		[Vector3(0.74, 1.27, 0.84), Vector3(-0.74, 1.27, 0.84), Vector3(-0.61, 1.73, 0.82), Vector3(0.61, 1.73, 0.82)],
	]
	for s: float in [-1.0, 1.0]:
		panes.append([Vector3(s * 0.775, 1.24, -0.9), Vector3(s * 0.775, 1.24, 0.78), Vector3(s * 0.64, 1.73, 0.76), Vector3(s * 0.64, 1.73, -0.47)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for pane: Array in panes:
		var middle: Vector3 = (pane[0] + pane[2]) * 0.5
		for i: int in [0, 1, 2, 0, 2, 3]:
			var at: Vector3 = pane[i]
			# (leaning out toward the edges, as pressed glass curves: VehicleGlazing.CROWN)
			var face: Vector3 = (pane[1] - pane[0]).cross(pane[3] - pane[0]).normalized()
			if face.dot(middle - Vector3(0, 1.45, 0)) < 0.0:
				face = -face
			st.set_normal((face + (at - middle).normalized() * VehicleGlazing.CROWN).normalized())
			st.add_vertex(at)
	_pickup_glass = ModelLod.with_levels(st.commit())
	return _pickup_glass
