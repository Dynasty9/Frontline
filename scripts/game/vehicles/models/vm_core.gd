class_name VmCore
extends RefCounted
## Procedural models: the core roster - the vehicles every match fields (the
## M1A2 SEP, the T-55A, the Hilux technicals, the M1151, the M2A3 Bradley, the
## BTR-80, the AH-64D and the UH-60) and the fallback convoy truck.
## Conventions as in VehicleModels: local -Z is forward, y = 0 is the ground,
## metres; parts via k._add / k._box / k._cyl, lofted solids via
## VehicleModels.loft / extrude_x / solid (cache keys unique, "core_" prefixed).
##
## These models stand in for the originals in vehicle_models.gd, so they keep
## those builders' contracts: the same k.turret / k.gun_tip / k.mg_tip per
## key, every road wheel and tyre in k.wheels, the helicopters' rotor, blades,
## blur disc and tail rotor. Footprints stay close to the keys' Defs sizes: the
## Abrams and the Bradley are built a touch under full scale (0.9), the two
## helicopters at 0.65 (as the originals were), the rest at full scale.
##
## Each vehicle's builder has a file of its own (VmAbrams, VmT55, VmHilux,
## VmHumvee, VmBtr80, VmBradley, VmCoreHelis, VmM35); this one picks the
## builder by key and keeps the parts they share.

## Every model key this file builds.
## ("m35" is the supply convoy's truck, "truck", under its own name.)
const KEYS: Array[String] = ["tank", "old_tank", "technical", "aa_tech", "humvee", "ifv", "btr", "apc", "gunship", "heli", "truck", "m35"]

const X90 := Vector3(PI / 2, 0, 0)  # a cylinder lying along Z (barrels)
const Z90 := Vector3(0, 0, PI / 2)  # a cylinder lying along X (axles, wheels)
const GUN := Color(0.3, 0.32, 0.24)  # painted gun barrels, thermal sleeves
const OD := Color(0.3, 0.32, 0.22)  # olive drab: ammo cans, jerrycans
const BAG := Color(0.38, 0.37, 0.27)  # canvas bags and covers
const TAN_BAG := Color(0.45, 0.42, 0.35)  # coyote kit: a greyish tan, which the warm sun would turn orange were it any yellower
const TAN_BAG_WRECK := Color(0.47, 0.42, 0.31)  # (the old sand a wreck keeps: its roll's straps take the tint)


## Builds the model for `key` into k; false if this file doesn't know it.
static func build(k: VehicleModels, key: String, team: int, rng_seed: int) -> bool:
	match key:
		"tank":
			VmAbrams.build(k, team, rng_seed)
		"old_tank":
			VmT55.build(k, team, rng_seed)
		"technical":
			VmHilux.build(k, team, rng_seed, false)
		"aa_tech":
			VmHilux.build(k, team, rng_seed, true)
		"humvee":
			VmHumvee.build(k, team, rng_seed)
		"ifv":
			VmBradley.build(k, team, rng_seed)
		"btr", "apc":
			VmBtr80.build(k, team, rng_seed)
		"gunship":
			VmCoreHelis.apache(k, team)
		"heli":
			VmCoreHelis.blackhawk(k, team)
		"truck", "m35":
			# The supply convoy runs the M35, under seven metres, in each side's
			# colours. (It was the ten-metre HEMTT and the eight-metre Zamak,
			# drawn round a hull a lorry's length shorter: their ends hung
			# through the walls they passed, and FOB and village roads had no
			# room to turn them.)
			VmM35.build(k, team)
		_:
			return false
	return true


# --- shared helpers ------------------------------------------------------------------

static func _cam(team: int) -> String:
	return "camo_tank" if team != 1 else "camo_tank_rebel"


static var _plain := {}


## k._box, but a small part (under 4 cm thick somewhere) gets a plain box:
## its chamfers wouldn't show, and a bevelled box costs four times the
## vertices - these models stand on the battlefield by the dozen.
static func _bx(k: VehicleModels, p: Node3D, s: Vector3, pos: Vector3, mat: String, col: Variant = null, rot := Vector3.ZERO, shadow := true) -> Variant:
	if minf(s.x, minf(s.y, s.z)) >= 0.04:
		return k._box(p, s, pos, mat, col, rot, shadow)
	var key := "%.3f,%.3f,%.3f" % [s.x, s.y, s.z]
	if not _plain.has(key):
		var bm := BoxMesh.new()
		bm.size = s
		_plain[key] = bm
	return k._add(p, _plain[key], mat, col, pos, rot, Vector3.ONE, shadow)


## The Euler rotation that turns +Y onto direction d.
static func _aim(d: Vector3) -> Vector3:
	var u := d.normalized()
	if u.dot(Vector3.UP) < -0.9999:
		return Vector3(PI, 0, 0)
	if u.dot(Vector3.UP) > 0.9999:
		return Vector3.ZERO
	return Basis(Quaternion(Vector3.UP, u)).get_euler()


## A round bar from a to b (radius r, or r at a and rb at b).
static func _tube(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, r: float, mat: String, col: Variant = null, segs := 8, shadow := true, rb := -1.0) -> Variant:
	return VehicleFrames.tube(k, p, a, b, r, mat, col, segs, shadow, rb)


## A tube along a polyline, the joints rounded.
static func _path(k: VehicleModels, p: Node3D, pts: Array, r: float, mat: String, col: Variant = null, segs := 8) -> void:
	VehicleFrames.path(k, p, pts, r, mat, col, segs)


## A square-section bar from a to b, w across (kept level where it can be), t thick.
static func _bar(k: VehicleModels, p: Node3D, a: Vector3, b: Vector3, w: float, t: float, mat: String, col: Variant = null, shadow := true) -> Variant:
	return VehicleFrames.beam(k, p, a, b, w, t, mat, col, shadow, true)


## A plate lying on a face seen side-on: its length from a to b ((z, y)
## points), centred on x, w wide, t thick, pushed `push` out along the face's
## normal (outward is up/forward when a -> b climbs a front face toward the back).
static func _zy(k: VehicleModels, p: Node3D, x: float, w: float, a: Vector2, b: Vector2, t: float, push: float, mat: String, col: Variant = null, shadow := true) -> Variant:
	var d := b - a
	var dn := d.normalized()
	var n := Vector2(-dn.y, dn.x)
	var c := (a + b) * 0.5 + n * (push + t * 0.5)
	return _bx(k, p, Vector3(w, d.length(), t), Vector3(x, c.y, c.x), mat, col, Vector3(atan2(d.x, d.y), 0, 0), shadow)


## A box lying flat on a face: local x along ex, y along ey (squared up), its
## thickness standing out of the face toward `out`; surf the point under its centre.
static func _on_face(k: VehicleModels, p: Node3D, surf: Vector3, ex: Vector3, ey: Vector3, out: Vector3, size: Vector3, mat: String, col: Variant = null, shadow := true) -> Variant:
	var x := ex.normalized()
	var z := x.cross(ey).normalized()
	if z.dot(out) < 0.0:
		z = -z
		x = -x
	var y := z.cross(x)
	return _bx(k, p, size, surf + z * size.z * 0.5, mat, col, Basis(x, y, z).get_euler(), shadow)


## Rings for VehicleModels.solid from plan outlines (x, z pairs) at heights.
static func _rings(outlines: Array, ys: Array) -> Array:
	var r := []
	for i in outlines.size():
		r.append(VehicleModels.ring_y(VehicleModels._v2(outlines[i]), ys[i]))
	return r


## A ring across x at z from (x, y) pairs.
static func ring_z(pairs: Array, z: float) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in range(0, pairs.size(), 2):
		r.append(Vector3(pairs[i], pairs[i + 1], z))
	return r


## A weld run along `points` (Vector3s; a closed loop repeats its first point
## last). Armour plate is welded at its joints, and the bead's round section
## riding a lofted hull's sharp edge catches the light along it as a real
## welded, ground edge does, where a dead-sharp corner reads as CG.
static func _weld(k: VehicleModels, p: Node3D, points: Array, mat: String, col: Variant = null, r := 0.016) -> void:
	VehicleBody.bead(k, p, points, r, mat, col, 6, false)


## The points of a plan outline ((x, z) pairs) at height y, closed: a weld
## round a roof's edge or a cover plate's foot.
static func loop_y(pairs: Array, y: float) -> Array:
	var pts := []
	for i in range(0, pairs.size(), 2):
		pts.append(Vector3(pairs[i], y, pairs[i + 1]))
	pts.append(pts[0])
	return pts


## A weld round a roof's edge, seated in the joint: the plan outline ((x, z)
## pairs, convex) at height y moved in by `inset` and down by `drop`, closed.
## A fillet weld fills the corner where the roof plate meets the side or the
## glacis, its bead standing a few millimetres proud of both; centred on the
## corner (as loop_y lays it) the default bead stood out of the edge like a
## pipe laid along it, an elbow at every corner. `open` keeps only the
## outline's points from `first` on, that many of them, unclosed: a run
## along part of the edge.
static func _seated(pairs: Array, y: float, inset := 0.008, drop := 0.01, first := 0, open := 0) -> Array:
	var d := []
	for i in pairs.size() >> 1:
		d.append(inset)
	var q := VehicleWheelArches._inset(VehicleModels._v2(pairs), d)
	var pts := []
	var count := open if open > 0 else q.size()
	for i in count:
		var v := q[(first + i) % q.size()]
		pts.append(Vector3(v.x, y - drop, v.y))
	if open <= 0:
		pts.append(pts[0])
	return pts


## A cover plate welded flat on a roof: the plan outline ((x, z) pairs,
## convex), t thick standing on y, with the weld round its foot. The roof
## plates over a tank's armour cavities and its blow-off panels are such
## plates; their raised edge and weld are what a turret roof's breakup reads
## as from above.
static func _cover(k: VehicleModels, p: Node3D, key: String, outline: Array, y: float, t: float, mat: String, col: Variant = null) -> void:
	k._add(p, VehicleModels.loft(key, outline, outline, y - 0.004, y + t, 0.01), mat, col, Vector3.ZERO)
	_weld(k, p, loop_y(outline, y), mat, col, minf(0.012, t * 0.6))


## Armoured glass: inches of laminate, green-blue through its depth where a
## windscreen's thin pane is near black.
const ARMOR_GLASS := Color(0.08, 0.13, 0.13)


## A tactical number stencilled on a flat face: `text` h tall, centred on
## `center` (a point on the face), reading along `along` as seen from outside,
## `out` the face's outward normal (VehicleMarkings.face_text: heavy stencil
## bars, gone with the paint on a wreck). Crews paint these big on turret and
## hull sides so a commander can tell his vehicles apart; from the RTS camera
## they're the detail that reads. The US Army's are CARC sand (`col`), as its
## chevrons are.
static func _stencil(k: VehicleModels, p: Node3D, text: String, h: float, center: Vector3, along: Vector3, out: Vector3, col := VehicleMarkings.STENCIL_SAND) -> void:
	VehicleMarkings.face_text(k, p, text, h, center, along, out, col)


## Exhaust soot, streaked back along a face from an outlet by the slipstream:
## a smear tapering away from it (VehicleMarkings, gone with the paint on a
## wreck), laid on the plane through `origin` (the outlet's trailing edge)
## spanned by `along` (the way the exhaust trails) and `up`, `out` the
## face's outward normal; `length` long, `height` tall at the outlet.
static func _soot(k: VehicleModels, p: Node3D, origin: Vector3, along: Vector3, up: Vector3, out: Vector3, length: float, height: float) -> void:
	# Soot thins into the paint toward its edges: VehicleBody.soot's graded
	# films, which carry the hull's camouflage through the faint outer ones
	# (two flat grey and black films ended in a hard line on the paint). Its
	# outermost film runs 1.18 x as long and 1.3 x as tall as the size it's
	# given, so it is given less, to cover the plate it was fitted to.
	VehicleBody.soot(k, p, origin, along, up, out, length / 1.18, height / 1.3)


## A chamfered rectangle (x0..x1, z0..z1) as plan outline pairs.
static func _oct(x0: float, x1: float, z0: float, z1: float, c: float) -> Array:
	return [x0 + c, z0, x1 - c, z0, x1, z0 + c, x1, z1 - c, x1 - c, z1, x0 + c, z1, x0, z1 - c, x0, z0 + c]


const DISHED_PRESSING := -1
static var _wheel_discs := {}


## The outer pressing dips behind its lip and rises again at the hub. The
## radial ribs are part of the surface, so they turn through light and shade.
static func _wheel_disc(spokes: int) -> ArrayMesh:
	if _wheel_discs.has(spokes):
		return _wheel_discs[spokes]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Radius, offset along the axle, and additional height on the crest of a rib.
	var rings := [Vector3(0.17, 0.18, 0), Vector3(0.29, 0.14, 0.015),
		Vector3(0.46, 0.016, 0.12), Vector3(0.66, 0.012, 0.10),
		Vector3(0.75, 0.065, 0.025), Vector3(0.79, 0.10, 0), Vector3(0.83, 0.025, 0)]
	if spokes == DISHED_PRESSING:
		rings = [Vector3(0.16,0.23,0), Vector3(0.32,0.19,0), Vector3(0.39,-0.015,0),
			Vector3(0.55,-0.12,0), Vector3(0.68,-0.09,0), Vector3(0.75,0.015,0),
			Vector3(0.81,0.13,0), Vector3(0.86,0.14,0), Vector3(0.88,0.04,0)]
	var segments := 48
	for ring: Vector3 in rings:
		for j in segments:
			var a := TAU * j / segments
			var ridge := pow(0.5 + 0.5 * cos(a * spokes), 3.0) if spokes > 0 else 0.0
			surface.add_vertex(Vector3(ring.y + ridge * ring.z, ring.x * sin(a), ring.x * cos(a)))
	for i in rings.size() - 1:
		for j in segments:
			var a := i * segments + j
			var b := i * segments + (j + 1) % segments
			for idx: int in [a, a + segments, b, b, a + segments, b + segments]:
				surface.add_index(idx)
	surface.generate_normals()
	var mesh := MeshArrays.commit(surface)
	_wheel_discs[spokes] = mesh
	return mesh


static var _tyre_mesh: ArrayMesh


## The rubber band leaves room behind the lip for the recessed wheel pressing.
static func _hollow_tyre() -> ArrayMesh:
	if _tyre_mesh != null:
		return _tyre_mesh
	var tyre := SurfaceTool.new()
	tyre.begin(Mesh.PRIMITIVE_TRIANGLES)
	var section := [Vector2(-0.5,0.80),Vector2(-0.5,0.94),Vector2(-0.44,0.989),
		Vector2(-0.34,1.0),Vector2(0.34,1.0),Vector2(0.44,0.989),Vector2(0.5,0.94),Vector2(0.5,0.80)]
	var sides := 40
	for p: Vector2 in section:
		for j in sides:
			var a := TAU * j / sides
			tyre.add_vertex(Vector3(p.x, p.y * sin(a), p.y * cos(a)))
	for i in section.size():
		for j in sides:
			var a := i * sides + j
			var b := i * sides + (j + 1) % sides
			var c := ((i + 1) % section.size()) * sides + j
			var d := ((i + 1) % section.size()) * sides + (j + 1) % sides
			for index: int in [a, b, c, b, d, c]:
				tyre.add_index(index)
	tyre.generate_normals()
	_tyre_mesh = MeshArrays.commit(tyre)
	return _tyre_mesh


## Twin tyres leave a passage for the guide horns between the wheels.
static func _road_wheel(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null, spokes := 0) -> Node3D:
	var pv := k._pivot(p, pos)
	pv.set_meta(&"radius", r)
	for sx: float in [-1.0, 1.0]:
		if spokes == DISHED_PRESSING:
			k._add(pv, _hollow_tyre(), "rubber", null, Vector3(sx * w * 0.3, 0, 0), Vector3.ZERO, Vector3(w * 0.4, r, r))
		else:
			k._cyl(pv, r, r, w * 0.4, Vector3(sx * w * 0.3, 0, 0), Z90, "rubber", null, 32)
	var ox := signf(pos.x)
	var face := ox * (w * 0.5 + 0.002)
	var rot := Vector3.UP * (PI if ox < 0 else 0.0)
	k._add(pv, _wheel_disc(spokes), mat, col, Vector3(face, 0, 0), rot, Vector3.ONE * r)
	k._cyl(pv, r * 0.20, r * 0.20, w + r * 0.40, Vector3.ZERO, Z90, mat, col, 16)
	for i in 8:
		var a := TAU * i / 8.0
		k._cyl(pv, r * 0.032, r * 0.032, r * 0.044, Vector3(face + ox * r * 0.16, sin(a) * r * 0.27, cos(a) * r * 0.27), Z90, "gunmetal_w", null, 6, false)
		if spokes == DISHED_PRESSING:
			# Outer fasteners catch the light along the rim of the dished pressing.
			k._cyl(pv, r * 0.040, r * 0.043, r * 0.070, Vector3(face - ox * r * 0.07, sin(a) * r * 0.675, cos(a) * r * 0.675), Z90, "gunmetal_w", Color("68604e"), 6, false)
	if spokes == DISHED_PRESSING:
		k._add(pv, Res.sphere(1, 16), "gunmetal_w", Color("49483e"), Vector3(face + ox * r * 0.18, 0, 0), Vector3.ZERO, Vector3(0.075, 0.16, 0.16) * r)
	k.wheels.append(pv)
	return pv


## A toothed drive sprocket spinning about x.
static func _sprocket(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null, teeth := 11) -> Node3D:
	var pv := VehicleWheels.sprocket(k, p, pos, r, w, mat, col, teeth)
	pv.set_meta(&"radius", r)
	pv.set_meta(&"teeth", teeth)
	return pv


## A steel idler wheel spinning about x: the road wheels' twin pressed discs
## with their hub and bolt circle (VehicleWheels.road), but steel-rimmed where
## a road wheel is tyred, since the idler only tensions the track and runs on
## the links' inner faces. Built the road wheels' way, it reads as one of the
## set from the battle camera instead of a smooth drum of another make.
static func _idler(k: VehicleModels, p: Node3D, pos: Vector3, r: float, w: float, mat: String, col: Variant = null) -> Node3D:
	var pv := VehicleWheels.road(k, p, pos, r, w, mat, col, 0, false)
	pv.set_meta(&"radius", r)
	return pv


## A track: a belt of link plates round the convex hull of its wheels (each
## circle (z, y, r)) at x, w wide, th thick. A return run without rollers
## sits on the road wheels, with its guide horns visible in the gaps.
static func _belt(k: VehicleModels, p: Node3D, x: float, w: float, circles: Array, th := 0.08, rests_on_wheels := false) -> void:
	var pts := PackedVector2Array()
	for c: Variant in circles:
		var cv: Vector3 = c
		var rr := cv.z + th * 0.5
		# Include the bottom tangent. An inscribed polygon between samples
		# leaves daylight under every pad, even on a perfectly flat road.
		for i in 24:
			var a := TAU * i / 24.0
			pts.append(Vector2(cv.x + cos(a) * rr, cv.y + sin(a) * rr))
	var hull := Geometry2D.convex_hull(pts)
	if not k.burnt:
		var belt := preload("res://scripts/game/vehicles/track_belt.gd").new()
		belt.position.x = x
		p.add_child(belt)
		belt.build(VehicleTracks.on_rollers(k, hull, circles, th * 0.5), w, th, k.wheels, rests_on_wheels)
		k.belts.append(belt)
		return
	# The wreck keeps its kind of track: the T-55's (the one whose return run
	# rests on its wheels) is cast single-pin steel, the Abrams' and Bradley's
	# double-pin with rubber pads and centre guides.
	VehicleTracks.shoes(k, p, x, w, hull, th, 0.20, not rests_on_wheels, true)


## A headlight facing f (-1 forward, 1 back): housing, lens, wire guard.
static func _lamp(k: VehicleModels, p: Node3D, pos: Vector3, r := 0.08, f := -1.0, guard := true) -> void:
	VehicleFittings.lamp_unit(k, p, pos, Vector3(r * 2.6, r * 2.3, 0.12), f, [r], Rect2(), "cage" if guard else "")


## A tail light cluster (red and amber) facing back.
static func _taillight(k: VehicleModels, p: Node3D, pos: Vector3) -> void:
	VehicleFittings.tail_cluster(k, p, pos)


## A whip antenna on a base.
static func _antenna(k: VehicleModels, p: Node3D, pos: Vector3, h := 2.0) -> void:
	VehicleFittings.antenna(k, p, pos, h)


## A bank of smoke-grenade dischargers: `rows` x `cols` tubes on a bracket,
## the bank turned by yaw (0 faces forward, positive turns it to the left),
## the tubes pitched up.
static func _smoke(k: VehicleModels, p: Node3D, pos: Vector3, yaw: float, cols := 3, rows := 2, pitch := 0.5, r := 0.042) -> void:
	var t := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), pos)
	var tubes := []
	for j in rows:
		for i in cols:
			var fx := (i - (cols - 1) * 0.5) * r * 2.3
			var lp := Vector3(fx, 0.05 + j * r * 2.1, -0.02 + j * 0.03)
			tubes.append(Transform3D(t.basis * Basis.from_euler(Vector3(-PI / 2 + pitch + j * 0.15, fx * 1.2, 0)), t * lp))
	VehicleFittings.smoke_bank(k, p, t * Vector3(0, -0.03, 0.02), Vector3(cols * r * 2.3 + 0.04, 0.06, 0.16), Vector3(0, yaw, 0), tubes, r, 0.22)


## A tow shackle (a U on its pin) at pos, facing f (-1 forward, 1 back).
static func _shackle(k: VehicleModels, p: Node3D, pos: Vector3, f := -1.0) -> void:
	VehicleFittings.tow_shackle(k, p, pos, f)


## A periscope head facing along yaw (0: forward), with its glass.
static func _periscope(k: VehicleModels, p: Node3D, pos: Vector3, yaw := 0.0, pitch := 0.0) -> void:
	VehicleFittings.periscope(k, p, pos, Vector3(0.18, 0.1, 0.12), Vector3(pitch, yaw, 0))


## A round hatch: the ring, the lid, its hinge and handle.
static func _hatch(k: VehicleModels, p: Node3D, pos: Vector3, r: float, mat: String, col: Variant = null, hinge_z := 1.0) -> void:
	VehicleFittings.hatch(k, p, pos + Vector3(0, 0.085, 0), r, mat, col, hinge_z)


## A jerrycan standing upright, its broad face toward x (yaw turns it).
static func _jerry(k: VehicleModels, p: Node3D, pos: Vector3, col := OD, yaw := 0.0) -> void:
	VehicleFittings.jerrycan(k, p, pos, col, Vector3(0, yaw, 0))


## An ammo can, its long side along z (yaw turns it).
static func _ammo_can(k: VehicleModels, p: Node3D, pos: Vector3, yaw := 0.0, col := OD) -> void:
	VehicleFittings.ammo_can(k, p, pos, col, Vector3(0, yaw, 0))


## A lifting eye (a small loop) standing on a surface at pos.
static func _eye(k: VehicleModels, p: Node3D, pos: Vector3, yaw := 0.0) -> void:
	VehicleFittings.lifting_eye(k, p, pos, yaw)


## The crew's kit on a stretch of bare roof or deck. No tank or carrier in
## the field runs with an empty top: what its crew keeps where they can reach
## it from the hatches is what the battle camera sees of it, a canvas kit bag
## or a tarpaulin bundled in its straps, a pair of ammunition cans, or the
## tow cable coiled flat. `at` is the middle of the free patch on the plate's
## top, `room` its size (x across it, y along `yaw`, the patch's direction
## about the parent's Y), which the caller keeps clear of hatches, sights and
## the guns' sweep; `col` the canvas. One crew in five keeps the patch clear.
## Only on a vehicle with a load of its own (VehicleCargo.kit, salted by
## `salt`): wrecks, burnt hulks and scenery stay as the builders made them.
## On a turret's roof, half the crews who'd carry a bundle carry the tarpaulin
## rolled instead (VehicleCloth.tarp_roll: VehicleCloth.roll's shape without
## its buckles, cheap enough for a roof's worth of kit), lying along the patch
## where the turret's bulk keeps it out of the hatches' way; a hull roof the
## troops climb out over keeps its flat bundles.
static func roof_kit(k: VehicleModels, p: Node3D, at: Vector3, yaw: float, room: Vector2, salt: int, col := BAG) -> void:
	if k.wreck:
		return
	var rng := VehicleCargo.kit(k, p, at, 40 + salt)
	if rng == null:
		return
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var r := rng.randf()
	if r < 0.2:
		return
	# (on a patch too narrow for two cans side by side their share goes to
	# the bundle, not to a coil a hand across, which read as nothing from
	# above)
	if r >= 0.5 and r < 0.75 and room.x < 0.36 and room.y >= 0.5:
		r = 0.45
	if r < 0.5 and room.y >= 0.5 and _on_turret(k, p) and rng.randf() < 0.5:
		# (a tarp rolled a hand and a half across, its length on a 5 cm
		# step so a few cached rolls serve every turret, in a tarpaulin's
		# shade of the crew's canvas)
		var radius := 0.085
		var length := snappedf(minf(room.y * 0.9, 0.85), 0.05)
		var tint := VehicleCargo.kit_colour(rng, col, VehicleCargo.KIT_TARP, 0.4)
		VehicleCloth.tarp_roll(k, p, at + Vector3.UP * radius, radius, length, Vector3(PI / 2, yaw + rng.randf_range(-0.06, 0.06), 0), tint)
	elif r < 0.5 and room.y >= 0.5:
		# (sizes on a 5 cm step, so a few cached shapes serve every roof; the
		# bundle's length lies along the patch) A crew's bundle is a long
		# roll of bedding and a kit bag lashed together, most of a metre: a
		# 70 cm brick in a shade under the crew's canvas read from the battle
		# camera as a briefcase on a bare roof. It goes in the canvas a little
		# sun-faded, as kit that lives on a roof does.
		var size := Vector3(snappedf(minf(room.y * 0.9, 0.9), 0.05), 0.24, snappedf(minf(room.x * 0.9, 0.45), 0.05))
		k._bag(p, size, at + Vector3.UP * size.y * 0.5, "canvas", col.lightened(0.1), Vector3(0, yaw - PI / 2 + rng.randf_range(-0.08, 0.08), 0))
	elif r < 0.75 and room.x >= 0.36:
		# side by side, lids up, each set down a little askew
		for i in 2:
			VehicleFittings.ammo_can(k, p, at + across * (i - 0.5) * 0.18 + Vector3.UP * 0.1, OD, Vector3(0, yaw + rng.randf_range(-0.07, 0.07), 0))
	else:
		_cable_coil(k, p, at, minf(minf(room.x, room.y) * 0.45, 0.3), rng)


## Whether `p` rides the turret (roof_kit's tarp goes only there).
static func _on_turret(k: VehicleModels, p: Node3D) -> bool:
	var n := p
	while n != null and n != k.root:
		if n == k.turret:
			return true
		n = n.get_parent() as Node3D
	return false


## A steel tow cable coiled flat on a deck as a crew lays it down to keep it
## from kinking: three turns of 32 mm wire rope spiralling in from `radius`,
## each turn laid tight inside the last, so the coil reads from the battle
## camera as one thick dark band of cable (a turn and three quarters with a
## hand's width between them read as a thin wire hoop). Tow cable lives in
## grease and road dirt: dull near-black, never bright wire. The swaged
## ferrule of its eye lies at the outer end. `rng` turns the coil.
static func _cable_coil(k: VehicleModels, p: Node3D, at: Vector3, radius: float, rng: RandomNumberGenerator) -> void:
	var wire := 0.016
	var start := rng.randf_range(0.0, TAU)
	var turns := 3.0
	# (each turn a wire's width and a little inside the last; a small coil
	# keeps an open eye in its middle, as wire rope won't bend tighter)
	var step := minf(wire * 2.1, radius * 0.55 / turns)
	var route: Array = []
	for i in 37:
		var f := float(i) / 36.0
		var a := start + f * turns * TAU
		var rr := radius - f * turns * step
		route.append(at + Vector3(cos(a) * rr, wire * 0.92, sin(a) * rr))
	VehicleFrames.path(k, p, route, wire, "gunmetal_w", Color(0.11, 0.11, 0.1), 5, false)
	var a0 := start
	var tangent := Vector3(-sin(a0), 0, cos(a0))
	var end: Vector3 = route[0]
	# (the ferrule as greasy as the rope: a bright one glinted as a spark)
	VehicleFrames.tube(k, p, end - tangent * 0.07, end, wire * 1.4, "gunmetal_w", Color(0.13, 0.13, 0.12), 6, false)


## The lower side plates of a wheeled carrier, with an arch cut over every
## wheel. On a BTR, an AMV or a Rooikat the hull's sides come down between
## the wheels nearly to the axles and each wheel turns in its own well, the
## plate's edge following the tyre round a hand's breadth clear of it; left
## out, the tyres hang below a flat-bottomed side like a toy's. One plate a
## side from `z0` to `z1`, `y0` to `y1` high (its top tucked into the hull
## over it), `x_in` to `x_out` from the centre line, arches of radius `r` about
## each of `axles` at `axle_y`, each well lined dark from the plate in to
## `liner_in` (inside the tyre's inner wall). Each arch is cut in six
## chords, as an armoured hull's arch is flame-cut and folded from flat plate:
## four read as a polygon round a round tyre from the battle camera, the
## plate's edge standing 5 cm in from the tyre's path mid-chord. (The plate
## is one outline now, VehicleWheelArches._plate, so each chord costs two
## edges, not a strip: six cost less than four did.) `chords` cuts it in
## fewer on a hull whose thin plate shows little of its arch. `liner_in` zero
## leaves the lining out, where the hull already has its own dark well over
## the tyres. A wreck stays as it was.
static func wheel_wells(k: VehicleModels, p: Node3D, key: String, x_in: float, x_out: float, y0: float, y1: float, z0: float, z1: float, axles: Array, axle_y: float, r: float, liner_in: float, mat: String, col: Variant = null, chords := 6) -> void:
	if k.wreck:
		return
	var arches := []
	for z: float in axles:
		arches.append([z, axle_y, r])
	var low := asin(clampf((y0 - axle_y) / r, -1.0, 1.0))
	for s: float in [-1.0, 1.0]:
		var xa := s * x_in
		var xb := s * x_out
		VehicleWheelArches._xbody(k, p, "%s_%d" % [key, int(s)], [z0, y0, z1, y0, z1, y1, z0, y1], minf(xa, xb), maxf(xa, xb), 0.015, arches, mat, col, chords, [], 0.0, 0.0)
		if liner_in <= 0.0:
			continue
		# (the lining stops just inside the plate's face, and only where the
		# plate is: an end wheel's arch runs off the plate's end, where its
		# lining would hang in the air like a mudguard)
		var xl := s * (x_out - 0.004)
		var xi := s * liner_in
		for z: float in axles:
			var a0 := maxf(low, acos(clampf((z1 - z) / r, -1.0, 1.0)))
			var a1 := minf(PI - low, acos(clampf((z0 - z) / r, -1.0, 1.0)))
			if a1 > a0 + 0.1:
				# (in as many segments as the plate's arch has chords, so it
				# shows round behind it, not as a polygon of its own)
				VehicleWheelArches.liner(k, p, z, axle_y, r, minf(xi, xl), maxf(xi, xl), a0, a1, chords)


# --- weapons -------------------------------------------------------------------------

## An M2 .50 cal along -Z, its receiver's centre 10 cm behind pos: the shared
## heavy gun with the spade grips of a pintle mount and, with `can`, the ammo
## can on the left. Returns the muzzle.
static func _m2(k: VehicleModels, p: Node3D, pos: Vector3, can := true) -> Vector3:
	return VehicleWeapons.hmg(k, p, pos + Vector3(0, 0, 0.1), pos + Vector3(0, 0, -1.47), 1.0, -1.0 if can else 0.0, true, "gunmetal_w", OD)


## An M240 / PKT-sized machine gun along -Z, receiver at pos: the shared
## general-purpose gun with its butt and, with `can`, the ammo can on the
## left. Returns the muzzle.
static func _mmg(k: VehicleModels, p: Node3D, pos: Vector3, can := true) -> Vector3:
	return VehicleWeapons.mmg(k, p, pos, pos + Vector3(0, 0, -0.93), 1.0, -1.0 if can else 0.0, true, "gunmetal_w", OD)


# --- tank: M1A2 SEP Abrams ---------------------------------------------------------
# --- old_tank: T-55A --------------------------------------------------------------
# --- technical / aa_tech: Toyota Hilux double cab ----------------------------------
# --- humvee: M1151 HMMWV --------------------------------------------------------------
# --- btr / apc: BTR-80 ----------------------------------------------------------------
# --- ifv: M2A3 Bradley -----------------------------------------------------------------
# --- helicopters: AH-64D and UH-60 ----------------------------------------------------
# --- truck: the fallback convoy truck ---------------------------------------------


# --- parts shared by several vehicles' builders ----------------------------------------

const RUST := Color(0.33, 0.19, 0.11)


const RUST_D := Color(0.24, 0.14, 0.09)


## A rounded plan outline at height y: n points round (0, 0), hw half wide,
## reaching ef forward and er back (each half an ellipse, p > 2 squarer).
static func _round_ring(hw: float, ef: float, er: float, y: float, n := 24, p := 2.0) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		var a := TAU * (i + 0.5) / n
		var c := cos(a)
		var s := sin(a)
		var x := signf(c) * pow(absf(c), 2.0 / p) * hw
		var zz := signf(s) * pow(absf(s), 2.0 / p)
		r.append(Vector3(x, y, zz * (er if zz > 0.0 else ef)))
	return r


## A DShK 12.7 mm along -Z, its receiver's centre at pos: the receiver and
## feed cover, the spade grips, the finned barrel, the gas cylinder under it,
## the big flat muzzle brake, the 50-round box on the left. Returns the muzzle.
static func _dshk(k: VehicleModels, p: Node3D, pos: Vector3) -> Vector3:
	# (on a pivot of its own at the receiver: the gun a mount can lay)
	var g := k._pivot(p, pos)
	VehicleMounts.receiver(k, g, Vector3(0.13, 0.15, 0.56), Vector3(0, 0, 0.1), VehicleWeapons.STEEL)
	_bx(k, g, Vector3(0.14, 0.05, 0.26), Vector3(0, 0.09, 0.0), VehicleWeapons.STEEL)
	_bx(k, g, Vector3(0.14, 0.15, 0.03), Vector3(0, 0.0, 0.39), VehicleWeapons.STEEL)
	# the wooden spade grips, swelling to the palm and rounded off on top
	for sx: float in [-0.08, 0.08]:
		k._cyl(g, 0.019, 0.023, 0.13, Vector3(sx, 0.055, 0.47), Vector3.ZERO, "wood_dark", null, 8, false)
		k._add(g, Res.sphere(0.019, 8), "wood_dark", null, Vector3(sx, 0.12, 0.47), Vector3.ZERO, Vector3(1.0, 0.7, 1.0), false)
	k._cyl(g, 0.028, 0.028, 1.06, Vector3(0, 0, -0.71), X90, VehicleWeapons.STEEL, null, 8)
	for i in 8:
		k._cyl(g, 0.052, 0.052, 0.016, Vector3(0, 0, -0.24 - i * 0.05), X90, VehicleWeapons.STEEL, null, 10, false)
	k._cyl(g, 0.016, 0.016, 0.6, Vector3(0, -0.06, -0.48), X90, VehicleWeapons.STEEL, null, 6, false)
	_bx(k, g, Vector3(0.025, 0.07, 0.1), Vector3(0, 0.06, -0.62), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
	_bx(k, g, Vector3(0.02, 0.06, 0.02), Vector3(0, 0.06, -1.12), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
	# the anti-aircraft ring sight on its stalk over the gas block, spokes
	# crossed in its middle: the gunner leads an aircraft round the ring
	_tube(k, g, Vector3(0, 0.09, -0.62), Vector3(0, 0.125, -0.62), 0.006, VehicleWeapons.STEEL, null, 6, false)
	k._add(g, Res.torus(0.085, 0.093), VehicleWeapons.STEEL, null, Vector3(0, 0.215, -0.62), X90, Vector3.ONE, false)
	for a: float in [PI / 4.0, -PI / 4.0]:
		_bx(k, g, Vector3(0.178, 0.005, 0.005), Vector3(0, 0.215, -0.62), VehicleWeapons.STEEL, null, Vector3(0, 0, a), false)
	k._cyl(g, 0.042, 0.042, 0.13, Vector3(0, 0, -1.29), X90, VehicleWeapons.STEEL, null, 10)
	_bx(k, g, Vector3(0.12, 0.016, 0.1), Vector3(0, 0, -1.29), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
	# the 50-round box on its bracket on the left, the belt rising out of it
	# into the feed; the rear sight's leaf on the cover, the charging handle
	# on the right, the butterfly trigger between the grips
	VehicleFittings.ammo_can(k, g, Vector3(-0.15, -0.07, 0.04), OD, Vector3.ZERO, Vector3(0.1, 0.17, 0.24), true)
	VehicleWeapons._belt(k, g, Vector3(-0.15, -0.07, 0.04), Vector3(0.1, 0.17, 0.24), Vector3(-0.068, 0.06, 0.01), 0.011, 0.147)
	_bx(k, g, Vector3(0.05, 0.05, 0.012), Vector3(0, 0.14, 0.11), VehicleWeapons.STEEL, null, Vector3(-0.2, 0, 0), false)
	_tube(k, g, Vector3(0.065, -0.02, 0.16), Vector3(0.11, -0.02, 0.16), 0.008, "steel", null, 6, false)
	k._cyl(g, 0.015, 0.015, 0.03, Vector3(0.115, -0.02, 0.16), Z90, "metal_dark", null, 6, false)
	_bx(k, g, Vector3(0.07, 0.025, 0.02), Vector3(0, 0.06, 0.43), VehicleWeapons.STEEL, null, Vector3.ZERO, false)
	k.gun_assembly(g, Vector3(0, 0, -1.36), [Vector3(0.08, 0.06, 0.47), Vector3(-0.08, 0.06, 0.47)])
	return pos + Vector3(0, 0, -1.36)


## A sawn log's end grain, pale against its bark.
const END_GRAIN := Color(0.6, 0.48, 0.33)


## An unditching beam's fittings, the log lying along x at `center`, `half`
## its half length, `r0` / `r1` its radius at the -x / +x end: the steel
## bands that clamp it to its brackets at `bands` (x), and its sawn ends in
## pale end grain (a smooth brown cylinder alone read as a pipe). A wreck's
## log stays bare.
static func _beam_fittings(k: VehicleModels, p: Node3D, center: Vector3, half: float, r0: float, r1: float, bands: Array) -> void:
	if k.wreck:
		return
	for x: float in bands:
		var r := lerpf(r0, r1, (x + half) / (half * 2.0)) + 0.008
		k._cyl(p, r, r, 0.045, center + Vector3(x, 0, 0), Z90, "gunmetal_w", null, 10, false)
	for e: float in [-1.0, 1.0]:
		var r := (r0 if e < 0.0 else r1) * 0.86
		k._cyl(p, r, r, 0.01, center + Vector3(e * (half + 0.002), 0, 0), Z90, "wood", END_GRAIN, 10, false)


static var _annuli := {}


## A flat ring round Y (a washer), `inner` to `outer` in radius and `height`
## up from the origin: open in the middle, its faces flat and edges sharp.
static func _annulus(inner: float, outer: float, height: float, sides := 32) -> ArrayMesh:
	var key := Vector4(inner, outer, height, sides)
	if _annuli.has(key):
		return _annuli[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# each face a strip of its own (underside, outer wall, top, inner wall),
	# its section points (height, radius) round in order
	var faces := [[Vector2(0, inner), Vector2(0, outer)], [Vector2(0, outer), Vector2(height, outer)], [Vector2(height, outer), Vector2(height, inner)], [Vector2(height, inner), Vector2(0, inner)]]
	var base := 0
	for f: Array in faces:
		for q: Vector2 in f:
			for j in sides:
				var a := TAU * j / sides
				st.set_uv(Vector2(a * q.y, q.x))
				st.add_vertex(Vector3(q.y * cos(a), q.x, q.y * sin(a)))
		for j in sides:
			var a := base + j
			var b := base + (j + 1) % sides
			var c := base + sides + j
			var d := base + sides + (j + 1) % sides
			for index: int in [a, b, c, b, d, c]:
				st.add_index(index)
		base += sides * 2
	st.generate_normals()
	var mesh := MeshArrays.commit(st)
	_annuli[key] = mesh
	return mesh


## One face of a gunner's turret shield, in the turret's space: the steel
## plate `width` wide from `y0` up to `y1`, standing `apothem` out from the
## turret's axis at `yaw` (its outside away from the axis), with `holes` cut
## through it (Rect2s in its x and y). A hole whose `glass` is true holds a
## thick block of ballistic glass in a bolted frame; the others stay open (a
## gun's slot). The top edge rolled; wrecks lose the glass. `col` tints the
## steel (a painted shield).
static func _shield_face(k: VehicleModels, t: Node3D, yaw: float, apothem: float, width: float, y0: float, y1: float, holes: Array, glass: Array, mat: String, thick := 0.035, col: Variant = null) -> void:
	var p := k._pivot(t, Basis(Vector3.UP, yaw) * Vector3(0, 0, -apothem))
	p.rotation.y = yaw
	# the plate in columns between the holes' edges, each column's solid runs
	# one piece of steel
	var xs: Array[float] = [-width * 0.5, width * 0.5]
	var ys: Array[float] = [y0, y1]
	for h: Rect2 in holes:
		xs.append_array([h.position.x, h.end.x])
		ys.append_array([h.position.y, h.end.y])
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		var xa := xs[i]
		var xb := xs[i + 1]
		if xb - xa < 0.002:
			continue
		var start := INF
		for j in ys.size() - 1:
			var ya := ys[j]
			var yb := ys[j + 1]
			if yb - ya < 0.002:
				continue
			var mid := Vector2((xa + xb) * 0.5, (ya + yb) * 0.5)
			var open := false
			for h: Rect2 in holes:
				open = open or h.has_point(mid)
			if not open and start == INF:
				start = ya
			elif open and start != INF:
				k._box(p, Vector3(xb - xa, ya - start, thick), Vector3((xa + xb) * 0.5, (start + ya) * 0.5, 0), mat, col)
				start = INF
		if start != INF:
			k._box(p, Vector3(xb - xa, y1 - start, thick), Vector3((xa + xb) * 0.5, (start + y1) * 0.5, 0), mat, col)
	var out := -thick * 0.5 - 0.006
	for n in holes.size():
		var h: Rect2 = holes[n]
		var c := h.get_center()
		if not bool(glass[n]):
			continue
		# The ballistic block is bigger than the hole and clamped to the
		# plate's inside, so from outside it sits deep in the opening, behind
		# the plate's cut edge and the frame; inside, a retaining frame holds
		# it round its face.
		var block := 0.055
		var back := thick * 0.5 + block * 0.5
		if not k.burnt:
			k._box(p, Vector3(h.size.x + 0.04, h.size.y + 0.04, block), Vector3(c.x, c.y, back), "glass" if k.wreck else "armor_glass", (null as Variant) if k.wreck else ARMOR_GLASS, Vector3.ZERO, false)
		var inner := thick * 0.5 + block + 0.004
		for y: float in [h.position.y - 0.006, h.end.y + 0.006]:
			k._box(p, Vector3(h.size.x + 0.052, 0.026, 0.008), Vector3(c.x, y, inner), mat, col, Vector3.ZERO, false)
		for x: float in [h.position.x - 0.006, h.end.x + 0.006]:
			k._box(p, Vector3(0.026, h.size.y - 0.014, 0.008), Vector3(x, c.y, inner), mat, col, Vector3.ZERO, false)
		# the frame round it on the outside, a bolt at each corner
		var f := 0.024
		for y: float in [h.position.y - f * 0.5, h.end.y + f * 0.5]:
			k._box(p, Vector3(h.size.x + f * 2.0, f, 0.012), Vector3(c.x, y, out), mat, col, Vector3.ZERO, false)
		for x: float in [h.position.x - f * 0.5, h.end.x + f * 0.5]:
			k._box(p, Vector3(f, h.size.y, 0.012), Vector3(x, c.y, out), mat, col, Vector3.ZERO, false)
			for y: float in [h.position.y - f * 0.5, h.end.y + f * 0.5]:
				VehicleBody.fastener(k, p, Vector3(x, y, out - 0.006), Vector3.FORWARD, 0.007)
	VehicleFrames.tube(k, p, Vector3(-width * 0.5 + 0.01, y1, 0), Vector3(width * 0.5 - 0.01, y1, 0), thick * 0.55, mat, col, 6, false)
	# the bolts along its foot, through the angle it stands on
	for i in 5:
		VehicleBody.fastener(k, p, Vector3(lerpf(-width * 0.4, width * 0.4, i / 4.0), y0 + 0.04, -thick * 0.5 - 0.001), Vector3.FORWARD, 0.008)
	k._fold(p)


## Mirrors plan outline pairs (x, z) to the other side, keeping the winding.
static func _mirror(pairs: Array) -> Array:
	var o := []
	for i in range(pairs.size() - 2, -1, -2):
		o.append(-float(pairs[i]))
		o.append(pairs[i + 1])
	return o
