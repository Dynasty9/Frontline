class_name VmNamer
extends RefCounted
## tracked: the Namer family: one of VmNato's models (VmNato.build picks it by key).
## Conventions and shared parts as in VmNato.


## The Namer hull: the Merkava IV's running gear, glacis and skirts, but the
## hull built up into a tall flat-sided box over the troop compartment, with
## the big hydraulic ramp at the back. Its roof is at y 2.32. cupola: the
## commander's cupola and the roof hatches; stow: the stowage rack at the back
## of the roof (leave them off where a turret or a crane sits).
static func _namer_hull(k: VehicleModels, team: int, cam: String, cupola := true, stow := true, rng_seed := 0) -> void:
	var m := k.root
	VmNato._mk_running(k, m)
	var roof := 2.32
	k._add(m, VehicleModels.loft("nato_nm_low", [-1.08, -3.2, 1.08, -3.2, 1.08, 3.5, -1.08, 3.5], [-1.1, -3.82, 1.1, -3.82, 1.1, 3.78, -1.1, 3.78], 0.45, 1.21), cam, null, Vector3.ZERO)
	# the glacis over the engine, then the superstructure's sloped front face,
	# its sides straight up from the sponsons
	var u0 := [-1.5, -3.82, 1.5, -3.82, 1.78, -3.42, 1.78, 3.78, -1.78, 3.78, -1.78, -3.42]
	var u1 := [-1.32, -1.35, 1.32, -1.35, 1.76, -1.0, 1.76, 3.78, -1.76, 3.78, -1.76, -1.0]
	var u2 := [-1.12, -0.72, 1.12, -0.72, 1.66, -0.5, 1.66, 3.7, -1.66, 3.7, -1.66, -0.5]
	# (the roof's chamfer narrow enough that the side modules reach it)
	var up := VmNato._rings([u0, 1.2, u1, 1.8, u2, roof])
	k._add(m, VehicleModels.solid(up, "nato_nm_up", false, 0.04), cam, null, Vector3.ZERO)
	# the welds along the roof's chamfered edge, along the foot of the
	# superstructure's front and down the glacis's corners to the chamfer
	VmNato._weld(k, m, VmNato._seated(up, 0.04), cam)
	VmNato._weld(k, m, [Vector3(-1.76, 1.8, -1.0), Vector3(-1.32, 1.8, -1.35), Vector3(1.32, 1.8, -1.35), Vector3(1.76, 1.8, -1.0)], cam)
	var feet := VmNato._seated(up, 0.04, [0, 1, 5, 2], true)
	for s: float in [-1.0, 1.0]:
		var i := 1 if s > 0.0 else 0
		VmNato._weld(k, m, [Vector3(s * 1.5, 1.2, -3.82), Vector3(s * 1.32, 1.8, -1.35), feet[i]], cam)
		VmNato._weld(k, m, [Vector3(s * 1.78, 1.2, -3.42), Vector3(s * 1.76, 1.8, -1.0), feet[i + 2]], cam)
	# the nose with tow eyes and lights in guards
	k._box(m, Vector3(2.9, 0.12, 0.16), Vector3(0, 1.18, -3.84), cam)
	for s: float in [-1.0, 1.0]:
		VmNato._shackle(k, m, Vector3(s * 0.75, 0.98, -3.62))
		VmNato._lamp(k, m, Vector3(s * 1.25, 1.42, -3.08), 0.07)
		k._box(m, Vector3(0.36, 0.06, 0.24), Vector3(s * 1.25, 1.5, -3.06), "gunmetal_w", null, Vector3(-0.24, 0, 0))
	# glacis: engine grilles, the engine access panel
	var ga := Vector2(-3.82, 1.2)
	var gb := Vector2(-1.35, 1.8)
	VmNato._zy_grille(k, m, 0.55, 1.3, ga.lerp(gb, 0.3), ga.lerp(gb, 0.85), 0.04, cam, 8)
	VmNato._zy_hatch(k, m, -0.65, 0.9, ga.lerp(gb, 0.3), ga.lerp(gb, 0.7), 0.04, 0.02, cam)
	# the exhaust louvres on the left side, as on the Merkava
	VehicleFittings.grille(k, m, Vector3(-1.8, 1.48, -2.1), Vector2(1.0, 0.3), Vector3(0, -PI / 2, 0), "gunmetal_w", null, 4)
	VmNato._soot(k, m, Vector3(-1.771, 1.48, -1.6), Vector3.BACK, Vector3(0.0333, 0.9994, 0), Vector3(-0.9994, 0.0333, 0), 0.85, 0.26)
	# the driver's hatch and periscopes on the superstructure front, left
	var fa := Vector2(-1.35, 1.8)
	var fb := Vector2(-0.72, roof)
	for i in 3:
		VehicleMaterials.glaze(k, VmNato._zy(k, m, -0.95 + i * 0.22, 0.16, fa.lerp(fb, 0.55), fa.lerp(fb, 0.8), 0.06, 0.03, "glass", null, false), "armor_glass", VehicleMounts.BLOCK)
	# the armoured brow welded over them, standing out of the plate so its
	# shadow falls across the prisms' heads and the blocks sit in the armour
	# (bare, they read from above as three black tiles stuck on the front),
	# and the cheeks between the blocks
	# (wrecks keep their old look)
	if not k.wreck:
		VmNato._zy(k, m, -0.73, 0.74, fa.lerp(fb, 0.82), fa.lerp(fb, 0.92), 0.13, 0.065, cam)
		for i in 4:
			VmNato._zy(k, m, -1.06 + i * 0.22, 0.04, fa.lerp(fb, 0.53), fa.lerp(fb, 0.82), 0.08, 0.04, cam, null, false)
	VehicleFittings.hatch(k, m, Vector3(-0.72, roof + 0.03, -0.3), 0.3, cam, null, 1.0, 0.06)
	# skirts and side armour: heavy panels low, the superstructure's armour
	# modules with a channel between them, stowage, tow cable
	for s: float in [-1.0, 1.0]:
		var sx: float = s * 1.82
		for i in 5:
			var z := -2.25 + i * 1.12
			VehicleEquipment.skirt(k, m, Vector3(sx, 0.93, z), Vector3(0.08, 0.62, 1.08), s, cam)
		VehicleEquipment.skirt_bow(k, m, Vector3(sx, 0.98, -3.22), Vector3(0.08, 0.55, 0.9), s, cam, null, Vector3(0.42, 0, 0))
		k._box(m, Vector3(0.1, 0.06, 6.9), Vector3(s * 1.8, 1.24, -0.02), cam)
		# The Namer's flanks are hung with heavy bolted modules in two rows,
		# the hull's band over the skirts and the superstructure's above it;
		# their thick chamfered edges and the gaps between them break up what
		# would otherwise be the biggest blank faces on the battlefield.
		for i in 5:
			var z := -0.1 + i * 0.84
			VmNato._xy_module(k, m, s, z, 0.8, Vector2(1.78, 1.24), Vector2(1.76, 1.8), 0.1, cam, Vector2i(3, 2))
			var face := VmNato._xy_module(k, m, s, z, 0.8, Vector2(1.76, 1.8), Vector2(1.66, 2.32), 0.1, cam, Vector2i(3, 2))
			if i == 1 and team >= 0:
				VmNato._stencil(k, m, VmNato._tac(rng_seed, false), 0.22, face, Vector3(0, 0, -s), Vector3(s * 0.982, 0.189, 0))
		VehicleFittings.tow_cable(k, m, [Vector3(s * 1.8, 1.4, -2.9), Vector3(s * 1.8, 1.4, -0.6)], 0.028, 0.04)
		VmNato._taillight(k, m, Vector3(s * 1.4, 1.6, 3.8))
		VmNato._shackle(k, m, Vector3(s * 0.85, 0.85, 3.6), 1.0)
		VmNato._antenna(k, m, Vector3(s * 1.45, roof, 3.4), 1.5)
		# smoke dischargers on the front roof corners
		VmNato._smoke(k, m, Vector3(s * 1.45, roof + 0.05, -0.45), s, 4, s * -0.5)
	# roof: the commander's cupola with periscopes, hatches over the troop
	# compartment, stowage at the back
	if cupola:
		VehicleMounts.cupola(k, m, Vector3(0.62, roof + 0.08, 0.15), 0.36, 0.38, 0.16, 5, -1.0, 0.5, cam)
		VehicleFittings.hatch(k, m, Vector3(0.62, roof + 0.19, 0.15), 0.32, cam, null, 1.0, 0.06)
		for s: float in [-1.0, 1.0]:
			VehicleFittings.panel_hatch(k, m, Vector3(s * 0.55, roof + 0.03, 1.55), Vector3(0.7, 0.06, 0.8), cam)
			# a non-skid walkway down each side of the roof, outboard of the
			# troop hatches
			VmNato._walkway(k, m, Vector3(s * 1.22, roof, 1.45), Vector2(0.42, 1.9))
	if stow:
		# the stowage basket standing on the roof's back
		VmNato._bustle_basket(k, m, Vector3(0, roof + 0.015, 3.0), Vector3(2.8, 0.3, 0.9), 0.0, cam)
		# (kit bags, longer than they are deep, each cinched by its strap and
		# buckled on top: in near-square places they came out as rucksacks
		# whose lids hid their straps, slumped plain blocks from the side; a
		# wreck keeps its old places)
		var place := Vector3(0.7, 0.32, 0.6) if k.wreck else Vector3(0.8, 0.32, 0.52)
		for i in 3:
			k._bag(m, place, Vector3(-0.85 + i * 0.85, roof + 0.2, 3.0), "canvas", VmNato.BAG if i != 1 else VmNato.STOW, Vector3(0, (i - 1) * 0.08, 0))
	# the rear: the big ramp with its door, hinges, steps
	VehicleDoors.leaf(k, m, Vector3(2.0, 1.55, 0.1), Vector3(0, 1.35, 3.8), cam)
	VehicleDoors.leaf(k, m, Vector3(0.62, 1.1, 0.04), Vector3(0.45, 1.4, 3.86), cam)
	VehicleDoors.lever(k, m, Vector3(0.2, 1.4, 3.88), Vector3.BACK, Vector3.DOWN, 0.12, 0.1)
	VehicleGlazing.rectangle(k, m, Vector2(0.22, 0.14), Vector3(0.45, 1.75, 3.89), Vector3.ZERO, false, null, 0.04)
	for s: float in [-1.0, 1.0]:
		VehicleDoors.hinge(k, m, Vector3(s * 0.7, 0.62, 3.78), Vector3.BACK, Vector3.RIGHT, 0.06, "gunmetal_w")
		VmNato._tube(k, m, Vector3(s * 0.95, 1.95, 3.6), Vector3(s * 0.95, 1.2, 3.84), 0.05, "steel")
		VmNato._jerry(k, m, Vector3(s * 1.4, 1.2, 3.92), Color(0.3, 0.33, 0.22), Vector3(0, PI / 2, 0))
		# stowage bins on the back's corners above the jerrycans, their lids'
		# latches facing out the back (the face leans in, so they stand into it)
		VehicleEquipment.storage(k, m, Vector3(s * 1.39, 1.98, 3.86), Vector3(0.6, 0.44, 0.27), cam, null, Vector3(0, PI, 0))
	# (on the middle module of the hull's band)
	VmNato._team_mark(k, m, team, Vector3(1.886, 1.52, 1.58), Vector3(0.02, 0.24, 0.7))
	VmNato._team_mark(k, m, team, Vector3(-1.886, 1.52, 1.58), Vector3(0.02, 0.24, 0.7))


## IFV-6c Panther: the Namer with a remote station carrying a 12.7 mm and a
## 40 mm grenade machine gun.
static func panther(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	_namer_hull(k, team, cam, true, true, rng_seed)
	VmNato._rcws(k, k.root, Vector3(-0.5, 2.32, -0.05), "both", cam, 1.15, "gmg")
	# an air-recognition panel folded on the roof between the remote station
	# and the troop hatches, clear of the cupola
	VehicleEquipment.recognition_panel(k, k.root, Vector3(-0.2, 2.322, 0.8), Vector3.ZERO, true)
	# the crew's kit across the roof between the troop hatches and the
	# stowage basket, inboard of the walkways
	VmCore.roof_kit(k, k.root, Vector3(0, 2.32, 2.25), PI / 2, Vector2(0.4, 1.3), 0, VmNato.BAG)


## CRV-6e Bobcat: the Namer as an engineering / recovery vehicle: a dozer
## blade on push arms across the nose, the recovery crane's boom folded along
## the roof, its winch, tools, and a remote .50.
static func bobcat(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	_namer_hull(k, team, cam, true, false, rng_seed)
	# the dozer blade, raised for travel: a mouldboard curved hollow toward
	# the soil (the cutting edge forward at its foot, the face sweeping back
	# and up and the top lip curling forward again, so it rolls the earth
	# ahead of it), plate joined facet to facet with its ends' edges ground
	# off; its bolted cutting edge, the push arms and the lifting rams
	var bz := -4.32
	var by := 0.28
	var face := [Vector2(-0.12, 0.0), Vector2(-0.02, 0.2), Vector2(0.06, 0.42), Vector2(0.09, 0.64), Vector2(0.06, 0.86), Vector2(-0.04, 1.0), Vector2(-0.12, 1.07)]
	for i in face.size() - 1:
		var a: Vector2 = face[i]
		var b: Vector2 = face[i + 1]
		var d := (b - a).normalized()
		var back := Vector2(d.y, -d.x) * 0.06
		if back.x < 0.0:
			back = -back
		var plate := [bz + a.x, by + a.y, bz + b.x, by + b.y, bz + b.x + back.x, by + b.y + back.y, bz + a.x + back.x, by + a.y + back.y]
		k._add(m, VehicleModels.extrude_x("nato_dozer_mb%d" % i, plate, -1.95, 1.95, 0.015), cam, null, Vector3.ZERO)
	k._box(m, Vector3(3.92, 0.1, 0.05), Vector3(0, by + 0.055, bz - 0.11), "steel", null, Vector3(0.46, 0, 0))
	for s: float in [-1.0, 1.0]:
		# the end plates across the curve's whole depth, the stiffening ribs
		# welded up its back
		k._box(m, Vector3(0.06, 1.0, 0.4), Vector3(s * 1.94, by + 0.52, bz + 0.08), cam)
		for x: float in [0.6, 1.5]:
			k._box(m, Vector3(0.06, 0.5, 0.36), Vector3(s * x, by + 0.55, bz + 0.28), "gunmetal_w")
		VmNato._beam(k, m, Vector3(s * 1.5, by + 0.35, bz + 0.25), Vector3(s * 1.55, 0.75, -2.7), 0.18, 0.16, cam)
		VehicleFrames.ram(k, m, Vector3(s * 1.1, 1.3, -3.2), Vector3(s * 1.1, by + 0.85, bz + 0.25), 0.06)
	# the crane: its slewing base on the roof's back right, the boom folded
	# forward along the right side on its luffing ram, the inner boom run out
	# onto a rest, the hook stowed at the boom's head
	var cb := Vector3(1.0, 2.32, 2.75)
	var bt := Vector3(1.0, 2.58, -0.9)
	VehicleMounts.crane(k, m, cb, cb + Vector3(0, 0.3, -0.1), bt, Vector2(0.28, 0.26), cam, null, Vector3(0.42, 0.46, 0.14), Vector3.ZERO, Vector3(0.6, 0.3, 0.7), [cb + Vector3(0.18, 0.18, -0.4), cb + Vector3(0.18, 0.3, -1.6), 0.06], bt + Vector3(0, 0, -0.75), bt + Vector3(0, 0, -0.55), Vector3(0.1, 0.2, 0.1))
	# the inner boom telescoped out of the main one: inside its box on its
	# axis, only the run-out end showing, painted as cranes' booms are
	VehicleMounts.boom(k, m, cb + Vector3(0, 0.29, -1.2), bt + Vector3(0, 0.0, -0.5), 0.2, 0.18, "paint", VmNato.GUN)
	k._box(m, Vector3(0.14, 0.14, 0.14), Vector3(1.0, 2.38, -1.0), "gunmetal_w")
	# the main winch drum at the back of the roof, tow bars and tools: the
	# greasy steel rope wound on the drum between its two dark flanges (a
	# drum cased whole in dark metal read from above as a black can)
	for fx: float in [-0.93, -0.07]:
		k._cyl(m, 0.2, 0.2, 0.04, Vector3(fx, 2.55, 2.75), Vector3(0, 0, PI / 2), "gunmetal_w", null, 12)
	# (the rope dark and greasy as a recovery winch's is: bare polished steel,
	# the drum read from above as a white can; a wreck keeps its old drum)
	if k.wreck:
		k._cyl(m, 0.17, 0.17, 0.84, Vector3(-0.5, 2.55, 2.75), Vector3(0, 0, PI / 2), "steel", Color(0.27, 0.26, 0.23), 12)
	else:
		k._cyl(m, 0.17, 0.17, 0.84, Vector3(-0.5, 2.55, 2.75), Vector3(0, 0, PI / 2), "track", Color(0.2, 0.2, 0.18), 12)
	for x: float in [-0.98, -0.02]:
		k._box(m, Vector3(0.06, 0.32, 0.36), Vector3(x, 2.48, 2.75), "gunmetal_w")
	# the pinch bar and the pick lying on the roof in their clips: a 3 cm
	# steel bar 1.8 m long, and an ash helve with its iron head across it
	# (a wreck keeps its old pair: a 10 cm beam and a plank, which read from
	# the battle camera as girders on the roof)
	if k.wreck:
		k._box(m, Vector3(0.1, 0.1, 2.0), Vector3(-1.5, 2.37, 0.9), "gunmetal_w")
		k._box(m, Vector3(0.08, 0.08, 1.4), Vector3(-1.38, 2.37, 1.0), "wood")
	else:
		k._cyl(m, 0.016, 0.016, 1.8, Vector3(-1.5, 2.338, 0.9), Vector3(PI / 2, 0, 0), "metal_dark", null, 6, false)
		k._cyl(m, 0.019, 0.023, 0.9, Vector3(-1.34, 2.343, 1.15), Vector3(PI / 2, 0, 0), "wood", null, 6, false)
		k._box(m, Vector3(0.44, 0.045, 0.05), Vector3(-1.34, 2.345, 1.62), "metal_dark", null, Vector3.ZERO, false)
		for z: float in [0.35, 1.45]:
			k._box(m, Vector3(0.26, 0.035, 0.04), Vector3(-1.42, 2.338, z), "gunmetal_w", null, Vector3.ZERO, false)
	VmNato._rcws(k, m, Vector3(-0.5, 2.32, -0.05), "hmg", cam)


## IFV-6a Cheetah: the Namer under a Marksman-style twin 35 mm turret: a large
## box with a gun on each side, the search radar on its mast at the back, the
## tracking radar in front, two four-round missile boxes.
static func cheetah(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var cam := VmNato._cam(team)
	var m := k.root
	_namer_hull(k, team, cam, false, false, rng_seed)
	var t := k._pivot(m, Vector3(0, 2.32, 0.95))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 1.15, 1.2, 0.1, "gunmetal_w", null, 20)
	var b0 := [-0.95, -1.4, 0.95, -1.4, 1.22, -1.0, 1.22, 1.5, 1.0, 1.75, -1.0, 1.75, -1.22, 1.5, -1.22, -1.0]
	var b1 := [-0.82, -1.15, 0.82, -1.15, 1.1, -0.85, 1.1, 1.4, 0.9, 1.62, -0.9, 1.62, -1.1, 1.4, -1.1, -0.85]
	k._add(t, VehicleModels.loft("nato_ch_tur", b0, b1, 0.08, 0.92, 0.05), cam, null, Vector3.ZERO)
	VmNato._weld(k, t, VmNato._seated(VmNato._rings([b0, 0.08, b1, 0.92]), 0.05), cam)
	# a 35 mm on each flank: the trunnion housing, the cradle, the long barrel
	# tapering to the muzzle velocity sensor and the brake
	var gy := 0.52
	for s: float in [-1.0, 1.0]:
		var gx: float = s * 1.42
		VehicleMounts.mantlet(k, t, Vector3(0.24, 0.42, 0.9), Vector3(s * 1.3, gy, -0.4), cam)
		# the gun's armoured housing, painted with the turret, its edges broken
		k._add(t, VehicleMounts._bevel(Vector3(0.24, 0.3, 1.1), 0.025), cam, null, Vector3(gx, gy, -0.75))
		# The gun on its own pivot at the breech, laid with all it carries. As
		# on the Gepard, the muzzle velocity sensor rides just behind the brake:
		# a drum round the barrel whose coils time each shell leaving, so the
		# fire control corrects for the next one as the barrel wears and heats.
		# Its lead runs back along the barrel's top under the clamp.
		var g := k._pivot(t, Vector3(gx, gy, -1.25))
		# the housing's front, round the recoil sleeve, elevating with the gun
		# (at rest it runs the housing on forward; laid high, it rises out of it)
		k._add(g, VehicleMounts._bevel(Vector3(0.24, 0.3, 0.46), 0.025), cam, null, Vector3(0, 0, -0.26))
		k._cyl(g, 0.085, 0.085, 0.03, Vector3(0, 0, -0.5), Vector3(PI / 2, 0, 0), "metal_dark", null, 14, false)
		var tip := VehicleWeapons.autocannon(k, g, Vector3.ZERO, Vector3(0, 0, -2.95), Vector2(0.07, 0.6), Vector2(0.046, 0.038), Vector2(0.06, 0.2))
		k._cyl(g, 0.072, 0.072, 0.3, Vector3(0, 0, -2.57), Vector3(PI / 2, 0, 0), VehicleWeapons.STEEL, null, 14)
		for z: float in [-2.425, -2.715]:
			k._cyl(g, 0.079, 0.079, 0.022, Vector3(0, 0, z), Vector3(PI / 2, 0, 0), "metal_dark", null, 14, false)
		VehicleFrames.tube(k, g, Vector3(0, 0.05, -2.42), Vector3(0, 0.054, -0.62), 0.008, "rubber", null, 6, false)
		k.gun_assembly(g, tip)
		# the ammunition feed chute and the missile box above the gun
		k._box(t, Vector3(0.18, 0.2, 0.4), Vector3(gx, gy - 0.24, -0.4), "gunmetal_w")
		# four rounds, mounted by its inboard face on the bracket
		VehicleWeapons.missile_box(k, t, Vector3(s * 1.36, 1.02, 0.55), Vector3(0.5, 0.48, 1.4), 2, 2, 0.09, cam, null, Vector3.ZERO, false, Vector3(-s, 0, 0), Vector2(0.22, 0.22))
		k._box(t, Vector3(0.08, 0.3, 0.3), Vector3(s * 1.14, 0.88, 0.55), "gunmetal_w")
		VmNato._smoke(k, t, Vector3(s * 1.12, 0.78, -1.1), s, 4, s * -0.5)
	k.mg_tip = k._tip(t, Vector3(1.42, gy, -4.22))
	# the tracking radar (a dish in a drum) on the front of the roof, the
	# optics beside it
	k._cyl(t, 0.36, 0.36, 0.3, Vector3(0, 1.08, -0.65), Vector3(PI / 2, 0, 0), cam, null, 16)
	# (the dish behind its radome: a fibreglass cover in pale grey, not the
	# black hole a bare dark disc read as; a wreck keeps the dark disc)
	k._cyl(t, 0.3, 0.3, 0.04, Vector3(0, 1.08, -0.82), Vector3(PI / 2, 0, 0), "plain_dark" if k.wreck else "plastic", (null as Variant) if k.wreck else VmCsat.RADOME, 16, false)
	VehicleMounts.sight(k, t, Vector3(-0.6, 1.05, -0.7), Vector3(0.3, 0.26, 0.3), [Rect2(Vector2(0, 0.02), Vector2(0.22, 0.14))], cam)
	# hatches, the search radar on its folding mast at the back
	VehicleFittings.hatch(k, t, Vector3(0.5, 0.95, 0.4), 0.28, cam, null, 1.0, 0.06)
	VehicleFittings.hatch(k, t, Vector3(-0.5, 0.95, 0.4), 0.28, cam, null, 1.0, 0.06)
	k._box(t, Vector3(0.5, 0.3, 0.5), Vector3(0, 1.07, 1.3), cam)
	k._cyl(t, 0.08, 0.1, 0.26, Vector3(0, 1.33, 1.3), Vector3.ZERO, "gunmetal_w", null, 10)
	var rp := k._pivot(t, Vector3(0, 1.45, 1.3))
	k._add(rp, Res.sphere(1.0, 16), cam, null, Vector3(0, 0.22, 0), Vector3(-0.3, 0, 0), Vector3(0.7, 0.26, 0.07))
	k._add(rp, Res.sphere(1.0, 16), "gunmetal_w", null, Vector3(0, 0.21, 0.03), Vector3(-0.3, 0, 0), Vector3(0.66, 0.23, 0.06))
	k._box(rp, Vector3(0.22, 0.14, 0.26), Vector3(0, 0.02, 0.1), "gunmetal_w")
	k._box(rp, Vector3(0.06, 0.3, 0.06), Vector3(0, 0.12, 0.08), "gunmetal_w")
	VmNato._antenna(k, t, Vector3(-0.8, 0.92, 1.4), 1.2)
	VmNato._team_mark(k, t, team, Vector3(1.165, 0.45, 0.5), Vector3(0.02, 0.24, 0.8))
	VmNato._team_mark(k, t, team, Vector3(-1.165, 0.45, 0.5), Vector3(0.02, 0.24, 0.8))
