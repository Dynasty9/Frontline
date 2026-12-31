class_name BlowingSand
extends Node3D
## A sandstorm in the air round the camera (Atmosphere's "sandstorm" mood):
## grains streaking past on the wind, and long low sheets of dust sliding
## over the ground between them. The storm's colour and how far you can see
## through it are Atmosphere's fog; this is what makes it move.
##
## Both hang in a box of air wrapped round the view, as Snowfall's flakes do,
## so panning flies through the storm rather than carrying it along. The
## sheets sit on the ground the camera is looking at: a storm runs along the
## desert, and the sand is thickest in its first few metres. It's looks only:
## nothing on the battlefield sees or moves any differently for it.

const HALF := 48.0  # the box: half its width and depth (m)
const HEIGHT := 30.0
const GRAINS := 5200
const SHEETS := 110
const SHEET_HALF := 85.0
## How hard the wind drives each (m/s).
const GRAIN_SPEED := Vector2(13.0, 20.0)
const SHEET_SPEED := Vector2(7.0, 12.0)
const TINT := Color(0.8, 0.66, 0.46)
## The sand against the air it blows through: a little brighter and yellower.
const OVER_AIR := Color(1.12, 1.1, 1.02)

var _grains: GeometryInstance3D  # (GPU or CPU particles: see Vfx.part)
var _sheets: GeometryInstance3D


func _ready() -> void:
	_grains = _emitter(GRAINS, 4.0, Vector3(HALF, HEIGHT * 0.5, HALF), GRAIN_SPEED, 4.0, GRAIN)
	_sheets = _emitter(SHEETS, 9.0, Vector3(SHEET_HALF, 1.5, SHEET_HALF), SHEET_SPEED, 3.0, SHEET)
	add_child(_grains)
	add_child(_sheets)


func _emitter(amount: int, life: float, box: Vector3, speed: Vector2, spread: float, code: String) -> GeometryInstance3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = Fires.WIND.normalized()
	pm.spread = spread
	pm.initial_velocity_min = speed.x
	pm.initial_velocity_max = speed.y
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	var p := GPUParticles3D.new()
	p.amount = maxi(16, int(amount * Settings.fx_mult() * (0.25 if Vfx.gl else 1.0)))
	p.lifetime = life
	p.preprocess = life
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	p.draw_pass_1 = q
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("tint", TINT)
	m.set_shader_parameter("wind", Fires.WIND.normalized())
	m.set_shader_parameter("box", Vector3(box.x, box.y * 2.0, box.z))
	p.material_override = m
	p.local_coords = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (the shader draws everything inside the box round the view, wherever its
	# particle has got to: cull on the box, a good deal over)
	p.visibility_aabb = AABB(-box * 3.0, box * 6.0)
	return Vfx.part(p)


## The sand is lit by what the air is, as the day goes.
func shade(air: Color) -> void:
	for p: GeometryInstance3D in [_grains, _sheets]:
		if p:
			(p.material_override as ShaderMaterial).set_shader_parameter("tint", air * OVER_AIR)


## Keeps the storm round the view: the grains round the camera, the sheets on
## the ground it looks at.
func follow(c: Camera3D, focus: Vector3) -> void:
	if c == null or _grains == null:
		return
	_grains.global_position = c.global_position - c.global_basis.z * HALF * 0.7
	_sheets.global_position = focus + Vector3.UP * 2.2


## A grain: a hair of light drawn out along the wind, as an eye that follows
## nothing sees it.
const GRAIN := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec3 wind;
uniform vec3 box;
varying float fade;
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 centre = cam - INV_VIEW_MATRIX[2].xyz * box.x * 0.7;
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float rnd = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	c.y += sin(c.x * 0.35 + c.z * 0.2 + rnd * 6.28) * 0.7;  // the wind isn't smooth
	vec3 rel = c - centre;
	rel.xz = mod(rel.xz + box.xz, box.xz * 2.0) - box.xz;
	rel.y = mod(rel.y + box.y * 0.5, box.y) - box.y * 0.5;
	c = centre + rel;
	vec3 edge = abs(rel) / vec3(box.x, box.y * 0.5, box.z);
	float d = distance(cam, c);
	fade = (1.0 - smoothstep(0.7, 1.0, max(edge.x, edge.z))) * (1.0 - smoothstep(0.75, 1.0, edge.y));
	fade *= smoothstep(0.0, 0.1, INSTANCE_CUSTOM.y) * (1.0 - smoothstep(0.9, 1.0, INSTANCE_CUSTOM.y));
	fade *= smoothstep(3.0, 9.0, d) * mix(0.35, 1.0, rnd);
	// never thinner than a pixel and a bit: it fades instead of sparkling
	float pixel = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wide = 0.014 * size;
	float drawn = max(wide, 1.2 * pixel);
	fade *= wide / drawn;
	vec3 along = normalize(wind + vec3(0.0, (rnd - 0.5) * 0.14, 0.0));
	vec3 across = normalize(cross(along, c - cam));
	vec3 p = c + along * VERTEX.x * size * 0.5 + across * VERTEX.y * drawn;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = p;
}
void fragment() {
	float along = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp(fade * along * 0.4, 0.0, 1.0);
}
"""

## A sheet: a long, low, soft-edged swathe of dust that hides a little of what
## it slides over, and melts where it meets the ground or anything standing.
const SHEET := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color;
uniform vec3 wind;
uniform vec3 box;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
varying float fade;
varying vec2 seed;
varying float eye;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 c = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float rnd = fract(sin(float(INSTANCE_ID) * 78.233) * 43758.5453);
	seed = vec2(rnd * 91.0, fract(rnd * 57.0) * 37.0);
	fade = smoothstep(0.0, 0.25, INSTANCE_CUSTOM.y) * (1.0 - smoothstep(0.7, 1.0, INSTANCE_CUSTOM.y));
	fade *= smoothstep(14.0, 34.0, distance(cam, c));
	vec3 along = normalize(vec3(wind.x, 0.0, wind.z));
	// (it lies along the ground, leaning a little to the eye, so that from low
	// down it still has some depth to it and never stands up like a curtain)
	vec3 flat_across = normalize(cross(vec3(0.0, 1.0, 0.0), along));
	vec3 to_eye = normalize(cam - c);
	vec3 across = normalize(flat_across + vec3(0.0, 1.0, 0.0) * 0.22 * sign(-dot(flat_across, to_eye)));
	vec3 p = c + along * VERTEX.x * size * 38.0 + across * VERTEX.y * size * 13.0;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = p;
	eye = -(VIEW_MATRIX * vec4(p, 1.0)).z;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float body = (1.0 - smoothstep(0.35, 1.0, abs(q.x))) * (1.0 - smoothstep(0.1, 1.0, abs(q.y)));
	// torn into streamers that run down the wind
	vec2 s = vec2(UV.x * 3.5 - TIME * 0.35, UV.y * 6.0) + seed;
	float n = noise(s) * 0.6 + noise(s * vec2(2.3, 2.1) + 7.0) * 0.4;
	float a = body * smoothstep(0.3, 0.85, n);
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float behind = -v.z / v.w - eye;
	a *= smoothstep(0.0, 2.5, behind);
	ALBEDO = tint.rgb;
	ALPHA = clamp(a * fade * 0.42, 0.0, 1.0);
}
"""
