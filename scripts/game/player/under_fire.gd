class_name UnderFire
extends CanvasLayer
## What being shot at, hit and shelled does to the player on foot, in his own
## eyes, ears and nerves. Rounds passing close press on him: his sight narrows,
## each one makes him duck from it, and his breath comes hard. One striking by
## him throws earth on the glass. A hit blinks red and wets the glass with
## blood, and while he's badly hurt his sight drains and closes in with his
## heartbeat. A shell stuns him, and one further off shakes the ground.
##
## All of it is this computer's picture and sound alone. Where he aims, how he
## moves and what hits him are the host's, and none of this reaches it. The
## middle of his sight stays clear unless he's stunned.
##
## `CommanderView` owns one while the player is in him, and `Fx` tells it of
## the rounds and shells. Nothing is drawn while nothing is the matter.

const SHADER := preload("res://scripts/shaders/under_fire.gdshader")
const PASS_R := 6.0  # a round nearer than this going past is felt (m)
const CLOSE_R := 2.0  # and nearer than this it's a crack in his ear
const STRIKE_R := 4.5  # one going in nearer than this throws earth at him (m)
const PRESS_ROUND := 0.17  # what one passing right by his ear adds
const PRESS_HOLD := 0.7  # how long after the last one before it starts to lift (s)
const PRESS_LIFT := 3.2  # and how long all of it takes to lift
const STUN := 4.0  # a shell's (s)
const EARTH_STAYS := 5.0  # before it has all dropped off (s)
const BLOOD_STAYS := 7.0
const LOW_FROM := 0.5  # of his health: below this it shows
const DUCK_MOST := 0.016  # how far a passing round may turn his view (rad)
const TREMOR_MOST := 0.02
## What's thrown up off each kind of ground (GunFx.ground_kind), as it lies on the glass.
const EARTH := {GunFx.LOAM: Color(0.3, 0.235, 0.165), GunFx.MUD: Color(0.2, 0.155, 0.11), GunFx.DRY: Color(0.56, 0.45, 0.31),
	GunFx.SNOW: Color(0.85, 0.88, 0.92), GunFx.STONE: Color(0.5, 0.48, 0.45)}

var shock := 0.0  # stunned by a shell close by (1 just hit, back to 0 over `STUN`)
var press := 0.0  # how hard he's pressed by rounds going past, 0 to 1
var low := 0.0  # how badly hurt he is, as it's drawn
var hurt := 0.0  # the blink of a hit
var blood := 0.0
var pulse := 0.0  # 1 as his heart beats, and falling away
var earth: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]  # as the shader has them
var earth_col: Color = EARTH[GunFx.LOAM]
var _since_pass := 9.0
var _duck := Vector3.ZERO  # his view knocked aside (pitch, yaw, roll), by rounds
var _tremor := 0.0  # the ground shaking under him
var _tremor_in := 0.0  # and one on its way: how long till it gets here (s)
var _tremor_due := 0.0
var _beat_t := 0.0  # till his heart's next beat (s)
var _fright := 0.0  # how long his heart still pounds (s)
var _breath_t := 0.0
var _clock := 0.0
var _coming: Array = []  # rounds on their way in near him: [s left, where on the glass, how much, colour]
var _rect: ColorRect
var _mat: ShaderMaterial


func _init() -> void:
	layer = -1  # (over the battle, under his HUD)
	visible = false


## A round went past him, `miss` metres off at its nearest, on his left
## (`side` below 0) or his right, `cal` as `Fx.CAL` has it.
func passed(miss: float, side: float, cal := 1.0) -> void:
	if miss >= PASS_R:
		return
	var near := pow(1.0 - miss / PASS_R, 1.5)
	press = minf(1.0, press + PRESS_ROUND * near * sqrt(cal))
	_since_pass = 0.0
	# (his head goes down and away from it)
	_duck += Vector3(-0.35, signf(side) * 0.25, signf(side) * 0.8) * 0.012 * near * sqrt(cal)
	_duck = _duck.clamp(Vector3.ONE * -DUCK_MOST, Vector3.ONE * DUCK_MOST)


## A round goes into something `d` metres from his eyes in `late` seconds.
## `at`: whereabouts that is in his sight (x 0 left to 1 right; `Vector2.INF`
## behind him, where it can't reach the glass).
func struck(d: float, at: Vector2, col: Color, cal := 1.0, late := 0.0) -> void:
	if d >= STRIKE_R:
		return
	_coming.append([late, at, minf(pow(1.0 - d / STRIKE_R, 0.8) * 0.55 * sqrt(cal), 0.9), col])


## He's been hit, and lost `share` of his health (0 to 1).
func hit(share: float) -> void:
	hurt = minf(1.0, maxf(hurt, 0.45 + share * 1.5))
	blood = minf(0.85, maxf(blood, 0.2 + share * 1.1))
	press = minf(1.0, press + 0.3)
	_since_pass = 0.0
	_fright = 8.0
	_beat_t = minf(_beat_t, 0.12)
	Sfx.ui("hit_body", -7.0, randf_range(0.94, 1.06))


## A shell has burst close enough to stun him, `k` of the worst (0 to 1),
## `at` in his sight as for `struck`.
func stunned(k: float, at: Vector2, col: Color) -> void:
	shock = clampf(maxf(shock, k), 0.0, 1.0)
	_fright = maxf(_fright, 6.0 * k)
	if k > 0.12:
		_throw(at if at != Vector2.INF else Vector2(0.5, 1.1), minf(0.35 + k, 1.0), col)


## A shell has burst further off, `d` metres away: too far to stun him, near
## enough that the ground jumps when it gets here.
func shaken(d: float, size: float) -> void:
	var far := tremor_reach(size)
	if d >= far:
		return
	var much := pow(1.0 - d / far, 1.6) * TREMOR_MOST * clampf(size, 0.4, 1.5)
	if much >= _tremor_due:
		_tremor_due = much
		_tremor_in = Sfx.travel_time_of(d)


static func tremor_reach(size: float) -> float:
	return 14.0 + 24.0 * size


func _throw(at: Vector2, much: float, col: Color) -> void:
	if at == Vector2.INF or much < 0.05:
		return
	# (over whichever lies thinnest by now)
	var i := 0 if earth[0].z <= earth[1].z else 1
	earth[i] = Vector4(at.x, at.y, maxf(much, earth[i].z), randf())
	earth_col = col


## On by `dt`, with `health` of his left (0 to 1).
func tick(dt: float, health: float) -> void:
	_clock += dt
	_since_pass += dt
	shock = maxf(0.0, shock - dt / STUN)
	if _since_pass > PRESS_HOLD:
		press = maxf(0.0, press - dt / PRESS_LIFT)
	hurt = maxf(0.0, hurt - dt / 0.9)
	low = move_toward(low, clampf((LOW_FROM - health) / LOW_FROM, 0.0, 1.0), dt * 1.5)
	# (it dries and runs off, but for what an open wound keeps there)
	blood = maxf(low * 0.5, blood - dt / BLOOD_STAYS)
	for i in earth.size():
		earth[i].z = maxf(0.0, earth[i].z - dt / EARTH_STAYS)
	for i: int in range(_coming.size() - 1, -1, -1):
		var c: Array = _coming[i]
		c[0] = float(c[0]) - dt
		if float(c[0]) <= 0.0:
			_coming.remove_at(i)
			press = minf(1.0, press + float(c[2]) * 0.2)
			_since_pass = 0.0
			_throw(c[1], c[2], c[3])
	_duck *= exp(-dt * 9.0)
	if _tremor_due > 0.0:
		_tremor_in -= dt
		if _tremor_in <= 0.0:
			_tremor = maxf(_tremor, _tremor_due)
			_tremor_due = 0.0
	_tremor *= exp(-dt * 4.5)
	_body(dt)


## His heart and his breath: both are heard only when he's frightened or hurt,
## and both inside his own head (the interface's bus), whatever the battle does.
func _body(dt: float) -> void:
	pulse *= exp(-dt * 5.5)
	_fright = maxf(0.0, _fright - dt)
	var fear := clampf(maxf(maxf(press, low), _fright / 6.0), 0.0, 1.0)
	_beat_t -= dt
	if _beat_t <= 0.0:
		_beat_t = 60.0 / lerpf(74.0, 138.0, fear)
		pulse = 1.0
		# (long hurt, he stops noticing it: loud for a while, then faint)
		var heard := maxf(low * 0.55, clampf(_fright / 4.0, 0.0, 1.0))
		if heard > 0.1:
			Sfx.ui("heart", lerpf(-26.0, -9.0, heard), randf_range(0.98, 1.02))
	_breath_t -= dt
	var winded := clampf(maxf((press - 0.35) / 0.65, maxf(low - 0.3, _fright / 8.0 - 0.3)), 0.0, 1.0)
	if _breath_t <= 0.0 and winded > 0.05:
		_breath_t = lerpf(2.1, 1.15, winded)
		Sfx.ui("breath_%d" % (randi() % 3), lerpf(-27.0, -15.0, winded), lerpf(0.95, 1.12, winded) * randf_range(0.97, 1.03))


## How far his view is off his line this frame (pitch, yaw, roll), by
## what has gone past him and the ground shaking; steadier with his rifle
## up at his eye (`ads` 0 to 1).
func jolt(ads: float) -> Vector3:
	if not Settings.get_v("shake"):
		return Vector3.ZERO
	var t := _clock
	var shake := Vector3(sin(t * 61.0) + sin(t * 37.0), sin(t * 47.0) * 0.6, sin(t * 29.0) + sin(t * 53.0) * 0.5) * _tremor * 0.5
	return (_duck + shake) * lerpf(1.0, 0.4, ads)


## Draws it as it stands, `inside` his own eyes.
func show_it(inside: bool) -> void:
	# (the blur and the narrowing go with the camera's shake in the settings;
	# the blood and the red, which say how he is, don't)
	var sway := 1.0 if Settings.get_v("shake") else 0.0
	# (eased: the worst of it passes quickly, the last of it lingers)
	var dazed := shock * shock * (3.0 - 2.0 * shock) * sway
	var pressed := smoothstep(0.05, 1.0, press) * sway
	visible = inside and maxf(maxf(maxf(dazed, pressed), maxf(low, hurt)), maxf(blood, maxf(earth[0].z, earth[1].z))) > 0.005
	if not visible:
		return
	if _rect == null:
		_rect = ColorRect.new()
		_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.set_shader_parameter("spatter", Pictures.of("res://assets/vfx/lens/spatter.png"))
		_rect.material = _mat
		add_child(_rect)
	_mat.set_shader_parameter("shock", dazed)
	_mat.set_shader_parameter("press", pressed)
	_mat.set_shader_parameter("low", low)
	_mat.set_shader_parameter("hurt", hurt)
	_mat.set_shader_parameter("pulse", pulse)
	_mat.set_shader_parameter("blood", blood)
	_mat.set_shader_parameter("earth_a", earth[0])
	_mat.set_shader_parameter("earth_b", earth[1])
	_mat.set_shader_parameter("earth_col", earth_col)
	_mat.set_shader_parameter("clock", _clock)
