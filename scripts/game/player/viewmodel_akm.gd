class_name ViewmodelAkm
extends RefCounted
## The rebels' AKM as their commander sees it in his own hands, a forearm's
## length from his eye: the stamped receiver with its rivets, ribbed dust
## cover and selector, the laminated wood of the stock, grip and handguards,
## the gas tube over the barrel, the slant brake, the cleaning rod, and the
## curved ribbed magazine. The soldiers' model (SoldierModel.akm) is a dozen
## blocks, right from across a field and a toy this close.
##
## Built in the frame the hands hold a rifle in (CommanderHands): forward -z,
## the origin the trigger hand's knuckle on the grip, the bore `BORE` above it,
## so the character's hands (FirstPersonArms) close on its grip and its lower
## handguard. Its parts merge into one mesh per material.

## The bore above the knuckle of the trigger hand (m): high enough that the
## support hand's fingers close round the side of the lower handguard, not
## over the top of it into the line of the sights.
const BORE := 0.088
## The line over the rear sight's notch and the front post's tip, above the
## knuckle: where the eye goes to aim.
const SIGHT := BORE + 0.05
const MUZZLE := Vector3(0.0, BORE, -0.655)
const REAR_SIGHT_Z := -0.175
const FRONT_SIGHT_Z := -0.565
const METAL := "weapon"
const TIMBER := "wood_l"
const STEEL := Color(0.16, 0.16, 0.155)  # the receiver's worn phosphate, lighter at the edges
const BLUED := Color(0.1, 0.1, 0.105)
const WOOD := Color(0.25, 0.152, 0.092)  # laminated birch, its varnish dulled by dirt and hands
const GRIP := Color(0.235, 0.125, 0.08)


static func build(gun: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "AKM"
	gun.add_child(root)
	_receiver(root)
	_barrel(root)
	_furniture(root)
	var magazine := Node3D.new()
	magazine.name = "Magazine"  # (CommanderHands takes it out to change it)
	root.add_child(magazine)
	_magazine(magazine)
	_sights(root)
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## One part in the surface `kind` (the gun steel or the wood), in `tint`.
static func _part(root: Node3D, mesh: Mesh, kind: String, tint: Color, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := Res.mi(root, mesh, null, at, rot, false)
	Mats.apply(mi, kind, Mats.tint_for(kind, tint))
	return mi


## A rod along the bore line (z), from `z0` back to `z1` (z0 the nearer the muzzle).
static func _rod(root: Node3D, m: String, tint: Color, r: float, y: float, z0: float, z1: float, segs := 14) -> void:
	_part(root, Res.cyl(r, r, absf(z1 - z0), segs), m, tint, Vector3(0.0, y, (z0 + z1) * 0.5), Vector3(PI / 2, 0.0, 0.0))


static func _receiver(root: Node3D) -> void:
	var b := BORE
	# the stamped box, its lower edge a little narrower (the magazine well)
	_part(root, Res.box(Vector3(0.044, 0.056, 0.27)), METAL, STEEL, Vector3(0.0, b - 0.024, -0.06))
	_part(root, Res.box(Vector3(0.04, 0.02, 0.07)), METAL, STEEL, Vector3(0.0, b - 0.06, -0.1))
	# the dust cover, rounded on top
	_part(root, Res.cyl(0.021, 0.021, 0.24, 16), METAL, BLUED, Vector3(0.0, b + 0.006, -0.045), Vector3(PI / 2, 0.0, 0.0))
	# the front trunnion and the rear sight block on it
	_part(root, Res.box(Vector3(0.046, 0.05, 0.035)), METAL, STEEL, Vector3(0.0, b - 0.006, REAR_SIGHT_Z + 0.005))
	# the charging handle, on the right, and the selector lever's long blade
	_part(root, Res.box(Vector3(0.016, 0.011, 0.012)), METAL, BLUED, Vector3(0.03, b + 0.002, -0.135))
	_part(root, Res.box(Vector3(0.003, 0.018, 0.11)), METAL, BLUED, Vector3(0.0235, b - 0.012, -0.015), Vector3(0.05, 0.0, 0.0))
	# rivets in rows down each side
	var rivet := Res.cyl(0.0028, 0.0028, 0.003, 8)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.155, -0.142, 0.02, 0.05]:
			_part(root, rivet, METAL, STEEL, Vector3(side * 0.0225, b - 0.04, z), Vector3(0.0, 0.0, PI / 2))
	# the trigger guard and trigger
	_part(root, Res.box(Vector3(0.011, 0.004, 0.075)), METAL, STEEL, Vector3(0.0, b - 0.098, -0.02))
	_part(root, Res.box(Vector3(0.011, 0.04, 0.004)), METAL, STEEL, Vector3(0.0, b - 0.078, -0.057))
	_part(root, Res.box(Vector3(0.006, 0.026, 0.006)), METAL, BLUED, Vector3(0.0, b - 0.072, -0.008), Vector3(-0.3, 0.0, 0.0))
	# the magazine catch behind the well
	_part(root, Res.box(Vector3(0.012, 0.018, 0.008)), METAL, BLUED, Vector3(0.0, b - 0.066, -0.06))


static func _barrel(root: Node3D) -> void:
	var b := BORE
	_rod(root, METAL, BLUED, 0.0098, b, -0.6, REAR_SIGHT_Z - 0.02)
	# the gas block, and the gas tube back from it over the barrel
	_part(root, Res.box(Vector3(0.026, 0.05, 0.028)), METAL, STEEL, Vector3(0.0, b + 0.01, -0.43))
	_rod(root, METAL, STEEL, 0.0095, b + 0.026, -0.42, -0.375)
	# the front sight base with its bayonet lug, and the slant brake
	_part(root, Res.box(Vector3(0.022, 0.03, 0.04)), METAL, STEEL, Vector3(0.0, b - 0.003, FRONT_SIGHT_Z))
	_part(root, Res.box(Vector3(0.012, 0.016, 0.03)), METAL, STEEL, Vector3(0.0, b - 0.024, FRONT_SIGHT_Z + 0.03))
	_rod(root, METAL, BLUED, 0.0125, b, -0.655, -0.612, 16)
	_part(root, Res.box(Vector3(0.026, 0.012, 0.02)), METAL, BLUED, Vector3(0.0, b + 0.008, -0.64), Vector3(-0.5, 0.0, 0.0))
	# the cleaning rod under the barrel
	_rod(root, METAL, STEEL, 0.0032, b - 0.017, -0.575, -0.38, 8)


static func _furniture(root: Node3D) -> void:
	var b := BORE
	# the upper handguard round the gas tube, the lower one round the barrel,
	# wider where the fingers close on it
	_part(root, Res.cyl(0.019, 0.019, 0.17, 16), TIMBER, WOOD, Vector3(0.0, b + 0.024, -0.29), Vector3(PI / 2, 0.0, 0.0))
	_part(root, Res.box(Vector3(0.05, 0.046, 0.19)), TIMBER, WOOD, Vector3(0.0, b - 0.01, -0.29))
	_part(root, Res.box(Vector3(0.054, 0.03, 0.06)), TIMBER, WOOD, Vector3(0.0, b - 0.014, -0.34))
	# the steel cap at the front of the handguard
	_part(root, Res.box(Vector3(0.052, 0.048, 0.012)), METAL, STEEL, Vector3(0.0, b - 0.008, -0.39))
	# the pistol grip, swept back under the hand
	_part(root, Res.box(Vector3(0.03, 0.1, 0.042)), TIMBER, GRIP, Vector3(0.0, b - 0.11, 0.035), Vector3(-0.32, 0.0, 0.0))
	# the stock: a wrist behind the receiver, dropping to a deep butt
	_part(root, Res.box(Vector3(0.04, 0.05, 0.12)), TIMBER, WOOD, Vector3(0.0, b - 0.03, 0.13), Vector3(0.12, 0.0, 0.0))
	_part(root, Res.box(Vector3(0.042, 0.11, 0.16)), TIMBER, WOOD, Vector3(0.0, b - 0.07, 0.25), Vector3(0.15, 0.0, 0.0))
	_part(root, Res.box(Vector3(0.044, 0.125, 0.014)), METAL, STEEL, Vector3(0.0, b - 0.088, 0.334), Vector3(0.15, 0.0, 0.0))


## The 30-round magazine, curving forward from the well, ribbed down its sides.
static func _magazine(root: Node3D) -> void:
	var b := BORE
	var at := Vector3(0.0, b - 0.07, -0.105)
	var tilt := 0.12
	for i in 6:
		var dir := Vector3(0.0, -cos(tilt), -sin(tilt))
		var seg := at + dir * 0.019
		_part(root, Res.box(Vector3(0.026, 0.04, 0.068 - i * 0.002)), METAL, STEEL, seg, Vector3(tilt, 0.0, 0.0))
		# a rib pressed into each side
		_part(root, Res.box(Vector3(0.029, 0.026, 0.008)), METAL, STEEL, seg + Vector3(0.0, 0.0, 0.012), Vector3(tilt, 0.0, 0.0))
		at += dir * 0.038
		tilt += 0.085
	_part(root, Res.box(Vector3(0.03, 0.01, 0.07)), METAL, BLUED, at, Vector3(tilt, 0.0, 0.0))


## The open sights as the eye behind them sees them: the rear leaf with its
## notch, and the front post between its protecting ears, the post's tip in
## the notch on the line of the eye.
static func _sights(root: Node3D) -> void:
	var top := SIGHT
	var floor_y := top - 0.0028
	# (the leaf is a thin strip lying back towards the eye, not a wall: only
	# its upper edge, with the notch, stands up in the line of sight)
	var base := top - 0.009
	_part(root, Res.box(Vector3(0.03, floor_y - base, 0.005)), METAL, BLUED, Vector3(0.0, (floor_y + base) * 0.5, REAR_SIGHT_Z))
	for side: float in [-1.0, 1.0]:
		_part(root, Res.box(Vector3(0.0145, 0.0068, 0.006)), METAL, BLUED, Vector3(side * 0.00875, top + 0.0006, REAR_SIGHT_Z))
	# the leaf's ramp, lying back from the notch to its hinge on the block
	var hinge := BORE + 0.022
	var ramp := Vector2(0.06, base - hinge)
	_part(root, Res.box(Vector3(0.024, 0.004, ramp.length())), METAL, BLUED, Vector3(0.0, (base + hinge) * 0.5, REAR_SIGHT_Z + ramp.x * 0.5), Vector3(-atan2(ramp.y, ramp.x), 0.0, 0.0))
	var post_base := BORE + 0.012
	_part(root, Res.box(Vector3(0.0042, top - post_base, 0.004)), METAL, BLUED, Vector3(0.0, (top + post_base) * 0.5, FRONT_SIGHT_Z))
	for side: float in [-1.0, 1.0]:
		_part(root, Res.box(Vector3(0.003, top + 0.006 - post_base, 0.012)), METAL, BLUED,
			Vector3(side * 0.011, (top + 0.006 + post_base) * 0.5, FRONT_SIGHT_Z))
