class_name Canopy
extends Node3D
## A man's parachute over him (a commander coming down: `Soldier.chute`): a
## round military canopy in olive drab, its gores scalloped between the lines,
## and the shroud lines down to the risers at his shoulders. It sways a little
## as he hangs under it. When he's down (`furl`) it spills its air, settles
## beside him over a second and is gone.
##
## One shared mesh, drawn once per man: a plain lit cloth that needs nothing
## the browser's renderer lacks.

const RADIUS := 3.5  # a personnel canopy, as wide as it flies
const CROWN := 2.1  # how far the apex stands over the skirt
const SKIRT_Y := 6.6  # the skirt above his feet
const GORES := 14
const SHOULDERS := 1.5  # where the risers meet his harness
const FURL_SECONDS := 1.0

static var _mesh: ArrayMesh

var furling := false
var _hang: MeshInstance3D
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	_hang = MeshInstance3D.new()
	_hang.mesh = mesh()
	_hang.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_hang.position.y = SHOULDERS
	add_child(_hang)
	# (each man's swings to its own time)
	_phase = float(get_parent().get_instance_id() % 628) * 0.01 if get_parent() != null else 0.0


## He's down: the canopy collapses and goes.
func furl() -> void:
	if not furling:
		furling = true
		_t = 0.0


func _process(dt: float) -> void:
	_t += dt
	if not furling:
		# hanging under it he swings a little, slowly, about his shoulders
		_hang.rotation = Vector3(sin(_t * 0.9 + _phase) * 0.05, 0.0, sin(_t * 0.7 + _phase * 1.7) * 0.06)
		return
	var f := clampf(_t / FURL_SECONDS, 0.0, 1.0)
	var ease := f * f * (3.0 - 2.0 * f)
	# the air goes out of it: it flattens, spreads and lies over to one side
	_hang.scale = Vector3(1.0 + 0.25 * ease, 1.0 - 0.94 * ease, 1.0 + 0.25 * ease)
	_hang.rotation = Vector3(0.5 * ease, 0.0, 0.35 * ease)
	_hang.position = Vector3(1.6 * ease, SHOULDERS * (1.0 - ease) + 0.1, -1.2 * ease)
	if f >= 1.0:
		queue_free()


## The canopy and its lines, about the point where the risers meet (the
## origin): the cloth is one surface, the lines another.
static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var skirt := SKIRT_Y - SHOULDERS
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 6
	var segments := GORES * 4
	for ring in rings:
		for segment in segments:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var theta := float(ring + corner.x) / float(rings) * PI * 0.5
				var phi := float(segment + corner.y) / float(segments) * TAU
				cloth.set_color(_shade(theta, phi))
				cloth.set_uv(Vector2(phi / TAU, theta / (PI * 0.5)))
				cloth.add_vertex(_cloth_point(theta, phi, skirt))
	cloth.generate_normals()
	var fabric := StandardMaterial3D.new()
	fabric.albedo_color = Color(0.25, 0.28, 0.16)
	fabric.roughness = 0.95
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.vertex_color_use_as_albedo = true
	# (the sun through nylon: the underside isn't black)
	fabric.backlight_enabled = true
	fabric.backlight = Color(0.12, 0.13, 0.08)
	cloth.set_material(fabric)
	_mesh = cloth.commit()
	# a line from each seam of the skirt to the riser on its side
	var lines := SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for i in GORES:
		var phi := float(i) / float(GORES) * TAU
		var rim := _cloth_point(PI * 0.5, phi, skirt)
		lines.add_vertex(Vector3(0.2 if rim.x > 0.0 else -0.2, 0.0, 0.0))
		lines.add_vertex(rim)
	var cord := StandardMaterial3D.new()
	cord.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cord.albedo_color = Color(0.2, 0.21, 0.17)
	lines.set_material(cord)
	lines.commit(_mesh)
	return _mesh


## A point on the cloth: `theta` from the apex (0) down to the skirt (PI/2),
## `phi` round it. Between the lines the skirt bellies out and lifts.
static func _cloth_point(theta: float, phi: float, skirt: float) -> Vector3:
	var belly := pow(absf(sin(phi * float(GORES) * 0.5)), 2.0)  # 0 at a seam, 1 midway to the next
	var low := pow(sin(theta), 5.0)
	var radius := RADIUS * sin(theta) * (1.0 - 0.05 * (1.0 - belly) * low)
	var y := skirt + CROWN * cos(theta) + 0.16 * low * belly
	return Vector3(cos(phi) * radius, y, sin(phi) * radius)


## Each gore a little lighter down its middle than at its seams.
static func _shade(theta: float, phi: float) -> Color:
	var belly := pow(absf(sin(phi * float(GORES) * 0.5)), 2.0)
	var tint := 0.72 + 0.28 * belly * sin(theta)
	return Color(tint, tint, tint)
