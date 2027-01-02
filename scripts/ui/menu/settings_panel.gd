class_name SettingsPanel
extends PanelContainer
## Graphics, display, interface, controls and audio settings. Every change applies live and is saved.
## Used by the main menu and the in-game Esc menu.
## Signal (docs/UI.md, Options): a short choice is a row of segments (ON | OFF,
## LOW | MEDIUM | HIGH), a long one a drop-down, an amount a counted bar;
## the pages are tabs underlined in the accent.

signal closed

## The time of day and weather the host asks for in a new battle (the menu, the
## lobby, host setup), and what each is called. Mid-battle only god mode and the
## console's weather change it, for everyone (World.set_mood).
const MOODS := ["random", "day", "golden", "dawn", "dusk", "overcast", "hazy", "night", "rain", "rain_dusk", "rain_night", "snow", "sandstorm"]
const MOOD_NAMES := ["Random each battle", "Midday", "Golden hour", "Dawn", "Dusk", "Overcast", "Hazy", "Night", "Rain & thunder", "Rain at dusk", "Rain at night", "Snow", "Sandstorm"]
const RES_NAMES := ["1280 x 720", "1600 x 900", "1920 x 1080", "2560 x 1440", "3840 x 2160"]

var _rows := {}  # key -> control
var _presets: UiSeg
var _syncing := false
var _tab := "graphics"
var _stack: Control
var _pages := {}
var _tab_btns := {}
var _presets_row: Control  # the quality presets (not on the Controls page, where they mean nothing)


static func create_overlay(parent: Control) -> SettingsPanel:
	var panel := SettingsPanel.new()
	panel.hide()
	panel.closed.connect(panel.hide)
	parent.add_child(panel)
	UiKit.fit_center(panel, Vector2(700, 600))
	return panel


## The weathers a battle can be turned to mid-battle (every mood but random).
static func weathers() -> Array:
	return MOODS.slice(1)


static func weather_name(m: String) -> String:
	var i := MOODS.find(m)
	return String(MOOD_NAMES[i]) if i >= 0 else m.capitalize()


func _ready() -> void:
	theme = UiKit.theme()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	_build_title(vb)
	_build_presets(vb)
	_build_tabs(vb)
	_build_stack(vb)
	_show_tab("graphics")
	Settings.changed.connect(_sync)
	# a new window size changes how far the interface can grow
	get_viewport().size_changed.connect(_sync)
	visibility_changed.connect(func() -> void:
		if visible:
			_sync())


## The heading, and Done.
func _build_title(vb: VBoxContainer) -> void:
	var title := HBoxContainer.new()
	vb.add_child(title)
	var tl := UiKit.caps("Settings", 18, UiKit.TEXT, 600, 2)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(tl)
	var close := UiKit.button("Done", "secondary", 90, 30)
	close.pressed.connect(func() -> void: closed.emit())
	title.add_child(close)


## The quality presets, whether the settings are custom, and Detect (the
## preset this computer suggests, checked again in the next battle).
func _build_presets(vb: VBoxContainer) -> void:
	var pr := HBoxContainer.new()
	_presets_row = pr
	pr.add_theme_constant_override("separation", 14)
	vb.add_child(pr)
	var ql := UiKit.caps("Quality", 11, UiKit.FAINT)
	ql.custom_minimum_size = Vector2(70, 0)
	pr.add_child(ql)
	_presets = UiSeg.make(["Low", "Medium", "High", "Ultra", "Cinematic"], -1)
	_presets.set_tooltip("Cinematic is Ultra with all of the cinematic lighting on top: for a fast graphics card, screenshots and replays.")
	_presets.changed.connect(func(i: int) -> void: Settings.apply_preset(Settings.PRESET_KEYS[i]); _chose(); _sync())
	pr.add_child(_presets)
	var custom := UiKit.mono_label("", 11, UiKit.WARN)
	custom.name = "Custom"
	pr.add_child(custom)
	var detect := UiKit.button("Detect", "secondary", 80, 26)
	detect.focus_mode = Control.FOCUS_ALL
	detect.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 0, UiKit.TEXT, 2, 0.0))
	detect.tooltip_text = "Pick the preset for this computer: a guess from its graphics chip and screen now, checked against the frame rate in your next battle."
	detect.pressed.connect(func() -> void: GraphicsTuner.detect(); _sync())
	pr.add_child(detect)
	var auto := UiKit.mono_label("", 11, UiKit.FAINT)
	auto.name = "Auto"
	pr.add_child(auto)


## The tabs: capitals, the open one underlined in the accent.
func _build_tabs(vb: VBoxContainer) -> void:
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 18)
	vb.add_child(tabs)
	var on := UiKit.underline(UiKit.ACCENT, 2.0, 6.0)
	var off := UiKit.bare()
	off.content_margin_left = 2
	off.content_margin_right = 2
	off.content_margin_top = 6
	off.content_margin_bottom = 6
	for t: Variant in [["graphics", "Graphics"], ["lighting", "Lighting & Look"], ["display", "Display"], ["interface", "Interface"], ["controls", "Controls"], ["audio", "Audio"]]:
		var b2 := Button.new()
		b2.text = String(t[1]).to_upper()
		b2.toggle_mode = true
		b2.focus_mode = Control.FOCUS_NONE
		b2.add_theme_font_override("font", UiKit.cond(600, 1))
		b2.add_theme_font_size_override("font_size", 12)
		for st: String in ["normal", "hover", "disabled", "focus"]:
			b2.add_theme_stylebox_override(st, off)
		b2.add_theme_stylebox_override("pressed", on)
		b2.add_theme_stylebox_override("hover_pressed", on)
		b2.add_theme_color_override("font_color", UiKit.FAINT)
		b2.add_theme_color_override("font_hover_color", UiKit.TEXT)
		b2.add_theme_color_override("font_pressed_color", UiKit.ACCENT)
		b2.add_theme_color_override("font_hover_pressed_color", UiKit.ACCENT)
		var key: String = t[0]
		b2.pressed.connect(func() -> void: _show_tab(key))
		tabs.add_child(b2)
		_tab_btns[key] = b2


## A rule, then the space the open tab's page fills.
func _build_stack(vb: VBoxContainer) -> void:
	var sep := ColorRect.new()
	sep.color = UiKit.LINE
	sep.custom_minimum_size = Vector2(0, 1)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)
	_stack = Control.new()
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stack.custom_minimum_size = Vector2(0, 200)  # the pages scroll when the window is short
	vb.add_child(_stack)


func _tab_rows(key: String) -> Array:
	match key:
		"graphics":
			return [
				["head", "", "Detail"],
				["option", "shadows", "Shadow quality", SettingOptions.LABELS.shadows, "Sun shadow resolution, cascades and softness."],
				["check", "shadow_fit", "Adaptive shadows", null, "Fits the sun's shadows to the ground the camera can see, so close in they are several times sharper. Costs next to nothing."],
				["option", "light_shadows", "Shadows from fire and flares", SettingOptions.LABELS.light_shadows, "Explosions, burning wrecks, illumination flares and street lamps throw moving shadows: the two or six nearest the camera. By night the nearest lit windows throw their own shape onto the street, and the nearest headlights shadow the road. Each one costs a little."],
				["option", "aniso", "Texture filtering", SettingOptions.LABELS.aniso, "Anisotropic filtering keeps ground textures crisp at a glancing angle."],
				["option", "lod", "View distance / detail", SettingOptions.LABELS.lod, "How far away models keep their full detail. Near also hides distant scenery forests."],
				["option", "grass", "Vegetation", SettingOptions.LABELS.grass, "Swaying grass blades across the battlefield."],
				["option", "wildlife", "Wildlife", SettingOptions.LABELS.wildlife, "Birds feeding in the fields and wheeling overhead, rats in town, hares, fish, ducks and dolphins, all taking fright at the fighting. Only round the camera; turn it down or off if it costs you frames."],
				["option", "effects", "Effects quality", SettingOptions.LABELS.effects, "Particles per explosion, smoke density, debris."],
				["option", "mountain_clouds", "Mountain clouds", SettingOptions.LABELS.mountain_clouds, "Cloud banks above distant ranges. Higher settings sample more detail; Off removes the banks. Independent of volumetric fog."],
				["option", "water", "Water quality", SettingOptions.LABELS.water, "Waves, reflections and the bed seen through the water. Low skips the see-through water, the costly part; High adds banks, trees, bridges and boats mirrored in the water, light dancing on the shallows and foam streaks in a blow; Ultra a finer swell and longer reflections."],
				["check", "decals", "Scorch marks & craters", null, "Burn marks left by explosions."],
				["check", "ragdolls", "Ragdoll physics", null, "The dead fall, tumble and are thrown by blasts under real physics; thrown earth and rubble bounce and roll."],
				["head", "", "Lighting"],
				["check", "ssao", "Ambient occlusion", null, "Contact shadows in corners, under soldiers and around sandbags."],
				["option", "ao_q", "Ambient occlusion quality", SettingOptions.LABELS.ao_q, "More samples, less noise."],
				["check", "ssil", "Indirect light", null, "Light bouncing off nearby surfaces (screen-space)."],
				["option", "light_probes", "Light probes", SettingOptions.LABELS.light_probes, "A grid of probes over the battlefield works out how much sky every street, room and trench can see, and how much sunlight the walls and ground round it throw back: shaded streets, dim rooms lit from their windows, warm light off a sunlit wall. Updated as buildings fall and shells dig craters. Low keeps only the shade from the sky."],
				["option", "ssgi", "Bounce light", SettingOptions.LABELS.ssgi, "Sunlight thrown back off walls, roofs and roads lights what faces them in their colours: a sunlit brick wall warms the street, a white house brightens the alley beside it, light through a breach fills the room. High casts more rays, for less grain."],
				["check", "gi", "Global illumination", null, "SDFGI: full bounced lighting. Expensive."],
				["check", "phys_sky", "Physical sky", null, "At golden hour, dawn, dusk and in haze the sky is worked out from how sunlight scatters in the air: deep blue overhead, a reddened sun, the earth's shadow rising at dusk. The sky lights the battlefield too, so shade turns sky-blue while the sunlit side glows."],
				["check", "vol_clouds", "Volumetric clouds", null, "Clouds with depth instead of a painted layer: cumulus heaped up a kilometre and more over the battle, bright on their sunlit tops, dark underneath and rimmed with silver against the sun, coloured by a low sun at golden hour and dusk, a dark ragged deck in the rain. Their shadows cross the field under them. Drawn at a quarter of the resolution: a fraction of a millisecond, and only while the sky is in view."],
				["check", "terrain_reflections", "Mountain reflections", null, "Cached distant terrain reflected in water. Does not reflect moving units; approximate near shorelines."],
				["check", "alpine_haze", "Distance haze", null, "Stronger atmospheric depth toward the horizon, in the sky's colour."],
				["check", "cloud_shadows", "Cloud shadows on everything", null, "The drifting shade of the clouds falls on soldiers, vehicles, buildings, trees and roads as well as the ground, taking their sunlight but not the sky's, so nothing stays sunlit in it. Off, only the ground, grass and bushes darken."],
				["check", "contact_shadows", "Contact shadows", null, "Sharp little shadows where things meet the ground and each other, too fine for the sun's shadow map: under boots, bollards, kerbs, sandbags and tufts of grass, so nothing looks pasted on. Needs Cloud shadows on everything."],
				["check", "ssr", "Screen-space reflections", null, "Puddles and wet ground reflect fire, flares and the sky."],
				["check", "vol_fog", "Volumetric fog & smoke", null, "Light shafts, haze and smoke screens you can't see through."],
				["head", "", "Anti-aliasing & upscaling"],
				["option", "aa", "Anti-aliasing", SettingOptions.LABELS.aa, "MSAA + SMAA keeps textures sharp; TAA is smoother but smears in motion. High and above leave this off and let FSR 2 (the upscaler, at 100%) do it: steadiest grass, wires and edges while the camera moves."],
				["option", "upscaler", "Upscaler", SettingOptions.upscaler_labels(Settings.metalfx()), "FSR 1 upscales when render scale is below 100%. FSR 2 is temporal: sharpest, with its own anti-aliasing. (On a Mac, Apple's MetalFX takes FSR 1's place, at a fraction of the cost.)"],
				["slider", "scale", "Render scale", [0.5, 1.0, 0.05], "Below 100% renders fewer pixels and upscales them."],
				["check", "dyn_res", "Dynamic resolution", null, "While the graphics card can't keep up with the frame rate, the scene is drawn at a lower render scale (down to 50%) and upscaled, and the scale climbs back to Render scale as it catches up. Only the graphics card's own time counts, so a busy battle on a slow processor isn't blurred for nothing."],
				["slider", "sharpen", "Sharpening", [0.0, 1.0, 0.05], "FSR sharpening strength."],
			]
		"lighting":
			return [
				["head", "", "Look"],
				["check", "time_passes", "Time passes", null, "The light moves on as the battle goes: the sun crosses the sky and one time of day turns into the next, dawn into midday, golden hour into dusk and then night in about forty minutes. Rain, overcast and haze hold. Everyone in a battle who has it on sees the same sky."],
				["option", "look", "Colour grading", SettingOptions.LABELS.look, "The film look laid over the scene."],
				["option", "tonemap", "Tonemapper", SettingOptions.LABELS.tonemap, "How bright highlights (fire, sun) roll off."],
				["slider", "brightness", "Brightness", [0.6, 1.5, 0.05], "Overall exposure."],
				["slider", "contrast", "Contrast", [0.8, 1.25, 0.01], ""],
				["check", "glow", "Bloom", null, "Glow around fire, muzzle flashes and the sun."],
				["check", "post", "Film grain & vignette", null, "A subtle camera look."],
				["check", "dof", "Tilt-shift depth of field", null, "Softly blurs what is far from the camera's focus."],
				["head", "", "Camera and lens"],
				["check", "lens", "Lens flare and glare", null, "Bright lights flare the lens as they would a real camera's: ghosts and a halo mirrored through the centre, streaks, and glare on the dust on the glass."],
				["check", "shafts", "Sun shafts", null, "Rays of light streaming past trees, ridges and smoke that stand against a low sun."],
				["check", "local_exp", "Local exposure", null, "Keeps the detail in deep shade and in bright fire at the same time, as the eye does: a man in a building's shadow stays visible beside a burning wreck."],
				["check", "eye_adapt", "Eye adaptation", null, "The view dims for a flash and recovers after it, and in the dark colours drain towards a cool grey as night vision takes over."],
				["check", "film", "Film look", null, "Bright highlights bleed red into the film (halation), and fine detail is sharpened without halos."],
				["option", "motion_blur", "Motion blur", SettingOptions.LABELS.motion_blur, "What moves fast smears as it would through a camera's open shutter: rotor blades, flung bodies and debris, a jet going over. Objects + camera blurs a quick pan too."],
				["check", "heat_haze", "Heat haze", null, "The air shimmers over fires and burning wrecks, over the engines and exhausts of tanks and helicopters, and for a moment round a blast. With Reduce motion on it holds still."],
			]
		"display":
			return [
				["option", "window", "Window mode", SettingOptions.LABELS.window, ""],
				["option", "resolution", "Window size", RES_NAMES, "Size of the window in windowed mode, kept from one launch to the next. A size too big for the screen fills it instead. The interface grows with the window."],
				["check", "vsync", "VSync", null, "Locks the frame rate to the monitor to avoid tearing."],
				["option", "fps_cap", "Frame rate limit", SettingOptions.LABELS.fps_cap, ""],
				["slider", "fov", "Field of view", [35.0, 75.0, 1.0], "Camera lens angle.", "deg"],
				["option", "perf", "Performance overlay", SettingOptions.LABELS.perf, "From a simple FPS counter to a full breakdown of the frame. Its key (F3 to begin with) cycles it."],
				["check", "ping", "Ping", null, "In a battle, the time a word takes to reach the host and come back, beside the frame rate. LOCAL is a solo battle's own simulation on this computer, HOST a battle you host. A lag warning and a notice if the host stops answering show whether or not this is on."],
			]
		"interface":
			return [
				["option", "ui_theme", "Theme", UiKit.theme_names(), "The interface's colours, and the colours the living map behind the menus turns through. Field Brass is the original; Night Vision, Thermal, Arctic and Dusk look at the war through other eyes."],
				["slider", "ui_scale", "Interface scale", [Settings.UI_SCALE_MIN, 2.0, 0.05], "How big the interface is drawn. At 100% it grows with the window, so it looks the same at any resolution; text and symbols stay sharp at any size. The top of the slider is the largest that still fits this window: a bigger window, or fullscreen, goes further."],
				["note", "ui_note", "", null, ""],
				["check", "labels", "Unit activity labels", null, "Close up: each soldier's name and what he's doing. Further out: a status icon per man."],
				["check", "bubbles", "Speech bubbles", null, "Shouts, radio calls and the men's banter."],
				["check", "hud_hide", "Hide side lists", null, "The order of battle, fire missions and log stay out of sight while you look at the battle; move the cursor to the left or right edge to bring them up. The minimap, the status line and objectives are always shown, and warnings and squads that are newly pinned or broken still show."],
				["check", "hud_calm", "Quiet side panels", null, "With panels shown: the order of battle and the fire missions step back while you look at the battle, and come up as the cursor goes to them."],
				["check", "cover_preview", "Cover preview", null, "Pips under the cursor showing the cover each man will take (green heavy, yellow light, red exposed)."],
				["check", "adviser", "Adviser", null, "In Play vs AI: suggested objectives (the nearest towns to take) and a quiet word when supply sits unspent, squads stand idle or a FOB is under attack. It stops suggesting once you hold a few towns."],
				["check", "coop_show", "Co-commanders' views and cursors", null, "In co-op: where the other commanders on your side are looking, their cursors, what they've selected and what they're lining up, in their colours. (Pings and the Command Net show either way.)"],
				["check", "reduce_motion", "Reduce motion", null, "Panels cut straight in instead of typing or counting on, and warnings don't flicker."],
				["head", "", "Camera"],
				["option", "mmb_mode", "Middle mouse drag", SettingOptions.LABELS.mmb_mode, "What dragging with the middle mouse button does. Holding Alt does the other."],
				["check", "zoom_cursor", "Zoom toward the cursor", null, "The mouse wheel zooms in on whatever is under the cursor. Off: on the middle of the screen."],
				["option", "scroll_mode", "Two-finger scroll", SettingOptions.LABELS.scroll_mode, "What scrolling with two fingers on a trackpad or a Magic Mouse does. Pinching zooms either way, and holding Option turns and tilts the view instead."],
				["check", "edge_pan", "Edge scrolling", null, "Pan the camera with the mouse at the screen edge."],
				["check", "trackpad_tools", "Trackpad tools", null, "For playing on a trackpad with no keyboard: a column of buttons beside the map for what the keys do (back out and the menu, turning the view, Shift and Option held for you, the order of battle, research), and the control groups as chips you click. At a vehicle's controls or on foot, pinch to zoom the sight, pinch in hard for the other actions and the way back to the map, and slide two fingers to drive or walk."],
				["slider", "cam_speed", "Camera speed", [0.5, 2.0, 0.05], "Hold the pan-faster key (Shift to begin with, see Controls) to go two and a half times as fast."],
				["check", "shake", "Camera shake", null, "Explosions shake the camera."],
				["head", "", "At the controls and on foot"],
				["slider", "fov_fps", "First-person field of view", [50.0, 90.0, 1.0], "How wide you see through your commander's eyes: up and down (62° is about 95° across a wide screen). Aiming and scopes narrow it from there.", "deg"],
				["slider", "look_sens", "Mouse look sensitivity", [0.25, 3.0, 0.05], "How far the view turns for the mouse, on foot and at a vehicle's controls. It turns slower as a sight or scope magnifies, so a target stays as easy to hold."],
				["check", "look_invert", "Invert mouse look", null, "Mouse forward looks down, as a pilot's stick."],
				["head", "", "Minimap"],
				["option", "minimap_size", "Minimap size", SettingOptions.LABELS.minimap_size, ""],
				["check", "minimap_rotate", "Turn with the camera", null, "The minimap turns so that the way the camera faces is always up. Off: north is always up."],
				["head", "", "Online"],
				["check", "error_reports", "Send error reports", null, "When something goes wrong in the game, or it crashes, tell the developers what failed and where: the game's version, your system and graphics card, and how smoothly the game ran in the minutes before. Never your name, account, files or address."],
				["check", "perf_reports", "Send performance reports", null, "After each battle, tell the developers how smoothly it ran: frame times, stutters and what caused them, your graphics settings, screen size, processor and graphics card. Never your name, account, files or address."],
			]
		"audio":
			return [
				["head", "", "Volume"],
				["slider", "volume", "Master", [0.0, 1.0, 0.05], "Everything at once."],
				["slider", "vol_music", "Music", [0.0, 1.0, 0.05], "The theme in the menus and the score under the fighting."],
				["slider", "vol_effects", "Effects", [0.0, 1.0, 0.05], "Gunfire, explosions, engines and aircraft."],
				["slider", "vol_ambience", "Ambience", [0.0, 1.0, 0.05], "Wind, rain and thunder, and the distant battle."],
				["slider", "vol_ui", "Interface", [0.0, 1.0, 0.05], "Clicks, and the radio chimes when objectives change."],
				["head", "", "Options"],
				["check", "battle_music", "Music in battle", null, "Off: music only in the menus."],
				["check", "mute_bg", "Mute in the background", null, "Silence the game while another window has the focus."],
			]
	return []


## What the browser build can't do: its renderer (WebGL 2) has no
## screen-space lighting, upscaling or depth of field, and no compositor for
## the camera and lens passes; marching the physical sky and shadowing fires
## would cost a browser too much; and the page decides the game's size and
## when it draws.
const NOT_ON_WEB := ["ssao", "ao_q", "ssil", "ssgi", "gi", "ssr", "vol_fog", "upscaler", "dyn_res", "sharpen", "dof", "resolution", "vsync",
	"light_shadows", "contact_shadows", "phys_sky", "vol_clouds", "lens", "shafts", "local_exp", "eye_adapt", "film", "heat_haze", "motion_blur"]
## Settings only a Mac has a use for: elsewhere a trackpad scrolls like a wheel.
const ONLY_ON_MAC := ["scroll_mode"]


static func _for_web(rows: Array) -> Array:
	var out := []
	for r: Variant in rows:
		if String(r[1]) in NOT_ON_WEB:
			continue
		if r[0] == "head" and not out.is_empty() and out.back()[0] == "head":
			out.pop_back()  # a heading with nothing left under it
		out.append(r)
	if not out.is_empty() and out.back()[0] == "head":
		out.pop_back()
	return out


func _page(parent: Control, rows: Array) -> Control:
	if OS.has_feature("web"):
		rows = _for_web(rows)
	if OS.get_name() != "macOS":
		rows = rows.filter(func(r: Array) -> bool: return not (String(r[1]) in ONLY_ON_MAC))
	var sc := ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(g)
	for r: Variant in rows:
		var kind: String = r[0]
		var key: String = r[1]
		if kind == "head":
			_heading(g, String(r[2]))
			continue
		if kind == "note":
			_rows[key] = _note(g)
			continue
		g.add_child(_row_label(r))
		var c: Control
		match kind:
			"option":
				c = _option(key, r[3])
			"check":
				c = _check(key)
			"slider":
				c = _slider(key, r)
		if c is UiSeg:
			(c as UiSeg).set_tooltip(r[4])
		else:
			c.tooltip_text = r[4]
		g.add_child(c)
		_rows[key] = c
	return sc


## A row's name, in capitals, its tip on hover.
static func _row_label(r: Array) -> Label:
	var lbl := UiKit.caps(r[2], 12, UiKit.DIM)
	lbl.custom_minimum_size = Vector2(250, 26)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.tooltip_text = r[4]
	lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	return lbl


## A choice: a row of segments when its items are short, else a drop-down.
func _option(key: String, items: Array) -> Control:
	var pick := func(i: int) -> void: _apply(key, UiKit.THEME_KEYS[i] if key == "ui_theme" else i)
	if _short(items):
		var sg := UiSeg.make(items, -1)
		sg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		sg.changed.connect(pick)
		return sg
	var ob := OptionButton.new()
	for item: Variant in items:
		ob.add_item(item)
	ob.custom_minimum_size = Vector2(240, 28)
	ob.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ob.item_selected.connect(pick)
	return ob


## On or off, as two segments.
func _check(key: String) -> Control:
	var cb := UiSeg.make(["Off", "On"], -1)
	cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cb.changed.connect(func(i: int) -> void: _apply(key, i == 1))
	cb.set_meta("check", true)
	return cb


## A slider with its value beside it (in degrees when the row says "deg").
func _slider(key: String, r: Array) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	var sl := UiSteps.new()
	sl.min_value = r[3][0]
	sl.max_value = r[3][1]
	sl.step = r[3][2]
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vl := UiKit.mono_label("", 12, UiKit.TEXT)
	vl.custom_minimum_size = Vector2(46, 0)
	var deg: bool = r.size() > 5 and r[5] == "deg"
	hb.set_meta("deg", deg)
	sl.value_changed.connect(func(v: Variant) -> void:
		vl.text = _slider_text(v, deg)
		if not sl.has_meta("held"):
			_apply(key, v))
	if key == "ui_scale":
		# this panel is redrawn at the new scale too: apply it when the
		# slider is let go, or it would slide out from under the mouse
		sl.drag_started.connect(func() -> void: sl.set_meta("held", true))
		sl.drag_ended.connect(func(_changed: bool) -> void: sl.remove_meta("held"); _apply(key, sl.value))
	hb.add_child(sl)
	hb.add_child(vl)
	hb.set_meta("slider", sl)
	hb.set_meta("val", vl)
	return hb


## A section heading across both columns: its name in faint capitals and a
## rule running on from it.
static func _heading(g: GridContainer, text: String) -> void:
	var hl := UiKit.caps(text, 11, UiKit.FAINT)
	hl.custom_minimum_size = Vector2(0, 30)
	hl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	g.add_child(hl)
	var rule := VBoxContainer.new()
	rule.alignment = BoxContainer.ALIGNMENT_END
	var line := ColorRect.new()
	line.color = UiKit.LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.add_child(line)
	rule.add_child(UiKit.spacer(6))
	g.add_child(rule)


## A quiet line under the setting above it (shown when it has something to
## say), with an empty cell before it in the label column.
static func _note(g: GridContainer) -> Label:
	var gap := Control.new()
	g.add_child(gap)
	var nl := UiKit.label("", 12, UiKit.FAINT)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.custom_minimum_size = Vector2(220, 0)
	nl.set_meta("gap", gap)
	g.add_child(nl)
	return nl


## A slider's value as shown beside it: degrees, or a percentage.
static func _slider_text(v: float, deg: bool) -> String:
	return ("%d°" % int(v)) if deg else "%d%%" % int(round(v * 100.0))


## Whether a choice is short enough to lay out as segments: five or fewer,
## and narrow enough to sit beside its label.
static func _short(items: Array) -> bool:
	if items.size() > 5:
		return false
	var w := 0.0
	for it: Variant in items:
		w += UiKit.caps_w(String(it), 11) + 21.0
	return w <= 400.0


func _show_tab(key: String) -> void:
	if not _tab_btns.has(key):
		return
	if not _pages.has(key):
		if key == "controls":
			var controls := ControlsPage.new()
			controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_stack.add_child(controls)
			_pages[key] = controls
		else:
			_pages[key] = _page(_stack, _tab_rows(key))
		_sync()
	_tab = key
	for k: Variant in _pages:
		_pages[k].visible = k == key
		_tab_btns[k].button_pressed = k == key
	if _presets_row:
		_presets_row.visible = key != "controls"


func _apply(key: String, v: Variant) -> void:
	if _syncing:
		return
	Settings.set_v(key, v)
	if Settings.PRESETS.low.has(key):
		_chose()


## The player has chosen their graphics: the automatic check stands aside.
func _chose() -> void:
	if int(Settings.get_v("auto_graphics")) != GraphicsTuner.OFF:
		Settings.set_v("auto_graphics", GraphicsTuner.OFF)


func _sync() -> void:
	_syncing = true
	_presets.select(Settings.PRESET_KEYS.find(Settings.preset))
	var cl := find_child("Custom", true, false) as Label
	if cl:
		cl.text = "CUSTOM" if Settings.preset == "custom" else ""
	var al := find_child("Auto", true, false) as Label
	if al:
		var st := int(Settings.get_v("auto_graphics"))
		al.text = "CHECKED IN YOUR NEXT BATTLE" if st == GraphicsTuner.TUNE or st == GraphicsTuner.LOWER else ""
	for key: Variant in _rows:
		var c: Control = _rows[key]
		var v: Variant = Settings.get_v(key)
		if c is OptionButton or (c is UiSeg and not c.has_meta("check")):
			var i := maxi(0, UiKit.THEME_KEYS.find(String(v))) if key == "ui_theme" else int(v)
			if c is OptionButton:
				(c as OptionButton).select(i)
			else:
				(c as UiSeg).select(i)
		elif c is UiSeg:
			(c as UiSeg).select(1 if bool(v) else 0)
		elif c.has_meta("slider"):
			var sl: UiSteps = c.get_meta("slider")
			if key == "ui_scale":
				sl.max_value = Settings.ui_scale_max()  # as far as this window allows
			sl.value = float(v)
			# degrees read the setting as stored, percentages the slider's snapped value
			var deg: bool = c.get_meta("deg", false)
			(c.get_meta("val") as Label).text = _slider_text(float(v) if deg else sl.value, deg)
		elif key == "ui_note":
			# in the menus a big scale stops where they fill the window: say so,
			# or the slider looks as if it does nothing
			var big: bool = Settings.ui_menu and Settings.ui_factor() < Settings.ui_base() * float(Settings.get_v("ui_scale")) - 0.01
			c.text = "The menus already fill the window. The battle interface is drawn at this size." if big else ""
			c.visible = big
			(c.get_meta("gap") as Control).visible = big
	_syncing = false
