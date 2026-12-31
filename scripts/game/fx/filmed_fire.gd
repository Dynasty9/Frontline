class_name FilmedFire
extends MultiMeshInstance3D
## A steady fire's flames from footage (FilmedBlasts.BURN, which runs round
## without a jump): a few upright sheets of it standing in the box that burns,
## each at its own moment of the film, so they merge into one ragged blaze.
## It stands in for the flame particles of FireViews and answers to the same
## settings (Vfx.set_emitting, pm_set's emission_box_extents).

const MOST := 6

## Whether it burns.
var emitting := false:
	set(on):
		emitting = on
		multimesh.visible_instance_count = -1 if on else 0
## How strongly it burns, 0 to 1: a fire dying down burns low.
var strength := 1.0:
	set(k):
		strength = k
		(material_override as ShaderMaterial).set_shader_parameter(&"strength", k)
## How far it has taken hold, 0 to 1: fuel run out on the ground catches here
## and there and grows, it doesn't stand there in full flame at once.
var caught := 1.0:
	set(k):
		if k != caught:
			caught = k
			(material_override as ShaderMaterial).set_shader_parameter(&"caught", k)
## The box it fills (half extents).
var emission_box_extents := Vector3.ONE:
	set(ext):
		emission_box_extents = ext
		_lay_out(ext)


func _init() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	material_override = ShaderMaterial.new()
	(material_override as ShaderMaterial).shader = load("res://scripts/shaders/film_fire.gdshader")
	for map: String in ["color", "shape"]:
		(material_override as ShaderMaterial).set_shader_parameter(map + "_map", load(FilmedBlasts.FOLDER + FilmedBlasts.BURN + "_" + map + ".webp"))
	(material_override as ShaderMaterial).set_shader_parameter(&"wind", Fires.WIND)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 700.0


## Fuel burning on the ground out to `r`: smaller sheets all over it, more
## of them round the outside, where the wreck it ran out of doesn't hide them.
func pool(r: float) -> void:
	var count := clampi(roundi(r * 3.5), 5, 12)
	multimesh.instance_count = count
	var turn := randf() * TAU
	# (fuel runs and gathers: it burns high where it is deep, and between there
	# is little but a lick. Set evenly round, the flames read as a gas ring)
	var deep := [randf() * TAU, randf() * TAU]
	for i: int in count:
		var a := turn + TAU * randf()
		if i % 3 > 0:
			a = float(deep[i % 2]) + randf_range(-0.55, 0.55)
		var out := r * sqrt(randf_range(0.08, 1.0))
		multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(cos(a) * out, -0.2, sin(a) * out)))
		var size := randf_range(1.7, 3.2) if i % 3 > 0 else randf_range(0.6, 1.3)
		multimesh.set_instance_custom_data(i, Color(size, randf() * 64.0, 1.0 if randf() < 0.5 else -1.0, randf_range(0.7, 1.35)))
	multimesh.visible_instance_count = -1 if emitting else 0
	custom_aabb = AABB(Vector3(-r - 3.5, -1.0, -r - 3.5), Vector3(r * 2.0 + 7.0, 6.0, r * 2.0 + 7.0))


## Sheets along the box's length, broad ones for a broad fire, none in line.
func _lay_out(ext: Vector3) -> void:
	var along := maxf(ext.x, ext.z)
	var across := minf(ext.x, ext.z)
	var span := clampf(0.9 + 1.5 * sqrt(along * across), 1.2, 5.5)
	var count := clampi(roundi(along * 2.0 / (span * 0.45)), 2, MOST)
	multimesh.instance_count = count
	for i: int in count:
		var u := (float(i) + randf_range(0.25, 0.75)) / float(count) * 2.0 - 1.0
		var at := Vector3(u * along * 0.85, -ext.y * 0.6, randf_range(-0.7, 0.7) * across)
		if ext.z > ext.x:
			at = Vector3(at.z, at.y, at.x)
		multimesh.set_instance_transform(i, Transform3D(Basis(), at))
		# (the middle of a fire burns highest)
		var size := span * lerpf(1.0, 0.65, absf(u)) * randf_range(0.85, 1.1)
		multimesh.set_instance_custom_data(i, Color(size, randf() * 64.0, 1.0 if randf() < 0.5 else -1.0, randf_range(0.85, 1.2)))
	multimesh.visible_instance_count = -1 if emitting else 0
	custom_aabb = AABB(-ext - Vector3.ONE * span, ext * 2.0 + Vector3.ONE * span * 2.0)
