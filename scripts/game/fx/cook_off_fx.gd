class_name CookOffFx
extends RefCounted
## Rounds cooking off in a burning hull: sparks, black smoke and, for the
## worst, a jet of flame out of the turret. Fx starts them (vfx.cook_offs);
## Vfx owns their materials.

## How many times over a jet's cap grows by its end (a scale curve can't go
## past 1, so the size it ends at is the puff's own).
const CAP_SWELL := 2.0

## The effects these belong to: their materials and particle helpers.
var vfx: Vfx


func _init(owner: Vfx) -> void:
	vfx = owner


## A cook-off's smoke: black from the start, as dark as burning fuel's
## (SMOKE_LOOKS FUEL), thinning to a dark grey as it spreads.
func _smoke_ramp(clear := 0.0, full := 0.08) -> GradientTexture1D:
	var look: Dictionary = Vfx.SMOKE_LOOKS[Vfx.SMOKE_FUEL]
	var c0: Color = look.c0
	var c1: Color = look.c1
	return vfx._ramp([clear, full, 0.6, 1.0], [Color(c0, 0.0), Color(c0, 1.0), Color(c0.lerp(c1, 0.6), 0.6), Color(c1, 0.0)])


## Shades a smoke emitter as burning fuel's soot (flare_smoke's "soot"),
## lit orange from below only where it leaves the flame.
func _sooty(smk: GeometryInstance3D) -> void:
	Mats.set_inst(smk, &"soot", 1.0)
	Mats.set_inst(smk, &"smoke_density", 1.6)
	Mats.set_inst(smk, &"local_light", Vector3(0.95, 0.28, 0.06))


## A round cooking off in a burning hull (Fires.cook): a spray of white-hot
## sparks and fragments bursting up and out of the hatches, a little puff of
## dark smoke after it, and, for the first and worst (jet > 0), a jet of flame
## roaring straight up out of the turret for `jet` seconds, as a magazine
## venting through its hatches does, before it dies back into the fire.
func start(p: Vector3, k: float, jet: float) -> void:
	var q := Settings.fx_mult()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.04, 0.3)
	var parts: Array[GeometryInstance3D] = [Vfx.part(_sparks(k, q, sq)), Vfx.part(_smoke(k))]
	var life := 4.0
	if jet > 0.0:
		var filmed := FilmedBlasts.wanted()
		if filmed:
			vfx.films.play(FilmedBlasts.JET, p - Vector3(0, 0.3, 0), 7.5, false)
		parts.append_array(_jet(q, sq, filmed))
		life = jet + 3.0
	for ps in parts:
		ps.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 30, 24))
		vfx.add_child(ps)
		ps.global_position = p
		Vfx.set_emitting(ps, true)
		if ps.name == &"Jet":
			vfx.get_tree().create_timer(jet).timeout.connect(func() -> void:
				if is_instance_valid(ps):
					Vfx.set_emitting(ps, false))
		vfx.get_tree().create_timer(life).timeout.connect(ps.queue_free)


## The sparks a cook-off throws out when it goes.
func _sparks(k: float, q: float, sq: QuadMesh) -> GPUParticles3D:
	var pm := vfx._pm(Vector3.UP, 55.0, 6.0 * k + 3.0, 14.0 * k + 5.0, Vector3(0, -9.8, 0), 0.6, 1.2)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 0.4
	pm.damping_max = 1.0
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 0.3, 1.0], [Color(1, 1, 1, 1), Color(1, 0.75, 0.4, 1), Color(1, 0.4, 0.15, 0)])
	var sp := vfx._sys(int((14 + 30 * k) * q) + 4, 1.1, pm, vfx.spark_mat, sq)
	sp.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	sp.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	sp.explosiveness = 1.0
	return sp


## A cook-off's smoke: burning propellant and stowage, as black as fuel smoke.
func _smoke(k: float) -> GPUParticles3D:
	# (thrown nearly straight up, into the fire's own column: thrown wide, the
	# few puffs of it hung beside the hull as separate black lumps. And one
	# after another, not all at once: those opened out into a ring of black
	# balls in the sky)
	var pm := vfx._pm(Vector3.UP, 7.0, 0.8, 2.4, Vector3(Vfx.WIND.x * 0.8, 0.6, Vfx.WIND.z * 0.8), 0.7 + k, 1.2 + 1.5 * k)
	pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(1, 1.6)])
	# (burning propellant and the stowage round it: smoke as black as burning
	# fuel's, lit orange from inside only at its root, never a pale cloud)
	pm.color_ramp = _smoke_ramp()
	pm.scale_min *= Vfx.FUEL_GROW
	pm.scale_max *= Vfx.FUEL_GROW
	var sm := vfx._sys(int(10 + 12 * k), 1.9, pm, vfx.flare_smoke_mat)
	sm.explosiveness = 0.35
	Vfx.baked(sm, 16.0, 50.0)
	_sooty(sm)
	return sm


## A cook-off's jet: flame driven hard out of the hatch by the burning charges,
## a narrow column several metres high, with sparks thrown up its core
## (narrow and fast, a torch's flame rather than a bonfire's: tongues
## no wider than the hatch, thrown up hard and swelling only near the
## top, where the column slows and rolls over into its smoke)
## `filmed`: its flame is footage (FilmedBlasts.JET), smoke and all, and only
## its sparks are added here.
func _jet(q: float, sq: QuadMesh, filmed: bool) -> Array[GeometryInstance3D]:
	var parts: Array[GeometryInstance3D] = [_jet_sparks(q, sq)]
	if filmed:
		return parts
	parts.append(_jet_smoke(q))
	var pm := vfx._pm(Vector3.UP, 5.0, 12.0, 17.0, Vector3(0, -1.0, 0) + Vfx.WIND * 1.2, 0.7, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 1.2
	pm.damping_max = 2.0
	pm.scale_curve = vfx._curve([Vector2(0, 0.8), Vector2(0.5, 0.9), Vector2(1, 1.3)])
	var fl := vfx._sys(int(56 * q) + 14, 0.55, pm, vfx.jet_flame_mat)
	fl.one_shot = false
	fl.explosiveness = 0.0
	fl.randomness = 0.3
	Mats.set_inst(fl, &"seed", randf() * 100.0)
	var jf := Vfx.part(fl)
	jf.name = "Jet"
	parts.append(jf)
	# and the moment it goes: a blinding fireball bursting out of the
	# hatch, the first thing anyone sees of a cook-off, from any angle
	pm = vfx._pm(Vector3.UP, 70.0, 2.0, 5.0, Vector3(0, 2.0, 0), 1.8, 2.8)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.damping_min = 3.0
	pm.damping_max = 5.0
	pm.scale_curve = vfx._curve([Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 1.2)])
	var ball := vfx._sys(int(10 * q) + 6, 0.45, pm, vfx.jet_flame_mat)
	ball.explosiveness = 0.9
	Mats.set_inst(ball, &"seed", randf() * 100.0)
	parts.append(Vfx.part(ball))
	return parts


## A jet's black smoke, off the top of it.
func _jet_smoke(q: float) -> GeometryInstance3D:
	# its cap: black smoke thrown up with the flame, rolling out at the
	# top of the column several metres over the hull
	var pm := vfx._pm(Vector3.UP, 6.0, 8.0, 11.0, Vector3(Vfx.WIND.x, 0.8, Vfx.WIND.z), 1.2, 2.0)
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	pm.scale_curve = vfx._curve([Vector2(0, 0.3), Vector2(0.35, 0.7), Vector2(1, 1.0)])
	# (clear until they near the top: a black puff low in the jet is a lump
	# riding up the flame. Close enough together to roll into one cloud)
	pm.color_ramp = _smoke_ramp(0.34, 0.54)
	pm.scale_min *= Vfx.FUEL_GROW * CAP_SWELL
	pm.scale_max *= Vfx.FUEL_GROW * CAP_SWELL
	var cap := vfx._sys(int(40 * q) + 10, 2.2, pm, vfx.flare_smoke_mat)
	cap.one_shot = false
	cap.explosiveness = 0.0
	Vfx.baked(cap, 16.0, 50.0)
	_sooty(cap)
	var jc := Vfx.part(cap)
	jc.name = "Jet"
	return jc


## The sparks thrown up a jet's core.
func _jet_sparks(q: float, sq: QuadMesh) -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 12.0, 10.0, 18.0, Vector3(0, -6.0, 0) + Vfx.WIND, 0.6, 1.1)
	pm.angle_min = 0.0
	pm.angle_max = 0.0
	pm.scale_curve = vfx._curve([Vector2(0, 1.0), Vector2(1, 0.0)])
	pm.color_ramp = vfx._ramp([0.0, 1.0], [Color(1, 1, 1, 1), Color(1, 0.5, 0.2, 0)])
	var js := vfx._sys(int(36 * q) + 8, 1.0, pm, vfx.spark_mat, sq)
	js.one_shot = false
	js.explosiveness = 0.0
	js.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	js.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	var jsp := Vfx.part(js)
	jsp.name = "Jet"
	return jsp
