class_name GuideWire
extends MeshInstance3D
## (view) A wire-guided missile's control wires. The missile pays two hair-fine
## wires off bobbins in its tail as it flies, and the operator's corrections run
## down them; nothing holds them up, so the wire lies along the way the missile
## went, settling to the ground behind it - already down by the launcher while
## the missile's end is still in the air. The wire is a quarter of a millimetre
## thick and invisible but where it catches the sun: a glint that runs along it
## as the eye moves, the way a spider's thread shows. Cut when the missile
## goes, it lies across the field for a few seconds after and is gone: no
## more than MAX_LYING of them at once (the oldest go early), and none outlives
## MAX_AGE even if its missile was never seen to go.
##
## Drawn as two lines through points laid down where the tail was, each one
## falling from where it was laid at the speed a wire that light falls through
## the air, until it reaches the ground. The glint is the shader's: a thin
## round wire throws the sun's reflection into a cone about its own line, and
## the eye is in that cone where (to the sun + to the eye) is square to it.

const STEP := 0.75  # m of flight between points laid
const FALL := 1.4  # m/s: how fast a loose length of it drifts down
const SLACK := 0.2  # s it hangs where it was laid before it starts down (paid out with a little tension)
const LIE := 14.0  # s it lies there once cut
const FADE := 4.0  # s over which it goes, at the end of that
const MAX_LYING := 10  # cut wires lying about at once: past that the oldest fades out early
const MAX_AGE := 60.0  # s: no wire is left out longer, cut or not (a missile lost from view never cuts its own)
const GAP := 0.035  # m between the two wires as they leave the bobbins
const KINK := 0.22  # how far each length of it turns off the line (radians, about)

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec4 sun_col : source_color = vec4(1.0);
uniform float sun_e = 1.0;
uniform float sky = 0.3;
varying vec3 v_tan;
varying float v_a;
void vertex() {
	v_tan = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_a = COLOR.a;
}
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - wp;
	float d = length(to_eye);
	vec3 v = to_eye / max(d, 0.001);
	// on the reflection cone where (L + V) is square to the wire
	float c = dot(to_sun + v, v_tan);
	float glint = exp(-c * c * 1800.0) * sun_e * step(0.02, to_sun.y);
	// (and crinkled finer than that, every hand's breadth: it twinkles in points along the bead)
	vec3 cell = floor(wp * 7.0);
	glint *= smoothstep(0.3, 0.7, fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453));
	// a hairline seen from afar is mostly air: it thins with distance, but a glint carries
	float far = clamp(1.0 - d / 260.0, 0.0, 1.0);
	ALBEDO = vec3(0.42, 0.4, 0.36) * sky + sun_col.rgb * glint * 2.0;
	ALPHA = v_a * clamp((0.4 * sky + 0.08) * far * far + glint * 0.75 * clamp(1.0 - d / 420.0, 0.0, 1.0), 0.0, 1.0);
}
"""

static var _mat: ShaderMaterial
static var _lying: Array[GuideWire] = []  # cut wires still out, oldest first

var world: World
var _laid := PackedVector3Array()  # where each point was laid
var _born := PackedFloat32Array()  # when
var _floor := PackedFloat32Array()  # the ground under it
var _side := PackedVector3Array()  # which way the two wires part there
var _kink := PackedVector3Array()  # how the crinkled wire turns off its line there
var _tail := Vector3.INF  # the missile's tail, the live end, while it flies
var _t := 0.0
var _cut_t := INF  # when it was cut (INF: still paying out)
var _im := ImmediateMesh.new()
var _still := false  # (all of it down and the missile gone: nothing left to move)


static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
	return _mat


## Starts it at the launcher, `at`.
func start(w: World, at: Vector3) -> void:
	world = w
	mesh = _im
	material_override = material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 400.0
	_lay(at)


## The missile's tail is at `tail`: lay another point if it has come far enough.
func pay_out(tail: Vector3) -> void:
	if _cut_t < INF:
		return
	_tail = tail
	# (however far a frame carries it: a point every STEP along the way it came)
	var last := _laid[_laid.size() - 1]
	var gap := tail.distance_to(last)
	var k := 1
	while gap >= STEP * k and _laid.size() < 900:
		_lay(last.lerp(tail, STEP * k / gap))
		k += 1


## The missile has gone at `at`: the wire parts there and lies where it falls.
func cut(at: Vector3) -> void:
	if _cut_t < INF:
		return
	if at.distance_to(_laid[_laid.size() - 1]) > 0.3:
		_lay(at)
	_tail = Vector3.INF
	_cut_t = _t
	_lying.append(self)
	# (a long fight with missiles going all the time: the oldest still lying fade now)
	var over := _lying.size() - MAX_LYING
	for i in _lying.size():
		if over <= 0:
			break
		var old := _lying[i]
		if old == self:
			continue
		if old._t - old._cut_t < LIE - FADE:
			old._cut_t = old._t - (LIE - FADE)
		over -= 1  # (fading already, or from now)


func _lay(p: Vector3) -> void:
	_laid.append(p)
	_born.append(_t)
	_floor.append(world.ground_y(p) + 0.02 if world else p.y - 50.0)
	# (the wires part horizontally, square to the way it was flying, and twist
	# about each other a little as the missile rolls)
	var n := _laid.size()
	var dir := (p - _laid[n - 2]) if n > 1 else Vector3.FORWARD
	var s := Vector3(-dir.z, 0.0, dir.x)
	s = s.normalized() if s.length() > 0.001 else Vector3.RIGHT
	s = s.rotated(dir.normalized() if dir.length() > 0.001 else Vector3.UP, float(n) * 0.7)
	_side.append(s)
	# (wound tight on a bobbin, it comes off crinkled: each short length lies at
	# its own small angle, so it catches the sun in dashes, not one long line)
	_kink.append(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * KINK)


func _point(i: int) -> Vector3:
	var p := _laid[i]
	var age := _t - _born[i] - SLACK
	if age > 0.0:
		p.y = maxf(_floor[i], p.y - FALL * age)
	else:
		p.y = maxf(_floor[i], p.y)
	return p


func _process(dt: float) -> void:
	_t += dt
	var a := 1.0
	if _t > MAX_AGE and _cut_t == INF:
		cut(_laid[_laid.size() - 1])
	if _cut_t < INF:
		var gone := _t - _cut_t
		if gone > LIE:
			_lying.erase(self)
			queue_free()
			return
		a = clampf((LIE - gone) / FADE, 0.0, 1.0)
	_light()
	if _still and a >= 1.0:
		return
	_build(a)
	if _cut_t < INF:
		_still = _t - _born[_born.size() - 1] - SLACK > _max_drop() / FALL


func _max_drop() -> float:
	var m := 0.0
	for i in _laid.size():
		m = maxf(m, _laid[i].y - _floor[i])
	return m


## The sun on it: which way, how bright, and how much light the sky puts on it.
func _light() -> void:
	var mat := material()
	var atmo: Atmosphere = world.atmo if world else null
	if atmo == null or atmo.sun == null:
		return
	var sun := atmo.sun
	var e := sun.light_energy if sun.visible else 0.0
	mat.set_shader_parameter(&"to_sun", sun.global_basis.z)
	mat.set_shader_parameter(&"sun_col", sun.light_color)
	mat.set_shader_parameter(&"sun_e", clampf(e, 0.0, 1.5))
	mat.set_shader_parameter(&"sky", clampf(0.15 + 0.3 * e, 0.05, 0.5))


func _build(a: float) -> void:
	_im.clear_surfaces()
	var n := _laid.size()
	if n < 1 or (n < 2 and _tail == Vector3.INF):
		return
	_im.surface_begin(Mesh.PRIMITIVE_LINES)
	var live := _tail != Vector3.INF
	var m := n + (1 if live else 0)
	for w in 2:
		var sgn := -0.5 if w == 0 else 0.5
		var kw := 1.0 if w == 0 else -0.7
		var prev := Vector3.ZERO
		var prev_k := Vector3.ZERO
		for i in m:
			var p: Vector3
			var k := Vector3.ZERO
			if i < n:
				# (the two drift apart a little as they fall)
				var spread := GAP * (1.0 + 2.0 * clampf(_t - _born[i], 0.0, 4.0))
				p = _point(i) + _side[i] * spread * sgn
				k = _kink[i] * kw
			else:
				p = _tail
			if i > 0:
				# (each end of a length turned its own way: the glint is a bead
				# somewhere along it, where the turn passes through the cone)
				var tangent := (p - prev).normalized()
				_im.surface_set_normal((tangent + prev_k).normalized())
				_im.surface_set_color(Color(1, 1, 1, a))
				_im.surface_add_vertex(prev)
				_im.surface_set_normal((tangent + k).normalized())
				_im.surface_set_color(Color(1, 1, 1, a))
				_im.surface_add_vertex(p)
			prev = p
			prev_k = k
	_im.surface_end()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_lying.erase(self)
