class_name CollapseFx
extends RefCounted
## Things coming down: a burnt-through building falling in on its fire, and
## masonry (a wall, a storey, a whole building) coming down in a cloud of its
## own dust. Fx starts them (vfx.collapses); Vfx owns their materials.

## The effects these belong to: their materials and particle helpers.
var vfx: Vfx


func _init(owner: Vfx) -> void:
	vfx = owner


## Something burnt through falls in: a shower of sparks and a gust of ash and
## smoke where it stood, and a black scorch on the ground.
func fall_in(p: Vector3, ext: Vector3) -> void:
	var k := clampf(sqrt(maxf(ext.x * ext.z * 4.0, 0.4)) * 0.5, 0.5, 2.5)
	var pm := vfx._pm(Vector3.UP, 60.0, 3.0, 7.0 * sqrt(k), Vector3(0, -2.0, 0) + Vfx.WIND, 0.6, 1.2)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 1.0
	pm.damping_max = 2.0
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.5, 0.2, 0)])
	var spq := QuadMesh.new()
	spq.size = Vector2(0.04, 0.22)
	var sp := vfx._sys(int(30 * k * Settings.fx_mult()) + 6, 1.8, pm, vfx.spark_mat, spq)
	sp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sp.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	pm = vfx._pm(Vector3.UP, 70.0, 1.0, 3.0, Vector3(Vfx.WIND.x * 0.4, 0.5, Vfx.WIND.z * 0.4), 1.4 * k, 2.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = ext
	pm.damping_min = 1.5
	pm.damping_max = 2.5
	pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(1, 1.3)])
	pm.color_ramp = vfx._ramp([0.0, 0.08, 1.0], [Color(0.16, 0.15, 0.14, 0.0), Color(0.16, 0.15, 0.14, 0.8), Color(0.32, 0.31, 0.3, 0.0)])
	pm.scale_min *= Vfx.FUEL_GROW
	pm.scale_max *= Vfx.FUEL_GROW
	var ash := vfx._sys(int(14 * k) + 4, 4.5, pm, vfx.flare_smoke_mat)
	# (the fire it fell into lights its first billows from inside)
	Vfx.baked(ash, 19.0, 56.0)
	Mats.set_inst(ash, &"local_light", Vfx.FIRE_SMOKE_GLOW * 1.6)
	for ps: GeometryInstance3D in [Vfx.part(sp), Vfx.part(ash)]:
		vfx.add_child(ps)
		ps.global_position = p
		Vfx.set_emitting(ps, true)
		vfx.get_tree().create_timer(6.0).timeout.connect(ps.queue_free)
	vfx.ground_scorch(Vector3(p.x, 0.0, p.z), 1.0 + 2.2 * maxf(ext.x, ext.z))


## How big a collapse is (0.7 a garden wall's length, 3 a whole building),
## from the half extents of what fell: its largest face, so a long thin
## wall counts as much as the floor it stood round.
static func size_of(ext: Vector3) -> float:
	var face := maxf(ext.x * ext.z, maxf(ext.x * ext.y, ext.z * ext.y)) * 4.0
	return clampf(sqrt(maxf(face, 1.0)) * 0.42, 0.7, 3.0)


## Masonry coming down (a wall blown in, a storey or a whole building
## falling): no flash and no fire, but the dust of the mortar and plaster and
## the brick itself bursting out of it. A curtain of it boils up off the whole
## length of what fell, the heaviest of it pushed out low along the ground by
## the air the falling mass shoves aside (a rolling front that runs out a
## good way past the heap, as a demolition's does), then the cloud hangs and
## drifts off downwind, settling and thinning over some seconds. Grit rains
## out of it. Its colour is the building's: brick dust reddish, render and
## plaster pale, concrete grey. `ext` the half extents of what fell, `yaw`
## its heading, `col` its colour.
func raise_dust(p: Vector3, ext: Vector3, yaw: float, col: Color) -> void:
	var span := maxf(ext.x, ext.z)
	var k := size_of(ext)
	var q := Settings.fx_mult()
	# (dust is the colour of what it came from, greyed: fine powder scatters
	# light as the solid doesn't)
	var dust := vfx._desat(col, 0.35).lerp(Color(0.55, 0.52, 0.48), 0.3)
	var thin := dust.lerp(Color(0.62, 0.6, 0.57), 0.35)
	var box := Vector3(ext.x, maxf(ext.y * 0.5, 0.4), maxf(ext.z, 0.5))
	var rot := Basis(Vector3.UP, yaw)
	var out: Array = []  # [emitter, its offset up from the middle]
	if FilmedBlasts.wanted():
		# (footage of it: the bank of dust bursting up and rolling out)
		vfx.films.dust(p - Vector3(0, ext.y, 0), span * 2.4 + 5.0, 1.8 + ext.y * 1.5, dust)
	else:
		out.append([Vfx.part(_curtain(box, k, q, dust, thin, rot)), -box.y * 0.3, 1.2])
		out.append([Vfx.part(_front(ext, k, q, dust, thin, rot)), -box.y + 0.5, 1.0])
	out.append([Vfx.part(_grit(box, k, q, dust, rot)), 0.0, 0.0])
	for o: Variant in out:
		var ps: GeometryInstance3D = o[0]
		ps.visibility_aabb = AABB(Vector3(-span - 20.0, -3.0, -span - 20.0), Vector3(span * 2.0 + 40.0, 30.0, span * 2.0 + 40.0))
		if float(o[2]) > 0.0:
			Vfx.baked(ps, Vfx.DUST_F0, Vfx.DUST_F1, float(o[2]))
		vfx.add_child(ps)
		ps.global_position = p + Vector3(0, float(o[1]), 0)
		Vfx.set_emitting(ps, true)
		vfx.get_tree().create_timer(12.0).timeout.connect(ps.queue_free)


## A collapse's curtain of dust: billowing up off the whole of it, heaviest low down,
## spreading as it rises and hanging there.
func _curtain(box: Vector3, k: float, q: float, dust: Color, thin: Color, rot: Basis) -> GPUParticles3D:
	var pm := vfx._pm(Vector3.UP, 50.0, 0.6, 1.8 + 0.4 * k, Vector3(Vfx.WIND.x * 0.5, -0.1, Vfx.WIND.z * 0.5), 2.0 * k, 3.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.damping_min = 0.6
	pm.damping_max = 1.2
	pm.angular_velocity_min = -12.0
	pm.angular_velocity_max = 12.0
	# (full-bodied from its first frame: it hides the moment the building gives
	# way to its heap of rubble)
	pm.scale_curve = vfx._curve([Vector2(0, 0.75), Vector2(0.25, 1.0), Vector2(1, 1.7)])
	pm.color_ramp = vfx._ramp([0.0, 0.02, 0.45, 1.0], [Color(dust.r, dust.g, dust.b, 0.0), Color(dust.r, dust.g, dust.b, 0.95), Color(thin.r, thin.g, thin.b, 0.6), Color(thin.r, thin.g, thin.b, 0.0)])
	pm.scale_min *= Vfx.DUST_GROW
	pm.scale_max *= Vfx.DUST_GROW
	var curtain := vfx._sys(int((24 + 16 * k) * q) + 8, 10.0, pm, vfx.dust_smoke_mat)
	curtain.explosiveness = 0.8
	curtain.basis = rot
	return curtain


## A collapse's rolling front: the air the falling mass shoves aside carries the
## dust out low and fast along the ground, out of the faces most, slowing
## as it spreads.
func _front(ext: Vector3, k: float, q: float, dust: Color, thin: Color, rot: Basis) -> GPUParticles3D:
	var pm := vfx._pm(Vector3(0, 0.05, 1), 180.0, 1.8 + 0.8 * k, 3.6 + 1.2 * k, Vector3(Vfx.WIND.x * 0.4, 0.08, Vfx.WIND.z * 0.4), 1.9 * k, 3.0 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(ext.x, 0.2, maxf(ext.z, 0.4))
	pm.flatness = 0.9
	pm.damping_min = 2.0
	pm.damping_max = 3.2
	pm.scale_curve = vfx._curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 1.6)])
	pm.color_ramp = vfx._ramp([0.0, 0.03, 0.6, 1.0], [Color(dust.r, dust.g, dust.b, 0.0), Color(dust.r, dust.g, dust.b, 0.9), Color(thin.r, thin.g, thin.b, 0.4), Color(thin.r, thin.g, thin.b, 0.0)])
	pm.scale_min *= Vfx.DUST_GROW
	pm.scale_max *= Vfx.DUST_GROW
	var front := vfx._sys(int((30 + 16 * k) * q) + 12, 7.0, pm, vfx.dust_smoke_mat)
	front.explosiveness = 0.95
	front.basis = rot
	return front


## The grit and fragments raining out of a collapse's dust.
func _grit(box: Vector3, k: float, q: float, dust: Color, rot: Basis) -> GPUParticles3D:
	var pm := vfx._pm(Vector3.UP, 50.0, 1.5, 4.5, Vector3(0, -9.8, 0), 0.6, 1.4)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(1, 0.6)])
	var dk := dust.darkened(0.45)
	pm.color_ramp = vfx._ramp([0.0, 0.85, 1.0], [Color(dk.r, dk.g, dk.b, 1.0), Color(dk.r, dk.g, dk.b, 1.0), Color(dk.r, dk.g, dk.b, 0.0)])
	var gq := QuadMesh.new()
	gq.size = Vector2(0.07, 0.07)
	var grit := vfx._sys(int((20 + 14 * k) * q) + 6, 1.6, pm, vfx.smoke_mat, gq)
	grit.basis = rot
	Mats.set_inst(grit, &"density", 2.0)
	Mats.set_inst(grit, &"heat", 0.0)
	return grit
