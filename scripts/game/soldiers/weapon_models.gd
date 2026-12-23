class_name WeaponModels
extends RefCounted
## Crew-served machine guns on their mounts, built to the real weapons'
## dimensions and layout:
##   m240 - M240B 7.62 mm GPMG on the M192 lightweight ground mount: polymer
##          stock, pistol grip, feed tray cover with a rail and M145 optic, gas
##          cylinder under the barrel, carrying handle, folded bipod, 100-round
##          soft pouch feeding the belt from the left.
##   m2   - M2HB .50 cal on the M3 tripod: big flat-sided receiver, spade grips
##          and butterfly trigger on the backplate, perforated barrel support,
##          heavy barrel with carrying handle and cone flash hider, M2A1 ammo
##          can on the left tray.
##   pkm  - PKM 7.62x54R on its tripod: skeleton stock and grip in laminated
##          wood, fluted barrel, slotted flash hider, 100-round box under the
##          right side.
##   dshk - DShKM 12.7 mm: finned barrel, muzzle brake, spade grips, 50-round
##          box on the left, low tripod and a welded gun shield.
## Every gun is built around its pintle at the origin: `traverse` turns it,
## `elev` raises it, and `body` is what kicks back when it fires. Forward is -z.

const GUNS := {
	"m240": {"bore": 0.07, "muzzle": 0.78, "grip_r": Vector3(0.0, -0.05, 0.21), "grip_l": Vector3(-0.015, 0.06, 0.42), "nest_h": 0.38, "trench_h": 0.3},
	"pkm": {"bore": 0.07, "muzzle": 0.76, "grip_r": Vector3(0.0, -0.05, 0.19), "grip_l": Vector3(-0.015, 0.05, 0.38), "nest_h": 0.36, "trench_h": 0.3},
	"m2": {"bore": 0.1, "muzzle": 1.42, "grip_r": Vector3(0.085, 0.08, 0.5), "grip_l": Vector3(-0.085, 0.08, 0.5), "nest_h": 0.42, "trench_h": 0.38},
	"dshk": {"bore": 0.1, "muzzle": 1.32, "grip_r": Vector3(0.085, 0.08, 0.5), "grip_l": Vector3(-0.085, 0.08, 0.5), "nest_h": 0.42, "trench_h": 0.38},
}

const OD := Color(0.42, 0.44, 0.3)  # olive drab paint (as a tint on the paint surface)
const BRASS := Color(0.72, 0.56, 0.24)


static func build(kind: String, low := false) -> Dictionary:
	var g: Dictionary = GUNS.get(kind, GUNS.m240)
	var h: float = float(g.trench_h if low else g.nest_h)
	var root := Node3D.new()
	var trav := Node3D.new()
	root.add_child(trav)
	var elev := Node3D.new()
	trav.add_child(elev)
	var body := Node3D.new()
	elev.add_child(body)
	match kind:
		"m2":
			_m3_tripod(root, h)
			_m2(body, float(g.bore))
		"dshk":
			_low_tripod(root, h, 0.95)
			_dshk(body, elev, float(g.bore))
		"pkm":
			_pk_tripod(root, h)
			_pkm(body, float(g.bore))
		_:
			_m192(root, h)
			_m240(body, float(g.bore))
	return {"root": root, "traverse": trav, "elev": elev, "body": body, "h": h,
		"grip_r": g.grip_r, "grip_l": g.grip_l, "muzzle": Vector3(0, float(g.bore), -float(g.muzzle))}


# --- parts -------------------------------------------------------------------------

static func _p(parent: Node3D, mesh: Mesh, kind: String, pos: Vector3, rot := Vector3.ZERO, tint := Color(1, 1, 1)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	Mats.apply(mi, kind, tint)
	return mi


## A tube from a to b.
static func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, kind := "gunmetal", tint := Color(1, 1, 1), segs := 6) -> void:
	var y := b - a
	var span := y.length()
	if span < 0.001:
		return
	y /= span
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var mi := _p(parent, Res.cyl(r, r, 1.0, segs), kind, Vector3.ZERO, Vector3.ZERO, tint)
	mi.transform = Transform3D(Basis(x, y * span, z), (a + b) * 0.5)


## A barrel-like cylinder along -z from z0 to z1 at height y.
static func _tube(parent: Node3D, y: float, z0: float, z1: float, r: float, kind := "gunmetal", r2 := -1.0, x := 0.0, tint := Color(1, 1, 1)) -> void:
	_p(parent, Res.cyl(r if r2 < 0.0 else r2, r, absf(z1 - z0), 10), kind, Vector3(x, y, (z0 + z1) * 0.5), Vector3(-PI / 2, 0, 0), tint)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, kind := "gunmetal", rot := Vector3.ZERO, tint := Color(1, 1, 1)) -> MeshInstance3D:
	return _p(parent, Res.box(size), kind, pos, rot, tint)


## The belt running from the ammo container up into the feed tray.
static func _belt(parent: Node3D, a: Vector3, b: Vector3) -> void:
	var n := 7
	for i in n:
		var t := (float(i) + 0.5) / n
		var p := a.lerp(b, t) + Vector3(0, -sin(t * PI) * 0.025, 0)
		_box(parent, Vector3(0.05, 0.012, 0.016), p, "paint", Vector3(0, 0, 0), BRASS)


# --- guns --------------------------------------------------------------------------
# Each gun's big parts are side profiles (_side): receivers stepped where the
# feed cover sits, stocks swept down to the butt, grips raked back, sights as
# posts and leaves, all with chamfered edges, rather than blocks. The pintle,
# bore, grips and muzzle stay where the crews' poses and the tracers expect them.

## A part cut to the side profile `pts` ((z, y) pairs round it, seen from the
## right), `w` wide, centred on x at the gun's bore height `y`.
static func _side(parent: Node3D, pts: PackedVector2Array, w: float, x: float, y: float, kind := "gunmetal", tint := Color(1, 1, 1), bevel := 0.004) -> MeshInstance3D:
	return _p(parent, BevelMesh.profile(pts, w, bevel), kind, Vector3(x, y, 0), Vector3.ZERO, tint)


## A plate cut to the front-on outline `pts` ((x, y) pairs), `t` thick,
## standing across the bore at `pos`, leaning back `lean`.
static func _plate(parent: Node3D, pts: PackedVector2Array, t: float, pos: Vector3, lean: float, kind: String, tint := Color(1, 1, 1)) -> MeshInstance3D:
	var mi := _p(parent, BevelMesh.profile(pts, t, 0.004), kind, pos, Vector3.ZERO, tint)
	# (profile() lays its outline in (z, y): turned a quarter round Y, z is x)
	mi.basis = Basis(Vector3.RIGHT, lean) * Basis(Vector3.UP, PI * 0.5)
	return mi


## A ring of rivet heads along a receiver's side plate.
static func _rivets(parent: Node3D, x: float, y: float, zs: Array, r := 0.007) -> void:
	for z: float in zs:
		_p(parent, Res.cyl(r, r, 0.006, 6), "gunmetal", Vector3(x, y, z), Vector3(0, 0, PI / 2))


## A sight post: a tapered blade on a ring round the barrel.
static func _front_post(parent: Node3D, y: float, z: float, h: float, ring_r: float) -> void:
	_side(parent, PackedVector2Array([Vector2(z + 0.016, ring_r * 0.6), Vector2(z - 0.016, ring_r * 0.6), Vector2(z - 0.006, h), Vector2(z + 0.006, h)]), 0.01, 0.0, y, "gunmetal", Color(1, 1, 1), 0.002)
	_tube(parent, y, z + 0.016, z - 0.016, ring_r)


static func _m240(b: Node3D, y: float) -> void:
	# receiver, its feed tray cover raised over the front half
	_side(b, PackedVector2Array([Vector2(-0.12, -0.048), Vector2(0.27, -0.048), Vector2(0.27, 0.04), Vector2(0.245, 0.05), Vector2(-0.12, 0.05)]), 0.068, 0.0, y)
	_side(b, PackedVector2Array([Vector2(-0.095, 0.05), Vector2(0.15, 0.05), Vector2(0.15, 0.072), Vector2(0.13, 0.086), Vector2(-0.065, 0.086), Vector2(-0.095, 0.07)]), 0.074, 0.0, y)
	_box(b, Vector3(0.024, 0.012, 0.2), Vector3(0, y + 0.092, 0.03))  # rail on the cover
	_side(b, PackedVector2Array([Vector2(0.15, 0.05), Vector2(0.19, 0.05), Vector2(0.185, 0.082), Vector2(0.165, 0.082)]), 0.03, 0.0, y)  # rear sight leaf, folded
	# M145 optic on the rail
	_side(b, PackedVector2Array([Vector2(-0.02, 0.098), Vector2(0.11, 0.098), Vector2(0.1, 0.118), Vector2(-0.01, 0.118)]), 0.024, 0.0, y)
	_tube(b, y + 0.135, -0.005, 0.12, 0.018)
	_tube(b, y + 0.135, -0.05, -0.005, 0.024, "gunmetal", 0.018)  # objective bell
	_tube(b, y + 0.135, 0.12, 0.15, 0.021)  # eyepiece
	_p(b, Res.cyl(0.011, 0.011, 0.03, 8), "gunmetal", Vector3(0, y + 0.162, 0.055))  # elevation turret
	_p(b, Res.cyl(0.011, 0.011, 0.03, 8), "gunmetal", Vector3(0.026, y + 0.135, 0.055), Vector3(0, 0, PI / 2))
	# polymer stock swept down to the butt, rubber pad
	_side(b, PackedVector2Array([Vector2(0.27, 0.04), Vector2(0.52, 0.032), Vector2(0.555, 0.028), Vector2(0.56, 0.012), Vector2(0.56, -0.106), Vector2(0.55, -0.118), Vector2(0.515, -0.12), Vector2(0.42, -0.09), Vector2(0.34, -0.066), Vector2(0.27, -0.048)]), 0.046, 0.0, y)
	_side(b, PackedVector2Array([Vector2(0.56, 0.03), Vector2(0.578, 0.03), Vector2(0.578, -0.12), Vector2(0.56, -0.12)]), 0.05, 0.0, y, "rubber")
	# pistol grip raked back, trigger in its guard
	_side(b, PackedVector2Array([Vector2(0.17, -0.048), Vector2(0.235, -0.048), Vector2(0.268, -0.168), Vector2(0.256, -0.18), Vector2(0.222, -0.18), Vector2(0.198, -0.1), Vector2(0.17, -0.072)]), 0.034, 0.0, y)
	_side(b, PackedVector2Array([Vector2(0.095, -0.048), Vector2(0.108, -0.048), Vector2(0.112, -0.078), Vector2(0.172, -0.078), Vector2(0.172, -0.09), Vector2(0.104, -0.09)]), 0.012, 0.0, y)
	_side(b, PackedVector2Array([Vector2(0.138, -0.048), Vector2(0.147, -0.048), Vector2(0.152, -0.074), Vector2(0.145, -0.074)]), 0.008, 0.0, y, "gunmetal", Color(1, 1, 1), 0.002)
	_side(b, PackedVector2Array([Vector2(0.0, -0.012), Vector2(0.05, -0.012), Vector2(0.05, 0.012), Vector2(0.0, 0.012)]), 0.03, 0.045, y)  # charging handle
	# handguard and heat shield over the chamber end of the barrel, vented
	_side(b, PackedVector2Array([Vector2(-0.12, 0.05), Vector2(-0.12, -0.048), Vector2(-0.24, -0.04), Vector2(-0.27, -0.02), Vector2(-0.27, 0.03), Vector2(-0.25, 0.046)]), 0.064, 0.0, y)
	for z: float in [-0.15, -0.19, -0.23]:
		for sx: float in [-1.0, 1.0]:
			_box(b, Vector3(0.004, 0.05, 0.016), Vector3(sx * 0.0325, y + 0.0, z), "paint", Vector3.ZERO, Color(0.05, 0.05, 0.05))
	_tube(b, y, -0.27, -0.7, 0.014)  # barrel
	_tube(b, y - 0.034, -0.27, -0.5, 0.011)  # gas cylinder
	_side(b, PackedVector2Array([Vector2(-0.48, 0.016), Vector2(-0.53, 0.016), Vector2(-0.53, -0.05), Vector2(-0.48, -0.05)]), 0.032, 0.0, y)  # gas regulator
	_tube(b, y, -0.7, -0.79, 0.019, "gunmetal", 0.016)  # flash suppressor
	_tube(b, y, -0.735, -0.745, 0.021)
	_front_post(b, y, -0.665, 0.06, 0.018)
	# carrying handle beside the barrel
	_side(b, PackedVector2Array([Vector2(-0.32, 0.0), Vector2(-0.3, 0.0), Vector2(-0.3, 0.075), Vector2(-0.18, 0.075), Vector2(-0.18, 0.0), Vector2(-0.16, 0.0), Vector2(-0.16, 0.095), Vector2(-0.32, 0.095)]), 0.016, 0.04, y)
	# bipod folded under the barrel, on its yoke
	_tube(b, y - 0.02, -0.57, -0.6, 0.022)
	for sx: float in [-0.018, 0.018]:
		_rod(b, Vector3(sx, y - 0.04, -0.575), Vector3(sx * 1.2, y - 0.045, -0.27), 0.006)
		_box(b, Vector3(0.018, 0.012, 0.03), Vector3(sx * 1.2, y - 0.048, -0.26))
	# 100-round pouch hung on the left, belt up into the tray
	_p(b, BevelMesh.make(Vector3(0.1, 0.12, 0.15), 0.022), "canvas_l", Vector3(-0.1, y - 0.055, 0.02))
	_p(b, BevelMesh.rolled(Vector3(0.104, 0.02, 0.154), 0.008), "canvas_l", Vector3(-0.1, y + 0.008, 0.02))
	_belt(b, Vector3(-0.08, y + 0.01, 0.02), Vector3(-0.03, y + 0.05, 0.02))


static func _pkm(b: Node3D, y: float) -> void:
	_side(b, PackedVector2Array([Vector2(-0.1, -0.045), Vector2(0.22, -0.045), Vector2(0.22, 0.038), Vector2(0.2, 0.048), Vector2(-0.08, 0.048), Vector2(-0.1, 0.034)]), 0.058, 0.0, y)  # receiver
	_side(b, PackedVector2Array([Vector2(-0.09, 0.048), Vector2(0.16, 0.048), Vector2(0.16, 0.064), Vector2(0.135, 0.073), Vector2(-0.065, 0.073), Vector2(-0.09, 0.062)]), 0.064, 0.0, y)  # top cover
	_side(b, PackedVector2Array([Vector2(-0.045, 0.073), Vector2(0.0, 0.073), Vector2(-0.006, 0.098), Vector2(-0.034, 0.098)]), 0.03, 0.0, y)  # rear sight
	_rivets(b, 0.03, y - 0.02, [-0.06, 0.02, 0.1, 0.18], 0.006)
	_rivets(b, -0.03, y - 0.02, [-0.06, 0.02, 0.1, 0.18], 0.006)
	# skeleton stock in laminated wood: comb, lower strut, butt
	_side(b, PackedVector2Array([Vector2(0.22, 0.036), Vector2(0.49, 0.03), Vector2(0.49, 0.002), Vector2(0.22, 0.004)]), 0.034, 0.0, y, "wood_l")
	_side(b, PackedVector2Array([Vector2(0.2, -0.045), Vector2(0.24, -0.045), Vector2(0.49, -0.088), Vector2(0.49, -0.112), Vector2(0.465, -0.112), Vector2(0.21, -0.072)]), 0.032, 0.0, y, "wood_l")
	_side(b, PackedVector2Array([Vector2(0.48, 0.036), Vector2(0.52, 0.034), Vector2(0.53, -0.03), Vector2(0.525, -0.12), Vector2(0.48, -0.12)]), 0.04, 0.0, y, "wood_l")
	_side(b, PackedVector2Array([Vector2(0.52, 0.034), Vector2(0.532, 0.034), Vector2(0.542, -0.03), Vector2(0.537, -0.122), Vector2(0.525, -0.122), Vector2(0.53, -0.03)]), 0.042, 0.0, y)  # butt plate
	# grip and trigger
	_side(b, PackedVector2Array([Vector2(0.13, -0.045), Vector2(0.19, -0.045), Vector2(0.222, -0.152), Vector2(0.21, -0.164), Vector2(0.176, -0.164), Vector2(0.155, -0.082), Vector2(0.13, -0.066)]), 0.034, 0.0, y, "wood_l")
	_side(b, PackedVector2Array([Vector2(0.06, -0.045), Vector2(0.072, -0.045), Vector2(0.076, -0.074), Vector2(0.132, -0.074), Vector2(0.132, -0.086), Vector2(0.068, -0.086)]), 0.012, 0.0, y)
	_side(b, PackedVector2Array([Vector2(0.098, -0.045), Vector2(0.106, -0.045), Vector2(0.11, -0.07), Vector2(0.104, -0.07)]), 0.008, 0.0, y, "gunmetal", Color(1, 1, 1), 0.002)
	_tube(b, y, -0.1, -0.68, 0.012)  # fluted barrel
	for z: float in [-0.14, -0.22]:
		_tube(b, y, z, z - 0.012, 0.016)  # barrel bands
	_tube(b, y - 0.03, -0.1, -0.44, 0.01)  # gas tube
	_side(b, PackedVector2Array([Vector2(-0.42, 0.014), Vector2(-0.465, 0.014), Vector2(-0.465, -0.042), Vector2(-0.42, -0.042)]), 0.03, 0.0, y)  # gas block
	_side(b, PackedVector2Array([Vector2(-0.64, 0.0), Vector2(-0.685, 0.0), Vector2(-0.68, 0.068), Vector2(-0.65, 0.068)]), 0.03, 0.0, y)  # front sight ears
	_box(b, Vector3(0.006, 0.05, 0.012), Vector3(0, y + 0.035, -0.665))  # sight post between them
	_tube(b, y, -0.685, -0.76, 0.016)  # slotted flash hider
	for z: float in [-0.705, -0.73]:
		_box(b, Vector3(0.034, 0.004, 0.012), Vector3(0, y, z), "paint", Vector3.ZERO, Color(0.05, 0.05, 0.05))
	# carrying handle: steel arm off the barrel, wooden grip
	_side(b, PackedVector2Array([Vector2(-0.19, 0.0), Vector2(-0.16, 0.0), Vector2(-0.15, 0.05), Vector2(-0.19, 0.05)]), 0.012, 0.03, y)
	_side(b, PackedVector2Array([Vector2(-0.23, 0.04), Vector2(-0.1, 0.04), Vector2(-0.105, 0.068), Vector2(-0.225, 0.068)]), 0.02, 0.038, y, "wood_l")
	# 100-round box under the right side, belt up into the feed
	_box(b, Vector3(0.065, 0.12, 0.12), Vector3(0.05, y - 0.115, 0.02), "paint", Vector3.ZERO, Color(0.27, 0.3, 0.2))
	_box(b, Vector3(0.07, 0.016, 0.125), Vector3(0.05, y - 0.05, 0.02), "paint", Vector3.ZERO, Color(0.22, 0.25, 0.16))
	_belt(b, Vector3(0.05, y - 0.05, 0.02), Vector3(0.03, y + 0.02, 0.02))


static func _m2(b: Node3D, y: float) -> void:
	# the big flat-sided receiver, trunnion block at the front, top cover
	_side(b, PackedVector2Array([Vector2(-0.19, -0.11), Vector2(0.41, -0.11), Vector2(0.41, 0.075), Vector2(0.39, 0.095), Vector2(-0.17, 0.095), Vector2(-0.19, 0.075)]), 0.15, 0.0, y, "gunmetal", Color(1, 1, 1), 0.006)
	_side(b, PackedVector2Array([Vector2(-0.2, -0.1), Vector2(-0.12, -0.1), Vector2(-0.12, 0.085), Vector2(-0.2, 0.085)]), 0.17, 0.0, y, "gunmetal", Color(1, 1, 1), 0.006)
	_side(b, PackedVector2Array([Vector2(-0.1, 0.095), Vector2(0.3, 0.095), Vector2(0.3, 0.116), Vector2(0.27, 0.13), Vector2(-0.07, 0.13), Vector2(-0.1, 0.114)]), 0.16, 0.0, y)
	_box(b, Vector3(0.05, 0.02, 0.03), Vector3(0, y + 0.135, 0.29))  # cover latch
	_side(b, PackedVector2Array([Vector2(0.24, 0.13), Vector2(0.3, 0.13), Vector2(0.29, 0.19), Vector2(0.27, 0.19)]), 0.014, 0.0, y)  # leaf sight
	_side(b, PackedVector2Array([Vector2(0.41, -0.1), Vector2(0.44, -0.1), Vector2(0.45, -0.07), Vector2(0.45, 0.07), Vector2(0.44, 0.09), Vector2(0.41, 0.09)]), 0.16, 0.0, y)  # backplate
	for sx: float in [-1.0, 1.0]:
		_rivets(b, sx * 0.076, y - 0.06, [-0.05, 0.07, 0.19, 0.31])
		_rivets(b, sx * 0.076, y + 0.05, [0.07, 0.31])
	for sx: float in [-0.085, 0.085]:  # spade grips
		_p(b, Res.cyl(0.022, 0.022, 0.14, 8), "rubber", Vector3(sx, y + 0.08, 0.5))
		_side(b, PackedVector2Array([Vector2(0.44, -0.01), Vector2(0.5, 0.0), Vector2(0.5, 0.02), Vector2(0.44, 0.02)]), 0.025, sx, y)
		_side(b, PackedVector2Array([Vector2(0.44, 0.14), Vector2(0.5, 0.14), Vector2(0.5, 0.16), Vector2(0.44, 0.17)]), 0.025, sx, y)
	_box(b, Vector3(0.07, 0.035, 0.025), Vector3(0, y + 0.05, 0.47))  # butterfly trigger
	# charging handle on the right
	_side(b, PackedVector2Array([Vector2(-0.02, -0.01), Vector2(0.12, -0.01), Vector2(0.12, 0.03), Vector2(-0.02, 0.03)]), 0.02, 0.085, y)
	_p(b, Res.cyl(0.016, 0.016, 0.05, 8), "gunmetal", Vector3(0.11, y + 0.01, 0.1), Vector3(0, 0, PI / 2))
	# perforated barrel support
	_tube(b, y, -0.2, -0.44, 0.048)
	for z: float in [-0.24, -0.3, -0.36]:
		for sx: float in [-1.0, 1.0]:
			_p(b, Res.cyl(0.013, 0.013, 0.004, 6), "paint", Vector3(sx * 0.047, y, z), Vector3(0, 0, PI / 2), Color(0.05, 0.05, 0.05))
		_p(b, Res.cyl(0.013, 0.013, 0.004, 6), "paint", Vector3(0, y + 0.047, z), Vector3.ZERO, Color(0.05, 0.05, 0.05))
	_tube(b, y, -0.44, -1.32, 0.029)  # heavy barrel
	_side(b, PackedVector2Array([Vector2(-0.68, 0.02), Vector2(-0.66, 0.02), Vector2(-0.66, 0.085), Vector2(-0.57, 0.085), Vector2(-0.57, 0.02), Vector2(-0.55, 0.02), Vector2(-0.55, 0.105), Vector2(-0.68, 0.105)]), 0.02, 0.0, y)  # carrying handle
	_tube(b, y, -0.6, -0.63, 0.034)
	_front_post(b, y, -1.24, 0.075, 0.033)
	_tube(b, y, -1.32, -1.43, 0.03, "gunmetal", 0.05)  # cone flash hider, widening
	# cradle on the pintle, ammo tray and M2A1 can on the left
	_side(b, PackedVector2Array([Vector2(-0.08, -0.11), Vector2(0.16, -0.11), Vector2(0.14, -0.2), Vector2(-0.06, -0.2)]), 0.08, 0.0, y)
	_box(b, Vector3(0.14, 0.02, 0.3), Vector3(-0.17, y - 0.2, 0.06))
	_box(b, Vector3(0.1, 0.18, 0.28), Vector3(-0.19, y - 0.1, 0.06), "paint", Vector3.ZERO, OD)
	_box(b, Vector3(0.11, 0.02, 0.29), Vector3(-0.19, y + 0.0, 0.06), "paint", Vector3.ZERO, OD.darkened(0.15))  # lid
	_box(b, Vector3(0.03, 0.03, 0.02), Vector3(-0.19, y - 0.02, -0.085), "paint", Vector3.ZERO, OD.darkened(0.25))  # latch
	_rod(b, Vector3(-0.19, y + 0.012, 0.0), Vector3(-0.19, y + 0.012, 0.12), 0.006)  # handle
	_belt(b, Vector3(-0.17, y + 0.0, 0.07), Vector3(-0.08, y + 0.04, 0.07))


static func _dshk(b: Node3D, elev: Node3D, y: float) -> void:
	_side(b, PackedVector2Array([Vector2(-0.16, -0.08), Vector2(0.4, -0.08), Vector2(0.4, 0.06), Vector2(0.38, 0.078), Vector2(-0.14, 0.078), Vector2(-0.16, 0.058)]), 0.12, 0.0, y, "gunmetal", Color(1, 1, 1), 0.006)  # receiver
	_side(b, PackedVector2Array([Vector2(-0.12, 0.078), Vector2(0.14, 0.078), Vector2(0.14, 0.11), Vector2(-0.09, 0.122), Vector2(-0.12, 0.106)]), 0.14, 0.0, y)  # feed cover
	_side(b, PackedVector2Array([Vector2(0.4, -0.07), Vector2(0.43, -0.07), Vector2(0.44, -0.05), Vector2(0.44, 0.07), Vector2(0.43, 0.085), Vector2(0.4, 0.085)]), 0.14, 0.0, y)  # backplate
	_side(b, PackedVector2Array([Vector2(0.18, 0.078), Vector2(0.24, 0.078), Vector2(0.23, 0.15), Vector2(0.2, 0.15)]), 0.012, 0.0, y)  # ladder sight
	for sx: float in [-1.0, 1.0]:
		_rivets(b, sx * 0.061, y - 0.03, [-0.08, 0.08, 0.24, 0.36])
	for sx: float in [-0.085, 0.085]:  # spade grips, wood
		_p(b, Res.cyl(0.024, 0.024, 0.14, 8), "wood_l", Vector3(sx, y + 0.08, 0.5))
		_side(b, PackedVector2Array([Vector2(0.43, -0.01), Vector2(0.5, 0.0), Vector2(0.5, 0.02), Vector2(0.43, 0.02)]), 0.025, sx, y)
		_side(b, PackedVector2Array([Vector2(0.43, 0.14), Vector2(0.5, 0.14), Vector2(0.5, 0.16), Vector2(0.43, 0.17)]), 0.025, sx, y)
	_tube(b, y, -0.16, -1.2, 0.028)  # barrel
	for i in 7:  # cooling fins
		var z := -0.2 - i * 0.05
		_tube(b, y, z, z - 0.016, 0.055)
	_tube(b, y - 0.06, -0.16, -0.78, 0.016)  # gas cylinder
	_side(b, PackedVector2Array([Vector2(-0.76, 0.02), Vector2(-0.8, 0.02), Vector2(-0.8, -0.08), Vector2(-0.76, -0.08)]), 0.04, 0.0, y)  # gas block
	_side(b, PackedVector2Array([Vector2(-0.66, 0.02), Vector2(-0.64, 0.02), Vector2(-0.64, 0.08), Vector2(-0.56, 0.08), Vector2(-0.56, 0.02), Vector2(-0.54, 0.02), Vector2(-0.54, 0.1), Vector2(-0.66, 0.1)]), 0.022, 0.0, y)  # carrying handle
	_front_post(b, y, -1.12, 0.07, 0.032)
	_tube(b, y, -1.2, -1.32, 0.042)  # muzzle brake
	for z: float in [-1.24, -1.28]:
		_box(b, Vector3(0.09, 0.012, 0.012), Vector3(0, y, z))
	_box(b, Vector3(0.09, 0.16, 0.22), Vector3(-0.14, y - 0.08, 0.06), "paint", Vector3.ZERO, Color(0.26, 0.29, 0.2))  # 50-round box
	_box(b, Vector3(0.095, 0.018, 0.225), Vector3(-0.14, y + 0.002, 0.06), "paint", Vector3.ZERO, Color(0.21, 0.24, 0.16))
	_belt(b, Vector3(-0.12, y + 0.0, 0.06), Vector3(-0.05, y + 0.05, 0.06))
	# the welded shield turns with the gun but doesn't kick: a sighting notch
	# cut in its top, the wings bent back either side
	var steel := Color(0.3, 0.32, 0.24)
	_plate(elev, PackedVector2Array([Vector2(-0.36, -0.21), Vector2(0.36, -0.21), Vector2(0.36, 0.17), Vector2(0.31, 0.21), Vector2(0.06, 0.21), Vector2(0.06, 0.13), Vector2(-0.06, 0.13), Vector2(-0.06, 0.21), Vector2(-0.31, 0.21), Vector2(-0.36, 0.17)]), 0.014, Vector3(0, y + 0.02, -0.3), 0.12, "paint", steel)
	for sx: float in [-1.0, 1.0]:
		var wing := _plate(elev, PackedVector2Array([Vector2(-0.07, -0.2), Vector2(0.07, -0.2), Vector2(0.07, 0.16), Vector2(-0.07, 0.19)]), 0.014, Vector3(sx * 0.42, y + 0.0, -0.26), 0.12, "paint", steel)
		wing.basis = Basis(Vector3.UP, -sx * 0.5) * wing.basis
	for sx: float in [-0.25, 0.25]:
		_p(elev, Res.cyl(0.012, 0.012, 0.03, 6), "paint", Vector3(sx, y - 0.12, -0.29), Vector3(PI / 2 + 0.12, 0, 0), steel.darkened(0.2))  # mounting bolts


# --- mounts ------------------------------------------------------------------------

## A tripod foot: a flat shoe the leg ends in, dug into the ground.
static func _foot(r: Node3D, at: Vector3, s: Vector3) -> void:
	_box(r, s, at + Vector3(0, s.y * 0.5, 0))


## A traverse-and-elevation handwheel: a ring on the T&E screw.
static func _handwheel(r: Node3D, at: Vector3, rad: float) -> void:
	_p(r, Res.torus(rad - 0.008, rad), "gunmetal", at, Vector3(PI / 2, 0, 0))
	_rod(r, at + Vector3(-rad, 0, 0), at + Vector3(rad, 0, 0), 0.004)


## M192: one front leg, two splayed rear legs, a traverse bar between them and
## the T&E screw up to the gun.
static func _m192(r: Node3D, h: float) -> void:
	_p(r, Res.cyl(0.03, 0.03, 0.08, 8), "gunmetal", Vector3(0, -0.04, 0))
	_p(r, Res.cyl(0.036, 0.036, 0.02, 8), "gunmetal", Vector3(0, -0.075, 0))
	_rod(r, Vector3(0, -0.05, -0.02), Vector3(0, -h, -0.6), 0.013)
	for sx: float in [-1.0, 1.0]:
		_rod(r, Vector3(sx * 0.02, -0.05, 0.02), Vector3(sx * 0.42, -h, 0.42), 0.013)
		_foot(r, Vector3(sx * 0.42, -h, 0.42), Vector3(0.06, 0.012, 0.08))
	_foot(r, Vector3(0, -h, -0.6), Vector3(0.05, 0.012, 0.08))
	var tb := -h * 0.45
	_rod(r, Vector3(-0.21, tb, 0.21), Vector3(0.21, tb, 0.21), 0.01)
	_rod(r, Vector3(0, tb, 0.21), Vector3(0, -0.02, 0.16), 0.012)
	_handwheel(r, Vector3(0, tb * 0.55, 0.19), 0.035)


## M3: a long front leg, two heavy rear legs, the traversing bar across the
## back and the T&E mechanism up to the receiver.
static func _m3_tripod(r: Node3D, h: float) -> void:
	_p(r, Res.cyl(0.045, 0.05, 0.1, 8), "gunmetal", Vector3(0, -0.05, 0))
	_p(r, Res.cyl(0.056, 0.056, 0.02, 10), "gunmetal", Vector3(0, -0.09, 0))
	_rod(r, Vector3(0, -0.07, -0.03), Vector3(0, -h, -0.95), 0.02)
	for sx: float in [-1.0, 1.0]:
		_rod(r, Vector3(sx * 0.03, -0.07, 0.03), Vector3(sx * 0.55, -h, 0.48), 0.02)
		_foot(r, Vector3(sx * 0.55, -h, 0.48), Vector3(0.09, 0.015, 0.12))
	_foot(r, Vector3(0, -h, -0.95), Vector3(0.07, 0.015, 0.12))
	var tb := -h * 0.5
	_rod(r, Vector3(-0.29, tb, 0.27), Vector3(0.29, tb, 0.27), 0.014)
	_box(r, Vector3(0.05, 0.05, 0.05), Vector3(0, tb, 0.27))
	_rod(r, Vector3(0, tb, 0.27), Vector3(0, -0.06, 0.24), 0.016)
	_handwheel(r, Vector3(0, tb * 0.55, 0.255), 0.045)


static func _pk_tripod(r: Node3D, h: float) -> void:
	_p(r, Res.cyl(0.025, 0.03, 0.07, 8), "gunmetal", Vector3(0, -0.035, 0))
	_rod(r, Vector3(0, -0.05, -0.02), Vector3(0, -h, -0.55), 0.011)
	_foot(r, Vector3(0, -h, -0.55), Vector3(0.04, 0.01, 0.06))
	for sx: float in [-1.0, 1.0]:
		_rod(r, Vector3(sx * 0.02, -0.05, 0.02), Vector3(sx * 0.38, -h, 0.4), 0.011)
		_foot(r, Vector3(sx * 0.38, -h, 0.4), Vector3(0.045, 0.01, 0.06))
	_rod(r, Vector3(-0.17, -h * 0.5, 0.2), Vector3(0.17, -h * 0.5, 0.2), 0.008)


static func _low_tripod(r: Node3D, h: float, reach: float) -> void:
	_p(r, Res.cyl(0.04, 0.045, 0.1, 8), "gunmetal", Vector3(0, -0.05, 0))
	_rod(r, Vector3(0, -0.07, -0.03), Vector3(0, -h, -reach), 0.018)
	_foot(r, Vector3(0, -h, -reach), Vector3(0.06, 0.014, 0.1))
	for sx: float in [-1.0, 1.0]:
		_rod(r, Vector3(sx * 0.03, -0.07, 0.03), Vector3(sx * 0.52, -h, 0.5), 0.018)
		_foot(r, Vector3(sx * 0.52, -h, 0.5), Vector3(0.08, 0.014, 0.1))
	_rod(r, Vector3(-0.26, -h * 0.5, 0.26), Vector3(0.26, -h * 0.5, 0.26), 0.012)


## Ammunition cans stacked beside the gun, and spent brass under it.
static func ammo_dump(parent: Node3D, at: Vector3, heavy: bool, rng: RandomNumberGenerator) -> void:
	var cs := Vector3(0.11, 0.19, 0.29) if heavy else Vector3(0.1, 0.18, 0.27)
	for i in 3:
		var p := at + Vector3(0.0 if i < 2 else 0.06, cs.y * (0.5 + (1.0 if i == 2 else 0.0)), (float(i % 2) - 0.5) * 0.32)
		_box(parent, cs, p, "paint", Vector3(0, rng.randf_range(-0.15, 0.15), 0), OD.darkened(rng.randf_range(0.0, 0.15)))
		_box(parent, Vector3(cs.x * 0.9, 0.02, 0.05), p + Vector3(0, cs.y * 0.5 + 0.01, 0), "paint", Vector3.ZERO, OD.darkened(0.3))
