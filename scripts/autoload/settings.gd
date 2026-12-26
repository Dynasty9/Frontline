extends Node
## Player settings (graphics, audio, interface). Saved to user://settings.cfg
## and applied live; the World listens to `changed` for scene-level options.

signal changed

const PATH := "user://settings.cfg"

## The cinematic lighting (atmosphere.gd, cinematic_fx.gd, physical_sky.gd,
## and time passing: time_of_day.gd).
## Only the Cinematic preset turns it all on; Medium, High and Ultra keep just
## the shadow fit, which costs next to nothing and sharpens close-up shadows.
const CINEMATIC_KEYS := ["shadow_fit", "light_shadows", "phys_sky", "lens", "shafts", "local_exp", "eye_adapt", "film", "heat_haze", "motion_blur", "time_passes", "vol_clouds"]

# High, Ultra and Cinematic anti-alias with FSR 2 at full resolution (aa 0,
# upscaler 2): it resolves over several frames, so grass, reeds, wires, fences,
# poles and roof edges stop crawling as the camera moves, which MSAA + SMAA
# can't do, and it keeps the procedural surfaces as sharp as MSAA does even in
# a fast pan.
# High keeps models at full detail out to Medium distance (lod 1: a mesh LOD
# threshold of 2 pixels): Far, as Ultra has it, costs about 3 ms a frame at
# 1080p for detail too far off to tell apart.
const PRESETS := {
	"low": {"shadows": 1, "ssao": false, "ao_q": 0, "ssil": false, "ssgi": 0, "gi": false, "vol_fog": false, "glow": true, "aa": 1, "scale": 0.77,
		"upscaler": 1, "dyn_res": true, "grass": 0, "wildlife": 0, "effects": 0, "decals": false, "ragdolls": false, "post": false, "dof": false, "ssr": false, "terrain_reflections": false, "alpine_haze": false, "lod": 0, "aniso": 1, "water": 0, "mountain_clouds": 1, "cloud_shadows": false, "contact_shadows": false,
		"shadow_fit": false, "light_shadows": 0, "phys_sky": false, "lens": false, "shafts": false, "local_exp": false, "eye_adapt": false, "film": false, "heat_haze": false, "motion_blur": 0, "time_passes": false, "vol_clouds": false},
	"medium": {"shadows": 2, "ssao": true, "ao_q": 1, "ssil": false, "ssgi": 0, "gi": false, "vol_fog": false, "glow": true, "aa": 2, "scale": 1.0,
		"upscaler": 1, "dyn_res": false, "grass": 1, "wildlife": 1, "effects": 1, "decals": true, "ragdolls": true, "post": true, "dof": false, "ssr": false, "terrain_reflections": false, "alpine_haze": false, "lod": 1, "aniso": 2, "water": 1, "mountain_clouds": 2, "cloud_shadows": false, "contact_shadows": false,
		"shadow_fit": true, "light_shadows": 0, "phys_sky": false, "lens": false, "shafts": false, "local_exp": false, "eye_adapt": false, "film": false, "heat_haze": false, "motion_blur": 0, "time_passes": false, "vol_clouds": false},
	"high": {"shadows": 2, "ssao": true, "ao_q": 2, "ssil": true, "ssgi": 1, "gi": false, "vol_fog": true, "glow": true, "aa": 0, "scale": 1.0,
		"upscaler": 2, "dyn_res": false, "grass": 2, "wildlife": 2, "effects": 2, "decals": true, "ragdolls": true, "post": true, "dof": false, "ssr": true, "terrain_reflections": false, "alpine_haze": true, "lod": 1, "aniso": 3, "water": 2, "mountain_clouds": 3, "cloud_shadows": true, "contact_shadows": true,
		"shadow_fit": true, "light_shadows": 0, "phys_sky": false, "lens": false, "shafts": false, "local_exp": false, "eye_adapt": false, "film": false, "heat_haze": false, "motion_blur": 0, "time_passes": false, "vol_clouds": false},
	"ultra": {"shadows": 3, "ssao": true, "ao_q": 3, "ssil": true, "ssgi": 2, "gi": true, "vol_fog": true, "glow": true, "aa": 0, "scale": 1.0,
		"upscaler": 2, "dyn_res": false, "grass": 2, "wildlife": 2, "effects": 2, "decals": true, "ragdolls": true, "post": true, "dof": true, "ssr": true, "terrain_reflections": false, "alpine_haze": true, "lod": 2, "aniso": 3, "water": 3, "mountain_clouds": 4, "cloud_shadows": true, "contact_shadows": true,
		"shadow_fit": true, "light_shadows": 0, "phys_sky": false, "lens": false, "shafts": false, "local_exp": false, "eye_adapt": false, "film": false, "heat_haze": false, "motion_blur": 0, "time_passes": false, "vol_clouds": false},
	# everything Ultra has, and all of the cinematic lighting on top: for a
	# fast graphics card, screenshots and replays
	"cinematic": {"shadows": 3, "ssao": true, "ao_q": 3, "ssil": true, "ssgi": 2, "gi": true, "vol_fog": true, "glow": true, "aa": 0, "scale": 1.0,
		"upscaler": 2, "dyn_res": false, "grass": 2, "wildlife": 2, "effects": 2, "decals": true, "ragdolls": true, "post": true, "dof": true, "ssr": true, "terrain_reflections": true, "alpine_haze": true, "lod": 2, "aniso": 3, "water": 3, "mountain_clouds": 4, "cloud_shadows": true, "contact_shadows": true,
		"shadow_fit": true, "light_shadows": 2, "phys_sky": true, "lens": true, "shafts": true, "local_exp": true, "eye_adapt": true, "film": true, "heat_haze": true, "motion_blur": 1, "time_passes": true, "vol_clouds": true},
}
## Light probes (LightProbes) by preset, kept apart from PRESETS: Off on Low,
## the cheap sky-only Low from Medium, the full grid from High.
const PROBE_PRESETS := {"low": 0, "medium": 1, "high": 2, "ultra": 2, "cinematic": 2}
## The presets in the order the Settings screen lists them.
const PRESET_KEYS := ["low", "medium", "high", "ultra", "cinematic"]

const LABELS := {
	"shadows": ["Off", "Low", "High", "Ultra"],
	"aa": ["Off", "FXAA", "MSAA 2x", "MSAA 4x", "TAA", "SMAA", "MSAA 2x + SMAA", "MSAA 4x + SMAA"],
	"grass": ["Off", "Sparse", "Dense"],
	"wildlife": ["Off", "Some", "Plenty"],
	"effects": ["Low", "Medium", "High"],
	"mountain_clouds": ["Off", "Low", "Medium", "High", "Ultra"],
	"water": ["Low", "Medium", "High", "Ultra"],
	"fps_cap": ["Unlimited", "60", "120", "144", "240"],
	"perf": ["Off", "FPS", "Compact", "Full breakdown"],
	"ao_q": ["Low", "Medium", "High", "Ultra"],
	"upscaler": ["Bilinear", "AMD FSR 1", "AMD FSR 2"],
	"lod": ["Near", "Medium", "Far"],
	"aniso": ["Off", "2x", "4x", "8x", "16x"],
	"window": ["Windowed", "Borderless fullscreen", "Exclusive fullscreen"],
	"look": ["Natural", "Cinematic", "Vivid", "Warm film", "Cold steel", "Bleached war film", "Black & white"],
	"tonemap": ["AgX (filmic, default)", "ACES", "Filmic", "Reinhard"],
	"mmb_mode": ["Turn and tilt", "Pan (grab the map)"],
	"scroll_mode": ["Pan (grab the map)", "Zoom"],
	"minimap_size": ["Small", "Medium", "Large"],
	"light_shadows": ["Off", "Nearest 2", "Nearest 6"],
	"motion_blur": ["Off", "Objects", "Objects + camera"],
	"light_probes": ["Off", "Low", "High"],
	"ssgi": ["Off", "Medium", "High"],
}
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
## Colour grading looks: [brightness, contrast, saturation, tint]
const LOOKS := [
	[1.0, 1.08, 1.08, Color(1, 1, 1)],
	[0.98, 1.16, 0.92, Color(1.0, 0.97, 0.92)],
	[1.02, 1.12, 1.3, Color(1, 1, 1)],
	[1.0, 1.1, 1.0, Color(1.06, 0.98, 0.88)],
	[0.98, 1.12, 0.85, Color(0.9, 0.97, 1.06)],
	[1.02, 1.22, 0.55, Color(1.0, 0.98, 0.94)],
	[1.0, 1.2, 0.0, Color(1, 1, 1)],
]
const FPS_CAPS := [0, 60, 120, 144, 240]

var preset := "high"
var v := {
	"shadows": 2, "ssao": true, "ssil": true, "ssgi": 1, "gi": false, "vol_fog": true, "glow": true, "aa": 0, "scale": 1.0,
	"grass": 2, "wildlife": 2, "effects": 2, "decals": true, "ragdolls": true, "post": true, "dof": false,
	"vsync": true, "fps_cap": 0, "perf": 1, "ping": false, "shake": true, "ui_scale": 1.0, "mood": "random", "biome": "valley", "ai_difficulty": "regular", "labels": true, "lyr_units": true, "lyr_orders": false, "lyr_intel": true, "lyr_vision": true, "lyr_ranges": false, "orbat": true,
	"ao_q": 2, "upscaler": 2, "dyn_res": false, "sharpen": 0.2, "ssr": true, "terrain_reflections": false, "alpine_haze": true, "lod": 1, "aniso": 3, "water": 2, "mountain_clouds": 3, "cloud_shadows": true, "contact_shadows": true,
	"window": 0, "resolution": 2, "brightness": 1.0, "contrast": 1.0, "look": 0, "tonemap": 0, "fov": 48.0,
	"fov_fps": 62.0, "look_sens": 1.0, "look_invert": false,
	"bubbles": true, "hud_calm": true, "hud_hide": true, "cover_preview": true, "edge_pan": true, "cam_speed": 1.0, "adviser": true,
	"zoom_cursor": true, "mmb_mode": 0, "scroll_mode": 0, "minimap_size": 1, "minimap_rotate": false,
	"coop_show": true, "ui_theme": "brass", "error_reports": true, "perf_reports": true, "reduce_motion": false,
	"volume": 0.8, "vol_music": 0.6, "vol_effects": 1.0, "vol_ambience": 0.8, "vol_ui": 0.8, "battle_music": true, "mute_bg": false,
	"shadow_fit": true, "light_shadows": 0, "phys_sky": false, "lens": false, "shafts": false, "local_exp": false, "eye_adapt": false, "film": false, "heat_haze": false, "motion_blur": 0, "time_passes": false, "vol_clouds": false,
	"light_probes": 2,
	"tutorial": TUTORIAL_NEW,
	"trench_side": 0,  # the side Trench Assault was last played as (0 attacks)
	# GraphicsTuner's state: whether the first battles still check the preset fits
	"auto_graphics": 2,
}
## Whether the tutorial (the mission First Command) has been offered: never
## yet, on a fresh install; answered, by starting it or skipping it; played to
## the end. The menu offers it once (offer_tutorial).
const TUTORIAL_NEW := 0
const TUTORIAL_SEEN := 1
const TUTORIAL_DONE := 2
## Volume sliders -> the mixer bus each one sets.
const VOLUME_BUS := {"volume": "Master", "vol_music": "Music", "vol_effects": "Effects", "vol_ambience": "Ambience", "vol_ui": "Interface"}


func _ready() -> void:
	# Pace new displays at 60 FPS. Loading settings below restores the player's cap.
	if DisplayServer.get_name() != "headless":
		v.fps_cap = FPS_CAPS.find(60)
	if OS.has_feature("web"):
		v.mountain_clouds = 1
		v.water = 1  # (a browser starts on Medium water, until the player picks)
		v.wildlife = 1  # (and on Some wildlife: the game's scripts run slower there)
		v.light_probes = 1  # (and the light probes' cheap version: per-vertex lighting, a slower GPU)
		# (and without antialiasing: OpenGL has no FSR 2, and the MSAA 4x it gets
		# in its place costs a browser too much to start with)
		v.aa = 5
		v.upscaler = 1
	var fresh := not FileAccess.file_exists(PATH) and not FileAccess.file_exists(PATH + ".new")
	_load()
	# A first launch starts on the preset this computer's hardware suggests
	# (not everyone on High), and its first battles check that it fits. A
	# browser keeps its own defaults (above): it can't say what it's drawing on.
	if fresh and not _test_launch() and not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		if dense_scale() < 1.0:
			v.resolution = RESOLUTIONS.find(Vector2i(2560, 1440))  # 1280 x 720 points
		apply_preset(GraphicsTuner.guess_here())
		v.auto_graphics = GraphicsTuner.TUNE
		save()
	apply_global()
	# the interface follows the window: resizing it or going fullscreen rescales it
	get_tree().root.size_changed.connect(apply_ui_scale)


func get_v(key: String) -> Variant:
	return v.get(key)


func set_v(key: String, value: Variant) -> void:
	v[key] = value
	if PRESETS.has(preset) and PRESETS[preset].has(key) and PRESETS[preset][key] != value:
		preset = "custom"
	# Whether the side lists hide is read by the HUD; it needs no renderer/audio reapply.
	if key != "hud_hide":
		apply_global()
	save()
	changed.emit()


func apply_preset(p: String, persist := true) -> void:
	if not PRESETS.has(p):
		return
	preset = p
	for k: Variant in PRESETS[p]:
		v[k] = PRESETS[p][k]
	v.light_probes = mini(int(PROBE_PRESETS.get(p, 2)), 1) if OS.has_feature("web") else int(PROBE_PRESETS.get(p, 2))
	if persist:
		v.scale = minf(float(v.scale), dense_scale())
	apply_global()
	if persist:
		save()
	changed.emit()


## The render scale a player's preset starts at on a Retina screen: half, so a
## Mac draws its battle in as many pixels as a PC with the same size of window
## (macOS doubles every point, and at full scale a MacBook's graphics chip
## filled four times a PC's pixels: 10 frames a second on High where half
## scale holds 30), upscaled to the screen. 1 elsewhere. The player can raise
## it again (Render scale); a test run's preset keeps its own.
static func dense_scale() -> float:
	if not OS.has_feature("macos") or DisplayServer.get_name() == "headless":
		return 1.0
	return 0.5 if DisplayServer.screen_get_scale(DisplayServer.window_get_current_screen()) >= 1.75 else 1.0


## Effect density multiplier for particle systems.
func fx_mult() -> float:
	return [0.35, 0.65, 1.0][int(v.effects)]


func apply_global() -> void:
	var vp := get_tree().root if get_tree() else null
	if vp:
		var aa := int(v.aa)
		# OpenGL (the browser build) has no FSR 2: a setup that leans on it for
		# its anti-aliasing gets MSAA 4x there instead of none
		if aa == 0 and int(v.upscaler) == 2 and RenderingServer.get_current_rendering_method() == "gl_compatibility":
			aa = 3
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED,
			Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(aa, 0, 7)]
		# Forward+ prepares pipelines using the project sample count. If it
		# differs from the viewport, first draws compile them again in-frame.
		ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", vp.msaa_3d)
		# (OpenGL, the browser build's renderer, has no screen-space AA, and says so;
		# asked here, not of Vfx.gl, so the settings don't compile the game's effects)
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else (Viewport.SCREEN_SPACE_AA_SMAA if aa >= 5 else Viewport.SCREEN_SPACE_AA_DISABLED)
		vp.use_taa = aa == 4
		_set_scale(vp, clampf(float(v.scale), 0.5, 1.0))
		vp.fsr_sharpness = clampf(2.0 - float(v.sharpen) * 2.0, 0.0, 2.0)
		vp.mesh_lod_threshold = [4.0, 2.0, 1.0][clampi(int(v.lod), 0, 2)]
		if "anisotropic_filtering_level" in vp:
			vp.anisotropic_filtering_level = clampi(int(v.aniso), 0, 4) as Viewport.AnisotropicFiltering
		var aq := int(v.ao_q)
		RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM,
			RenderingServer.ENV_SSAO_QUALITY_HIGH, RenderingServer.ENV_SSAO_QUALITY_ULTRA][clampi(aq, 0, 3)], aq < 2, 0.5, 2, 50.0, 300.0)
		vp.positional_shadow_atlas_size = [1024, 2048, 4096, 8192][int(v.shadows)]
	# (the sun's at 4096 for Ultra and Cinematic too: 8192 cost 1.1 ms a frame at
	# 1728x1080 on the Mac, its cascades fitted to the view, and drew the same
	# rock and tree shadow edges)
	var ds: int = [1024, 2048, 4096, 4096][int(v.shadows)]
	RenderingServer.directional_shadow_atlas_set_size(ds, true)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v.vsync else DisplayServer.VSYNC_DISABLED)
		_apply_window()
	Engine.max_fps = FPS_CAPS[clampi(int(v.fps_cap), 0, FPS_CAPS.size() - 1)]
	apply_ui_scale()
	_apply_audio()
	UiKit.apply_theme(String(v.ui_theme), get_tree())


var _focused := true


## Dynamic resolution (dyn_res): while the graphics card takes longer over a
## frame than the frame rate leaves it, the 3D scene is drawn at a lower
## render scale (down to DYN_MIN, upscaled to the screen as Render scale is),
## and as it catches up the scale climbs back to the player's Render scale.
## It goes by the card's own time for the frame, so a frame held up by the
## game's scripts never blurs the picture. (Console games keep their frame
## rate this way; on a slow card it is the difference between a soft picture
## and a stuttering one.)
const DYN_MIN := 0.5
const DYN_STEP := 0.05
const DYN_EVERY := 0.5  # seconds between steps
var _dyn_gpu := 0.0
var _dyn_t := 0.0
var _dyn_on := false


func _process(dt: float) -> void:
	var vp := get_tree().root if get_tree() else null
	if vp == null:
		return
	var want: bool = bool(v.get("dyn_res", false)) and not OS.has_feature("web") and RenderingServer.get_current_rendering_method() != "gl_compatibility"
	var rid := vp.get_viewport_rid()
	if want != _dyn_on:
		_dyn_on = want
		_dyn_gpu = 0.0
		if want:
			RenderingServer.viewport_set_measure_render_time(rid, true)
		else:
			_set_scale(vp, clampf(float(v.scale), 0.5, 1.0))  # (back to the player's own)
	if not want:
		return
	# (the renderer's own thread reads it, so the main thread never waits for
	# it: PerfProbe.request_render_times; the probe asks every few frames)
	if Engine.get_process_frames() % PerfProbe.RENDER_TIME_EVERY == 0:
		PerfProbe.request_render_times(rid)
		var gpu := PerfProbe.render_gpu_ms
		if gpu > 0.0:
			_dyn_gpu = gpu if _dyn_gpu <= 0.0 else lerpf(_dyn_gpu, gpu, 1.0 - pow(0.9, PerfProbe.RENDER_TIME_EVERY))
	if _dyn_gpu <= 0.0:
		return
	_dyn_t -= dt
	if _dyn_t > 0.0:
		return
	_dyn_t = DYN_EVERY
	var cap: int = FPS_CAPS[clampi(int(v.fps_cap), 0, FPS_CAPS.size() - 1)]
	var budget := 1000.0 / float(cap if cap > 0 else 60)
	var top := clampf(float(v.scale), 0.5, 1.0)
	var next := vp.scaling_3d_scale
	if _dyn_gpu > budget * 0.85:
		next = maxf(minf(DYN_MIN, top), next - DYN_STEP)
	elif _dyn_gpu < budget * 0.6:
		next = minf(top, next + DYN_STEP)
	if OS.has_environment("FL_DEBUG_DYNRES"):
		print("DYNRES gpu %.2f ms budget %.2f ms scale %.2f -> %.2f" % [_dyn_gpu, budget, vp.scaling_3d_scale, next])
	if not is_equal_approx(next, vp.scaling_3d_scale):
		_set_scale(vp, next)


## The 3D render scale, upscaled as the Upscaler setting says.
func _set_scale(vp: Viewport, sc: float) -> void:
	vp.scaling_3d_scale = sc
	var up := 0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else int(v.upscaler)
	if up == 2:
		# FSR 2 brings its own temporal AA (MetalFX's temporal upscaler isn't
		# used in its place: it smeared moving men into streaks, and at half a
		# Retina screen's scale it hung the game)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	elif up == 1 and sc < 0.99:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL if metalfx() else Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR


## The Upscaler setting's names, as this computer has them.
func upscaler_labels() -> Array:
	return ["Bilinear", "Apple MetalFX" if metalfx() else LABELS.upscaler[1], LABELS.upscaler[2]]


## Whether a Mac's own upscaler (Apple's MetalFX, spatial: made for its
## graphics chips) takes FSR 1's place. (FL_NO_METALFX=1: FSR 1 all the same,
## to compare.)
func metalfx() -> bool:
	if RenderingServer.get_current_rendering_driver_name() != "metal" or OS.has_environment("FL_NO_METALFX"):
		return false
	var rd := GpuPasses.device()
	return rd != null and rd.call(&"has_feature", ClassDB.class_get_integer_constant(&"RenderingDevice", &"SUPPORTS_METALFX_SPATIAL"))


## Each volume slider sets its bus. The slider is squared on the way to
## decibels, so its travel feels even: halfway sounds about half as loud
## (a straight line would stay loud until the very end).
func _apply_audio() -> void:
	for k: Variant in VOLUME_BUS:
		var bi := AudioServer.get_bus_index(VOLUME_BUS[k])
		if bi < 0:
			continue
		var lv := clampf(float(v[k]), 0.0, 1.0)
		AudioServer.set_bus_volume_db(bi, linear_to_db(maxf(0.00001, lv * lv)))
		AudioServer.set_bus_mute(bi, lv <= 0.001 or (k == "volume" and v.mute_bg and not _focused))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		_apply_audio()


## The interface's size. At 100% it grows with the window, taking the same
## share of it at any resolution (a 1600 x 900 window draws it at 1.29x,
## 1080p at 1.54x, 1440p at 2.06x, 4K at 3.09x), and the player's scale goes on
## top. It stops growing once it would no longer fit: the battle interface
## still works on a 960 x 540 screen's worth of room, but the menus need a
## full 1280 x 800, so they only grow until they fill the window.
const UI_REF_H := 700.0
const UI_MIN_BATTLE := Vector2(960, 540)
const UI_MIN_MENU := Vector2(1280, 800)
const UI_SCALE_MIN := 0.6

var ui_menu := true  # main.gd: false while a battle is on


func set_ui_menu(on: bool) -> void:
	ui_menu = on
	apply_ui_scale()


## What 100% comes to for this window.
func ui_base() -> float:
	return _win_px().y / UI_REF_H


## The largest scale the player can pick that still fits a battle in this window.
func ui_scale_max() -> float:
	var px := _win_px()
	var fit := minf(px.x / UI_MIN_BATTLE.x, px.y / UI_MIN_BATTLE.y)
	return maxf(1.0, snappedf(fit / ui_base() - 0.025, 0.05))


## The factor the window's 2D content is drawn at.
func ui_factor() -> float:
	if DisplayServer.get_name() == "headless":
		return 1.0  # no window to fit (and the tests lay out as they always have)
	return ui_factor_for(_win_px())


## The same fit calculation without a display, for layout checks at real
## window sizes. The headless simulation keeps its usual unscaled viewport.
func ui_factor_for(px: Vector2) -> float:
	var lim: Vector2 = UI_MIN_MENU if ui_menu else UI_MIN_BATTLE
	var fit := minf(px.x / lim.x, px.y / lim.y)
	return minf(maxf(px.y / UI_REF_H * clampf(float(v.ui_scale), UI_SCALE_MIN, 4.0), 0.5), fit)


func apply_ui_scale() -> void:
	var vp := get_tree().root if get_tree() else null
	if vp:
		var f := ui_factor()
		if absf(vp.content_scale_factor - f) > 0.001:
			vp.content_scale_factor = f


func _win_px() -> Vector2:
	var vp := get_tree().root if get_tree() else null
	var s := Vector2(vp.size) if vp else Vector2(1600, 900)
	return Vector2(maxf(s.x, 320.0), maxf(s.y, 180.0))


var _win_applied := [-1, -1]


## Room left over the window for its title bar, when deciding whether a size fits.
const TITLE_BAR := 40


## Window mode and windowed size: the player's choice from the moment the game
## opens, then only touched again when one of them changes, so resizing or
## dragging the window isn't undone by every other setting.
func _apply_window() -> void:
	var wm := clampi(int(v.window), 0, 2)
	var ri := clampi(int(v.resolution), 0, RESOLUTIONS.size() - 1)
	if _win_applied[0] == wm and _win_applied[1] == ri:
		return
	var first: bool = _win_applied[0] < 0
	_win_applied = [wm, ri]
	if first and _test_launch():
		return  # test runs keep the project's own window (or the size --resolution asks for)
	if OS.has_feature("web"):
		# the page sizes the game, and the browser only goes fullscreen for a
		# click (so not as the game opens): either kind of fullscreen is its own
		if not first:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if wm > 0 else DisplayServer.WINDOW_MODE_WINDOWED)
		return
	match wm:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			var sz: Vector2i = RESOLUTIONS[ri]
			var scr := DisplayServer.screen_get_usable_rect()
			if sz.x >= scr.size.x or sz.y + TITLE_BAR >= scr.size.y:
				# too big for the screen with its title bar (1920 x 1080 on a 1080p
				# screen): fill the screen instead, title bar and all
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
			else:
				if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_size(sz)
				DisplayServer.window_set_position(scr.position + (scr.size - sz) / 2)


## Whether the menu should offer the tutorial now: only to someone who has
## never been asked, on an ordinary launch with a screen to show it on.
static func offer_tutorial(state: int, test_launch: bool, headless: bool) -> bool:
	return state == TUTORIAL_NEW and not test_launch and not headless


func tutorial_due() -> bool:
	if OS.has_environment("FL_DEBUG_TUTORIAL_OFFER"):
		return true  # (to look at the offer without a fresh install)
	return offer_tutorial(int(v.tutorial), _test_launch(), DisplayServer.get_name() == "headless")


## Started for a test (main.gd reads any `--` switch after `--` as one; a
## frontline:// link from the website isn't). Checked here because this runs
## before main.gd has looked at the command line.
func _test_launch() -> bool:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--"):
			return true
	return false


var no_save := false  # set by automated test runs so they never overwrite the player's settings


func save() -> void:
	if no_save:
		return
	var cf := ConfigFile.new()
	cf.set_value("main", "preset", preset)
	cf.set_value("main", "cfg_version", 5)
	for k: Variant in v:
		cf.set_value("main", k, v[k])
	write_whole(cf, PATH)


## Saves `cf` to `path` beside it first and then moves it over, so a game
## closed (or crashed, or a second copy writing) mid-save can't leave half a
## file, which would read back as nothing: every setting lost.
static func write_whole(cf: ConfigFile, path: String) -> void:
	var fresh := path + ".new"
	if cf.save(fresh) != OK:
		cf.save(path)
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(fresh), ProjectSettings.globalize_path(path)) != OK:
		cf.save(path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(fresh))


func _load(path := PATH) -> void:
	var cf := ConfigFile.new()
	# a save cut short before its move leaves the whole new file beside the old
	if cf.load(path) != OK and (not FileAccess.file_exists(path + ".new") or cf.load(path + ".new") != OK):
		return
	preset = String(cf.get_value("main", "preset", preset))
	for k: Variant in v:
		v[k] = cf.get_value("main", k, v[k])
	# settings from before there was a tutorial belong to someone who has
	# been playing: he isn't stopped at the menu to be offered one
	if not cf.has_section_key("main", "tutorial"):
		v.tutorial = TUTORIAL_SEEN
	# nor told what to do in Play vs AI: the adviser is for new players, and
	# anyone with settings saved before it came is no longer one
	if not cf.has_section_key("main", "adviser"):
		v.adviser = false
	# Existing low-end setups keep their budget when a new scenery option arrives.
	if not cf.has_section_key("main", "mountain_clouds"):
		v.mountain_clouds = mini(int(v.mountain_clouds), int(PRESETS[preset].mountain_clouds) if PRESETS.has(preset) else 1)
	# wildlife came later: someone who picked Low to save frames gets none, and a
	# custom setup gets as much as it has grass, rather than the default's plenty
	# (never more than this platform's default)
	if not cf.has_section_key("main", "wildlife"):
		v.wildlife = mini(int(v.wildlife), int(PRESETS[preset].wildlife) if PRESETS.has(preset) else int(v.grass))
	# the cinematic lighting came later: a saved setup takes its preset's
	# (a custom one keeps the defaults: the shadow fit on, the rest off)
	for k: Variant in CINEMATIC_KEYS:
		if not cf.has_section_key("main", k) and PRESETS.has(preset):
			v[k] = PRESETS[preset][k]
	# cloud shadows on everything came later too: a preset takes its own, a
	# custom setup the default
	if not cf.has_section_key("main", "cloud_shadows") and PRESETS.has(preset):
		v.cloud_shadows = bool(PRESETS[preset].cloud_shadows)
	# and contact shadows: a preset takes its own, a custom setup the default
	if not cf.has_section_key("main", "contact_shadows") and PRESETS.has(preset):
		v.contact_shadows = bool(PRESETS[preset].contact_shadows)
	# so did the light probes: a preset takes its own (custom setups the default)
	if not cf.has_section_key("main", "light_probes") and PROBE_PRESETS.has(preset):
		v.light_probes = mini(int(v.light_probes), int(PROBE_PRESETS[preset]))
	# and bounce light: a preset takes its own, a custom setup stays without
	# it (it costs the graphics card a little more than the indirect light)
	if not cf.has_section_key("main", "ssgi"):
		v.ssgi = int(PRESETS[preset].ssgi) if PRESETS.has(preset) else 0
	# the graphics check came later: a preset from before it may only be
	# lowered (it may have been picked), and a custom setup was the player's own
	if not cf.has_section_key("main", "auto_graphics"):
		v.auto_graphics = GraphicsTuner.LOWER if PRESETS.has(preset) else GraphicsTuner.OFF
	# v2: temporal AA (and FSR 2 at native scale) smeared the procedural
	# surfaces whenever the camera moved; move saved setups to MSAA + SMAA
	if int(cf.get_value("main", "cfg_version", 1)) < 2:
		if int(v.aa) == 4:
			v.aa = 6 if preset != "ultra" else 7
		if int(v.upscaler) == 2 and float(v.scale) >= 0.99:
			v.upscaler = 1
		save()
	# v3: Ultra and Cinematic moved to FSR 2 at full resolution (see PRESETS), now
	# that the camera steps evenly; a setup still on one of them takes it
	if int(cf.get_value("main", "cfg_version", 1)) < 3 and (preset == "ultra" or preset == "cinematic"):
		v.aa = int(PRESETS[preset].aa)
		v.upscaler = int(PRESETS[preset].upscaler)
		save()
	# v4: High drew with MSAA 2x under SMAA, then SMAA alone, until December
	# 2026: neither resolves grass blades, reeds and wires thinner than a pixel,
	# so they crawled whenever the camera moved. A High saved before v4 takes
	# FSR 2 at full resolution like Ultra (a setup on High matches High, so its
	# antialiasing is the old preset's: choosing other antialiasing makes the
	# setup custom). A browser keeps its own: it has no FSR 2.
	if int(cf.get_value("main", "cfg_version", 1)) < 4 and preset == "high" and not OS.has_feature("web"):
		v.aa = int(PRESETS.high.aa)
		v.upscaler = int(PRESETS.high.upscaler)
		save()
	# v5: Ultra and Cinematic filter textures 8x, not 16x: the same far ground,
	# roads and roofs at a grazing look, 0.2 ms a frame less. A setup still on
	# one of them, and at 16x, takes it.
	if int(cf.get_value("main", "cfg_version", 1)) < 5 and (preset == "ultra" or preset == "cinematic") and int(v.aniso) == 4:
		v.aniso = int(PRESETS[preset].aniso)
		save()
