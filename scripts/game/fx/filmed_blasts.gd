class_name FilmedBlasts
extends Node3D
## Blasts drawn from footage: a shell throwing up a field, a mortar bomb's low
## fan of earth, a fuel fireball choking on its own smoke, a shell in a river.
## Each clip was cut out of its screen and packed as 64 frames of colour, with
## which way every billow faces so the battle's sun and fires light it
## (tools/vfx/film_flipbooks.py, blast_film.gdshader). One surface a blast:
## it stands in for the simulated cloud (BlastFlipbooks) and all the sheets
## and puffs of earth GunFx used to build a column from.

const FOLDER := "res://assets/blast_films/"
const SHELL := "shell"
const SPIKE := "spike"
const HEAVY := "heavy"
const FAN := "fan"
const FUEL := "fuel"
const WATER := "water"
const OVER := "over"
const AIR := "air"
const PLATE := "plate"
const JET := "jet"
const DUST := "dust"
const BURN := "burn"  # (a steady fire: FilmedFire)
const CAPACITY := 36
## Each film: how much of its picture's height the blast fills at its tallest,
## and how long (s) it is in the air before the wind has the last of it.
const FILMS := {
	SHELL: [0.72, 7.5], HEAVY: [0.92, 7.5], SPIKE: [0.58, 6.0], FAN: [0.5, 5.0], FUEL: [0.85, 8.0], WATER: [0.92, 4.8],
	AIR: [0.72, 6.0], PLATE: [0.45, 3.4], JET: [0.75, 4.3], DUST: [0.55, 8.0],
}
## Those filmed standing on the ground, their colour the ground's.
const EARTHY: Array[String] = [SHELL, HEAVY, SPIKE, FAN]
## Those that burst round their middle, not up from a foot.
const ALOFT: Array[String] = [AIR, PLATE]
## How high the dust's picture is against its width: the others are square.
const DUST_ASPECT := 0.4
## The thrown earth's colour on each kind of ground, against the film's dark
## loam (linear): GunFx.ground_kind.
const GROUND := {
	GunFx.LOAM: Color(1.04, 0.97, 0.87), GunFx.MUD: Color(0.68, 0.6, 0.52), GunFx.DRY: Color(1.2, 1.09, 0.94),
	GunFx.SNOW: Color(2.9, 2.95, 3.05), GunFx.STONE: Color(1.12, 1.06, 0.98),
}
const SAND := Color(1.9, 1.62, 1.26)  # (a dry patch of a meadow is still brown earth: this is a desert's)

var vfx: Vfx
var _shader: Shader
var _pool: Array[BlastFlipbooks.Blast] = []
var _maps := {}  # film: [colour, shape, bounds]
var _clock := 0.0


## Whether blasts are filmed here: not in the browser, whose download has no
## room for the films, nor with effects on Low.
static func wanted() -> bool:
	return not Vfx.gl and Settings.fx_mult() > 0.4 and not OS.has_environment("FL_NO_FILMS")


func _ready() -> void:
	if wanted():
		_load()


func _load() -> void:
	_shader = load("res://scripts/shaders/blast_film.gdshader")
	for film: String in FILMS.keys() + [OVER]:
		var maps: Array[Texture2D] = []
		for part: String in ["color.webp", "shape.webp", "bounds.png"]:
			maps.append(load(FOLDER + film + "_" + part))
		_maps[film] = maps


## A blast on the ground at `foot`, of the kind Vfx.explode was asked for: a
## fireball for fuel, a grenade's and a light mortar's low fan of earth, and
## for anything heavier a column of it, sometimes narrow, sometimes a crown.
func blast(foot: Vector3, size: float, kind: String) -> BlastFlipbooks.Blast:
	if kind == "fuel":
		# (a hull and the fuel in it go up as one: two of these on the same spot
		# were plainly the same picture twice)
		for b: BlastFlipbooks.Blast in _pool:
			if b.mesh.visible and b.fuel and b.film == FUEL and _clock - b.start < 1.5 and b.mesh.global_position.distance_to(foot) < 5.0:
				return b
		return play(FUEL, foot, 7.0 * pow(size, 0.8))
	if kind == "frag":
		return play(FAN, foot, 2.6 * sqrt(size))
	if size < 0.75 or (size < 1.3 and randf() < 0.4):
		return play(FAN, foot, 5.0 * pow(size, 0.8))
	var big: Array[String] = [SHELL, HEAVY, SPIKE]
	var film: String = big[randi() % (2 if size >= 2.0 else 3)]
	return play(film, foot, 8.5 * pow(size, 0.8) * randf_range(0.85, 1.15))


## A shell bursting over the ground: flak's ragged black star.
func burst_aloft(p: Vector3, size: float) -> BlastFlipbooks.Blast:
	return play(AIR, p, 6.5 * pow(size, 0.7))


## A shell or a rocket going off against armour: its white flash, burning
## metal flung out of it and a dirty knot of smoke.
func strike(p: Vector3, size: float) -> BlastFlipbooks.Blast:
	return play(PLATE, p, 2.4 * sqrt(size))


## The dust of masonry coming down, at least `wide` metres across and `tall`
## high, `col` the colour (sRGB) of what fell.
func dust(foot: Vector3, wide: float, tall: float, col: Color) -> BlastFlipbooks.Blast:
	# (it can be drawn half as high again as it was filmed before it shows)
	var steep := DUST_ASPECT * 1.5
	wide = maxf(wide, tall / float(FILMS[DUST][0]) / steep)
	var b := play(DUST, foot, wide * DUST_ASPECT * float(FILMS[DUST][0]))
	var filmed := Color(0.72, 0.65, 0.57).srgb_to_linear()
	var own := col.srgb_to_linear()
	# (mortar and plaster, the same pale powder in every building, with only a
	# cast of its brick or its paint)
	var cast := Color(own.r / filmed.r, own.g / filmed.g, own.b / filmed.b)
	b.material.set_shader_parameter("tint", Color(0.78, 0.76, 0.73).lerp(cast, 0.3))
	b.material.set_shader_parameter("aspect", clampf(tall / float(FILMS[DUST][0]) / wide, DUST_ASPECT * 0.8, steep))
	return b


## Plays `film` at `p`, the blast standing `tall` metres high.
func play(film: String, p: Vector3, tall: float, on_ground := true) -> BlastFlipbooks.Blast:
	if _maps.is_empty():
		_load()  # (the player has just raised the effects setting)
	var b := _take()
	var span: float = tall / float(FILMS[film][0]) / (DUST_ASPECT if film == DUST else 1.0)
	b.start = _clock
	b.generation += 1
	b.film = film
	# (a big blast's earth has further to climb and fall: it looks slower)
	var pace := clampf(pow(9.0 / tall, 0.35), 0.75, 1.7) * randf_range(0.93, 1.07)
	b.life = float(FILMS[film][1]) / pace
	b.heading = randf_range(-PI, PI) if film != PLATE else randf_range(-0.45, 0.45)  # (its sparks fall)
	b.tint = Color.WHITE
	b.opacity = 0.75
	b.fuel = film in [FUEL, JET]
	var aloft := film in ALOFT
	var earthy := on_ground and film in EARTHY
	if film == JET:
		b.life = float(FILMS[film][1])  # (as long as its roar, however high it stands)
		pace = 1.0
	var broad := randf_range(0.88, 1.14) if film != JET else 0.8
	var m := b.material
	var maps: Array[Texture2D] = _maps[film]
	m.set_shader_parameter("color_map", maps[0])
	m.set_shader_parameter("shape_map", maps[1])
	m.set_shader_parameter("bounds_map", maps[2])
	m.set_shader_parameter("age", 0.0)
	m.set_shader_parameter("duration", b.life)
	m.set_shader_parameter("rate", 24.0 * pace)
	m.set_shader_parameter("span", span)
	m.set_shader_parameter("over_span", span * 0.95)
	m.set_shader_parameter("heading", b.heading)
	m.set_shader_parameter("mirror", -1.0 if randf() < 0.5 else 1.0)
	m.set_shader_parameter("stretch", Vector2(broad, 1.0 / sqrt(broad) * randf_range(0.92, 1.08)))
	m.set_shader_parameter("fire", 1.0 if film in [FUEL, JET, PLATE] else 0.0)
	m.set_shader_parameter("flash", 0.0 if film in [WATER, DUST] else 1.0)
	m.set_shader_parameter("fade_start", 0.75 if film == JET else (0.15 if film == AIR else 0.45))
	m.set_shader_parameter("swell", 0.55 if film == AIR else 0.0)
	m.set_shader_parameter("aspect", 1.0)
	m.set_shader_parameter("aloft", 1.0 if aloft else 0.0)
	m.set_shader_parameter("grounded", 0.0 if aloft or film == JET else 1.0)
	m.set_shader_parameter("licked", (1.0 if film == JET else 0.85) if film in [JET, FUEL] else 0.0)
	m.set_shader_parameter("roar", 1.0 if film == JET else 0.0)
	m.set_shader_parameter("vary", Vector3(randf() * 40.0, randf() * 40.0, 0.0 if film in [JET, PLATE, DUST] else 0.15))
	m.set_shader_parameter("sparks", 1.0 if film == PLATE else 0.0)
	m.set_shader_parameter("lift", 0.9 if film == PLATE else 0.0)  # (out in front of the armour it went off against)
	m.set_shader_parameter("drift", 0.35 if film == JET else 1.0)
	m.set_shader_parameter("buoyant", 0.75 if film == FUEL else 0.0)
	m.set_shader_parameter("inner_glow", 1.0 if film == SHELL else 0.0)  # (the others were filmed with their fire)
	m.set_shader_parameter("opacity", 1.0)
	# (only the earth of a shell or a bomb was filmed from above; the others
	# keep standing, tipped right back under a camera overhead)
	m.set_shader_parameter("top_view", Vector2(0.93, 0.995) if film in EARTHY else Vector2(2.0, 3.0))
	m.set_shader_parameter("tint", _ground_tint(p) if earthy else Color.WHITE)
	b.set_cover(_walls(p, span * 0.6 + 2.0) if on_ground and film in EARTHY + [FUEL, WATER] and vfx.world else [], p, span * 0.6 + 2.0)
	b.mesh.scale = Vector3.ONE * (span / 14.0)  # (what clouds() tells the shade it throws)
	b.mesh.custom_aabb = AABB(Vector3(-7.5, -2.0, -7.5), Vector3(15.0, 17.0, 15.0))
	b.mesh.global_position = p
	b.mesh.visible = true
	return b


## The buildings and walls about a burst that keep its cloud in. Not a wreck:
## it is no wall, and is often what blew up: its box cut its own fireball off
## square above the hull.
func _walls(p: Vector3, reach: float) -> Array:
	return vfx.world.structures_near(p, reach).filter(func(st: Structure) -> bool: return st.skind != StructureKind.WRECK)


func _ground_tint(p: Vector3) -> Color:
	var gunfx: GunFx = vfx.world.fx.gunfx if vfx.world and vfx.world.fx else null
	if gunfx == null:
		return GROUND[GunFx.LOAM]
	var ground := gunfx.ground_kind(p)
	return SAND if ground == GunFx.DRY and Biomes.dry(Biomes.of(vfx.world.settings)) else GROUND[ground]


func _fog() -> FogView:
	return vfx.world.fog if vfx.world else null


## A spent surface, a new one while there is room, else the oldest showing.
func _take() -> BlastFlipbooks.Blast:
	var oldest: BlastFlipbooks.Blast = null
	for b: BlastFlipbooks.Blast in _pool:
		if not b.mesh.visible:
			return b
		if oldest == null or b.start < oldest.start:
			oldest = b
	if _pool.size() >= CAPACITY:
		return oldest
	var fresh := BlastFlipbooks.Blast.new()
	fresh.mesh = MeshInstance3D.new()
	fresh.mesh.mesh = vfx.quad
	fresh.mesh.visible = false
	fresh.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fresh.mesh.extra_cull_margin = 6.0
	fresh.mesh.sorting_offset = 2.0
	fresh.mesh.visibility_range_end = 900.0
	fresh.mesh.visibility_range_end_margin = 60.0
	fresh.mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	fresh.material = ShaderMaterial.new()
	fresh.material.shader = _shader
	fresh.material.set_shader_parameter("wind", Fires.WIND)
	if _fog():
		fresh.material.set_shader_parameter("sight_tex", _fog().sight_tex)
		fresh.material.set_shader_parameter("sight_origin", -MapDims.HALF - FogView.MARGIN)
		fresh.material.set_shader_parameter("sight_span", FogView.span())
	var above: Array[Texture2D] = _maps[OVER]
	fresh.material.set_shader_parameter("over_color", above[0])
	fresh.material.set_shader_parameter("over_shape", above[1])
	fresh.material.set_shader_parameter("over_bounds", above[2])
	fresh.mesh.material_override = fresh.material
	add_child(fresh.mesh)
	vfx.blasts.copy_light(fresh.material)
	_pool.append(fresh)
	return fresh


## One of every film out of sight, so its shader compiles and its pictures
## reach the graphics card while the battle loads.
func prewarm(at: Vector3) -> void:
	if not wanted():
		return
	for film: String in FILMS:
		var b := play(film, at, 8.0, false)
		var generation := b.generation
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_instance_valid(b.mesh) and b.generation == generation:
				b.mesh.visible = false)


## The clouds hanging now, as BlastFlipbooks.clouds gives them (SmokeShadow).
func clouds() -> Array:
	var out := []
	for b: BlastFlipbooks.Blast in _pool:
		if b.mesh.visible:
			out.append([b.mesh.global_position, b.mesh.scale.x, _clock - b.start, b.life, b.opacity, true, float(b.generation % 17) * 0.29])
	return out


func apply_lighting() -> void:
	for b: BlastFlipbooks.Blast in _pool:
		vfx.blasts.copy_light(b.material)


func _process(dt: float) -> void:
	_clock += dt
	var fog := _fog()
	for b: BlastFlipbooks.Blast in _pool:
		if b.mesh.visible:
			var age := _clock - b.start
			if age >= b.life:
				b.mesh.visible = false
			else:
				b.material.set_shader_parameter("age", age)
				if fog:
					fog.tell(b.material)
