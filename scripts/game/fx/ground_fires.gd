class_name GroundFires
extends RefCounted
## Grass fires as they look (Vfx owns the nodes; Fires decides where they
## spread): a front of low flames creeping out over black ground, its smoke,
## and the embers left glowing where it has burnt. Vfx starts one for each
## burning patch and ticks them every frame.

## How much there must be to burn (Fires.fuel_at) for a grass fire to stand up
## in flames: open grass (0.3) smoulders along a glowing line, scrub and
## undergrowth (0.55 up) and grass soaked in fuel (0.8 up) flame.
const GRASS_FLAME_FUEL := 0.45
## How much there is to burn (Fires.fuel_at) where a wreck's fuel has run out
## over the ground (Fires.fuel_spill starts those at 0.8 up).
const SPILL_FUEL := 0.78
## Embers: ground a grass fire has burnt over smoulders for a while after the
## flames have gone by, glowing through the ash in cracks and spots that
## flicker and die away as they cool. At night that glow is what's left of a
## burnt field: a dull red scatter where the fire went, brightest just behind
## its front. A decal of glowing cracks over the burn (emissive only, ground
## only), growing with the fire and fading out EMBER_LIFE seconds after it's
## done. By day the sun swamps it, as it does a real one. Looks only.
const EMBER_LIFE := 75.0
## How brightly fresh embers glow (the decal's emission energy).
const EMBER_GLOW := 1.5
const CATCH := 2.5  # how long spilt fuel takes to be alight all over (s)

## The effects these fires are part of: their nodes are its children, and
## its fires, materials and particle helpers make them.
var vfx: Vfx
## The draw order of what lies on the ground or a wall, among the see-through
## things: before the smoke, dust and flames (0), which always stand in front of it.
const GROUND_LAYER := -1
## The field is sodden (Trench Assault's November mud): grass fires on it
## scorch and smoke, and leave no bed of glowing embers. Looks only.
var sodden := false
var embers: Array = []  # [decal, age, flicker seed, life]: fires that have gone out, cooling
var _ground_fires: Array = []  # [holder, t, life, radius, scars done, embers (Decal or null)]
var _burn_shader: Shader


func _init(owner: Vfx) -> void:
	vfx = owner


## A patch of embers `d` across at p (ground only), not yet glowing.
func ember_decal(p: Vector3, d: float) -> Decal:
	var dc := Decal.new()
	dc.texture_albedo = vfx.ember_mask
	dc.texture_emission = vfx.ember_tex
	dc.emission_energy = 0.0
	dc.albedo_mix = 1.0
	dc.cull_mask = Res.GROUND_DECAL_LAYER
	dc.upper_fade = 0.4
	dc.lower_fade = 0.4
	dc.distance_fade_enabled = true
	dc.distance_fade_begin = 170.0
	dc.distance_fade_length = 40.0
	dc.size = Vector3(d, 1.0, d)
	dc.add_to_group(WebDecals.GROUP)
	vfx.add_child(dc)
	dc.global_position = p
	dc.rotation.y = randf() * TAU
	return dc


## How embers flicker as the air over them stirs: two slow waves out of step,
## one per patch.
static func ember_flicker(t: float, seed_k: float) -> float:
	return 0.78 + 0.14 * sin(t * 2.3 + seed_k * 6.0) + 0.08 * sin(t * 5.7 + seed_k * 13.0)


## A grass fire `r` across at p, burning `life` seconds: a ring of low flames
## creeping outward over black ground, pale smoke, and the grass gone after.
## A grass fire (Fires.start_patch); `fuel` 0..1 how much there is to burn
## there, which sets how high it flames: a low creeping line over open grass,
## flames over a man's height through scrub and undergrowth.
func start(p: Vector3, r: float, life: float, fuel := 0.5) -> void:
	if _ground_fires.size() >= 24:
		var old: Array = _ground_fires.pop_front()
		vfx.fire_views.smoulder(old[0], 8.0, false)
		if is_instance_valid(old[5]):
			embers.append([old[5], 0.0, randf(), EMBER_LIFE])
	var oily := fuel >= SPILL_FUEL
	var h := _light(p, r, fuel, oily)
	var ember: Decal = null
	vfx.ground_scorch(Vector3(p.x, 0.0, p.z), r * 2.3)
	# (not in the browser, where a patch of ground draws only 8 marks
	# (WebDecals): there the fire's burnt ground is its one mark, and the
	# glowing line of its bed shows it burning)
	if Settings.get_v("decals") and not WebDecals.compat and (oily or not sodden):
		ember = ember_decal(Vector3(p.x, 0.0, p.z), r)
	_ground_fires.append([h, 0.0, life, r, 0, ember])


## The fire itself: its flames, smoke, light and the ground it burns.
func _light(p: Vector3, r: float, fuel: float, oily: bool) -> Node3D:
	# (burning fuel run out over the grass from a wreck smokes as black as
	# the wreck does: Fires.fuel_spill)
	var h := vfx.fire_views.make_fire(Vector3(r * 0.5, 0.25, r * 0.5), Vfx.SMOKE_FUEL if oily else Vfx.SMOKE_GRASS, false, true)
	# Short open grass doesn't stand up in flames you'd see from above: it
	# goes in a line of glowing, smoking embers creeping out through the
	# stalks, a lick of flame here and there too small to pick out. Drawn as
	# a field of tiny flames it only glittered, so there the front is the
	# glowing line on the ground (BURN_SHADER's "bed") and the flecks lifting
	# off it, and only scrub and undergrowth, or grass soaked in fuel, burn
	# with flames standing up out of them.
	var flames := fuel >= GRASS_FLAME_FUEL
	# (from footage they can be drawn as low as they are, and only here and there)
	if not flames and not FilmedBlasts.wanted():
		h.set_meta(&"no_flames", true)
	vfx.add_child(h)
	# (on the ground where it burns, which may be a hillside)
	h.global_position = Vector3(p.x, p.y + 0.25, p.z)
	_ground_fire_bed(h, p, r, fuel, flames)
	_ground_fire_flames(h, r, fuel, oily)
	_ground_fire_smoke(h, r, fuel, oily)
	# (its light from the height of the flames, not from the ground they burn
	# on, where it only grazed the grass round it: a burning field lights the
	# ground well out round it)
	var glow := h.get_node("Glow") as OmniLight3D
	glow.position.y = 1.0 + r * 0.08
	glow.omni_range = maxf(glow.omni_range, (7.0 + r * 1.4) * (0.6 + 0.4 * fuel))
	vfx.fire_views.set_fire(h, 1.0)
	return h


## A grass fire's ground itself: a glowing line where the flames meet the
## grass and black, ember-flecked ground behind it (drawn on every setting:
## without it the flames stand on green grass).
func _ground_fire_bed(h: Node3D, p: Vector3, r: float, fuel: float, flames: bool) -> void:
	# (it runs out further downwind and uphill: BURN_SHADER's "drive", and
	# the flames, flecks and the grass it clears lean that way with it)
	var drive := _fire_drive(p)
	var burn := _burn_disc(burn_reach(r), h.global_position)
	var bm := burn.material_override as ShaderMaterial
	bm.set_shader_parameter(&"fuel", fuel)
	bm.set_shader_parameter(&"bed", 0.0 if flames else 1.0)
	bm.set_shader_parameter(&"pool", 1.0 if fuel >= SPILL_FUEL else 0.0)
	bm.set_shader_parameter(&"drive", drive)
	bm.set_shader_parameter(&"sodden", 1.0 if sodden else 0.0)
	h.set_meta(&"drive", drive)
	# (and each at its own pace: some take hold at once and run, some smoulder
	# a while before they get going; scrub and brush slower than dry grass)
	h.set_meta(&"pace", randf_range(0.35, 0.75) + 0.25 * fuel)
	h.add_child(burn)
	h.set_meta(&"burn", burn)


## A grass fire's flames: a ring of small tongues along its front, or over
## spilt fuel a pool of broad sheets of flame.
func _ground_fire_flames(h: Node3D, r: float, fuel: float, oily: bool) -> void:
	var fl := h.get_node("Fire") as GeometryInstance3D
	if fl is FilmedFire:
		var film := fl as FilmedFire
		if oily:
			h.set_meta(&"pool", true)  # (spilt fuel burns all over at once)
			film.pool(r * 0.8)
			film.caught = 0.0
			return
		# (ankle to knee high in dry grass, above a man in brush)
		var burn: MeshInstance3D = h.get_meta(&"burn")
		var at := h.global_position
		film.position.y = -0.25
		film.creep(r, 0.25 + 0.4 * fuel if fuel >= GRASS_FLAME_FUEL else 0.3, 0.8 + 2.2 * fuel if fuel >= GRASS_FLAME_FUEL else 1.2, burn.material_override as ShaderMaterial, func(way: Vector2) -> float:
			var out := Vector3(way.x, 0.0, way.y) * r
			return (vfx.world.ground_y(at + out) - vfx.world.ground_y(at)) / r if vfx.world else 0.0)
		return
	Vfx.pm_set(fl, &"emission_shape", ParticleProcessMaterial.EMISSION_SHAPE_RING)
	Vfx.pm_set(fl, &"emission_ring_axis", Vector3.UP)
	Vfx.pm_set(fl, &"emission_ring_height", 0.1)
	Vfx.pm_set(fl, &"emission_ring_radius", r * 0.4)
	Vfx.pm_set(fl, &"emission_ring_inner_radius", r * 0.25)
	# many small short-lived tongues bent over by the wind rather than a few
	# tall ones climbing on their own heat, as high as there is fuel to feed
	# them: ankle to knee high in grass, above a man in brush
	# (their sizes stay as set here, a spread from small to tall, rather than
	# set_burning's narrow band, which stood them in rows of even tongues)
	fl.set_meta(&"own_sizes", true)
	if oily:
		# Spilt fuel burns as a pool, not a front: all over the wet ground at
		# once, in a few broad sheets of flame that merge and roll up
		# together, waist to head high, leaning with the wind and feeding the
		# black smoke (the same flame as the wreck's own: fuel_flame_mat).
		# Not a ring of separate tongues, which read as birthday candles.
		h.set_meta(&"pool", true)
		Vfx.pm_set(fl, &"emission_ring_inner_radius", 0.0)
		Mats.set_material(fl, vfx.fuel_flame_mat)
		Vfx.pm_set(fl, &"scale_min", 0.8)
		Vfx.pm_set(fl, &"scale_max", 2.1)
		Vfx.pm_set(fl, &"initial_velocity_min", 0.3)
		Vfx.pm_set(fl, &"initial_velocity_max", 1.0)
		Vfx.pm_set(fl, &"gravity", Vector3(0, 1.4, 0) + Fires.WIND * 0.7)
		Vfx.pm_set(fl, &"scale_curve", vfx._curve([Vector2(0, 0.45), Vector2(0.25, 1.0), Vector2(0.7, 0.85), Vector2(1, 0.25)]))
		fl.set(&"amount", clampi(int(r * 9.0), 10, 36))
		fl.set_meta(&"amount", fl.get(&"amount"))
		fl.set(&"lifetime", 1.2)
	else:
		Mats.set_material(fl, vfx.grass_flame_mat)
		Vfx.pm_set(fl, &"scale_min", 0.05 + 0.3 * fuel)
		Vfx.pm_set(fl, &"scale_max", 0.2 + 0.85 * fuel)
		Vfx.pm_set(fl, &"initial_velocity_min", 0.1)
		Vfx.pm_set(fl, &"initial_velocity_max", 0.2 + 0.4 * fuel)
		Vfx.pm_set(fl, &"gravity", Vector3(0, 0.4 + 0.9 * fuel, 0) + Fires.WIND * 1.1)
		# (enough flames for the whole front once it has spread out: while it is
		# still small only part of them burn, see _process, so the edge stays a
		# line of fire at every size rather than thinning into separate tongues)
		fl.set(&"amount", clampi(int(r * 40.0), 32, 140))
		fl.set_meta(&"amount", fl.get(&"amount"))
		fl.set(&"lifetime", 0.3 + 0.3 * fuel)


## A grass fire's smoke, off its burning front.
func _ground_fire_smoke(h: Node3D, r: float, fuel: float, oily: bool) -> void:
	var sm := h.get_node("Smoke") as GeometryInstance3D
	sm.position = Vector3(0, 0.3, 0)
	# (off the burning front, not the black ground inside it: _process moves
	# the ring out with the front)
	Vfx.pm_set(sm, &"emission_shape", ParticleProcessMaterial.EMISSION_SHAPE_RING)
	Vfx.pm_set(sm, &"emission_ring_axis", Vector3.UP)
	Vfx.pm_set(sm, &"emission_ring_height", 0.2)
	Vfx.pm_set(sm, &"emission_ring_radius", r * 0.4)
	Vfx.pm_set(sm, &"emission_ring_inner_radius", r * 0.3)
	# (spilt fuel's black smoke climbs off it in a column, as the wreck's does,
	# and is no broader than the burning pool: the wreck still shows under it)
	Vfx.pm_set(sm, &"scale_min", (1.9 if oily else 2.4) * Vfx.DUST_GROW)
	Vfx.pm_set(sm, &"scale_max", (2.8 if oily else 4.0) * Vfx.DUST_GROW)
	if oily:
		# (few and broad, ragged wisps drawn in towards the wreck's column,
		# not a scatter of small black balls round it)
		sm.set(&"amount", maxi(8, int(int(sm.get(&"amount")) * 0.45)))
		sm.set_meta(&"amount", sm.get(&"amount"))
		# (and gone while they still hang together: further up, so few of them
		# drifted off one by one, a string of black balls across the sky)
		sm.set(&"lifetime", 3.6)
		Vfx.pm_set(sm, &"scale_curve", vfx._curve([Vector2(0, 0.9), Vector2(0.3, 1.4), Vector2(1, 2.7)]))
	else:
		# (small where it leaves the grass, opening out into a broad drifting
		# haze as the wind lays it over: the puffs overlap into one veil)
		Vfx.pm_set(sm, &"scale_curve", vfx._curve([Vector2(0, 0.45), Vector2(0.3, 1.2), Vector2(1, 3.4)]))
	# (and hardly there as it leaves the fire: thick from the first, each young
	# puff was a ball of cotton wool sitting on the front, or of coal on the pool)
	var look: Dictionary = Vfx.SMOKE_LOOKS[Vfx.SMOKE_FUEL if oily else Vfx.SMOKE_GRASS]
	var young: Color = look.c0
	var aged: Color = look.c1
	var peak := float(look.peak) * (0.6 if oily else 1.0)
	Vfx.pm_set(sm, &"color_ramp", vfx._ramp([0.0, 0.12, 0.38, 0.65, 1.0], [Color(young, 0.0), Color(young, peak * 0.22), Color(young, peak * 0.85), Color(young.lerp(aged, 0.6), peak * 0.5), Color(aged, 0.0)]))
	# (thin over open grass; brush and scrub, with more to burn and more of
	# it green, put up more, and browner)
	Mats.set_inst(sm, &"smoke_density", 1.0 if oily else float(Vfx.SMOKE_LOOKS[Vfx.SMOKE_GRASS].dens) * (0.7 + 0.6 * fuel))


## Which way a grass fire at p runs fastest, and how much faster than it
## backs (BURN_SHADER's "drive"): with the wind, and up a slope, where the
## flames lean over the grass ahead and dry it before they reach it. Looks
## only: where it spreads to is Fires'.
func _fire_drive(p: Vector3) -> Vector2:
	var d := Vector2(Fires.WIND.x, Fires.WIND.z).normalized() * 0.22
	if vfx.world:
		var h := 2.0
		var gx: float = vfx.world.ground_y(p + Vector3(h, 0, 0)) - vfx.world.ground_y(p - Vector3(h, 0, 0))
		var gz: float = vfx.world.ground_y(p + Vector3(0, 0, h)) - vfx.world.ground_y(p - Vector3(0, 0, h))
		# (a one-in-five slope about as much again as the wind)
		d += Vector2(gx, gz) / (2.0 * h) * 1.1
	return d.limit_length(0.4)


## How far from its middle the ground burnt by a fire `r` across can reach: the
## front's fastest stretch (1.3 of it), and the singed, frayed grass past that
## (BURN_SHADER). A mesh any smaller cuts the burn off along its own edge.
static func burn_reach(r: float) -> float:
	return r * 1.45 + 1.0


## One of each kind of ground fire at p, drawn once behind the loading screen:
## embers in short grass, scrub in flames, spilt fuel. The shaders that move
## their smoke and flecks and the one that chars the ground are nothing else's,
## and left to the first grass fire of a battle they could stop the picture for
## half a second. Whoever asks frees them.
func prewarm(p: Vector3) -> Array[Node3D]:
	var lit: Array[Node3D] = []
	for fuel: float in [0.0, GRASS_FLAME_FUEL, SPILL_FUEL]:
		var h := _light(p, 2.0, fuel, fuel >= SPILL_FUEL)
		# (it is no heat source, to thaw the snow)
		vfx.fire_views.burners.erase(h)
		# (its ground up here with it, where the eye is looking)
		var disc := _burn_disc(2.0, Vector3(p.x, vfx.world.ground_y(p) if vfx.world else p.y, p.z))
		(disc.material_override as ShaderMaterial).set_shader_parameter(&"front", 1.0)
		h.add_child(disc)
		lit.append(h)
	return lit


## The ground under a grass fire, out to `r` round `centre` (draped over the
## ground there): charred black inside the fire's front, a ragged glowing line
## along the front itself, embers dying out behind it. BURN_SHADER draws it
## from the front's radius, which the fire sets as it spreads.
func _burn_disc(r: float, centre: Vector3) -> MeshInstance3D:
	const RINGS := 7
	const SEGS := 28
	# (each corner's height looked up once: up to six triangles share it)
	var at := PackedVector3Array()
	for ri in RINGS + 1:
		for si in SEGS:
			var a := float(si) * TAU / float(SEGS)
			var d := r * float(ri) / float(RINGS)
			var q := Vector3(cos(a) * d, 0.06, sin(a) * d)
			if vfx.world:
				q.y += vfx.world.ground_y(centre + Vector3(q.x, 0.0, q.z)) - centre.y
			at.append(q)
	var corners := PackedInt32Array()
	for ri in RINGS:
		for si in SEGS:
			var here := ri * SEGS + si
			var next := ri * SEGS + (si + 1) % SEGS
			corners.append_array([here, next, next + SEGS, here, next + SEGS, here + SEGS])
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = at
	shape[Mesh.ARRAY_INDEX] = corners
	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	var mi := MeshInstance3D.new()
	mi.mesh = ground
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _burn_shader == null:
		_burn_shader = Shader.new()
		_burn_shader.code = Vfx.BURN_SHADER
	var m := ShaderMaterial.new()
	m.shader = _burn_shader
	m.set_shader_parameter(&"noise_tex", vfx.noise_tex)
	m.set_shader_parameter(&"front", 0.0)
	m.set_shader_parameter(&"seed", randf() * 10.0)
	# (drawn before the smoke and dust: it lies on the ground, so all of them
	# stand in front of it. Sorted with them by distance, the burn's middle,
	# often nearer the eye than a cloud's, painted it over the dust and smoke
	# rising out of it, a dark star on top of the cloud.)
	m.render_priority = GROUND_LAYER
	mi.material_override = m
	return mi


## Burnt-out fires' embers cool and go.
func tick_embers(dt: float, clock: float) -> void:
	for i in range(embers.size() - 1, -1, -1):
		var em: Array = embers[i]
		em[1] = float(em[1]) + dt
		var dc_e: Decal = em[0]
		var cool := 1.0 - float(em[1]) / float(em[3])
		if cool <= 0.0 or not is_instance_valid(dc_e):
			if is_instance_valid(dc_e):
				dc_e.queue_free()
			embers.remove_at(i)
			continue
		# (cooling: bright at first, the last of it a dull red speckle)
		dc_e.emission_energy = EMBER_GLOW * cool * cool * cool * ember_flicker(clock, float(em[2]))
		dc_e.modulate.a = minf(1.0, cool * 3.0)


## Grass fires' fronts creep outward and burn out into smoulders.
func tick(dt: float, clock: float) -> void:
	for i in range(_ground_fires.size() - 1, -1, -1):
		var gf: Array = _ground_fires[i]
		var hg: Node3D = gf[0]
		gf[1] = float(gf[1]) + dt
		var u := float(gf[1]) / float(gf[2])
		var r: float = gf[3]
		var ember: Decal = gf[5] if is_instance_valid(gf[5]) else null
		if u >= 1.0 or not is_instance_valid(hg):
			_ground_fires.remove_at(i)
			if is_instance_valid(hg):
				vfx.fire_views.smoulder(hg, 12.0, false)
			if ember:
				embers.append([ember, 0.0, randf(), EMBER_LIFE])
			continue
		# the fire front creeps outward, leaving black ground and no grass
		var gfl := hg.get_node("Fire") as GeometryInstance3D
		var ring := r * (0.4 + 0.6 * pow(u, float(hg.get_meta(&"pace", 0.5))))
		var lean: Vector2 = hg.get_meta(&"drive", Vector2.ZERO) * ring * 0.55
		var lean3 := Vector3(lean.x, 0.0, lean.y)
		if ember:
			# the burnt ground behind the front glows, coming up as it's burnt over
			ember.size = Vector3(ring * 2.2, 1.0, ring * 2.2)
			ember.emission_energy = EMBER_GLOW * smoothstep(0.0, 0.25, u) * ember_flicker(clock, float(i) * 0.37)
		var burn: MeshInstance3D = hg.get_meta(&"burn", null)
		if burn:
			var bm := burn.material_override as ShaderMaterial
			bm.set_shader_parameter(&"front", ring)
			bm.set_shader_parameter(&"heat", 1.0 - smoothstep(0.75, 1.0, u) * 0.7)
		# the same flames to the metre of front as it lengthens
		var heat := 1.0 if int(gf[4]) == 0 else 0.4
		if gfl is FilmedFire:
			(gfl as FilmedFire).front = ring
			(gfl as FilmedFire).caught = minf(1.0, float(gf[1]) / CATCH)
			# (no smoke before there is fire: the first puffs lay on the sand like rocks)
			(hg.get_node("Smoke") as GeometryInstance3D).visible = float(gf[1]) > CATCH * 0.6
		else:
			Vfx.set_ratio(gfl, clampf((0.25 + 0.75 * heat) * maxf(0.7, Settings.fx_mult()) * ring / r, 0.05, 1.0))
		# (the band the ragged front wanders through, BURN_SHADER)
		Vfx.pm_set(gfl, &"emission_ring_radius", ring * 1.15)
		# (a pool of spilt fuel burns all over until it's gone, not at a front)
		Vfx.pm_set(gfl, &"emission_ring_inner_radius", 0.0 if hg.has_meta(&"pool") else ring * 0.7)
		if not gfl is FilmedFire:  # (whose shader leans it with the front)
			gfl.position = lean3
		var gem := hg.get_node("Embers") as GeometryInstance3D
		gem.position = lean3
		var gsm := hg.get_node("Smoke") as GeometryInstance3D
		gsm.position = Vector3(lean3.x, gsm.position.y, lean3.z)
		Vfx.pm_set(gsm, &"emission_ring_radius", ring * 1.05)
		Vfx.pm_set(gsm, &"emission_ring_inner_radius", ring * 0.75)
		Vfx.pm_set(gem, &"emission_ring_radius", ring * 1.1)
		Vfx.pm_set(gem, &"emission_ring_inner_radius", ring * 0.8)
		hg.set_meta("ext", Vector3(ring, 0.25, ring))  # (the heat haze spreads with it)
		if u > 0.8 and int(gf[4]) == 0:
			gf[4] = 1
			vfx.fire_views.set_fire(hg, 0.4)
		if vfx.world and vfx.world.atmo and vfx.world.atmo.grass and int(gf[1] / 3.0) != int((float(gf[1]) - dt) / 3.0):
			vfx.world.atmo.grass.scar(hg.global_position + lean3, ring * (1.0 + lean.length() / maxf(ring, 0.01) * 0.6) + 0.7, 1.0)  # (out over the singed edge, BURN_SHADER)
