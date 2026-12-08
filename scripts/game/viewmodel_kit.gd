class_name ViewmodelKit
extends RefCounted
## The commander's rifle and hands as his own eyes see them, a forearm's length
## away. A soldier's rifle seen across a field (`SoldierModel.m4` / `akm`) is a
## dozen blocks, and right for that; this close the eye wants what is really
## there: the rails' ribs, the ejection port and the forward assist, the
## charging handle, the ACOG's bell and its glass, a magazine that comes out,
## and gloved hands round the grip and the handguard, fingers and all.
##
## Gun space as `SoldierModel.m4`'s: forward -z, the bore 2 cm above the
## receiver's centreline, the grip near the origin, so the poses that hold it
## (`CommanderHands`) hold either.

static var _mats := {}


## A material for a part this close: anodised aluminium and blued steel have a
## sheen, polymer and cloth none.
static func mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(false), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.5
	_mats[key] = m
	return m


static func _b(g: Node3D, size: Vector3, m: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return Res.mi(g, Res.box(size), m, at, rot, false)


## A round part lying along the bore (z), `r_front` at its muzzle end.
static func _z(g: Node3D, r_front: float, r_back: float, length: float, m: Material, at: Vector3, segs := 14) -> MeshInstance3D:
	# (a cylinder stands along y, its top up: laid down nose first, top forward)
	return Res.mi(g, Res.cyl(r_front, r_back, length, segs), m, at, Vector3(-PI / 2, 0.0, 0.0), false)


## A round part standing across the gun (x).
static func _x(g: Node3D, r: float, length: float, m: Material, at: Vector3, segs := 12) -> MeshInstance3D:
	return Res.mi(g, Res.cyl(r, r, length, segs), m, at, Vector3(0.0, 0.0, PI / 2), false)


## A Picatinny rail `length` long centred at `at`, turned `roll` round the
## bore: a flat strip and its cross ribs, a centimetre apart.
static func _rail(g: Node3D, m: Material, at: Vector3, length: float, roll := 0.0) -> void:
	var r := Node3D.new()
	r.position = at
	r.rotation.z = roll
	g.add_child(r)
	_b(r, Vector3(0.016, 0.004, length), m, Vector3.ZERO)
	var n := int(length / 0.01)
	for i in n:
		var z := -length * 0.5 + (float(i) + 0.5) * length / float(n)
		_b(r, Vector3(0.022, 0.0045, 0.0052), m, Vector3(0.0, 0.0035, z))


## An M4A1 with an ACOG, as `SoldierModel.m4` lays it out. Returns its magazine,
## a node of its own seated in the well, for the hand that changes it.
static func m4(g: Node3D) -> Node3D:
	var upper := mat(Color(0.115, 0.115, 0.11), 0.5, 0.35)
	var lower := mat(Color(0.105, 0.105, 0.1), 0.55, 0.3)
	var poly := mat(Color(0.075, 0.075, 0.072), 0.82)
	var steel := mat(Color(0.06, 0.06, 0.065), 0.35, 0.75)
	var rail := mat(Color(0.09, 0.09, 0.088), 0.45, 0.45)
	var rubber := mat(Color(0.04, 0.04, 0.04), 0.95)
	var glass := mat(Color(0.03, 0.06, 0.09), 0.04, 0.6)
	# the upper: the receiver, its ejection port's cover on the right, the
	# brass deflector behind it and the forward assist's knob
	_b(g, Vector3(0.034, 0.048, 0.2), upper, Vector3(0.0, 0.042, -0.04))
	_b(g, Vector3(0.003, 0.02, 0.07), steel, Vector3(0.0175, 0.038, -0.035))
	_b(g, Vector3(0.012, 0.022, 0.02), upper, Vector3(0.018, 0.05, 0.018))
	_z(g, 0.0075, 0.0075, 0.035, upper, Vector3(0.019, 0.055, 0.048), 10).rotation.y = 0.25
	_rail(g, rail, Vector3(0.0, 0.068, -0.04), 0.2)
	# the charging handle at its back, the latch to the left
	_b(g, Vector3(0.022, 0.008, 0.03), poly, Vector3(0.0, 0.069, 0.075))
	_b(g, Vector3(0.04, 0.007, 0.012), poly, Vector3(0.0, 0.069, 0.088))
	_b(g, Vector3(0.012, 0.006, 0.01), poly, Vector3(-0.024, 0.069, 0.088))
	# the lower: receiver, the magwell with its flared lip, the trigger guard
	# and the trigger, the selector and bolt catch left, the release right
	_b(g, Vector3(0.03, 0.04, 0.165), lower, Vector3(0.0, 0.0, -0.02))
	_b(g, Vector3(0.034, 0.055, 0.074), lower, Vector3(0.0, -0.045, -0.075))
	_b(g, Vector3(0.038, 0.009, 0.08), lower, Vector3(0.0, -0.07, -0.075))
	_b(g, Vector3(0.012, 0.005, 0.072), lower, Vector3(0.0, -0.07, -0.002))
	_b(g, Vector3(0.012, 0.032, 0.006), lower, Vector3(0.0, -0.056, -0.036))
	_b(g, Vector3(0.0045, 0.024, 0.005), steel, Vector3(0.0, -0.05, -0.01), Vector3(0.35, 0.0, 0.0))
	_x(g, 0.007, 0.005, lower, Vector3(-0.0175, 0.006, 0.032))
	_b(g, Vector3(0.003, 0.0055, 0.024), steel, Vector3(-0.0205, 0.006, 0.026), Vector3(-0.3, 0.0, 0.0))
	_b(g, Vector3(0.004, 0.02, 0.012), lower, Vector3(-0.017, -0.012, -0.043))
	_x(g, 0.005, 0.007, steel, Vector3(0.017, -0.01, -0.03))
	# the pistol grip, with its finger swell
	_b(g, Vector3(0.03, 0.1, 0.042), poly, Vector3(0.0, -0.092, 0.052), Vector3(-0.35, 0.0, 0.0))
	_b(g, Vector3(0.031, 0.016, 0.012), poly, Vector3(0.0, -0.075, 0.028), Vector3(-0.35, 0.0, 0.0))
	# the handguard: a rail system round the barrel, its nut at the back
	var hz := -0.26
	var hg := 0.22
	_b(g, Vector3(0.046, 0.054, hg), poly, Vector3(0.0, 0.03, hz))
	_z(g, 0.03, 0.03, 0.014, upper, Vector3(0.0, 0.03, -0.144), 16)
	_rail(g, rail, Vector3(0.0, 0.06, hz), hg)
	_rail(g, rail, Vector3(0.0, 0.0, hz), hg, PI)
	for side: float in [-1.0, 1.0]:
		_rail(g, rail, Vector3(side * 0.026, 0.03, hz), hg * 0.85, -side * PI / 2)
	# the gas block and the A-frame front sight over it, its post between ears
	var fz := -0.4
	_b(g, Vector3(0.026, 0.026, 0.03), steel, Vector3(0.0, 0.022, fz))
	for side: float in [-1.0, 1.0]:
		_b(g, Vector3(0.006, 0.05, 0.02), steel, Vector3(side * 0.008, 0.055, fz), Vector3(0.0, 0.0, side * 0.3))
	_b(g, Vector3(0.022, 0.006, 0.02), steel, Vector3(0.0, 0.082, fz))
	_b(g, Vector3(0.003, 0.014, 0.003), steel, Vector3(0.0, 0.088, fz))
	_b(g, Vector3(0.008, 0.012, 0.01), steel, Vector3(0.0, 0.006, fz + 0.002))
	# the barrel, and the birdcage at its end with its slots
	_z(g, 0.0085, 0.0095, 0.13, steel, Vector3(0.0, 0.02, -0.435), 12)
	_z(g, 0.0115, 0.0115, 0.04, steel, Vector3(0.0, 0.02, -0.505), 12)
	for i in 6:
		var a := TAU * (float(i) + 0.5) / 6.0
		if sin(a) > -0.6:  # (closed underneath, so it kicks up no dust)
			_b(g, Vector3(0.003, 0.003, 0.022), rubber, Vector3(cos(a) * 0.0112, 0.02 + sin(a) * 0.0112, -0.507), Vector3(0.0, 0.0, a))
	# the buffer tube and the stock on it, its cheek rest, its butt pad
	_z(g, 0.015, 0.015, 0.17, upper, Vector3(0.0, 0.034, 0.16), 12)
	_b(g, Vector3(0.04, 0.062, 0.12), poly, Vector3(0.0, 0.01, 0.245), Vector3(0.06, 0.0, 0.0))
	_b(g, Vector3(0.044, 0.02, 0.09), poly, Vector3(0.0, 0.048, 0.25))
	_b(g, Vector3(0.042, 0.1, 0.02), rubber, Vector3(0.0, -0.002, 0.31))
	# the ACOG on its mount: the body, the objective's bell and the eyepiece,
	# their glass, the turrets and the fibre optic along its back
	var sy := 0.115
	_b(g, Vector3(0.03, 0.03, 0.06), upper, Vector3(0.0, 0.086, -0.035))
	_x(g, 0.006, 0.012, poly, Vector3(0.022, 0.08, -0.035))
	_z(g, 0.02, 0.02, 0.085, upper, Vector3(0.0, sy, -0.04), 18)
	_z(g, 0.027, 0.02, 0.035, upper, Vector3(0.0, sy, -0.1), 18)
	_z(g, 0.0275, 0.0275, 0.012, upper, Vector3(0.0, sy, -0.122), 18)
	_z(g, 0.024, 0.024, 0.002, glass, Vector3(0.0, sy, -0.128), 18)
	_z(g, 0.019, 0.018, 0.035, upper, Vector3(0.0, sy, 0.018), 18)
	_z(g, 0.0205, 0.0205, 0.01, rubber, Vector3(0.0, sy, 0.04), 18)
	_z(g, 0.016, 0.016, 0.002, glass, Vector3(0.0, sy, 0.045), 16)
	Res.mi(g, Res.cyl(0.009, 0.009, 0.012, 12), upper, Vector3(0.0, sy + 0.024, -0.05), Vector3.ZERO, false)
	_x(g, 0.009, 0.012, upper, Vector3(0.024, sy, -0.05))
	_b(g, Vector3(0.01, 0.006, 0.045), mat(Color(0.12, 0.2, 0.1), 0.4), Vector3(0.0, sy + 0.022, -0.005))
	# the magazine: a curved STANAG, its ribs and its floorplate
	var mag := Node3D.new()
	mag.name = "Magazine"
	mag.position = Vector3(0.0, -0.045, -0.075)
	g.add_child(mag)
	var mm := mat(Color(0.12, 0.12, 0.11), 0.6, 0.25)
	_b(mag, Vector3(0.023, 0.075, 0.062), mm, Vector3(0.0, -0.03, 0.0), Vector3(0.08, 0.0, 0.0))
	_b(mag, Vector3(0.023, 0.07, 0.06), mm, Vector3(0.0, -0.095, -0.01), Vector3(0.24, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		_b(mag, Vector3(0.003, 0.1, 0.008), mm, Vector3(side * 0.012, -0.075, -0.004), Vector3(0.18, 0.0, 0.0))
	_b(mag, Vector3(0.029, 0.012, 0.068), poly, Vector3(0.0, -0.133, -0.022), Vector3(0.28, 0.0, 0.0))
	return mag


## The detail an AKM wants this close, on `SoldierModel.akm`'s blocks: the
## dust cover's ribs, the big selector on the right and the charging handle,
## the handguard's grooves, the magazine's ribs. Takes the model's magazine
## blocks into a node of their own and returns it.
static func akm(g: Node3D, dark: Color) -> Node3D:
	var steel := mat(dark, 0.4, 0.6)
	var wood := mat(Color(0.34, 0.2, 0.1), 0.55)
	for i in 6:
		_b(g, Vector3(0.044, 0.003, 0.006), steel, Vector3(0.0, 0.057, 0.05 - float(i) * 0.03))
	_b(g, Vector3(0.004, 0.03, 0.09), steel, Vector3(0.022, 0.012, 0.0), Vector3(-0.1, 0.0, 0.0))
	_b(g, Vector3(0.006, 0.01, 0.015), steel, Vector3(0.024, 0.03, -0.09))
	_x(g, 0.006, 0.02, steel, Vector3(0.034, 0.03, -0.095))
	for side: float in [-1.0, 1.0]:
		_b(g, Vector3(0.002, 0.006, 0.15), mat(Color(0.2, 0.12, 0.06), 0.7), Vector3(side * 0.0235, -0.005, -0.25))
	_b(g, Vector3(0.002, 0.03, 0.17), wood, Vector3(0.0, -0.03, -0.25))
	var mag := Node3D.new()
	mag.name = "Magazine"
	mag.position = Vector3(0.0, -0.04, -0.09)
	g.add_child(mag)
	for m: Node in g.get_children():
		var mi := m as MeshInstance3D
		if mi != null and mi.position.y < -0.07 and mi.position.z < -0.07 and mi.position.z > -0.2:
			# (built outside the tree: moved across by hand, not keeping its global place)
			mi.reparent(mag, false)
			mi.position -= mag.position
	for side: float in [-1.0, 1.0]:
		_b(mag, Vector3(0.003, 0.012, 0.05), steel, Vector3(side * 0.0155, -0.06, -0.025), Vector3(0.3, 0.0, 0.0))
		_b(mag, Vector3(0.003, 0.012, 0.05), steel, Vector3(side * 0.0155, -0.12, -0.055), Vector3(0.55, 0.0, 0.0))
	return mag


## A gloved hand closed round something round along its own y: `r` the
## thing's half thickness. `side` -1 for the right hand, 1 for the left: the
## palm on the -x side of the thing for the left, +x for the right, the
## fingers round it by its -z side and the thumb by +z. `trigger`: the first
## finger reaches forward along the trigger guard instead. The wrist is at
## `wrist(side, r)`. `bare`: no gloves, his skin (and no padding over the
## knuckles).
static func hand(side: float, r: float, glove: Color, pads: Color, trigger := false, bare := false) -> Node3D:
	var h := Node3D.new()
	var gm := mat(glove, 0.92) if not bare else mat(glove, 0.6)
	var pm := mat(pads, 0.8)
	var px := -side * (r + 0.013)
	# the palm and the back of the hand
	var palm := BodyMesh.loft([
		BodyMesh.ring(-0.046, 0.011, 0.04, 0.036, 3.2, px, 0.034),
		BodyMesh.ring(-0.03, 0.013, 0.045, 0.042, 3.2, px, 0.034),
		BodyMesh.ring(0.028, 0.014, 0.045, 0.044, 3.2, px, 0.034),
		BodyMesh.ring(0.044, 0.012, 0.04, 0.04, 3.2, px, 0.034)], 12)
	Res.mi(h, palm, gm, Vector3.ZERO, Vector3.ZERO, false)
	# the padding over the knuckles
	if not bare:
		_b(h, Vector3(0.008, 0.078, 0.024), pm, Vector3(px - side * 0.013, 0.0, 0.002))
	# the fingers: first at the top, little at the bottom, each round the
	# thing joint by joint
	var ys: Array[float] = [0.03, 0.01, -0.01, -0.03]
	var ls: Array[float] = [1.0, 1.08, 1.0, 0.8]
	var rs: Array[float] = [0.0092, 0.0095, 0.009, 0.0078]
	for f in 4:
		var rr := r + rs[f]
		var phi := 0.2
		var prev := Vector3(-side * rr * cos(phi), ys[f], -rr * sin(phi) - 0.004)
		var bone_l: Array[float] = [0.044, 0.027, 0.022]
		for k in 3:
			var l := bone_l[k] * ls[f]
			var bend := l / rr
			if trigger and f == 0:
				bend *= [0.55, 0.35, 0.6][k]
			phi += bend
			var nxt := Vector3(-side * rr * cos(phi), ys[f] - float(k) * 0.002, -rr * sin(phi))
			if trigger and f == 0:
				nxt.y = ys[f] - 0.006 - float(k) * 0.006
			_bone(h, prev, nxt, rs[f] - float(k) * 0.0007, gm)
			prev = nxt
	# the thumb, round the other way and over the top
	var tb := Vector3(px * 0.92, 0.036, 0.05)
	var t1 := Vector3(-side * (r + 0.009) * cos(-0.9), 0.044, -(r + 0.009) * sin(-0.9))
	var t2 := Vector3(-side * (r + 0.008) * cos(-1.7), 0.046, -(r + 0.008) * sin(-1.7))
	_bone(h, tb, t1, 0.0115, gm)
	_bone(h, t1, t2, 0.0098, gm)
	return h


## Where a hand made by `hand` meets its forearm.
static func wrist(side: float, r: float) -> Vector3:
	return Vector3(-side * (r + 0.011), -0.004, 0.08)


## A finger's bone from `a` to `b`, `rad` round.
static func _bone(h: Node3D, a: Vector3, b: Vector3, rad: float, m: Material) -> void:
	var mi := Res.mi(h, Res.capsule(rad, a.distance_to(b) + rad * 2.0, 8), m, (a + b) * 0.5, Vector3.ZERO, false)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))


## A forearm from the wrist (the origin) up its own y and on past the elbow,
## off the glass: the glove's gauntlet, then the sleeve in his uniform's
## cloth (`kind`, a `Mats` kind, `sleeve` its colour), bunched where it meets
## the glove and creased where the elbow bends. The arm under it is an arm's
## shape, not a pipe: narrow and flat at the wrist, swelling with the muscle
## below the elbow. `bare`: no glove, his skin (`glove` its colour).
## `rolled`: the sleeve rolled up above the elbow, the forearm bare to it.
static func forearm(sleeve: Color, kind: String, glove: Color, bare := false, rolled := false) -> Node3D:
	var a := Node3D.new()
	if not bare:
		# the glove's gauntlet, and the strap round it
		var gm := mat(glove, 0.9)
		Res.mi(a, BodyMesh.loft([
			BodyMesh.ring(-0.01, 0.027, 0.024, 0.024, 2.3),
			BodyMesh.ring(0.03, 0.031, 0.027, 0.027, 2.3),
			BodyMesh.ring(0.058, 0.033, 0.029, 0.029, 2.3)], 14), gm, Vector3.ZERO, Vector3.ZERO, false)
		Res.mi(a, BodyMesh.loft([BodyMesh.ring(0.018, 0.0325, 0.0285, 0.0285, 2.6), BodyMesh.ring(0.036, 0.0335, 0.0295, 0.0295, 2.6)], 14),
			mat(glove.darkened(0.3), 0.8), Vector3.ZERO, Vector3.ZERO, false)
	# the arm itself every 3.5 cm from just below the wrist, past the elbow
	# (0.27) and on up: half widths across, and front to back
	var arm_w: Array[float] = [0.026, 0.028, 0.031, 0.035, 0.039, 0.042, 0.043, 0.041, 0.042, 0.045, 0.047, 0.048]
	var arm_d: Array[float] = [0.02, 0.022, 0.025, 0.029, 0.033, 0.035, 0.036, 0.037, 0.039, 0.041, 0.043, 0.044]
	var skin_to := 0.0  # his bare arm up to here
	if rolled:
		skin_to = 0.3
	elif bare:
		skin_to = 0.03  # (his wrist, between his hand and his cuff)
	if skin_to > 0.0:
		var sr := []
		for i in arm_w.size():
			var y := -0.02 + float(i) * 0.035
			sr.append(BodyMesh.ring(y, arm_w[i], arm_d[i], arm_d[i], 2.0))
			if y > skin_to + 0.03:
				break
		var skin := Res.mi(a, BodyMesh.loft(sr, 16), mat(glove, 0.6), Vector3.ZERO, Vector3.ZERO, false)
		var sc := glove if bare else Color(0.72, 0.53, 0.4)
		Mats.apply(skin, "skin", Mats.tint_for("skin", sc))
	# the sleeve over it: standing off the arm, bunched in soft rolls at the
	# cuff, creased across the inside of the elbow, and each ring a touch off
	# centre, the way cloth hangs
	var rings := []
	var y0 := maxf(skin_to, 0.045)
	for i in 20:
		var y := y0 + float(i) * 0.022
		var t := clampf((y + 0.02) / 0.035, 0.0, float(arm_w.size() - 1))
		var k := int(t)
		var k1 := mini(k + 1, arm_w.size() - 1)
		var w := lerpf(arm_w[k], arm_w[k1], t - float(k))
		var d := lerpf(arm_d[k], arm_d[k1], t - float(k))
		var loose := 0.008 + 0.0018 * sin(float(i) * 2.3)
		if i < 3 and not rolled:
			loose += 0.004 * float(3 - i)  # (bunched at the cuff)
		var elbow := clampf(1.0 - absf(y - 0.27) / 0.06, 0.0, 1.0)
		loose += 0.004 * elbow * float(i & 1)
		rings.append(BodyMesh.ring(y, w + loose, d + loose * 0.9, d + loose, 2.1, 0.0012 * sin(float(i) * 1.7), 0.001 * cos(float(i) * 2.1)))
	var cloth := Res.mi(a, BodyMesh.loft(rings, 18), mat(sleeve, 0.95), Vector3.ZERO, Vector3.ZERO, false)
	# (a shade under his body's: this near, the sun on it reads paler than
	# the same cloth across a field)
	Mats.apply(cloth, kind, Mats.tint_for(kind, sleeve.darkened(0.15)))
	# its hem: the cuff's edge, or the rolled band
	var t0 := clampf((y0 + 0.02) / 0.035, 0.0, float(arm_w.size() - 1))
	var grow := 0.016 if rolled else 0.021
	var hw := arm_w[int(t0)] + grow
	var hd := arm_d[int(t0)] + grow
	var band := 0.03 if rolled else 0.012
	var hem := Res.mi(a, BodyMesh.loft([BodyMesh.ring(y0 - 0.004, hw, hd, hd, 2.2), BodyMesh.ring(y0 + band, hw + 0.003, hd + 0.003, hd + 0.003, 2.2)], 18),
		mat(sleeve, 0.95), Vector3.ZERO, Vector3.ZERO, false)
	Mats.apply(hem, kind, Mats.tint_for(kind, sleeve.darkened(0.25)))
	return a


## Lays a forearm made by `forearm` from `wrist_at` toward `elbow_at`.
static func lay_arm(arm: Node3D, wrist_at: Vector3, elbow_at: Vector3) -> void:
	var y := (elbow_at - wrist_at).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	arm.transform = Transform3D(Basis(x, y, x.cross(y)), wrist_at)
