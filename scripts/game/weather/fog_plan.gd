class_name FogPlan
extends RefCounted
## The haze worked out for this frame before the Environment hears of it.
##
## Every frame the atmosphere works the distance fog out afresh from the
## camera, the weather and the air at the focus (Atmosphere._apply_haze,
## AirLayers.apply_env), setting some of the same values two or three times on
## the way (a density, then that density thickened by the smoke). Each of an
## Environment's fog setters hands the renderer all its fog settings again, so a
## camera at rest still paid a dozen and more of those calls a frame for a fog
## that hadn't changed. The work is done on this copy instead, and only what
## ends up different is set on the Environment (commit).

var fog_aerial_perspective := 0.0
var fog_height := 0.0
var fog_height_density := 0.0
var fog_depth_curve := 1.0
var fog_density := 0.0
var fog_depth_begin := 0.0
var fog_depth_end := 0.0
var fog_sky_affect := 0.0
var fog_sun_scatter := 0.0
var fog_light_color := Color.WHITE
var volumetric_fog_sky_affect := 0.0
var volumetric_fog_density := 0.0
var volumetric_fog_length := 0.0
var volumetric_fog_albedo := Color.WHITE
var adjustment_saturation := 1.0


## Starts from what the Environment holds now, so whatever this frame leaves
## alone (the mist's height, say, when no mist is laid) stays as it was.
func load_from(env: Environment) -> void:
	fog_aerial_perspective = env.fog_aerial_perspective
	fog_height = env.fog_height
	fog_height_density = env.fog_height_density
	fog_depth_curve = env.fog_depth_curve
	fog_density = env.fog_density
	fog_depth_begin = env.fog_depth_begin
	fog_depth_end = env.fog_depth_end
	fog_sky_affect = env.fog_sky_affect
	fog_sun_scatter = env.fog_sun_scatter
	fog_light_color = env.fog_light_color
	volumetric_fog_sky_affect = env.volumetric_fog_sky_affect
	volumetric_fog_density = env.volumetric_fog_density
	volumetric_fog_length = env.volumetric_fog_length
	volumetric_fog_albedo = env.volumetric_fog_albedo
	adjustment_saturation = env.adjustment_saturation


## Sets on the Environment what differs from what it holds.
func commit(env: Environment) -> void:
	if not same(fog_aerial_perspective, env.fog_aerial_perspective):
		env.fog_aerial_perspective = fog_aerial_perspective
	if not same(fog_height, env.fog_height):
		env.fog_height = fog_height
	if not same(fog_height_density, env.fog_height_density):
		env.fog_height_density = fog_height_density
	if not same(fog_depth_curve, env.fog_depth_curve):
		env.fog_depth_curve = fog_depth_curve
	if not same(fog_density, env.fog_density):
		env.fog_density = fog_density
	if not same(fog_depth_begin, env.fog_depth_begin):
		env.fog_depth_begin = fog_depth_begin
	if not same(fog_depth_end, env.fog_depth_end):
		env.fog_depth_end = fog_depth_end
	if not same(fog_sky_affect, env.fog_sky_affect):
		env.fog_sky_affect = fog_sky_affect
	if not same(fog_sun_scatter, env.fog_sun_scatter):
		env.fog_sun_scatter = fog_sun_scatter
	if not same_color(fog_light_color, env.fog_light_color):
		env.fog_light_color = fog_light_color
	if not same(volumetric_fog_sky_affect, env.volumetric_fog_sky_affect):
		env.volumetric_fog_sky_affect = volumetric_fog_sky_affect
	if not same(volumetric_fog_density, env.volumetric_fog_density):
		env.volumetric_fog_density = volumetric_fog_density
	if not same(volumetric_fog_length, env.volumetric_fog_length):
		env.volumetric_fog_length = volumetric_fog_length
	if not same_color(volumetric_fog_albedo, env.volumetric_fog_albedo):
		env.volumetric_fog_albedo = volumetric_fog_albedo
	if not same(adjustment_saturation, env.adjustment_saturation):
		env.adjustment_saturation = adjustment_saturation


## Whether `want` is what the Environment already holds. It keeps its settings
## in single precision, so a value read back is our own rounded to about seven
## figures: within a millionth of it is the same value (and a change that small
## would be lost in that rounding anyway).
static func same(want: float, held: float) -> bool:
	return absf(want - held) <= absf(held) * 1e-6


static func same_color(want: Color, held: Color) -> bool:
	return same(want.r, held.r) and same(want.g, held.g) and same(want.b, held.b) and same(want.a, held.a)
