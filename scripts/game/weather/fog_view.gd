class_name FogView
extends Node3D
## The fog of war as you see it: ground your side can't see right now is drawn
## darker and cooler, on the battlefield and on the minimap, so it's plain at a
## glance what's in sight and what isn't. (What is hidden is the host's
## business - Rules - and enemies out of sight are never sent; this only shows
## where the line runs.)
##
## Each observer contributes a cached terrain horizon to a small off-screen
## map, about 5 m per pixel at the default map size, refreshed four times a
## second. Flat scenarios keep the cheaper soft discs at fifteen updates. A full-screen pass over the 3D
## view finds where each pixel lies on the ground (from the depth buffer) and
## darkens it if that ground is out of sight; aircraft high overhead are left
## alone. The minimap lays a dark copy of the same picture over its map.
##
## The shading is the map's, not the eye's: through the eyes of the player's
## commander, or from a vehicle's seat, there is no map to read. Out of sight
## ground there is simply where his sight ends, and darkening it drew a dark
## stripe along the horizon (the ground and treeline past his reach, between
## the bright field before him and the sky). So the shading fades out as he
## goes into a body or a seat, and back as he comes out to the map. A mission's
## film (MissionScene) has no map to read either: it is shown without.

const N := 256  # the sight map's pixels across
const MARGIN := 128.0  # how far past the map's edge it reaches (m)
const EVERY := 1.0 / 15.0
const EDGE := 1.1  # the soft edge runs from 0.9 to 1.1 of each eye's reach
## What ground out of sight is multiplied by (sRGB: the light before the
## tonemapper, so 0.8 is about two thirds of it), by day and by night. A
## heavier, bluer shade (0.6, 0.62, 0.68: a third of the light) laid a dull
## grey-blue film over most of the field whenever the camera was zoomed out
## past what the men could see; this marks the line as plainly and keeps the
## ground's colour.
const SHADE := Color(0.8, 0.81, 0.85)
const SHADE_NIGHT := Color(0.86, 0.87, 0.9)
## How long the shading takes to fade out going into a body or a seat, and back
## coming out (s).
const PERSON_FADE := 0.35

var world: World
var sight_tex: Texture2D  # white where your side sees, black where it doesn't
var dark_tex: Texture2D  # the same, as darkness: black, alpha 1 out of sight (the minimap)
var active := false
## Photo mode can take the shading off the ground for its picture (only the
## drawing: who sees what is the host's, and stays as it was).
var hidden := false
## A mission's film is showing.
var filmed := false
## How far the view is through someone's eyes (0 the map's camera .. 1 a
## commander's eyes or a vehicle's seat), as it's drawn.
var person := 0.0

var _vp: SubViewport
var _vp_dark: SubViewport
var _eyes: Node2D
var _disc: Texture2D
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _list := PackedVector3Array()
var _observers := PackedVector4Array()
var _visibility_cache := {}
var _terrain_mask: ImageTexture
var _pixel_heights := PackedFloat64Array()
var _terrain_version := -1
var _t := 0.0
var _own: Array = []  # your side's buildings (re-gathered every second, not every update)
var _own_t := 0.0


func _ready() -> void:
	# the sight map: black, with a white disc for every eye
	_vp = SubViewport.new()
	_vp.size = Vector2i(N, N)
	_vp.disable_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.size = Vector2(N, N)
	_vp.add_child(bg)
	_eyes = Node2D.new()
	_eyes.draw.connect(_draw_eyes)
	_vp.add_child(_eyes)
	sight_tex = _vp.get_texture()
	# and turned into darkness for the minimap
	_vp_dark = SubViewport.new()
	_vp_dark.size = Vector2i(N, N)
	_vp_dark.disable_3d = true
	_vp_dark.transparent_bg = true
	_vp_dark.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp_dark)
	var rect := TextureRect.new()
	rect.texture = sight_tex
	rect.size = Vector2(N, N)
	var im := ShaderMaterial.new()
	var ish := Shader.new()
	ish.code = INVERT_SHADER
	im.shader = ish
	rect.material = im
	_vp_dark.add_child(rect)
	dark_tex = _vp_dark.get_texture()
	_disc = _make_disc()
	# the pass over the 3D view
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = MapDims.shader(FOG_SHADER)
	_mat.shader = sh
	_mat.render_priority = Material.RENDER_PRIORITY_MAX  # after the smoke, water and particles: it darkens them too
	_mat.set_shader_parameter("sight_tex", sight_tex)
	_mat.set_shader_parameter("origin", -MapDims.HALF - MARGIN)
	_mat.set_shader_parameter("span", span())
	_mat.set_shader_parameter("deform_tex", world.atmo.deform_tex)
	_mi = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	_mi.mesh = qm
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.extra_cull_margin = 16384.0  # it covers the screen wherever the camera looks
	_mi.visible = false
	add_child(_mi)


## How much ground the sight map covers, across (m).
static func span() -> float:
	return MapDims.SIZE + MARGIN * 2.0


## The part of the sight map that is the battlefield itself (the minimap's).
func map_region() -> Rect2:
	var m := MARGIN / span() * N
	return Rect2(m, m, N - m * 2.0, N - m * 2.0)


## A soft white disc, transparent at the rim and beyond.
func _make_disc() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.9 / EDGE, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 64
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	return gt


func set_filmed(on: bool) -> void:
	filmed = on
	_sync_shown()


func set_hidden(h: bool) -> void:
	hidden = h
	_sync_shown()


## The pass is drawn while there is any shading to draw (it costs a full-screen
## pass even where it changes nothing).
func _sync_shown() -> void:
	if _mi:
		_mi.visible = active and not hidden and not filmed and person < 1.0


## Tells `m` how the shading lies, for something tall that has to answer for
## where it stands and not for the ground behind it (blast_film.gdshader).
func tell(m: ShaderMaterial) -> void:
	m.set_shader_parameter("sight_strength", 1.0 - person if _mi.visible else 0.0)
	m.set_shader_parameter("sight_shade", _mat.get_shader_parameter("shade") if _light_rev >= 0 else SHADE)


## Whether the player here sees the field through someone's eyes: his
## commander's on foot, or from the seat of a vehicle he has.
static func in_person(w: World) -> bool:
	var p := w.pilot
	if p == null:
		return false
	return p.vehicle != null or (p.cview != null and p.cview.s != null)


## The next `person` after dt: towards 1 in person, towards 0 on the map.
static func person_after(now: float, seeing: bool, dt: float) -> float:
	return move_toward(now, 1.0 if seeing else 0.0, dt / PERSON_FADE)


var _light_rev := -1  # the atmosphere's light the shade was last set for


func _process(dt: float) -> void:
	var team := world.view_team
	var on := team >= 0 and team <= 1 and bool(Settings.get_v("lyr_vision"))
	if on != active or (on and world.atmo and world.atmo.light_rev != _light_rev):
		if on != active:
			active = on
			_sync_shown()
			_t = 0.0
		if on and world.atmo:
			_light_rev = world.atmo.light_rev
			# at night the whole field is dark already: out of sight is only a little darker
			var night2 := world.atmo.by_mood({"night": 1.0, "rain_night": 1.0}, 0.0)
			_mat.set_shader_parameter("shade", SHADE.lerp(SHADE_NIGHT, night2) if night2 < 1.0 else SHADE_NIGHT)
	if not on:
		return
	var p := person_after(person, in_person(world), dt)
	if p != person:
		person = p
		_mat.set_shader_parameter("strength", 1.0 - person)
		_sync_shown()
	_t -= dt
	if _t > 0.0:
		return
	_t = EVERY if world.terrain.landform.heights.is_empty() else 0.25
	_own_t -= EVERY
	if _own_t <= 0.0:
		_own_t = 1.0
		_own.clear()
		for st in world.owned_structures:
			if st.team == team:
				_own.append(st)
	var marks: Array = (world.team_info[team] as Dictionary).get("marks", []) if team < world.team_info.size() else []
	# (at night each eye shows the share of its sight the dark leaves it: what a
	# flare lights, or a muzzle flash shows, is seen beyond, and shows up in the fog)
	var night: Variant = null
	if world.dark:
		night = []
	_observers = Vision.observers(world, team, marks, _own, night)
	_list.resize(_observers.size())
	for i in _observers.size():
		var eye := _observers[i]
		if night != null:
			eye.w *= float(night[i])
			_observers[i] = eye
		_list[i] = Vector3(eye.x, eye.z, eye.w)
	_eyes.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_vp_dark.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_eyes() -> void:
	var k := N / span()
	var o := MapDims.HALF + MARGIN
	if not world.terrain.landform.heights.is_empty():
		_update_terrain_mask(k, o)
		_eyes.draw_texture(_terrain_mask, Vector2.ZERO)
		return
	for e in _list:
		var c := Vector2((e.x + o) * k, (e.y + o) * k)
		var rr := e.z * k * EDGE
		_eyes.draw_texture_rect(_disc, Rect2(c.x - rr, c.y - rr, rr * 2.0, rr * 2.0), false)


func _update_terrain_mask(k: float, o: float) -> void:
	var changed := _pixel_heights.is_empty() or _terrain_version != world.terrain.version
	if changed:
		_terrain_version = world.terrain.version
		_visibility_cache.clear()
		# Every eye samples the same ground at the centre of a sight-map pixel.
		# A crater changes those heights for every observer at once.
		_pixel_heights.resize(N * N)
		_pixel_heights.fill(INF)
	var used := {}
	for eye in _observers:
		var key := Vector4i(roundi(eye.x * k), roundi(eye.z * k), roundi(eye.y), roundi(eye.w * k))
		used[key] = true
		if not _visibility_cache.has(key):
			changed = true
			_visibility_cache[key] = _sight_of(eye, k, o)
	if used.size() != _visibility_cache.size():
		changed = true
		for key: Variant in _visibility_cache.keys():
			if not used.has(key):
				_visibility_cache.erase(key)
	if changed or _terrain_mask == null:
		_paint_terrain_mask()


## The sight-map pixels an eye (x, y, z, range) sees over the ground.
func _sight_of(eye: Vector4, k: float, o: float) -> PackedInt32Array:
	var pixels := {}
	var center := Vector2((eye.x + o) * k, (eye.z + o) * k)
	var radius := ceili(eye.w * k)
	var origin := Vector2i(center)
	if Rect2i(0, 0, N, N).has_point(origin):
		pixels[origin.y * N + origin.x] = true
	# Sweep the horizon once per bearing; testing every pixel with a
	# full ray would repeat the same terrain thousands of times.
	var bearings := maxi(32, ceili(TAU * radius))
	for bearing in bearings:
		var direction := Vector2.from_angle(bearing * TAU / bearings)
		var horizon := -INF
		for step in range(1, radius + 1):
			var pixel := Vector2i(center + direction * step)
			if pixel.x < 0 or pixel.y < 0 or pixel.x >= N or pixel.y >= N:
				break
			var target := Vector3((pixel.x + 0.5) / k - o, 0, (pixel.y + 0.5) / k - o)
			var distance := Vector2(target.x - eye.x, target.z - eye.z).length()
			if distance > eye.w or distance < 0.1:
				continue
			var index := pixel.y * N + pixel.x
			if _pixel_heights[index] == INF:
				_pixel_heights[index] = world.terrain.deform_at(target)
			var height := _pixel_heights[index] - eye.y
			if (height + 1.5) / distance >= horizon:
				pixels[index] = true
			horizon = maxf(horizon, height / distance)
	return PackedInt32Array(pixels.keys())


## All eyes paint white. Overlaps can write the same byte directly.
func _paint_terrain_mask() -> void:
	var mask := PackedByteArray()
	mask.resize(N * N)
	for cells: PackedInt32Array in _visibility_cache.values():
		for index in cells:
			mask[index] = 255
	var image := Image.create_from_data(N, N, false, Image.FORMAT_L8, mask)
	if _terrain_mask == null:
		_terrain_mask = ImageTexture.create_from_image(image)
	else:
		_terrain_mask.update(image)


const INVERT_SHADER := """
shader_type canvas_item;
void fragment() {
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - texture(TEXTURE, UV).r);
}
"""

const FOG_SHADER := """
shader_type spatial;
// the browser build's renderer (OpenGL) tonemaps each thing as it draws it, so
// a multiply would darken what's in sight too: there the darkness is laid over
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#else
render_mode unshaded, blend_mul, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#endif

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform sampler2D sight_tex : hint_default_white, filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
uniform vec3 shade : source_color = vec3(0.8, 0.81, 0.85);
uniform float origin = -500.0;  // the sight map's corner (m)
uniform float span = 1000.0;  // and how much ground it covers
uniform float strength = 1.0;  // 0 through someone's eyes: no shading

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);  // the whole screen, in front of everything
}

void fragment() {
	vec3 k = vec3(1.0);
	float d = texture(depth_tex, SCREEN_UV).r;
	if (d > 1e-7 && d < 0.9999999) {  // (0 or 1, whichever way the depth runs: the sky)
		vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(d), 1.0);
		vp.xyz /= vp.w;
		vec3 wp = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;
		vec2 uv = (wp.xz - origin) / span;
		float seen = 0.0;
		if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			seen = texture(sight_tex, uv).r;
		}
		// out of sight is darker; anything high in the air (aircraft) is left alone
		float ground = terrain_height(deform_tex, (wp.xz + __MAP_HALF__) / __MAP_SIZE__);
		float dark = (1.0 - smoothstep(0.1, 0.9, seen)) * (1.0 - smoothstep(16.0, 34.0, wp.y - ground));
		k = mix(vec3(1.0), shade, dark * strength);
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = vec3(0.0);
	ALPHA = 1.0 - (k.r + k.g + k.b) / 3.0;
#else
	ALBEDO = k;
#endif
}
"""
