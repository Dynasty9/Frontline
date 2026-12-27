
shader_type spatial;
render_mode specular_schlick_ggx;

uniform bool vertex_lit = false;
// how much of the bare, trodden ground the biome's noise lays out shows (a
// farmed premade map keeps its fields and grazing in better heart: 0.25)
uniform float bare_ground = 1.0;
// The camera and the reaches of the 0.5, 1 and 2 m grids (Atmosphere._ground_lod):
// the main camera's, in the shadow passes too, so the ground casts as it's drawn.
uniform vec3 lod_eye = vec3(1e9);
uniform vec3 lod_ranges = vec3(56.0, 112.0, 200.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 air_color : source_color = vec3(0.5, 0.6, 0.7);
uniform float terrain_air = 0.0;
uniform float air_max = 0.48;  // (the most of it there can be: RAIN_VEIL_MAX)
uniform float air_inside = 0.0;  // (1: the map's own far ground too, past 500 m: the rain after dark)
uniform float air_glow = 0.65;  // (how bright the veil is lit: RAIN_VEIL_GLOW)
uniform bool terrain_detail = true;
uniform sampler2D surface_bake : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D scenery_bake : hint_default_white, filter_linear, repeat_disable;
uniform sampler2DArray material_colors : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D biome_tex : filter_linear, repeat_enable;
// (fifth, before anything the ground reads: see ShaderBudget.DECAL_SLOT)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform sampler2D decal_atlas_slot;  // never read: the decals' atlas lands here (ShaderBudget.DECAL_SLOT)
#endif
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
// Compatibility (the browser) gives a shader 16 textures, the engine's own
// among them (ShaderBudget), and the ground would want 17. There it goes
// without the scans' relief and roughness (a browser lights the ground per
// vertex, so a pixel's normal does little there anyway), the leafy grass
// photograph (the pasture survey stands in) and, beyond the map, the forest
// cover.
uniform sampler2D backdrop_tex : filter_linear_mipmap, repeat_disable;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2DArray material_surfaces : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D meadow_grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_cover : hint_default_black, filter_linear, repeat_disable;
#endif
uniform bool woodland_ready = false;
uniform vec3 grass_a : source_color = vec3(0.24, 0.29, 0.19);
uniform vec3 grass_b : source_color = vec3(0.32, 0.36, 0.24);
uniform vec3 dry : source_color = vec3(0.36, 0.33, 0.19);
uniform vec3 dirt : source_color = vec3(0.3, 0.26, 0.2);
uniform vec3 mud : source_color = vec3(0.19, 0.16, 0.12);
uniform vec3 sun_tint : source_color = vec3(1.0);
uniform float bump = 0.85;
uniform float snow_line = 10000.0;
uniform float wet = 0.0;
uniform float land_damp = 0.0;  // how much wetter (or drier, below 0) the country's turf is than the valley's (Biomes.MOISTURE)
uniform float land_straw = 0.0;  // how far its cured grass goes to gold (Biomes.STRAW)
uniform float land_sand = 0.0;  // how much of its ground is sand rather than turf (Biomes.SAND)
uniform float land_dry = 0.0;  // 1: no mud lies about it, nor water in its hollows (Biomes.DRY)
uniform float hole_water = 0.0;  // how many of the shell holes still hold old rain, dry weather or not (TrenchMap)
const float BOG_POOL = 0.585;  // (Grass.BOG_POOL)
const float BOG_LEAD = 0.014;  // (Grass.BOG_LEAD)
global uniform float snow_cover;  // how deep the snow weather lies, 0..1 (Atmosphere._snow_tick)
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
// (the browser's renderer has no texture unit to spare for it: no field tracks or debris there)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D ground_wear : hint_default_transparent, filter_linear, repeat_disable;  // (Grass.BlockedJob.wear)
// (the grass's scar map: blue the earth shelling has turned over, alpha its soot, BattleScars)
uniform sampler2DArray battle_scars : filter_linear, repeat_disable;
// (the farmland's fields, FieldMap: red its crop, green its rows' heading,
// blue its own shade, alpha in from its headland)
uniform sampler2D field_map : hint_default_transparent, filter_linear, repeat_disable;
#endif
uniform bool scars_ready = false;
uniform float sea_x = 1e9;
uniform vec3 surf_coast = vec3(0.0);  // the sea's shore: where it runs, its seed, whether there is one (WaterMap.coast)
global uniform float water_time;
