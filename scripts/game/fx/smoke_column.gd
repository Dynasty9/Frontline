class_name SmokeColumn
extends MeshInstance3D
## The smoke off something burning where it stands, as one body of smoke
## (smoke_column.gdshader): it climbs off the fire, broadens, and is bent over
## by the wind. It stands in for the smoke particles of FireViews and answers
## to the same settings (Vfx.set_emitting, set_ratio, Mats.set_inst). What
## moves while it burns, an engine on a hull still driving, keeps the
## particles: they stay behind in the air it has left.

## How each kind of fire's smoke goes up (Vfx.SMOKE_LOOKS' order): how high it
## can be followed (m) off a fire a metre across, how much it broadens a metre,
## how far over the wind has it at the top against its height, how fast it
## climbs (m/s), how thick it is, and how much of that is left at its top.
const WAYS: Array[Dictionary] = [
	{"tall": 24.0, "broaden": 0.2, "lean": 0.95, "climb": 3.4, "thick": 0.62, "last": 0.3},
	{"tall": 34.0, "broaden": 0.17, "lean": 0.62, "climb": 5.2, "thick": 1.5, "last": 0.5, "soot": Color(0.042, 0.039, 0.036), "aged": Color(0.125, 0.117, 0.108)},
	{"tall": 22.0, "broaden": 0.24, "lean": 0.95, "climb": 3.0, "thick": 0.36, "last": 0.3},
	{"tall": 14.0, "broaden": 0.26, "lean": 1.6, "climb": 1.6, "thick": 0.16, "last": 0.3},
	{"tall": 25.0, "broaden": 0.27, "lean": 0.7, "climb": 4.6, "thick": 1.4, "last": 0.45, "soot": Color(0.042, 0.039, 0.036), "aged": Color(0.12, 0.112, 0.104)},
]
## The last of them: what a strike leaves (StrikePlumes), a burst of smoke that
## leaves the ground once its fire is spent and goes up whole.
const STRIKE := 4
## How long (s) after its fire is out the last of it is followed: FireViews
## hides a fire's parts then.
var lifetime := 9.0
## Whether the fire still feeds it.
var emitting := false:
	set(on):
		if on and not emitting:
			if _foot > 0.0 or _head <= 0.0:
				_head = 0.0  # (lit again: a fresh column starts up)
			_foot = 0.0
		emitting = on
		set_process(true)

## The way it pours out of a window before it goes up (world, along the ground);
## zero for a fire in the open.
var out_of := Vector3.ZERO:
	set(way):
		out_of = way
		_climbed()
var _way: Dictionary
var _look: Dictionary
var _tall := 26.0
var _climb := 4.0
var _head := 0.0
var _foot := 0.0
var _gone := 0.0  # how far it has climbed since it was lit
var _thick := 1.0
static var _material: ShaderMaterial


## Whether smoke is drawn like this: with the effects up, on a renderer that
## can march through it.
static func wanted() -> bool:
	return not Vfx.gl and Settings.fx_mult() > 0.65 and not OS.has_environment("FL_NO_SMOKE_COLUMNS")


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://scripts/shaders/vfx/smoke_column.gdshader")
		_material.set_shader_parameter(&"noise_tex", VolumetricClouds.noise()[0])
		_material.set_shader_parameter(&"wind", Fires.WIND)
		film(UnitSilhouette.filmed)
	return _material


## Whether a film has the picture: then the smoke is searched closely enough to
## hold up to being looked at (smoke_column.gdshader's `filmed`).
static func film(on: bool) -> void:
	if _material != null:
		_material.set_shader_parameter(&"filmed", 1.0 if on else 0.0)


func _init(kind := 0, broad := 1.0) -> void:
	name = "Smoke"
	mesh = Res.box(Vector3.ONE)
	material_override = material()
	layers = Res.FIRE_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sorting_use_aabb_center = false
	visibility_range_end = 900.0
	cast(kind, broad)


## Makes it a new column: of `kind`, `broad` metres in radius as it leaves its fire.
func cast(kind: int, broad: float) -> void:
	_way = WAYS[kind]
	_look = Vfx.SMOKE_LOOKS[mini(kind, Vfx.SMOKE_FUEL) if kind == STRIKE else kind]
	# (no two fires send up the same column)
	_tall = float(_way.tall) * pow(broad, 0.45) * randf_range(0.85, 1.15)
	_climb = float(_way.climb) * pow(broad, 0.25) * randf_range(0.9, 1.1)
	_thick = float(_way.thick)
	lifetime = _tall / _climb + 1.0
	var spread := float(_way.broaden) * randf_range(0.88, 1.12)
	var lean := _tall * float(_way.lean) * randf_range(0.85, 1.15)
	Mats.set_inst(self, &"form", Vector4(_tall, broad, spread, lean))
	Mats.set_inst(self, &"seed", randf())
	var wide := lean + (broad + spread * _tall) * 1.5 + 2.0
	custom_aabb = AABB(Vector3(-wide, -1.0, -wide), Vector3(wide * 2.0, _tall + 2.0, wide * 2.0))
	_head = 0.0
	_foot = 0.0
	_gone = 0.0
	emitting = false
	_dress(0.0, 1.0)
	_climbed()


## Its colour, `pale` (0 to 1) of the way to a fire that only smoulders, and how
## thick it is.
func _dress(pale: float, thick: float) -> void:
	var c0: Color = _look.c0
	var c1: Color = _look.c1
	var cool: Color = _look.cool
	if _way.has("soot"):
		c0 = _way.soot  # (a particle's soot is drawn darker than soot is, to hold its own among the others)
		c1 = _way.aged
	c0 = c0.lerp(cool, pale)
	c1 = c1.lerp(cool, pale)
	Mats.set_inst(self, &"young", Color(c0, _thick * thick))
	Mats.set_inst(self, &"old", Color(c1, float(_way.last)))


## How strongly its fire burns (0 to 1) and how far it has paled.
func burn(smoke: float, pale: float) -> void:
	_dress(pale, clampf(smoke * 1.4, 0.12, 1.0))


## Runs it on to where it would be by now (FireViews.catch_up).
func run_on(secs: float) -> void:
	_go(secs)
	_climbed()


func _process(dt: float) -> void:
	_go(dt)
	_climbed()
	if not emitting and _foot >= _tall:
		set_process(false)


func _go(dt: float) -> void:
	_gone += _climb * dt
	_head = minf(_head + _climb * dt, _tall * 1.6)
	if not emitting:
		_foot = minf(_foot + _climb * dt, _tall)


func _climbed() -> void:
	set_instance_shader_parameter(&"reach", Vector4(_foot, _head, _gone, 0.0 if out_of == Vector3.ZERO else atan2(out_of.z, out_of.x) + 10.0))
