extends Node
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _ready() -> void:
	TestRun.watch()
	Settings.v.effects = 2
	for recipe: Array in Sfx._recipes():
		if recipe[0] not in ["mortar", "cannon", "explosion", "small_boom", "big_boom", "ac40", "ac105"]:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 712
		var sound: AudioStreamWAV = recipe[1].call(rng)
		var peak := 0
		var early := 0.0
		var late := 0.0
		var count := sound.data.size() >> 1
		for i in count:
			var sample := sound.data.decode_s16(i * 2)
			peak = maxi(peak, absi(sample))
			if i < 2205: early += float(sample) * sample
			if i >= count - 2205: late += float(sample) * sample
		check(peak > 12000 and peak < 30000, "%s keeps a strong transient with unclipped headroom" % recipe[0])
		check(sound.data.decode_s16(0) == 0 and sound.data.decode_s16(sound.data.size() - 2) == 0, "%s starts and ends without a discontinuity" % recipe[0])
		check(early > late * 10.0, "%s decays after its report" % recipe[0])
		rng.seed = 712
		var repeated: AudioStreamWAV = recipe[1].call(rng)
		check(sound.data == repeated.data, "%s synthesis repeats from its seed" % recipe[0])
	Vfx.gl = "--cpu-effects" in OS.get_cmdline_user_args()
	var field = load("res://tests/fixtures/effects-field.gd").new()
	add_child(field)
	var v: Vfx = field.fx.vfx
	# (the simulated clouds and sprays, which Low and the browser still use)
	OS.set_environment("FL_NO_FILMS", "1")
	var first_spray := v.get_child_count()
	check(v.wave_mat.render_priority < WaterView.SURFACE_PRIORITY, "Screen refraction draws before transparent water")
	v.splash(Vector3.ZERO, 2.6)
	var spray_column := v.get_child(first_spray) as GeometryInstance3D
	var gravity: Vector3 = Vfx.pm_get(spray_column, &"gravity")
	var speed: float = Vfx.pm_get(spray_column, &"initial_velocity_max")
	check(gravity.y < 0 and 2.0 * speed / -gravity.y < float(spray_column.get("lifetime")), "The highest spray can fall back to the water before the column disappears")
	# A rotated finite wall on elevated ground. Call burst through the same
	# spatial index the game uses, then recycle its surface in the open.
	var wall := Structure.new()
	wall.eid = 77
	wall.radius = 3.0
	wall.position = Vector3(4, 40, 4)
	wall.yaw = PI * 0.25
	wall.parts = [StructureParts.part(Vector3.UP * 0.5, Vector3(4, 1, 0.6), Nav.LOW, Nav.LOW)]
	field._shash_add(wall)
	var across := Vector3.BACK.rotated(Vector3.UP, wall.yaw)
	var normal := Vector2(across.x, across.z)
	var near_wall := wall.position - across * 1.3
	var probe := v.blasts.burst(near_wall, 1.4, "he", 1.0)
	check(probe.face_count == 1, "A single rotated wall presents one face to the burst")
	check(is_equal_approx(probe.faces[0].z, 1.0), "Cover starts at the near edge of the wall")
	check(probe.skirt_face(normal * 2, 0.2, 0.2) != Vector4.ZERO, "Low dust reaches the wall")
	check(probe.skirt_face(-normal * 2, 0.2, 0.2) == Vector4.ZERO, "Dust travelling away stays free")
	check(probe.skirt_face(normal * 2, 0.2, 1.5) == Vector4.ZERO, "Smoke clears the wall top")
	check(probe.skirt_face(normal * 2 + normal.orthogonal() * 8, 0.1, 0.2) == Vector4.ZERO, "Dust can pass the wall end")
	field._shash_remove(wall)
	wall.free()
	v.blasts._process(20.0)
	probe.material.set_shader_parameter("shape_bias", 2.0)
	var reused := v.blasts.burst(near_wall, 1.4, "he", 1.0)
	check(absf(float(reused.material.get_shader_parameter("shape_bias"))) <= 1.0, "A recycled blast receives a fresh bounded cloud shape")
	check(reused == probe and reused.face_count == 0 and int(reused.material.get_shader_parameter("face_count")) == 0, "Reused open-ground surfaces clear their cover mask")
	v.blasts._process(20.0)
	# Check the imported data, not just the presence of source PNG files. A
	# texture importer that discards transparent RGB silently breaks relighting.
	for maps: Array in v.blasts._textures.values():
		var bounds: Texture2D = maps[3]
		check(bounds.get_width() == 128 and bounds.get_height() == 1, "Bounds cover 64 frames and two camera elevations")
		for texture: Texture2D in maps:
			check(texture != null, "Every animation map imports")
			if texture == null: continue
			if texture != bounds:
				check(texture.get_width() == 4096 and texture.get_height() == 2048, "Shipping atlases retain 256-pixel frames")
			var image := texture.get_image()
			check(image != null and not image.is_empty(), "Animation data survives texture import")
			if image == null or image.is_empty(): continue
			if image.is_compressed():
				check(image.decompress() == OK, "Compressed animation data can be inspected")
			var signal_sum := 0.0
			for y in range(0, image.get_height(), 32):
				for x in range(0, image.get_width(), 32):
					var pixel := image.get_pixel(x, y)
					signal_sum += pixel.r + pixel.g + pixel.b
			check(signal_sum > 1.0, "Lighting and motion channels retain their data")
			if texture == maps[0]:
				var view_difference := 0.0
				var half_width := image.get_width() >> 1
				for y in range(0, image.get_height(), 32):
					for x in range(0, half_width, 32):
						var low_pixel := image.get_pixel(x, y)
						var high_pixel := image.get_pixel(x + half_width, y)
						view_difference += absf(low_pixel.a - high_pixel.a) + absf(low_pixel.r - high_pixel.r)
				check(view_difference > 1.0, "Shipping atlases contain distinct elevation views, not duplicated previews")
	field.floor_height = 40.0
	var p := Vector3(0, 40.1, 0)
	v.craters.add(p, 1.4)
	check(is_equal_approx((v.craters._craters[-1] as Decal).global_position.y, 40.0), "Fallback crater decals follow elevated ground")
	check((v.craters._craters[-1] as Decal).cull_mask == Res.GROUND_DECAL_LAYER, "Crater marks project only onto terrain receivers")
	v.scorch(p, 3.0)
	check((v._decals[-1][0] as Decal).cull_mask == Res.GROUND_DECAL_LAYER, "Scorch marks cannot project onto default-layer walls or effects")
	v.explode(p, 1.0, "frag")
	var frag: Node3D = v._rigs.s[0]
	var fl: Dictionary = frag.get_meta("layers")
	var dust: BlastFlipbooks.Blast = v.blasts._pools.dust[0]
	check(is_equal_approx(dust.mesh.global_position.y, 40.04), "Grenade dust anchors to elevated ground")
	check(dust.mesh.visible, "Grenades use the baked dust animation")
	check(not fl.has("flaming"), "Grenades must not use burning fragment layers")
	v.explode(p, 1.4, "fuel")
	if not OS.has_environment("FL_NO_PLUMES"):
		check(is_equal_approx((v.strike_plumes._plumes.M[-1][0] as Node3D).global_position.y, 40.4), "Fuel smoke originates at the elevated wreck")
	var shell: Node3D = v._rigs.m[0]
	var layers: Dictionary = shell.get_meta("layers")
	check(layers.flaming.visible and layers.afterburn.visible, "Fuel burns after the blast")
	shell.set_meta("t", -1000.0)
	v.explode(p, 1.4, "he")
	check(v._rigs.m.size() == 1, "An idle rig is reused")
	check(v.blasts._pools.dust.size() == 2, "Shells use a separate baked ground burst")
	check(not layers.flaming.visible and not layers.afterburn.visible, "HE must clear recycled fuel flames")
	shell.set_meta("t", -1000.0)
	var flash_index: int = field.fx.gunfx._fl.i
	v.explode(p + Vector3.UP * 8.0, 1.4, "he")
	check(not layers.afterburn.visible and not layers.flaming.visible, "Airbursts clear recycled ground flames")
	check(field.fx.gunfx._fl.i == (flash_index + 2) % field.fx.gunfx._fl.mm.instance_count, "Airbursts immediately queue their brief flash and its glare in the shared batch")
	check(not layers.flash.visible, "A batched flash does not double up with a delayed particle flash")
	var air: BlastFlipbooks.Blast = v.blasts._pools.fuel[-2]
	var dust_fade := float(dust.material.get_shader_parameter("fade_start"))
	var smoke_fade := float(air.material.get_shader_parameter("fade_start"))
	check(dust_fade < smoke_fade, "Ground dust starts to thin earlier in its animation than airborne smoke")
	check(is_equal_approx(float(air.material.get_shader_parameter("fuel")), 0.0), "HE airbursts never inherit fuel emission")
	var charge: BlastFlipbooks.Blast = v.blasts._pools.fuel[-1]
	check(float(charge.material.get_shader_parameter("burn")) > 0.0 and float(charge.material.get_shader_parameter("burn")) < 1.5, "The charge inside a burst is fire for an instant, not a fuel fire")
	check(is_equal_approx(charge.mesh.global_position.y, p.y + 8.0), "The charge's fire and smoke stay at the airburst's altitude")
	check(is_equal_approx(air.mesh.global_position.y, p.y + 8.0), "Airbursts stay at their altitude")
	var puff_index: int = field.fx.gunfx._pf.i
	field.fx.gunfx.blast_fragments(p + Vector3.UP * 8.0, 1.4, "he", false, 1.0)
	check(field.fx.gunfx._pf.i == puff_index, "Airbursts do not emit ground dust")
	field.fx.gunfx.blast_fragments(p, 1.4, "he", true, 1.0)
	check(field.fx.gunfx._pf.i != puff_index, "Ground bursts emit pooled dust")
	# an attack plane's 30 mm round: a spark and a spike of earth from the
	# pooled layers, never a shell burst of its own
	puff_index = field.fx.gunfx._pf.i
	flash_index = field.fx.gunfx._fl.i
	field.fx.gunfx.cannon_strike(p, 60.0)
	check(field.fx.gunfx._pf.i != puff_index and field.fx.gunfx._fl.i != flash_index, "A cannon strike throws pooled earth and a spark")
	var rigs: Array = v._rigs.m.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0)))
	field.fx._explode(p, 0.68, "gau8")
	check(v._rigs.m.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0))) == rigs, "A cannon strike in the ground raises no shell burst")
	# an IFV's 25 mm HE: the black puff and its fragments from the pooled
	# layers, earth only when it bursts on the ground
	puff_index = field.fx.gunfx._pf.i
	var spark_index: int = field.fx.gunfx._sp.i
	field.fx.gunfx.autocannon_burst(p + Vector3.UP * 3.0, 60.0, true)
	var air_puffs: int = posmod(field.fx.gunfx._pf.i - puff_index, field.fx.gunfx._pf.mm.instance_count)
	check(air_puffs > 0 and field.fx.gunfx._sp.i != spark_index, "An autocannon airburst is a pooled puff and fragments")
	puff_index = field.fx.gunfx._pf.i
	field.fx.gunfx.autocannon_burst(p, 60.0, false)
	check(posmod(field.fx.gunfx._pf.i - puff_index, field.fx.gunfx._pf.mm.instance_count) > air_puffs, "An autocannon round on the ground kicks up earth as well")
	rigs = v._rigs.m.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0)))
	var small_rigs: Array = v._rigs.s.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0)))
	field.fx._explode(p, 0.38, "ac")
	check(v._rigs.s.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0))) == small_rigs and v._rigs.m.map(func(r: Node3D) -> float: return float(r.get_meta("t", 0.0))) == rigs, "An autocannon round raises no shell burst")
	var panel := p + Vector3.UP * 0.8
	field.fx.play(Fx.tank_knockout(panel))
	var mounted: BlastFlipbooks.Blast = v.blasts._pools.fuel[-1]
	check(mounted.mesh.global_position.is_equal_approx(panel), "A tank burst stays on the hull above sloping ground")
	check(is_equal_approx(mounted.life, float(mounted.material.get_shader_parameter("duration"))) and mounted.life < air.life, "The tank flare finishes before the lingering smoke")
	v._fire_layer(layers.sparks, 0.0, 0.0)
	check(not layers.sparks.visible and not Vfx.is_emitting(layers.sparks), "Zero-budget layers stop")
	var child_count: int = field.fx.gunfx.get_child_count()
	for i in 30:
		field.fx.gunfx.blast_fragments(p, 1.4, "he", true, 1.0)
	check(field.fx.gunfx.get_child_count() == child_count, "Fragments and landing dust create no scene nodes")
	check(is_equal_approx(field.fx.gunfx.ground_y(p), 40.0), "Batched fragments use the world's elevated ground contact")
	check_bouncing_clods(field, p)
	# The dummy renderer doesn't retain MultiMesh instance data.
	if DisplayServer.get_name() != "headless":
		var ring: GunFx.Ring = field.fx.gunfx._ch
		var last := (ring.i + ring.mm.instance_count - 1) % ring.mm.instance_count
		check(is_equal_approx(ring.mm.get_instance_custom_data(last).a, 40.0), "Batched clods store their elevated landing height")
	for i in int(Vfx.MAX_RIGS.m) + 8:
		v.explode(p, 1.4, "he")
	check(v._rigs.m.size() <= int(Vfx.MAX_RIGS.m), "A barrage has a bounded rig pool")
	for i in 80:
		v.blasts.burst(p, 1.4, "he", 1.0)
	check(v.blasts._pools.dust.size() <= int(BlastFlipbooks.CAPACITY.dust * Settings.fx_mult()), "A barrage has a bounded animation pool")
	var pool_nodes := v.blasts.get_child_count()
	for i in 30:
		v.blasts.burst(p, 1.4, "he", 1.0)
	check(v.blasts.get_child_count() == pool_nodes, "Saturated animation pools reuse their surfaces")
	v.blasts._process(0.5)
	var newest: BlastFlipbooks.Blast = v.blasts._pools.dust[0]
	check(is_equal_approx(float(newest.material.get_shader_parameter("age")), 0.5), "Animation follows the simulation delta")
	v.blasts._process(20.0)
	for pool: Array in v.blasts._pools.values():
		for b: BlastFlipbooks.Blast in pool:
			check(not b.mesh.visible, "Expired animation surfaces stop drawing")
	# A barrage can recycle a warmup surface before its cleanup timer fires.
	# The timer must not hide a newer explosion at that same location.
	v.prewarm(p)
	var warming: BlastFlipbooks.Blast = v.blasts._pools.dust[0]
	var live_rig := v._get_rig("m")
	v.explode(p, 1.4, "fuel")
	for i in v.blasts._pools.dust.size() + 2:
		v.blasts.burst(p, 1.4, "he", 1.0)
	await get_tree().create_timer(0.7).timeout
	check(warming.mesh.visible, "Warmup cleanup preserves a recycled live explosion")
	var live_layers: Dictionary = live_rig.get_meta("layers")
	check(live_layers.flaming.visible, "Warmup cleanup preserves live fuel fragments")
	v._view_process(Vfx.RIG_LIFE + 1.1)
	check(not live_layers.flaming.visible, "Flash and flame rigs expire with simulation time")
	Settings.v.effects = 0
	v.blasts.burst(p, 1.4, "he", 1.0)
	var active_dust := 0
	for b: BlastFlipbooks.Blast in v.blasts._pools.dust:
		if b.mesh.visible: active_dust += 1
	check(active_dust <= maxi(4, int(BlastFlipbooks.CAPACITY.dust * Settings.fx_mult())), "Lowering quality limits an already allocated high-quality pool")
	var low := BlastFlipbooks.new()
	low.vfx = v
	v.add_child(low)
	check(low._textures.dust[2] == null and low._textures.fuel[2] == null, "Low effects leave optical-flow maps unloaded")
	var low_blast := low.burst(p, 1.4, "he", 1.0)
	check(not bool(low_blast.material.get_shader_parameter("motion_enabled")), "Low effects use the inexpensive animation path")
	for i in 80:
		low.burst(p, 1.4, "he", 1.0)
	check(low._pools.dust.size() <= maxi(4, int(BlastFlipbooks.CAPACITY.dust * Settings.fx_mult())), "Low effects reduce the active surface budget")
	Settings.v.effects = 2
	low_blast = low.burst(p, 1.4, "he", 1.0)
	check(low._textures.dust[2] != null and bool(low_blast.material.get_shader_parameter("motion_enabled")), "Raising quality loads optical flow for the next blast")
	check(low._textures.fuel[2] == null, "Unused fuel optical flow stays unloaded")
	low.queue_free()
	check_filmed_blasts(field, v, p)
	var exhaust := v.make_engine_exhaust(true)
	add_child(exhaust)
	check((exhaust is CPUParticles3D) == Vfx.gl, "Tank exhaust follows the renderer")
	check(not Vfx.is_emitting(exhaust) and not bool(exhaust.get("local_coords")), "Moving tanks leave their exhaust behind and start with a clear vent")
	var burner := v.fire_views.make_burner(1.0, true)
	add_child(burner)
	var column: GeometryInstance3D = burner.get_node("Smoke")
	v.fire_views.set_burning(burner, 0.5, 0.0)
	check(Vfx.is_emitting(column) and not Vfx.is_emitting(burner.get_node("Fire")), "The grille carries both heat and smoke on one emitter")
	check(is_equal_approx(float(Mats.get_inst(column, &"grille_heat")), 0.5), "The hot bake follows the fire strength")
	var rate := &"amount" if Vfx.gl else &"amount_ratio"
	v.fire_views.set_burning(burner, 0.0, 0.25)
	check(is_zero_approx(float(Mats.get_inst(column, &"grille_heat"))), "Smouldering cools the same plume")
	var low_rate: float = column.get(rate)
	v.fire_views.set_burning(burner, 0.0, 1.0)
	check(is_equal_approx(low_rate, float(column.get(rate))), "A smouldering fuel vent keeps the same spacing between billows")
	v.fire_views.set_burning(burner, 0.0, 0.0)
	check(not Vfx.is_emitting(column), "Extinguishing the vent stops the smoke")
	var burner_without_grille := v.fire_views.make_burner(1.0)
	add_child(burner_without_grille)
	v.fire_views.set_burning(burner_without_grille, 0.5, 0.0)
	check(Vfx.is_emitting(burner_without_grille.get_node("Fire")), "Other fires retain their own flames")
	var trail := v.projectiles.make_flare_trail()
	add_child(trail)
	check(trail.get_child_count() == 2, "Flares have separate smoke and spark emitters")
	for emitter: GeometryInstance3D in trail.get_children():
		check((emitter is CPUParticles3D) == Vfx.gl, "Flare emitters follow the renderer")
		check(not bool(emitter.get("local_coords")), "Flare smoke stays behind in world space")
	var atmo := Atmosphere.new()
	atmo.world = field
	field.atmo = atmo
	add_child(atmo)
	atmo.set_process(false)
	field.flares = Flares.new(field)
	field.flares.add(1, p + Vector3(0, 36, 0), field.time, 26.0, 0.0, -1)
	atmo._flares_tick()
	var f: Array = atmo.flare_views.views[1]
	var start: Vector3 = (f[0] as Node3D).position
	var swing0: Quaternion = (f[1] as Node3D).quaternion
	field.time += 1.0
	atmo._flares_tick()
	check((f[0] as Node3D).position.y < start.y, "Illumination flares descend")
	check((f[0] as Node3D).position.x != start.x, "Illumination flares drift with the wind")
	check(not (f[1] as Node3D).quaternion.is_equal_approx(swing0), "The charge swings under its chute")
	check((f[2] as OmniLight3D).light_energy > 1.0, "A burning flare lights the ground")
	field.time += 26.0
	atmo._flares_tick()
	check((f[0] as Node3D).position.y < field.floor_height + 2.0, "Long-burning flares keep descending near the ground")
	check((f[0] as Node3D).position.y >= field.floor_height, "and come to rest on it, not under it")
	for emitter: GeometryInstance3D in (f[4] as Node3D).get_children():
		check(not Vfx.is_emitting(emitter), "Flare emitters stop when the charge burns out")
	field.time += 7.0
	atmo._flares_tick()
	check(atmo.flare_views.views.is_empty(), "Spent flares drain their smoke and are removed")
	# A light HE scorch must stay light while fading and after a pool reuse.
	while v._decals.size() < 70:
		v.scorch(p, 1.0)
	var recycled: Decal = v._decals[0][0]
	v.scorch(p, 1.0, 0.25)
	check(v._decals[-1][0] == recycled, "Ground marks reuse the bounded pool")
	v._view_process(0.1)
	check(is_equal_approx(recycled.modulate.a, 0.25), "Weak scorch strength survives its first update")
	v._decals[-1][1] = 135.0
	v._view_process(0.1)
	check(recycled.modulate.a > 0.0 and recycled.modulate.a < 0.125, "Scorch fade retains its original strength")
	# A tossed wreck and its static cover share one landing point. Even if
	# the cosmetic body stops short, the model must arrive during the hop.
	var phys := PhysicsFx.new(field)
	field.add_child(phys)
	var wreck := Structure.new()
	wreck.skind = "wreck"
	wreck.world = field
	wreck.position = Vector3(1, 40, 0)
	field.add_child(wreck)
	var hull := Node3D.new()
	wreck.add_child(hull)
	phys.toss(wreck, hull, Transform3D(Basis.IDENTITY, Vector3(0, 40, 0)), Vector3(2.5, 4, 0), Vector3.ZERO, Vector3(2, 1, 4), 2500)
	var last_x := hull.global_position.x
	for i in 12:
		phys._process(1.0 / 24.0)
		check(hull.global_position.x >= last_x and hull.global_position.x <= 1.001, "Wreck moves toward its landing spot without reversing")
		last_x = hull.global_position.x
	check(hull.transform.is_equal_approx(Transform3D.IDENTITY) and phys._tosses.is_empty(), "Wreck is at rest when the planned flight ends")
	field.free()
	trail.queue_free()
	print("ARMAMENT_EFFECTS %s failures=%d" % ["CPU" if Vfx.gl else "GPU", failures])
	get_tree().quit(1 if failures else 0)


func check_filmed_blasts(field: World, v: Vfx, p: Vector3) -> void:
	OS.unset_environment("FL_NO_FILMS")
	check(FilmedBlasts.wanted() != Vfx.gl, "The browser keeps the simulated blasts")
	if Vfx.gl:
		return
	for b: BlastFlipbooks.Blast in v.films._pool:
		b.mesh.visible = false
	v.blasts._process(20.0)
	v.explode(p, 1.4, "he")
	var shown := v.films._pool.filter(func(b: BlastFlipbooks.Blast) -> bool: return b.mesh.visible)
	check(shown.size() == 1, "A shell in the ground plays one film")
	check(not v.blasts._pools.dust.any(func(b: BlastFlipbooks.Blast) -> bool: return b.mesh.visible), "A filmed shell raises no simulated dust as well")
	check(is_equal_approx((shown[0] as BlastFlipbooks.Blast).mesh.global_position.y, 40.04), "The filmed blast stands on elevated ground")
	v.explode(p + Vector3.UP * 12.0, 1.4, "he")
	check(_films_showing(v).size() == 2, "An airburst plays one film")
	var burst: BlastFlipbooks.Blast = _films_showing(v)[1]
	check(is_equal_approx(burst.mesh.global_position.y, p.y + 12.0), "A filmed airburst stays at its altitude")
	check(burst.material.get_shader_parameter("color_map") == v.films._maps[FilmedBlasts.AIR][0], "An airburst is not a film of a field")
	check(is_zero_approx(float(burst.material.get_shader_parameter("grounded"))), "An airburst has no foot on the ground")
	v.splash(p, 2.6)
	check(_films_showing(v).size() == 3, "A shell in the water plays its own film")
	check_filmed_dust(v, p)
	check_filmed_fire(v)
	# a wall beside the burst holds the cloud, and the next one in the open is free of it
	var wall := Structure.new()
	wall.eid = 78
	wall.radius = 3.0
	wall.position = p + Vector3(0, 0, 1.5)
	wall.parts = [StructureParts.part(Vector3.UP * 0.5, Vector3(4, 1, 0.6), Nav.LOW, Nav.LOW)]
	field._shash_add(wall)
	var held := v.films.play(FilmedBlasts.SHELL, p, 9.0)
	check(held.face_count > 0, "A wall holds a filmed blast")
	field._shash_remove(wall)
	wall.free()
	for i in FilmedBlasts.CAPACITY * 2:
		v.films._process(0.01)
		v.films.play(FilmedBlasts.FAN, p, 9.0)
	check(v.films._pool.size() == FilmedBlasts.CAPACITY, "A barrage has a bounded pool of films")
	check(int(held.material.get_shader_parameter("face_count")) == 0, "Reused films clear their cover")
	v.films._process(20.0)
	check(v.films.clouds().is_empty(), "Spent films stop drawing and throw no shade")
	Settings.v.effects = 0
	check(not FilmedBlasts.wanted(), "Low effects keep the simulated blasts")
	Settings.v.effects = 2


func _films_showing(v: Vfx) -> Array[BlastFlipbooks.Blast]:
	return v.films._pool.filter(func(b: BlastFlipbooks.Blast) -> bool: return b.mesh.visible)


## Falling masonry's dust keeps to the ground and to the masonry's size.
func check_filmed_dust(v: Vfx, p: Vector3) -> void:
	var low := v.films.dust(p, 8.0, 2.0, Color(0.7, 0.66, 0.6))
	var low_span: float = low.material.get_shader_parameter("span")
	check(low_span >= 8.0, "Dust is as wide as what fell")
	var high := v.films.dust(p, 8.0, 12.0, Color(0.7, 0.66, 0.6))
	var stands: float = float(high.material.get_shader_parameter("span")) * float(high.material.get_shader_parameter("aspect")) * float(FilmedBlasts.FILMS[FilmedBlasts.DUST][0])
	check(stands > 11.5, "Dust is as high as what fell (%.1f m)" % stands)
	var next := v.films.play(FilmedBlasts.FAN, p, 5.0)
	check(is_equal_approx(float(next.material.get_shader_parameter("aspect")), 1.0), "Other films keep their own shape")


## A burning thing's flames answer to the fire's settings.
func check_filmed_fire(v: Vfx) -> void:
	var burner := v.fire_views.make_burner(1.0)
	add_child(burner)
	var flames: FilmedFire = burner.get_node("Fire")
	v.fire_views.set_burning(burner, 0.5, 0.0)
	check(Vfx.is_emitting(flames) and flames.multimesh.visible_instance_count == -1, "A burning wreck's flames are filmed")
	check(is_equal_approx(flames.strength, 0.5), "A weak fire burns low")
	flames.pool(3.0)
	check(flames.multimesh.instance_count > FilmedFire.MOST, "Spilt fuel burns all over its pool")
	v.fire_views.set_burning(burner, 0.0, 0.0)
	check(not Vfx.is_emitting(flames) and flames.multimesh.visible_instance_count == 0, "A fire that is out draws no flames")
	flames.pool(2.0)
	check(flames.multimesh.visible_instance_count == 0, "Laying out a pool doesn't light it")
	burner.queue_free()


func check_bouncing_clods(field: World, p: Vector3) -> void:
	var physics := PhysicsFx.new(field)
	field.add_child(physics)
	physics.blast_chunks(p, 1.4)
	physics._launch_thrown()  # (as the frame or the physics step that follows does)
	check(not physics._chunks.is_empty(), "The impact throws visible clods")
	for i in physics._chunks.size():
		var entry: Array = physics._chunks[i]
		check(PhysicsFx.chunk_mesh(entry[1]) == Res.alpine_stone(i), "Each clod uses its terrain stone variant")
		var collider := (entry[0] as Node).get_child(0) as CollisionShape3D
		check((entry[6] as Vector3).is_equal_approx((collider.shape as BoxShape3D).size * 0.5), "The clod fits its physical dimensions")
	physics.debris(p, Color.GRAY, 1)
	physics._launch_thrown()
	check(Res.box_size(PhysicsFx.chunk_mesh(physics._chunks.back()[1])) != Vector3.ZERO, "Manufactured debris retains its cut edges")
	# (all of them drawn by a MultiMesh per shape: a few draw calls, not one each)
	physics._process(0.016)
	var drawn := 0
	for mi: MultiMeshInstance3D in physics._chunk_draw:
		drawn += mi.multimesh.visible_instance_count
	check(drawn == physics._chunks.size(), "Every clod and splinter is drawn (%d of %d)" % [drawn, physics._chunks.size()])
	physics.free()
