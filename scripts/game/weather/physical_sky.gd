class_name PhysicalSky
extends RefCounted
## A sky worked out from how sunlight scatters in the air (Settings > Graphics
## > Physical sky), for the clear moods: golden hour, dawn, dusk and haze.
## Midday keeps its photographed sky (unless the volumetric clouds are on,
## which a photograph's own clouds would clash with: then midday is scattered
## too), and overcast, rain and night their painted ones (cloud and moonlight
## are not what this models).
##
## Each view ray is marched through a spherical atmosphere: air molecules
## scatter blue light most (Rayleigh), haze and dust scatter all colours
## forwards round the sun (Mie, Cornette-Shanks phase), and ozone takes out
## orange high up, which is what keeps a sunset sky blue overhead. Densities,
## scale heights and coefficients are Hillaire's ("A Scalable and Production
## Ready Sky and Atmosphere Rendering Technique", EGSR 2020), after Bruneton
## and Neyret ("Precomputed Atmospheric Scattering", EGSR 2008). The light
## reaching each point along the ray is itself marched to the top of the air,
## so a low sun reddens and the earth's shadow rises in the east at dusk.
## Light scattered more than once is added as an isotropic share of what
## reached each point (the spirit of Hillaire's multiple-scattering term,
## without its lookup table), which fills the horizon with the soft, pale
## glow a single-scattering sky lacks.
##
## The sky lights the battlefield too: it is the ambient light and the
## reflections, so with it the shade under a tree at sunset takes the blue of
## the sky above it while the lit side takes the sun's orange.

## Mood -> [turbidity (haze and dust, x clear air), sky brightness, clouds].
## The brightness matches the painted sky's average over the dome, so the
## battlefield's exposure and ambient light stay where each mood set them.
const MOODS := {
	"golden": [1.6, 7.0, 0.5],
	"dawn": [2.4, 5.7, 0.45],
	"dusk": [1.9, 6.1, 0.4],
	"hazy": [5.0, 12.0, 0.35],
}

## Midday's air, for Time passes only: a battle at midday keeps its
## photographed sky, but one that passes through midday on the clock is
## scattered on either side of it (Atmosphere._apply_clock_sky). Its sky
## energy makes the scattered sky as bright over the dome as the photograph,
## so the hand-over neither brightens nor dims (tools/sky_calibration.py).
const CLOCK_MOODS := {
	"day": [1.6, 7.36, 0.3],
}

## How far toward a warm grey the battlefield's light from the sky goes in
## the deepest of the blue hour (0.45 by day).
const BLUE_HOUR_GREY := 0.12

static var _shader: Shader


static func make(mood: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = base_shader()
	apply(m, mood)
	return m


## The physical sky's shader (without the volumetric clouds: VolumetricClouds.shader_for).
static func base_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = Atmosphere.with_photo(with_night(SHADER))
	return _shader


## The sun as the sky sees it: passed in, not read from the light, because a
## reflection probe draws the sky with no light set up (its direction would be
## zero, and a sky of NaNs blacks out everything that reflects it).
static func set_sun(m: ShaderMaterial, sun: DirectionalLight3D) -> void:
	var basis := sun.global_transform.basis if sun.is_inside_tree() else sun.basis
	m.set_shader_parameter("sun_direction", basis.z.normalized())
	m.set_shader_parameter("sun_energy", sun.light_energy)


## The sky for a moment of Time passes' clock (TimeOfDay.light): the air of
## the daylight moods either side, and the sun where it really is, up or down
## (the dusk sky goes on glowing after the light has gone from the ground).
static func apply_clock(m: ShaderMaterial, st: Dictionary) -> void:
	var sm: Array = st.sun_moods
	var a := _params(String(sm[0]))
	var b := _params(String(sm[1]))
	var k := float(sm[2])
	m.set_shader_parameter("turbidity", lerpf(float(a[0]), float(b[0]), k))
	m.set_shader_parameter("sky_energy", lerpf(float(a[1]), float(b[1]), k))
	m.set_shader_parameter("cloudiness", lerpf(float(a[2]), float(b[2]), k))
	var sp: Vector2 = st.sun
	# once the sun is down the sky's light is the blue of the clear sky
	# overhead, and the battlefield takes it so: the blue hour
	m.set_shader_parameter("warm_grey", lerpf(0.45, BLUE_HOUR_GREY, TimeOfDay.blue_hour(sp.x)))
	m.set_shader_parameter("sun_direction", TimeOfDay.toward(sp.x, sp.y))
	m.set_shader_parameter("sun_energy", float(st.sun_energy))


## The physical sky with the painted night to fade into after dusk (and out
## of before dawn): `night` 0..1, the painted sky's own uniforms, and
## `night_light` toward the moon. At 0 it draws exactly as before.
static func with_night(code: String) -> String:
	var start := code.find("void sky()")
	var at := code.rfind("COLOR = col;")
	assert(at > start and start > 0)
	return code.substr(0, start) + Atmosphere.PAINTED_SKY + NIGHT_UNIFORMS + code.substr(start, at - start) + NIGHT_MIX + code.substr(at)


const NIGHT_UNIFORMS := """uniform float night = 0.0;
uniform vec3 night_light = vec3(0.0, 1.0, 0.0);

"""
const NIGHT_MIX := """if (night > 0.0) {
		col = mix(col, painted_sky(d, night_light, 0.0), night);
	}
	"""


static func _params(mood: String) -> Array:
	return MOODS.get(mood, CLOCK_MOODS.get(mood, MOODS.golden))


static func apply(m: ShaderMaterial, mood: String) -> void:
	var p: Array = _params(mood)
	m.set_shader_parameter("turbidity", float(p[0]))
	m.set_shader_parameter("sky_energy", float(p[1]))
	m.set_shader_parameter("cloudiness", float(p[2]))


static var SHADER: String = preload("res://scripts/shaders/physical_sky/shader.gdshaderinc").code
