class_name VmZamak
extends RefCounted
## Zamak: KamAZ-4310 6x6: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## The Zamak's axles: one at the front, two in tandem at the back.
const ZK_AXLES := [-2.45, 0.9, 2.22]


## Zamak trucks: the shared chassis and bonneted cab, then the body for
## `kind`. Rebel-captured ones (team 1) wear khaki.
static func build(k: VehicleModels, team: int, kind: String, rng_seed: int) -> void:
	var pc := VmIndep._paint(team, true)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var tarp := Color(0.37, 0.39, 0.27) if team != 1 else Color(0.5, 0.46, 0.34)
	_zamak_cab(k, team, cam, col)
	match kind:
		"zamak":
			_zamak_bed(k, cam, col, 0.55, true)
			_zamak_tilt(k, VehicleCargo.tilt_colour(k, k.root, tarp))
		"zamak_cargo":
			_zamak_bed(k, cam, col, 0.55)
			_zamak_cargo(k, tarp, rng_seed)
		"zamak_ammo":
			_zamak_bed(k, cam, col, 0.45)
			_zamak_ammo(k, tarp)
		"zamak_repair":
			_zamak_bed(k, cam, col, 0.0)
			_zamak_repair(k, cam, col)
		"zamak_medical":
			_zamak_bed(k, cam, col, 0.0)
			_zamak_medical(k, cam, col)
		"zamak_fuel":
			_zamak_fuel(k, cam, col)
		"zamak_mrl":
			_zamak_bed(k, cam, col, 0.0)
			_zamak_mrl(k, cam, col)


## KamAZ-4310 running gear and cab: ladder chassis on three axles of big
## single tyres (tandem bogie at the back), the protruding engine bonnet
## with its grille, flat-topped wings carrying round headlights, the
## squared-off cab with a split windscreen, the spare wheel upright behind it.
static func _zamak_cab(k: VehicleModels, team: int, cam: String, col: Variant) -> void:
	var m := k.root
	# chassis rails and cross members, axles with their differentials, springs
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.1, 0.08, 1.3), Vector3(s * 0.6, 0.8, -2.45), "gunmetal_w")
		k._box(m, Vector3(0.12, 0.14, 1.9), Vector3(s * 0.62, 0.78, 1.56), "gunmetal_w")
		k._cyl(m, 0.13, 0.13, 0.22, Vector3(s * 0.62, 0.84, 1.56), VmIndep.Z90, "gunmetal_w", null, 10)
		for z: Variant in ZK_AXLES:
			k._wheel(m, Vector3(s * 1.03, 0.6, z), 0.6, 0.42, cam, col)
		# mud flaps behind the front wheel and the bogie
		for z: float in [-1.78, 2.9]:
			VehicleFittings.mudflap(k, m, Vector3(s * 1.03, 0.82, z), Vector2(0.44, 0.42))
	VehicleRunningGear.frame(k, m, Vector3(0, 1.0, 0.1), 0.48, 7.2, Vector2(0.14, 0.22), [-3.3, -1.0, 0.2, 1.56, 3.55])
	for z: float in ZK_AXLES:
		VehicleRunningGear.axle(k, m, Vector3(0, 0.6, z), 1.7, 0.08)
	# the bonnet: louvres down its sides, the grille in front
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-0.6, 0.6, -3.62, -2.12, 0.08), 1.12), VmIndep._ring(VmIndep._oct(-0.5, 0.5, -3.48, -2.12, 0.14), 1.84)], "indep_zk_bonnet", 0.035), cam, col, Vector3.ZERO)
	_zamak_grille(k, m, Vector3(0, 1.48, -3.62), Vector2(0.92, 0.65), Vector3(-0.20, PI, 0), cam, col, 7)
	k._box(m, Vector3(0.9, 0.03, 0.04), Vector3(0, 1.84, -2.2), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(0.03, 0.02, 1.3), Vector3(0, 1.845, -2.85), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		VehicleBody.panel(k, m, Vector3(s * 0.57, 1.54, -2.75), Vector2(0.62, 0.42), Vector3(0, s * PI / 2, s * 0.14), cam, col, true)
		# the wing over the front wheel: flat top, raked front, a valance
		var fx: float = s * 0.93
		VehicleBody.fender(k, m, Vector3(fx, 1.42, -2.56), Vector3(0.68, 0.05, 1.12), s, cam, col, Vector3.ZERO, 0.2)
		VmIndep._plate(k, m, fx, 0.68, Vector2(-3.42, 1.02), Vector2(-3.12, 1.42), 0.05, cam, col, -0.025)
		VmIndep._plate(k, m, fx, 0.68, Vector2(-2.0, 1.42), Vector2(-1.86, 1.2), 0.05, cam, col, -0.025)
		# a round headlight on the wing's front, the sidelight on top of it
		VmIndep._round_light(k, m, Vector3(s * 0.88, 1.24, -3.34), 0.1)
		VehicleFittings.marker(k, m, Vector3(s * 1.12, 1.47, -3.0), Vector3(0.1, 0.06, 0.08), 2.0, Color(0.62, 0.45, 0.12))
	# the bumper with its tow hooks and plate
	VehicleMounts.bumper(k, m, Vector3(2.42, 0.22, 0.2), Vector3(0, 0.95, -3.72), cam, col)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.72, 0.88, -3.85), -1.0, Vector3(0.1, 0.16, 0.12), 0.05)
	VehicleMarkings.plate(k, m, Vector3(0, 0.96, -3.83), Vector2(0.5, 0.12), Vector3.FORWARD, 0.0, "", 0.02, Color(0.82, 0.8, 0.72), VehicleMarkings.PLATE_INK, false)
	# the cab: vertical lower half, the glasshouse leaning in a little
	k._add(m, VehicleModels.solid([VmIndep._ring(VmIndep._oct(-1.2, 1.2, -2.15, -0.72, 0.08), 1.22), VmIndep._ring(VmIndep._oct(-1.2, 1.2, -2.15, -0.72, 0.08), 2.0)], "indep_zk_open_cab"), cam, col, Vector3.ZERO)
	for side: float in [-1.0, 1.0]:
		VehicleDoors.rectangle(k, m, Vector3(side * 1.21, 1.63, -1.59), Vector2(0.80, 0.48), Vector3(0, side * PI / 2, 0), cam, col)
	VehicleCab.upper(k, Vector2(1.2, 1.12), Vector2(2.0, 2.72), Vector2(-2.15, -2.0), -0.76, cam, col)
	var wa := Vector2(-2.15, 2.0)
	var wb := Vector2(-2.0, 2.72)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.wiper(k, m, Vector3(s * 0.5, 2.09, -2.15), Vector3(s * 0.5, 2.39, -2.09), Vector3.RIGHT, Vector3(0, 0.2, -1), 0.38)
	VmIndep._plate(k, m, 0.0, 0.1, wa.lerp(wb, 0.05), wa.lerp(wb, 0.95), 0.035, cam, col, 0.0)
	for s: float in [-1.0, 1.0]:
		# the door's shut lines up the lower cab to the window line, the step
		# and grab handle, the mirror on its arm
		for dz: float in [-2.04, -1.13]:
			VehicleBody.seam(k, m, [Vector3(s * 1.2, 2.0, dz), Vector3(s * 1.2, 1.23, dz)], 0.01)
		VehicleFrames.step(k, m, Vector3(s * 1.12, 0.92, -1.58), Vector2(0.32, 0.44))
		k._box(m, Vector3(0.04, 0.34, 0.04), Vector3(s * 1.2, 1.1, -1.38), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleFittings.mirror(k, m, Vector3(s * 1.56, 2.22, -2.1), Vector2(0.22, 0.36), -s * 0.3, [Vector3(s * 1.23, 2.32, -2.1), Vector3(s * 1.23, 1.75, -2.1)])
		k._team_mark(m, team, Vector3(s * 1.205, 1.65, -1.6), Vector3(0.03, 0.24, 0.5))
	# the roof hatch and marker lights, an antenna on the back corner
	VehicleFittings.hatch(k, m, Vector3(0.42, 2.745, -1.35), 0.3, cam, col, 1.0, 0.05)
	for x: float in [-0.3, 0.0, 0.3]:
		VehicleFittings.marker(k, m, Vector3(x, 2.74, -1.94), Vector3(0.06, 0.05, 0.09), 2.0, Color(0.62, 0.45, 0.12))
	VmIndep._antenna(k, m, Vector3(-1.0, 2.72, -0.86), 1.6)
	# (no air-recognition panel on the cab roof: even folded and faded it was
	# the loudest patch on the truck from the battle camera, a pink or orange
	# tile; a truck's crew keeps its panel in the cab)
	# behind the cab: the spare wheel upright in its frame, the air intake,
	# the fuel tank on the left and the battery box on the right
	# (its face against the cab's back plain, as nobody sees it)
	VehicleWheels.spare(k, m, Vector3(0, 1.74, -0.5), 0.6, 0.4, VmIndep.X90, cam, col, "offroad", Vector3(0, 1.74, -0.71))
	VehicleWheels.carrier(k, m, Vector3(0, 1.74, -0.5), 0.6, 0.4, VmIndep.X90, "cradle", Vector3(0, 1.11, -0.5))
	# the air cleaner canister strapped to the cab's back, its pre-cleaner on top
	VehicleFittings.air_cleaner(k, m, Vector3(0.95, 1.85, -0.52), 0.17, 0.9, cam, col, Vector2(0.2, 0.08), Vector3.FORWARD)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.98, 0.95, -0.18), Vector3(0.52, 0.52, 0.85), -1.0, cam, col)
	# the battery box's catches face outboard, its lid hinged on the frame side
	VehicleEquipment.storage(k, m, Vector3(0.98, 0.95, -0.18), Vector3(0.6, 0.4, 0.42), cam, col, Vector3(0, -PI / 2, 0))
	# the exhaust's silencer under the right side of the cab
	VehicleFittings.silencer(k, m, Vector3(0.78, 0.8, -1.35), Vector3(0.2, 0.2, 0.6), "metal_dark")


## The KamAZ's radiator grille, placed as VehicleFittings.grille is: a pressed
## frame round `bars` deep vertical bars in the truck's paint, flat-faced and
## standing 2 cm proud of the opening, running 5 cm back into it, and the
## radiator's black core behind them, its tubes across. (The shared grille is
## an armoured louvre bank pressed at 8 cm or less over a core in the paint's
## shade: on the truck's nose that read as a fine, muddy mesh where a truck's
## grille is a few bold bars with black between them. A wreck keeps it.)
static func _zamak_grille(k: VehicleModels, p: Node3D, center: Vector3, size: Vector2, rotation: Vector3, material: String, col: Variant, bars: int) -> void:
	if k.wreck:
		VehicleFittings.grille(k, p, center, size, rotation, material, col, bars, true)
		return
	var basis := Basis.from_euler(rotation)
	var surface := VehicleSurface.plane(center, basis.x, basis.y)
	var x := size.x * 0.5
	var y := size.y * 0.5
	var cut := minf(0.035, minf(x, y) * 0.12)
	var outline := PackedVector2Array([Vector2(-x + cut, -y), Vector2(x - cut, -y), Vector2(x, -y + cut), Vector2(x, y - cut), Vector2(x - cut, y), Vector2(-x + cut, y), Vector2(-x, y - cut), Vector2(-x, -y + cut)])
	var bounds := Rect2(-x, -y, size.x, size.y)
	var rim := minf(0.025, minf(size.x, size.y) * 0.065)
	var inset := Geometry2D.offset_polygon(outline, -rim * 1.5)
	k._add(p, surface.patch(outline, -0.025, 0.012), "plain_dark", Color(0.03, 0.032, 0.03), Vector3.ZERO)
	VehicleBody.boundary(k, p, surface, outline, 0.0, rim * 0.7, true, 0, material, col)
	VehicleFittings._slats(k, p, surface, inset[0], bounds, 1, clampi(ceili(size.y / 0.055), 6, 40), 0.22, -0.012, 0.0, "gunmetal", Color(0.12, 0.13, 0.12))
	VehicleFittings._slats(k, p, surface, inset[0], bounds, 0, bars, 0.46, 0.02, 0.05, material, col, 0.0)


## The flatbed on the chassis, on its runners; `sides` > 0 gives it dropsides
## that high on five stake posts a side, a headboard and a tailgate (a flat
## deck keeps the posts' pockets). Tail lights, bumper and pintle under the back.
## `tilted`: the deck is under a canvas tilt, in its shade (see below).
static func _zamak_bed(k: VehicleModels, cam: String, col: Variant, sides: float, tilted := false) -> void:
	var m := k.root
	# (under a tilt the deck has the sky's light shut out as well as the
	# sun's, which the renderer doesn't know: lit like an open deck it read
	# bright past the rolled flap, so it's taken down as the tilt's liner is;
	# a wreck's stays as it was)
	var deck: Variant = ((col if col is Color else Color(0.46, 0.42, 0.32)) as Color).darkened(0.45) if tilted and not k.wreck else (null as Variant)
	VehicleCargo.flatbed(k, m, -0.25, 3.8, 2.5, 1.44, cam, col, sides, 5, sides + 0.25 if sides > 0.0 else 0.0, 0.0, 0.12, cam if deck != null else "", deck, Vector3(0.48, 0.14, 0.16))
	# under the back: tail lights on their brackets, the bumper bar, pintle, plate
	for s: float in [-1.0, 1.0]:
		VmIndep._light(k, m, Vector3(s * 0.98, 1.16, 3.74), 0.24, 0.1, 1.0, false, true)
	VehicleMounts.bumper(k, m, Vector3(2.0, 0.1, 0.1), Vector3(0, 0.82, 3.72), "gunmetal_w")
	VehicleMounts.hitch(k, m, Vector3(0, 0.98, 3.74), Vector3(0.14, 0.14, 0.2))
	VehicleMarkings.plate(k, m, Vector3(0, 1.18, 3.79), Vector2(0.44, 0.12), Vector3.BACK, 0.0, "", 0.02, Color(0.82, 0.8, 0.72), VehicleMarkings.PLATE_INK, false)


## Troop transport: a canvas tilt over hoops, the back flap rolled up.
static func _zamak_tilt(k: VehicleModels, tarp: Color) -> void:
	var m := k.root
	# (the hoops show as the ridges the cover sags from, and its hem is laced
	# to the bed's hooks, both the canopy's own)
	# The back: the flap rolled up under the roof over the dark inside and the
	# benches, or on some trucks let down and laced shut.
	var flap := VehicleCargo.kit(k, m, Vector3(0, 2.72, 3.72), 18)
	var shut := flap != null and not k.wreck and flap.randf() < 0.3
	VehicleCloth.canopy(k, m, [Vector2(-1.27, 1.9), Vector2(-1.27, 2.6), Vector2(-1.03, 2.88), Vector2(1.03, 2.88), Vector2(1.27, 2.6), Vector2(1.27, 1.9)], [-0.2, 0.45, 1.25, 2.05, 2.85, 3.62, 3.72], tarp, shut)
	if k.wreck:
		# (a wreck's tilt keeps its old fitted panels, and so the hoops over
		# them and the lashing bar along the bottom)
		var rib := tarp.darkened(0.18)
		for z: float in [0.45, 1.25, 2.05, 2.85, 3.62]:
			k._box(m, Vector3(2.08, 0.035, 0.07), Vector3(0, 2.895, z), "canvas_white", rib, Vector3.ZERO, false)
			for s: float in [-1.0, 1.0]:
				k._box(m, Vector3(0.035, 0.68, 0.07), Vector3(s * 1.285, 2.25, z), "canvas_white", rib, Vector3.ZERO, false)
				k._box(m, Vector3(0.035, 0.37, 0.07), Vector3(s * 1.165, 2.75, z), "canvas_white", rib, Vector3(0, 0, s * 0.69), false)
	# the hooks the cord is laced round, along the bed's top rail
	for s: float in [-1.0, 1.0]:
		if k.wreck:
			k._box(m, Vector3(0.03, 0.03, 3.9), Vector3(s * 1.285, 1.93, 1.76), "plain_dark", null, Vector3.ZERO, false)
			for i in 8:
				k._box(m, Vector3(0.02, 0.12, 0.02), Vector3(s * 1.285, 1.86, -0.05 + i * 0.52), "plain_dark", null, Vector3.ZERO, false)
		else:
			k._box(m, Vector3(0.03, 0.03, 3.9), Vector3(s * 1.285, 1.82, 1.76), "plain_dark", null, Vector3.ZERO, false)
	var back := 3.725 if not shut else 3.6
	# (past the rolled flap the tilt's own dim inside shows, and the benches
	# under it; a wreck keeps its dark board)
	if k.wreck:
		k._box(m, Vector3(2.36, 0.62, 0.02), Vector3(0, 2.27, back), "plain_dark", null, Vector3.ZERO, false)
	if not shut:
		VehicleCloth.roll(k, m, Vector3(0, 2.72, 3.76), 0.11, 2.3, VmIndep.Z90, tarp.darkened(0.1), "canvas_white")
	# The roll's ties and the shut flap's lacing straps are webbing, the dark
	# olive of the roll's own straps (a wreck's keep their old dark bars).
	var tie := tarp.darkened(0.1).darkened(0.35)
	for s: float in [-1.0, 1.0]:
		# (the board's battens: gone with it)
		if k.wreck:
			k._box(m, Vector3(0.4, 0.05, 0.03), Vector3(s * 0.8, 2.05, back + 0.005), "wood_dark", null, Vector3.ZERO, false)
		# the roll's ties, or the shut flap's lacing straps
		if k.wreck:
			if shut:
				k._box(m, Vector3(0.03, 0.82, 0.02), Vector3(s * 0.55, 2.33, 3.73), "plain_dark", null, Vector3.ZERO, false)
			else:
				k._box(m, Vector3(0.03, 0.3, 0.03), Vector3(s * 0.55, 2.57, 3.79), "plain_dark", null, Vector3.ZERO, false)
		elif shut:
			# down the flap's face from the roof bow to the tailboard
			VehicleCloth.strap(k, m, [Vector3(s * 0.55, 2.74, 3.724), Vector3(s * 0.55, 1.92, 3.724)], 0.03, tie, Vector3.RIGHT)
		else:
			# the tails left hanging from the roll's buckled straps
			var x := s * 0.69
			VehicleCloth.strap(k, m, [Vector3(x, 2.66, 3.865), Vector3(x, 2.6, 3.868), Vector3(x, 2.43, 3.85)], 0.03, tie, Vector3.RIGHT)


## The Rebels' supply truck: drums, crates, a tarpaulined pile, sacks and
## jerrycans in the open bed (laid out by seed).
static func _zamak_cargo(k: VehicleModels, tarp: Color, rng_seed: int) -> void:
	var m := k.root
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	# two oil drums at the front left, a crate stack at the front right
	var drum: Color = [Color(0.25, 0.3, 0.22), Color(0.22, 0.26, 0.32), Color(0.4, 0.2, 0.14)][rng.randi() % 3]
	for z: float in [0.15, 0.78]:
		VehicleEquipment.drum(k, m, Vector3(-0.86, 1.88, z), 0.29, 0.88, Vector3.UP, "paint", drum, Vector3(0.1, 0, 0.12), 0.0, [], 14)
	VehicleCargo.crate_stack(k, m, Vector3(0.62, 1.44, 0.22), Vector3(0.95, 0.62, 0.72), Vector3i.ONE, "wood")
	VehicleCargo.crate_stack(k, m, Vector3(0.55, 2.06, 0.25), Vector3(0.7, 0.46, 0.6), Vector3i.ONE, "wood", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), rng.randf_range(-0.2, 0.2))
	# the middle: a pile under a tarpaulin, lashed down
	VehicleCloth.load_cover(k, Vector3(0, 1.44, 1.825), Vector3(2.4, 0.94, 1.53), tarp)
	# the back: crates, sacks and jerrycans
	VehicleCargo.crate_stack(k, m, Vector3(-0.62, 1.44, 3.1), Vector3(0.82, 0.56, 0.58), Vector3i.ONE, "wood", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), rng.randf_range(-0.12, 0.12))
	VehicleCargo.crate_stack(k, m, Vector3(-0.6, 2.0, 3.05), Vector3(0.6, 0.4, 0.5), Vector3i.ONE, "wood_dark", null, 0.0, [], 0.12, Color(0.28, 0.26, 0.2), rng.randf_range(-0.3, 0.3))
	# (grain sacks: woven bags filled soft, slumped one on another, their
	# sewn ends pinched; square boxes in their place read as crates)
	for i in 3:
		var sack := Vector3(0.5, 1.555 + i * 0.19, 2.95 + (i % 2) * 0.12)
		var turn := rng.randf_range(-0.4, 0.4)
		if k.wreck:
			k._add(m, VehicleCloth._shell(Vector3(0.55, 0.24, 0.36)), "canvas_white", Color(0.56, 0.5, 0.38).darkened(0.04 * i), sack, Vector3(0, turn, 0.04 * (i - 1)))
			var tie := Basis.from_euler(Vector3(0, turn, 0)) * Vector3(0.3, 0, 0)
			k._add(m, VehicleCloth._shell(Vector3(0.07, 0.1, 0.16)), "canvas_white", Color(0.5, 0.45, 0.33), sack + tie, Vector3(0, turn, 0))
		else:
			# (the sandbag's sack, a grain sack's size: rounded at its closed
			# end, its mouth tied off with an ear of cloth past the tie)
			k._add(m, VehicleCloth._sack(1 + 2 * (i % 2)), "canvas_white", Color(0.56, 0.5, 0.38).darkened(0.04 * i), sack - Vector3(0, 0.12, 0), Vector3(0, turn, 0.04 * (i - 1)), Vector3(1.1, 1.75, 1.3))
	# (three cans stood broad face to broad face against the tailgate, as a
	# crew packs them so they can't fall over: 17 cm thick, 5 cm apart; a
	# wreck's stand where they always stood)
	for i in 3:
		VmIndep._jerrycan(k, m, Vector3(0.38 + i * 0.22, 1.44, 3.55), Color(0.3, 0.33, 0.23), PI / 2 if k.wreck else 0.0)


## Ammunition: palletised crates in stacks, strapped down, the front ones
## under a tarpaulin.
static func _zamak_ammo(k: VehicleModels, tarp: Color) -> void:
	var m := k.root
	var box := Color(0.3, 0.33, 0.22)
	for row in 3:
		var z := 0.4 + row * 1.13
		for s: float in [-1.0, 1.0]:
			var x: float = s * 0.6
			if row == 0:
				VehicleCargo.pallet(k, m, Vector3(x, 1.44, z), Vector2(1.05, 0.98))
				continue
			# three layers of boxes on the pallet, strapped twice, a stencilled
			# label on the outboard face
			VehicleCargo.crate_stack(k, m, Vector3(x, 1.44, z), Vector3(1.05, 0.82, 0.98), Vector3i(1, 3, 1), "paint", box, 0.1, [-0.25, 0.25], 0.0)
			k._box(m, Vector3(0.012, 0.05, 0.4), Vector3(x + s * 0.505, 1.66, z), "paint", Color(0.6, 0.52, 0.2), Vector3.ZERO, false)
	# the front stacks under a tarp, its rolled edge
	VehicleCloth.load_cover(k, Vector3(0, 1.54, 0.37), Vector3(2.46, 0.78, 1.18), tarp, false)
	k._cyl(m, 0.08, 0.08, 0.5, Vector3(1.0, 1.7, 3.5), Vector3.ZERO, "paint", Color(0.5, 0.12, 0.08), 10)


## A box body (kung) on the bed, z0..z1: chamfered corners and roof edge, its
## rails, roof vents and clearance markers. The sides stay plain for each
## body's windows, doors and lockers; any rear door is the body's own.
## (`_key` named the old lofted body's mesh; the shelter keys its own.)
static func _zamak_box(k: VehicleModels, cam: String, col: Variant, z0: float, z1: float, _key: String) -> void:
	VehicleCargo.shelter(k, k.root, z0, z1, 2.48, 1.44, 2.98, cam, col, Rect2(), 0, 0, 0.06, 0.06)


## Workshop truck: the box body with windows and a side door, a ladder up
## the back, the knuckle crane, generator and gas bottles on the open deck
## behind it.
static func _zamak_repair(k: VehicleModels, cam: String, col: Variant) -> void:
	var m := k.root
	_zamak_box(k, cam, col, -0.2, 2.85, "indep_zk_shop")
	for s: float in [-1.0, 1.0]:
		for z: float in [0.35, 1.5]:
			VehicleGlazing.rectangle(k, m, Vector2(0.62, 0.42), Vector3(s * 1.245, 2.35, z), Vector3(0, PI / 2, 0), false, null, 0.03)
			k._box(m, Vector3(0.05, 0.05, 0.7), Vector3(s * 1.25, 2.6, z), "gunmetal_w", null, Vector3.ZERO, false)
	# the side door on the right, hinged at its front edge, with its fold-down
	# step; a shuttered locker on the left
	VehicleCargo.body_door(k, m, Vector3(1.24, 2.15, 2.36), Vector2(0.72, 1.32), Vector3.RIGHT, 1, cam, col)
	VehicleFrames.step(k, m, Vector3(1.38, 1.3, 2.36), Vector2(0.36, 0.6), Vector3.ZERO, "gunmetal_w", null)
	# (braced from under its outer edge up to the body's bottom rail: alone it
	# stuck out from under the floor like a shelf)
	for z: float in ([] if k.wreck else [2.1, 2.62]):
		VehicleFrames.beam(k, m, Vector3(1.5, 1.285, z), Vector3(1.245, 1.45, z), 0.012, 0.04, "gunmetal_w")
	VehicleCargo.roller_shutter(k, m, Vector3(-1.24, 1.85, 2.35), Vector2(0.9, 0.7), Vector3.LEFT, cam, col)
	# a ladder from the open deck up the back of the body, over the roof edge
	VehicleCargo.rung_ladder(k, m, Vector3(-0.9, 1.44, 2.85), 3.23, Vector3.BACK, 0.3)
	# the crane on the deck: slewing ring, column, the boom folded forward
	# over the roof from its heel at the column's top, its luffing ram and
	# the hook hung under the boom's end. The column stands tall enough that
	# the folded boom clears the body's roof (2.98) and rear edge, and the ram
	# runs from the column's face up to the boom behind the body.
	var bc := Vector3(0.6, 3.24, 2.3)
	var ba := Basis.from_euler(Vector3(0.2, 0, 0)).z * 1.15
	VehicleMounts.crane(k, m, Vector3(0.6, 1.44, 3.35), bc + ba, bc - ba, Vector2(0.2, 0.22), cam, col, Vector3(0.26, 0.28, 0.24), Vector3.ZERO, Vector3(0.26, 1.37, 0.28), [Vector3(0.6, 2.62, 3.2), Vector3(0.6, 3.0, 2.93), 0.05], Vector3(0.6, 3.23, 1.08), Vector3.INF, Vector3(0.1, 0.24, 0.12), Color(0.6, 0.48, 0.12))
	# the generator with its cooling louvres, the gas bottles racked by the
	# bed's edge
	k._box(m, Vector3(0.75, 0.62, 0.5), Vector3(-0.42, 1.75, 3.45), "paint", Color(0.27, 0.3, 0.22))
	VehicleFittings.grille(k, m, Vector3(-0.5, 1.78, 3.705), Vector2(0.48, 0.4), Vector3.ZERO, "gunmetal_w", null, 4, true)
	VehicleEquipment.gas_bottle(k, m, [Vector3(-1.02, 1.97, 3.2), Vector3(-1.02, 1.97, 3.46)], 0.11, 1.05, [Color(0.42, 0.2, 0.14), Color(0.22, 0.27, 0.32)], Vector3.LEFT)


## Field ambulance: the box body with red crosses on white on both sides,
## the back doors and the roof; frosted windows, a step, an awning rolled up.
static func _zamak_medical(k: VehicleModels, cam: String, col: Variant) -> void:
	var m := k.root
	_zamak_box(k, cam, col, -0.2, 3.72, "indep_zk_med")
	# The red crosses are painted on white panels on the body, and stay on a
	# wreck.
	var white := Color(0.84, 0.83, 0.78)
	var red := Color(0.62, 0.08, 0.07)
	for s: float in [-1.0, 1.0]:
		VehicleMarkings.cross(k, m, Vector3(s * 1.252, 2.2, 1.95), Vector2(0.92, 0.92), Vector3(0, s * PI / 2, 0), white, red, 0.761, 0.239, 0.02, "paint", false, false)
		for z: float in [0.4, 3.15]:
			VehicleGlazing.rectangle(k, m, Vector2(0.6, 0.34), Vector3(s * 1.245, 2.4, z), Vector3(0, PI / 2, 0), false, null, 0.03)
	# the roof: a white panel with its cross, the rolled awning
	VehicleMarkings.cross(k, m, Vector3(0.2, 2.99, 1.9), Vector2(1.3, 1.3), Vector3(-PI / 2, 0, 0), white, red, 0.769, 0.231, 0.02, "paint", false, false)
	VehicleCloth.roll(k, m, Vector3(1.2, 2.84, 1.76), 0.09, 3.3, VmIndep.X90, Color(0.4, 0.4, 0.3))
	# the back: two doors with the cross across them, two steps hung under them
	VehicleCargo.body_door(k, m, Vector3(0, 2.15, 3.72), Vector2(2.0, 1.3), Vector3.BACK, 2, cam, col)
	VehicleMarkings.cross(k, m, Vector3(0, 2.25, 3.735), Vector2(0.8, 0.8), Vector3.ZERO, white, red, 0.75, 0.225, 0.02, "paint", false, false)
	VehicleFrames.step(k, m, Vector3(0, 1.28, 3.9), Vector2(0.9, 0.22), Vector3.ZERO, "gunmetal_w")
	VehicleFrames.step(k, m, Vector3(0, 1.02, 3.96), Vector2(0.9, 0.22), Vector3.ZERO, "gunmetal_w")
	# (their stringers lean in to the body's bottom rail and hang from it:
	# stopped short under the upper tread, the pair floated behind the box)
	for s: float in [-1.0, 1.0]:
		if k.wreck:
			k._box(m, Vector3(0.04, 0.36, 0.04), Vector3(s * 0.45, 1.15, 3.93), "gunmetal_w", null, Vector3.ZERO, false)
		else:
			VehicleFrames.beam(k, m, Vector3(s * 0.465, 0.97, 3.99), Vector3(s * 0.465, 1.46, 3.74), 0.03, 0.04, "gunmetal_w", null, false)


## Fuel tanker: the elliptical tank on its saddles with dished ends, manholes
## and a walkway on top, the pump cabinet behind with a hose reel, a ladder,
## hazard placards.
static func _zamak_fuel(k: VehicleModels, cam: String, col: Variant) -> void:
	var m := k.root
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.16, 0.14, 4.0), Vector3(s * 0.48, 1.19, 1.775), "gunmetal_w")
	for z: float in [0.25, 1.5, 2.75]:
		k._box(m, Vector3(1.8, 0.2, 0.2), Vector3(0, 1.32, z), cam, col)
	VehicleEquipment.vessel(k, m, Vector3(0, 2.02, 1.5), Vector3(2.34, 1.44, 3.42), [-1.2, 0.0, 1.2], cam, col, false)
	# on top: the walkway beside the two manholes, fold-down rails either side
	VehicleEquipment.tanker_top(k, m, Vector3(0, 2.02, 1.5), Vector3(2.34, 1.44, 3.42), cam, col, Vector3(0.36, 2.9, -0.42), [0.75, 2.25], Vector2(0.62, 0.14), 0.22)
	for s: float in [-1.0, 1.0]:
		# hazard placards and the fire extinguisher by the cabinet
		k._box(m, Vector3(0.02, 0.32, 0.42), Vector3(s * 1.17, 2.02, 1.5), "paint", Color(0.7, 0.42, 0.12), Vector3.ZERO, false)
		k._cyl(m, 0.08, 0.08, 0.45, Vector3(s * 1.2, 1.75, 3.25), Vector3.ZERO, "paint", Color(0.5, 0.1, 0.08), 10)
	# the pump cabinet at the back: louvred doors over the outlets, a hazard
	# placard on the left leaf, the hose reel on top, and a ladder up its back
	# by the left leaf's hinges, clear of them and of the outlets
	VehicleEquipment.pump_cabinet(k, m, Vector3(0, 1.88, 3.48), Vector3(2.3, 1.05, 0.62), Vector3.BACK, cam, col)
	k._box(m, Vector3(0.34, 0.3, 0.02), Vector3(-0.62, 1.9, 3.82), "paint", Color(0.7, 0.42, 0.12), Vector3.ZERO, false)
	k._box(m, Vector3(1.2, 0.06, 0.5), Vector3(0.45, 2.43, 3.48), "gunmetal_w")
	VehicleFrames.hose_reel(k, m, Vector3(0.45, 2.7, 3.48), 0.26, 0.52)
	VehicleCargo.rung_ladder(k, m, Vector3(-0.95, 1.325, 3.79), 2.575, Vector3.BACK, 0.28)
	# under the back: tail lights, bumper, pintle
	for s: float in [-1.0, 1.0]:
		VmIndep._light(k, m, Vector3(s * 0.98, 1.16, 3.74), 0.24, 0.1, 1.0, false, true)
	VehicleMounts.bumper(k, m, Vector3(2.0, 0.1, 0.1), Vector3(0, 0.82, 3.72), "gunmetal_w")
	VehicleMounts.hitch(k, m, Vector3(0, 0.98, 3.74), Vector3(0.14, 0.14, 0.2))


## The MRL: a flat deck carrying the 12-cell launcher pod on a traversing
## turntable (k.turret), the pod hinged at its back (k.elev) and resting
## level, pointing forward over the cab; stabiliser jacks at the back.
static func _zamak_mrl(k: VehicleModels, cam: String, col: Variant) -> void:
	var m := k.root
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.14, 4.05), Vector3(s * 1.225, 1.51, 1.775), cam, col)
		# stabiliser jacks behind the rear wheels, raised
		k._box(m, Vector3(0.18, 0.4, 0.22), Vector3(s * 1.08, 1.05, 3.5), cam, col)
		k._cyl(m, 0.06, 0.06, 0.45, Vector3(s * 1.08, 0.78, 3.5), Vector3.ZERO, "steel", null, 8)
		k._box(m, Vector3(0.3, 0.05, 0.3), Vector3(s * 1.08, 0.55, 3.5), "gunmetal_w")
	# the fire-control and reload boxes at the front of the deck
	k._box(m, Vector3(2.3, 0.5, 0.5), Vector3(0, 1.69, 0.1), cam, col)
	k._box(m, Vector3(2.32, 0.03, 0.02), Vector3(0, 1.8, -0.155), "gunmetal_w", null, Vector3.ZERO, false)
	k._box(m, Vector3(0.6, 0.3, 0.02), Vector3(-0.6, 1.66, -0.155), cam, col)
	# the turntable and its trunnion brackets
	var t := k._pivot(m, Vector3(0, 1.44, 2.45))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.05, 0), 0.82, 0.84, 0.1, "gunmetal_w", null, 20)
	k._cyl(t, 0.72, 0.76, 0.24, Vector3(0, 0.22, 0), Vector3.ZERO, cam, col, 20)
	for s: float in [-1.0, 1.0]:
		k._box(t, Vector3(0.14, 0.62, 0.62), Vector3(s * 0.84, 0.5, 0.4), cam, col)
		k._cyl(t, 0.1, 0.1, 0.2, Vector3(s * 0.84, 0.72, 0.62), VmIndep.Z90, "gunmetal_w", null, 10)
	# the elevating ram's base on the turntable
	k._box(t, Vector3(0.3, 0.22, 0.4), Vector3(0, 0.42, -0.45), "gunmetal_w")
	# the pod: twelve cells, three rows of four, in the face on its end
	# frame; its frame bands and the rear cover
	var e := k._pivot(t, Vector3(0, 0.72, 0.62))
	k.elev = e
	k._box(e, Vector3(1.48, 0.96, 3.05), Vector3(0, 0.42, -1.4), cam, col)
	for bz: float in [-0.3, -1.4, -2.5]:
		k._box(e, Vector3(1.52, 1.0, 0.07), Vector3(0, 0.42, bz), "gunmetal_w")
	VehicleWeapons.missile_face(k, e, Vector3(0, 0.42, -2.95), Vector2(1.5, 0.98), 3, 4, 0.115, "gunmetal_w", null, Vector3.ZERO, false, Vector2(0.34, 0.28), 0.06)
	k._box(e, Vector3(1.44, 0.9, 0.04), Vector3(0, 0.42, 0.13), "plain_dark")
	k._box(e, Vector3(0.3, 0.2, 0.4), Vector3(0.82, 0.3, -0.8), "gunmetal_w")
	k._box(e, Vector3(0.2, 0.3, 0.2), Vector3(0, 0.0, -2.4), "gunmetal_w")
	k.gun_tip = k._tip(e, Vector3(0, 0.42, -3.0))
