#include "res://scripts/game/fx/air_lights.gdshaderinc"
uniform float snow_hold = 1.0;  // how much of it this surface holds (none on a floor indoors, little on a man)
uniform float weathering = 0.0;
uniform bool grain_horizontal = false;
uniform bool faceted = false;  // a coarse mesh shaded round (a trunk): its picture is laid on by the way each flat face really looks
uniform bool ridged_sheet = false;
uniform bool worn_armour = false;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D armour_field : filter_linear, repeat_disable;
uniform sampler2D wear_tex : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform float rust = 0.0;
uniform float kit_weather = 0.0;  // outdoor kit left out for years: sun-bleached tops, splashed feet, rust (see below)
uniform float kit_rust = 1.0;  // how much of that is rust and chipped paint (none on plastic)
uniform float pitting = 1.0;  // concrete: how much of the old pitting shows
uniform float seams = 1.0;  // concrete: the formwork joints; fieldstone: the joints between stones (0: the part is one stone); mill finish: the rolling marks (0: zinc's spangle instead)
uniform float boards = 0.0;  // concrete: the planks of the formwork it was cast against, printed on its walls
uniform float cell_w = 1.05;  // HESCO: the width of a cell
uniform float masonry = 0.0;  // a house wall's years: damp up from the ground (wall_wear)
uniform float salts = 0.0;  // how pale the salts dry along the damp's tide line
uniform float patches = 0.0;  // render made good in patches
uniform float lit = 0.0;  // lamplight behind it (a window, a lantern): glows as the light goes
uniform float fire_glass = 0.0;  // glass: glows with a fire burning behind it (the fires' glows: AirLights)
global uniform float window_glow;  // how much lamplight shows: the time of day (Atmosphere.lamplight)
uniform bool interior_rooms = false;  // a house's glass: shows the room behind it (WindowRooms)
uniform bool room_open = false;  // where the pane has gone: the room alone, no glass over it (WindowRooms.opening)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D room_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // the rooms as painted (WindowRooms.ATLAS)
#endif
global uniform vec3 room_day;  // the daylight that comes in at a window (Atmosphere.room_daylight)
uniform bool local_space = false;
// Shared vehicle maps are linear data, projected in metres without mesh UVs.
uniform bool vehicle_surface = false;
uniform bool surface_detail = false;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_scale = 3.0;
uniform float surface_wear = 0.0;
uniform float surface_tone = 0.0;
uniform float surface_roughness = 0.22;
uniform float surface_corrosion = 0.0;
uniform float surface_coat = 0.0;
uniform float surface_specular = 0.4;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D surface_normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform float surface_normal_strength = 0.0;
uniform int surface_finish = 0; // coating, rubber, cloth, metal, grip, timber, char, moulded, glass
uniform float surface_weather = 0.0;
uniform float surface_paint_wear = 0.0;
uniform float surface_grain = 0.0;
uniform float surface_coat_roughness = 0.22;
// Vehicles: how high mud is thrown up the hull (metres above where it stands;
// a boat's waterline), how ragged its edge is (flung mud 1, still water 0), the
// wet mud low down and the drier dust carried above it (VehicleMaterials.preset).
uniform float surface_mud = 0.0;
uniform float surface_splash = 1.0;
uniform vec3 surface_mud_col : source_color = vec3(0.30, 0.25, 0.19);
uniform vec3 surface_dust_col : source_color = vec3(0.55, 0.49, 0.39);
// Vehicle glass: how far its reflection turns up toward the sky (see below).
uniform float surface_glaze = 0.0;
// Burnt-out wrecks (the char finish): what the bare metal burns to, the pale
// ash and heat scale where it burned hottest, and how high up the hull the
// fire only scorched the paint (VehicleMaterials.CHAR).
uniform vec3 surface_char_rust : source_color = vec3(0.36, 0.25, 0.19);
uniform vec3 surface_char_ash : source_color = vec3(0.44, 0.43, 0.41);
uniform float surface_char_low = 0.55;
// Boats: the water's surface in the world (WaterMap.LEVEL) and how high above
// it the hull is wet from the bow wave and the slop alongside (0: never
// afloat; VehicleMaterials.WET).
uniform float surface_sea = -0.45;
uniform float surface_wet = 0.0;
uniform bool use_vcolor = false;
uniform float vcolor_k = 1.0;  // merged parts: the vertex colour is stored scaled down (Mats.VC_K)
// paving (Mats.paving): a shell hole or a trench punches through it, as through the roads
uniform bool crater_cut = false;
uniform bool terrain_bound = false;
uniform sampler2DArray crater_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
uniform sampler2D trench_tex : hint_default_black, filter_linear, repeat_disable;
uniform float crater_half = 256.0;
// the streets (Mats.street_mats): the shade round the men and vehicles on them
uniform bool unit_shade_on = false;
