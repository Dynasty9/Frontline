class_name StrikePlumes
extends RefCounted
## The smoke a strike leaves behind: a column that keeps billowing up out of
## the crater for a while, swelling and leaning downwind as it rises, and a
## haze of dust and smoke that rolls out along the ground and hangs there.
## Several hits close together feed the same plume, so a barrage builds one
## great drifting cloud over the target instead of a row of puffs. The
## emitters work in world space, so moving one to a new strike never cuts off
## the smoke already up. Vfx owns the nodes and ticks this every frame.

## Each size of plume: [scale, column particles, column life, haze particles, haze life, seconds of emission]
const PLUMES := {"M": [1.0, 30, 13.0, 6, 16.0, 7.0], "L": [1.7, 52, 20.0, 10, 24.0, 16.0]}
## How many plumes of each size stand at once.
const MAX_PLUMES := {"M": 8, "L": 6}

## The effects these belong to: their nodes are its children, and its
## materials and particle helpers make them.
var vfx: Vfx
var _plumes := {"M": [], "L": []}  # [node, t, emit seconds, life] - smoke that hangs over a strike


func _init(owner: Vfx) -> void:
	vfx = owner


## One plume's column and ground haze, of class `cls` (PLUMES).
func _build_plume(cls: String) -> Node3D:
	var spec: Array = PLUMES[cls]
	var k: float = spec[0]
	var h := Node3D.new()
	vfx.add_child(h)
	if SmokeColumn.wanted():
		var column := SmokeColumn.new(SmokeColumn.STRIKE)
		h.add_child(column)
		h.set_meta("col", column)
		return h
	var pm := vfx._pm(Vector3.UP, 24.0, 0.9 * k, 2.6 * k, Vector3(0.2, 0.22, 0.08), 2.0 * k, 3.4 * k)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 1.1 * k
	pm.damping_min = 0.16
	pm.damping_max = 0.26
	pm.angular_velocity_min = -7.0
	pm.angular_velocity_max = 7.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6
	pm.turbulence_noise_scale = 9.0
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_curve = vfx._curve([Vector2(0, 0.45), Vector2(0.2, 1.0), Vector2(0.6, 1.9), Vector2(1, 2.7)])
	pm.color_ramp = vfx._ramp([0.0, 0.06, 0.25, 0.6, 1.0], [Color(0.12, 0.105, 0.09, 0.0), Color(0.13, 0.115, 0.1, 0.78), Color(0.21, 0.2, 0.19, 0.56), Color(0.32, 0.315, 0.31, 0.28), Color(0.42, 0.42, 0.41, 0.0)])
	pm.color_initial_ramp = vfx._ramp([0.0, 1.0], [Color(0.82, 0.82, 0.82), Color(1.18, 1.14, 1.1)])
	var col := vfx._sys(spec[1], spec[2], pm, vfx.smoke_mat)
	col.one_shot = false
	col.explosiveness = 0.0
	col.randomness = 0.6
	col.visibility_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 70, 90))
	Mats.set_inst(col, &"density", 0.85)
	Mats.set_inst(col, &"erode", 1.2)
	pm = vfx._pm(Vector3(1, 0, 0), 180.0, 0.4 * k, 1.5 * k, Vector3(0.12, 0.012, 0.05), 3.0 * k, 5.0 * k)
	pm.flatness = 1.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 2.4 * k
	pm.emission_ring_inner_radius = 0.6 * k
	pm.emission_ring_height = 0.3
	pm.damping_min = 0.12
	pm.damping_max = 0.2
	pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(0.3, 1.0), Vector2(1, 1.8)])
	pm.color_ramp = vfx._ramp([0.0, 0.1, 0.6, 1.0], [Color(0.32, 0.29, 0.25, 0.0), Color(0.33, 0.3, 0.26, 0.24), Color(0.38, 0.36, 0.33, 0.14), Color(0.42, 0.41, 0.39, 0.0)])
	var hz := vfx._sys(spec[3], spec[4], pm, vfx.smoke_mat)
	hz.one_shot = false
	hz.explosiveness = 0.0
	hz.randomness = 0.5
	hz.visibility_aabb = AABB(Vector3(-45, -5, -45), Vector3(90, 20, 90))
	Mats.set_inst(hz, &"density", 0.6)
	Mats.set_inst(hz, &"erode", 0.8)
	hz.position = Vector3(0, 0.6, 0)
	var cn := Vfx.part(col)
	var hn := Vfx.part(hz)
	h.add_child(cn)
	h.add_child(hn)
	h.set_meta("col", cn)
	h.set_meta("haze", hn)
	return h


## A strike of `size` at p sends one up, or feeds one still going next to it.
func start(p: Vector3, size: float) -> void:
	var cls := "L" if size >= 1.8 else "M"
	var spec: Array = PLUMES[cls]
	var emit: float = spec[5] * clampf(size / (2.3 if cls == "L" else 1.3), 0.6, 1.3)
	var life: float = spec[2]
	var ground := Vector3(p.x, vfx.world.ground_y(p) + 0.4 if vfx.world and p.y > -5.0 else p.y, p.z)
	# another hit right next to a plume still going: feed that one
	for e: Variant in _plumes.L + _plumes.M:
		if float(e[1]) < float(e[2]) and (e[0] as Node3D).global_position.distance_to(ground) < 7.0:
			e[1] = minf(float(e[1]), float(e[2]) * 0.25)
			e[2] = maxf(float(e[2]), emit)
			return
	var arr: Array = _plumes[cls]
	var pick: Variant = null
	var oldest: Variant = null
	for e: Variant in arr:
		if float(e[1]) > float(e[2]) + float(e[3]):
			pick = e
			break
		if oldest == null or float(e[1]) > float(oldest[1]):
			oldest = e
	if pick == null and arr.size() < int(MAX_PLUMES[cls]):
		pick = [_build_plume(cls), 0.0, emit, life]
		arr.append(pick)
	elif pick == null:
		pick = oldest  # its smoke already up keeps drifting: the emitters work in world space
	var node: Node3D = pick[0]
	node.global_position = ground
	pick[1] = 0.0
	# Sample once per activation, including when this holder is recycled.
	var strength := randf_range(0.42, 1.0)
	node.set_meta("strength", strength)
	pick[2] = emit * lerpf(0.65, 1.1, strength)
	pick[3] = life
	var column := node.get_meta("col") as SmokeColumn
	if column:
		column.cast(SmokeColumn.STRIKE, 1.5 * float(spec[0]) * lerpf(0.8, 1.15, strength))
		column.visible = true
		column.emitting = true
		pick[3] = column.lifetime
		return
	var fx := Settings.fx_mult()
	for key: String in ["col", "haze"]:
		var ps: GeometryInstance3D = node.get_meta(key)
		ps.visible = true
		if key == "col":
			var scale_k := float(spec[0]) * strength
			Vfx.pm_set(ps, &"scale_min", 2.0 * scale_k)
			Vfx.pm_set(ps, &"initial_velocity_max", 2.6 * scale_k)
			Vfx.pm_set(ps, &"scale_max", 3.4 * scale_k)
		Vfx.set_ratio(ps, clampf(fx * strength, 0.1, 1.0))
		Mats.set_inst(ps, &"seed", randf() * 100.0)
		Vfx.set_emitting(ps, true)


## (view) The strikes' pillars of smoke still standing, as [where, seconds
## since it went up, how much smoke (0..1), how big]: the shade each throws
## (SmokeShadow).
func columns() -> Array:
	var out := []
	for cls: Variant in _plumes:
		var big := float(PLUMES[cls][0])
		for e: Variant in _plumes[cls]:
			var node: Node3D = e[0]
			var t := float(e[1])
			var emit := float(e[2])
			var life := float(e[3])
			var col: GeometryInstance3D = node.get_meta("col")
			if not col.visible or t > emit + life:
				continue
			var amount := float(node.get_meta("strength", 1.0)) * smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(emit * 0.6, emit + life * 0.6, t))
			if amount > 0.02:
				out.append([node.global_position, t, amount, big])
	return out


## Each plume thins as it burns out, then stops and is hidden.
func tick(dt: float) -> void:
	var fx := clampf(Settings.fx_mult(), 0.1, 1.0)
	for cls: Variant in _plumes:
		for e: Variant in _plumes[cls]:
			e[1] = float(e[1]) + dt
			var t: float = e[1]
			var emit: float = e[2]
			var node: Node3D = e[0]
			var col: GeometryInstance3D = node.get_meta("col")
			if col is SmokeColumn:
				_tick_column(col as SmokeColumn, t, emit, float(e[3]))
				continue
			var hz: GeometryInstance3D = node.get_meta("haze")
			if t < emit:
				# thick at first, thinning to a wisp before it stops
				Vfx.set_ratio(col, clampf(fx * float(node.get_meta("strength")) * maxf(0.12, exp(-t / (emit * 0.45))), 0.05, 1.0))
				Vfx.set_emitting(hz, t < emit * 0.4)
			elif Vfx.is_emitting(col):
				Vfx.set_emitting(col, false)
				Vfx.set_emitting(hz, false)
			elif t > emit + float(e[3]) + 1.0 and col.visible:
				col.visible = false
				hz.visible = false


## A plume drawn as one column (SmokeColumn): it pours while its fire lasts,
## thinning, then what is up goes on up.
func _tick_column(column: SmokeColumn, t: float, emit: float, life: float) -> void:
	if t < emit:
		column.burn(maxf(0.3, exp(-t / (emit * 0.8))), 0.0)
	elif column.emitting:
		column.emitting = false
	elif t > emit + life + 1.0:
		column.visible = false


## Stops every plume at once and hides it (Vfx.prewarm, done with its warm-up).
func stop_all() -> void:
	for cls: Variant in _plumes:
		for e: Variant in _plumes[cls]:
			e[1] = 9999.0
			for key: String in ["col", "haze"]:
				if not (e[0] as Node3D).has_meta(key):
					continue
				var ps: GeometryInstance3D = (e[0] as Node3D).get_meta(key)
				Vfx.set_emitting(ps, false)
				ps.visible = false
