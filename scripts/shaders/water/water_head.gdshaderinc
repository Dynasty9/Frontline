
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, ambient_light_disabled;

#define WQ __WQ__

global uniform float water_time;
uniform bool terrain_reflections = false;
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D chop_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
// the wind sea: slope downwind and across, the breaking crests' foam, height (WaterView.SEA_CASCADES)
// (the browser's renderer has sixteen textures to a shader, its lights' and
// shadows' among them, and the water's are all spoken for: there the sea
// keeps the rippled pattern the rivers use)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define BAKED_SEA 0
#else
#define BAKED_SEA 1
uniform sampler2DArray sea_waves : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
#if WQ >= 1
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// (only ever read at full size: no mipmaps of the screen to make each frame)
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#endif
#if WQ >= 1
uniform sampler2D caustic_tex : filter_linear_mipmap, repeat_enable;
uniform float caustic_k = 1.0;  // the sun's share in them (none under cloud)
#endif
// the rivers' current (WaterView.flow_image)
uniform bool has_river_flow = false;
uniform sampler2D flow_tex : hint_default_black, filter_linear, repeat_disable;
// what disturbs the water (WaterView's deformation layer): how far it lifts
// the surface (m), the foam on it, the air churned under it
uniform sampler2D deform_tex : hint_default_black, filter_linear, repeat_disable;
uniform vec4 deform_map = vec4(0.0);  // its corner (x, z), 1 / its span, a texel (m)
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform float sea_x = 1e9;
uniform vec3 coast = vec3(0.0);  // the shoreline's mean x, its seed, 1 if there's a sea
uniform vec2 sea = vec2(0.85, 0.6);  // how big the swell and the wind sea run (WaterView.SEA_STATE)
uniform vec3 zenith : source_color = vec3(0.22, 0.42, 0.74);
uniform vec3 horizon : source_color = vec3(0.68, 0.76, 0.84);
uniform float clouds = 0.55;
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform float ambient = 0.55;
uniform float sun_k = 1.0;  // how sharp the sun is on the water (a blur under cloud)
uniform float rain = 0.0;
// the sun, for the glitter where the lighting is per vertex
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
// (linear colours) what the water scatters back: peaty green-brown fresh
// water, blue-green sea, the breakers clouded with sand
uniform vec3 fresh_tint : source_color = vec3(0.075, 0.09, 0.046);
uniform vec3 sea_tint : source_color = vec3(0.014, 0.072, 0.1);
uniform vec3 shoal_tint : source_color = vec3(0.055, 0.2, 0.18);  // (the sea over sand: greener, paler)
uniform vec3 surf_tint : source_color = vec3(0.34, 0.4, 0.3);
// how fast each colour dies away through a metre of water
uniform vec3 fresh_absorb = vec3(1.25, 1.05, 1.3);
uniform vec3 sea_absorb = vec3(0.72, 0.3, 0.27);
uniform vec3 foam_col : source_color = vec3(0.92, 0.94, 0.94);
const float SHADE_DEPTH = 1.8;  // how far down (m, along the look) the water's shade is taken
const float SHADE_THROW = 2.2;  // ...and how far along the water (m) that may carry it

varying vec3 wpos;
varying vec2 gp;  // where this water lies at rest (the waves are worked out from there)
varying float swell_k;
varying float glint;
varying float crest_k;  // how high a crest stands here, thin enough for the sun to shine through

__WAVES__
