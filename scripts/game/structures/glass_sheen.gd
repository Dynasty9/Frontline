class_name GlassSheen
extends RefCounted
## A near house's windows as he walks up in person (LightProbes.light_rooms).
## Their solid panes fold away for the real room; over it goes the painted one
## (WindowRooms), fading from 11 m to 5, and the glass left in the frame: the
## sky and the sun in it, more the flatter it's looked along, and dust. Extra
## passes over the panes, there only while he's beside a house: every pane but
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

// Does a face of a pane there look into the room? (n: which way it faces)
bool looks_in(vec3 p, vec3 n, vec4 room, vec4 at) {
	vec2 q = p.xz - room.xy;
	q = vec2(at.x * q.x - at.y * q.y, at.y * q.x + at.x * q.y);
	vec2 m = vec2(at.x * n.x - at.y * n.z, at.y * n.x + at.x * n.z);
	vec2 over = abs(q) - room.zw;
	return (over.x > over.y ? m.x * sign(q.x) : m.y * sign(q.y)) < -0.5;
}

varying float broken_edge;  // the thickness of a shard, where it broke

float smear(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(c, vec2(12.99, 78.23)), dot(c + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(c + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(c + vec2(1.0), vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	bool seen = false;
	if (in_house_wall(at, probe_room_a, probe_room_a_at)) {
		seen = !looks_in(at, n, probe_room_a, probe_room_a_at);
	} else if (in_house_wall(at, probe_room_b, probe_room_b_at)) {
		seen = !looks_in(at, n, probe_room_b, probe_room_b_at);
	}
	// (only a pane's outside carries a room on its UVs)
	broken_edge = UV.y < 16.0 ? 1.0 : 0.0;
	if (!seen) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec3 at = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 on = vec2(at.x + at.z, at.y);
	// (old glass isn't flat: what it mirrors swims a little)
	NORMAL = normalize(NORMAL + vec3(smear(on * 3.1) - 0.5, smear(on * 2.3 + 7.0) - 0.5, 0.0) * 0.03);
	float flat_on = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float mirrored = 0.05 + 0.95 * pow(1.0 - flat_on, 5.0);
	// what's across the street, by the way it's mirrored: cloud and treetops,
	// out of focus, sliding over the glass as he moves
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	vec2 over = vec2(atan(back.x, back.z) * 3.0, back.y * 6.0);
	float shapes = smear(over) * 0.6 + smear(over * 2.7 + 3.0) * 0.4;
	mirrored *= 0.35 + 1.3 * smoothstep(0.1, 0.95, shapes);
	// dust, and the runs the rain left down it
	float dust = 0.02 + 0.09 * smoothstep(0.25, 1.0, smear(on * vec2(9.0, 1.6)) * 0.4 + smear(on * 31.0) * 0.35 + smear(on * 4.0) * 0.25);
	ALBEDO = mix(vec3(0.9), vec3(0.45, 0.42, 0.36), dust / (dust + mirrored));
	METALLIC = mirrored / (dust + mirrored);
	ROUGHNESS = 0.34;  // (its horizon would be a ruled line across the pane)
	float glass = clamp(mirrored + dust, 0.0, 0.9);
	if (broken_edge > 0.5) {
		// (light runs through glass to its edges and comes out there, pale green)
		ALBEDO = vec3(0.5, 0.66, 0.58);
		METALLIC = 0.0;
		ROUGHNESS = 0.2;
		glass = 0.6;
	}
	ALPHA = glass * (1.0 - smoothstep(5.0, 11.0, length(at - CAMERA_POSITION_WORLD)));
}
"""

static var _sheen: ShaderMaterial
static var _shown := false


## Puts the fading painted room and the sheen on the panes of every house, or
## takes them off.
static func show(on: bool) -> void:
	if on == _shown:
		return
	_shown = on
	for m in Mats.made(takes):
		m.next_pass = over(m) if on else null


## What goes over a pane: its painted room, fading, and then the glass.
static func over(pane: ShaderMaterial) -> ShaderMaterial:
	if _sheen == null:
		_sheen = ShaderMaterial.new()
		_sheen.shader = Shader.new()
		_sheen.shader.code = SHADER
		_sheen.render_priority = 1
	var painted := Mats.pane_blend(pane)
	# (not over the hole where a pane was)
	painted.next_pass = null if pane.get_shader_parameter("room_open") == true else _sheen
	return painted


## Whether a material is a window with a room behind it.
static func takes(m: ShaderMaterial) -> bool:
	return m.get_shader_parameter("interior_rooms") == true


## A pane to be drawn once as the battle loads (World._view_warm_up), so the
## first house he walks up to doesn't stop the picture while these compile.
static func stand_in() -> MeshInstance3D:
	var arrays := WindowRooms.pane(Vector2.ONE, Vector2.ZERO, Vector2.ONE, WindowRooms.DEPTH).surface_get_arrays(0)
	var tint := PackedColorArray()
	tint.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	tint.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = tint
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = over(Mats.vc_variant(Mats.get_mat("glass")))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
