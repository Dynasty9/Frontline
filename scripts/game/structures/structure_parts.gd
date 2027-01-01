class_name StructureParts
extends RefCounted
## A structure's parts: the boxes that give cover, block movement and
## collide, by kind (BUILDERS). Each builder fills `st.parts` with part()
## dictionaries; a kind with no builder has none (a roof, a net, a minefield).
## How the kind looks is StructureModels'.


## Each kind's parts builder. A kind not here has no parts.
static var BUILDERS := {
	StructureKind.LOW_WALL: StructureParts.low_wall,
	StructureKind.TALL_WALL: StructureParts.tall_wall,
	StructureKind.CHURCH: StructureParts.church,
	StructureKind.CLOCKTOWER: StructureParts.clocktower,
	StructureKind.WATER_TOWER: StructureParts.water_tower,
	StructureKind.ROOF_LADDER: StructureParts.roof_ladder,
	StructureKind.RADAR: StructureParts.radar,
	StructureKind.HOUSE_WALL: StructureParts.house_wall,
	StructureKind.BLOCK_HOUSE: StructureParts.block_house,
	StructureKind.FLOOR: StructureParts.floor_slab,
	StructureKind.DOCK: StructureParts.dock,
	StructureKind.BRIDGE: StructureParts.bridge,
	StructureKind.RUBBLE: StructureParts.rubble,
	StructureKind.CRATES: StructureParts.crates,
	StructureKind.CAR: StructureParts.car,
	StructureKind.WRECK: StructureParts.wreck,
	StructureKind.TREE: StructureParts.tree,
	StructureKind.FOB: StructureParts.fob,
	StructureKind.TOWN: StructureParts.town,
	StructureKind.BARRACKS: StructureParts.barracks,
	StructureKind.FACTORY: StructureParts.factory,
	StructureKind.MEDIC_TENT: StructureParts.medic_tent,
	StructureKind.RESEARCH: StructureParts.research,
	StructureKind.DEPOT: StructureParts.depot,
	StructureKind.SANDBAGS: StructureParts.sandbags,
	StructureKind.CONCRETE_WALL: StructureParts.concrete_wall,
	StructureKind.HESCO: StructureParts.hesco,
	StructureKind.BARRICADE: StructureParts.barricade,
	StructureKind.AMMO_CACHE: StructureParts.ammo_cache,
	StructureKind.TRENCH: StructureParts.trench,
	StructureKind.WIRE: StructureParts.wire,
	StructureKind.TANK_TRAP: StructureParts.tank_trap,
	StructureKind.MG_NEST: StructureParts.mg_nest,
	StructureKind.WATCHTOWER: StructureParts.watchtower,
	StructureKind.HMG_NEST: StructureParts.hmg_nest,
	StructureKind.MORTAR_PIT: StructureParts.mortar_pit,
	StructureKind.AT_POST: StructureParts.at_post,
	StructureKind.BUNKER: StructureParts.bunker,
}


## Fills st.parts for its kind.
static func build(st: Structure) -> void:
	st.parts = []
	var builder: Callable = BUILDERS.get(st.skind, Callable())
	if builder.is_valid():
		builder.call(st)


## One part: a box at p (size s), how it blocks men (nav) and vehicles (veh),
## whether it's cover and collides, its colour, its turn about y.
static func part(p: Vector3, s: Vector3, nav: int, veh: int, cover := true, col := true, color := Structure.C_STONE, r := 0.0) -> Dictionary:
	return {"p": p, "s": s, "nav": nav, "veh": veh, "cover": cover, "col": col, "color": color, "r": r}


static func low_wall(st: Structure) -> void:
	var c: Color = [Structure.C_STONE, Color(0.2, 0.29, 0.13), Color(0.58, 0.37, 0.28)][st.variant % 3]
	var h := (st.size.y if st.size.y > 0.2 else 1.0) if st.variant % 3 != 1 else 1.15
	st.parts = [part(Vector3(0, h * 0.5, 0), Vector3(st.size.x, h, 0.5 if st.variant % 3 != 1 else 0.9), Nav.LOW, Nav.LOW, true, true, c)]


static func tall_wall(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.3, 0), Vector3(st.size.x, 2.6, 0.5), Nav.SOLID, Nav.LOW, true, true, Structure.C_CONCRETE)]


static func water_tower(st: Structure) -> void:
	# the tank (the legs are thin: the piers are what's in the way on the ground)
	var tb := Vantage.WATER_CATWALK - 0.2
	st.parts = [part(Vector3(0, tb + 1.7, 0), Vector3(4.2, 3.6, 4.2), Nav.FREE, Nav.FREE, false, true, Structure.C_STEEL)]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(sx * BuildingLandmarks.WATER_FOOT, 0.35, sz * BuildingLandmarks.WATER_FOOT), Vector3(0.8, 0.7, 0.8), Nav.SOLID, Nav.SOLID, true, true, Structure.C_CONCRETE))


## A building nobody goes into: one block (BuildingCoastTown).
static func block_house(st: Structure) -> void:
	st.parts = [part(Vector3(0, st.size.y * 0.5, 0), st.size, Nav.SOLID, Nav.SOLID, true, true, BuildingCoastTown.PAINTS[st.variant % BuildingCoastTown.STYLE % BuildingCoastTown.PAINTS.size()])]


static func roof_ladder(st: Structure) -> void:
	# a flat roof's parapet, to fight from behind (the roof itself is
	# looks only; Vantage); the ladder's too thin to stop anything
	var ph := 0.65
	var y := st.size.y + 0.2 + ph * 0.5
	for e: float in [-1.0, 1.0]:
		st.parts.append(part(Vector3(0, y, e * (st.size.z * 0.5 - 0.04)), Vector3(st.size.x, ph, 0.18), Nav.FREE, Nav.FREE, false, true, Structure.C_STONE))
		st.parts.append(part(Vector3(e * (st.size.x * 0.5 - 0.04), y, 0), Vector3(0.18, ph, st.size.z), Nav.FREE, Nav.FREE, false, true, Structure.C_STONE))


static func radar(st: Structure) -> void:
	# the deck and the shelter on it, the piers its legs stand on
	var deck := Vantage.RADAR_DECK
	var hut := Vantage.RADAR_HUT
	st.parts = [part(Vector3(0, deck - 0.08, 0), Vector3(Vantage.RADAR_HALF * 2.0, 0.16, Vantage.RADAR_HALF * 2.0), Nav.FREE, Nav.FREE, false, true, Structure.C_STEEL),
		part(Vector3(0, deck + hut.y * 0.5, 0), hut, Nav.FREE, Nav.FREE, false, true, Structure.C_STEEL)]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(sx * Vantage.RADAR_FOOT, 0.35, sz * Vantage.RADAR_FOOT), Vector3(0.8, 0.7, 0.8), Nav.SOLID, Nav.SOLID, true, true, Structure.C_CONCRETE))


static func floor_slab(st: Structure) -> void:
	# (a ruin's tiles under the ash and soot of the fire)
	st.parts = [part(Vector3(0, 0.03, 0), Vector3(st.size.x, 0.06, st.size.z), Nav.FREE, Nav.FREE, false, false, Color(0.2, 0.195, 0.188) if st.variant == 1 else Color(0.45, 0.42, 0.38))]


static func dock(st: Structure) -> void:
	# the boat shed over the slipway on the left (see DockModel); the
	# jetty runs out over the water in front
	st.parts = [part(Vector3(-st.size.x * 0.5 + 2.9, 1.85, 0.35), Vector3(4.9, 3.7, st.size.z - 1.3), Nav.SOLID, Nav.SOLID, true, true, Structure.C_STEEL)]


static func rubble(st: Structure) -> void:
	st.parts = [
		part(Vector3(0, 0.35, 0), Vector3(st.size.x, 0.7, maxf(1.0, st.size.z)), Nav.LOW, Nav.FREE, true, true, Color(0.52, 0.49, 0.44)),
		part(Vector3(st.size.x * 0.15, 0.6, 0.1), Vector3(st.size.x * 0.45, 1.0, 0.8), Nav.LOW, Nav.FREE, true, true, Color(0.48, 0.45, 0.4), 0.3),
	]


static func crates(st: Structure) -> void:
	if st.variant == 0:
		st.parts = [part(Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2), Nav.LOW, Nav.LOW, true, true, Structure.C_WOOD)]
	else:
		st.parts = [
			part(Vector3(0, 0.6, 0), Vector3(2.5, 1.2, 1.25), Nav.SOLID, Nav.LOW, true, true, Structure.C_WOOD),
			part(Vector3(-0.6, 1.8, 0), Vector3(1.2, 1.2, 1.2), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD.darkened(0.1), 0.15),
		]


static func car(st: Structure) -> void:
	var c: Color = Structure.CAR_COLORS[st._car_kind()]
	st.parts = [
		part(Vector3(0, 0.55, 0), Vector3(1.8, 0.8, 4.2), Nav.SOLID, Nav.LOW, true, true, c),
		part(Vector3(0, 1.18, 0.25), Vector3(1.6, 0.5, 2.1), Nav.FREE, Nav.FREE, false, true, c.darkened(0.15)),
	]


const ON_ITS_SIDE := 0.9  # (radians) rolled over this far, a wreck lies on its side


static func wreck(st: Structure) -> void:
	var ws := st.size if st.size != Vector3.ONE else Vector3(3.4, 2.0, 6.2)
	if absf(st.tilt.y) > ON_ITS_SIDE:
		# (no taller than the hull is wide, less what has gone into the ground:
		# standing as tall as she flew, she held broken brick up in the air)
		var tall := maxf(ws.x * 0.8 * absf(sin(st.tilt.y)) - float(st.wreck_finish.get("dug", 0.25)), 0.8)
		st.parts = [part(Vector3(0, tall * 0.5, 0), Vector3(ws.x, tall, ws.z * 0.8), Nav.SOLID, Nav.SOLID, true, true, Color(0.18, 0.17, 0.16))]
		return
	st.parts = [
		part(Vector3(0, ws.y * 0.375, 0), Vector3(ws.x, ws.y * 0.75, ws.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.18, 0.17, 0.16)),
		part(Vector3(0, ws.y * 0.92, ws.z * 0.05), Vector3(ws.x * 0.65, ws.y * 0.35, ws.z * 0.42), Nav.FREE, Nav.FREE, false, true, Color(0.2, 0.19, 0.17), 0.4),
	]


static func tree(st: Structure) -> void:
	st.parts = [part(Vector3(0, 2.5, 0), Vector3(0.5, 5.0, 0.5), Nav.SOLID, Nav.LOW, true, true, Color(0.32, 0.24, 0.16))]


static func fob(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.2, 0), Vector3(4.6, 2.4, 4.6), Nav.SOLID, Nav.SOLID, true, true, Structure.C_SAND)]
	for s: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(side * 4.0, 0.5, s * 6.3), Vector3(4.6, 1.0, 0.9), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND))
			st.parts.append(part(Vector3(s * 6.3, 0.5, side * 4.0), Vector3(0.9, 1.0, 4.6), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND))


static func town(st: Structure) -> void:
	# the supply dump by the street: stores stacked on pallets, a row of
	# fuel drums (chest-high cover both); the front (-z) faces the road
	st.parts = [
		part(Vector3(0.55, 0.62, 0.35), Vector3(2.3, 1.24, 1.4), Nav.SOLID, Nav.SOLID, true, true, Structure.C_WOOD),
		part(Vector3(0.85, 1.7, 0.4), Vector3(1.3, 0.9, 1.1), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD),
		part(Vector3(-1.15, 0.45, 0.2), Vector3(1.2, 0.9, 1.7), Nav.SOLID, Nav.SOLID, true, true, Structure.C_STEEL),
	]


static func barracks(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.5, 0), Vector3(st.size.x, 3.0, st.size.z), Nav.SOLID, Nav.SOLID, true, true, Structure.C_OLIVE)]


static func factory(st: Structure) -> void:
	st.parts = [part(Vector3(0, 2.5, 0), Vector3(st.size.x, 5.0, st.size.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.45, 0.46, 0.44))]


static func medic_tent(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.3, 0), Vector3(st.size.x, 2.6, st.size.z), Nav.SOLID, Nav.SOLID, true, true, Color(0.4, 0.41, 0.31))]


static func research(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.6, 0), Vector3(st.size.x, 3.2, st.size.z), Nav.SOLID, Nav.SOLID, true, true, ResearchPost.WALL)]


static func depot(st: Structure) -> void:
	st.parts = [
		part(Vector3(-5, 1.3, 0), Vector3(6, 2.6, 2.5), Nav.SOLID, Nav.SOLID, true, true, Color(0.55, 0.3, 0.2)),
		part(Vector3(5, 1.3, -1), Vector3(6, 2.6, 2.5), Nav.SOLID, Nav.SOLID, true, true, Color(0.25, 0.4, 0.35)),
		part(Vector3(0, 1.5, 3.5), Vector3(5, 3.0, 4), Nav.SOLID, Nav.SOLID, true, true, Structure.C_CONCRETE),
	]


static func sandbags(st: Structure) -> void:
	st.parts = [part(Vector3(0, 0.5, 0), Vector3(st.size.x, 1.0, 0.9), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND)]


static func concrete_wall(st: Structure) -> void:
	st.parts = [part(Vector3(0, 1.3, 0), Vector3(st.size.x, 2.6, 0.6), Nav.SOLID, Nav.LOW, true, true, Structure.C_CONCRETE)]


static func hesco(st: Structure) -> void:
	# earth-filled cells, chest high and a metre thick: a man scrambles
	# over, a vehicle doesn't
	st.parts = [part(Vector3(0, 0.685, 0), Vector3(st.size.x, 1.37, 1.06), Nav.LOW, Nav.SOLID, true, true, Structure.C_SAND)]


static func barricade(st: Structure) -> void:
	# drums, tyres and scrap, chest high; a tank shoves it aside
	st.parts = [part(Vector3(0, 0.6, 0), Vector3(st.size.x, 1.2, 0.9), Nav.LOW, Nav.LOW, true, true, Structure.C_STEEL)]


static func ammo_cache(st: Structure) -> void:
	# the stacks of stores on their pallets, the sacks along the front
	st.parts = [
		part(Vector3(0, 0.6, 0.15), Vector3(2.5, 1.2, 1.1), Nav.SOLID, Nav.SOLID, true, true, Structure.C_WOOD),
		part(Vector3(0, 0.2, -0.95), Vector3(2.6, 0.4, 0.42), Nav.LOW, Nav.LOW, false, true, Structure.C_SAND),
	]


static func wire(st: Structure) -> void:
	st.parts = [part(Vector3(0, 0.45, 0), Vector3(st.size.x, 0.9, 1.2), Nav.SLOW, Nav.FREE, false, false, Color(0.4, 0.4, 0.4))]


static func tank_trap(st: Structure) -> void:
	st.parts = [part(Vector3(0, 0.6, 0), Vector3(1.8, 1.2, 1.8), Nav.FREE, Nav.SOLID, false, false, Structure.C_STEEL)]


static func mg_nest(st: Structure) -> void:
	if st.variant == 1:
		st.parts = trench_bay()
	else:
		st.parts = [
			part(Vector3(0, 0.43, -1.7), Vector3(3.8, 0.86, 0.8), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
			part(Vector3(-1.7, 0.5, -0.4), Vector3(0.8, 1.0, 2.0), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
			part(Vector3(1.7, 0.5, -0.4), Vector3(0.8, 1.0, 2.0), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
		]


static func hmg_nest(st: Structure) -> void:
	if st.variant == 1:
		st.parts = trench_bay()
	else:
		st.parts = [
			part(Vector3(0, 0.44, -1.85), Vector3(4.2, 0.88, 0.9), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
			part(Vector3(-1.85, 0.55, -0.5), Vector3(0.9, 1.1, 1.9), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
			part(Vector3(1.85, 0.55, -0.5), Vector3(0.9, 1.1, 1.9), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
		]


static func mortar_pit(st: Structure) -> void:
	for i in 5:
		var a := -PI * 0.75 + i * PI * 0.375
		var c := Vector3(sin(a), 0, -cos(a)) * 2.0
		st.parts.append(part(Vector3(c.x, 0.4, c.z), Vector3(1.7, 0.8, 0.8), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND, -a))


static func at_post(st: Structure) -> void:
	st.parts = [
		part(Vector3(0, 0.45, -1.5), Vector3(3.6, 0.9, 0.8), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
		part(Vector3(-1.6, 0.45, -0.5), Vector3(0.7, 0.9, 1.4), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
	]




## A church tower's parts (cover, collision, pathing): see BUILDERS.
static func church(st: Structure) -> void:
	var length := st.size.x
	# a parish church's west tower (its nave and chancel are house walls,
	# floors and roofs: see MapGen._church): its ground stage the west
	# porch - walls north, south and west, the west doorway open, the
	# nave's west door at its east side - and above it solid
	var tc := Color(0.6, 0.58, 0.53)
	var hw := length * 0.5
	var wt := ChurchModel.TOWER_WALL
	var dw := ChurchModel.WEST_DOOR
	var stage := ChurchModel.STAGE
	var pw := hw - wt - dw * 0.5
	st.parts = []
	for sx: float in [-1.0, 1.0]:
		st.parts.append(part(Vector3(sx * (hw - wt * 0.5), stage * 0.5, 0), Vector3(wt, stage, st.size.z), Nav.SOLID, Nav.SOLID, true, true, tc))
		st.parts.append(part(Vector3(sx * (dw * 0.5 + pw * 0.5), stage * 0.5, -hw + wt * 0.5), Vector3(pw, stage, wt), Nav.SOLID, Nav.SOLID, true, true, tc))
	st.parts.append(part(Vector3(0, (stage + ChurchModel.DOOR_H) * 0.5, -hw + wt * 0.5), Vector3(dw, stage - ChurchModel.DOOR_H, wt), Nav.FREE, Nav.FREE, false, true, tc))
	st.parts.append(part(Vector3(0, stage + (st.size.y - stage) * 0.5, 0), Vector3(length, st.size.y - stage, st.size.z), Nav.FREE, Nav.FREE, false, true, tc))
	# the battlements round the leads: what a man up there (Vantage)
	# fights from behind, waist high to the merlons' tops
	for f in 4:
		var a := f * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		st.parts.append(part(out * (hw - 0.05) + Vector3(0, st.size.y + 0.3 + 0.42, 0), Vector3(length + 0.3, 0.85, 0.3), Nav.FREE, Nav.FREE, false, true, tc, a))


## A clock tower's parts: see BUILDERS.
static func clocktower(st: Structure) -> void:
	# the shaft, solid to the gallery floor; the gallery's parapet; the
	# roof on its corner piers (Vantage, BuildingLandmarks.clock_tower)
	var width := Vantage.CLOCK_W
	var gallery := Vantage.CLOCK_GALLERY
	var parapet := Vantage.CLOCK_PARAPET
	var eaves := Vantage.CLOCK_EAVES
	st.parts = [part(Vector3(0, gallery * 0.5, 0), Vector3(width + 0.3, gallery, width + 0.3), Nav.SOLID, Nav.SOLID, true, true, Structure.C_STONE)]
	for f in 4:
		var a := f * PI * 0.5
		var out := Vector3(sin(a), 0, cos(a))
		st.parts.append(part(out * (width * 0.5 - 0.11) + Vector3(0, gallery + parapet * 0.5, 0), Vector3(width - 0.5, parapet, 0.22), Nav.FREE, Nav.FREE, false, true, Structure.C_STONE, a))
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(cx * (width * 0.5 - 0.2), gallery + (eaves - gallery) * 0.5, cz * (width * 0.5 - 0.2)), Vector3(0.48, eaves - gallery, 0.48), Nav.FREE, Nav.FREE, false, true, Structure.C_STONE))
	st.parts.append(part(Vector3(0, eaves + 1.0, 0), Vector3(width + 0.5, 2.0, width + 0.5), Nav.FREE, Nav.FREE, false, true, Structure.C_STONE))


## A house wall's parts, by its opening (variant): see BUILDERS.
static func house_wall(st: Structure) -> void:
	var length := st.size.x
	var c: Color = st.HOUSE_COLORS[int(st.size.y) % st.HOUSE_COLORS.size()]
	var th := 0.4
	match st.variant:
		1:
			var w := 1.3
			st.parts = _wall_piers(length, w, th, c) + [
				part(Vector3(0, 0.5, 0), Vector3(w, 1.0, th), Nav.LOW, Nav.LOW, true, true, c),
				part(Vector3(0, 2.5, 0), Vector3(w, 1.0, th), Nav.FREE, Nav.FREE, false, true, c),
			]
		2:
			var w := 1.9
			st.parts = _wall_piers(length, w, th, c) + [
				part(Vector3(0, 2.6, 0), Vector3(w, 0.8, th), Nav.FREE, Nav.FREE, false, true, c),
			]
			if st.door_shut:
				# the shut doors: no-one sees or shoots through them (men still
				# path through the doorway - see open_door)
				var dp := part(Vector3(0, 1.05, st.DOOR_Z), Vector3(w, 2.1, 0.08), Nav.FREE, Nav.FREE, false, true, c)
				dp["door"] = true
				st.parts.append(dp)
		3:
			# a shop's display window: nearly the whole bay glazed over a low
			# stall riser (cover for a man kneeling), the fascia over it
			var w := Structure.shop_window_w(length)
			st.parts = _wall_piers(length, w, th, c) + [
				part(Vector3(0, st.SHOP_SILL * 0.5, 0), Vector3(w, st.SHOP_SILL, th), Nav.LOW, Nav.LOW, true, true, c),
				part(Vector3(0, (3.0 + st.SHOP_HEAD) * 0.5, 0), Vector3(w, 3.0 - st.SHOP_HEAD, th), Nav.FREE, Nav.FREE, false, true, c),
			]
		_:
			st.parts = [part(Vector3(0, 1.5, 0), Vector3(length, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c)]


## The two full-height piers either side of a house wall's opening (w wide),
## the same for a window, a doorway and a shop window.
static func _wall_piers(length: float, w: float, th: float, c: Color) -> Array:
	var pier := (length - w) * 0.5
	return [
		part(Vector3(-length * 0.5 + pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
		part(Vector3(length * 0.5 - pier * 0.5, 1.5, 0), Vector3(pier, 3.0, th), Nav.SOLID, Nav.LOW, true, true, c),
	]


## A bridge's or quay's parts, and a blown bridge's stubs: see BUILDERS.
static func bridge(st: Structure) -> void:
	# a road bridge (a deck between parapet walls) or a harbour quay
	# (an open concrete deck); size.x wide, size.z long
	var width := st.size.x
	var length := st.size.z
	# (a footbridge's deck keeps vehicles off: it would carry a man, not a lorry)
	var foot_v := BridgeModels.is_foot(st.variant)
	if st.variant != BridgeModels.QUAY and not st.built:
		st.parts = []  # (not across yet: the far bank is still to reach)
		return
	st.parts = [part(Vector3(0, -0.25, 0), Vector3(width, 0.5, length), Nav.FREE, Nav.SOLID if foot_v else Nav.FREE, false, true, Structure.C_WOOD if st.variant in [BridgeModels.TIMBER, BridgeModels.PONTOON, BridgeModels.SUSPENSION] else Structure.C_CONCRETE)]
	# the solid sides a man can shelter behind: a concrete bridge's
	# parapets, a stone bridge's, a truss's bottom chords and kerbs,
	# a Bailey's panels (a timber, pontoon or footbridge's rails stop nothing)
	var side := {BridgeModels.GIRDER: [0.36, 0.9], BridgeModels.ARCH: [0.5, 1.05], BridgeModels.TRUSS: [0.4, 0.75], BridgeModels.BAILEY: [0.6, 1.15]}
	if side.has(st.variant):
		var t: float = side[st.variant][0]
		var h: float = side[st.variant][1]
		for sx: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(sx * (width * 0.5 - t * 0.5), h * 0.5, 0), Vector3(t, h, length - 1.0), Nav.SOLID, Nav.SOLID, true, true, Structure.C_STONE if st.variant == BridgeModels.ARCH else Structure.C_CONCRETE))
	if st.wrecked and st.variant != BridgeModels.QUAY:
		# the middle spans down in the river: what's left is a stub out
		# from each bank, deck and sides alike
		var gap := length * BridgeModels.GAP
		var stubs: Array = []
		for p: Dictionary in st.parts:
			var hl: float = p.s.z * 0.5
			if hl <= gap + 0.3:
				continue
			for sz: float in [-1.0, 1.0]:
				var q: Dictionary = p.duplicate()
				q.s = Vector3(p.s.x, p.s.y, hl - gap)
				q.p = Vector3(p.p.x, p.p.y, sz * (gap + hl) * 0.5)
				stubs.append(q)
		st.parts = stubs


## A trench's parts: see BUILDERS.
static func trench(st: Structure) -> void:
	var length := st.size.x
	# the earth either side of the hole and the spoil heaped on its lips:
	# from the duckboards up to the top of the parapet, that's what stops bullets
	var depth := st.trench_depth()
	var h := depth * 1.28
	var y := -depth + h * 0.5
	var rear := -st._enemy_side()
	st.parts = [part(Vector3(0, y, -rear * 1.2), Vector3(length, h, 0.95), Nav.LOW, Nav.LOW, true, true, Structure.C_DIRT)]
	if TrenchNet.has_recess(st):
		for side: float in [-1.0, 1.0]:
			st.parts.append(part(Vector3(side * (length + 1.5) * 0.25, y, rear * 1.2), Vector3((length - 1.5) * 0.5, h, 0.95), Nav.LOW, Nav.LOW, true, true, Structure.C_DIRT))
		st.parts.append(part(Vector3(0, y, rear * 2.4), Vector3(1.5, h, 0.85), Nav.LOW, Nav.LOW, true, true, Structure.C_DIRT))
		if st.built and st.trench_depth() >= 0.85 and TrenchFittings.recess(st) != TrenchFittings.Recess.SHELF:
			st.parts.append(part(Vector3(0, 0.3, rear * 1.4), Vector3(1.5, 0.12, 1.1), Nav.FREE, Nav.FREE, true, true, Structure.C_WOOD))
	else:
		st.parts.append(part(Vector3(0, y, rear * 1.2), Vector3(length, h, 0.95), Nav.LOW, Nav.LOW, true, true, Structure.C_DIRT))


## A watchtower's parts: see BUILDERS.
static func watchtower(st: Structure) -> void:
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			st.parts.append(part(Vector3(x, 2.1, z), Vector3(0.25, 4.2, 0.25), Nav.SOLID, Nav.LOW, false, false, Structure.C_WOOD))
	st.parts.append(part(Vector3(0, 4.1, 0), Vector3(3.0, 0.25, 3.0), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD))
	st.parts.append(part(Vector3(0, 4.7, -1.45), Vector3(3.0, 0.95, 0.15), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD))
	# Leave the ladder opening clear so a climber can step onto the platform.
	for x: float in [-0.95, 0.95]:
		st.parts.append(part(Vector3(x, 4.7, 1.45), Vector3(1.1, 0.95, 0.15), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD))
	st.parts.append(part(Vector3(-1.45, 4.7, 0), Vector3(0.15, 0.95, 3.0), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD))
	st.parts.append(part(Vector3(1.45, 4.7, 0), Vector3(0.15, 0.95, 3.0), Nav.FREE, Nav.FREE, false, true, Structure.C_WOOD))


## A concrete bunker's parts: see BUILDERS.
static func bunker(st: Structure) -> void:
	var wc: Color = Structure.C_CONCRETE.darkened(0.22) if not st.log_built() else Color(0.3, 0.24, 0.17)  # weathered, stained
	var h := 2.2
	var t := 0.6
	var hz := 2.8 - t * 0.5
	# front wall with a wide firing slit (1.1 m - 1.65 m)
	st.parts.append(part(Vector3(-2.05, h * 0.5, -hz), Vector3(1.5, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
	st.parts.append(part(Vector3(2.05, h * 0.5, -hz), Vector3(1.5, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
	st.parts.append(part(Vector3(0, 0.55, -hz), Vector3(2.6, 1.1, t), Nav.SOLID, Nav.SOLID, true, true, wc))
	st.parts.append(part(Vector3(0, 1.925, -hz), Vector3(2.6, 0.55, t), Nav.FREE, Nav.FREE, false, true, wc))
	# side walls with slits
	for sx: float in [-1.0, 1.0]:
		st.parts.append(part(Vector3(sx * hz, h * 0.5, -1.55), Vector3(t, h, 1.3), Nav.SOLID, Nav.SOLID, true, true, wc))
		st.parts.append(part(Vector3(sx * hz, h * 0.5, 1.55), Vector3(t, h, 1.3), Nav.SOLID, Nav.SOLID, true, true, wc))
		st.parts.append(part(Vector3(sx * hz, 0.55, 0), Vector3(t, 1.1, 1.8), Nav.SOLID, Nav.SOLID, true, true, wc))
		st.parts.append(part(Vector3(sx * hz, 1.925, 0), Vector3(t, 0.55, 1.8), Nav.FREE, Nav.FREE, false, true, wc))
	# back wall with a door
	st.parts.append(part(Vector3(-1.9, h * 0.5, hz), Vector3(1.8, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
	st.parts.append(part(Vector3(1.9, h * 0.5, hz), Vector3(1.8, h, t), Nav.SOLID, Nav.SOLID, true, true, wc))
	st.parts.append(part(Vector3(0, 2.05, hz), Vector3(2.0, 0.3, t), Nav.FREE, Nav.FREE, false, true, wc))
	# roof: stops fragments from above
	st.parts.append(part(Vector3(0, h + 0.18, 0), Vector3(5.8, 0.36, 5.8), Nav.FREE, Nav.FREE, false, true, wc.darkened(0.12)))


## A machine-gun bay cut into a trench: just a low wall of bags on the lip in
## front of the gun (the trench itself is the cover), so the trench stays open.
static func trench_bay() -> Array:
	var z := -(TrenchNet.HALF_W + 1.0)
	return [
		part(Vector3(0, 0.15, z), Vector3(2.2, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
		part(Vector3(-0.95, 0.15, z + 0.55), Vector3(0.5, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
		part(Vector3(0.95, 0.15, z + 0.55), Vector3(0.5, 0.3, 0.6), Nav.LOW, Nav.LOW, true, true, Structure.C_SAND),
	]
