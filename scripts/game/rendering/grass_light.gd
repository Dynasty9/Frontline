class_name GrassLight
extends Node
## The light probes' term for the grass, worked out once a texel of a map round
## the camera rather than once a corner of every blade. A meadow is some two
## and a half million blade corners in reach, and each one read the probes
## (a dozen atlas reads, six wall tests, the High network's 176 multiply-adds
## and its hollow test): 1.4 ms of the GPU's frame at a commander's height on
## an M4 Pro at Cinematic, 2.4 ms close in. A blade faces the sky and stands a
## hand or two off the ground, and the probes are 2 m apart, so the term at
## the ground under it, a texel 0.66 m across, is the same light: the map is
## 256 x 256 texels, 65 thousand reads a frame, redrawn every frame (the pools
## of shade under vehicles and men move with them).
##
## Two maps, drawn by a canvas shader that runs the probes' own probe_light:
## A holds the skylight share and the bounce's red and green (k, e.r, e.g),
## B the canopy's share of the tint (the blade's ALBEDO *= mix(1, PROBE_CANOPY,
## B.r)) and the bounce's blue. Grass reads them
## through LightProbes.VERTEX_MAP_USE (CloudShadow.PROBES_MAP).
##
## A third map, C, at twice the detail, holds what a blade reads of the ground
## under it: the battle scars (burnt, thawed, soiled) and the ground's height
## as shells have dug it. B's blue holds whether a trench has cut it. Each
## was seven texture reads at every corner of every blade, the same seven for
## the whole clump; now it is one read of C and one of B (Grass.GRASS_SHADER,
## GRASS_GROUND_MAP). C's texels are a third of a metre, finer than the scar
## and height maps it is read from, so a blade stands and scorches as before.

const SIZE := 256
## C's texels across (the same span: finer than the maps it copies).
const GROUND_SIZE := 512
## Metres the map spans: the grass's reach each way and some over.
const SPAN := 170.0
## Measuring only: FL_GRASS_LIGHT_ONCE=1 draws the map once and keeps it
## (wrong light as things move; the frame time saved is the map's drawing).
const GROUND_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform vec4 rect;  // x0, z0, span, on
uniform sampler2DArray scar : filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
void fragment() {
	vec2 at = (rect.xy + UV * rect.z + __MAP_HALF__) / __MAP_SIZE__;
	COLOR = vec4(terrain_texel(scar, at).rgb, terrain_height(deform_tex, at));
}
"""
## The grass's own material: the ground maps are read from its parameters.
var source: ShaderMaterial
const SOURCE_PARAMS: Array[StringName] = [&"scar", &"deform_tex", &"trench_mask"]
static var ONCE := OS.has_environment("FL_GRASS_LIGHT_ONCE")

var world: Node
var _views: Array[SubViewport] = []
var _rects: Array[ColorRect] = []
var _mats: Array[ShaderMaterial] = []


static func _ensure_globals() -> void:
	if Engine.has_meta(&"grass_light_globals"):
		return
	Engine.set_meta(&"grass_light_globals", true)
	var img := Image.create(1, 1, false, Image.FORMAT_RGBAH)
	img.set_pixel(0, 0, Color(1, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	RenderingServer.global_shader_parameter_add(&"grass_light_a", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, tex)
	var b := Image.create(1, 1, false, Image.FORMAT_RGBAH)
	b.set_pixel(0, 0, Color(0, 0, 0, 0))
	RenderingServer.global_shader_parameter_add(&"grass_light_b", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(b))
	var c := Image.create(1, 1, false, Image.FORMAT_RGBAH)
	c.set_pixel(0, 0, Color(0, 0, 0, 0))
	RenderingServer.global_shader_parameter_add(&"grass_light_c", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, ImageTexture.create_from_image(c))
	RenderingServer.global_shader_parameter_add(&"grass_light_rect", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, 0))


func _ready() -> void:
	_ensure_globals()
	var src := MapDims.shader(MAP_SHADER.replace("// PROBE_PIXEL", LightProbes._pixel()))
	for which in 3:
		var side := GROUND_SIZE if which == 2 else SIZE
		var vp := SubViewport.new()
		vp.size = Vector2i(side, side)
		vp.disable_3d = true
		vp.use_hdr_2d = true
		# (with an opaque background the viewport keeps no alpha at all (RGBA16F
		# becomes RGB16F, alpha read as 1), and C's alpha is the ground's height)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE if ONCE else SubViewport.UPDATE_ALWAYS
		var rect := ColorRect.new()
		rect.size = Vector2(side, side)
		var mat := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = MapDims.shader(TerrainTexture.shader(GROUND_SHADER)) if which == 2 else ("#define MAP_B\n" if which == 1 else "") + src
		mat.shader = sh
		rect.material = mat
		vp.add_child(rect)
		add_child(vp)
		_views.append(vp)
		_rects.append(rect)
		_mats.append(mat)
	RenderingServer.global_shader_parameter_set(&"grass_light_a", _views[0].get_texture())
	RenderingServer.global_shader_parameter_set(&"grass_light_b", _views[1].get_texture())
	RenderingServer.global_shader_parameter_set(&"grass_light_c", _views[2].get_texture())


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"grass_light_rect", Vector4(0, 0, 0, 0))


func _process(_dt: float) -> void:
	if source:
		# (the maps the grass reads come and go: a new battle's, a set_deform)
		for k in SOURCE_PARAMS:
			var t: Variant = source.get_shader_parameter(k)
			for which: int in ([1] if k == &"trench_mask" else [2]):
				if _mats[which].get_shader_parameter(k) != t:
					_mats[which].set_shader_parameter(k, t)
	var cam: Variant = world.get("cam") if world else null
	if cam == null:
		return
	var at: Vector3 = cam.focus_pos
	var eye: Camera3D = cam.cam
	if eye:
		# (round the eye's ground, not its focus: close in, the blades by the lens)
		var e := eye.global_position
		at = Vector3(lerpf(at.x, e.x, 0.5), 0.0, lerpf(at.z, e.z, 0.5))
	var texel := SPAN / SIZE
	# (snapped to a texel, so the map's texels stay put under the grass as it moves)
	var x0 := floorf((at.x - SPAN * 0.5) / texel) * texel
	var z0 := floorf((at.z - SPAN * 0.5) / texel) * texel
	var rect := Vector4(x0, z0, SPAN, 1.0)
	for m in _mats:
		m.set_shader_parameter(&"rect", rect)
	RenderingServer.global_shader_parameter_set(&"grass_light_rect", rect)


const MAP_SHADER := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform vec4 rect;  // x0, z0, span, on
// PROBE_PIXEL
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;  // (B only)
#include "res://scripts/game/structures/trench_vegetation.gdshaderinc"
void fragment() {
	vec2 xz = rect.xy + UV * rect.z;
	float k = 1.0;
	vec3 e = vec3(0.0);
	float s = 0.0;
	if (probe_grid.z > 0.5) {
		vec2 col = (xz + probe_grid.x) / probe_grid.y;
		vec3 wp = vec3(xz.x, probe_height(col) + 0.25, xz.y);
		float m0;
		vec4 sh;
		vec3 lb;
		float leaf;
		vec4 pk = probe_light(wp, vec3(0.0, 1.0, 0.0), m0, sh, lb, leaf);
		k = pk.x;
		e = pk.yzw;
		s = clamp(leaf * (1.0 - k) * PROBE_CANOPY_K, 0.0, 1.0);
	}
#ifdef MAP_B
	COLOR = vec4(s, e.b, trench_disturbed(trench_mask, (xz + __MAP_HALF__) / __MAP_SIZE__, 0.85 / __MAP_SIZE__), 1.0);
#else
	COLOR = vec4(k, e.r, e.g, 1.0);
#endif
}
"""
