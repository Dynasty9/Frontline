class_name VehiclePhotoBody
extends RefCounted
## Vehicle bodies modelled whole, with textures of their own, rather than
## assembled from parts: the shell the running gear, weapons and kit are then
## fitted to. A body is one mesh instance with its own levels of detail, left
## out of the parts' merge (Mats.collect takes only the shared surfaces). Made
## by tools/vehicles/photo_bodies; each is in assets/vehicles under its name.

const SHADER := "res://scripts/shaders/vehicle_photo_body.gdshader"

## (the cars were all pictured in the same cream)
const CREAM := {"paint_was": Color(0.87, 0.85, 0.8), "dust_reach": Vector2(0.3, 0.75)}
## Each body: the colour of the paint in its pictures (which the vehicle's own
## takes the place of) and how high the road's dust climbs it (see the
## shader's dust_reach).
const BODIES := {
	# (its bed floor 0.885 m up, its axles at z -1.65 and 1.4, its roof at 1.82 m)
	"pickup": {"paint_was": Color(0.86, 0.835, 0.775), "dust_reach": Vector2(0.45, 1.05)},
	"hatchback": CREAM, "saloon": CREAM, "estate": CREAM, "suv": CREAM, "van": CREAM, "ranch_pickup": CREAM,
	"supply_truck": {"paint_was": Color(0.68, 0.645, 0.545), "dust_reach": Vector2(0.7, 1.5)},
	"lorry": {"paint_was": Color(0.8, 0.78, 0.71), "dust_reach": Vector2(0.7, 1.4)},
	"hemtt": {"paint_was": Color(0.69, 0.62, 0.49), "dust_reach": Vector2(0.8, 1.6)},
	"tempest": {"paint_was": Color(0.71, 0.64, 0.52), "dust_reach": Vector2(0.8, 1.6)},
	"zamak": {"paint_was": Color(0.69, 0.65, 0.53), "dust_reach": Vector2(0.8, 1.5)},
	"humvee": {"paint_was": Color(0.69, 0.60, 0.48), "dust_reach": Vector2(0.6, 1.25)},
	"jltv": {"paint_was": Color(0.74, 0.67, 0.56), "dust_reach": Vector2(0.75, 1.6)},
	"tigr": {"paint_was": Color(0.70, 0.62, 0.49), "dust_reach": Vector2(0.75, 1.5)},
	"hunter": {"paint_was": Color(0.69, 0.61, 0.49), "dust_reach": Vector2(0.8, 1.6)},
	"ifrit": {"paint_was": Color(0.76, 0.69, 0.57), "dust_reach": Vector2(0.6, 1.5)},
	"strider": {"paint_was": Color(0.78, 0.69, 0.57), "dust_reach": Vector2(0.6, 1.4)},
	"ghosthawk": {"paint_was": Color(0.29, 0.29, 0.24), "dust_reach": Vector2(0.3, 0.9)},
	"heli": {"paint_was": Color(0.37, 0.36, 0.31), "dust_reach": Vector2(0.3, 0.9)},
	"gunship": {"paint_was": Color(0.4, 0.38, 0.34), "dust_reach": Vector2(0.5, 1.2)},
	"hummingbird": {"paint_was": Color(0.38, 0.37, 0.32), "dust_reach": Vector2(0.3, 0.8)},
	"hellcat": {"paint_was": Color(0.38, 0.36, 0.3), "dust_reach": Vector2(0.3, 0.8)},
	"huron": {"paint_was": Color(0.42, 0.4, 0.34), "dust_reach": Vector2(0.3, 1.0)},
	"orca": {"paint_was": Color(0.45, 0.45, 0.4), "dust_reach": Vector2(0.3, 0.8)},
	"mohawk": {"paint_was": Color(0.4, 0.39, 0.33), "dust_reach": Vector2(0.3, 0.9)},
	"btr": {"paint_was": Color(0.36, 0.36, 0.26), "dust_reach": Vector2(0.7, 1.5)},
	"bmp3": {"paint_was": Color(0.65, 0.6, 0.48), "dust_reach": Vector2(0.35, 1.2)},
	"nyx": {"paint_was": Color(0.58, 0.5, 0.35), "dust_reach": Vector2(0.3, 1.0)},
	# (never on a road, and the submersible keeps its own black)
	"sdv": {"paint_was": Color(0.2, 0.2, 0.2), "dust_reach": Vector2(-2.0, -1.0)},
	"water_scooter": {"paint_was": Color(0.91, 0.49, 0.23), "dust_reach": Vector2(-2.0, -1.0)},
	"quadbike": {"paint_was": Color(0.28, 0.33, 0.24), "dust_reach": Vector2(0.4, 0.9)},
	"tractor": {"paint_was": Color(0.8, 0.2, 0.2), "dust_reach": Vector2(0.5, 1.3)},
	"jeep": {"paint_was": Color(0.8, 0.72, 0.58), "dust_reach": Vector2(0.4, 1.0)},
	"jeep_open": {"paint_was": Color(0.8, 0.72, 0.58), "dust_reach": Vector2(0.4, 1.0)},
}

static var _shader: Shader
static var _materials := {}  # look -> ShaderMaterial, shared by every vehicle with it


## The body `key` (see BODIES) on the hull, in paint `col`, `up` metres higher
## than it was made. `extras` sets the shader's own touches (primer_door,
## sand_daubs) for vehicles that have them, and "camo" the army's painted steel
## (camo_tank and its like) it wears, `col` then being the tint over it, as on
## the parts built round it; `panelled` closes the windows a
## panel van has none of with body-coloured sheet. It goes on `parent`, the
## model's root unless its hull is a node of its own.
static func add(k: VehicleModels, key: String, col: Color, extras := {}, up := 0.0, panelled := false, parent: Node3D = null) -> void:
	var hull: Node3D = k.root if parent == null else parent
	var mesh: ArrayMesh = load(_file(key, "body.res"))
	var at := Vector3(0, up, 0)
	var body := MeshInstance3D.new()
	body.name = "PhotoBody"
	body.mesh = mesh
	body.position = at
	hull.add_child(body)
	Mats.set_material(body, _material(key, {} if k.burnt else extras, k.burnt))
	if not k.burnt:  # (no paint left to colour)
		var tint := col
		if extras.has("camo") and col != Color.WHITE:
			tint = Mats.tint_for(VehicleMaterials.key(extras.camo, "armor"), col)
		Mats.set_inst(body, &"tint", tint)
	# (its shadow from the same mesh, stepping down its detail sooner)
	ShadowProxies.cast_through_proxy(body, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var shadow := ShadowProxies.shadow_proxy_of(mesh)
	shadow.position = at
	hull.add_child(shadow)
	# (armour's small dark panes are part of the body itself)
	var cab := _file(key, "glass_cab.res")
	if not k.wreck and ResourceLoader.exists(cab):
		VehicleCab.mesh_glass(k, hull, load(cab) as ArrayMesh, at)
	var windows := _file(key, "glass_windows.res")
	if ResourceLoader.exists(windows):
		if panelled:
			k._add(hull, load(windows) as ArrayMesh, "car_paint", col, at, Vector3.ZERO, Vector3.ONE, false)
		elif not k.wreck:
			VehicleCab.mesh_glass(k, hull, load(windows) as ArrayMesh, at)


static func _file(key: String, file: String) -> String:
	return "res://assets/vehicles/%s/%s" % [key, file]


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
	m.set_shader_parameter("body_color", load(_file(key, "body_color.jpg")))
	m.set_shader_parameter("body_normal", load(_file(key, "body_normal.png")))
	m.set_shader_parameter("body_surface", load(_file(key, "body_surface.jpg")))
	m.set_shader_parameter("noise_tex", Mats.noise_tex())
	m.set_shader_parameter("paint_was", body.paint_was)
	m.set_shader_parameter("dust_reach", body.dust_reach)
	m.set_shader_parameter("burnt", burnt)
	for touch: String in extras:
		if touch != "camo":
			m.set_shader_parameter(touch, extras[touch])
			continue
		var steel := VehicleMaterials.preset(VehicleMaterials.key(extras.camo, "armor"))
		m.set_shader_parameter("camo", true)
		m.set_shader_parameter("camo_scale", steel.scale)
		for part: String in ["a", "b", "c", "d"]:
			m.set_shader_parameter("camo_" + part, steel["col_" + part])
	m.set_meta(&"takes_snow", true)
	_materials[look] = m
	return m
