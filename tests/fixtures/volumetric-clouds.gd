extends Node
## Volumetric clouds (VolumetricClouds) go in and out of the real Atmosphere's
## skies cleanly: switched on, the painted and the physical sky take the copy
## of their shader with the clouds (and keep every colour they had), the flat
## cloud layer goes, the dome the clouds are drawn into (CloudDome) is made and
## drawn strip by strip, each mood lights its own slab, midday trades its
## photograph for a sky the clouds can stand in, and the cloud shadows spread
## to the clouds' size; switched off, every sky has its own shader back, the
## flat layer returns, the dome is gone and the shadows shrink to what they
## were. Photo mode's
## own choice works over the setting. The injected shader keeps its sky drawing
## whole. Windowed (not --headless) it also draws a few frames of each, so a
## shader that doesn't compile shows as a SHADER ERROR.

class Field extends World:
	func _ready() -> void:
		has_view = true
		set_process(false)
		set_physics_process(false)


var failures := 0
var checks := 0
var _field: Field


func _check(what: String, ok: bool, detail := "") -> void:
	checks += 1
	if not ok:
		failures += 1
		print("VOLUMETRIC_CLOUDS FAIL: %s %s" % [what, detail])


func _ready() -> void:
	Settings.no_save = true
	_check_settings()
	_check_inject()
	_check_cover()
	await _check_toggle()
	if failures == 0:
		print("VOLUMETRIC_CLOUDS passed (%d checks)" % checks)
	get_tree().quit(1 if failures > 0 else 0)


## On in Cinematic only, offered in photo mode, kept from the browser.
func _check_settings() -> void:
	for p in Settings.PRESETS:
		_check("the %s preset says" % p, Settings.PRESETS[p].has("vol_clouds"))
		_check("%s: on only in Cinematic" % p, bool(Settings.PRESETS[p].vol_clouds) == (p == "cinematic"))
	_check("a saved setup from before takes its preset's", Settings.CINEMATIC_KEYS.has("vol_clouds"))
	_check("off by default", Settings.v.vol_clouds == false)
	_check("photo mode offers it", PhotoMode.LENS_KEYS.has("vol_clouds"))
	_check("not in the browser", SettingsPanel.NOT_ON_WEB.has("vol_clouds"))
	for m in Atmosphere.MOODS:
		_check("%s has its slab of cloud" % m, VolumetricClouds.LAYERS.has(m))
		var l: Array = VolumetricClouds.LAYERS.get(m, [])
		_check("%s: a cloud base over the hills and a slab of some thickness" % m, l.size() == 8 and float(l[0]) >= 600.0 and float(l[1]) >= 400.0)
		_check("%s has its high cloud" % m, (VolumetricClouds.HIGH.get(m, []) as Array).size() == 5)
	# the daily round: the cloud base climbs from the damp of dawn through the afternoon, and the sun's heat that heaps
	# cumulus up is gone by dusk; rain is under the weather a fine day only has on its horizon
	var lay := VolumetricClouds.LAYERS
	_check("the cloud base climbs through the day", float(lay.dawn[0]) < float(lay.day[0]) and float(lay.day[0]) < float(lay.golden[0]))
	_check("cumulus heap up by day and flatten by dusk and night", float(lay.day[3]) > float(lay.dusk[3]) and float(lay.dusk[3]) > float(lay.night[3]))
	_check("rain is under the weather a fine day sees coming", float(VolumetricClouds.HIGH.rain[4]) >= 1.0 and float(VolumetricClouds.HIGH.day[4]) < 0.3)


## The injected sky keeps its own drawing whole, with the clouds laid over it
## last: read from the dome, never marched in the sky itself.
func _check_inject() -> void:
	for code: String in [Atmosphere.with_photo(Atmosphere.SKY_SHADER), PhysicalSky.base_shader().code]:
		var out := VolumetricClouds.inject(code)
		_check("the sky reads the dome, and marches nothing", out.contains("vc_dome") and not out.contains("vol_clouds(") and not out.contains("use_half_res_pass"))
		_check("braces balance", out.count("{") == out.count("}"), "%d / %d" % [out.count("{"), out.count("}")])
		_check("the clouds go over the finished sky", out.find("col = col * vcf.a + vcf.rgb;") < out.rfind("COLOR = col;"))
		_check("the sky's own drawing is all there", out.contains(code.substr(code.find("{", code.find("void sky()")) + 1, 200)))
		_check("no render_mode added", out.count("render_mode") == code.count("render_mode"))
	var march := VolumetricClouds.dome_shader().code
	_check("the dome's shader has the march", march.contains("vol_clouds(") and march.begins_with("shader_type canvas_item;"))
	_check("the dome's braces balance", march.count("{") == march.count("}"))
	_check("the low cloud and the high lie in the one order of weather", march.contains("vc_system(xz") and VolumetricClouds.inject(PhysicalSky.base_shader().code).contains("vc_system(at"))


## The pattern the clouds read is the shadows' own, softened and a quarter the size.
func _check_cover() -> void:
	var img := Image.create(64, 64, false, Image.FORMAT_RF)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color(float((x + y) % 2), 0, 0))
	var tex := VolumetricClouds.cover(img)
	_check("a quarter the size", tex.get_width() == 16 and tex.get_height() == 16)
	var v := tex.get_image().get_pixel(5, 7).r
	_check("the grain is gone", absf(v - 0.5) < 0.05, str(v))
	_check("made once", VolumetricClouds.cover(img) == tex)


func _atmosphere(mood: String) -> Atmosphere:
	if _field == null:
		_field = Field.new()
		_field.srv = true
		add_child(_field)
	_field.settings = {"seed": 3, "mood": mood}
	var atmo := Atmosphere.new()
	atmo.world = _field
	atmo.mood = mood
	atmo._d = Atmosphere.MOODS[mood]
	atmo.weights = {mood: 1.0}
	atmo._clock_start = mood
	atmo.biome_img = Image.create(256, 256, false, Image.FORMAT_RF)
	atmo.ground_mat = ShaderMaterial.new()
	atmo.road_mat = ShaderMaterial.new()
	atmo._build_env()
	atmo._build_post()
	atmo.set_process(false)
	_field.add_child(atmo)
	_field.atmo = atmo
	return atmo


func _frames(n: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in n:
		await RenderingServer.frame_post_draw


func _check_toggle() -> void:
	var supported := VolumetricClouds.supported()
	_check("the desktop renderer can draw them", supported or DisplayServer.get_name() == "headless" or OS.has_feature("web"))
	for phys in [false, true]:
		Settings.v.phys_sky = phys
		for mood in ["day", "golden", "dusk", "rain", "night"]:
			Settings.v.vol_clouds = false
			var a := _atmosphere(mood)
			var sky0: ShaderMaterial = a.env.sky.sky_material
			var shader0 := sky0.shader
			var zenith: Variant = a.sky_mat.get_shader_parameter("zenith")
			await _frames(2)
			Settings.v.vol_clouds = true
			a._apply_cinematic()
			for i in 3:
				if a._dome:
					a._dome.step(Vector3(0.0, 60.0, 0.0), true, 0.016)
				await _frames(1)
			var on: ShaderMaterial = a.env.sky.sky_material
			var what := "%s (Physical sky %s)" % [mood, phys]
			if not supported:
				_check("%s: nothing changes where they can't be drawn" % what, on == sky0 and on.shader == shader0 and not a._vc_on)
			else:
				_check("%s: on" % what, a._vc_on and float(on.get_shader_parameter("vc_on")) == 1.0)
				_check("%s: the sky's shader with the clouds" % what, on.shader.code.contains("vc_clouds("))
				_check("%s: the flat layer gone" % what, float(on.get_shader_parameter("flat_clouds")) == 0.0)
				_check("%s: the dome is there, and the sky reads it" % what, a._dome != null and on.get_shader_parameter("vc_dome") == a._dome.get_texture())
				_check("%s: its own high cloud" % what, on.get_shader_parameter("vc_high_k") == Vector4(VolumetricClouds.HIGH[mood][0], VolumetricClouds.HIGH[mood][1],
					VolumetricClouds.HIGH[mood][2], VolumetricClouds.HIGH[mood][3]))
				_check("%s: no photograph to stand them in" % what, on != a._photo_sky)
				_check("%s: its own slab" % what, a._dome.params.vc_layer == Vector4(VolumetricClouds.LAYERS[mood][0], VolumetricClouds.LAYERS[mood][1],
					VolumetricClouds.LAYERS[mood][2], VolumetricClouds.LAYERS[mood][3]))
				_check("%s: the painted sky keeps its colours" % what, a.sky_mat.get_shader_parameter("zenith") == zenith)
				_check("%s: the shadows spread to the clouds' size" % what, is_equal_approx(CloudShadow._spread, VolumetricClouds.SPREAD))
			Settings.v.vol_clouds = false
			a._apply_cinematic()
			await _frames(2)
			var off: ShaderMaterial = a.env.sky.sky_material
			_check("%s: off again, the same sky as before" % what, off == sky0 and off.shader == shader0, "%s %s" % [off, off.shader])
			_check("%s: off again, the flat layer back" % what, off.get_shader_parameter("flat_clouds") == null or float(off.get_shader_parameter("flat_clouds")) == 1.0)
			_check("%s: off again, the shadows as they were" % what, is_equal_approx(CloudShadow._spread, 1.0) and not a._vc_on)
			_check("%s: off again, no dome" % what, a._dome == null)
			# photo mode's own choice, over the setting
			a.look_override = {"vol_clouds": true}
			a._apply_cinematic()
			_check("%s: photo mode turns them on" % what, a._vc_on == supported)
			a.look_override = {}
			a._apply_cinematic()
			_check("%s: and off again as it closes" % what, not a._vc_on)
			a._exit_tree()
			a.queue_free()
			await get_tree().process_frame
	Settings.v.phys_sky = false
	CloudShadow.set_spread(1.0)
