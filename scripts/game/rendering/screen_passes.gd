class_name ScreenPasses
extends RefCounted
## The view's own compositor passes and what they're fed each frame: bounce
## light (SsgiFx), contact shadows (ContactShadowFx), and the lens and eye
## passes with the heat haze (CinematicFx). Atmosphere asks for them as the
## settings or photo mode change (apply_*), and tick() hands them the sky, sun
## and camera every frame. Each pass is made on first use: the browser build
## draws without them.

## The atmosphere these light and look through (its sun, sky, mood and camera).
var atmo: Atmosphere


func _init(owner: Atmosphere) -> void:
	atmo = owner


## Every frame: the lens and eye passes' numbers, the sky and sun light the
## bounce light reads, the contact shadows' sun, and FL_DEBUG_CINE_AB's switching.
func tick(real_dt: float) -> void:
	_cine_tick(real_dt)
	_ssgi_tick()
	_contact_tick()
	if _cine_ab_on:
		_cine_ab(real_dt)


var cine: CompositorEffect  # CinematicFx: the lens and eye passes (Settings > Lighting & Look > Camera and lens), once one is on
var ssgi: CompositorEffect  # SsgiFx: bounce light (Settings > Graphics > Bounce light), once it is on
var contact: CompositorEffect  # ContactShadowFx: contact shadows (Settings > Graphics > Contact shadows), once they are on
var _heat_t := 0.0


## How much the lens makes of a bright light, by mood (1 otherwise). Over a city
## with no lamps a minigun's flash, a hand across, threw a ball of glare that hid
## the helicopter firing it.
const LENS_BY_MOOD := {"coast_night": 0.03}

## How far the eye has gone over to its rods (night vision), by mood.
const NIGHT_VISION := {"night": 0.8, "rain_night": 0.85, "dusk": 0.18, "rain_dusk": 0.3, "dawn": 0.12, "rain": 0.06}


## How strongly the sun streams through what stands against it, by mood.
const SHAFTS_BY_MOOD := {"day": 0.55, "golden": 1.0, "dawn": 1.15, "dusk": 1.15, "hazy": 1.35, "overcast": 0.12, "rain": 0.0, "rain_dusk": 0.0, "rain_night": 0.0, "snow": 0.05, "sandstorm": 0.4, "sand_dusk": 0.7, "night": 0.3,
	"coast_day": 1.0, "coast_gold": 1.4, "coast_dusk": 1.3, "coast_night": 0.35, "coast_dawn": 1.4}


## The lens and eye passes as photo mode or the player's settings have them.
func apply_lens() -> void:
	var blur := int(atmo.look_v("motion_blur"))
	var want := bool(atmo.look_v("lens")) or bool(atmo.look_v("shafts")) or bool(atmo.look_v("local_exp")) or bool(atmo.look_v("eye_adapt")) or bool(atmo.look_v("film")) \
		or bool(atmo.look_v("heat_haze")) or blur > 0
	if want and cine == null and atmo.world.has_view and GpuPasses.supported():
		cine = load(GpuPasses.CINEMATIC).new()
		_add_effect(cine)
	if cine == null:
		return
	if bool(atmo.look_v("eye_adapt")) and not cine.eye:
		cine.reset_adaptation = true
	cine.lens = bool(atmo.look_v("lens"))
	cine.local_exposure = bool(atmo.look_v("local_exp"))
	cine.eye = bool(atmo.look_v("eye_adapt"))
	cine.film = bool(atmo.look_v("film"))
	cine.heat_haze = bool(atmo.look_v("heat_haze"))
	cine.motion_blur = blur > 0
	# the engine draws its velocity buffer only while something asks for it
	cine.needs_motion_vectors = blur > 0
	# a commander pans a lot: the camera's own movement blurs only when asked
	# for, and never with Reduce motion on
	cine.blur_camera = 0.6 if blur >= 2 and not bool(Settings.get_v("reduce_motion")) else 0.0
	cine.enabled = want
	atmo.heat.on = cine.heat_haze
	if not atmo.heat.on:
		atmo.heat.clear()
		cine.heat = PackedFloat32Array()


## A compositor pass joins the view's compositor (made on first use). Bounce
## light goes first: it lights the scene the lens and the eye then see.
func _add_effect(fx: CompositorEffect) -> void:
	if atmo.we.compositor == null:
		atmo.we.compositor = Compositor.new()
	var effects: Array[CompositorEffect] = atmo.we.compositor.compositor_effects
	if fx == ssgi:
		effects.push_front(fx)
		effects.push_front(ssgi.snap)
	else:
		effects.append(fx)
	atmo.we.compositor.compositor_effects = effects


## Bounce light: a compositor pass, so Forward+ only (the browser draws without it).
func apply_ssgi() -> void:
	if OS.has_environment("FL_DEBUG_GI_CYCLE") and atmo.get_node_or_null("GiCompare") == null:
		var cmp: Node = load("res://scripts/test/gi_compare.gd").new()
		cmp.name = "GiCompare"
		cmp.set("world", atmo.world)
		atmo.add_child(cmp)
	var q := int(Settings.get_v("ssgi"))
	if q > 0 and ssgi == null and atmo.world.has_view and GpuPasses.supported():
		ssgi = load(GpuPasses.SSGI).new()
		_add_effect(ssgi)
	if ssgi == null:
		return
	ssgi.quality = q
	ssgi.enabled = q > 0
	ssgi.snap.enabled = q > 0 and not OS.has_environment("FL_DEBUG_SSGI_NOSNAP")  # (to time it)


## Contact shadows: a compositor pass, so Forward+ only, and the light model
## that applies them is Cloud shadows on everything's (CloudShadow).
## FL_NO_CONTACT_FX leaves them off whatever the setting, to set Godot's own
## (rendering/lights_and_shadows/contact_shadow/enabled) against them.
func apply_contact() -> void:
	var want := bool(Settings.get_v("contact_shadows")) and CloudShadow.wanted() and not OS.has_environment("FL_NO_CONTACT_FX")
	if want and contact == null and atmo.world.has_view and GpuPasses.supported():
		contact = load(GpuPasses.CONTACT_SHADOW).new()
		_add_effect(contact)
	if contact == null:
		return
	contact.enabled = want
	_contact_tick()


## How much of the sun a contact shadow takes. The sun's own shadow takes all
## of it; a contact shadow is a touch lighter, since what throws it is often
## thin (a blade, a wire, a rifle) and lets some round its edges.
const CONTACT_STRENGTH := 0.85


func _contact_tick() -> void:
	if contact == null:
		return
	contact.to_sun = atmo.sun.global_transform.basis.z.normalized()
	# under a low sun the shadow map's shadows already run long and soft, and
	# with the sun gone (night) there is nothing to cast
	var k := CONTACT_STRENGTH * clampf((float(atmo._d.energy) - 0.3) / 0.5, 0.0, 1.0) if contact.enabled else 0.0
	contact.strength = k
	RenderingServer.global_shader_parameter_set(&"contact_shadow_on", Vector4(1.0 if contact.live and k > 0.0 else 0.0, 0, 0, 0))


## How far a ray looks for a surface to light it (m), and how strongly what it
## finds lights it. 1 would be physical (a surface sends out its colour's
## share), but the rays only see what is on screen and stop at a few metres,
## so they miss much of the light a real street would gather: twice makes up
## for it (measured: shade beside a sunlit wall comes up by about a fifth of
## the sunlit side, as in a path-traced street).
const SSGI_REACH := 8.0


const SSGI_STRENGTH := 2.0


## Seen from further than SSGI_FAR.x (m) and fully past SSGI_FAR.y, rays
## reach SSGI_FAR_REACH times as far and the light is laid on SSGI_FAR_STRENGTH
## times as strong: from the command height a wall is a few pixels tall and a
## lift of a few levels in its shade goes unseen. (Full by 50 m, so the usual
## command height, about 55 m off, gets all of it: ramped out to 90 m, it got
## less than half, and the light there was too faint to see. It was 2.5
## times: with the rays capped at what they hit, the shade at a wall's foot
## was then filled to nearly the sunlit grass's light, a hard brown band from
## 55 m; 1.5 leaves a faint lift that still reads there.)
const SSGI_FAR := Vector2(15.0, 50.0)


const SSGI_FAR_REACH := 2.0


const SSGI_FAR_STRENGTH := 1.5


## How much more saturated the gathered light is laid on (1 as gathered),
## near and from afar (FL_DEBUG_SSGI_GREYFAR: the old 0.75 from afar, to compare).
const SSGI_BLEED := 1.6


const SSGI_FAR_BLEED := 1.3


## The brightest a surface's estimated colour may be (a white wall's ~0.8).
const SSGI_ALBEDO_CAP := 0.8


## The sky light a surface gets, for telling its colour from its lighting:
## the sky's zenith and horizon in between, at the ambient's strength.
func _ssgi_tick() -> void:
	if ssgi == null or not ssgi.enabled:
		return
	var p := PackedFloat32Array()
	p.resize(ssgi.PARAMS)
	var sky := ((atmo._d.zenith as Color).srgb_to_linear().lerp((atmo._d.horizon as Color).srgb_to_linear(), 0.5))
	var amb := sky * atmo.env.ambient_light_energy * atmo.env.ambient_light_sky_contribution
	p[4] = maxf(amb.r, 0.002)
	p[5] = maxf(amb.g, 0.002)
	p[6] = maxf(amb.b, 0.002)
	p[7] = SSGI_ALBEDO_CAP
	p[8] = SSGI_REACH
	p[9] = SSGI_STRENGTH
	p[14] = float(OS.get_environment("FL_DEBUG_SSGI_VIEW")) if OS.has_environment("FL_DEBUG_SSGI_VIEW") else 0.0
	p[15] = 0.5  # how deep behind a surface a ray still counts as hitting it (share of how far it has gone)
	p[16] = SSGI_FAR.x
	p[17] = SSGI_FAR.y
	p[18] = SSGI_FAR_REACH
	p[19] = SSGI_FAR_STRENGTH
	# FL_DEBUG_SSGI_FAR="from,full,reach,strength": the far view's weights, for tuning
	if OS.has_environment("FL_DEBUG_SSGI_FAR"):
		var f := OS.get_environment("FL_DEBUG_SSGI_FAR").split(",")
		for i in mini(f.size(), 4):
			p[16 + i] = float(f[i])
	var to_sun := atmo.sun.global_transform.basis.z
	p[20] = to_sun.x
	p[21] = to_sun.y
	p[22] = to_sun.z
	p[23] = SSGI_BLEED
	# (the engine's lights carry pi in their energy, so a white surface
	# square to the sun shows its colour times its energy)
	var sc := atmo.sun.light_color.srgb_to_linear() * atmo.sun.light_energy * (1.0 if atmo.sun.visible else 0.0)
	p[24] = sc.r
	p[25] = sc.g
	p[26] = sc.b
	# how much of last frame's bounce light goes round again (under all of
	# it, so a closed room settles), and whether the upsample looks further
	# out at thin edges. FL_DEBUG_SSGI_BOUNCES=1 (one bounce only) and
	# FL_DEBUG_SSGI_NOFIX (the plain upsample) compare them. (Medium casting
	# half its rays where a pixel's history already held was tried: it saved
	# nothing measurable and lost a fifth of the light, since what is gathered
	# is capped at what its rays hit, and fewer rays a frame cap it lower.)
	p[28] = 0.0 if OS.get_environment("FL_DEBUG_SSGI_BOUNCES") == "1" else 0.8
	p[29] = 0.0 if OS.has_environment("FL_DEBUG_SSGI_NOFIX") else 1.0
	p[30] = 0.75 if OS.has_environment("FL_DEBUG_SSGI_GREYFAR") else SSGI_FAR_BLEED
	var to_rim := atmo.rim.global_transform.basis.z
	var rc := atmo.rim.light_color.srgb_to_linear() * atmo.rim.light_energy * (1.0 if atmo.rim.visible else 0.0)
	p[32] = to_rim.x
	p[33] = to_rim.y
	p[34] = to_rim.z
	p[36] = rc.r
	p[37] = rc.g
	p[38] = rc.b
	if OS.has_environment("FL_DEBUG_SSGI") and Engine.get_process_frames() % 300 == 0:
		print("SSGI sky light %s, to the sun %s, sun %s" % [Vector3(p[4], p[5], p[6]), to_sun, Vector3(p[24], p[25], p[26])])
	ssgi.params = p


## FL_DEBUG_CINE_AB=passes (or =light_shadows): what the lens and eye passes
## (or the shadows from fire and flares) cost the graphics card. They're
## switched off and on every two seconds in the same run, so whatever else
## loads the machine falls on both halves alike, and the frame's GPU time is
## averaged for each (the first frames after a switch left out).
var _cine_ab_on := OS.has_environment("FL_DEBUG_CINE_AB")


var _ab_t := 0.0


var _ab_skip := 0


var _ab_sum := [0.0, 0.0]


var _ab_n := [0, 0]


var _ab_switches := 0


func _cine_ab(dt: float) -> void:
	var lights := OS.get_environment("FL_DEBUG_CINE_AB") == "light_shadows"
	if cine == null and not lights:
		return
	var vp := atmo.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var on := (1 if int(Settings.v.light_shadows) > 0 else 0) if lights else (1 if cine.enabled else 0)
	if _ab_skip > 0:
		_ab_skip -= 1
	else:
		_ab_sum[on] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_ab_n[on] += 1
	_ab_t += dt
	if _ab_t < 2.0:
		return
	_ab_t = 0.0
	_ab_skip = 6
	if lights:
		Settings.v.light_shadows = 0 if on == 1 else 2
		atmo._light_shadows_t = 0.0
	else:
		cine.enabled = not cine.enabled
	_ab_switches += 1
	if _ab_switches % 6 == 0 and _ab_n[0] > 0 and _ab_n[1] > 0:
		print("CINEMATIC A/B %s gpu: off %.2f ms (%d frames), on %.2f ms (%d frames)" % ["light shadows" if lights else "passes",
			_ab_sum[0] / _ab_n[0], _ab_n[0], _ab_sum[1] / _ab_n[1], _ab_n[1]])


## The view's numbers for the lens and eye passes, every frame.
func _cine_tick(dt: float) -> void:
	if cine == null or not cine.enabled or atmo.world.cam == null or atmo.world.cam.cam == null:
		return
	var c := atmo.world.cam.cam
	var vp := c.get_viewport().get_visible_rect().size
	var p := PackedFloat32Array()
	p.resize(cine.PARAMS)
	var to_sun := atmo.sun.global_transform.basis.z
	var sun_uv := Vector2(0.5, -2.0)
	var seen := 0.0
	var at := c.global_position + to_sun * 2000.0
	if to_sun.y > -0.05 and not c.is_position_behind(at):
		sun_uv = c.unproject_position(at) / vp
		# the rays still stream in from a sun just out of the frame
		var out := maxf(absf(sun_uv.x - 0.5), absf(sun_uv.y - 0.5)) - 0.5
		seen = (1.0 - smoothstep(0.0, 0.5, out)) * smoothstep(-0.03, 0.05, to_sun.y)
	var shafts := atmo.by_mood(SHAFTS_BY_MOOD, 0.5)
	cine.shafts = bool(atmo.look_v("shafts")) and seen > 0.001 and shafts > 0.0
	p[4] = sun_uv.x
	p[5] = sun_uv.y
	p[6] = seen
	p[7] = vp.x / maxf(vp.y, 1.0)
	var sc := atmo.sun.light_color * atmo.sun.light_energy * 0.3
	p[8] = sc.r
	p[9] = sc.g
	p[10] = sc.b
	p[11] = shafts
	# lens: ghosts and halo, streaks, dirt; what counts as bright (white is about 1)
	var glare := atmo.by_mood(LENS_BY_MOOD, 1.0)
	p[12] = 0.9 * glare
	p[13] = (0.3 if not Mats.coral else 0.1) * glare  # (a whole night of gun flashes drew bars across the picture)
	p[14] = 1.2 * glare
	p[15] = 2.2
	# local exposure and eye adaptation strengths; the scene's exposure; the frame time
	p[16] = 1.0
	p[17] = 1.0
	p[18] = atmo.env.tonemap_exposure
	p[19] = dt
	# film: halation, night vision (the eye's), sharpening
	p[20] = glare  # (a speck that bright bled out into a square)
	p[21] = atmo.by_mood(NIGHT_VISION, 0.0)
	p[22] = 0.4
	if OS.has_environment("FL_DEBUG_CINE_VIEW"):
		p[23] = float(OS.get_environment("FL_DEBUG_CINE_VIEW"))
	# the eye adapts to a flash in about half a second, back to the dark over
	# a few, and its sense of the scene's usual level over about eight
	p[24] = 2.6
	p[25] = 0.7
	p[26] = 0.12
	# rain on the lens, while it's falling and the camera faces into it: looking
	# down on the field from the command camera, the glass stays dry
	var ahead := -c.global_transform.basis.z
	p[32] = maxf(atmo._fall, 0.0) * smoothstep(-0.45, -0.1, ahead.y)
	p[33] = atmo._rain_clock
	p[34] = log(atmo.room_lift()) / log(2.0)
	p[35] = atmo.metering()
	cine.params = p
	if cine.heat_haze:
		_heat_tick(c, dt)


## The heat haze's sources for this frame, and how the air moves. With Reduce
## motion on the air holds still: the haze still bends the view, but nothing
## swims.
func _heat_tick(c: Camera3D, dt: float) -> void:
	var still := bool(Settings.get_v("reduce_motion"))
	if not still:
		_heat_t = fmod(_heat_t + dt, 600.0)
	cine.heat_time = _heat_t
	cine.heat_bend = HEAT_BEND * (0.6 if still else 1.0)
	cine.heat = atmo.heat.gather(atmo.world, c, dt)
	if OS.has_environment("FL_DEBUG_CINE") and Engine.get_process_frames() % 150 == 0:
		print("CINEMATIC heat haze: %d sources in view" % floori(cine.heat.size() / float(HeatHaze.STRIDE)))


## How far the hottest air bends what's seen through it (m, at the hot air).
const HEAT_BEND := 0.22
