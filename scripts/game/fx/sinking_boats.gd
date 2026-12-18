class_name SinkingBoats
extends RefCounted
## Boats going down, as they look: the hull flooding, listing and sinking
## under foam, and the wreckage left drifting on the slick. Vfx owns the
## nodes and ticks this every frame while anything is sinking or afloat.

## The effects these belong to: their nodes are its children.
var vfx: Vfx
var _sinking: Array = []  # [holder, model, its transform afloat, t, seconds, hull, roll, pitch, burner, next boil]
var _flotsam: Array = []  # [node, drift, spin, t, life, size]


func _init(owner: Vfx) -> void:
	vfx = owner


## A boat sunk: her model (handed over by the vehicle as it's cleared away)
## floods and settles, lists over and goes down by the head or the stern,
## burning till the water closes over the fire; foam boils up along her as
## the air comes out, and she leaves a slick of oil with wreckage in it. A
## small boat swamps and rolls; a ship takes longer, her bow or stern rising
## as she goes.
func start(model: Node3D, burner: Node3D, xf: Transform3D, hull: Vector3) -> void:
	var h := Node3D.new()
	vfx.add_child(h)
	h.transform = xf
	h.add_child(model)
	var big := hull.z > 14.0
	if burner:
		model.add_child(burner)
		burner.transform = model.transform.affine_inverse() * burner.transform
		vfx.fire_views.set_burning(burner, 1.0, 1.0)
	var roll := (1.0 if randf() < 0.5 else -1.0) * (randf_range(0.22, 0.4) if big else randf_range(0.6, 1.4))
	var pitch := (1.0 if randf() < 0.5 else -1.0) * (randf_range(0.2, 0.4) if big else randf_range(0.08, 0.22))
	_sinking.append([h, model, model.transform, 0.0, 9.0 + hull.z * 0.6, hull, roll, pitch, burner, 0.0])
	var wv := vfx.water_view()
	if wv:
		wv.foam(xf.origin, hull.z * 0.5 + 2.0, 8.0, WaterView.BOIL)
		wv.foam(xf.origin, hull.z * 0.7 + 3.0, 6.0, WaterView.RING)


## Whether anything is sinking or still afloat.
func busy() -> bool:
	return not _sinking.is_empty() or not _flotsam.is_empty()


## Hulls settle and go under, and their wreckage drifts and sinks.
func tick(dt: float) -> void:
	var wv := vfx.water_view()
	for i in range(_sinking.size() - 1, -1, -1):
		var sk: Array = _sinking[i]
		var h: Node3D = sk[0]
		var m: Node3D = sk[1]
		sk[3] += dt
		var u: float = sk[3] / float(sk[4])
		var hull: Vector3 = sk[5]
		# she settles fast as she floods, hangs a while listing over, then goes
		var deep := hull.y + 3.5
		var y := -0.6 * smoothstep(0.0, 0.2, u) - (deep - 0.6) * pow(smoothstep(0.2, 1.0, u), 2.0)
		var roll: float = float(sk[6]) * smoothstep(0.0, 0.55, u)
		var pitch: float = float(sk[7]) * pow(smoothstep(0.15, 0.95, u), 1.4)
		if is_instance_valid(m):
			m.transform = Transform3D(Basis.from_euler(Vector3(pitch, 0.0, roll)), Vector3(0, y, 0)) * (sk[2] as Transform3D)
		# the fire burns till the water reaches it
		var b: Variant = sk[8]
		if is_instance_valid(b) and (b as Node3D).global_position.y < WaterMap.LEVEL + 0.4:
			vfx.fire_views.set_burning(b, 0.0, 0.0)
			sk[8] = null
		# the air coming out of her: foam boiling up along her length
		sk[9] -= dt
		if wv and sk[9] <= 0.0 and u < 0.97:
			sk[9] = randf_range(0.3, 0.6)
			var at := h.transform * Vector3(randf_range(-0.4, 0.4) * hull.x, 0, randf_range(-0.45, 0.45) * hull.z)
			wv.foam(at, randf_range(1.4, 2.4) * maxf(1.0, hull.x * 0.45), randf_range(3.0, 5.0), WaterView.BOIL)
		if u >= 1.0:
			if wv:
				wv.foam(h.position, hull.z * 0.45 + 2.5, 9.0, WaterView.BOIL)
				wv.foam(h.position, hull.z * 1.1 + 6.0, 150.0, WaterView.OIL)
			_wreckage(h.position, hull)
			h.queue_free()
			_sinking.remove_at(i)
	for i in range(_flotsam.size() - 1, -1, -1):
		var f: Array = _flotsam[i]
		var n: Node3D = f[0]
		f[3] += dt
		var age: float = f[3]
		var life: float = f[4]
		f[1] = (f[1] as Vector3) * exp(-dt * 0.08)
		n.position += (f[1] as Vector3) * dt
		n.rotation.y += float(f[2]) * dt
		# bobbing on the swell, waterlogged in the end and gone
		var swell := wv.height_at(n.position) if wv else 0.0
		var sunk := smoothstep(life - 8.0, life, age) * float(f[5]) * 1.5
		n.position.y = WaterMap.LEVEL + swell + 0.03 * sin(age * 1.7 + float(i)) - sunk
		n.rotation.x = 0.12 * sin(age * 1.3 + float(i) * 2.1)
		n.rotation.z = 0.1 * sin(age * 1.1 + float(i))
		if age >= life:
			n.queue_free()
			_flotsam.remove_at(i)


## What floats up from a wreck: planks, crates, cushions, a life jacket,
## drifting apart on the slick.
func _wreckage(p: Vector3, hull: Vector3) -> void:
	var cols := [Color(0.55, 0.44, 0.3), Color(0.46, 0.37, 0.26), Color(0.62, 0.62, 0.6), Color(0.9, 0.4, 0.08), Color(0.75, 0.73, 0.68)]
	var big := 1.0 if hull.z < 14.0 else 1.5
	for i in int(clampf(hull.z * 0.6, 6.0, 16.0)):
		var b := MeshInstance3D.new()
		var sz := randf_range(0.25, 0.8) * big
		b.mesh = Res.box(Vector3(sz, sz * 0.22, sz * randf_range(0.6, 2.8)))
		b.material_override = Res.mat(cols[i % cols.size()])
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx.add_child(b)
		b.position = p + Vector3(randf_range(-0.6, 0.6) * hull.x, 0, randf_range(-0.4, 0.4) * hull.z)
		b.rotation.y = randf() * TAU
		var drift := Vector3(randf_range(-1.0, 1.0), 0, randf_range(-1.0, 1.0)) * randf_range(0.2, 0.8)
		_flotsam.append([b, drift, randf_range(-0.25, 0.25), 0.0, randf_range(50.0, 90.0), sz * 0.3])
