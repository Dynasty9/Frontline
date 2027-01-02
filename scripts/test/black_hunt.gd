extends RefCounted
## Finds what puts the picture out after a change of weather.
##   FL_BLACK_HUNT=DIR: changes the weather to FL_BLACK_MOOD (overcast) and
##     watches how bright the picture is. Once it has gone black, switches one
##     thing at a time off and on again and writes DIR/hunt.log: a line each
##     with the brightness before, without it, and with it back.
##   FL_BLACK_PROBE=1: instead, takes the mountains' reflection probe away and
##     takes it afresh, TRIES times each of several ways, and counts how often
##     each puts the picture out.
##   FL_BLACK_FACES=1: instead, looks the six ways the mountains' reflection
##     probe looks, again and again through the change, and says which pixels'
##     light isn't a number and where on the ground they are.
##   FL_BLACK_ANYWAY=1: tries the switches though the picture stayed lit.
## Loaded only when a run asks for it: it follows game classes.

const BLACK := 3.0  # mean brightness (0..255) below which the picture counts as out
const TRIES := 8
const SETTLE := 24  # frames a switch is given to show

var _world: Node
var _atmo: Atmosphere
var _vp: Viewport
var _dir := ""
var _log: FileAccess


func start(world: Node, vp: Viewport) -> void:
	_world = world
	_atmo = world.get("atmo")
	_vp = vp
	_dir = OS.get_environment("FL_BLACK_HUNT")
	DirAccess.make_dir_recursive_absolute(_dir)
	_log = FileAccess.open(_dir.path_join("hunt.log"), FileAccess.WRITE)
	await _secs(3.0)
	_say("before %.2f" % _luma())
	_state()
	var mood := OS.get_environment("FL_BLACK_MOOD") if OS.has_environment("FL_BLACK_MOOD") else "overcast"
	if OS.has_environment("FL_BLACK_FACES"):
		await _faces("day, settled")
		_atmo.set_battle_mood(mood)
		for i in 4:
			await _faces("%s, look %d" % [mood, i])
		await _secs(20.0)
		await _faces(mood + ", settled")
		_say("HUNT DONE")
		return
	_atmo.set_battle_mood(mood)
	var black := false
	var was := -100.0
	for i in 10 if OS.has_environment("FL_BLACK_ANYWAY") else 80:
		await _secs(0.5)
		var l := _luma()
		if absf(l - was) > 4.0 or i % 20 == 0:
			_say("%s +%.1fs %.2f lights %s" % [mood, i * 0.5, l, _lit_count()])
			was = l
		if l < BLACK:
			black = true
			break
	_state()
	if OS.has_environment("FL_BLACK_PROBE"):
		await _probe_trials()
		_say("HUNT DONE")
		return
	if not black:
		_say("NEVER BLACK")
		_shot("lit")
		if not OS.has_environment("FL_BLACK_ANYWAY"):
			return
	await _secs(3.0)
	_say("still %.2f" % _luma())
	_shot("black")
	await _views()
	await _own_boxes()
	await _switches()
	_say("HUNT DONE")


func _say(s: String) -> void:
	print("HUNT ", s)
	_log.store_line(s)
	_log.flush()


func _secs(s: float) -> void:
	await _world.get_tree().create_timer(s, true, false, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await _world.get_tree().process_frame


func _luma() -> float:
	var img := _vp.get_texture().get_image()
	img.resize(64, 40, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0
	for y in 40:
		for x in 64:
			sum += img.get_pixel(x, y).get_luminance()
	return sum / 2560.0 * 255.0


func _shot(name: String) -> void:
	_vp.get_texture().get_image().save_png(_dir.path_join(name + ".png"))


func _lights() -> Array[Light3D]:
	var out: Array[Light3D] = []
	for n: Node in _world.get_tree().root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l != null and l.is_visible_in_tree() and l.light_energy > 0.0:
			out.append(l)
	return out


func _lit_count() -> String:
	var n := {}
	for l in _lights():
		var k := "%s%s" % [l.get_class(), "+shadow" if l.shadow_enabled else ""]
		n[k] = int(n.get(k, 0)) + 1
	return str(n)


## What the light is set to, and whether any number of it isn't one.
func _state() -> void:
	var env := _atmo.env
	_say("sun %s %.3f vis %s basis %s | ambient %.3f bg %.3f exposure %.3f fog %s" % [_atmo.sun.light_color, _atmo.sun.light_energy, _atmo.sun.is_visible_in_tree(), _atmo.sun.global_basis, env.ambient_light_energy, env.background_energy_multiplier, env.tonemap_exposure, env.fog_enabled])
	for l in _lights():
		var ok := l.global_transform.is_finite() and is_finite(l.light_energy) and is_finite(l.light_color.r) and is_finite(l.get_param(Light3D.PARAM_RANGE)) and absf(l.global_basis.determinant()) > 1e-6
		if l is SpotLight3D:
			ok = ok and (l as SpotLight3D).spot_angle > 0.01 and (l as SpotLight3D).spot_angle < 89.9
		if not ok:
			_say("BAD LIGHT %s %s e %s range %s angle %s" % [l.get_path(), l.global_transform, l.light_energy, l.get_param(Light3D.PARAM_RANGE), l.get_param(Light3D.PARAM_SPOT_ANGLE)])


## The engine's own views of each buffer.
func _views() -> void:
	var views := {
		"unshaded": Viewport.DEBUG_DRAW_UNSHADED, "lighting": Viewport.DEBUG_DRAW_LIGHTING,
		"normals": Viewport.DEBUG_DRAW_NORMAL_BUFFER, "ssao": Viewport.DEBUG_DRAW_SSAO, "ssil": Viewport.DEBUG_DRAW_SSIL,
		"gi": Viewport.DEBUG_DRAW_GI_BUFFER, "internal": Viewport.DEBUG_DRAW_INTERNAL_BUFFER,
		"shadow_atlas": Viewport.DEBUG_DRAW_SHADOW_ATLAS, "sun_atlas": Viewport.DEBUG_DRAW_DIRECTIONAL_SHADOW_ATLAS,
		"cluster_omni": Viewport.DEBUG_DRAW_CLUSTER_OMNI_LIGHTS, "cluster_spot": Viewport.DEBUG_DRAW_CLUSTER_SPOT_LIGHTS,
	}
	for v: String in views:
		_vp.debug_draw = views[v]
		await _frames(SETTLE)
		_say("view %s %.2f" % [v, _luma()])
		_shot("view_" + v)
	_vp.debug_draw = Viewport.DEBUG_DRAW_DISABLED
	await _frames(SETTLE)
	_say("after views %.2f" % _luma())


## Two plain boxes in front of the camera, one lit by the engine's own
## material and one unlit: whether it is the light that's gone, or our shaders.
func _own_boxes() -> void:
	var cam := _vp.get_camera_3d()
	var made: Array[Node] = []
	for i in 2:
		var b := MeshInstance3D.new()
		b.mesh = BoxMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if i == 0 else BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material_override = m
		cam.add_child(b)
		b.position = Vector3(-1.0 + 2.0 * i, 0.0, -6.0)
		b.rotation = Vector3(0.5, 0.6, 0.0)
		made.append(b)
	await _frames(SETTLE)
	_say("boxes (left lit, right unlit) %.2f" % _luma())
	_shot("boxes")
	for n in made:
		n.queue_free()


const WAYS := {
	"east": Vector3.RIGHT, "west": Vector3.LEFT, "up": Vector3.UP,
	"down": Vector3.DOWN, "south": Vector3.BACK, "north": Vector3.FORWARD,
}


## The six views of the probe, at its size, with its layer alone.
func _faces(when: String) -> void:
	for y: float in [4.0, 150.0]:
		for way: String in WAYS:
			await _face(when, way, y)


func _face(when: String, way: String, y: float) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.world_3d = _vp.find_world_3d()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new()
	cam.fov = 90.0
	cam.near = 0.05
	cam.far = MapDims.SIZE + 1800.0
	cam.cull_mask = 4
	var env := _atmo.env.duplicate() as Environment
	for p: String in ["sdfgi_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "volumetric_fog_enabled", "glow_enabled"]:
		env.set(p, false)
	cam.environment = env
	var fx: CompositorEffect = (load("res://scripts/test/bad_pixels_fx.gd") as GDScript).new()
	cam.compositor = Compositor.new()
	cam.compositor.compositor_effects = [fx]
	view.add_child(cam)
	_world.add_child(view)
	var look: Vector3 = WAYS[way]
	cam.global_transform = Transform3D(Basis.looking_at(look, Vector3.BACK if absf(look.y) > 0.5 else Vector3.DOWN), Vector3(0.0, y, 0.0))
	cam.current = true
	await _frames(8)
	var b: PackedByteArray = fx.get("result")
	if b.size() < 16:
		_say("FACE %s, %s from %.0f m: no answer" % [when, way, y])
	else:
		var nans := b.decode_u32(0)
		var infs := b.decode_u32(4)
		_say("FACE %s, %s from %.0f m: %d not a number, %d infinite, brightest %.1f" % [when, way, y, nans, infs, b.decode_float(8)])
		if nans + infs > 0:
			view.get_texture().get_image().save_png(_dir.path_join(("face %s %s %.0f.png" % [when, way, y]).replace(" ", "_").replace(",", "")))
		for i in 12:
			var at := 16 + i * 16
			if b.decode_float(at + 12) > 0.0:
				var px := Vector2(b.decode_float(at), b.decode_float(at + 4))
				var d := b.decode_float(at + 8)
				# (the renderer keeps depth the other way round, 1 near and 0 far)
				var p := cam.get_camera_projection().inverse() * Vector4((px.x + 0.5) / 128.0 - 1.0, 1.0 - (px.y + 0.5) / 128.0, 1.0 - d * 2.0, 1.0)
				var w := cam.global_transform * (Vector3(p.x, p.y, p.z) / p.w)
				_say("  %s at pixel %s depth %.6f world %s ground %.2f" % ["nan" if b.decode_float(at + 12) < 1.5 else "inf", px, d, w, float(_world.call("ground_y", w))])
	view.queue_free()


## The ground's colour is worked out anew for each mood, and the probe waits for it.
func _baked() -> void:
	await _secs(2.0)
	for i in 240:
		if bool(_atmo.get("_surface_baked")):
			return
		await _secs(0.5)


func _free_probe() -> void:
	var p: Variant = _atmo.get("_terrain_probe")
	if is_instance_valid(p):
		(p as Node).queue_free()
	_atmo.set("_terrain_probe", null)


## The probe taken afresh each way, by the game's own call and then changed
## before it is drawn: as it is, with the sky alone, with the land alone, with
## no lamps, from higher up, and a frame after the old one has gone.
func _probe_trials() -> void:
	await _baked()
	_free_probe()
	await _frames(SETTLE)
	_say("PROBE none: %.2f" % _luma())
	for mood: String in ["", "overcast", "day"]:
		if mood != "":
			_atmo.set_battle_mood(mood)
			await _baked()
		for way: String in ["as it is", "sky alone", "land alone", "no lamps", "high up", "a frame later", "no sun disc"]:
			var out := 0
			var seen := PackedStringArray()
			for i in TRIES:
				if way == "a frame later":
					_free_probe()
					await _frames(3)
				if way == "no sun disc":
					_atmo.sky_mat.set_shader_parameter("sun_disc", 0.0)
				_atmo.call("_update_terrain_probe", true)
				var p: ReflectionProbe = _atmo.get("_terrain_probe")
				if p == null:
					_say("PROBE not made: wanted %s, baked %s" % [Settings.get_v("terrain_reflections"), _atmo.get("_surface_baked")])
					return
				match way:
					"sky alone": p.cull_mask = 0
					"land alone": p.interior = true
					"high up": p.position.y = 150.0
				var lamps: Array = _lights().filter(func(x: Light3D) -> bool: return not x is DirectionalLight3D) if way == "no lamps" else []
				_cull(lamps, 0)
				await _frames(SETTLE)
				var l := _luma()
				_cull(lamps, 0xFFFFFFFF)
				seen.append("%.1f" % l)
				if l < BLACK:
					out += 1
			_say("PROBE %s, %s: black %d of %d (%s)" % [_atmo.mood, way, out, TRIES, " ".join(seen)])
	_free_probe()
	await _frames(SETTLE)
	_say("PROBE none again: %.2f" % _luma())


## One thing off at a time, then back.
func _switches() -> void:
	var env := _atmo.env
	for p: String in ["sdfgi_enabled", "ssao_enabled", "ssil_enabled", "ssr_enabled", "fog_enabled", "volumetric_fog_enabled", "glow_enabled", "adjustment_enabled"]:
		if bool(env.get(p)):
			await _try("env." + p, env.set.bind(p, false), env.set.bind(p, true))
	var comp := _atmo.we.compositor
	if comp != null:
		for fx: CompositorEffect in comp.compositor_effects:
			if fx.enabled:
				await _try("pass " + String((fx.get_script() as Script).resource_path.get_file()), fx.set.bind("enabled", false), fx.set.bind("enabled", true))
	var kinds := {}
	for l in _lights():
		var k := "%s %s%s" % [l.get_parent().name if l.get_parent() != _atmo else l.name, l.get_class(), "+shadow" if l.shadow_enabled else ""]
		if not kinds.has(k):
			kinds[k] = []
		(kinds[k] as Array).append(l)
	for k: String in kinds:
		var ls: Array = kinds[k]
		# (the layers, not visible: the game sets that itself ten times a second)
		await _try("lights %s x%d" % [k, ls.size()], _cull.bind(ls, 0), _cull.bind(ls, 0xFFFFFFFF))
	for g: String in ["contact_shadow_on", "probe_on", "ground_wet", "cloud_shadow"]:
		if ProjectSettings.has_setting("shader_globals/" + g):
			var was: Variant = ProjectSettings.get_setting("shader_globals/" + g)
			_say("global %s exists %s" % [g, was])
	for sub: String in ["WindowLights", "WetLights", "LightProbes"]:
		var n := _world.get_tree().root.find_child(sub, true, false)
		if n != null and n is Node3D:
			await _try("hide " + sub, n.set.bind("visible", false), n.set.bind("visible", true))
	for v: Variant in _world.get_children():
		if not is_instance_valid(v) or (v as Node).is_in_group(&"unit"):
			continue
		var c := v as Node
		if c is Node3D and (c as Node3D).visible and not c is Camera3D and not c.is_ancestor_of(_vp.get_camera_3d()):
			await _try("hide world/%s" % c.name, c.set.bind("visible", false), c.set.bind("visible", true))
	for c: Node in _atmo.get_children():
		if c is Node3D and (c as Node3D).visible and not c is WorldEnvironment:
			await _try("hide atmo/%s" % c.name, c.set.bind("visible", false), c.set.bind("visible", true))
	_atmo.set_battle_mood("day")
	await _secs(6.0)
	_say("back to day %.2f" % _luma())
	_shot("day_again")


func _cull(ls: Array, mask: int) -> void:
	for l: Variant in ls:
		if is_instance_valid(l):
			(l as Light3D).light_cull_mask = mask


func _try(what: String, off: Callable, on: Callable) -> void:
	var a := _luma()
	off.call()
	await _frames(SETTLE)
	var b := _luma()
	if b > BLACK and a < BLACK:
		_shot("cure_" + what.validate_filename().replace(" ", "_"))
	on.call()
	await _frames(SETTLE)
	var c := _luma()
	_say("%s%s: %.2f -> off %.2f -> on %.2f" % ["CURE " if b > BLACK and a < BLACK else "", what, a, b, c])
