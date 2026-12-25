class_name BaseModels
extends RefCounted
## The models of a side's base buildings (Structure): the FOB, a held town's
## post, the barracks, the factory and the research post. Each builder takes
## the building it dresses and its side's flag colour; the FOB's sandbag runs
## go into `bags`, which Structure lays once every part is in.


## A forward operating base's model (_build_model).
static func fob(job: StructureModelJob) -> void:
	var base := job.st
	var rng := job.rng
	var tc := job.flag_color
	var bags := job.bags
	# command post: a square of tall HESCO cells under a roof of sheets
	# and bags (WorksModels.command_post), camouflage netting over it all,
	# the radio mast, stores
	WorksModels.command_post(base.model, rng, bags)
	for x: float in [-2.2, 2.2]:
		for z: float in [-2.2, 2.2]:
			base._mk(Res.cyl(0.06, 0.06, 3.6, 6), "wood_dark", Vector3(x * 1.6, 1.8, z * 1.6))
	# (pitched over the corner poles and the block, a little higher in the
	# middle, its skirts hanging down to head height all round)
	var net := MeshInstance3D.new()
	net.mesh = WorksModels.net_mesh(base.eid % 2, 4.6, 3.52, 3.85, 3.45, 1.7)
	net.material_override = Mats.netting_tent(9.2)
	Camo.dress_net(net, 1 if base.team == 1 else 0)
	base.model.add_child(net)
	var fk := base._kit(rng)
	# the net's corner poles guyed out to pegs
	for x: float in [-2.2, 2.2]:
		for z: float in [-2.2, 2.2]:
			BuildingWire.guy(fk, Vector3(x * 1.6, 3.4, z * 1.6), Vector3(x * 2.1, 0.0, z * 2.1), true, "peg")
	# the radio mast up through the net, guyed to the roof of the block on one
	# side and past it to the ground on the others
	BuildingFittings.mast(fk, Vector3(-1.8, 0, -1.8), 9.0, 3, PI * 0.25, Color(0.25, 0.26, 0.27), 0.42, 2.4, [0.5, 0.9], 1.7)
	fly_flag(base, Vector3(-1.8, 8.0, -1.8), 0.07, Vector2(1.4, 0.8), tc)
	BuildingFittings.whip(fk, Vector3(1.8, 2.4, 1.6), 3.6)
	BuildingCargo.ammo_row(fk, Vector3(-4.6, 0, 3.8), 4, 3, rng)
	for i in 3:
		BuildingFittings.drum(fk, Vector3(3.6 + i * 0.65, 0, -3.9), Color(0.3, 0.33, 0.24), false, i * 0.7)
	base._mk(Res.box(Vector3(1.2, 0.9, 0.8)), "paint", Vector3(4.0, 0.45, 3.6), Vector3(0, 0.3, 0), Color(0.33, 0.35, 0.28))
	base._add_label(base.display_name(), 8.0)


## A town centre's model (_build_model).
static func town(job: StructureModelJob) -> void:
	var base := job.st
	var rng := job.rng
	var tc := job.flag_color
	# the town's supply dump: stores crated on a pallet with more under a
	# tarp, fuel drums, and a flagpole flying the colours of whoever holds
	# the place (the town's own while nobody does)
	var tk := base._kit(rng)
	# (two pallet loads as BuildingCargo stacks them: boxes of rounds, and
	# a crate with boxes on it or a tall crate; the rest under the tarp)
	var top := INF
	for ix in 2:
		top = minf(top, BuildingCargo.pallet_load(tk, Vector3(0.55 + (ix - 0.5) * 1.2, 0, 0.35), 1 if ix == 0 else (0 if rng.randf() < 0.5 else 2), rng))
	base._mk(Res.box(Vector3(1.32, 0.86, 1.12)), "canvas", Vector3(0.85, top + 0.43, 0.4), Vector3(0, 0.06, 0), Color(0.33, 0.36, 0.25))
	base._mk(Res.prism(Vector3(1.12, 0.18, 1.34)), "canvas", Vector3(0.85, top + 0.95, 0.4), Vector3(0, PI * 0.5 + 0.06, 0), Color(0.31, 0.34, 0.23))
	var drum_cols := [Color(0.45, 0.17, 0.12), Color(0.2, 0.3, 0.42), Color(0.3, 0.33, 0.2), Color(0.62, 0.5, 0.18)]
	for ix in 2:
		for iz in 3:
			if ix == 0 and iz == 0 and rng.randf() < 0.5:
				continue
			var dp := Vector3(-1.45 + ix * 0.6 + rng.randf_range(-0.04, 0.04), 0.0, -0.4 + iz * 0.6)
			BuildingFittings.drum(tk, dp, drum_cols[rng.randi() % drum_cols.size()], false, (ix + iz) * 1.3, "paint")
	BuildingFittings.flagpole(tk, Vector3(-0.2, 0, -0.85), 7.2)
	fly_flag(base, Vector3(-0.2, 7.05, -0.85), 0.08, Vector2(1.4, 0.86), tc)
	base._add_label(base.display_name(), 8.4)


## A barracks's model (_build_model).
static func barracks(job: StructureModelJob) -> void:
	var base := job.st
	var rng := job.rng
	var tc := job.flag_color
	# a hut of painted weatherboard on a concrete base under a sheeted
	# gable roof (gutters, downpipes, a stove pipe): framed windows down
	# both long sides, ledged double doors under a canopy, drums and a
	# generator by the walls
	var long_x := base.size.x >= base.size.z
	var length := base.size.x if long_x else base.size.z
	var width := base.size.z if long_x else base.size.x
	var bk := base._kit(rng)
	var rk := bk.at_point(Vector3.ZERO, Vector3(0, 0.0 if long_x else PI * 0.5, 0))
	var wc := base.C_OLIVE
	var sheet := Color(0.42, 0.44, 0.4)
	var frame := Color(0.33, 0.25, 0.17)
	var rise := BuildingRoofs.gable(rk, length, width, 3.0, rad_to_deg(atan2(1.5, width * 0.5)), 0.35, "roof_sheet", sheet, {"gable_material": "timber",
		"gable_col": wc, "trim": wc.darkened(0.3), "gable_inset": 0.125, "gutters": true, "downpipes": [[length * 0.5 - 0.3, 1.0], [-(length * 0.5 - 0.3), -1.0]],
		"wall_face": width * 0.5})
	base._mk(Res.box(Vector3(base.size.x + 0.5, 0.25, base.size.z + 0.5)), "concrete", Vector3(0, 0.12, 0))
	for face in 4:
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
		var flen := base.size.x if face < 2 else base.size.z
		var fk := bk.on_face(out * Vector3(base.size.x * 0.5, 0, base.size.z * 0.5), out)
		# the windows down the long sides and the door at the front, in
		# this face's own x (the front face's runs the other way)
		var along := 1.0 if fk.frame.basis.x.dot(Vector3(1, 0, 1)) > 0.0 else -1.0
		var wins: Array = []
		var gaps: Array = []
		var dx := -length * 0.15 * along
		if (face < 2) == long_x:
			for i in 3:
				var wx := (float(i) - 1.0) * length * 0.3 * along
				if face == 0 and absf(wx - dx) < 1.33:
					continue
				wins.append(wx)
				gaps.append(Rect2(wx - 0.62, 1.22, 1.24, 1.06))
		if face == 0:
			gaps.append(Rect2(dx - 0.75, 0.0, 1.5, 2.2))
		BuildingWalls.face(fk, flen, 3.0, "timber", wc, gaps, {"plinth": 0.0, "corners": [-flen * 0.5, flen * 0.5]})
		for wx: float in wins:
			BuildingOpenings.window(fk, Vector3(wx, 1.75, 0), Vector2(1.15, 0.95), {"material": "timber", "wall": wc, "frame": frame,
				"frame_kind": "wood_dark", "inset": -0.03, "glazing": 1.0, "transom": -1.0, "lit": rng.randf() < 0.65,
				"curtains": "blind" if rng.randf() < 0.4 else "", "curtain": Color(0.55, 0.52, 0.42)})
		if face == 0:
			BuildingOpenings.doorway(fk, Vector3(dx, 0, 0), Vector2(1.4, 2.1), {"material": "timber", "wall": wc, "inset": -0.05,
				"frame_kind": "wood_dark", "frame": frame, "step": false})
			for sd: float in [-1.0, 1.0]:
				BuildingOpenings.leaf(fk.at_point(Vector3(dx + sd * 0.69, 0, 0.035)), Vector2(0.68, 2.04), "ledged", wc.darkened(0.12), -sd)
			BuildingRoofs.canopy(fk.at_point(Vector3(dx, 2.75, 0)), 2.4, 1.3, "roof_sheet", sheet, wc.darkened(0.3))
			fk.box(Vector3(2.0, 0.2, 0.9), Vector3(dx, 0.1, 0.5), "concrete")
			for i in 2:
				BuildingFittings.drum(fk, Vector3(length * 0.38 * along - i * 0.66 * along, 0, 0.8), Color(0.3, 0.33, 0.24), false, i * 1.1)
	BuildingFittings.flue(rk, Vector3(-length * 0.3, 3.0 + rise * (1.0 - 0.6 / (width * 0.5)) - 0.08, 0.6), 0.11, 1.1)
	BuildingFittings.ac_unit(bk, Vector3(base.size.x * 0.5 + 0.55, 0, -0.8), PI * 0.5, Color(0.55, 0.56, 0.52))
	var hoist := BuildingFittings.flagpole(bk, Vector3(base.size.x * 0.4 - 0.55, 3.0 + rise - 0.1, 0), 1.3, Color(0.6, 0.6, 0.58), false)
	fly_flag(base, hoist - Vector3(0.06, 0, 0), 0.08, Vector2(1.0, 0.6), tc)


## A vehicle factory's model (_build_model).
static func factory(job: StructureModelJob) -> void:
	var base := job.st
	var rng := job.rng
	var tc := job.flag_color
	# a sheeted shed on a brick dado under a slab, north lights along
	# the roof, a roller shutter onto a loading apron between bollards,
	# glazing high along the sides and back, gutters and downpipes,
	# pipes on brackets down one side in and out of the wall, extract
	# cowls and the boiler's steel stack for the works chimney
	# (BuildingFactory has the walls and the chimney)
	var fk := base._kit(rng)
	base._mk(Res.box(Vector3(base.size.x + 0.4, 0.3, base.size.z + 0.4)), "concrete", Vector3(0, 5.15, 0), Vector3.ZERO, Color(0.48, 0.48, 0.46))
	BuildingRoofs.sawtooth(fk.at_point(Vector3(0, 5.3, 0)), base.size.x * 0.9, base.size.z * 0.8, 3, 0.9, "roof_sheet", Color(0.45, 0.47, 0.45), Color(0.3, 0.32, 0.3), true)
	BuildingFactory.walls(fk, base.size, Color(0.45, 0.46, 0.44), rng)
	base._mk(Res.box(Vector3(6.4, 0.12, 3.4)), "concrete_floor", Vector3(0, 0.06, -base.size.z * 0.5 - 1.7))
	BuildingFittings.pipe(fk, Vector3(base.size.x * 0.5 + 0.25, 3.2, -base.size.z * 0.43), Vector3(base.size.x * 0.5 + 0.25, 3.2, base.size.z * 0.43), 0.18, Color(0.5, 0.42, 0.3), Vector3(-0.25, 0, 0), "steel", true)
	BuildingFittings.pipe(fk, Vector3(base.size.x * 0.5 + 0.25, 2.7, -base.size.z * 0.43), Vector3(base.size.x * 0.5 + 0.25, 2.7, base.size.z * 0.43), 0.12, Color(0.35, 0.37, 0.33), Vector3(-0.25, 0, 0), "steel", true)
	# the cowls stand on the north lights' slopes, through a flashing
	# laid on the sheet (`ang` the slopes' pitch, as sawtooth lays them)
	var ang := atan2(0.9, base.size.x * 0.9 / 3.0 * 0.78)
	for i in 2:
		var cx := -base.size.x * 0.25 + i * 1.4
		var cy := 5.3 + BuildingRoofs.sawtooth_rise(base.size.x * 0.9, 3, 0.9, cx) + 0.04
		fk.plate(Vector3(0.74, 0.012, 0.9), Vector3(cx, cy + 0.008, base.size.z * 0.32), "steel", Color(0.36, 0.37, 0.36), Vector3(0, 0, ang))
		BuildingFittings.flue(fk, Vector3(cx, cy - 0.38 * tan(ang), base.size.z * 0.32), 0.3, 0.5, Color(0.4, 0.41, 0.4), "steel")
	var mouth := BuildingFactory.chimney(fk, base.size, rng)
	if base.world != null and base.world.fx and base.world.fx.vfx and base.built:
		var stack := base.world.fx.vfx.fire_views.make_burner(0.7)
		stack.position = mouth + Vector3(0, 0.15, 0)  # (out from under its rain cap)
		base.model.add_child(stack)
		base.world.fx.vfx.fire_views.set_burning(stack, 0.0, 0.35)
	BuildingFittings.flagpole(fk, Vector3(-base.size.x * 0.4 - 0.66, 5.3, 0), 1.5, Color(0.6, 0.6, 0.58), false)
	fly_flag(base, Vector3(-base.size.x * 0.4 - 0.66, 6.72, 0), 0.08, Vector2(1.2, 0.7), tc)


## A research post's model (_build_model).
static func research(job: StructureModelJob) -> void:
	var base := job.st
	var rng := job.rng
	var tc := job.flag_color
	# a precast block under a slab: ribbon glazing round it, a steel
	# door, a dish, a guyed mast with the flag, plant on the roof and
	# a generator by the wall (everything on it casting a shadow: its
	# many small shadowless parts would each cost a draw call apart)
	var rk := base._kit(rng)
	rk.sink.cast_all = true
	var wc := ResearchPost.WALL
	# (which panes have a blind drawn: a stream of their own)
	var blinds := RandomNumberGenerator.new()
	blinds.seed = rng.seed ^ 0xb11d
	rk.box(Vector3(base.size.x + 0.3, 0.2, base.size.z + 0.3), Vector3(0, 3.3, 0), "precast", wc.darkened(0.06))
	for face in 4:
		var out: Vector3 = [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][face]
		var flen := base.size.x if face < 2 else base.size.z
		var fk := rk.on_face(out * Vector3(base.size.x * 0.5, 0, base.size.z * 0.5), out)
		# (the panels' joints a quarter of the face apart, a mullion at
		# each: two panes to a panel, six along a side, three on the
		# front, where the door is beyond the band's end)
		var step := flen / 8.0
		var panes := 3 if face == 0 else 6
		var band := Vector2(panes * step + 0.05, 0.7)
		var bx := -1.5 * step if face == 0 else 0.0
		var gaps: Array = []
		if face == 0:
			gaps.append(Rect2(1.5 - 0.7, 0.0, 1.4, 2.2))
		gaps.append(Rect2(bx - band.x * 0.5, 2.1 - band.y * 0.5, band.x, band.y))
		# the walls: precast panels a quarter of a metre thick round the
		# band of glazing, which stands back in the reveal they leave
		# (a box for the body would fill it)
		var lo := 2.1 - band.y * 0.5
		var hi := 2.1 + band.y * 0.5
		for strip: Vector2 in [Vector2(0.0, lo), Vector2(hi, 3.2)]:
			fk.block(Vector3(flen, strip.y - strip.x, ResearchPost.WALL_T), Vector3(0, (strip.x + strip.y) * 0.5, -ResearchPost.WALL_T * 0.5), "precast", wc)
		for pier: Vector2 in [Vector2(-flen * 0.5, bx - band.x * 0.5), Vector2(bx + band.x * 0.5, flen * 0.5)]:
			fk.block(Vector3(pier.y - pier.x, band.y, ResearchPost.WALL_T), Vector3((pier.x + pier.y) * 0.5, 2.1, -ResearchPost.WALL_T * 0.5), "precast", wc)
		# (its plinth the dirt of the rain splashed off the apron)
		BuildingWalls.face(fk, flen, 3.2, "precast", wc, gaps, {"plinth": 0.0})
		BuildingWalls.plinth(fk, flen, 0.3, "precast", Color(0.47, 0.43, 0.37), gaps)
		# the lifting anchors cast into each panel's face, their
		# recesses grouted over once it was stood up: a round patch
		# of mortar where the crane's hook went in, a shade paler than
		# the grimed wall round it there under the slab (laid clear of
		# the grime, at 2 to 4 mm, so it carries its own)
		fk.part(Structure._anchor_discs(flen, 0.0, 0.04), "precast", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.005)), wc.darkened(0.34), false)
		# the glazing a hand back in its reveal over a cast sill that
		# throws the rain off the wall: grey powder-coated frames
		# standing proud of the glass (the houses' panes, the sky in
		# them), and a slatted blind let down part way behind most panes
		var lit := rng.randf() < 0.8
		var back := -ResearchPost.REVEAL - 0.035
		BuildingOpenings.ribbon(fk, Vector3(bx, 2.1, back), band, panes, Color(0.44, 0.46, 0.45), "paint", lit, null)
		fk.block(Vector3(band.x + 0.1, 0.06, ResearchPost.REVEAL + 0.1), Vector3(bx, lo - 0.015, (0.06 - ResearchPost.REVEAL - 0.04) * 0.5), "precast", wc.lightened(0.04))
		# (the glass in bands, what it mirrors: the sky, lightest high
		# up, then the haze and the dark line of the trees across the
		# way at its foot, for there's no telling it from paint flat)
		var gh := band.y - 0.04
		var top := 2.1 + gh * 0.5
		for g: Array in [[0.0, 0.25, Color(0.47, 0.51, 0.55)], [0.25, 0.5, Color(0.42, 0.46, 0.5)], [0.5, 0.7, Color(0.37, 0.41, 0.45)],
				[0.7, 0.82, Color(0.28, 0.32, 0.31)], [0.82, 1.0, Color(0.21, 0.24, 0.22)]]:
			var g0: float = g[0]
			var g1: float = g[1]
			fk.plate(Vector3(band.x - 0.04, gh * (g1 - g0), 0.006), Vector3(bx, top - gh * (g0 + g1) * 0.5, back - 0.02), "window_lit" if lit else "glass", g[2])
		var pw := (band.x - 0.05) / panes
		# (all but one or none of a side's let down a third of the way
		# or more)
		var up := blinds.randi_range(-1, panes - 1)
		for i in panes:
			var drop := blinds.randf()
			if i == up:
				continue
			var bh := (band.y - 0.1) * minf(1.0, 0.3 + drop * 0.8)
			var px := bx - band.x * 0.5 + 0.025 + (i + 0.5) * pw
			fk.plate(Vector3(pw - 0.05, bh, 0.003), Vector3(px, hi - 0.05 - bh * 0.5, back - 0.016), "glass_blind", Color(0.42, 0.42, 0.4))
			fk.block(Vector3(pw - 0.05, 0.025, 0.012), Vector3(px, hi - 0.05 - bh, back - 0.012), "paint", Color(0.48, 0.48, 0.45))
		if face == 0:
			BuildingOpenings.doorway(fk, Vector3(1.5, 0, 0), Vector2(1.3, 2.1), {"material": "precast", "wall": wc, "inset": -0.05,
				"frame_kind": "metal_dark", "frame": Color(0.25, 0.26, 0.26)})
			BuildingOpenings.leaf(fk.at_point(Vector3(1.5 - 0.62, 0, 0.03)), Vector2(1.22, 2.04), "steel", Color(0.34, 0.37, 0.33), 1.0, "plain")
			# what a man sees of a steel door: its three hinges, the
			# lever on its rose, a kick plate worn bright, the closer
			for hy: float in [0.3, 1.05, 1.8]:
				fk.cyl(0.02, 0.02, 0.13, Vector3(0.9, hy, 0.06), "metal_dark", Color(0.22, 0.22, 0.21), Vector3.ZERO, 6, false)
			fk.block(Vector3(0.06, 0.16, 0.012), Vector3(1.98, 1.02, 0.058), "galvanised", Color(0.46, 0.47, 0.45))
			fk.block(Vector3(0.13, 0.025, 0.03), Vector3(1.93, 1.0, 0.075), "galvanised", Color(0.5, 0.51, 0.49))
			fk.block(Vector3(1.1, 0.24, 0.004), Vector3(1.5, 0.15, 0.054), "galvanised", Color(0.48, 0.49, 0.47))
			fk.block(Vector3(0.3, 0.06, 0.06), Vector3(1.1, 1.95, 0.085), "metal_dark", Color(0.24, 0.25, 0.24))
	BuildingFittings.dish(rk, Vector3(1.5, 3.412, 1.5), 1.2, Vector3(0.75, 0, 0.25), BuildingFittings.DISH.darkened(0.12), 0.9, true)
	BuildingFittings.mast(rk, Vector3(-2.2, 3.4, -2.2), 4.0, 3, 0.4, Color(0.3, 0.31, 0.32), 0.22, 3.4, [0.55])
	BuildingFittings.ac_unit(rk, Vector3(-1.6, 3.412, 1.4), 0.0, Color(0.52, 0.53, 0.5))
	ResearchPost.dress(base, rk, wc, rng)
	# (the flag on the mast's halyard, hanging in light air, the line
	# from the pulley at the mast's head to its top clip and on down
	# from its bottom clip to the cleat; a cloth so thin casts no
	# shadow worth the speckle it throws on itself)
	base._flag = Res.mi(base.model, Structure._cloth(Vector2(0.8, 0.5)), Res.mat(tc), Vector3(-2.12, 7.2, -2.2), Vector3(0, 0.35, 0), false)
	var line := Color(0.7, 0.68, 0.6)
	rk.rod(Vector3(-2.15, 7.38, -2.2), Vector3(-2.12, 7.2, -2.2), 0.006, "canvas", line, 3, false)
	rk.rod(Vector3(-2.12, 6.7, -2.2), Vector3(-2.125, 4.64, -2.2), 0.006, "canvas", line, 3, false)
	rk.plate(Vector3(0.03, 0.12, 0.03), Vector3(-2.13, 4.6, -2.2), "metal_dark", Color(0.18, 0.18, 0.17))


static func depot(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var tc := job.flag_color
	# a side's headquarters: two containers either side of a yard under a
	# net, the command post at the back of it, a barrier at the gate
	# (BuildingDepot; they stand where its parts are)
	var hoist := BuildingDepot.compound(st._kit(rng), st.size if st.size.z > 5.0 else Vector3(17, 3, 11), st.team, tc, rng)
	BuildingDepot.net(st.model, st.team)
	fly_flag(st, hoist - Vector3(0.06, 0, 0), 0.08, Vector2(1.4, 0.84), tc)
	st._add_label(st.display_name(), 10.0)


## A forward helipad laid to the ground, its flag out with the wind.
static func helipad(job: StructureModelJob) -> void:
	var st := job.st
	var rng := job.rng
	var tc := job.flag_color
	# a forward helipad (BuildingAirfield): the pad laid to the ground
	# under it, its markings and edge lights, the windsock, the fuel
	# and the fire point
	var ground := Callable()
	if st.world != null and not st.world.terrain.landform.heights.is_empty():
		var site := Transform3D(Basis(Vector3.UP, st.yaw), st.position)
		var land: Landform = st.world.terrain.landform
		var foot_y := st.position.y
		ground = func(p: Vector3) -> float: return land.height(site * p) - foot_y
	var wind := Basis(Vector3.UP, -st.yaw) * Fires.WIND
	var hoist := BuildingAirfield.helipad(st._kit(rng), st.size, st.team, rng, wind, ground)
	# its flag hangs from the halyard as cloth, out with the wind as the
	# windsock flies (the halyard runs 6 cm off the pole)
	fly_flag(st, hoist - Vector3(0.06, 0, 0), 0.05, Vector2(0.95, 0.6), tc)


## The flag of `st`, cloth `size` (its fly, its drop), its top at `at` on the
## middle of its pole and its hoist `off` clear of that, out with the wind as
## every flag on the map is (they were flat boards, each facing its building's way).
static func fly_flag(st: Structure, at: Vector3, off: float, size: Vector2, col: Color) -> void:
	var wind := Basis(Vector3.UP, -st.yaw) * Fires.WIND
	var downwind := Vector3(wind.x, 0, wind.z).normalized()
	st._flag = Res.mi(st.model, BuildingAirfield.flag_mesh(size.x, size.y), Res.mat(col), at + downwind * off, Vector3(0, atan2(-wind.z, wind.x), 0), true)


## A field hospital: a frame tent with the red cross, stretchers and stores
## at its door (BuildingTents; it stands where its part is).
static func medic_tent(job: StructureModelJob) -> void:
	BuildingTents.field_hospital(job.st._kit(job.rng), job.st.size, job.st.team, job.rng)
