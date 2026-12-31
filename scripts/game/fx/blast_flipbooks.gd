class_name BlastFlipbooks
extends Node3D
## Relightable fluid simulations, baked offline. A blast uses one surface;
## shrapnel and clods remain in GunFx's shared GPU rings.
const CAPACITY := {"dust": 28, "fuel": 30}
# Fraction of the animation elapsed before the cloud starts to thin.
const DUST_FADE_START := 0.65
const SMOKE_FADE_START := 0.84

var vfx: Vfx
var _shader: Shader
var _pools := {"dust": [], "fuel": []}
var _textures := {}
var _clock := 0.0

class Blast:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var start := -1000.0
	var life := 0.0
	var generation := 0
	var opacity := 1.0  # (for its shadow: SmokeShadow)
	var heading := 0.0  # which way its top opens out and leans
	var tint := Color.WHITE
	var film := ""  # (FilmedBlasts: which of its films this plays)
	var fuel := false
	# Source-facing cover faces in metres relative to this burst. Each finite
	# face clips only its own span and height, leaving gaps and wall ends open.
	const MAX_FACES := 8
	var faces := PackedVector4Array()
	var limits := PackedVector4Array()
	var face_count := 0

	func set_cover(structures: Array, origin: Vector3, reach: float) -> void:
		faces.resize(MAX_FACES)
		limits.resize(MAX_FACES)
		face_count = 0
		for st: Structure in structures:
			if not st.built:
				continue
			for part: Dictionary in st.parts:
				if not part.col:
					continue
				var center: Vector3 = st.position + (part.p as Vector3).rotated(Vector3.UP, st.yaw) - origin
				var half: Vector3 = part.s * 0.5
				if center.y + half.y < 0.12 or center.y - half.y > reach:
					continue
				var yaw: float = st.yaw + part.r
				var axes := [Vector2(cos(yaw), -sin(yaw)), Vector2(sin(yaw), cos(yaw))]
				var pos := Vector2(center.x, center.z)
				var inside := absf(pos.dot(axes[0])) < half.x and absf(pos.dot(axes[1])) < half.z
				for axis in 2:
					var normal: Vector2 = axes[axis]
					var extent := half.x if axis == 0 else half.z
					var width := half.z if axis == 0 else half.x
					for sign_v: float in [-1.0, 1.0]:
						var n := normal * sign_v
						var dist := pos.dot(n) + (extent if inside else -extent)
						var side := pos.dot(Vector2(-n.y, n.x))
						var nearest := Vector2(dist, maxf(0.0, absf(side) - width)).length()
						if dist < -0.001 or nearest > reach:
							continue
						var slot := face_count
						while slot > 0 and limits[slot - 1].w > nearest:
							slot -= 1
						if slot >= MAX_FACES:
							continue
						face_count = mini(MAX_FACES, face_count + 1)
						for i in range(face_count - 1, slot, -1):
							faces[i] = faces[i - 1]
							limits[i] = limits[i - 1]
						faces[slot] = Vector4(n.x, n.y, maxf(dist, 0.0), side)
						limits[slot] = Vector4(width, center.y - half.y, center.y + half.y, nearest)
		material.set_shader_parameter("face_count", face_count)
		if face_count:
			material.set_shader_parameter("faces", faces)
			material.set_shader_parameter("limits", limits)

	# Choose the first wall in the puff's swept footprint, including its radius.
	func skirt_face(travel: Vector2, radius: float, height: float) -> Vector4:
		var first := Vector4.ZERO
		var earliest := 2.0
		for i in face_count:
			var f := faces[i]
			var band := limits[i]
			var n := Vector2(f.x, f.y)
			var approach := travel.dot(n)
			if approach <= 0.0 or approach + radius < f.z or height < band.y or height > band.z:
				continue
			var t := clampf((f.z - radius) / approach, 0.0, 1.0)
			if t < earliest and absf(travel.dot(Vector2(-n.y, n.x)) * t - f.w) <= band.x + radius:
				earliest = t
				first = f
		return first

func _ready() -> void:
	_shader = load("res://scripts/shaders/blast_flipbook.gdshader")
	for kind: Variant in CAPACITY:
		var maps := []
		for suffix: String in ["positive", "negative", "motion", "bounds"]:
			# Low/medium effects never sample optical flow. Leave those two
			# large maps unloaded unless the player later raises the setting.
			maps.append(null if suffix == "motion" and Settings.fx_mult() <= 0.65 else load("res://assets/vfx/%s_%s.png" % [kind, suffix]))
		_textures[kind] = maps

func _new_blast(kind: String) -> Blast:
	var b := Blast.new()
	b.mesh = MeshInstance3D.new()
	b.mesh.mesh = vfx.quad
	b.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.mesh.visibility_range_end = 650.0
	b.mesh.visibility_range_end_margin = 60.0
	b.mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	var span := 21.0 if kind == "fuel" else 18.0
	var height := 7.0 if kind == "fuel" else 2.7
	# The vertex shader lifts and enlarges the shared unit quad. Give culling
	# and transparent sorting its real cloud center, with room to face the
	# camera and drift, instead of sorting every cloud at ground level.
	b.mesh.custom_aabb = AABB(Vector3(-span * 0.5, height - span * 0.5, -span * 0.5), Vector3.ONE * span)
	b.mesh.extra_cull_margin = 8.0
	# Each pooled surface owns its small set of uniforms. On Compatibility
	# this avoids rebuilding Mats' derived-material cache every animation tick.
	b.material = ShaderMaterial.new()
	b.material.shader = _shader
	b.material.set_shader_parameter("wind", Fires.WIND)
	b.material.set_shader_parameter("positive_map", _textures[kind][0])
	b.material.set_shader_parameter("negative_map", _textures[kind][1])
	b.material.set_shader_parameter("motion_map", _textures[kind][2])
	b.material.set_shader_parameter("bounds_map", _textures[kind][3])
	b.material.set_shader_parameter("fuel", 1.0 if kind == "fuel" else 0.0)
	b.material.set_shader_parameter("span", span)
	b.material.set_shader_parameter("center_height", height)
	b.mesh.material_override = b.material
	add_child(b.mesh)
	copy_light(b.material)
	return b

## `with` is the dust this charge went off in: its smoke opens and leans the
## same way, so the two are one cloud rising from one place.
func burst(p: Vector3, size: float, kind: String, detail: float, ground := true, with: Blast = null) -> Blast:
	# "core" is the charge itself going off inside a shell's or a grenade's
	# dust: the fuel simulation small and quick, a ball of fire for an instant
	# that turns to the dark smoke of burnt explosive and climbs out of the dust.
	var core := kind == "core" or kind == "core_frag"
	# (a bomb or a heavy shell: enough smoke that it does stand up in a column)
	var heavy := kind == "core" and size >= 2.0
	var key := "fuel" if kind == "fuel" or core or not ground else "dust"
	var b := _take(key)
	var roll := _place(b, p, size, kind, key, ground, core, heavy)
	var lead := _start_frames(b, size, kind, key, core)
	_shape(b, size, kind, key, ground, core, heavy, lead, roll, detail, with)
	_colour(b, p, size, kind, key, ground, core, roll, with)
	return b


## A cloud from `key`'s pool for a new burst: a spent one, a new one while the
## pool is under its budget, else the oldest still showing.
func _take(key: String) -> Blast:
	var pool: Array = _pools[key]
	var budget := maxi(4, int(CAPACITY[key] * Settings.fx_mult()))
	# Retain allocations when quality changes, but don't keep drawing or
	# reactivating the larger high-quality pool after the player lowers it.
	for index in range(budget, pool.size()):
		var excess: Blast = pool[index]
		excess.mesh.visible = false
		excess.start = -1000.0
	var b: Blast
	var oldest: Blast = null
	for index in mini(pool.size(), budget):
		var candidate: Blast = pool[index]
		if _clock - candidate.start >= candidate.life:
			b = candidate
			break
		if oldest == null or candidate.start < oldest.start:
			oldest = candidate
	if b == null:
		if pool.size() < budget:
			b = _new_blast(key)
			pool.append(b)
		else:
			b = oldest
	return b


## Sizes the cloud, sets how long it lasts and puts it at `p`, with the cover
## round it that it must not draw through. Returns the cosmetic roll the rest
## of its look is drawn from.
func _place(b: Blast, p: Vector3, size: float, kind: String, key: String, ground: bool, core: bool, heavy: bool) -> float:
	var scale_k := (0.26 if kind == "frag" else (0.60 if kind == "fuel" else 0.72)) * sqrt(maxf(size, 0.1))
	if kind == "he" and ground and size >= 2.0:
		scale_k *= 1.25  # (a bomb's dust: far more of it than a shell lifts)
	if core:
		scale_k = (0.25 if kind == "core_frag" else (0.8 if heavy else 0.47)) * sqrt(maxf(size, 0.1)) * randf_range(0.9, 1.12)
	elif not ground:
		scale_k *= 0.65
	b.start = _clock
	b.generation += 1
	b.life = (2.1 if kind == "frag" else (6.4 if kind == "fuel" else 3.8)) * randf_range(0.94, 1.06)
	if core:
		b.life = (1.7 if kind == "core_frag" else (9.0 if heavy else 3.2 + 0.6 * sqrt(size))) * randf_range(0.9, 1.1)
	# Small hits lift loose patches of soil. Use the same cosmetic draw for
	# footprint, density and settling time so a light puff stays light.
	var roll := randf()
	var loose_soil := smoothstep(0.25, 0.92, roll)
	var small_soil := ground and kind == "he" and size < 0.75
	if small_soil:
		scale_k *= lerpf(0.34, 0.78, loose_soil)
		b.life *= lerpf(0.35, 0.72, loose_soil)
	elif kind == "fuel":
		scale_k *= lerpf(0.62, 1.08, roll)
		b.life *= lerpf(0.72, 1.08, roll)
	if not ground and not core:
		b.life *= 0.7
	var reach := (10.5 if key == "fuel" else 9.0) * scale_k + 2.0
	b.set_cover(vfx.world.structures_near(p, reach) if ground and not core and vfx.world else [], p, reach)
	b.mesh.global_position = p
	b.mesh.scale = Vector3.ONE * scale_k
	b.mesh.visible = true
	return roll


## Which flipbook plays and from which frame: a charge's fire starts a few
## frames in. Returns that lead (s).
func _start_frames(b: Blast, size: float, kind: String, key: String, core: bool) -> float:
	b.material.set_shader_parameter("fuel", 1.0 if kind == "fuel" or core else 0.0)
	b.material.set_shader_parameter("ground_dust", 1.0 if key == "dust" else 0.0)
	# (drawn over its own dust: the fire shows through it, the smoke climbs out)
	b.mesh.sorting_offset = 3.0 if core else 0.0
	# (the browser's renderer sorts the two the other way about whatever the
	# offset: there the charge is told to draw after the dust outright)
	b.material.render_priority = 1 if core and Vfx.gl else 0
	var lead := 0.0
	if core:
		# (the simulation's first frames are a speck: a charge is a ball of
		# fire at once, so it starts a few frames in)
		lead = 0.3 if kind == "core" else 0.2
		b.start -= lead
		b.life += lead
	b.material.set_shader_parameter("burn", (0.28 if kind == "core_frag" else 0.7 * sqrt(maxf(size, 0.4))) if core else 0.0)
	b.material.set_shader_parameter("lead", lead)
	return lead


## How the cloud glows, turns, leans and thins as it plays.
func _shape(b: Blast, size: float, kind: String, key: String, ground: bool, core: bool, heavy: bool, lead: float, roll: float, detail: float, with: Blast) -> void:
	# (a shell's dust on the ground glows from the burst in it for a moment;
	# more after dark, when there is nothing to swamp it)
	var glow := 0.0
	if ground and not core and kind != "fuel" and vfx.world and vfx.world.fx and vfx.world.fx.gunfx:
		glow = clampf(0.35 + 0.35 * size, 0.3, 1.2) * lerpf(0.55, 1.2, vfx.world.fx.gunfx.darkness()) * (0.5 if kind == "frag" else 1.0)
	b.material.set_shader_parameter("inner_glow", glow)
	# From the height a commander watches from, the view from above flattens
	# a burst into a stain on the ground: nothing in it stands up. Fire and
	# smoke keep their side view, rising up the screen, until the camera is
	# all but overhead; the low dust goes over to its plan sooner.
	b.material.set_shader_parameter("top_view", Vector2(0.93, 0.995) if key == "fuel" else Vector2(0.72, 0.95))
	b.material.set_shader_parameter("tip_back", 0.45 if key == "fuel" else 0.6)
	# (the charge's smoke goes up before the wind has it: it must not slide off
	# sideways as one stiff plank)
	b.material.set_shader_parameter("relief", 1.0 if core else (0.8 if key == "dust" else 0.0))
	b.material.set_shader_parameter("rooted", 4.6 * b.mesh.scale.x if core and ground else 0.0)
	b.material.set_shader_parameter("lean", (0.75 if with else 0.3) if core else (0.45 if key == "dust" else 1.0))
	# (a charge's smoke thins away as it climbs, and never grows into the tall
	# column a fuel fire feeds)
	var fade_start := DUST_FADE_START if key == "dust" else SMOKE_FADE_START
	if core:
		fade_start = 0.45 if heavy else 0.3
	b.material.set_shader_parameter("fade_start", fade_start)
	b.material.set_shader_parameter("last_frame", (58.0 if kind == "core_frag" else 50.0) if core and not heavy else 63.0)
	b.material.set_shader_parameter("age", lead)
	b.material.set_shader_parameter("duration", b.life)
	# Pick an orientation once per burst, including when reusing a pooled cloud.
	b.heading = with.heading if with else randf_range(-PI, PI)
	b.material.set_shader_parameter("heading", b.heading)
	b.material.set_shader_parameter("mirror", -1.0 if roll < 0.5 else 1.0)
	b.material.set_shader_parameter("shape_bias", fposmod(roll * 2.0, 1.0) * 2.0 - 1.0)
	b.material.set_shader_parameter("interpolate", detail * Settings.fx_mult() > 0.45)
	var use_motion := detail * Settings.fx_mult() > 0.65
	if use_motion:
		if _textures[key][2] == null:
			_textures[key][2] = load("res://assets/vfx/%s_motion.png" % key)
		b.material.set_shader_parameter("motion_map", _textures[key][2])
	b.material.set_shader_parameter("motion_enabled", use_motion)


## Its colour and thickness: the ground it was thrown up from, the weather,
## or the charge's own smoke.
func _colour(b: Blast, p: Vector3, size: float, kind: String, key: String, ground: bool, core: bool, roll: float, with: Blast) -> void:
	var loose_soil := smoothstep(0.25, 0.92, roll)
	var small_soil := ground and kind == "he" and size < 0.75
	var tint := Color(0.12, 0.115, 0.11) if kind == "fuel" else Color(0.44, 0.39, 0.315)
	if core:
		tint = Color(0.43, 0.39, 0.34) if kind == "core" else Color(0.37, 0.355, 0.33)
		if not ground:
			tint = Color(0.2, 0.2, 0.2)  # (no dust in it up there: the charge's own smoke, near black)
	# The soil cloud follows the flash and fast ejecta. Lower optical density
	# keeps billows distinct without hiding the entire blast behind opaque dust.
	var density := (0.38 if kind == "frag" else 0.42) if ground and kind != "fuel" else 1.0
	if small_soil:
		density *= lerpf(0.38, 0.86, loose_soil)
	if core:
		density = (0.9 if ground else 0.7)
		if kind == "core_frag":
			# (a grenade's puff is thin: dense and small it sat on the grass like a stone)
			density = 0.3
	elif not ground and kind != "fuel":
		# (a pale airburst; a fuel blast keeps its black smoke wherever it goes
		# off, a round cooking off on a burning hull most of all)
		tint = Color(0.62, 0.61, 0.59)
	elif kind != "fuel" and vfx.world:
		var terrain := vfx.world.terrain
		if terrain:
			var index := terrain.idx_of(p)
			if terrain.base[index] == TerrainMap.ROAD or terrain.rubble[index] > 0:
				tint = Color(0.55, 0.54, 0.51)
			elif terrain.base[index] == TerrainMap.MUD:
				tint = Color(0.34, 0.29, 0.23)
				density *= 0.65
		if vfx.world.atmo and Atmosphere.is_rain(vfx.world.atmo.mood):
			tint = tint.darkened(0.18)
			density *= 0.65
		# (snow thrown up is white; dry ground throws a paler, thicker dust)
		var gunfx: GunFx = vfx.world.fx.gunfx if vfx.world.fx else null
		if gunfx:
			var ground_kind := gunfx.ground_kind(p)
			if ground_kind == GunFx.SNOW:
				tint = Color(0.8, 0.82, 0.85)
			elif ground_kind == GunFx.DRY:
				tint = Color(0.54, 0.465, 0.36)
				density *= 1.1
	b.tint = tint
	b.material.set_shader_parameter("tint", tint)
	b.material.set_shader_parameter("thin_tint", tint.lerp(with.tint, 0.8) if with else tint)
	b.material.set_shader_parameter("opacity", density)
	b.opacity = density
	b.fuel = key == "fuel" and not core  # (a charge's smoke throws a puff's shade, not a burning wreck's long one)

## (view) The clouds hanging now, as [where, scale, age, life, opacity, fuel,
## a seed]: the shade each throws (SmokeShadow).
func clouds() -> Array:
	var out := []
	for key: Variant in CAPACITY:
		for b: Blast in _pools[key]:
			if b.mesh.visible and _clock - b.start < b.life:
				out.append([b.mesh.global_position, b.mesh.scale.x, _clock - b.start, b.life, b.opacity, b.fuel, float(b.generation % 17) * 0.29])
	return out

func prewarm(at: Vector3) -> void:
	for kind: String in ["he", "fuel"]:
		var b := burst(at, 1.4, kind, 1.0)
		var generation := b.generation
		Vfx.when_drawn(get_tree(), func() -> void:
			if is_instance_valid(b.mesh) and b.generation == generation:
				b.mesh.visible = false
				b.start = -1000.0
		)

func copy_light(material: ShaderMaterial) -> void:
	if vfx == null or vfx.smoke_mat == null:
		return
	for key: String in ["sun_dir", "sun_col", "sun_energy", "amb_col", "amb_energy"]:
		var value: Variant = vfx.smoke_mat.get_shader_parameter(key)
		if value != null:
			material.set_shader_parameter(key, value)

func apply_lighting() -> void:
	for pool: Array in _pools.values():
		for b: Blast in pool:
			copy_light(b.material)

func _process(dt: float) -> void:
	_clock += dt
	for key: Variant in CAPACITY:
		for b: Blast in _pools[key]:
			if not b.mesh.visible:
				continue
			var age := _clock - b.start
			if age >= b.life:
				b.mesh.visible = false
			else:
				b.material.set_shader_parameter("age", age)
