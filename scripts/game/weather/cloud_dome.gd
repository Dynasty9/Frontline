class_name CloudDome
extends SubViewport
## The volumetric clouds' picture of the whole sky (VolumetricClouds): the sky
## above the eye unfolded onto a square map, which the sky shader reads.
##
## Marching every ray of the view through the clouds every frame is what they
## cost, and clouds change slowly: so the march is done for the map instead, a
## strip of it a frame (about a second for the whole sky), and the view only
## reads the map, turned for where the eye and the wind have got to since
## (VolumetricClouds.SKY). The map is drawn twice over, one half read while the
## other is drawn, each from one place and one moment so no seam shows between
## strips, and the halves change over when a drawing is whole. While no sky is
## in view (the commander's usual look down at the field) the strips come
## slower still. The cost no longer grows with the size of the screen.

## Texels across the map: some 14 to 20 a degree of sky, between a 1080p
## view's half and full resolution.
const SIZE := 2048
## How many strips a whole drawing of the sky is made in: one a frame, or more
## when frames are slow, so a drawing takes about ROUND seconds.
const STRIPS := 64
const ROUND := 1.0
## With no sky in view, a strip only every so many frames.
const HIDDEN_EVERY := 4

## What the march is given (VolumetricClouds.params): taken up at the start of
## each drawing, so one drawing is all of one light.
var params := {}

var _mat: ShaderMaterial
var _rect: ColorRect
var _front := 1  # the half the sky reads
var _strip := STRIPS  # strips of the other half drawn, or on their way
var _swap := false  # the other half is whole as of the last frame
var _whole := true  # the next drawing all at once (the first; a change of weather)
var _from := Vector4.ZERO
var _wind := Vector4.ZERO
var _tick := 0
var _frame := -1  # the frame the last strip was asked for in
var _drawn := -1  # how many frames had been drawn by then


func _init() -> void:
	size = Vector2i(SIZE, SIZE * 2)
	disable_3d = true
	transparent_bg = true
	use_hdr_2d = true
	gui_disable_input = true
	render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mat = ShaderMaterial.new()
	_mat.shader = VolumetricClouds.dome_shader()
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


## The light and weather for the drawings from now on. A sudden change (another
## mood, not the clock's creep) is drawn all at once, not strip by strip under
## the player's eyes.
func set_params(p: Dictionary) -> void:
	if not params.is_empty():
		var was: Vector4 = params.vc_layer
		var now: Vector4 = p.vc_layer
		var light_was: Vector3 = params.vc_light
		var light_now: Vector3 = p.vc_light
		if absf(was.x - now.x) > 40.0 or absf(was.z - now.z) > 0.04 or light_was.distance_to(light_now) > 0.2 * maxf(light_was.length(), 0.05):
			_whole = true
	params = p


## A frame (`dt` seconds): the next strip of the sky as seen from `eye`.
## `seen`: whether any sky is in view.
func step(eye: Vector3, seen: bool, dt: float) -> void:
	# (one strip a frame: a second asked for before the first is drawn would take its place)
	# (nor may the next while that one still waits: a minimized or covered
	# window skips frames, and strips never drawn stayed black in a sky the map
	# then called whole)
	if Engine.get_process_frames() == _frame or Engine.get_frames_drawn() == _drawn:
		return
	_frame = Engine.get_process_frames()
	_tick += 1
	# FL_DEBUG_VC_FROM=x,y,z draws the dome from there, wherever the eye is: what
	# the sky's reading of a dome drawn from elsewhere is worth
	if OS.has_environment("FL_DEBUG_VC_FROM"):
		var at := OS.get_environment("FL_DEBUG_VC_FROM").split_floats(",")
		if at.size() >= 3:
			eye = Vector3(at[0], at[1], at[2])
	if _swap:
		_swap = false
		_front = 1 - _front
		_publish()
	if _strip >= STRIPS or _whole:
		# a new drawing: from here, at this moment's drift, in this light
		_from = Vector4(eye.x, eye.y, eye.z, 0.0)
		_wind = Vector4(CloudShadow._strength, CloudShadow._offset.x, CloudShadow._offset.y, CloudShadow._scale)
		for k: String in params:
			_mat.set_shader_parameter(k, params[k])
		_mat.set_shader_parameter("vc_eye", _from)
		_mat.set_shader_parameter("cloud_shadow", _wind)
		_strip = 0
	elif not seen and _tick % HIDDEN_EVERY != 0:
		return
	var back := 1 - _front
	if _whole:
		_whole = false
		_rect.position = Vector2(0.0, back * SIZE)
		_rect.size = Vector2(SIZE, SIZE)
		_strip = STRIPS
		# (a viewport inside another is drawn first: the view reads it this very frame)
		_front = back
		_publish()
	else:
		var rows := SIZE / STRIPS
		var n := mini(clampi(roundi(STRIPS * dt / ROUND), 1, 4), STRIPS - _strip)
		_rect.position = Vector2(0.0, back * SIZE + _strip * rows)
		_rect.size = Vector2(SIZE, rows * n)
		_strip += n
		_swap = _strip >= STRIPS
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_drawn = Engine.get_frames_drawn()


func _publish() -> void:
	RenderingServer.global_shader_parameter_set("vc_dome_from", Vector4(_from.x, _from.y, _from.z, float(_front)))
	RenderingServer.global_shader_parameter_set("vc_dome_wind", Vector4(_wind.y, _wind.z, _wind.w, 1.0))
