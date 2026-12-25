class_name VehiclePropellers
extends RefCounted
## Shared profiled blades, ogive spinners and feathered blur.
static var _discs := {}
static var _disc_shader: Shader

## The blur disc of a propeller or fan of `nb` blades, from `hub` (its
## spinner or boss, a fraction of the radius) out, in the blades' colour
## `tint`: the rotors' own disc (VehicleRotors.BLUR_SHADER), lit, soft-edged
## and with its ghost blades held still against the world, so a propeller
## turning 40 rad/s doesn't strobe. Its per-rotor values are made the
## material's own here (the callers set no per-object values), one shader
## for every propeller and a material per count, hub and colour.
static func disc_material(nb: int, hub: float, tint := Color(0.15, 0.155, 0.16)) -> ShaderMaterial:
	var key := "%d_%.2f_%s" % [nb, hub, tint.to_html(false)]
	if _discs.has(key):
		return _discs[key]
	if _disc_shader == null:
		_disc_shader = Shader.new()
		_disc_shader.code = VehicleRotors.BLUR_SHADER.replace("instance uniform ", "uniform ")
	var m := ShaderMaterial.new()
	m.shader = _disc_shader
	m.set_shader_parameter("blade_count", float(nb))
	m.set_shader_parameter("blade_tint", tint)
	m.set_shader_parameter("hub", hub)
	# (a propeller's or a fan's blades are broad against the small circle
	# they sweep, two or three times a rotor's share of it, so its disc is
	# denser: at the rotors' share a drone's props and a ducted fan all but
	# vanished from above)
	m.set_shader_parameter("solidity", 1.4)
	_discs[key] = m
	return m


## A "Blur" disc under p: a flat quad `size` across, facing `face`, at `at`,
## drawn with `mat` and casting no shadow (it stands for blades that already
## cast theirs). Hidden unless `shown`: most rotors show it only at speed.
## Per-object shader values go on after (Mats.set_inst).
static func blur_disc(p: Node3D, size: Vector2, mat: Material, face := PlaneMesh.FACE_Y, at := Vector3.ZERO, shown := false) -> MeshInstance3D:
	var disc := MeshInstance3D.new()
	disc.name = "Blur"
	var pm := PlaneMesh.new()
	pm.size = size
	pm.orientation = face
	disc.mesh = pm
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = at
	disc.visible = shown
	p.add_child(disc)
	return disc


## One propeller blade along d (unit, in the disc plane of a shaft along local
## z), from radius r0 to r1: `prof` is [span fraction, chord] pairs, root to
## tip; twisted from blade angle p0 at the root to p1 at the tip, `th` its
## thickness as a fraction of chord. It pulls toward local z = fw and its
## leading edge leads as the pivot turns about +z. `foil` is the section's
## thickness profile (VehicleAirfoils.PROFILE; a small prop's can be coarser).
static func blade(_key: String, d: Vector3, r0: float, r1: float, prof: Array, p0: float, p1: float, th: float, fw := -1.0, foil := VehicleAirfoils.PROFILE) -> ArrayMesh:
	var f := Vector3(0, 0, fw)
	var t := Vector3(0, 0, 1).cross(d).normalized()
	var rings := []
	for i in range(0, prof.size(), 2):
		var u: float = prof[i]
		var c: float = prof[i + 1]
		var pa := lerpf(p0, p1, u)
		var cdir := (-t * cos(pa) - f * sin(pa)).normalized()
		var up := d.cross(cdir).normalized()
		if up.dot(f) < 0.0:
			up = -up
		var le := d * lerpf(r0, r1, u) - cdir * c * 0.4
		rings.append(VehicleAirfoils.section(le, c, th * c * lerpf(1.5, 0.7, u), up, 0.0, 1.0, cdir, 0, foil))
	return VehicleProfiles.loft(rings, 40.0)


## A spinner: an ogive from its back plate forward (toward z = fw * len) to a
## blunt point, a short skirt behind the plate.
static func spinner(_key: String, r: float, length: float, fw := -1.0, bluntness := 0.0) -> ArrayMesh:
	var prof := [[0.0, 1.0], [0.2, 0.98], [0.42, 0.9], [0.62, 0.74], [0.8, 0.5], [0.92, 0.27 + bluntness * 0.2], [0.985, 0.08 + bluntness * 0.2], [1.0, 0.0]]
	var rings := [circle(-fw * r * 0.25, r * 0.98)]
	for q: Variant in prof:
		var rr: float = r * float(q[1])
		rings.append(circle(fw * length * float(q[0]), rr))
	return VehicleProfiles.loft(rings, 50.0)


## A propeller at pos (its pivot turned by rot): a spinner, `nb` blades of
## profile `prof` out to radius r in a "Blades" node (turned a0 round the
## shaft), a "Blur" disc; the pivot goes in k.wheels and spins about its z.
## fw = 1 builds it pulling toward its own +z (a mirror-image, counter-rotating
## proprotor on a pivot turned round).
static func build(k: VehicleModels, p: Node3D, key: String, pos: Vector3, rot: Vector3, r: float, nb: int, prof: Array, p0: float, p1: float, th: float,
		spin_r: float, spin_len: float, bcol: Color, scol: Color, a0 := 0.0, fw := -1.0, bluntness := 0.0) -> Node3D:
	var pv := k._pivot(p, pos)
	pv.rotation = rot
	k._add(pv, spinner(key + "_sp", spin_r, spin_len, fw, bluntness), "paint", scol, Vector3.ZERO)
	var bl := k._pivot(pv, Vector3.ZERO)
	bl.name = "Blades"
	bl.rotation.z = a0
	for i in nb:
		var a := TAU * float(i) / float(nb)
		var d := Vector3(sin(a), cos(a), 0)
		k._add(bl, blade("%s_b%d" % [key, i], d, spin_r * 0.7, r, prof, p0, p1, th, fw), "paint", bcol, Vector3.ZERO)
	if not k.burnt:
		blur_disc(pv, Vector2(r, r) * 2.0, disc_material(nb, spin_r / r, bcol), PlaneMesh.FACE_Z, Vector3.ZERO, true)
	k.wheels.append(pv)
	return pv


static func circle(z: float, radius: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in 20:
		var angle := TAU * float(i) / 20.0
		ring.append(Vector3(cos(angle) * radius, sin(angle) * radius, z))
	return ring
