class_name SlingView
extends RefCounted
## (view) The cables of a lift helicopter's sling load (SlingLoad hangs it):
## one cable from the belly eye down to the hook, and four straps from the
## hook to the corners of the load. Made the first time she carries one.

var _v: Vehicle
var cables: MultiMeshInstance3D


func _init(v: Vehicle) -> void:
	_v = v


## The lower straps meet the body of the load below its highest point.
## Their width and shading stay visible when looking down from the cargo door.
func process() -> void:
	var v := _v
	var load_vehicle := v.world.entity(v.sling_eid) as Vehicle if v.sling_eid != 0 else null
	if load_vehicle == null or not v.visible:
		if cables:
			cables.visible = false
		return
	if cables == null:
		var spans := MultiMesh.new()
		spans.transform_format = MultiMesh.TRANSFORM_3D
		spans.use_colors = true
		spans.mesh = Res.cyl(0.5, 0.5, 1.0, 8)
		spans.instance_count = 5
		spans.set_instance_color(0, Color(0.19, 0.20, 0.19))
		for i in range(1, 5):
			spans.set_instance_color(i, Color(0.40, 0.34, 0.19))
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.95
		cables = MultiMeshInstance3D.new()
		cables.multimesh = spans
		cables.material_override = mat
		cables.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.add_child(cables)
	cables.visible = true
	var body_v := load_vehicle.model if load_vehicle.model else load_vehicle
	var relative := v.global_transform.affine_inverse() * body_v.global_transform
	var size := load_vehicle._hull_size()
	var hook := v.to_local(body_v.global_position + Vector3.UP * (size.y + 2.4))
	_span(0, v.model.transform * v._vm.sling_eye, hook, 0.055, 0.055)
	for i in 4:
		var x := size.x * (0.37 if (i & 1) else -0.37)
		var z := size.z * (0.34 if (i & 2) else -0.34)
		var end := relative * Vector3(x, size.y * 0.40, z)
		_span(i + 1, hook, end, 0.09, 0.04)


func _span(i: int, a: Vector3, b: Vector3, width: float, depth: float) -> void:
	var span := b - a
	var orient := Basis(Quaternion(Vector3.UP, span.normalized())).scaled_local(Vector3(width, span.length(), depth))
	cables.multimesh.set_instance_transform(i, Transform3D(orient, (a + b) * 0.5))
