class_name FilmedFire
extends MultiMeshInstance3D
## A steady fire's flames from footage (FilmedBlasts.BURN, which runs round
## without a jump). Each instance is a body of flame standing in what burns, up
## to three slices of the film one behind another (film_fire.gdshader), at its
## own moment and with its own window cut out of it: they merge into one ragged
## blaze and no two fires look alike. It stands in for the flame particles of
## FireViews and answers to the same settings (Vfx.set_emitting, pm_set's
## emission_box_extents).
##
## Flames are ranked: from far off only the lowest ranks are drawn, wider
## (the shader works that out from how big the flame is on the screen).

const MOST := 12
## A fire's flames by how much of the film's width each shows (`narrow` to
## `wide`), how far a tongue draws in to a point (`torn`, 0 to 1) and how tall
## it stands for its width (`tall`).
const BLAZE := {"narrow": 0.45, "wide": 0.85, "torn": 0.5, "tall": 1.05}
const TONGUE := {"narrow": 0.28, "wide": 0.55, "torn": 0.8, "tall": 1.25}
## The low fire that joins the tall licks along a line of burning grass (the shader
## knows it by how low it stands: `tall` under 0.75).
const RUNNER := {"narrow": 0.7, "wide": 0.95, "torn": 0.3, "tall": 0.6}

## The film's two maps, held from the first fire on: let go with the last of one
## lot of fires, they'd be read off the disk again as the next one was lit.
static var _maps := {}

## Whether it burns.
var emitting := false:
	set(on):
		emitting = on
		multimesh.visible_instance_count = -1 if on else 0
## How strongly it burns, 0 to 1: a fire dying down burns low.
var strength := 1.0:
	set(k):
		strength = k
		_say(&"strength", k)
## How far it has taken hold, 0 to 1: fuel run out on the ground catches here
## and there and grows, it doesn't stand there in full flame at once.
var caught := 1.0:
	set(k):
		if k != caught:
			caught = k
			_say(&"caught", k)
## How far out a fire line has crept (line).
var front := 0.0:
	set(r):
		front = r
		_say(&"front", r)
## The box it fills (half extents).
var emission_box_extents := Vector3.ONE:
	set(ext):
		emission_box_extents = ext
		_lay_out(ext)


func _init(noise: Texture2D) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = Res.box(Vector3.ONE)
	material_override = ShaderMaterial.new()
	(material_override as ShaderMaterial).shader = load("res://scripts/shaders/film_fire.gdshader")
	for map: String in ["color", "shape"]:
		_say(StringName(map + "_map"), _film_map(map))
	_say(&"noise_tex", noise)
	_say(&"wind", Fires.WIND)
	layers = Res.FIRE_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 1400.0


static func _film_map(map: String) -> Texture2D:
	if not _maps.has(map):
		_maps[map] = load(FilmedBlasts.FOLDER + FilmedBlasts.BURN + "_" + map + ".webp")
	return _maps[map]


func _say(what: StringName, value: Variant) -> void:
	(material_override as ShaderMaterial).set_shader_parameter(what, value)


## One flame `size` metres tall at `at`, cut as `cut` says (BLAZE, TONGUE).
func _flame(i: int, at: Vector3, size: float, cut: Dictionary, rank: float) -> void:
	var share := randf_range(float(cut.narrow), float(cut.wide))
	multimesh.set_instance_transform(i, Transform3D(Basis(), at))
	# (a small flame flickers faster than a big one rolls)
	var pace := clampf(sqrt(2.4 / maxf(size, 0.1)), 0.75, 1.5) * randf_range(0.88, 1.14)
	multimesh.set_instance_custom_data(i, Color(size, randf() * 64.0, pace if randf() < 0.5 else -pace, rank))
	multimesh.set_instance_color(i, Color(randf() * (1.0 - share), share, float(cut.torn), float(cut.tall) * randf_range(0.85, 1.12)))


## Clean flame (timber, leaves, grass), not fuel's sooty one.
func clean() -> void:
	_say(&"sooty", 0.0)


## Fuel burning on the ground out to `r`: smaller flames all over it, more
## of them round the outside, where the wreck it ran out of doesn't hide them.
func pool(r: float) -> void:
	var count := clampi(roundi(r * 4.5), 6, 16)
	multimesh.instance_count = count
	_say(&"bulk", 0.0)
	var turn := randf() * TAU
	# (fuel runs and gathers: it burns high where it is deep, and between there
	# is little but a lick. Set evenly round, the flames read as a gas ring)
	var deep := [randf() * TAU, randf() * TAU]
	for i: int in count:
		var a := turn + TAU * randf()
		if i % 3 > 0:
			a = float(deep[i % 2]) + randf_range(-0.55, 0.55)
		var out := r * sqrt(randf_range(0.08, 1.0))
		var size := randf_range(1.7, 3.2) if i % 3 > 0 else randf_range(0.6, 1.3)
		_flame(i, Vector3(cos(a) * out, -0.2, sin(a) * out), size, BLAZE if i % 3 > 0 else TONGUE, _rank(i, count))
	_filled(AABB(Vector3(-r - 3.5, -1.0, -r - 3.5), Vector3(r * 2.0 + 7.0, 6.0, r * 2.0 + 7.0)))


## A line of fire creeping out to `r` through grass or brush, its flames
## `low` to `high` metres tall, along the front the burnt ground draws
## (`burn`, its material); `rises(way)` is how steeply the ground climbs along it.
func creep(r: float, low: float, high: float, burn: ShaderMaterial, rises: Callable) -> void:
	clean()
	_say(&"line", true)
	_say(&"middle", global_position)
	_say(&"noise_tex", burn.get_shader_parameter(&"noise_tex"))
	_say(&"ground_seed", burn.get_shader_parameter(&"seed"))
	_say(&"drive", burn.get_shader_parameter(&"drive"))
	# (every other one is a low lick: the flame that runs along between the tall
	# ones and joins them. Without it the front burnt in separate clumps)
	var count := clampi(roundi(TAU * r / 0.2) * 2, 32, 160)
	multimesh.instance_count = count
	# (it stands high where the grass is thick and is all but out between: in
	# gusts along the front, not a crown of even points)
	var thick := FastNoiseLite.new()
	thick.seed = randi()
	thick.frequency = 0.9
	for i: int in count:
		var a := TAU * (float(i) + randf_range(-0.45, 0.45)) / float(count)
		var way := Vector2(cos(a), sin(a))
		var rich := clampf(0.5 + thick.get_noise_2dv(way) * 1.3 + randf_range(-0.22, 0.22), 0.0, 1.0)
		var steep: float = rises.call(way)
		# (one with no flame to speak of is left out, not drawn as a speck)
		var tall := lerpf(low, high, pow(rich, 1.2))
		if i % 2 == 1:
			_flame(i, Vector3(way.x, steep, way.y), low * 0.6 + randf_range(0.35, 0.65), RUNNER, _rank(i, count))
			continue
		_flame(i, Vector3(way.x, steep, way.y), tall if tall > 0.12 else 0.0001, BLAZE if rich > 0.5 else TONGUE, _rank(i, count))
	var reach := r * 1.6 + high
	_filled(AABB(Vector3(-reach, -r - 1.0, -reach), Vector3(reach * 2.0, r * 2.0 + high + 2.0, reach * 2.0)))


## Fire all through something tall, a tree's crown or a tower: tongues of it
## climbing one over another from its foot to its top.
func _climb(ext: Vector3) -> void:
	var across := maxf(minf(ext.x, ext.z), 0.3)
	# (standing out as far as the leaves do, or they'd hide it)
	_say(&"bulk", minf(across * 2.0, 2.8))
	var span := clampf(1.6 + ext.y * 1.1 + across * 0.6, 1.4, 6.0)
	var count := clampi(roundi(5.0 + ext.y * across * 1.6), 6, 11)
	multimesh.instance_count = count
	for i: int in count:
		var up := (float(i) + randf()) / float(count)
		var a := randf() * TAU
		# (it draws in towards the top)
		var out := sqrt(randf()) * lerpf(1.25, 0.8, up)
		_flame(i, Vector3(cos(a) * ext.x * out, lerpf(-ext.y * 0.8, ext.y * 1.1, up), sin(a) * ext.z * out), \
				span * lerpf(1.05, 0.75, up) * randf_range(0.7, 1.15), TONGUE if i % 3 > 0 else BLAZE, _rank(i, count))
	_filled(AABB(-ext - Vector3.ONE * span, ext * 2.0 + Vector3.ONE * span * 2.0))


## Flames along the box's length, broad ones for a broad fire, none in line.
func _lay_out(ext: Vector3) -> void:
	_say(&"bulk", minf(minf(ext.x, ext.z) * 1.1, 0.9))
	var along := maxf(ext.x, ext.z)
	if ext.y > along * 0.95 and ext.y > 1.2:
		_climb(ext)
		return
	var across := minf(ext.x, ext.z)
	_say(&"bed", Vector2(1.0 if ext.z > ext.x else 0.0, across + 0.15) if along > across * 1.3 else Vector2.ZERO)
	# (half as much fuel again behind the same front stands it higher, a lick
	# out of a window only a little way up the wall)
	var span := clampf(1.2 + 2.3 * sqrt(along * across), 1.3, 6.5)
	var count := clampi(roundi(along * 2.0 / (span * 0.12)), 5, MOST)
	multimesh.instance_count = count
	for i: int in count:
		var u := (float(i) + randf_range(0.2, 0.8)) / float(count) * 2.0 - 1.0
		# (out of the top of a hull, a car or a stack of crates: lit from its
		# middle, most of the flame was hidden inside it)
		var foot := -ext.y * 0.6 if ext.y < 0.4 else ext.y * randf_range(-0.1, 0.75)
		var at := Vector3(u * along * 0.85, foot, randf_range(-0.7, 0.7) * across)
		if ext.z > ext.x:
			at = Vector3(at.z, at.y, at.x)
		# (the middle of a fire burns highest, with low flames all about its foot)
		var size := span * lerpf(1.0, 0.62, absf(u)) * (randf_range(0.8, 1.2) if i % 3 != 1 else randf_range(0.35, 0.6))
		_flame(i, at, size, BLAZE if i % 2 == 0 else TONGUE, _rank(i, count))
	_filled(AABB(-ext - Vector3.ONE * span, ext * 2.0 + Vector3.ONE * span * 2.0))


## The order flames go as the view draws off: every third one last, so
## what's left is spread over the whole fire.
static func _rank(i: int, count: int) -> float:
	return (float(posmod(i * 5, 3)) + (float(i) + 0.5) / float(count)) / 3.0


func _filled(box: AABB) -> void:
	multimesh.visible_instance_count = -1 if emitting else 0
	custom_aabb = box
