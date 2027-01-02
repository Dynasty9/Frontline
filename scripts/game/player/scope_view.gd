class_name ScopeView
extends CanvasLayer
## The view with a magnified scope at his eye: the picture in its glass, and
## round that the back of the scope and his rifle, out of focus
## (scope_view.gdshader). The camera itself looks as closely as the scope does,
## so this costs a pass over the screen, not the battle drawn a second time.
##
## The rifle is moved by the same springs as ever (CommanderHands.pose). Where
## that puts the eyepiece is where the glass is on the screen, and how far his
## eye is off its line decides how much of the picture goes black.

const SHADER := preload("res://scripts/shaders/scope_view.gdshader")
## The scope's backs, photographed by tools/weapons/scope_backs.gd, taller than the screen by this.
const BACKS := "res://assets/arms/first_person/scope_backs/%s.webp"
const MARGIN := 1.25
const PUPIL := 0.011  # how far off its line his eye can be before the picture is all but gone (m)
const FINDS := 0.16  # how long his eye takes to find the picture as it comes up (s)
const MOVES := 0.55  # how much of the rifle's own movement shows in the eyepiece: his head goes with it
const COATINGS := {"acog": Vector3(0.95, 1.0, 0.94), "mils": Vector3(0.96, 0.99, 1.0), "pso": Vector3(1.0, 0.985, 0.90)}

var clear := 0.38  # the glass's radius on the screen, of its height
var at := Vector2.ZERO  # its middle, from the screen's (of its height, down positive)
var eye_off := Vector2.ZERO  # how far off its line his eye is, of the glass's radius
var pupil := 1.16  # and the patch of light it has to be in, in the same
var found := 0.0  # how long his eye has been behind it (s)
var _mat := ShaderMaterial.new()
var _sight := ""


func _init() -> void:
	layer = -2  # (under the blur of a near burst and his HUD)
	visible = false
	_mat.shader = SHADER
	_mat.set_shader_parameter("back_margin", MARGIN)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = _mat
	add_child(rect)


## Which scope is on his rifle, and how it's made (`ViewmodelRifle.sights`).
func fit(sight: String, made: Dictionary) -> void:
	if _sight == sight:
		return
	_sight = sight
	clear = float(made.get("clear", clear))
	_mat.set_shader_parameter("clear", clear)
	_mat.set_shader_parameter("coating", COATINGS.get(sight, Vector3.ONE))
	var path := BACKS % sight
	_mat.set_shader_parameter("back_tex", load(path) if ResourceLoader.exists(path) else null)


## Looking through it this frame, or not: `hands` and where they hold it,
## `cam` the eye, `sun` the way to the sun (ZERO: none to be seen).
func look(dt: float, through: bool, hands: CommanderHands, cam: Camera3D, sun: Vector3) -> void:
	visible = through
	if not through:
		found = 0.0
		return
	found += dt
	var size := get_viewport().get_visible_rect().size
	place(hands.gun.transform, hands.sight_y, hands.aim_z, hands.eyepiece)
	_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_mat.set_shader_parameter("at", at)
	_mat.set_shader_parameter("turned", -hands.gun.rotation.z * MOVES)
	# (it comes up from below, so that's where the black lets go of it last)
	var late := 1.0 - smoothstep(-FINDS * 0.5, FINDS, found)
	eye_off += Vector2(0.15, 0.6) * late
	pupil = lerpf(0.15, 1.16, 1.0 - late)
	_mat.set_shader_parameter("pupil", pupil)
	_mat.set_shader_parameter("eye_off", eye_off)
	var way := cam.global_basis.inverse() * sun
	var ahead := maxf(-way.z, 0.0)
	_mat.set_shader_parameter("sun_in", smoothstep(cos(deg_to_rad(38.0)), cos(deg_to_rad(6.0)), ahead))
	_mat.set_shader_parameter("sun_at", Vector2(way.x, -way.y).normalized() if absf(way.x) + absf(way.y) > 0.0001 else Vector2.UP)


## How much of the picture gets to his eye at the very middle of the view, where
## he aims: its wires are only to be seen as far as it is.
func seen() -> float:
	return 1.0 - smoothstep(pupil - 0.2, pupil + 0.02, (-at / clear - eye_off).length())


## Where the rifle's `held` puts the eyepiece on the screen, and his eye behind
## it. `eye_y` is the line through the scope above the grip, `aim_z` how far
## ahead of his eye the grip is when it's still, `glass_z` the eyepiece's glass
## along the rifle.
func place(held: Transform3D, eye_y: float, aim_z: float, glass_z: float) -> void:
	var still := Vector3(0.0, 0.0, aim_z + glass_z)
	var now := held * Vector3(0.0, eye_y, glass_z)
	# (as far across the glass, as the glass is wide on the screen)
	var moved := Vector2(now.x - still.x, -(now.y - still.y)) * MOVES
	at = (moved * clear / 0.0155).limit_length(clear * 0.35)
	# his eye from the line through the tube, as the rifle sees it
	var eye := held.affine_inverse() * Vector3.ZERO
	eye_off = (Vector2(eye.x, -(eye.y - eye_y)) * MOVES / PUPIL).limit_length(2.0)
