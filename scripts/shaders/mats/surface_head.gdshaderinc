
shader_type spatial;
render_mode specular_schlick_ggx;

uniform int pattern = 0;
uniform float plaster_loss = 0.0; // Ruined room linings only; broad loss of the finish.
uniform bool brick_photo = false;  // plaster: the brick under it is stone_texture's photograph (photo_mean its mean), not drawn
uniform float top_dust = 0.0;  // weathered photo: a ruin's broken brick (RuinWalls.build_crown): its beds and broken ends drawn from the photograph's bricks
uniform int bed_axis = 0;  // (which way the wall runs in the world: 0 along x, 1 along z)
uniform float matte = 0.0;  // weathered photo: no rougher than this (charcoal has no sheen to speak of)
uniform sampler2D photo_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Compatibility (the browser) gives a shader 16 textures, the engine's own
// among them (ShaderBudget), and this one would want 19. There it goes without
// the photographs' relief and roughness, the vehicles' detail normals, the
// armour's baked wear (the noise stands in for its patina) and the streets'
// aggregate photograph (ASPHALT_SHADER); a browser lights per vertex, so a
// pixel's normal does little there anyway.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D photo_surface : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform vec3 photo_mean : source_color = vec3(0.5);
uniform sampler2D stone_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.6);
uniform vec3 col_b : source_color = vec3(0.4);
uniform vec3 col_c : source_color = vec3(0.5);
uniform vec3 col_d : source_color = vec3(0.2);
uniform float scale = 1.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float grime = 0.5;
uniform float road_film = 0.0;  // scenery by a road (a bollard): the film of dried spray and dust thrown up its foot
uniform float wet = 0.0;  // streets in the rain (Mats.set_street_wet)
global uniform float rain_wet;  // how soaked everything out in the rain is, 0..1 (Atmosphere._rain_tick)
global uniform float snow_cover;  // how deep the snow weather lies, 0..1 (Atmosphere._snow_tick)
