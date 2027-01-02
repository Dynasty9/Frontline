class_name SeaScene
extends Node3D
## A sparse chart in world metres. The wave grid follows the camera's
## subject. The wave texture and collision coastline stay in world space.

var env := Environment.new()
var sun := DirectionalLight3D.new()
var shore := Node3D.new()
var plane: MeshInstance3D
var sea := ShaderMaterial.new()
var coast := ShaderMaterial.new()
var headings := PackedVector4Array()
var shapes := PackedVector4Array()
var showing_fan := false
var scoped := false


func _ready() -> void:
	var sky := ShaderMaterial.new()
	sky.shader = Shader.new()
	sky.shader.code = Atmosphere.PHOTO_SKY_SHADER
	sky.set_shader_parameter("panorama", Atmosphere.PANORAMA)
	sky.set_shader_parameter("rotation", Atmosphere.photo_rotation(46, -72))
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.background_color = Color("172836")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.58
	# The dark lower hemisphere of the sky hides waterline hits in
	# Compatibility. Blend in cool light reflected off the water.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		env.ambient_light_color = Color("cdd8df")
		env.ambient_light_sky_contribution = .48
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.82
	env.fog_enabled = true
	env.fog_light_color = Color("98c1df")
	env.fog_light_energy = 0.82
	env.fog_sky_affect = 0.08
	env.fog_density = 0.000041
	env.ssao_enabled = bool(Settings.v.ssao) and RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = 2.6
	env.ssao_intensity = 2.4
	sun.rotation_degrees = Vector3(-46,-72,0)
	sun.light_color = Color("ffeacb")
	sun.light_energy = 1.04
	sun.shadow_enabled = Settings.v.shadows > 0
	sun.directional_shadow_max_distance = 465
	sun.shadow_normal_bias = 0.78
	add_child(sun)
	add_child(shore)
	sea.shader = preload("res://scripts/game/sea/ocean.gdshader")
	sea.set_shader_parameter("sea_waves", WaterView._sea_waves())
	sea.set_shader_parameter("sun", sun.basis.z)
	sea.set_shader_parameter("quality", int(Settings.v.water))
	sea.render_priority = -10
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(2, 2)
	mesh.subdivide_width = 220 if Settings.v.water > 0 else 80
	mesh.subdivide_depth = mesh.subdivide_width
	plane = SeaMesh.mount(self, mesh, sea, 0.0)
	plane.custom_aabb = AABB(Vector3(-62000,-4,-62000), Vector3(124000,8,124000))
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	headings.resize(6)
	shapes.resize(6)
	coast.shader = preload("res://scripts/game/sea/coast.gdshader")
	coast.set_shader_parameter("rock", Pictures.of("res://assets/terrain/rock_face_03_color_height.png"))
	coast.set_shader_parameter("scree", Pictures.of("res://assets/terrain/aerial_grass_rock_color_height.png"))


func dry_dock(on: bool) -> void:
	plane.visible = not on
	shore.visible = not on
	env.background_mode = Environment.BG_COLOR if on else Environment.BG_SKY
	env.fog_enabled = not on


## The water preview shows one bank. The larger chart plots all of them.
## Keep it on the water so it cannot draw over a hull or an island.
func torpedo_lane(s: SeaShip, bank: int, aim := Vector3.ZERO) -> void:
	if bank<0:
		if showing_fan:
			sea.set_shader_parameter("torp_fan",Vector3.ZERO)
		showing_fan = false
		return
	showing_fan = true
	var m := s.spec.mounts[bank]
	var origin := s.pose*m.pos
	var dir := Vector2(aim.x-origin.x,aim.z-origin.z).normalized()
	sea.set_shader_parameter("launcher",Vector4(origin.x,origin.z,dir.x,dir.y))
	var half_angle := SeaGuns.spread_angle(s)*(m.barrels-1)*.5
	sea.set_shader_parameter("torp_fan",Vector3(s.range_m(),tan(half_angle),float(s.ready(bank))))


## The helm's 465 m shadow reach stops kilometres short of the
## binocular target. Reserve the last sun cascade for just that hull.
func light_target(eye: Camera3D, model: SeaModel) -> void:
	if not model:
		if scoped:
			sun.directional_shadow_max_distance = 465
			sun.directional_shadow_split_3 = .5
			sun.directional_shadow_fade_start = .8
			sun.shadow_normal_bias = .78
			scoped = false
		return
	var spec := model.ship.spec
	var depth := (eye.position-model.position).dot(eye.basis.z)
	var half_depth := .55*spec.length*absf(eye.basis.z.dot(model.basis.z))+.7*spec.beam+30.0
	var reach := snappedf(maxf(370.0,depth+half_depth+18.0),8.0)
	sun.directional_shadow_max_distance = reach
	sun.directional_shadow_split_3 = clampf((depth-half_depth-eye.near)/(reach-eye.near),.5,.998)
	sun.directional_shadow_fade_start = 1.0
	sun.shadow_normal_bias = .52
	scoped = true


func animate(focus: Vector3, models: Array[SeaModel], time: float, fx: SeaFx = null) -> void:
	plane.position = Vector3(focus.x,0,focus.z)
	var n := 0
	for model: SeaModel in models:
		var s := model.ship
		if not model.visible:
			continue
		var f := s.heading_vector()
		headings[n] = Vector4(model.position.x, model.position.z, f.x, f.z)
		var wake := absf(s.knots)/s.spec.speed if s.sunk_at < 0 else -maxf(.001,model.sink_age/model.sink_duration)
		shapes[n] = Vector4(s.spec.length,s.spec.beam,wake,s.rudder/s.spec.radius)
		n += 1
	sea.set_shader_parameter("count", n)
	sea.set_shader_parameter("heading", headings)
	sea.set_shader_parameter("hull", shapes)
	sea.set_shader_parameter("water_time", time)
	sea.set_shader_parameter("track_count", fx.track_count if fx else 0)
	if fx and fx.track_count > 0:
		sea.set_shader_parameter("tracks", fx.tracks)
	sea.set_shader_parameter("boil_count", fx.boils.size() if fx else 0)
	if fx and not fx.boils.is_empty():
		sea.set_shader_parameter("boils", fx.boils)


func load_chart(chart: SeaChart) -> void:
	torpedo_lane(null,-1)
	light_target(null,null)
	dry_dock(false)
	for prev: Node in shore.get_children():
		shore.remove_child(prev)
		prev.queue_free()
	for land: SeaChart.Island in chart.islands:
		var mesh := _land(land)
		var m := SeaMesh.mount(shore, mesh, coast, 54000)
		m.position = land.center
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## An ally can spot a ship behind a headland. Only pick armor actually
## visible from this director, including exposed turrets above a low ridge.
func covers(eye: Vector3, point: Vector3) -> bool:
	for land: MeshInstance3D in shore.get_children():
		var a := eye-land.position
		var b := point-land.position
		if land.get_aabb().intersects_segment(a,b)!=null and not land.mesh.generate_triangle_mesh().intersect_segment(a,b).is_empty():
			return true
	return false


func _land(land: SeaChart.Island) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 120
	var rings := ceili(land.radius / 65.0)
	mesh.add_vertex(Vector3.UP * land.elevation(land.center))
	for j: int in range(1, rings + 2):
		for i: int in steps:
			var theta := TAU * i / steps
			var scale_radius := j / float(rings) if j <= rings else 1.15
			var point := Vector3(cos(theta),0,sin(theta)) * (land.shore(theta) * scale_radius)
			point.y = land.elevation(land.center + point)
			mesh.add_vertex(point)
			var a := 1 + (j - 1) * steps + i
			var b := 1 + (j - 1) * steps + (i + 1) % steps
			mesh.add_index(0 if j == 1 else a - steps)
			mesh.add_index(a)
			mesh.add_index(b)
			if j > 1:
				mesh.add_index(a - steps)
				mesh.add_index(b)
				mesh.add_index(b - steps)
	mesh.generate_normals()
	return mesh.commit()
