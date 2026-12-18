class_name ProjectileFx
extends RefCounted
## The smoke a round in flight leaves: a shell's thin thread, a rocket's
## exhaust trail, an illumination flare's sparks and pale smoke, the cloud
## round an aircraft's gun, and the screen a smoke round lays where it lands.
## Projectiles (and FlareViews) hold the emitters; Vfx owns their materials.

## FL_DEBUG_SMOKE_HIDE: smoke screens not drawn (their shadows still are), for measuring.
static var _hide_screens := OS.has_environment("FL_DEBUG_SMOKE_HIDE")

## The effects these belong to: their materials and particle helpers.
var vfx: Vfx


func _init(owner: Vfx) -> void:
	vfx = owner


## A magnesium illumination flare sheds fine sparks and pale smoke. The
## smoke stays in world space after the parachute has carried the flare on.
func make_flare_trail() -> Node3D:
	var root := Node3D.new()
	var q := Settings.fx_mult()
	var pm := vfx._pm(Vector3.UP, 20.0, 0.3, 0.8, Vfx.WIND * 0.4 + Vector3(0, 0.3, 0), 0.55, 0.90)
	pm.damping_min = 0.8
	pm.damping_max = 1.2
	pm.scale_curve = vfx._curve([Vector2(0, 0.9), Vector2(0.15, 1.8), Vector2(1, 6.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.04, 0.3, 1.0], [Color(0.65, 0.63, 0.58, 0), Color(0.65, 0.63, 0.58, 0.28), Color(0.65, 0.63, 0.58, 0.14), Color(0.65, 0.63, 0.58, 0)])
	# Close spacing connects the fresh smoke as the charge descends; lower
	# opacity avoids turning the overlapping wisps into opaque white beads.
	# The smoke hangs a good while: a star shell leaves a long, thickening
	# column standing over where it came down, leaning with the wind.
	var smoke := vfx._sys(maxi(40, int(288 * q)), 13.0, pm, vfx.flare_smoke_mat)
	smoke.one_shot = false
	smoke.explosiveness = 0.0
	smoke.emitting = true
	Mats.set_inst(smoke, &"local_light", Vector3(3.0, 2.8, 2.3))
	root.add_child(Vfx.part(smoke))
	pm = vfx._pm(Vector3.DOWN, 18.0, 0.3, 1.2, Vector3(0, -2.0, 0), 0.5, 1.0)
	pm.particle_flag_align_y = true
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.color_ramp = vfx._ramp([0.0, 1.0], [Color(1.0, 0.88, 0.65, 0.7), Color(1.0, 0.5, 0.15, 0)])
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.13)
	var sparks := vfx._sys(maxi(3, int(12 * q)), 0.7, pm, vfx.spark_mat, mesh)
	sparks.one_shot = false
	sparks.explosiveness = 0.0
	sparks.emitting = true
	sparks.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	root.add_child(Vfx.part(sparks))
	return root


## The thin grey thread a mortar bomb or a shell draws behind it, so its arc
## can be followed: a shell's base bleeding a little smoke, not a rocket's
## plume. Its emitter is a box down its local Z, which its owner stretches
## each frame over the way it came (Projectile._trail_along), so it lies as
## one fine line however far a frame carries the shell, and not as a string
## of pale discs.
## `k` scales how thick the trail is: 1 for a gunship's round or a missile's
## re-entry, much less for a field gun's shell (a base-bleed wisp at most).
func make_shell_trail(heavy := false, k := 1.0) -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 180.0, 0.02, 0.12, Vfx.WIND * 0.3 + Vector3(0, 0.15, 0), 0.55 if not heavy else 0.75, 0.7 if not heavy else 0.95)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.02, 0.02, 0.02)
	pm.scale_curve = vfx._curve([Vector2(0, 0.5), Vector2(1, 2.2)])
	pm.color_ramp = vfx._ramp([0.0, 0.05, 1.0], [Color(0.8, 0.8, 0.79, 0.0), Color(0.78, 0.78, 0.77, (0.2 if heavy else 0.16) * k), Color(0.82, 0.82, 0.82, 0.0)])
	var life := 1.4 if heavy else 1.0
	var rate := (100.0 if Vfx.gl else 560.0) * maxf(0.5, Settings.fx_mult())
	var p := vfx._sys(int(rate * life), life, pm, vfx.smoke_mat)
	p.one_shot = false
	p.explosiveness = 0.0
	p.randomness = 0.1
	p.fixed_fps = 0  # (emitted as the frames come, not in clumps)
	p.emitting = true
	Mats.set_inst(p, &"density", 0.9)
	p.visibility_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 260, 400))
	return Vfx.part(p)


## Rolling cloud left by a gun firing from an aircraft (toggle `emitting`).
func make_gun_smoke() -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 60.0, 0.5, 2.0, Vector3(0, 0.3, 0), 1.2, 2.2)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(1, 2.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.08, 1.0], [Color(0.55, 0.54, 0.52, 0.0), Color(0.5, 0.49, 0.47, 0.55), Color(0.62, 0.61, 0.6, 0.0)])
	var p := vfx._sys(220, 2.6, pm, vfx.smoke_mat)
	p.one_shot = false
	p.explosiveness = 0.0
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-300, -80, -300), Vector3(600, 260, 600))
	return Vfx.part(p)


## Rocket / missile exhaust trail (continuous, world space): the dense white
## smoke a motor pours out, a hand thick at the nozzle and swelling to a metre
## and more as it hangs behind, then thinning away on the wind. Its first two
## metres or so glow with the motor's heat; the flame's light on the rest of
## it comes from AirLights (Projectile.motor). `speed` (m/s) sets how many
## puffs it lays, about one every 20 cm (fewer in the browser, whose
## particles are worked on the CPU), so the trail is a line and not a
## string of beads; `along` makes its emitter a box down its local Z, which
## its owner stretches each frame over the way it flew (emission_box_extents).
const TRAIL_LIFE := 2.4


func make_trail(speed := 60.0, along := false) -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 180.0, 0.05, 0.3, Vfx.WIND * 0.25 + Vector3(0, 0.25, 0), 0.9, 1.2)
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = vfx._curve([Vector2(0, 0.45), Vector2(0.1, 1.0), Vector2(1, 2.4)])
	pm.color_ramp = vfx._ramp([0.0, 0.01, 0.35, 1.0], [Color(0.88, 0.87, 0.85, 0.2), Color(0.88, 0.87, 0.85, 0.42), Color(0.84, 0.83, 0.81, 0.26), Color(0.8, 0.79, 0.77, 0.0)])
	if along:
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.03, 0.03, 0.03)
	var rate := clampf((speed if speed > 0.0 else 60.0) / 0.2, 40.0, 150.0 if Vfx.gl else 360.0) * maxf(0.5, Settings.fx_mult())
	var t := vfx._sys(int(rate * TRAIL_LIFE), TRAIL_LIFE, pm, vfx.smoke_mat)
	t.one_shot = false
	t.explosiveness = 0.0
	t.randomness = 0.1
	t.fixed_fps = 0
	t.visibility_aabb = AABB(Vector3(-120, -20, -120), Vector3(240, 60, 240))
	Mats.set_inst(t, &"heat", 0.6)
	Mats.set_inst(t, &"heat_fade", 0.035 / TRAIL_LIFE)
	Mats.set_inst(t, &"density", 0.85)
	t.emitting = true
	return Vfx.part(t)


## High effects trace the screen through its depth. Lower settings and the
## browser use particles, with fog where the renderer supports it.
func make_smoke_screen() -> Node3D:
	var h := Node3D.new()
	if not Vfx.gl and Settings.fx_mult() > 0.65:
		var volume := MeshInstance3D.new()
		volume.name = "ScreenVolume"
		volume.mesh = Res.box(Vector3.ONE)
		volume.material_override = vfx.screen_volume_mat
		volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		volume.visible = false
		h.add_child(volume)
		return h
	# (it hugs the ground as it rolls off downwind: the cloud is as heavy as the
	# air round it, nothing like a fire's hot smoke)
	var pm := vfx._pm(Vector3.UP, 60.0, 0.35, 1.15, Fires.WIND * 0.68 + Vector3.UP * 0.08, 2.3, 4.1)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.0
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.angular_velocity_min = -10.0
	pm.angular_velocity_max = 10.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.8
	pm.turbulence_noise_scale = 5.0
	pm.turbulence_influence_min = 0.01
	pm.turbulence_influence_max = 0.04
	pm.scale_curve = vfx._curve([Vector2(0, 0.3), Vector2(0.3, 0.9), Vector2(1, 1.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.1, 0.7, 1.0], [Color(0.62, 0.62, 0.6, 0.0), Color(0.5, 0.5, 0.48, 0.75), Color(0.56, 0.56, 0.54, 0.35), Color(0.6, 0.6, 0.58, 0.0)])
	pm.scale_min *= Vfx.FUEL_GROW
	pm.scale_max *= Vfx.FUEL_GROW
	var s := vfx._sys(60, 6.0, pm, vfx.flare_smoke_mat)
	s.one_shot = false
	s.explosiveness = 0.0
	s.randomness = 0.2
	s.name = "Smoke"
	# (from the bake's later frames: soft billows rolling over into the rags
	# they thin to, not the hard cauliflower of a blast's first seconds)
	Vfx.baked(s, 30.0, 60.0)
	s.visibility_aabb = AABB(Vector3(-15, -2, -15), Vector3(30, 20, 30))
	s.emitting = false
	h.add_child(Vfx.part(s))
	if Vfx.gl:
		return h  # (OpenGL has no volumetric fog: the particles alone)
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	fv.size = Vector3(2, 2, 2)
	var fm := FogMaterial.new()
	fm.density = 0.0
	fm.albedo = Color(0.9, 0.9, 0.88)
	fm.edge_fade = 0.9
	fm.height_falloff = 0.15
	fv.material = fm
	fv.name = "Fog"
	h.add_child(fv)
	return h


func set_smoke_screen(h: Node3D, r: float) -> void:
	var volume := h.get_node_or_null("ScreenVolume") as MeshInstance3D
	if volume:
		# (FL_DEBUG_SMOKE_HIDE: the screen not drawn, its shadow still cast, to
		# see and measure the ground under it)
		volume.visible = r > 0.3 and not _hide_screens
		if volume.visible:
			volume.scale = Vector3(3.15, 1.36, 2.7) * r
			volume.position = (Fires.WIND * 0.58 + Vector3.UP * 0.44) * r
		return
	var s := h.get_node("Smoke") as GeometryInstance3D
	var fv := h.get_node_or_null("Fog") as FogVolume
	Vfx.set_emitting(s, r > 0.3)
	if Vfx.is_emitting(s):
		Vfx.pm_set(s, &"emission_sphere_radius", maxf(0.6, r * 0.7))
		# (a screen is what hides men from the enemy: it must read as one
		# bank on any setting, not puffs with gaps the eye sees through)
		Vfx.set_ratio(s, clampf(Settings.fx_mult() * 1.2, 0.7, 1.0))
	if fv == null:
		return
	var vol: bool = Settings.get_v("vol_fog")
	fv.visible = vol and r > 0.3
	if fv.visible:
		fv.size = Vector3(r * 2.4, r * 1.3, r * 2.4)
		fv.position = Vector3(0, r * 0.45, 0)
		(fv.material as FogMaterial).density = clampf(r / 6.5, 0.0, 1.0) * 0.07
