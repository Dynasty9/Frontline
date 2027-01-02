class_name PersonGrade
extends RefCounted
## The light and the air as a man on the ground sees them, against the
## commander's clear view from above.
##
## From the command height the picture is kept bright, colourful and free of
## haze, so that every man on the field can be picked out. Through someone's
## own eyes the same picture is flat: the sky fills half of it, and with the
## shade lifted, the colours strong and no air between, a bush at ten metres
## and a wood at a thousand are equally sharp and equally green. Here the shade
## is left dark, the colour is drained a little, and the air thickens with
## distance, so what is near stands out from what is far.
##
## It is looks only. The air stays thin where men fight one another (CLEAR),
## and who sees whom is Vision's.
##
## All of it is eased in by `k`, 0 for the map to 1 for a view in person
## (Atmosphere._ease_person), so it comes and goes with the camera.

## How much of the colour is left, by mood (otherwise SATURATION_ELSE). The
## dark and the grey weathers are drained already.
const SATURATION := {"night": 1.0, "rain_night": 1.0, "rain_dusk": 0.96, "rain": 0.92, "overcast": 0.9, "snow": 0.95, "sandstorm": 1.0, "sand_dusk": 1.0, "dusk": 0.86}
const SATURATION_ELSE := 0.78
## The contrast, as a share of the command view's.
const CONTRAST := {"night": 1.0, "rain_night": 1.0, "rain_dusk": 1.03}
const CONTRAST_ELSE := 1.1
## How much of the local exposure is left: at full strength it lifts every
## shadow towards the sunlit ground, which reads well from above.
const SHADE_LIFT := {"night": 1.0, "rain_night": 1.0, "rain_dusk": 0.8, "dusk": 0.7}
const SHADE_LIFT_ELSE := 0.45
## The air: where it starts (m from the eye), over how many metres it
## thickens, and how much of what lies there it hides at the end of them, by
## mood. Moods not listed keep the air they have: their weather is in it.
const CLEAR := 70.0
const SPAN := 1400.0
const AIR := {"day": 0.42, "golden": 0.55, "dawn": 0.6, "dusk": 0.5, "overcast": 0.55, "hazy": 0.8}
## How much of that air lies over the sky too: it pales the clouds near the
## skyline into one soft sheet, where they pulled the eye off the ground.
const OVER_SKY := 0.75

## FL_DEBUG_PERSON=saturation,contrast,shade lift,air,over the sky: these five
## in place of the mood's own, to tune them, or to see the view as it was
## without any of this (1,1,1,0,0).
static var _try := OS.get_environment("FL_DEBUG_PERSON").split_floats(",", false)


static func _of(by_mood: Callable, i: int, table: Dictionary, other: float) -> float:
	return _try[i] if _try.size() == 5 else float(by_mood.call(table, other))


## `by_mood`: Atmosphere.by_mood, which blends a table over the moods the
## light is made of now.
static func saturation(by_mood: Callable, k: float) -> float:
	return lerpf(1.0, _of(by_mood, 0, SATURATION, SATURATION_ELSE), k)


static func contrast(by_mood: Callable, k: float) -> float:
	return lerpf(1.0, _of(by_mood, 1, CONTRAST, CONTRAST_ELSE), k)


static func shade_lift(by_mood: Callable, k: float) -> float:
	return lerpf(1.0, _of(by_mood, 2, SHADE_LIFT, SHADE_LIFT_ELSE), k)


## Thickens the far air of this frame's haze. It never thins what the weather
## has already put there.
static func thicken(fog: FogPlan, by_mood: Callable, k: float) -> void:
	var air := _of(by_mood, 3, AIR, 0.0)
	if air <= 0.0 or k <= 0.0:
		return
	fog.fog_density = lerpf(fog.fog_density, maxf(air, fog.fog_density), k)
	fog.fog_depth_begin = lerpf(fog.fog_depth_begin, minf(CLEAR, fog.fog_depth_begin), k)
	fog.fog_depth_end = lerpf(fog.fog_depth_end, minf(CLEAR + SPAN, fog.fog_depth_end), k)
	fog.fog_sky_affect = lerpf(fog.fog_sky_affect, maxf(_of(by_mood, 4, {}, OVER_SKY), fog.fog_sky_affect), k)
