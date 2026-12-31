class_name WindowBlaze
extends Node3D
## A window, a doorway or a shop's front in a house wall with the room behind it
## on fire (Structure._window_fires_view): the opening filled with smoke and
## the fire in it (room_fire.gdshader), and the wall over it blackened by what
## pours out. Flames alone, over clear glass and clean curtains, hung on
## the wall like a picture. The black of it stays when the fire is out.

## How far in front of the wall's middle the opening is filled: before the
## curtains, behind the front of the frame, whose bars still show.
const PANE := 0.122
## The wall's face, and how high up it the soot can climb.
const FACE := 0.2
const EAVES := 2.95

static var _soot_tex: ImageTexture

var _room: ShaderMaterial
var _soot: Decal
var _black := 0.0


## In a house wall (its own space: x along it, z out of the house), `gap` its opening.
func _init(gap: Rect2, noise: Texture2D) -> void:
	name = "WindowBlaze"
	_room = ShaderMaterial.new()
	_room.shader = preload("res://scripts/shaders/vfx/room_fire.gdshader")
	_room.render_priority = GroundFires.GROUND_LAYER  # (under the flames and the smoke that come out of it)
	_room.set_shader_parameter(&"noise_tex", noise)
	_room.set_shader_parameter(&"opening", gap.size)
	_room.set_shader_parameter(&"seed", randf())
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = gap.size - Vector2(0.06, 0.06)
	pane.mesh = quad
	pane.material_override = _room
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.visibility_range_end = 260.0
	pane.position = Vector3(gap.get_center().x, gap.get_center().y, PANE)
	add_child(pane)
	# (the browser's renderer draws only a few decals: Vfx.scorch needs them)
	if not WebDecals.compat:
		_add_soot(gap)


func _add_soot(gap: Rect2) -> void:
	_soot = Decal.new()
	_soot.texture_albedo = _soot_texture()
	# (projected onto the wall from in front of it, the top of its picture up)
	_soot.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	var foot := gap.end.y - 0.12
	_soot.size = Vector3(gap.size.x * 2.1, 0.5, EAVES - foot)
	_soot.position = Vector3(gap.get_center().x, (foot + EAVES) * 0.5, FACE + 0.1)
	_soot.cull_mask &= ~Res.FIRE_LAYER
	_soot.upper_fade = 0.0
	_soot.lower_fade = 0.0
	_soot.modulate.a = 0.0
	_soot.distance_fade_enabled = true
	_soot.distance_fade_begin = 150.0
	_soot.distance_fade_length = 40.0
	add_child(_soot)


## How hard it burns, 0 to 1.
func set_burn(burn: float) -> void:
	_black = maxf(_black, clampf(burn * 2.2, 0.0, 1.0))
	_room.set_shader_parameter(&"burn", burn)
	_room.set_shader_parameter(&"black", _black)
	if _soot != null:
		_soot.modulate.a = _black * 0.92


## Soot over an opening: thick and black at its head, thinning and widening
## as it climbs, in streaks.
static func _soot_texture() -> ImageTexture:
	if _soot_tex != null:
		return _soot_tex
	var streaks := FastNoiseLite.new()
	streaks.frequency = 0.06
	var side := 96
	var img := Image.create_empty(side, side, true, Image.FORMAT_RGBA8)
	for y: int in side:
		var up := 1.0 - (float(y) + 0.5) / float(side)
		for x: int in side:
			var across := absf((float(x) + 0.5) / float(side) * 2.0 - 1.0)
			var n := streaks.get_noise_2d(float(x) * 1.6, float(y) * 0.45)
			var within := 1.0 - smoothstep(0.3 + 0.2 * up, 0.72 + 0.26 * up, across + n * 0.2)
			var thick := smoothstep(0.0, 0.08, up) * lerpf(1.0, 0.7, up) * (1.0 - smoothstep(0.75, 1.0, up))
			img.set_pixel(x, y, Color(0.02, 0.018, 0.016, clampf(within * thick * (1.15 + n * 0.8), 0.0, 1.0)))
	img.generate_mipmaps()
	_soot_tex = ImageTexture.create_from_image(img)
	return _soot_tex
