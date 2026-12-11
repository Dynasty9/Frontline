class_name ResearchPost
## The research post's precast look beyond its walls (Structure kind
## "research"): its concrete's colour, its wall panels' thickness and the
## glazing's reveal, and everything it carries on the roof, the walls and
## at the door (see dress).


## A research post's precast: a weathered concrete's warm mid grey; how
## thick its wall panels are, and how far back in them its glazing stands.
const WALL := Color(0.53, 0.51, 0.47)


const WALL_T := 0.25


const REVEAL := 0.09


## What a research post carries beyond its walls (in its kit, its front to
## -z, its roof slab's top at 3.4 m). On the roof: a parapet with its coping,
## the deck under a felt membrane lapped every metre and dressed up the
## parapet's inside under a bar, scuppers through the parapet to hoppers and
## downpipes, a hatch, vents, the dish on its ballast frame, and the cables
## from it and the mast in a ladder tray to the hood they go down through.
## On the walls: the generator's cable to a switch and in a conduit up to
## where it goes in; a small dish on a bracket at the back; the years' grime
## under the slab and the rain splashed up their foot. At the door: two
## precast T-walls before it, a hood and a lamp over it, the post's plate
## beside it. The generator stands on its pad, in its canopy on skids.
static func dress(post: Structure, rk: BuildingKit, wc: Color, rng: RandomNumberGenerator) -> void:
	# (what the years leave draws from a stream of its own)
	var wear := RandomNumberGenerator.new()
	wear.seed = rng.seed ^ 0x7e5e
	var hx := post.size.x * 0.5 + 0.15
	var hz := post.size.z * 0.5 + 0.15
	var roof := 3.4
	var galv := Color(0.42, 0.43, 0.41)
	for face in 4:
		var a := face * PI * 0.5
		var along := post.size.x + 0.3 if face % 2 == 0 else post.size.z + 0.3
		var at := Vector3(sin(a) * (hx - 0.08), roof, cos(a) * (hz - 0.08))
		var pk := rk.at_point(at, Vector3(0, a, 0))
		pk.box(Vector3(along, 0.42, 0.16), Vector3(0, 0.21, 0), "precast", wc.darkened(0.04))
		BuildingWalls.coping(pk, along + 0.04, 0.22, 0.42, "precast", wc)
		# (its outer arris worn round by the weather, catching the light)
		pk.plate(Vector3(along + 0.1, 0.03, 0.003), Vector3(0, 0.4950, 0.1450), "precast", wc.lightened(0.2), Vector3(-PI * 0.25, 0, 0))
	# the membrane: mineral felt, its laps a metre apart, turned up the
	# parapet under a bar, and the ponding and patches of a few winters
	var felt := Color(0.32, 0.33, 0.31)
	var ix := post.size.x - 0.02
	var iz := post.size.z - 0.02
	var deck := roof + 0.012
	rk.plate(Vector3(ix, 0.012, iz), Vector3(0, roof + 0.006, 0), "felt", felt, Vector3.ZERO, true)
	for i in range(1, int(iz)):
		rk.plate(Vector3(ix, 0.004, 0.06), Vector3(0, deck + 0.002, -iz * 0.5 + i), "felt", felt.darkened(0.12))
	for face in 4:
		var a := face * PI * 0.5
		var along := ix if face % 2 == 0 else iz
		var uk := rk.at_point(Vector3(sin(a) * (ix * 0.5 - 0.005), roof, cos(a) * (iz * 0.5 - 0.005)), Vector3(0, a, 0))
		uk.plate(Vector3(along, 0.26, 0.01), Vector3(0, 0.13, 0), "felt", felt.darkened(0.06))
		uk.plate(Vector3(along, 0.03, 0.01), Vector3(0, 0.25, -0.01), "galvanised", galv.darkened(0.1))
	# (its stains laid just over the laps, so none shows through)
	BuildingRoofs.flat_wear(rk, ix - 0.4, iz - 0.4, deck + 0.004, wear, felt, false, "felt", true)
	# the roof falls to two of its edges: a scupper through the parapet at
	# the end of each, clear of the glass, a hopper under each spout and the
	# downpipe down to a shoe at the foot of the wall
	var iron := Color(0.36, 0.37, 0.36)
	for sc: Array in [[rk.on_face(Vector3(0, 0, post.size.z * 0.5), Vector3(0, 0, 1)), post.size.x * 0.5 - 0.35], [rk.on_face(Vector3(-post.size.x * 0.5, 0, 0), Vector3(-1, 0, 0)), 0.35 - post.size.z * 0.5]]:
		var sk: BuildingKit = sc[0]
		var sx: float = sc[1]
		sk.block(Vector3(0.2, 0.09, 0.34), Vector3(sx, roof + 0.055, 0.1), "galvanised", galv.darkened(0.15))
		BuildingFittings.hopper(sk, Vector3(sx, roof - 0.03, 0.3), iron)
		BuildingFittings.downpipe(sk, Vector3(sx, roof - 0.23, 0.3), Vector3(sx, 0.12, 0.06), 0.04, iron)
	# the hatch on its curb, the felt dressed up the curb's foot; its lid
	# painted steel, matte with age (galvanised's white rust read as
	# flecks on a lid that size), two ribs across it, its hinges at the back and a handle and
	# hasp at the front
	var hatch := Vector3(0.6, deck, -1.4)
	var lid := Color(0.4, 0.42, 0.4)
	rk.box(Vector3(0.86, 0.3, 0.86), hatch + Vector3(0, 0.15, 0), "precast", wc.darkened(0.1))
	rk.block(Vector3(0.9, 0.12, 0.9), hatch + Vector3(0, 0.06, 0), "felt", felt.darkened(0.06))
	rk.block(Vector3(0.96, 0.05, 0.96), hatch + Vector3(0, 0.325, 0), "plain", lid)
	rk.block(Vector3(0.97, 0.06, 0.97), hatch + Vector3(0, 0.31, 0), "plain", lid.darkened(0.2))
	for rz: float in [-0.18, 0.18]:
		rk.block(Vector3(0.9, 0.025, 0.05), hatch + Vector3(0, 0.36, rz), "plain", lid.lightened(0.05))
	for pin: float in [-0.3, 0.3]:
		rk.cyl(0.018, 0.018, 0.12, hatch + Vector3(pin, 0.33, 0.49), "metal_dark", Color(0.22, 0.22, 0.21), Vector3(0, 0, PI * 0.5), 6, false)
	for leg: float in [-0.11, 0.11]:
		rk.block(Vector3(0.02, 0.06, 0.02), hatch + Vector3(leg, 0.37, -0.42), "metal_dark", Color(0.2, 0.2, 0.2))
	rk.bar(hatch + Vector3(-0.12, 0.4, -0.42), hatch + Vector3(0.12, 0.4, -0.42), 0.022, 0.022, "metal_dark", Color(0.2, 0.2, 0.2), false)
	rk.block(Vector3(0.05, 0.07, 0.012), hatch + Vector3(0, 0.29, -0.49), "metal_dark", Color(0.18, 0.18, 0.17))
	for v: Vector3 in [Vector3(-0.4, 0, 2.3), Vector3(2.4, 0, -0.5)]:
		BuildingFittings.flue(rk, v + Vector3(0, deck, 0), 0.055, 0.45, galv, "galvanised")
	# the cables from the mast's foot and from the dish's frame run in a
	# galvanised ladder tray on its stands to the hood by the hatch, where
	# they go down through the roof
	var hood := Vector3(1.5, deck, -2.2)
	tray(rk, Vector3(-1.95, deck, -2.2), hood + Vector3(-0.26, 0, 0))
	tray(rk, Vector3(1.5, deck, 0.6), hood + Vector3(0, 0, 0.26))
	# (the entry: a curb dressed in felt, and over it a hood of painted
	# steel, closed on its two weather sides and open under its eaves on
	# the two the trays come in from, the cables dropping into the dark)
	var entry_v := Color(0.42, 0.44, 0.42)
	rk.box(Vector3(0.44, 0.26, 0.44), hood + Vector3(0, 0.13, 0), "precast", wc.darkened(0.1))
	rk.block(Vector3(0.48, 0.1, 0.48), hood + Vector3(0, 0.05, 0), "felt", felt.darkened(0.06))
	rk.block(Vector3(0.42, 0.02, 0.42), hood + Vector3(0, 0.27, 0), "plain_dark", Color(0.05, 0.05, 0.05))
	rk.plate(Vector3(0.6, 0.024, 0.6), hood + Vector3(0, 0.5, 0), "plain", entry_v, Vector3(0.06, 0, 0), true)
	rk.plate(Vector3(0.6, 0.24, 0.016), hood + Vector3(0, 0.38, -0.29), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.016, 0.24, 0.6), hood + Vector3(0.29, 0.38, 0), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.6, 0.06, 0.016), hood + Vector3(0, 0.47, 0.29), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	rk.plate(Vector3(0.016, 0.06, 0.6), hood + Vector3(-0.29, 0.47, 0), "plain", entry_v.darkened(0.08), Vector3.ZERO, true)
	for corner: Vector2 in [Vector2(-0.29, 0.29)]:
		rk.block(Vector3(0.03, 0.24, 0.03), hood + Vector3(corner.x, 0.38, corner.y), "plain", entry_v.darkened(0.08))
	# the generator's cable to its switch on the side wall, and from the
	# switch a conduit along the wall under the window and up beside it to
	# where it goes in
	var gx := post.size.x * 0.5
	var cz := post.size.z * 0.5 - 0.4
	var grey := Color(0.3, 0.31, 0.31)
	var run: Array[Vector3] = [Vector3(gx + 0.05, 2.95, cz), Vector3(gx + 0.05, 1.62, cz), Vector3(gx + 0.05, 1.5, cz - 0.12), Vector3(gx + 0.05, 1.5, 1.15)]
	for i in run.size() - 1:
		rk.rod(run[i], run[i + 1], 0.025, "metal_dark", grey, 6, false)
	rk.cyl(0.045, 0.045, 0.05, Vector3(gx + 0.025, 2.95, cz), "metal_dark", grey.darkened(0.2), Vector3(0, 0, PI * 0.5), 8, false)
	rk.box(Vector3(0.14, 0.4, 0.3), Vector3(gx + 0.07, 1.42, 1.0), "plain", Color(0.6, 0.61, 0.58))
	rk.box(Vector3(0.05, 0.12, 0.05), Vector3(gx + 0.16, 1.48, 0.92), "paint", Color(0.62, 0.12, 0.08))
	rk.plate(Vector3(0.004, 0.09, 0.09), Vector3(gx + 0.142, 1.5, 1.07), "paint", Color(0.85, 0.68, 0.1), Vector3(PI * 0.25, 0, 0))
	var feed := PackedVector3Array([Vector3(gx + 0.08, 1.2, 1.0), Vector3(gx + 0.1, 0.3, 1.0), Vector3(gx + 0.22, 0.05, 1.02),
		Vector3(gx + 0.42, 0.13, 0.9), Vector3(gx + 0.56, 0.42, 0.85)])
	rk.part(BuildingKit.tube_mesh(feed, 0.018, 6), "rubber", Transform3D.IDENTITY, Color(0.06, 0.06, 0.06), false)
	# a second, smaller dish on a pole clamped to the parapet at the back
	# corner, looking the same way as the big one (the same satellites)
	var pole := Vector3(-post.size.x * 0.5 + 0.55, deck, post.size.z * 0.5 - 0.07)
	BuildingFittings.dish(rk, pole, 0.42, Vector3(0.9, 0.12, 0.0), BuildingFittings.DISH.darkened(0.14), 0.95)
	for cy: float in [0.12, 0.32]:
		rk.bar(pole + Vector3(0, cy, 0), pole + Vector3(0, cy, 0.04), 0.05, 0.03, "galvanised", galv)
		rk.plate(Vector3(0.12, 0.08, 0.012), pole + Vector3(0, cy, 0.046), "galvanised", galv.darkened(0.1))
	# the T-walls before the door (in the face kit's own x the door is 1.5 m
	# along), the hood over it and its lamp, the post's plate beside it
	var front := rk.on_face(Vector3(0, 0, -post.size.z * 0.5), Vector3(0, 0, -1))
	# the post stands on a concrete apron half a metre wide, and the
	# T-walls (twelve-foot "Alaska" walls, as such doors have) on a slab
	var apron := Color(0.47, 0.45, 0.41)
	for e: float in [-1.0, 1.0]:
		rk.block(Vector3(post.size.x + 1.0, 0.08, 0.5), Vector3(0, -0.01, e * (post.size.z * 0.5 + 0.25)), "precast", apron)
		rk.block(Vector3(0.5, 0.08, post.size.z), Vector3(e * (post.size.x * 0.5 + 0.25), -0.01, 0), "precast", apron)
	front.block(Vector3(2.9, 0.08, 1.75), Vector3(1.5, -0.01, 0.5 + 0.875), "precast", apron.darkened(0.04))
	for i in 2:
		var tx := 1.5 + (i - 0.5) * 1.27
		BuildingDepot.t_wall(front.at_point(Vector3(tx, 0.03, 1.4 + 0.035 * i), Vector3(0, 0.02 - 0.035 * i, 0)), 1.25, 3.66, Color(0.44, 0.43, 0.4).darkened(0.05 * i), wear)
	front.plate(Vector3(1.5, 0.035, 0.5), Vector3(1.5, 2.42, 0.25), "galvanised", galv, Vector3(0.1, 0, 0), true)
	for bx: float in [0.8, 2.2]:
		front.bar(Vector3(bx, 2.15, 0.01), Vector3(bx, 2.4, 0.46), 0.03, 0.03, "galvanised", galv.darkened(0.1), false)
	front.block(Vector3(0.22, 0.15, 0.1), Vector3(2.5, 2.3, 0.05), "paint", Color(0.24, 0.25, 0.24))
	front.plate(Vector3(0.17, 0.1, 0.01), Vector3(2.5, 2.3, 0.1), "window_lit", Color(0.72, 0.72, 0.68))
	# (the plate: a red band over white, stencilled)
	front.plate(Vector3(0.7, 0.36, 0.02), Vector3(-0.15, 1.35, 0.03), "paint", Color(0.86, 0.86, 0.82))
	front.plate(Vector3(0.66, 0.13, 0.004), Vector3(-0.15, 1.44, 0.042), "paint", Color(0.62, 0.1, 0.08))
	BuildingFittings.stencil(front.at_point(Vector3(-0.15, 1.44, 0.04)), "RESTRICTED", 0.07, Color(0.9, 0.9, 0.86))
	BuildingFittings.stencil(front.at_point(Vector3(-0.15, 1.29, 0.034)), "NO ENTRY", 0.075, Color(0.1, 0.1, 0.09))
	# the building's number stencilled big on its front and back, as the
	# engineers who put it up mark them
	var number := rng.randi_range(101, 989)
	var back := rk.on_face(Vector3(0, 0, post.size.z * 0.5), Vector3(0, 0, 1))
	for sk: BuildingKit in [front.at_point(Vector3(-1.6, 2.82, 0.0)), back.at_point(Vector3(1.3, 2.82, 0.0))]:
		BuildingFittings.stencil(sk, "R-%d" % number, 0.3, Color(0.1, 0.1, 0.09), wc)
	# lightning protection: an air terminal at each corner of the parapet,
	# copper tape along the coping between them, and the down conductor
	# down the front corner to its test clamp and the earth pit at its foot
	var copper := Color(0.24, 0.2, 0.16)
	var cx := hx - 0.08
	var cz2 := hz - 0.08
	var crest := roof + 0.5
	for e: float in [-1.0, 1.0]:
		rk.plate(Vector3(cx * 2.0, 0.006, 0.03), Vector3(0, crest + 0.004, e * cz2), "metal_dark", copper)
		rk.plate(Vector3(0.03, 0.006, cz2 * 2.0), Vector3(e * cx, crest + 0.004, 0), "metal_dark", copper)
		for e2: float in [-1.0, 1.0]:
			rk.rod(Vector3(e * cx, crest, e2 * cz2), Vector3(e * cx, crest + 0.55, e2 * cz2), 0.008, "metal_dark", copper, 4, false)
	var down := -(post.size.x * 0.5 - 0.12)
	front.plate(Vector3(0.025, crest - 3.2, 0.004), Vector3(down, (crest + 3.2) * 0.5, 0.152), "metal_dark", copper)
	front.plate(Vector3(0.025, 0.004, 0.15), Vector3(down, 3.198, 0.077), "metal_dark", copper)
	front.plate(Vector3(0.025, 3.2 - 0.3, 0.004), Vector3(down, (3.2 + 0.3) * 0.5, 0.003), "metal_dark", copper)
	front.block(Vector3(0.08, 0.12, 0.04), Vector3(down, 0.56, 0.02), "metal_dark", copper.darkened(0.25))
	front.plate(Vector3(0.025, 0.3, 0.004), Vector3(down, 0.15, 0.053), "metal_dark", copper)
	front.block(Vector3(0.3, 0.05, 0.3), Vector3(down, 0.02, 0.22), "precast", wc.darkened(0.12))
	# the grime on the walls under the slab, where its overhang keeps the
	# rain off (laid only in the band it darkens, never across the glass or
	# the door; the splash at their foot is lost in the grass)
	var body_v := Mats.tint_for("precast", WALL)
	for face in 4:
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
		var flen := post.size.x if face < 2 else post.size.z
		var gaps: Array = [Rect2(-flen * 0.4, 1.75, flen * 0.4 + 0.7, 0.7)] if face == 0 else [Rect2(-flen * 0.4, 1.75, flen * 0.8, 0.7)]
		if face == 0:
			gaps.append(Rect2(0.8, 0.0, 1.4, 2.25))
		var rects: Array = []
		for band: Vector2 in [Vector2(2.45, 3.2)]:
			for r: Vector2 in BuildingWalls.runs(-flen * 0.5, flen * 0.5, band.x + 0.001, band.y - 0.001, gaps):
				rects.append(Rect2(r.x, band.x, r.y - r.x, band.y - band.x))
		BuildingWeathering.grime(rk.on_face(out * Vector3(post.size.x * 0.5, 0, post.size.z * 0.5), out), flen, 3.2, rects, "precast", func(_p: Vector2) -> Color: return body_v, 1.0, wear, false, 0.3)
	# the generator on its pad, in its canopy on skids: doors down its sides,
	# louvres for the air in, the radiator's grille at the
	# end, its lifting rails on top, its exhaust with the soot round it
	var gen := rk.at_point(Vector3(gx + 1.0, 0, 1.5), Vector3(0, PI * 0.5, 0))
	var olive := Color(0.32, 0.36, 0.26)
	gen.box(Vector3(2.1, 0.1, 1.3), Vector3(0, 0.05, 0), "precast", wc.darkened(0.1))
	for sz: float in [-0.38, 0.38]:
		gen.block(Vector3(1.7, 0.1, 0.1), Vector3(0, 0.15, sz), "steel", Color(0.25, 0.26, 0.27))
	gen.box(Vector3(1.6, 0.9, 0.9), Vector3(0, 0.65, 0), "paint", olive)
	# its roof a sheet folded down over the body: the top, its edges rolled
	# round (a rod along each), a drip lip turned down below them; the
	# body's panels folded at the corners and swaged across the ends
	gen.box(Vector3(1.62, 0.04, 0.92), Vector3(0, 1.125, 0), "paint", olive.darkened(0.1))
	for e: float in [-1.0, 1.0]:
		gen.rod(Vector3(-0.81, 1.12, e * 0.46), Vector3(0.81, 1.12, e * 0.46), 0.022, "paint", olive.darkened(0.1), 6)
		gen.rod(Vector3(e * 0.81, 1.12, -0.46), Vector3(e * 0.81, 1.12, 0.46), 0.022, "paint", olive.darkened(0.1), 6)
		gen.plate(Vector3(1.66, 0.05, 0.006), Vector3(0, 1.085, e * 0.481), "paint", olive.darkened(0.16))
		gen.plate(Vector3(0.006, 0.05, 0.966), Vector3(e * 0.831, 1.085, 0), "paint", olive.darkened(0.16))
		for ez: float in [-1.0, 1.0]:
			gen.rod(Vector3(e * 0.8, 0.22, ez * 0.45), Vector3(e * 0.8, 1.08, ez * 0.45), 0.018, "paint", olive.darkened(0.04), 6, false)
		for fy: float in [0.45, 0.85]:
			gen.plate(Vector3(0.008, 0.016, 0.8), Vector3(e * 0.803, fy, 0), "paint", olive.lightened(0.08))
			gen.plate(Vector3(0.008, 0.012, 0.8), Vector3(e * 0.803, fy - 0.014, 0), "paint", olive.darkened(0.25))
	for sz: float in [-1.0, 1.0]:
		# (each louvre stands on the door, its dark throat behind the slats:
		# set into the canopy, the box's own face would show between them)
		BuildingOpenings.louvre(gen.at_point(Vector3(0.4, 0, sz * 0.486), Vector3(0, 0.0 if sz > 0.0 else PI, 0)), Vector3(0, 0.62, 0), Vector2(0.48, 0.46), olive.darkened(0.25), "paint")
		# its two doors a side: the seams round them, a handle and lock
		# by each one's meeting edge
		for dx: float in [-0.72, 0.0, 0.72]:
			gen.plate(Vector3(0.012, 0.8, 0.006), Vector3(dx, 0.65, sz * 0.452), "plain_dark", Color(0.06, 0.07, 0.05))
		for dy: float in [0.25, 1.05]:
			gen.plate(Vector3(1.452, 0.012, 0.006), Vector3(0, dy, sz * 0.452), "plain_dark", Color(0.06, 0.07, 0.05))
		for grip: float in [-0.1, 0.1]:
			gen.block(Vector3(0.03, 0.15, 0.03), Vector3(grip, 0.7, sz * 0.47), "metal_dark", Color(0.13, 0.13, 0.12))
			gen.plate(Vector3(0.05, 0.05, 0.006), Vector3(grip, 0.55, sz * 0.454), "galvanised", Color(0.45, 0.46, 0.44))
	BuildingOpenings.louvre(gen.at_point(Vector3(-0.836, 0, 0), Vector3(0, -PI * 0.5, 0)), Vector3(0, 0.65, 0), Vector2(0.7, 0.6), Color(0.12, 0.12, 0.11), "metal_dark")
	for sz: float in [-0.25, 0.25]:
		gen.plate(Vector3(1.2, 0.05, 0.05), Vector3(0, 1.17, sz), "paint", olive.darkened(0.15), Vector3.ZERO, true)
	# the exhaust: a short stack clamped to its outlet, a flap of a rain cap
	# hinged on its mouth and propped open by the gas (a mushroom cowl is a
	# building's flue, not an engine's)
	var stack := Color(0.16, 0.15, 0.14)
	gen.cyl(0.055, 0.055, 0.04, Vector3(0.5, 1.165, 0.0), "metal_dark", stack.lightened(0.1), Vector3.ZERO, 10, false)
	gen.cyl(0.04, 0.04, 0.3, Vector3(0.5, 1.295, 0.0), "metal_dark", stack, Vector3.ZERO, 10)
	gen.cyl(0.05, 0.05, 0.006, Vector3(0.504, 1.469, 0.0), "metal_dark", stack.darkened(0.3), Vector3(0, 0, 0.5), 10, false)
	gen.cyl(0.006, 0.006, 0.05, Vector3(0.46, 1.448, 0.0), "metal_dark", stack, Vector3(PI * 0.5, 0, 0), 6, false)
	# what makes a field set of it: lifting eyes on the roof, the fuel cap,
	# its data plate by the controls, its rating stencilled on a door
	gen.part(BuildingKit.shape("gen_eyes", func() -> Array:
		var out: Array = []
		for ex: float in [-0.35, 0.15]:
			out.append(BuildingKit.piece(Vector3(0.016, 0.07, 0.016), Vector3(ex - 0.03, 1.18, 0)))
			out.append(BuildingKit.piece(Vector3(0.016, 0.07, 0.016), Vector3(ex + 0.03, 1.18, 0)))
			out.append(BuildingKit.piece(Vector3(0.076, 0.016, 0.016), Vector3(ex, 1.215, 0)))
		return out), "steel", Transform3D.IDENTITY, Color(0.3, 0.3, 0.28))
	gen.cyl(0.04, 0.04, 0.035, Vector3(-0.6, 1.162, 0.3), "metal_dark", Color(0.12, 0.12, 0.11), Vector3.ZERO, 8, false)
	gen.plate(Vector3(0.14, 0.09, 0.004), Vector3(-0.5, 0.96, 0.454), "galvanised", Color(0.62, 0.62, 0.58))
	BuildingFittings.stencil(gen.at_point(Vector3(-0.36, 0.86, 0.452)), "10 KW", 0.07, Color(0.78, 0.76, 0.66))
	var top := gen.at_point(Vector3(0, 1.146, 0), Vector3(-PI * 0.5, 0, 0))
	# (its soot over the canopy's roof: black round the stack, and blown off
	# downwind across it in a plume that thins as it spreads, on paint the
	# sun has faded and the dust dulled, as a roof's paint goes first: dark
	# soot on the dark olive of the sides wouldn't show)
	var dull := Mats.tint_for("plain", olive.lightened(0.26))
	var soot := func(u: float, v: float) -> float:
		var d := Vector2(-0.82 + u * 1.64 - 0.5, -0.47 + v * 0.94)
		var drift := clampf(-d.x / 1.2, 0.0, 1.0)
		var plume := exp(-d.y * d.y / (0.012 + 0.05 * drift)) * (1.0 - drift) if d.x < 0.0 else 0.0
		return minf(1.0, maxf(exp(-d.length_squared() / 0.07), plume) * 1.15)
	BuildingWeathering.stain(top, Rect2(-0.82, -0.47, 1.64, 0.94), "plain", func(_p: Vector2) -> Color: return dull, Color(0.04, 0.04, 0.035), soot, 12, 8, 15, 0.003)


## A ladder cable tray along the roof from `a` to `b` (on the deck, level):
## galvanised side rails with rungs between, the black cables laid in it,
## on stands of strut every metre or so whose feet sit on pads, not through
## the membrane.


## A ladder cable tray along the roof from `a` to `b` (on the deck, level):
## galvanised side rails with rungs between, the black cables laid in it,
## on stands of strut every metre or so whose feet sit on pads, not through
## the membrane.
static func tray(k: BuildingKit, a: Vector3, b: Vector3) -> void:
	var ln := a.distance_to(b)
	var galv := Color(0.56, 0.57, 0.55)
	var lift := 0.16
	var tk := k.at_point((a + b) * 0.5 + Vector3(0, lift, 0), Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))
	var key := "tray|%.2f" % snappedf(ln, 0.05)
	tk.part(BuildingKit.shape(key, func() -> Array:
		var l := snappedf(ln, 0.05)
		var out: Array = []
		for s: float in [-1.0, 1.0]:
			out.append(BuildingKit.piece(Vector3(0.004, 0.06, l), Vector3(s * 0.1, 0.03, 0)))
			out.append(BuildingKit.piece(Vector3(0.02, 0.004, l), Vector3(s * 0.09, 0.002, 0)))
		for i in int(l / 0.45):
			out.append(BuildingKit.piece(Vector3(0.2, 0.018, 0.045), Vector3(0, 0.009, -l * 0.5 + 0.225 + i * 0.45)))
		return out), "galvanised", Transform3D.IDENTITY, galv)
	# (the cables bunched along one side, the rungs showing past them)
	tk.block(Vector3(0.07, 0.03, ln - 0.04), Vector3(-0.05, 0.033, 0), "rubber", Color(0.07, 0.07, 0.07))
	var n := maxi(1, roundi(ln / 1.1))
	for i in n + 1:
		var z := lerpf(-ln * 0.5 + 0.1, ln * 0.5 - 0.1, float(i) / n)
		tk.block(Vector3(0.26, 0.04, 0.04), Vector3(0, -0.02, z), "galvanised", galv.darkened(0.12))
		tk.block(Vector3(0.04, lift - 0.06, 0.04), Vector3(0, -0.04 - (lift - 0.06) * 0.5, z), "galvanised", galv.darkened(0.12))
		tk.block(Vector3(0.18, 0.04, 0.18), Vector3(0, -lift + 0.02, z), "rubber", Color(0.09, 0.09, 0.09))
