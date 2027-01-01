class_name GlassSheen
extends RefCounted
## The glass left in a window once its painted room has gone and the real one
## shows (WindowRooms, LightProbes.light_rooms): the sky and the sun in it,
## more the flatter it's looked along, and the dust on it. A second pass over
## the panes, there only while he's in person beside a house: every pane but
## that house's folds away to a point.

const SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_schlick_ggx;
global uniform vec4 probe_room_a;
global uniform vec4 probe_room_a_at;
global uniform vec4 probe_room_b;
global uniform vec4 probe_room_b_at;

// (surface_tail.gdshaderinc's)
bool in_house_wall(vec3 p, vec4 room, vec4 at) {
	vec2 q = p.xz - room.xy;
	vec2 over = abs(vec2(at.x * q.x - at.y * q.y, at.y * q.x + at.x * q.y)) - room.zw;
	float o = max(over.x, over.y);
	return room.z > 0.0 && o > -0.1 && o < 0.3 && p.y > at.z && p.y < at.w;
}

float smear(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(c, vec2(12.99, 78.23)), dot(c + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(c + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(c + vec2(1.0), vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// (only a pane's outside carries a room on its UVs)
	if (UV.y < 16.0 || !(in_house_wall(at, probe_room_a, probe_room_a_at) || in_house_wall(at, probe_room_b, probe_room_b_at))) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 on = vec2(at.x + at.z, at.y);
	// (old glass isn't flat: what it mirrors swims a little)
	float bow = smear(on * 3.1);
	NORMAL = normalize(NORMAL + vec3(bow - 0.5, smear(on * 2.3 + 7.0) - 0.5, 0.0) * 0.05);
	float flat_on = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirrored = 0.1 + 0.9 * pow(1.0 - flat_on, 5.0);
	float dust = 0.07 * smoothstep(0.35, 0.9, smear(on * 5.0) * 0.6 + smear(on * 23.0) * 0.4);
	ALBEDO = mix(vec3(0.9), vec3(0.45, 0.42, 0.36), dust / (dust + mirrored));
	METALLIC = mirrored / (dust + mirrored);
	ROUGHNESS = 0.06 + 0.1 * bow;
	ALPHA = clamp(mirrored + dust, 0.0, 0.9) * (1.0 - smoothstep(5.0, 11.0, length(at - CAMERA_POSITION_WORLD)));
}
"""

static var _sheen: ShaderMaterial
static var _shown := false


## Puts the sheen on the panes of every house, or takes it off.
static func show(on: bool) -> void:
	if on == _shown:
		return
	_shown = on
	if _sheen == null:
		_sheen = ShaderMaterial.new()
		_sheen.shader = Shader.new()
		_sheen.shader.code = SHADER
	for m in Mats.made(takes):
		m.next_pass = _sheen if on else null


## Whether a material is whole glass with a room behind it: not the hole where
## a pane was, nor one with the lamp on, whose painted room stays by night.
static func takes(m: ShaderMaterial) -> bool:
	return m.get_shader_parameter("interior_rooms") == true and m.get_shader_parameter("room_open") != true and m.get_shader_parameter("lit") == null
