class_name HouseModel
extends RefCounted
## A town house's model: its walls (render, brick or stone, the openings with
## their frames, sills and shutters, the fixtures on them, damage and ruin) and
## its roof. Built into the house's own Structure (`house`), from
## Structure._build_model.
static func walls(job: StructureModelJob) -> void:
	var house := job.st
	var rng := job.rng
	var wall_len := house.size.x
	var ci := int(house.size.y)
	var material := BuildingMaterials.house(ci)
	var wall := BuildingMaterials.house_color(ci, house.HOUSE_COLORS[ci % house.HOUSE_COLORS.size()])
	var trim: Color = house.HOUSE_TRIMS[ci % house.HOUSE_TRIMS.size()]
	if material == "church":
		ChurchModel.wall_detail(house, rng, wall_len, ci, wall)
		return
	var k := house._kit(rng).at_point(Vector3(0, 0, 0.2))
	var gaps := house._openings()
	# (a ruin's broken top, worked out first: what's drawn on the face keeps
	# under it)
	var crown: Array = []
	if house._ruined:
		BuildingWalls.face(k, wall_len, RuinWalls.CUT, material, wall, gaps, {})
		crown = RuinWalls.crown_profile(house, wall_len, material, wall, gaps, rng)
	else:
		BuildingWalls.face(k, wall_len, 3.0, material, wall, gaps, {"band": 2.9})
	for e in 2:
		if house.ends & (1 << e):
			var cside := -1.0 if e == 0 else 1.0
			if house._ruined:
				# (a ruin's corner stands whole only as far as its body; above
				# that its crown carries on over it, as high as its end stands)
				BuildingWalls.corner(k, wall_len, cside, RuinWalls.CUT, material, wall, 0.34)
				crown = RuinWalls.corner(crown, wall_len, cside)
			else:
				BuildingWalls.corner(k, wall_len, cside, 3.0, material, wall, 0.34, 2.9)
	# the foundation, below the ground where it's level, showing where the
	# ground falls away under a house on a slope
	k.box(Vector3(wall_len, 0.5, 0.42), Vector3(0, -0.25, -0.2), "concrete", Color(0.5, 0.49, 0.46))
	# who lives here is drawn from a stream of its own, so a wall's shutters,
	# panes and doors stay as they were
	var life := RandomNumberGenerator.new()
	life.seed = rng.seed ^ 0x5eed11fe
	# time and the weather: weeds in the angle at its foot, ivy up the plain
	# walls of some (most often on old stone), drawn from a stream of their own
	var wear := RandomNumberGenerator.new()
	wear.seed = rng.seed ^ 0x77ea7e12
	if wear.randf() < 0.45:
		BuildingWeathering.weeds(k, wall_len, gaps, wear)
	var ivied := false
	if house.variant == 0 and PeriodDress.on == "" and wear.randf() < (0.3 if material == "stone" else 0.12):
		ivied = true
		BuildingWeathering.ivy(k, wear.randf_range(-wall_len * 0.25, wall_len * 0.25), wear.randf_range(1.0, 1.8), RuinWalls.CUT - 0.1 if house._ruined else 2.8, wear)
	# rain run off the sill, and the war: bullet strikes, the odd shell hit,
	# soot up from a window or door where a fire was; at the windows tape on
	# the glass, boards across, sandbags along the sill. A stream of its own
	# again, so nothing else about the wall changes.
	var war := RandomNumberGenerator.new()
	war.seed = rng.seed ^ 0x3b0a7c55
	var surf := house._face_surface(material)
	var tone := Callable(house, "_tone")
	# (what a strike lays bare: fresh render, pale against the weathered
	# face, and under a shell's blast the brick behind it; or fresh brick
	# or stone)
	var rendered: bool = BuildingMaterials.value(material, "finish", "render") == "render"
	var chips: Color = wall.lightened(0.18).lerp(Color(0.72, 0.7, 0.66), 0.5) if rendered else wall.lightened(0.2)
	var raw: Color = BuildingMaterials.color("brick") if rendered else wall.darkened(0.15)
	if house.variant == 1 and war.randf() < 0.55:
		BuildingWeathering.streaks(k, 0.0, 1.0, 1.3, surf, tone, war)
	if house.variant != 0 and war.randf() < 0.07:
		var gap: Rect2 = gaps[0]
		# (on a ruin, no higher than what's left of the wall over it)
		var soot_top := RuinWalls.crown_low(crown, -gap.size.x * 0.5 - 0.5, gap.size.x * 0.5 + 0.5) if house._ruined else 2.85
		if not house._ruined or soot_top - gap.end.y >= 0.5:
			BuildingWeathering.soot(k, 0.0, gap.end.y, gap.size.x, soot_top, surf, tone, war, wall_len * 0.5 - 0.05)
	# the years' dirt: grime under the eaves, rain splashed up its foot
	# (none on boards or sheet, whose laps stand proud of the face; a stream
	# of its own)
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	if finish in ["render", "brick", "stone", "panels", "cast"]:
		var grime := RandomNumberGenerator.new()
		grime.seed = rng.seed ^ 0x6d1e7a
		var rects: Array = []
		for b: Array in house._body:
			rects.append(b[0])
		BuildingWeathering.grime(k, wall_len, 2.9, rects, surf, tone, 1.0 if rendered else 0.55, grime)
	# a crack up or down from a window's corner in the render (a stream of its
	# own): one window in four
	if house.variant == 1 and rendered:
		var settle := RandomNumberGenerator.new()
		settle.seed = rng.seed ^ 0x5e771e
		if settle.randf() < 0.25:
			var sx := -1.0 if settle.randf() < 0.5 else 1.0
			if settle.randf() < 0.6 and not house._ruined:
				BuildingWeathering.crack(k, Vector2(sx * 0.73, 2.13), sx, 2.84, wall, settle)
			else:
				BuildingWeathering.crack(k, Vector2(sx * 0.76, 0.93), sx, 0.36, wall, settle)
	# (on a ruin, the war's marks keep to its body, under its broken crown,
	# as if the crown were an opening)
	var marked: Array = gaps + [Rect2(-wall_len, RuinWalls.CUT - 0.1, wall_len * 2.0, 2.0)] if house._ruined else gaps
	if war.randf() < 0.22:
		BuildingWeathering.pocks(k, Vector2(war.randf_range(-wall_len * 0.35, wall_len * 0.35), war.randf_range(1.0, 2.2)), war.randf_range(0.5, 1.1), war.randi_range(8, 20), chips, war, marked, wall_len * 0.5)
	if house.variant == 0 and war.randf() < 0.07:
		var r := war.randf_range(0.32, 0.45)
		var room_x := wall_len * 0.5 - r * 1.9 - 0.05
		if room_x > 0.0:
			var sx := war.randf_range(-room_x, room_x)
			var sy := war.randf_range(1.25, 1.9)
			if house._ruined:
				sy = minf(sy, RuinWalls.CUT - r * 1.85)
			BuildingWeathering.scar(k, Vector2(sx, sy), r, surf, tone, raw, chips, war, marked, wall_len * 0.5)
	var at_window := war.randf()
	var lamp_side := 0.0
	var shot_out := false
	# inside: the room's paint and skirting, what hangs on its walls
	var room := house._kit(life).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0))
	# (a wall doesn't know which house it is, so the paint follows the house's
	# colour: every wall of a room the same)
	# (a barn is bare boards inside: no paint, pictures or radiators)
	var barn := material == "timber"
	if not barn:
		var paint: Color = BuildingFurnishings.INTERIORS[(ci * 4 + 1) % BuildingFurnishings.INTERIORS.size()]
		if house._ruined:
			RuinWalls.build_lining(house, room, wall_len, gaps, paint, BuildingMaterials.value(material, "finish", "") == "stone")
			# (what fell on the floor along its foot, a stream of its own)
			var fell := RandomNumberGenerator.new()
			fell.seed = rng.seed ^ 0x3a5e7d
			var doors: Array = []
			for g: Rect2 in gaps:
				if g.position.y < 0.1:
					doors.append(Vector2(-g.end.x, -g.position.x))
			BuildingWeathering.fallen_in(house._kit(fell).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0)), wall_len, doors, paint, fell)
			# (and what's fixed to it the fire scorched and its smoke blackened,
			# the higher the more; nothing hangs on it any more)
			room.soot = 0.88
		else:
			BuildingFurnishings.lining(room, wall_len, 3.0, gaps, paint, "room_plaster")
		match house.variant:
			0:
				# what stands against a wall with no window or door in it (a
				# stream of its own, so the rest of the wall is as it was);
				# pictures and a shelf over it, unless it's tall
				var home := RandomNumberGenerator.new()
				home.seed = rng.seed ^ 0x40e5c1
				if house.shop:
					# (a shop's: its shelving, a cooler, a rack of fruit)
					BuildingInteriors.shop_wall(room, wall_len, home)
				elif (home.randf() >= 0.8 or not BuildingInteriors.against_wall(room, wall_len, home)) and not house._ruined:
					BuildingFurnishings.wall_things(room, wall_len)
			1:
				BuildingFurnishings.radiator(room, 0.0, 1.0)
	elif house.variant == 0 and not house._ruined:
		# (a barn's: the tools hung up over what's stood against it, from a
		# stream of their own; a burned barn's burned or fell with its frame)
		var tools := RandomNumberGenerator.new()
		tools.seed = rng.seed ^ 0x6a2b07
		BuildingFarm.wall_tools(room, wall_len, tools)
	match house.variant:
		3:
			# a shop's window, in the shop's own paint (the fascia's colours),
			# its stock set out behind the glass; a lamp on in some by night
			var paint := BuildingShops.paint(ci)
			var sw := Structure.shop_window_w(wall_len)
			var sopts := {"frame": paint, "glazing": 0.45}
			if life.randf() < 0.4 and not house.dark:
				sopts["lit"] = true
				sopts["glazing"] = 0.8
				house._lit_glass = true
			elif life.randf() < 0.5:
				sopts["glazing"] = 0.8
			if at_window < 0.3:
				sopts["tape"] = true
			BuildingOpenings.shopfront(k, Vector3(0, (house.SHOP_SILL + house.SHOP_HEAD) * 0.5, 0), Vector2(sw, house.SHOP_HEAD - house.SHOP_SILL), sopts)
			BuildingShops.display(k, sw - 0.1, house.SHOP_SILL, paint, life)
		1:
			var opts := {"material": material, "wall": wall, "frame": trim}
			# who lives here: curtains or a blind or nets (or none, in an empty
			# house), a lamp left on; flowers under some windows
			opts["curtains"] = ["drapes", "drapes", "blind", "nets", ""][life.randi() % 5]
			opts["curtain"] = BuildingFurnishings.FABRICS[life.randi() % BuildingFurnishings.FABRICS.size()]
			# (and a house still lived in keeps its glass; its lamps are out
			# once it's a ruin, or hit; a barn has none)
			var lived := life.randf() < 0.35 and not barn and not house._ruined
			shot_out = not lived and not barn
			if house._ruined:
				# (a burned house's: its curtains burned, its glass gone with
				# the heat, a few shards left in the putty)
				opts["curtains"] = ""
				opts["glazing"] = 0.0
				opts["cracked"] = 0.3
			if lived:
				if not house.dark:
					opts["lit"] = true
					house._lit_glass = true
				opts["glazing"] = 0.85
			if barn:
				opts["curtains"] = ""
			elif house.shop and opts["curtains"] != "blind":
				opts["curtains"] = ""  # (a shop's window: a blind, or nothing)
			if rng.randf() < 0.45:
				opts["shutters"] = [Color(0.24, 0.36, 0.27), Color(0.31, 0.39, 0.46), Color(0.36, 0.25, 0.16), Color(0.5, 0.22, 0.17)][(ci + 1) % 4]
				opts["shutter"] = "louvred" if rng.randf() < 0.5 else "boarded"
				var open: Array = []
				for i in 2:
					if house._ruined:
						# (a burned house's hang wide, blistered and scorched
						# nearly black, or have come off their hinges)
						open.append(rng.randf_range(0.5, 1.45) if rng.randf() < 0.55 else (null as Variant))
					else:
						open.append(rng.randf_range(0.0, 0.2) if rng.randf() < 0.85 else (null as Variant))
				opts["open"] = open
				if house._ruined:
					opts["shutters"] = (opts["shutters"] as Color).lerp(Color(0.08, 0.072, 0.065), 0.62)
			# (tape on the glass of a house still lived in; boards or sandbags
			# where the war has been)
			if at_window < 0.3 and lived:
				opts["tape"] = true
			# (a burned house's frames scorched, its reveals smoked)
			k.soot = 0.85 if house._ruined else 0.0
			BuildingOpenings.window(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), opts)
			k.soot = 0.0
			var bagged := at_window >= 0.38 and at_window < 0.44
			var boarded := not opts.has("shutters") and at_window >= 0.3 and at_window < 0.38
			if boarded:
				BuildingWeathering.boards(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), war)
			elif bagged:
				BuildingWeathering.sill_bags(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), war)
			# (no flowers under boards or sandbags)
			if not opts.has("shutters") and life.randf() < 0.25 and not bagged and not boarded and not barn and not house._ruined:
				BuildingFurnishings.window_box(k, 0.0, 1.0, 1.1, [Color(0.75, 0.12, 0.12), Color(0.85, 0.45, 0.6), Color(0.9, 0.75, 0.2), Color(0.55, 0.3, 0.7)][life.randi() % 4])
		2:
			var w := 1.9
			# (a ruin's hood burned and came down with its roof, its frame smoked)
			k.soot = 0.85 if house._ruined else 0.0
			BuildingOpenings.doorway(k, Vector3.ZERO, Vector2(w, 2.2), {"material": material, "wall": wall, "frame": trim, "hood": rng.randf() < 0.3 and not house._ruined,
				"hood_col": Res.vary(BuildingMaterials.color("roof_tile"), 0.1, rng)})
			k.soot = 0.0
			if wall_len > 2.6 and life.randf() < 0.55:
				lamp_side = 1.0 if life.randf() < 0.5 else -1.0
				BuildingFurnishings.lantern(k, Vector3((w * 0.5 + 0.3) * lamp_side, 2.05, 0), Color(0.12, 0.12, 0.11), not house.dark)
				house._lit_glass = house._lit_glass or not house.dark
			# double doors: shut (till someone comes through), or swung in -
			# one may be gone. Each leaf hangs on its own hinge so it can swing.
			var dc: Color = [Color(0.26, 0.2, 0.16), Color(0.22, 0.32, 0.26), Color(0.26, 0.31, 0.4), Color(0.34, 0.15, 0.12)][(ci + 2) % 4]
			house._door_leaves = []
			for sx: float in [-1.0, 1.0]:
				var lost := rng.randf() < 0.25
				var a: float = -sx * rng.randf_range(1.0, 1.55)
				if lost and not house.door_shut:
					continue
				var pv := Node3D.new()
				pv.position = Vector3(sx * (w * 0.5 - 0.09), 0, house.DOOR_Z)
				pv.rotation.y = 0.0 if house.door_shut else a
				house.model.add_child(pv)
				# (a burned house's doors scorched nearly black)
				var lk := BuildingKit.nodes(pv, rng)
				lk.soot = 0.7 if house._ruined else 0.0
				# (up behind the frame's head, or the daylight comes in over them)
				BuildingOpenings.leaf(lk, Vector2(0.88, 2.15), "ledged" if barn else "panelled", dc, -sx)
				house._door_leaves.append([pv, a])
	if house._ruined and not barn:
		# an opening's reveals, where the flames poured out of it: charred
		# black up under its head, smoked down its sides, ash on its sill
		for g: Rect2 in gaps:
			var h := g.size.y
			k.block(Vector3(g.size.x, 0.006, 0.4), Vector3(g.get_center().x, g.end.y - 0.003, -0.2), "plaster", Color(0.06, 0.055, 0.05), Vector3.ZERO, false)
			for sx: float in [-1.0, 1.0]:
				var jx := g.get_center().x + sx * (g.size.x * 0.5 - 0.003)
				k.block(Vector3(0.006, h * 0.55, 0.4), Vector3(jx, g.end.y - h * 0.275, -0.2), "plaster", Color(0.08, 0.072, 0.065), Vector3.ZERO, false)
				k.block(Vector3(0.006, h * 0.45, 0.4), Vector3(jx, g.position.y + h * 0.225, -0.2), "plaster", Color(0.2, 0.18, 0.16), Vector3.ZERO, false)
			if g.position.y > 0.1:
				k.block(Vector3(g.size.x, 0.006, 0.4), Vector3(g.get_center().x, g.position.y + 0.003, -0.2), "plaster", Color(0.26, 0.245, 0.23), Vector3.ZERO, false)
			# and outside, the smoke that poured out of its top licked up the
			# face either side of it, black at its edge, thinning away
			var lick := minf(0.4, wall_len * 0.5 - g.end.x - 0.02)
			var y0 := g.position.y + g.size.y * 0.45
			if lick > 0.12 and RuinWalls.CUT - y0 > 0.2:
				for sx: float in [-1.0, 1.0]:
					var rx := g.end.x if sx > 0.0 else g.position.x - lick
					BuildingWeathering.stain(k, Rect2(rx, y0, lick, RuinWalls.CUT - y0), surf, Callable(house, "_tone"), Color(0.09, 0.085, 0.08), func(u: float, v: float) -> float:
						var near := 1.0 - u if sx > 0.0 else u
						return pow(near, 1.3) * pow(v, 0.7) * 1.25, 4, 4, 6 if sx > 0.0 else 5)
	if house._ruined:
		RuinWalls.build_crown(house, house._kit(rng), wall_len, material, wall, crown, null if barn else BuildingFurnishings.INTERIORS[(ci * 4 + 1) % BuildingFurnishings.INTERIORS.size()], rng, gaps)
	fixtures(house, k, rng, wall_len, barn, ivied, lamp_side)
	# a ruined or shelled house sheds debris at the foot of its walls, and a
	# shot-out window its glass on the ground under it (a stream of its own,
	# so nothing else about the wall changes)
	var fall := RandomNumberGenerator.new()
	fall.seed = rng.seed ^ 0x6b1d5e
	if house.dark and (house._ruined or not barn):
		# (what the wall was built of: its own brick or stone, or the common
		# brick under a house's render, and the render off its face; a
		# burned barn's charred boards)
		BuildingWeathering.spill(k, wall_len, wall, fall, finish, MaterialPresets.COMMON_BRICK if finish == "render" else wall)
	if shot_out and fall.randf() < 0.7:
		BuildingWeathering.shards(k, 0.0, 1.3, fall)


## What's fixed to the outside of a house wall (`k` at its face): on a plain
## wall, the cabinet the mains come in at, an outside tap (a hose on a hook
## by some), an air conditioner on brackets or on a pad at its foot, a dish on
## an arm (its top clear of the gutter); by a front door the house's number, a letterbox
## (on the side the lamp isn't), a mat on the step. Kept clear of the corners
## and the downpipes there, and of ivy. A barn has only its meter and tap.
## Drawn from a stream of its own, so nothing else about the wall changes.
static func fixtures(house: Structure, k: BuildingKit, rng: RandomNumberGenerator, wall_len: float, barn: bool, ivied: bool, lamp_side: float) -> void:
	var fix := RandomNumberGenerator.new()
	fix.seed = rng.seed ^ 0x2f1d7a3b
	var room := wall_len * 0.5 - 0.6
	var pick := fix.randf()
	var at := fix.randf()
	if PeriodDress.on != "":
		return  # (no mains, no water, no post: nothing has worked here for years)
	if house.variant == 0 and not ivied and room > 0.3:
		if pick < 0.08:
			var gas := fix.randf() < 0.4
			BuildingFittings.meter_box(k, Vector3(lerpf(-room + 0.25, room - 0.25, at), 0.0 if gas else fix.randf_range(0.4, 0.7), 0), gas)
		elif pick < 0.16:
			var hose: Variant = BuildingFittings.HOSES[fix.randi() % BuildingFittings.HOSES.size()] if fix.randf() < 0.55 else null
			BuildingFittings.tap(k, Vector3(lerpf(-room, room - (0.6 if hose != null else 0.1), at), 0.55, 0), hose)
		elif pick < 0.23 and not barn and room > 0.5:
			var cx := lerpf(-room + 0.4, room - 0.54, at)
			# (a ruin's wall may no longer stand as high as a unit up on it, nor
			# a dish's arm: its unit's on a pad at its foot, its dish gone)
			if fix.randf() < 0.55 and not house._ruined:
				BuildingFittings.wall_unit(k, Vector3(cx, fix.randf_range(1.75, 2.05), 0))
			else:
				k.box(Vector3(0.95, 0.08, 0.52), Vector3(cx, 0.04, 0.3), "concrete", Color(0.55, 0.54, 0.5))
				BuildingFittings.ac_unit(k, Vector3(cx, 0.08, 0.28))
		elif pick < 0.29 and not barn and not house._ruined:
			BuildingFittings.wall_dish(k, Vector3(lerpf(-room + 0.4, room - 0.4, at), fix.randf_range(1.85, 2.1), 0),
				Vector3(fix.randf_range(0.8, 1.0), fix.randf_range(-0.6, 0.6), 0))
	elif house.variant == 2 and not barn:
		# the number and letterbox on the wall beside the door, the lamp's
		# other side
		var side := -lamp_side if lamp_side != 0.0 else (1.0 if at < 0.5 else -1.0)
		var sx := side * (0.95 + wall_len * 0.5) * 0.5
		if wall_len > 2.45 and pick < 0.7:
			var c: Array = BuildingFittings.NUMBERS[fix.randi() % BuildingFittings.NUMBERS.size()]
			BuildingFittings.house_number(k, Vector3(sx, 1.72, 0), fix.randi_range(1, 98), c[0], c[1])
		if wall_len > 2.45 and fix.randf() < 0.35:
			BuildingFittings.letterbox(k, Vector3(sx, 1.15, 0), BuildingFittings.LETTERBOXES[fix.randi() % BuildingFittings.LETTERBOXES.size()])
		if fix.randf() < 0.5:
			BuildingFittings.doormat(k, Vector3(0, 0.14, 0.3), BuildingFittings.MATS[fix.randi() % BuildingFittings.MATS.size()])


## A house roof: tiled and pitched (ridge along the long side, gable ends in
## the walls' colour, eaves) or flat with a parapet and the clutter people put
## on flat roofs. variant: colour index * 2 + style.
## A house's roof (BuildingRoofs), in the house's own materials: pitched and
## tiled, with fascia and barge boards in its paint, gutters and downpipes,
## the gables in its walls' render, brick or stone and often a chimney; or
## flat, behind a coped parapet with a scupper and downpipe, the plant on it
## (a water tank, an air conditioner, a dish).
static func roof(job: StructureModelJob) -> void:
	var house := job.st
	var rng := job.rng
	# (a roof over more than the ground floor: the storeys under it first)
	if house.size.y > BuildingStoreys.GROUND + 0.5:
		house._storey_model(rng)
	var ci: int = house.variant / 2
	var material := BuildingMaterials.house(ci)
	if material == "church":
		ChurchModel.roof(house, rng, ci)
		return
	var wall_col := BuildingMaterials.house_color(ci, house.HOUSE_COLORS[ci % house.HOUSE_COLORS.size()])
	var trim: Color = house.HOUSE_TRIMS[ci % house.HOUSE_TRIMS.size()]
	var h := house.size.y
	var long_x := house.size.x >= house.size.z
	var long_side := house.size.x if long_x else house.size.z
	var short_side := house.size.z if long_x else house.size.x
	var k := house._kit(rng).at_point(Vector3.ZERO, Vector3(0, 0.0 if long_x else PI * 0.5, 0))
	k.sink.cast_all = true
	# what a man inside sees over his head (a storey's floor slab is a ceiling
	# already: BuildingStoreys.upper)
	var over := h > BuildingStoreys.GROUND + 0.5
	# (the beams run across the house: along its z, or its x where it's deeper than wide)
	var across := Vector2(0, 1).rotated(-house.yaw) if long_x else Vector2(1, 0).rotated(-house.yaw)
	var turned := absf(across.x) > absf(across.y)
	if over:
		BuildingRoofs.ceiling(k, long_side, short_side, BuildingStoreys.GROUND - 0.21, false, turned)
	elif material != "timber" or house.variant % 2 != 0:
		BuildingRoofs.ceiling(k, long_side, short_side, h - 0.05, true, turned)
	if house.variant % 2 == 0:
		# (the same draws as ever: clay or not, and how far its shade is off;
		# which clay or slate it is comes from a stream of its own)
		var clay := rng.randf() < 0.75
		var shade := rng.randf_range(-0.12, 0.12) if clay else 0.0
		var kind_rng := RandomNumberGenerator.new()
		kind_rng.seed = rng.seed ^ 0x2007c0
		var tint := BuildingMaterials.roof_color(clay, shade, kind_rng)
		var barn := material == "timber"
		var covering := "roof_sheet" if barn else "roof_tile"
		if barn:
			# rusted, galvanised or painted red sheet, dulled by the weather
			tint = BuildingMaterials.BARN_SHEET[posmod(ci / BuildingMaterials.HOUSE.size() + 1, 3)]
		var end := long_side * 0.5 - 0.3
		# its form: a third of them hipped, pitched anywhere from 24 to 36
		# degrees (a stream of its own, so tints and chimneys stay as they were)
		var form := RandomNumberGenerator.new()
		form.seed = rng.seed ^ 0x40f5ca1e
		var pitch := form.randf_range(24.0, 36.0)
		var hipped := form.randf() < 0.35 and not barn and house.party == 0
		if barn:
			pitch += 4.0
		var fx := long_side * 0.5 + 0.2
		var fz := short_side * 0.5 + 0.2
		house.roof_pitch = pitch
		house.roof_hipped = hipped
		house._roof_form = {"L": long_side, "W": short_side, "h": h, "pitch": pitch, "fx": fx, "fz": fz, "hipped": hipped, "barn": barn,
			"ang": 0.0 if long_x else PI * 0.5, "th": BuildingMaterials.value(covering, "thickness", 0.09)}
		var ropts := {"gable_material": material, "gable_col": wall_col, "trim": trim, "gable_inset": -0.07, "gutters": true,
			"downpipes": [[end, 1.0], [-end, -1.0]], "wall_face": fz, "wall_face_x": fx}
		# (grass in the gutters of a house in three, from a stream of its own)
		var silt := RandomNumberGenerator.new()
		silt.seed = rng.seed ^ 0x6e7d5
		if silt.randf() < 0.35:
			ropts["weeds"] = silt
		var rise := BuildingRoofs.hip(k, long_side, short_side, h, pitch, 0.35, covering, tint, ropts) if hipped else BuildingRoofs.gable(k, long_side, short_side, h, pitch, 0.35, covering, tint, ropts)
		if barn and not over:
			BuildingRoofs.trusses(k, long_side, short_side, h, pitch, fz)
		if barn:
			# a loft door high in each gable end, a hoist beam over it
			for e: float in [-1.0, 1.0]:
				var loft := k.at_point(Vector3(e * (long_side * 0.5 + 0.2), h + 0.2, 0), Vector3(0, e * PI * 0.5, 0))
				# (boards in the barn's colour, framed, ledged and braced in white)
				loft.box(Vector3(1.3, 1.25, 0.05), Vector3(0, 0.62, 0.02), "wood_painted", wall_col.darkened(0.15))
				for y: float in [0.05, 1.2]:
					loft.plate(Vector3(1.42, 0.1, 0.03), Vector3(0, y, 0.06), "paint", trim)
				for x: float in [-0.66, 0.66]:
					loft.plate(Vector3(0.1, 1.25, 0.03), Vector3(x, 0.62, 0.06), "paint", trim)
				loft.plate(Vector3(0.1, 1.5, 0.03), Vector3(0, 0.62, 0.065), "paint", trim, Vector3(0, 0, 0.82))
				loft.plate(Vector3(1.25, 0.08, 0.03), Vector3(0, 0.62, 0.07), "paint", trim)
				loft.bar(Vector3(0, 1.75, -0.1), Vector3(0, 1.75, 0.85), 0.14, 0.14, "wood_dark", Color(0.3, 0.23, 0.16))
		var life := RandomNumberGenerator.new()
		life.seed = rng.seed ^ 0x5eed11fe
		var aerial := life.randf() < 0.5
		if rng.randf() < 0.6 and not barn:
			var z := short_side * 0.18
			var cx := rng.randf_range(-long_side * 0.3, long_side * 0.3)
			var stack_col := Res.vary(BuildingMaterials.color("brick"), 0.08, rng)
			var stack := Vector2(0.6, 0.6)
			# two gabled roofs in five carry the stack on a gable wall, astride
			# the ridge, as a cottage's fireplace on its end wall does (a stream
			# of its own, so the roof's other draws are as they were); never on
			# an end shared in a terrace, where the next roof runs on over it
			# (the gables are the house's ends only when the ridge runs along x)
			var where := RandomNumberGenerator.new()
			where.seed = rng.seed ^ 0x9ab1e5
			if not hipped and where.randf() < 0.4:
				var shares := house.party if long_x else 0
				var e := -1.0 if where.randf() < 0.5 else 1.0
				if (shares & (1 if e < 0.0 else 2)) != 0:
					e = -e
				if (shares & (1 if e < 0.0 else 2)) == 0:
					cx = (fx - 0.3) * e
					z = 0.0
					stack = Vector2(0.6, 0.9)
			# seated on the lowest point of the roof under it
			var foot_v := INF
			for px: float in [cx - stack.x * 0.5, cx + stack.x * 0.5]:
				for pz: float in [z - stack.y * 0.5, z + stack.y * 0.5]:
					foot_v = minf(foot_v, BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped))
			foot_v -= 0.05
			# (the covering's top anywhere over the walls, for the lead round it)
			var cover := float(house._roof_form.th) / cos(deg_to_rad(pitch))
			var roof_top := func(px: float, pz: float) -> float:
				return BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped) + cover
			BuildingFittings.chimney(k, Vector3(cx, foot_v, z), stack, h + rise + 0.5,
				"brick", stack_col, 2, roof_top)
			house._roof_form["chimney"] = Vector3(cx, 0, z)
			if aerial:
				# lashed to the stack, above its pots
				# (on the inner side of a stack on the gable, so it stays over the roof)
				var ax := cx - 0.33 if cx > fx - 0.5 else cx + 0.33
				BuildingFurnishings.aerial(k, Vector3(ax, h + rise - 0.4, z), 1.9, life.randf_range(-0.6, 0.6))
		elif aerial and not barn:
			var ax := long_side * 0.38 if not hipped else maxf(0.0, fx - fz - 0.2)
			BuildingFurnishings.aerial(k, Vector3(ax, h + rise - 0.06, 0), 1.4, life.randf_range(-0.6, 0.6))
		# wear and mending on the back slope: a tarp weighted down over a hole,
		# or a hole with the battens showing; a skylight in some
		var patch := RandomNumberGenerator.new()
		patch.seed = rng.seed ^ 0x7a39e5
		var lift: float = BuildingMaterials.value("roof_tile", "thickness", 0.09) / cos(deg_to_rad(pitch))
		var reach := (fx - fz) * 0.5 + 0.6 if hipped else long_side * 0.3
		var roll := patch.randf()
		if roll < 0.18:
			var px := patch.randf_range(-reach, reach)
			var pz := -fz * patch.randf_range(0.35, 0.6)
			# (kept short of the hips, a metre clear either side at least: a
			# hip's slope narrows toward its ridge)
			var top_z := absf(pz) - 1.05 * cos(deg_to_rad(pitch))
			var span := (fx - fz + top_z if hipped else fx - 0.1) - 0.25
			px = clampf(px, -maxf(0.0, span - 1.0), maxf(0.0, span - 1.0))
			var on := k.moved(Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(pitch)), Vector3(px, BuildingRoofs.underside(fx, fz, h, pitch, px, pz, hipped) + lift, pz)))
			if roll < 0.12:
				BuildingWeathering.tarp(on, patch, (fz + 0.35 + pz) / cos(deg_to_rad(pitch)), span - absf(px))
			else:
				BuildingWeathering.hole(on, patch)
		if patch.randf() < 0.15:
			var sx := patch.randf_range(-reach, reach) * 0.6
			var sz := fz * 0.45
			var lamp := patch.randf() < 0.4 and not house.dark
			house._lit_glass = house._lit_glass or lamp
			BuildingFurnishings.skylight(k.moved(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(pitch)), Vector3(sx, BuildingRoofs.underside(fx, fz, h, pitch, sx, sz, hipped) + lift, sz))),
				lamp)
		# moss and lichen on the tiles, most on the back (shadier) slope: green
		# where it holds the damp, pale where it's dry (a stream of its own)
		var growth := RandomNumberGenerator.new()
		growth.seed = rng.seed ^ 0x11c4e7
		var tile_tone := Mats.tint_for("roof_tile", tint)
		var on_tile := func(_p: Vector2) -> Color: return tile_tone
		for i in (growth.randi_range(2, 4) if not barn else 0):
			var side := -1.0 if growth.randf() < 0.7 else 1.0
			var r := growth.randf_range(0.6, 1.2)
			var lz := side * fz * growth.randf_range(0.4, 0.68)
			# (inside its own slope: clear of the hips and the verges)
			var room := (fx - fz + absf(lz) - r * 1.7) if hipped else (long_side * 0.5 - 0.2 - r)
			if room <= 0.0:
				continue
			var lx := growth.randf_range(-room, room)
			var pale := growth.randf() < 0.4
			var ph := growth.randf() * TAU
			# (mottled: how thick it grows at each point of the patch's grid)
			var mottle := PackedFloat32Array()
			for m in 15 * 15:
				mottle.append(growth.randf())
			var face := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz))).at_point(Vector3.ZERO, Vector3(-PI * 0.5, 0, 0))
			BuildingWeathering.stain(face, Rect2(-r, -r * 0.8, r * 2.0, r * 1.6), "roof_tile", on_tile, Color(1.2, 1.4, 1.12) if pale else Color(0.6, 0.72, 0.42), func(u: float, v: float) -> float:
				var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
				# (its edge wanders in a few uneven lobes: no two alike, never a star)
				var d := q.length() * (1.0 + 0.17 * sin(q.angle() * 2.0 + ph) + 0.11 * sin(q.angle() * 3.0 - ph * 1.7) + 0.06 * sin(q.angle() * 7.0 + ph * 0.6))
				# (in clumps, thickest in the middle)
				var spots := 0.35 + 0.65 * mottle[roundi(v * 14.0) * 15 + roundi(u * 14.0)]
				return clampf((1.0 - d) * 1.6, 0.0, 1.0) * spots, 14, 14)
		# tiles shaken off by the blasts round about or slipped (a stream of
		# its own): a few places on most tiled roofs, each in its own slope
		var shaken := RandomNumberGenerator.new()
		shaken.seed = rng.seed ^ 0x511b7e
		for i in (shaken.randi_range(0, 5) if not barn else 0):
			var side := -1.0 if shaken.randf() < 0.5 else 1.0
			var lz := side * fz * shaken.randf_range(0.25, 0.85)
			var room := (fx - fz + absf(lz) - 0.9) if hipped else (long_side * 0.5 - 0.6)
			if room <= 0.0:
				continue
			var lx := shaken.randf_range(-room, room)
			var on := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz)))
			BuildingWeathering.slipped(on, shaken, tint, side)
		# and a roof in four mended in a patch or two of newer tiles (a stream
		# of its own)
		var mend := RandomNumberGenerator.new()
		mend.seed = rng.seed ^ 0x3e711e
		if not barn and mend.randf() < 0.25:
			for i in mend.randi_range(1, 2):
				var side := -1.0 if mend.randf() < 0.5 else 1.0
				var lz := side * fz * mend.randf_range(0.3, 0.7)
				var room := (fx - fz + absf(lz) - 1.4) if hipped else (long_side * 0.5 - 1.2)
				if room <= 0.0:
					continue
				var lx := mend.randf_range(-room, room)
				var on := k.moved(Transform3D(Basis(Vector3.RIGHT, side * deg_to_rad(pitch)), Vector3(lx, BuildingRoofs.underside(fx, fz, h, pitch, lx, lz, hipped) + lift, lz)))
				BuildingWeathering.retiled(on, mend, tint)
	else:
		# (years of weather on it, from a stream of its own)
		var flat_wear := RandomNumberGenerator.new()
		flat_wear.seed = rng.seed ^ 0x6a7e5d
		house.roof_pitch = 0.0
		house._roof_form = {"flat": true, "L": long_side, "W": short_side, "h": h, "ang": 0.0 if long_x else PI * 0.5}
		# (what it's covered in, from a stream of its own too: the wing's
		# roof the house's)
		var covering := RandomNumberGenerator.new()
		covering.seed = rng.seed ^ 0xdec4
		BuildingRoofs.flat(k, long_side, short_side, h, {"material": material, "col": wall_col, "wall_face": short_side * 0.5 + 0.2, "hatch": rng.randf() < 0.3, "wear": flat_wear,
			"deck": BuildingMaterials.deck_color(covering)})
		var top := h + 0.2
		# what's up there: a water tank, an air conditioner, a dish
		if rng.randf() < 0.65:
			BuildingFittings.water_tank(k, Vector3(rng.randf_range(-long_side * 0.3, long_side * 0.3), top, rng.randf_range(-short_side * 0.25, short_side * 0.25)), 0.45, 1.0,
				[Color(0.15, 0.17, 0.2), Color(0.75, 0.75, 0.72), Color(0.3, 0.42, 0.55)][rng.randi() % 3])
		if rng.randf() < 0.6:
			BuildingFittings.ac_unit(k, Vector3(rng.randf_range(-long_side * 0.35, long_side * 0.35), top, rng.randf_range(-short_side * 0.3, short_side * 0.3)), rng.randf_range(-0.3, 0.3))
		if rng.randf() < 0.45:
			BuildingFittings.dish(k, Vector3(long_side * 0.35, top, -short_side * 0.3), 0.38, Vector3(-0.9, 0.6, 0), Color(0.82, 0.82, 0.8), 0.45, true)
