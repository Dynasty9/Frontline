class_name FireViews
extends RefCounted
## What a fire looks like: the flames, sparks, brands, smoke, glow and roar of
## a burning building, wreck, tree or patch of fuel (make_fire, make_burner),
## turned up and down as it burns (set_burning, set_fire) and smouldering out
## (smoulder); firebrands thrown from one fire to the next; and the fires the
## lights, heat haze, smoke shadows and plumes read (burning, fire_sources,
## heat_sources). Fires (the server's) decides what burns; Vfx owns the
## materials (vfx.fire_views).

## The effects these belong to: their materials and particle helpers.
var vfx: Vfx


func _init(owner: Vfx) -> void:
	vfx = owner


## Each frame, first thing: firebrands in flight carry on and land.
func tick(dt: float) -> void:
	if not _brands_flying.is_empty():
		_tick_brands(dt)


## Each frame, after the ground's decals and embers: timed burns, the fires'
## flicker and the smoulders.
func tick_burns(dt: float) -> void:
	_tick_timed_burns(dt)
	_tick_burners()
	_tick_smoulders(dt)
	if _catching > 0:
		_catching -= 1
		_catch_smoke()
		if _catching == 0:
			_caught.clear()


## How far off (m) the small embers over a fire are drawn: further, all of
## them together don't fill a pixel. (Its brands, bigger and higher, carry on.)
const EMBERS_SEEN := 140.0
const BRANDS_SEEN := 320.0
var burners: Array = []  # [node, target, t, life]


## Continuous fire + smoke for burning vehicles and wrecks. Returns a holder whose
## children are the emitters; call set_burning(holder, fire, smoke) to tune.
func make_burner(size: float, engine_grille := false) -> Node3D:
	return make_fire(Vector3(0.55, 0.45, 0.55) * size, Vfx.SMOKE_FUEL, engine_grille, false, engine_grille)


var _smoulders: Array = []  # [holder, t, secs]
## How far nearer the eye than its smoke column a fire's flames count as (m).
const FLAMES_FIRST := 2.5


## A fire filling the box `ext` (half extents) around the holder: flames,
## sparks, smoke, light and sound, all off until set_burning / set_fire.
## Add it to the tree and place it where the fire is. `ground`: a grass fire
## (ground_fire), which throws up flecks of burning grass, not sparks.
## `rides`: it burns on something that may drive on, and leaves its smoke behind.
func make_fire(ext: Vector3, smoke_kind := Vfx.SMOKE_WOOD, engine_grille := false, ground := false, rides := false) -> Node3D:
	var h := Node3D.new()
	var area := maxf(ext.x * ext.z * 4.0, 0.4)
	var k := clampf(sqrt(area) * 0.5, 0.45, 2.6)
	var aabb := AABB(Vector3(-ext.x - 16.0, -ext.y - 2.0, -ext.z - 16.0), Vector3(ext.x * 2.0 + 32.0, ext.y + 48.0, ext.z * 2.0 + 32.0))
	_fire_flames(h, ext, smoke_kind, area, aabb, ground)
	if k >= 1.0 and not engine_grille and not ground:
		_fire_brands(h, ext, area)
	if SmokeColumn.wanted() and not rides and not ground and smoke_kind != Vfx.SMOKE_GRASS:
		# (a long narrow fire's is no broader than there is fire to feed it: as
		# broad as a hedge is long, it stood round the hedge and hid it)
		var broad := minf(maxf(ext.x, ext.z) * 0.8, sqrt(ext.x * ext.z))
		var column := SmokeColumn.new(smoke_kind, clampf(broad, 0.45, 5.0))
		column.position.y = ext.y * 0.6
		h.set_meta(&"smoke_kind", smoke_kind)
		h.add_child(column)
		# (its flames after it. Neither writes depth, and the smoke starts higher
		# up, so from above it was the nearer of the two and painted out the fire
		# it comes off. By enough for a hedge's or hull's next fire along, too)
		var flames := h.get_node(^"Fire") as GeometryInstance3D
		flames.sorting_use_aabb_center = false
		flames.sorting_offset = ext.y * 0.6 + FLAMES_FIRST
	else:
		_fire_smoke(h, ext, smoke_kind, k, area, engine_grille, aabb)
	_fire_glow(h, ext, k)
	_fire_sound(h, smoke_kind, k)
	h.set_meta("fire", 0.0)
	h.set_meta("k", k)
	h.set_meta("ext", ext)  # (the heat haze over it: heat_sources)
	burners.append(h)
	return h


## A fire's flames, and the sparks (or, on the ground, burning grass) it throws up.
func _fire_flames(h: Node3D, ext: Vector3, smoke_kind: int, area: float, aabb: AABB, ground: bool) -> void:
	var fuel := smoke_kind == Vfx.SMOKE_FUEL
	if FilmedBlasts.wanted():
		var film := FilmedFire.new(vfx.noise_tex)
		film.name = "Fire"
		if not fuel:
			film.clean()
		film.emission_box_extents = ext
		h.add_child(film)
	else:
		h.add_child(Vfx.part(_flame_puffs(ext, fuel, area, aabb)))
	# (spilt fuel has no grass to throw up: its flecks hung before a burning
	# tank like scraps of paper)
	if ground and not fuel:
		h.add_child(Vfx.part(_grass_flecks(ext, aabb)))
	else:
		h.add_child(Vfx.part(_sparks(ext, area, aabb)))


## Flames drawn as particles: tongues rising out of the whole box.
func _flame_puffs(ext: Vector3, fuel: bool, area: float, aabb: AABB) -> GPUParticles3D:
	var fsz := clampf(0.75 + 0.5 * minf(ext.x, ext.z) + 0.35 * ext.y, 0.8, 2.6)
	# flames: rising on their own heat, leaning a little with the wind
	var pm := vfx._pm(Vector3.UP, 14.0, 0.4, 1.5, Vector3(0, 2.4, 0) + Vfx.WIND * 0.7, fsz * 0.7, fsz * 1.2)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(ext.x, ext.y * 0.3, ext.z) if fuel else ext
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.scale_curve = vfx._curve([Vector2(0, 0.35), Vector2(0.22, 1.0), Vector2(0.7, 0.8), Vector2(1, 0.2)])
	if fuel:
		# Fire licks out of the opening; the longer-lived smoke carries the motion aloft.
		pm.initial_velocity_max = 0.95
		pm.gravity = Vector3.UP * 1.2 + Vfx.WIND * 0.55
		pm.scale_min *= 0.72
		pm.scale_max *= 0.80
	var fl := vfx._sys(clampi(int(12 + area * 3.5), 12, 72), 1.1 if fuel else 1.0, pm, vfx.fuel_flame_mat if fuel else vfx.flame_mat)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.5
	fl.visibility_aabb = aabb
	Mats.set_inst(fl, &"seed", randf() * 100.0)
	fl.name = "Fire"
	return fl


## A big fire lofts burning flecks high up its column, where the wind
## takes them: they float off downwind well beyond the flames, glowing
## and winking out, some still alight when they come down (the ones
## that start fires are Fires._brands')
func _fire_brands(h: Node3D, ext: Vector3, area: float) -> void:
	var pm := vfx._pm(Vector3.UP, 20.0, 3.0, 6.0, Vector3(0, -0.35, 0) + Vfx.WIND * 2.4, 0.7, 1.3)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext * 0.6
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.5
	pm.damping_max = 0.9
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 3.0
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_influence_min = 0.08
	pm.turbulence_influence_max = 0.2
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(0.6, 0.85), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.35, 0.75, 1.0], [Color(1, 1, 1, 1), Color(1, 0.65, 0.35, 0.95), Color(1, 0.35, 0.12, 0.75), Color(0.8, 0.12, 0.05, 0)])
	var bq := QuadMesh.new()
	bq.size = Vector2(0.05, 0.09)
	var br := vfx._sys(clampi(int(4 + area * 0.6), 4, 18), 6.5, pm, vfx.ember_mat, bq)
	br.one_shot = false
	br.explosiveness = 0.0
	br.randomness = 0.8
	br.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	br.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	br.position.y = ext.y
	br.visibility_aabb = AABB(Vector3(-ext.x - 10.0, -ext.y - 4.0, -ext.z - 10.0), Vector3(ext.x * 2.0 + 70.0, ext.y + 30.0, ext.z * 2.0 + 70.0))
	br.visibility_range_end = BRANDS_SEEN
	br.name = "Brands"
	h.add_child(Vfx.part(br))


## A fire's smoke, as what is burning makes it (SMOKE_LOOKS).
func _fire_smoke(h: Node3D, ext: Vector3, smoke_kind: int, k: float, area: float, engine_grille: bool, aabb: AABB) -> void:
	var fuel := smoke_kind == Vfx.SMOKE_FUEL
	# smoke: thick where it boils off the top of the flames, which light it from
	# below, and moving and coloured as what's burning makes it (SMOKE_LOOKS)
	var look: Dictionary = Vfx.SMOKE_LOOKS[smoke_kind]
	var c0: Color = look.c0
	var c1: Color = look.c1
	var rise: float = look.rise
	# (it hangs low and rolls off downwind before it climbs: that pall is what
	# blocks sight, see Fires.smokes)
	# Fuel smoke begins wide enough for successive puffs to join above
	# a small engine fire. Reuse the same particle budget as it rises.
	var width := (maxf(1.0, k) * 1.36 if fuel else k) * float(look.grow)
	# (a small fire's smoke rises slower: its puffs crowd into a plume
	# instead of rising one by one like balls of wool)
	var slow := clampf(k, 0.5, 1.0)
	var lean := 1.15 * float(look.lean)
	var pm := vfx._pm(Vector3.UP, 14.0, 0.8 * slow * rise, 2.0 * slow * rise, Vector3(Vfx.WIND.x * lean, 0.38 * float(look.lift), Vfx.WIND.z * lean), 1.5 * width, 2.6 * width)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	if fuel:
		# A steady updraft keeps the youngest smoke moving together.
		pm.initial_velocity_min = 0.95
		pm.initial_velocity_max = 1.25
		pm.spread = 8.0
	# Vary the width of the vent independently of the billows above it.
	var source_width := randf_range(0.48, 0.85) if fuel else 1.0
	pm.emission_sphere_radius = maxf(0.4, maxf(ext.x, ext.z) * 0.6) * source_width
	if engine_grille:
		# Feed the baked eddies through a single patch of the grille.
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(ext.x * 0.35, 0.025, ext.z * 0.45)
	pm.damping_min = 0.25
	pm.damping_max = 0.6
	pm.angular_velocity_min = -15.0
	pm.angular_velocity_max = 15.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.3
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_curve = vfx._curve([Vector2(0, 0.65 if fuel else 0.35), Vector2(0.3, 0.9), Vector2(1, 1.9)])
	var cm := c0.lerp(c1, 0.6)
	pm.color_ramp = vfx._ramp([0.0, 0.025 if engine_grille else 0.08, 0.55, 1.0], [Color(c0, 0.0), Color(c0, float(look.peak)), Color(cm, float(look.peak) * 0.57), Color(c1, 0.0)])
	pm.color_initial_ramp = vfx._ramp([0.0, 1.0], [Color(0.85, 0.85, 0.85), Color(1.12, 1.1, 1.08)])
	# (burning fuel and rubber put up a far thicker column than wood)
	if not fuel:
		# (the baked billows fill less of their square than a round puff did)
		pm.scale_min *= Vfx.FUEL_GROW
		pm.scale_max *= Vfx.FUEL_GROW
	var puffs := int(clampi(int(26 + area * 2.6), 26, 64) * (1.4 if fuel else 1.0) * float(look.count) / slow)
	# (a grass fire's thin smoke plays the dust bake: a smooth haze thinning
	# into wisps, where the fuel bake's dense billows came out as balls of
	# cotton wool strung along the front)
	var grass := smoke_kind == Vfx.SMOKE_GRASS
	var smk := vfx._sys(puffs, float(look.life), pm, vfx.dust_smoke_mat if grass else vfx.flare_smoke_mat)
	smk.one_shot = false
	smk.explosiveness = 0.0
	smk.randomness = 0.12 if fuel else 0.5
	smk.position.y = ext.y * (0.35 if fuel else 0.8)
	if engine_grille:
		smk.position.y = 0.0
		h.set_meta(&"engine_grille", true)
	smk.visibility_aabb = aabb
	smk.name = "Smoke"
	var frames: Vector2 = look.frames
	if fuel:
		smk.set_meta(&"fuel_smoke", true)
		Mats.set_inst(smk, &"local_light", Vector3(0.95, 0.28, 0.06))
	else:
		# (wood smoke plays on through the bake as it thins, where a fuel
		# fire's quick dense column stops at its billows; the thin smoke off
		# leaves and grass plays later still, from its wisps)
		Vfx.baked(smk, frames.x, frames.y, float(look.dens))
	# (and as the fire dies it pales: set_burning)
	var cool: Color = look.cool
	Mats.set_inst(smk, &"smoulder_col", Vector4(cool.r, cool.g, cool.b, 0.0))
	Mats.set_inst(smk, &"soot", float(look.soot))
	h.set_meta(&"smoke_kind", smoke_kind)
	h.add_child(Vfx.part(smk))


## The light a fire casts round it (set_burning and _view_process light it).
func _fire_glow(h: Node3D, ext: Vector3, k: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.52, 0.18)
	l.omni_range = 5.0 + 2.5 * k + ext.y
	l.omni_attenuation = 1.4
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.name = "Glow"
	l.add_to_group(&"fx_light")
	l.add_to_group(&"probe_light")  # (its glow lights the probes round it: LightProbes)
	h.add_child(l)


## A fire's crackle and roar, playing only while it burns.
func _fire_sound(h: Node3D, smoke_kind: int, k: float) -> void:
	var audible_radius := (6.0 + 3.0 * k) if smoke_kind == Vfx.SMOKE_FUEL else (3.0 + 2.0 * k)
	var snd := Sfx.make_loop_player("fire", audible_radius, -40.0)
	snd.autoplay = false  # (only while it burns: see set_burning)
	snd.max_distance = 115.0 if smoke_kind == Vfx.SMOKE_FUEL else 70.0
	snd.name = "Snd"
	h.add_child(snd)


## Sparks and burning flecks a fire carries up and swirls about on its heat:
## white-hot streaks off a burning wreck or house.
func _sparks(ext: Vector3, area: float, aabb: AABB) -> GPUParticles3D:
	var pm := vfx._pm(Vector3.UP, 30.0, 1.2, 3.4, Vector3(0, 0.9, 0) + Vfx.WIND * 0.9, 0.5, 1.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext * 0.8
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.5
	pm.turbulence_noise_scale = 2.2
	pm.turbulence_influence_min = 0.06
	pm.turbulence_influence_max = 0.16
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(0.7, 0.8), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.35, 0.75, 1.0], [Color(1, 1, 1, 1), Color(1, 0.7, 0.4, 1), Color(1, 0.3, 0.2, 0.8), Color(1, 0.08, 0.1, 0)])
	var emq := QuadMesh.new()
	emq.size = Vector2(0.03, 0.06)
	var em := vfx._sys(clampi(int(10 + area * 2.6), 10, 56), 2.8, pm, vfx.ember_mat, emq)
	em.one_shot = false
	em.explosiveness = 0.0
	em.randomness = 0.7
	em.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	em.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	em.visibility_aabb = aabb
	em.visibility_range_end = EMBERS_SEEN
	em.name = "Embers"
	return em


## What a grass fire throws up instead of sparks: a few flecks of burning
## grass lifted off the front on the warm air, glowing orange and dulling to
## red as they drift a little way downwind and go out. Not streaks, and not
## white: a stem of grass burns far cooler than a timber, and it is ash in a
## moment. They lift off the front itself (ground_fire moves the ring with it).
func _grass_flecks(ext: Vector3, aabb: AABB) -> GPUParticles3D:
	var pm := vfx._pm(Vector3.UP, 35.0, 0.15, 0.6, Vector3(0, 0.25, 0) + Vfx.WIND * 0.5, 0.6, 1.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.1
	pm.emission_ring_radius = ext.x * 0.8
	pm.emission_ring_inner_radius = ext.x * 0.5
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 2.0
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	pm.scale_curve = vfx._curve([Vector2(0, 0.6), Vector2(0.15, 1.0), Vector2(0.75, 0.7), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.12, 0.6, 1.0], [Color(1, 0.45, 0.12, 0), Color(1, 0.42, 0.1, 1), Color(0.85, 0.18, 0.04, 0.7), Color(0.5, 0.06, 0.01, 0)])
	var fq := QuadMesh.new()
	fq.size = Vector2(0.03, 0.04)
	# (a handful to the metre of front, however big it grows: a field alight
	# is a few hundred of these at most, against a wreck's sparks)
	var fl := vfx._sys(clampi(int(ext.x * 6.0), 6, 28), 1.6, pm, vfx.fleck_mat, fq)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.8
	fl.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY  # (facing the camera: SPARK_SHADER has no billboard of its own)
	fl.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	fl.visibility_aabb = aabb
	fl.visibility_range_end = EMBERS_SEEN
	fl.name = "Embers"
	return fl


## (view) The hot air over every fire that's alight and in sight, for the heat
## haze (HeatHaze).
func heat_sources(hh: HeatHaze) -> void:
	for b: Variant in burners:
		if not is_instance_valid(b):
			continue
		var h: Node3D = b
		var f := float(h.get_meta("fire", 0.0))
		# (is_visible_in_tree doesn't ask whether it's in the tree at all: a
		# destroyed vehicle is kept out of it for a while after it's cleared
		# away, its own fire with it, and burns on as its wreck instead)
		if f > 0.02 and h.is_inside_tree() and h.is_visible_in_tree():
			hh.add_fire(h.global_position, h.get_meta("ext", Vector3(0.5, 0.4, 0.5)), f)


## The fires (each holder with its strength, "fire", and size, "ext"), for
## the snow melting round them (SnowMelt).
func burning() -> Array:
	return burners


## (view) Every fire that's alight, seen or not, as [where, how hard (0..1),
## how big (make_fire's k, 0.45 a small one to 2.6 a house), what's burning
## (SMOKE_WOOD..SMOKE_GRASS)]: the smoke it pours into the air (WeatherGrid,
## SmokePlumes, SmokeShadow).
func fire_sources() -> Array:
	var out := []
	for b: Variant in burners:
		if is_instance_valid(b) and (b as Node3D).is_inside_tree():
			var f := float(b.get_meta("fire", 0.0))
			if f > 0.02:
				out.append([(b as Node3D).global_position, f, float(b.get_meta("k", 1.0)), int(b.get_meta(&"smoke_kind", Vfx.SMOKE_WOOD))])
	return out


## A fire made by make_fire at strength f (0..1): its smoke goes on thinly
## even as it dies down.
func set_fire(h: Node3D, f: float) -> void:
	set_burning(h, f, 0.3 + 0.7 * f if f > 0.0 else 0.0)


## The fire's out: what's left smoulders for `secs`, the smoke thinning
## away, then the holder frees itself.
## Unless `embers` is false, the ground under it smoulders as long (a patch the
## fire's size, as a grass fire leaves: see EMBER_LIFE).
func smoulder(h: Node3D, secs: float, embers := true) -> void:
	if not is_instance_valid(h):
		return
	h.set_meta(&"left", 1.0)  # (how much it has left to smoulder: _burn_smoke)
	set_burning(h, 0.0, 0.5)
	if embers and h.has_meta("ext") and Settings.get_v("decals"):
		var ext: Vector3 = h.get_meta("ext")
		var at := h.global_position
		var dc := vfx.ground_fires.ember_decal(Vector3(at.x, at.y - ext.y, at.z), maxf(ext.x, ext.z) * 2.6)
		dc.emission_energy = GroundFires.EMBER_GLOW
		vfx.ground_fires.embers.append([dc, 0.0, randf(), maxf(GroundFires.EMBER_LIFE, secs)])
	if h.get_parent() != vfx:
		var xf := h.global_transform
		h.get_parent().remove_child(h)
		vfx.add_child(h)
		h.global_transform = xf
	_smoulders.append([h, 0.0, secs])


var _brands_flying: Array = []  # [holder, from, to, t, secs, lift, wobble seed]


## A firebrand (Fires._brands): a burning fleck lofted out of a fire's column,
## floating and tumbling off downwind on an arc, shedding sparks, and coming
## down where the host says it lands. Looks only.
func firebrand(from: Vector3, to: Vector3) -> void:
	if _brands_flying.size() >= 24:
		return
	var d := Defs.flat(to - from).length()
	var pm := vfx._pm(Vector3.UP, 180.0, 0.1, 0.5, Vector3(0, 0.6, 0) + Vfx.WIND * 0.6, 0.6, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.4, 1.0], [Color(1, 1, 1, 1), Color(1, 0.6, 0.3, 0.8), Color(1, 0.4, 0.15, 0)])
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.12)
	var trail := vfx._sys(14, 0.55, pm, vfx.ember_mat, q)
	trail.one_shot = false
	trail.explosiveness = 0.0
	trail.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	trail.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	trail.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	var h := Vfx.part(trail)
	vfx.add_child(h)
	h.global_position = from
	Vfx.set_emitting(h, true)
	# (a brand floats: a few metres a second however far it goes)
	_brands_flying.append([h, from, to, 0.0, clampf(d / 5.5, 1.6, 5.0), 2.5 + d * 0.18, randf() * 10.0])


func _tick_brands(dt: float) -> void:
	for i in range(_brands_flying.size() - 1, -1, -1):
		var b: Array = _brands_flying[i]
		var h: Node3D = b[0]
		if not is_instance_valid(h):
			_brands_flying.remove_at(i)
			continue
		b[3] = float(b[3]) + dt
		var u := clampf(float(b[3]) / float(b[4]), 0.0, 1.0)
		var from: Vector3 = b[1]
		var to: Vector3 = b[2]
		# up on the heat first, then a long drift down on the wind, fluttering
		var arc := sin(PI * sqrt(u)) * float(b[5])
		var w := float(b[6])
		var flutter := Vector3(sin(w + u * 17.0), 0.0, cos(w * 1.3 + u * 13.0)) * 0.6 * sin(PI * u)
		h.global_position = from.lerp(to, u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65) + Vector3(0, arc, 0) + flutter
		if u >= 1.0:
			Vfx.set_emitting(h, false)
			vfx.get_tree().create_timer(0.8).timeout.connect(h.queue_free)
			_brands_flying.remove_at(i)


var _timed: Array = []  # [holder, t, fire_secs, smoke_secs]


## How far (s) a fire's smoke is run on when the view cuts to it: a puff's life.
const CATCH_UP := 9.0


## Runs every burning thing's smoke on to where it would be by now. Particles
## out of view are not moved, so a view that jumps to a wreck long alight found
## flames with no smoke, and then a first few puffs climbing off on their own.
## (Those too far off to be lit until the view came are lit over the next few
## frames, so it goes on looking for a moment.)
func catch_up() -> void:
	_catching = CATCH_FRAMES
	_caught.clear()
	_catch_smoke()


const CATCH_FRAMES := 20
var _catching := 0  # frames left of a catch-up
var _caught := {}  # the smoke already run on in it


func _catch_smoke() -> void:
	for b: Variant in burners:
		if not is_instance_valid(b):
			continue
		var column := (b as Node3D).get_node_or_null(^"Smoke") as SmokeColumn
		if column and column.emitting and not _caught.has(column):
			_caught[column] = true
			column.run_on(CATCH_UP)
		var s := (b as Node3D).get_node_or_null(^"Smoke") as GPUParticles3D
		if s and s.emitting and s.is_visible_in_tree() and not _caught.has(s):
			_caught[s] = true
			s.request_particles_process(CATCH_UP)


## Burns for `fire_s` seconds, then smoulders for `smoke_s` more and frees itself.
func burn_for(h: Node3D, fire_s: float, smoke_s: float) -> void:
	_timed.append([h, 0.0, fire_s, smoke_s])
	set_burning(h, 1.0, 1.0)


## How much the flames light their own smoke (1; FL_DEBUG_AIR_FLIP_GLOW
## turns it off and on for comparisons).
var fire_glow_k := 1.0


## The fire's light on its own smoke: each puff is lit dull orange as it
## leaves the flames and goes dark grey as it climbs away from them (the smoke
## shader fades it with the puff's age), so the undersides of the billows near
## the fire glow, mottled as the smoke is, and only where there's smoke.
func _smoke_glow(h: Node3D, fire: float) -> void:
	var s := h.get_node_or_null("Smoke") as GeometryInstance3D
	if s == null:
		return
	# (a fuel fire's smoke is lit from its vent alone; a burning house or wood
	# puts a whole roof of flame under its darker smoke)
	# (and once there's no flame there's no glow: burnt-out ground went on
	# lighting its smoke orange)
	var k := clampf(fire * 5.0, 0.0, 1.0) if s.has_meta(&"fuel_smoke") else 1.3 * clampf(fire * 1.2, 0.0, 1.0)
	Mats.set_inst(s, &"local_light", Vfx.FIRE_SMOKE_GLOW * k * fire_glow_k)


## Every fire's light on its smoke at once (for the off/on comparison).
func set_fire_glow(k: float) -> void:
	fire_glow_k = k
	for b: Variant in burners:
		if is_instance_valid(b):
			_smoke_glow(b, float(b.get_meta("fire", 0.0)))


func set_burning(h: Node3D, fire: float, smoke: float) -> void:
	if not is_instance_valid(h):
		return
	var f := h.get_node("Fire") as GeometryInstance3D
	var e := h.get_node("Embers") as GeometryInstance3D
	var s := h.get_node("Smoke") as GeometryInstance3D
	var fx := Settings.fx_mult()
	var grille := h.has_meta(&"engine_grille")
	if grille:
		smoke = maxf(fire, smoke)
		Mats.set_inst(s, &"grille_heat", fire)
	_burn_flames(h, f, e, fire, fx, grille)
	_burn_brands(h, fire, fx)
	_burn_smoke(h, s, fire, smoke, fx)
	if grille and not Vfx.gl:
		_leak(s, fire > 0.0, smoke)
	_burn_sound(h, fire)
	h.set_meta("fire", fire)
	_smoke_glow(h, fire)
	_show_while_burning(h, f, e, s)


## An engine deck's smoke. A hull that is only hurt leaks a thin haze, drawn from
## the dust's soft wisps: a burning one's dense billows, few and far between
## behind a tank on the move, were a string of grey balls.
func _leak(s: GeometryInstance3D, alight: bool, smoke: float) -> void:
	if alight:
		var frames: Vector2 = Vfx.SMOKE_LOOKS[Vfx.SMOKE_FUEL].frames
		s.material_override = vfx.flare_smoke_mat
		Mats.set_inst(s, &"frame_start", frames.x)
		Mats.set_inst(s, &"frame_end", frames.y)
	else:
		s.material_override = vfx.dust_smoke_mat
		Vfx.baked(s, Vfx.DUST_F0 + 12.0, Vfx.DUST_F1 + 8.0, 0.2 + 0.35 * smoke)


## A burning thing's flames and embers, as strong as its fire.
func _burn_flames(h: Node3D, f: GeometryInstance3D, e: GeometryInstance3D, fire: float, fx: float, grille: bool) -> void:
	Vfx.set_emitting(f, fire > 0.02 and not grille and not h.has_meta(&"no_flames"))
	if f is FilmedFire:
		(f as FilmedFire).strength = fire
	elif Vfx.is_emitting(f):
		Vfx.set_ratio(f, clampf((0.25 + 0.75 * fire) * fx, 0.05, 1.0))
		# a fire dying down burns low
		if not f.has_meta(&"own_sizes"):
			Vfx.pm_set(f, &"scale_max", float(Vfx.pm_get(f, &"scale_min")) * (1.15 + 0.6 * fire))
	Vfx.set_emitting(e, fire > 0.2)
	if Vfx.is_emitting(e):
		Vfx.set_ratio(e, clampf(fire * fx, 0.05, 1.0))


## The burning brands a roaring fire throws (Fires._brands).
func _burn_brands(h: Node3D, fire: float, fx: float) -> void:
	var br := h.get_node_or_null("Brands") as GeometryInstance3D
	if br:
		# (only a fire that's roaring throws them: Fires._brands)
		Vfx.set_emitting(br, fire > 0.6)
		if Vfx.is_emitting(br):
			Vfx.set_ratio(br, clampf((fire - 0.5) * 2.0 * fx, 0.05, 1.0))
		br.visible = fire > 0.6


## A burning thing's smoke: black while it burns, paling as it goes out.
func _burn_smoke(h: Node3D, s: GeometryInstance3D, fire: float, smoke: float, fx: float) -> void:
	Vfx.set_emitting(s, smoke > 0.02)
	if s is SmokeColumn:
		if smoke > 0.02:
			var left := float(h.get_meta(&"left", 1.0))
			(s as SmokeColumn).burn(smoke * left, clampf(1.0 - fire / 0.15, 0.0, 1.0) * 0.8 * (1.0 - left if h.has_meta(&"left") else 1.0))
		return
	if Vfx.is_emitting(s) and h.has_meta(&"smoke_kind"):
		# a fire going out stops pouring soot: what smoulders on after it is
		# thin pale smoke, grey-white off wood and even off a burnt-out hulk
		# (in eighths, so the browser build's copies of the material stay few)
		# (only once the flames are all but out: while anything still burns
		# a wreck pours black)
		var pale := snappedf(clampf(1.0 - fire / 0.15, 0.0, 1.0) * 0.8, 0.125)
		if s.has_meta(&"fuel_smoke") and h.has_meta(&"left"):
			# (burnt-out fuel pales as it thins, not all at once: the thick black
			# puffs already in the air turned to balls of wool round the wreck)
			pale = snappedf(pale * (1.0 - float(h.get_meta(&"left"))), 0.125)
		var sc: Variant = Mats.get_inst(s, &"smoulder_col")
		if sc is Vector4 and not is_equal_approx((sc as Vector4).w, pale):
			var v: Vector4 = sc
			v.w = pale
			Mats.set_inst(s, &"smoulder_col", v)
	if Vfx.is_emitting(s):
		# A smouldering vent still emits continuously. Modulate its density
		# so adjacent billows overlap even before the flames take hold.
		if s.has_meta(&"fuel_smoke"):
			Vfx.set_ratio(s, fx)
			# (a wreck burning low still pours thick black smoke: it thins
			# only once there's little left alight)
			Mats.set_inst(s, &"smoke_density", clampf(smoke * 1.8, 0.0, 1.0) * float(h.get_meta(&"left", 1.0)))
		else:
			Vfx.set_ratio(s, clampf(smoke * fx, 0.05, 1.0))


## A fire's roar, as loud as it burns, and only while it does.
func _burn_sound(h: Node3D, fire: float) -> void:
	var snd := h.get_node_or_null("Snd") as AudioStreamPlayer3D
	if snd and snd.stream:
		snd.volume_db = linear_to_db(maxf(fire, 0.001)) - 6.0 + 3.0 * float(h.get_meta("k", 1.0))
		if fire > 0.02 and not snd.playing and snd.is_inside_tree():
			snd.play(randf() * 3.0)
		elif fire <= 0.02 and snd.playing:
			snd.stop()


## A fire's parts are shown while it burns or smokes, and hidden once the
## last of its smoke has drifted away.
func _show_while_burning(h: Node3D, f: GeometryInstance3D, e: GeometryInstance3D, s: GeometryInstance3D) -> void:
	if Vfx.is_emitting(f) or Vfx.is_emitting(s):
		f.visible = true
		e.visible = true
		s.visible = true
		if h.has_meta("off_at"):
			h.remove_meta("off_at")
	elif f.visible and not h.has_meta("off_at"):
		# hide once the last of the smoke has drifted away
		h.set_meta("off_at", Time.get_ticks_msec() / 1000.0 + float(s.get(&"lifetime")) + 1.0)


## Fires set to burn for a while (burn_for) die down, then their smoke.
func _tick_timed_burns(dt: float) -> void:
	for i in range(_timed.size() - 1, -1, -1):
		var tb: Array = _timed[i]
		if not is_instance_valid(tb[0]):
			_timed.remove_at(i)
			continue
		tb[1] += dt
		var fire := clampf(1.0 - (tb[1] - tb[2] * 0.6) / (tb[2] * 0.4), 0.0, 1.0)
		var smk := clampf(1.0 - (tb[1] - tb[2]) / maxf(1.0, tb[3]), 0.0, 1.0)
		set_burning(tb[0], fire, maxf(smk, 0.25 if fire > 0.0 else 0.0))
		if tb[1] > tb[2] + tb[3] + 8.0:
			tb[0].queue_free()
			_timed.remove_at(i)


## Fire lights flicker, and fires due out go out.
func _tick_burners() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# FL_DEBUG_STEADY_FIRE: fires hold one brightness, so pictures taken one
	# after another compare like with like
	if OS.has_environment("FL_DEBUG_STEADY_FIRE"):
		t = 0.0
	for i in range(burners.size() - 1, -1, -1):
		if not is_instance_valid(burners[i]):
			burners.remove_at(i)
			continue
		var h: Node3D = burners[i]
		var l := h.get_node("Glow") as OmniLight3D
		var f := float(h.get_meta("fire"))
		# fires flicker and gutter: a fast shimmer over slower surges
		var kk := float(h.get_meta("k", 1.0))
		l.light_energy = f * vfx.fire_light * (0.7 + 0.35 * kk) * (1.0 + 0.3 * sin(t * 17.0 + i * 1.7) + 0.2 * sin(t * 29.0 + i) + 0.25 * sin(t * 3.1 + i * 0.6)) if f > 0.02 else 0.0
		l.visible = f > 0.02 and not Vfx.gl and not h.has_meta(&"unlit")  # (no fire light in the browser build: see Fx)
		if h.has_meta("off_at") and t > float(h.get_meta("off_at")):
			h.remove_meta("off_at")
			for nm: String in ["Fire", "Embers", "Smoke"]:
				(h.get_node(nm) as GeometryInstance3D).visible = false


## Smouldering fires smoke less and less, then go.
func _tick_smoulders(dt: float) -> void:
	for i in range(_smoulders.size() - 1, -1, -1):
		var sm: Array = _smoulders[i]
		var hs: Node3D = sm[0]
		if not is_instance_valid(hs):
			_smoulders.remove_at(i)
			continue
		sm[1] = float(sm[1]) + dt
		var left := 1.0 - float(sm[1]) / float(sm[2])
		if left > 0.0:
			if int(sm[1] * 2.0) != int((float(sm[1]) - dt) * 2.0):
				hs.set_meta(&"left", left)
				set_burning(hs, 0.0, 0.5 * left)
		elif float(sm[1]) > float(sm[2]) + 10.0:
			hs.queue_free()
			_smoulders.remove_at(i)
		elif Vfx.is_emitting(hs.get_node("Smoke") as GeometryInstance3D):
			set_burning(hs, 0.0, 0.0)
