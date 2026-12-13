class_name SeaInspection
extends SubViewport
## Independent depth lets the closest plate show through the visible skin.
## The weapon pass reuses the actual meshes, with the hull masking far guns.

const MASK := preload("res://scripts/game/sea/mount_mask.gdshader")
const OUTLINE := preload("res://scripts/game/sea/mount_outline.gdshader")
const CODES := [Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3(0,1,1)]
var camera := Camera3D.new()
var model: SeaModel
var parts: Dictionary[SeaSpec.Mount,Node3D] = {}
var point := Vector2.INF
var selected: SeaSpec.Mount
var pinned := false
var pressed := Vector2.INF
var category := -1
var dirty := true
var edge := ShaderMaterial.new()
var stroke := ColorRect.new()
var shapes: Node3D


func _init(vessel: SeaModel) -> void:
	own_world_3d = true
	transparent_bg = true
	gui_disable_input = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	camera.environment = env
	light(self,env,false)
	edge.shader = OUTLINE
	for i: int in 4:
		edge.set_shader_parameter(["main_gun","secondary","tubes","light_aa"][i],hue(i))
	stroke.material = edge
	add_child(stroke)
	stroke.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fit(vessel)


## Keep the multisampled color and depth buffers when changing ships
## or switching layers. Only the mesh instances need to change.
func fit(vessel: SeaModel) -> void:
	if shapes:
		shapes.hide()
		shapes.queue_free()
	shapes = Node3D.new()
	add_child(shapes)
	model = vessel
	parts.clear()
	selected = null
	pinned = false
	pressed = Vector2.INF
	dirty = true
	stroke.visible = model.mask == 0
	if stroke.visible:
		_weapons()
	elif model.cutaway.get_child_count():
		var steel := model.cutaway.get_child(-1) as MeshInstance3D
		SeaMesh.mount(shapes,steel.mesh,steel.material_override)


static func light(parent: Node, env: Environment, studio := true) -> void:
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dbeafa")
	env.ambient_light_energy = 0.68
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffefd4")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-48,-116,0)
	parent.add_child(sun)
	if not studio:
		return
	# The inspection camera is orthographic. A single shadow map lights
	# the whole part and only updates when the player moves the preview.
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 93
	sun.shadow_bias = .012
	sun.shadow_normal_bias = .32
	sun.light_energy = 2.26
	env.ambient_light_energy = .40
	env.ssao_enabled = bool(Settings.v.ssao) and RenderingServer.get_current_rendering_method()=="forward_plus"
	env.ssao_radius = .39
	env.ssao_intensity = 2.2
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-24,54,0)
	rim.light_color = Color("badfff")
	rim.light_energy = 1.61
	parent.add_child(rim)


static func hue(type: int) -> Color:
	return [UiKit.ACCENT,UiKit.INTEL,UiKit.GOOD,UiKit.TEXT][type]


func _weapons() -> void:
	var shade := ShaderMaterial.new()
	shade.shader = MASK
	shade.set_shader_parameter("code",Vector3.ZERO)
	for hull: Node in model.bare.get_children():
		if hull is MeshInstance3D and hull != model.flag:
			SeaMesh.mount(shapes,hull.mesh,shade).transform = hull.transform
	var mounts := model.ship.spec.mounts
	for m: SeaSpec.Mount in mounts + model.aa:
		var base := Node3D.new()
		parts[m] = base
		shapes.add_child(base)
		if m.hidden:
			continue
		var tint := ShaderMaterial.new()
		tint.shader = MASK
		tint.set_shader_parameter("code",CODES[m.type])
		if m.type == SeaSpec.Battery.AA:
			var mesh := model.art.parts[m.model]
			SeaMesh.mount(base,mesh,tint)
		else:
			var i := mounts.find(m)
			var pivot := model.mount_nodes[i]
			var housing := pivot.get_child(0) as MeshInstance3D
			SeaMesh.mount(base,housing.mesh,tint)
			if model.barrels[i]:
				SeaMesh.mount(base,model.barrels[i].mesh,tint)
	train()


func train() -> void:
	var mounts := model.ship.spec.mounts
	for i: int in mounts.size():
		var base := parts[mounts[i]]
		base.transform = model.mount_nodes[i].transform
		if model.barrels[i]:
			(base.get_child(1) as MeshInstance3D).transform = model.barrels[i].transform
	for i: int in model.aa.size():
		var m := model.aa[i]
		var parent := model.mount_nodes[m.parent].transform if m.parent >= 0 else Transform3D.IDENTITY
		parts[m].transform = parent * SeaExterior.light_site(model.ship.spec.layout.aa[i])
	point = Vector2.INF
	dirty = true


func sync(cam: Camera3D, px: Vector2i, scale_ui: float) -> void:
	var frame := model.transform.affine_inverse() * cam.get_camera_transform()
	var ortho := cam.projection == Camera3D.PROJECTION_ORTHOGONAL
	var changed := size != px or not frame.is_equal_approx(camera.transform)
	changed = changed or (cam.size != camera.size if ortho else cam.fov != camera.fov)
	if not dirty and not changed:
		return
	if changed:
		point = Vector2.INF
	if size != px:
		size = px
		edge.set_shader_parameter("weight",1.05*scale_ui)
	if ortho:
		camera.set_orthogonal(cam.size,cam.near,cam.far)
	else:
		camera.set_perspective(cam.fov,cam.near,cam.far)
	camera.transform = frame
	render_target_update_mode = SubViewport.UPDATE_ONCE
	dirty = false


func filter(type: int) -> void:
	category = type
	point = Vector2.INF
	for m: SeaSpec.Mount in parts:
		parts[m].visible = type < 0 or int(m.type) == type
	if selected and not parts[selected].visible:
		select(null)
		pinned = false
	dirty = true


func select(m: SeaSpec.Mount) -> void:
	if m == selected:
		return
	for changed: SeaSpec.Mount in [selected,m]:
		if changed and not changed.hidden:
			var gun := parts[changed].get_child(0) as MeshInstance3D
			gun.material_override.set_shader_parameter("code",Vector3.ONE if changed == m else CODES[changed.type])
	selected = m
	dirty = true


func hover(at: Vector2, panel_size: Vector2) -> void:
	if not pinned and (point != at or selected and not at.is_finite()):
		point = at
		select(pick(at,panel_size) if at.is_finite() else null)


func click(e: InputEvent, at: Vector2, panel_size: Vector2) -> void:
	if e is InputEventMouseMotion and at.distance_to(pressed) > 5.0:
		pressed = Vector2.INF
	if not e is InputEventMouseButton or e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		pressed = Vector2.INF if e.shift_pressed or e.double_click else at
	elif at.distance_to(pressed) <= 5.0:
		var site := pick(at,panel_size)
		pinned = site != null and (site != selected or not pinned)
		select(site)
		pressed = Vector2.INF


## These parts have a rigid transform. Both the outline picker and
## the orbit camera use their actual surface, including empty bores.
static func depth(part: MeshInstance3D, ray: Vector3, dir: Vector3, limit: float) -> float:
	var local := part.global_transform.affine_inverse()
	var from := local*ray
	var towards := local.basis*dir
	var box := part.get_aabb()
	var entry: Variant = box.intersects_ray(from,towards)
	if entry == null or (from.distance_to(entry)>limit and not box.has_point(from)):
		return limit
	var mesh := part.mesh
	var surface: TriangleMesh = mesh.get_meta(&"pick") if mesh.has_meta(&"pick") else mesh.generate_triangle_mesh()
	var face := surface.intersect_ray(from,towards)
	return limit if face.is_empty() else minf(limit,from.distance_to(face.position))


## Test the mesh under the pointer first. A small screen-space margin
## makes the AA nests usable even on a full-length ship.
func pick(at: Vector2, panel_size: Vector2) -> SeaSpec.Mount:
	var q := at * Vector2(size) / panel_size
	var ray := camera.project_ray_origin(q)
	var dir := camera.project_ray_normal(q)
	var closest := INF
	var hit: SeaSpec.Mount
	var margin := 8.0
	var assist: SeaSpec.Mount
	for m: SeaSpec.Mount in parts:
		var base := parts[m]
		if m.hidden or not base.visible or camera.is_position_behind(base.position):
			continue
		var pos := camera.unproject_position(base.position)*panel_size/Vector2(size)
		var d := at.distance_to(pos)
		if d < margin:
			margin = d
			assist = m
		for part: MeshInstance3D in base.get_children():
			var t := depth(part,ray,dir,closest)
			if t<closest:
				closest = t
				hit = m
	var site := hit if hit else assist
	if site:
		# The outline stops at the near hull. Don't let a ray through the
		# ship silently select a battery on the opposite side.
		var ship := model.ship
		var blocks := ship.spec.hull().trace(ship.spec,ray,dir,ship.train,SeaArmor.EXTERIOR)
		var reach := closest if hit else ray.distance_to(parts[site].position) - site.radius
		if not blocks.is_empty() and blocks[0].t < reach - 1.0 and (blocks[0].plate.mount < 0 or blocks[0].plate.mount != ship.spec.mounts.find(site)):
			return null
	return site
