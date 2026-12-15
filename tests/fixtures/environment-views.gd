extends SceneTree
## Native generated-world review: matched views, one map build, simulation held at two seconds.
## --capture-defer-draw avoids drawing the default camera during map generation.
## --capture-clip=all (or comma-separated view names) records selected views; --capture-frames sets length.
## --capture-light-sweep animates the road track-light view, with sky/exposure held.
## --capture-no-light-shadows isolates material response; label that take as a lighting fixture.
## Use --fixed-fps to define playback timing. Capture is separate from benchmarking.

const TRENCH_NET_PATH := "res://scripts/game/structures/trench_net.gd"

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var source_hashes := _source_hashes()
	var defer_draw := "--capture-defer-draw" in OS.get_cmdline_user_args()
	if defer_draw:
		RenderingServer.set_render_loop_enabled(false)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var loading_frames := 0
	while game.world == null or game.world.time < 2.0:
		await process_frame
		loading_frames += 1
		if loading_frames % 24 == 0:
			print("CAPTURE loading frames=", loading_frames, " time=", game.world.time if game.world != null else -1)
	var world = game.world
	if world.director:
		world.director.active = false
	var prefix := "build/terrain/environment-views"
	var clip := ""
	var clip_frames := 180
	var light_sweep := "--capture-light-sweep" in OS.get_cmdline_user_args()
	var capture_views := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-views="):
			capture_views = arg.get_slice("=", 1).split(",")
		if arg.begins_with("--capture-frames="):
			clip_frames = maxi(2, int(arg.get_slice("=", 1)))
		if arg.begins_with("--capture-clip="):
			clip = arg.get_slice("=", 1)
		if arg.begins_with("--capture-prefix="):
			prefix = arg.get_slice("=", 1)
	assert(DirAccess.make_dir_recursive_absolute(prefix.get_base_dir()) == OK)
	if "--capture-set=snow-bank" in OS.get_cmdline_user_args():
		await _snow_bank(world, prefix)
		quit()
		return
	world.set_physics_process(false)
	world.cam.set_process(false)
	world.cam.edge_pan = false
	if "--capture-set=trench-build" in OS.get_cmdline_user_args():
		await _trench_build(world, prefix)
		quit()
		return
	if "--capture-set=dugout-shelter" in OS.get_cmdline_user_args():
		await _dugout_shelter(world, prefix)
		quit()
		return
	var heights: PackedFloat32Array = world.terrain.landform.heights
	assert(not heights.is_empty() or "--capture-set=trenches" in OS.get_cmdline_user_args() or "--capture-set=fortifications" in OS.get_cmdline_user_args() or "--capture-set=woodland" in OS.get_cmdline_user_args() or "--capture-set=stonework" in OS.get_cmdline_user_args() or "--capture-set=trench-fittings" in OS.get_cmdline_user_args(), "The environment stage needs a generated alpine map")
	var peak_index := 0
	for i in heights.size():
		if heights[i] > heights[peak_index]:
			peak_index = i
	var n: int = world.terrain.landform.n
	var half: float = world.terrain.landform.half
	var peak := Vector3.ZERO
	if n > 0:
		peak = Vector3((peak_index % n) * 4.0 - half, 0, floori(float(peak_index) / float(n)) * 4.0 - half)
	var views := [
		["snow-close", peak, 45.0, -42.0, -0.2],
		["snow-ridge", peak, 120.0, -30.0, -0.7],
		["forest", Vector3(-400,0,-450), 350.0, -30.0, -0.2],
		["panorama", Vector3.ZERO, 900.0, -22.0, 0.7],
	]
	if "--capture-set=stonework" in OS.get_cmdline_user_args():
		var wall = null
		for candidate in world.structures:
			if candidate.skind == "house_wall" and int(candidate.size.y) == 4:
				wall = candidate
				break
		assert(wall != null, "This seed must contain a stone house")
		var focus: Vector3 = wall.position + Vector3.UP * 1.4
		views = [["stone-close", focus, 12.0, -25.0, wall.rotation.y + 0.35],
			["stone-command", focus, 50.0, -50.0, wall.rotation.y + 0.35]]
	if "--capture-set=town" in OS.get_cmdline_user_args():
		var town: Rect2 = world.town_rect
		var center := Vector3(town.get_center().x, 0, town.get_center().y)
		views = [
			["street", Vector3(-55,0,-4), 15.0, -55.0, 0.7],
			["transition", Vector3(town.position.x,0,center.z), 25.0, -55.0, 0.7],
			["town", center, 130.0, -50.0, 0.7],
		]
		for piece: Array in world.decor:
			if piece[0] != "drive" or not piece[3] is Vector3:
				continue
			var size: Vector3 = piece[3]
			var position: Vector3 = piece[1]
			if size.x > 2.5 and size.z > 3.0 and town.grow(20.0).has_point(Vector2(position.x, position.z)):
				views.append(["driveway", position, 18.0, -50.0, float(piece[2]) + PI + 0.4])
				break
		# a shop's front, from across the pavement
		for piece: Array in world.decor:
			if piece[0] == "awning" and town.has_point(Vector2(piece[1].x, piece[1].z)):
				views.append(["shopfront", piece[1], 16.0, -32.0, float(piece[2]) + PI + 0.5])
				# and from the kerb, a man's eye a little raised: the windows, the
				# stock in them, the grime on the walls
				views.append(["shopfront-kerb", piece[1], 16.0, -32.0, float(piece[2])])
				break
		# the parish church from the road it stands back from, where there is one
		for st in world.structures_near(center, 300.0):
			if st.skind == "church":
				views.append(["church", st.position, 48.0, -30.0, st.yaw + PI + 0.6])
		# a rendered house's front at a man's eye, across its garden: what
		# the years leave on a plain wall
		# (and a brick house's, and a stone house's)
		var to_sun: Vector3 = world.atmo.sun.global_basis.z
		for kerb: Array in [["house-kerb", "plaster"], ["brick-kerb", "brick"], ["stone-kerb", "stone"]]:
			for st in world.structures_near(center, 90.0):
				var out: Vector3 = Basis(Vector3.UP, st.yaw) * Vector3(0, 0, 1)
				if st.skind == "house_wall" and st.variant == 1 and BuildingMaterials.house(int(st.size.y)) == kerb[1] and not st.dark and out.dot(to_sun) > 0.45:
					views.append([kerb[0], st.position, 16.0, -32.0, st.yaw])
					break
		# a ruined house nearest the middle: its walls' broken tops close up
		# across its garden, and from the command camera (untyped: this script
		# compiles before the game's autoloads, so it can't name Structure)
		var ruin = null
		for st in world.structures_near(center, 120.0, true):
			if st.skind == "floor" and st.variant == 1 and (ruin == null or st.position.distance_to(center) < ruin.position.distance_to(center)):
				ruin = st
		if ruin != null:
			# (from its garden: the house it stood beside is on its street side)
			views.append(["ruin", ruin.position, 18.0, -38.0, ruin.yaw - 0.9])
			views.append(["ruin-command", ruin.position, 50.0, -55.0, 0.7])
		# the central crossroads close up, the square, a car park from the street
		views.append(["crossroads", center, 24.0, -48.0, 0.7])
		for piece: Array in world.decor:
			if piece[0] in ["fountain", "statue"]:
				views.append(["square", piece[1], 26.0, -45.0, 0.7])
				break
		for piece: Array in world.decor:
			if piece[0] == "lot_pave":
				views.append(["carpark", piece[1], 22.0, -38.0, float(piece[2]) + PI * 0.5 + 0.4])
				break
		# a farmstead off the country road (its hay stacked by the barn)
		for piece: Array in world.decor:
			if piece[0] == "hay":
				views.append(["farm", piece[1], 34.0, -42.0, 0.7])
				break
		# the playground (its soft surfacing marks the middle of the lot),
		# close up, and as the default battle camera sees it
		for piece: Array in world.decor:
			if piece[0] == "soft" and town.grow(20.0).has_point(Vector2(piece[1].x, piece[1].z)):
				views.append(["playground", piece[1], 15.0, -42.0, 0.7])
				views.append(["playground-battle", piece[1], 55.0, -44.1, 0.7])
				break
		# and its equipment from a few metres off, as someone walking round it
		# sees it
		for kind: String in ["swing", "slide", "spring_rider", "roundabout"]:
			for piece: Array in world.decor:
				if piece[0] == kind and town.grow(20.0).has_point(Vector2(piece[1].x, piece[1].z)):
					views.append(["playground-" + kind.replace("_", "-"), piece[1], 7.5, -30.0, 0.7])
					break
		print("CAPTURE town bounds=", town)
	if "--capture-set=hq" in OS.get_cmdline_user_args():
		# each side's HQ as its own commander first sees it (the battle starts
		# looking out from its lines: the HQ's yaw), closer from that side, from
		# the enemy's side, and from straight above (its back to the bottom)
		views = []
		for st in world.structures:
			if st.skind == "depot":
				var hq := "hq%d-" % st.team
				views.append([hq + "command", st.position, 50.0, -52.0, float(st.yaw)])
				views.append([hq + "rear", st.position, 26.0, -36.0, float(st.yaw) + 0.55])
				views.append([hq + "front", st.position, 26.0, -36.0, float(st.yaw) + PI + 0.55])
				views.append([hq + "plan", st.position, 34.0, -89.0, float(st.yaw)])
	if "--capture-set=research" in OS.get_cmdline_user_args():
		# a research post for each side where its commander puts one (behind
		# its first base, facing the enemy as the AI turns it), built, then
		# seen as the commander sees it, closer from its door side and from its
		# back, and close by its door; the battle opens hours before any is
		# built, so it's put up here
		views = []
		# (TrenchNet by path: a class named here would compile before the
		# autoloads it leans on exist)
		var trench_net = load(TRENCH_NET_PATH)
		for team in 2:
			var fobs: Array = world.rules.fobs(team)
			if fobs.is_empty():
				continue
			var fwd := Vector3.FORWARD if team == 0 else Vector3.BACK
			var yaw: float = trench_net.snap_yaw(atan2(-fwd.x, -fwd.z))  # (as Defs.yaw_of)
			var spot := Vector3.INF
			for ring in 6:
				for step in 12:
					var p: Vector3 = fobs[0].position + fwd.rotated(Vector3.UP, PI + (step - 5.5) * 0.25) * (18.0 + ring * 4.0)
					p = trench_net.snap_foot(p, "research", yaw)
					if spot == Vector3.INF and world.placement_error(team, "research", p, yaw) == "":
						spot = p
			assert(spot != Vector3.INF, "Found no room for a research post")
			var post = world.spawn("structure", {"skind": "research", "team": team, "pos": spot, "yaw": yaw, "built": true, "progress": 1.0})
			var name := "research%d-" % team
			views.append([name + "command", post.position, 55.0, -52.0, yaw])
			views.append([name + "front", post.position + Vector3(0, 1.5, 0), 22.0, -30.0, yaw + PI + 0.6])
			views.append([name + "rear", post.position + Vector3(0, 1.5, 0), 22.0, -30.0, yaw + 0.6])
			# and close, low over the T-walls: the glazing in its reveal by daylight
			views.append([name + "close", post.position + Vector3(0, 2.0, 0), 11.0, -16.0, yaw + PI + 0.75])
			# and its glazed side from a man's height (placed below)
			views.append([name + "glazing", post.position, 20.0, -30.0, yaw])
	if "--capture-set=hq-roadside" in OS.get_cmdline_user_args():
		# The generated HQ's local +x is the roadside; +z is its own rear.
		# Match both variants in the same generated world without moving them.
		views = []
		for st in world.structures:
			if st.skind == "depot":
				var frame := Basis(Vector3.UP, float(st.yaw))
				var name := "coalition" if st.team == 0 else "rebels"
				views.append([name + "-roadside-command", st.position + frame * Vector3(3, 0, 1), 50.0, -52.0, float(st.yaw) + 0.85])
				views.append([name + "-roadside-close", st.position + frame * Vector3(7, 0, 1.5), 22.0, -32.0, float(st.yaw) + 1.05])
	if "--capture-set=helipad" in OS.get_cmdline_user_args():
		# Each side's helipad where its commander might put one: on open
		# ground a little behind its first FOB, squared to the front, built.
		# From the battle camera as that side's commander sees it, and closer.
		views = []
		for pad_team in 2:
			var fob = null
			for st in world.structures:
				if st.skind == "fob" and st.team == pad_team:
					fob = st
					break
			assert(fob != null, "Each side starts with a FOB")
			var back := Vector3(0, 0, 1) if pad_team == 0 else Vector3(0, 0, -1)
			var pad_yaw: float = fob.yaw
			var spot := Vector3.INF
			for reach in range(30, 70, 4):
				for i in 12:
					var turn := ceilf(i * 0.5) * 0.3 * (1.0 if i % 2 == 0 else -1.0)
					var at: Vector3 = fob.position + Basis(Vector3.UP, turn) * back * float(reach)
					at.y = 0.0
					if world.placement_error(pad_team, "helipad", at, pad_yaw) == "":
						spot = at
						break
				if spot != Vector3.INF:
					break
			assert(spot != Vector3.INF, "A helipad fits behind the FOB")
			var pad = world.spawn("structure", {"skind": "helipad", "team": pad_team, "pos": spot, "yaw": pad_yaw, "built": true, "progress": 1.0})
			var side_name := "coalition" if pad_team == 0 else "rebels"
			views.append([side_name + "-pad-command", pad.position, 55.0, -50.0, pad_yaw])
			views.append([side_name + "-pad-close", pad.position, 20.0, -40.0, pad_yaw + 0.6])
			print("CAPTURE helipad ", side_name, " ", pad.position)
			if pad_team == 0:
				# and one on the steepest ground near there it may be built on,
				# seen from below its fall: how a pad sits on a slope
				var steep := Vector3.INF
				var fall := 0.0
				for gx in range(-90, 91, 6):
					for gz in range(-90, 91, 6):
						var at: Vector3 = fob.position + Vector3(gx, 0, gz)
						at.y = 0.0
						if Vector2(gx, gz).length() < 30.0 or world.placement_error(pad_team, "helipad", at, pad_yaw) != "":
							continue
						var lf = world.terrain.landform
						var rise: float = absf(lf.height(at + Vector3(5, 0, 5)) - lf.height(at - Vector3(5, 0, 5))) + absf(lf.height(at + Vector3(5, 0, -5)) - lf.height(at - Vector3(5, 0, -5)))
						if rise > fall:
							fall = rise
							steep = at
				if steep != Vector3.INF:
					var sloped = world.spawn("structure", {"skind": "helipad", "team": pad_team, "pos": steep, "yaw": pad_yaw, "built": true, "progress": 1.0})
					var lf2 = world.terrain.landform
					var downhill := Vector3(lf2.height(steep + Vector3(-4, 0, 0)) - lf2.height(steep + Vector3(4, 0, 0)), 0, lf2.height(steep + Vector3(0, 0, -4)) - lf2.height(steep + Vector3(0, 0, 4)))
					var look_yaw := atan2(downhill.x, downhill.z) if downhill.length() > 0.01 else pad_yaw
					views.append(["coalition-pad-slope", sloped.position, 18.0, -26.0, look_yaw])
					print("CAPTURE helipad slope ", sloped.position, " rise=", fall)
	if "--capture-set=helipad" in OS.get_cmdline_user_args():
		# (no birds across the pads: a crow over one is the wildlife, not the pad)
		world.atmo.wildlife.visible = false
		# (the grass is laid out again round the new pads, World asks for it:
		# wait for that before the first view, or it races the rebuild)
		var pad_grass = world.atmo.grass
		for i in 900:
			await process_frame
			if i > 30 and pad_grass._rebuild_t <= 0.0 and pad_grass._task < 0:
				break
	# (FL_ONLY_VIEW="name,x,z,distance,pitch,yaw": just that view, to match a
	# camera another revision chose; several separated by ";")
	if OS.has_environment("FL_ONLY_VIEW"):
		views = []
		for one in OS.get_environment("FL_ONLY_VIEW").split(";"):
			var f := one.split(",")
			views.append([f[0], Vector3(float(f[1]), 0, float(f[2])), float(f[3]), float(f[4]), float(f[5])])
	if "--capture-set=trenches" in OS.get_cmdline_user_args():
		views = [["trenches", Vector3(0, 0, -28), 24.0, -48.0, 0.5]]
	if "--capture-set=fortifications" in OS.get_cmdline_user_args():
		views = [["earthwork", Vector3(0, 0, -28), 13.0, -38.0, 0.5],
			["cut", Vector3(3, -0.6, -28), 5.5, -23.0, 0.5],
			["inside", Vector3(3, -0.6, -28), 5.5, -23.0, 0.5],
			["bunker", Vector3(0, 0, -58), 14.0, -32.0, -0.65],
			["position", Vector3(0, 0, -40), 55.0, -50.0, 0.35]]
	var eyes := {}  # name -> [eye, target]: photo views that bypass the RTS camera
	if "--capture-set=town" in OS.get_cmdline_user_args():
		# the square's bollards: both rows from the battle camera, one row from
		# the closest zoom, then the post at their corner from a man's eye, from
		# a stride off, and its foot where it's set into the paving
		var posts: Array = []
		var post_yaw := {}
		for piece: Array in world.decor:
			if piece[0] == "bollard":
				posts.append(piece[1])
				post_yaw[piece[1]] = float(piece[2])
		if posts.size() >= 2:
			# (Decor lays the two rows a post of each at a time: one along z, one along x)
			var along_z := Vector3.ZERO
			var along_x := Vector3.ZERO
			var corner_post: Vector3 = posts[0]
			var corner := Vector3(posts[0].x, posts[0].y, posts[1].z)
			for p: Vector3 in posts:
				if absf(p.x - posts[0].x) < 0.05:
					along_z += p / (posts.size() / 2.0)
				else:
					along_x += p / (posts.size() / 2.0)
				if p.distance_to(corner) < corner_post.distance_to(corner):
					corner_post = p
			views.append(["bollards", (along_z + along_x) * 0.5, 72.0, -50.0, 0.7])
			views.append(["bollards-near", along_z, 12.0, -38.0, 2.3])
			# out of the square across the row, and along it
			var out := Vector3(along_z.x - along_x.x, 0, 0).normalized()
			var side := Vector3(out.z, 0, -out.x)
			var stand: Array = [["bollard-eye", 3.6, 2.0, 1.65, 0.55], ["bollard-close", 1.25, 0.3, 0.82, 0.5], ["bollard-foot", 0.75, 0.2, 0.42, 0.12]]
			# (from a man's eye across the row; close up and at its foot from
			# the post's own carriageway side, where the bumpers mark it)
			var street: Vector3 = Basis(Vector3.UP, float(post_yaw.get(corner_post, 0.0))) * Vector3.BACK
			var along := Vector3(street.z, 0, -street.x)
			for s: Array in stand:
				var eye: Vector3 = corner_post + out * float(s[1]) + side * float(s[2])
				if s[0] != "bollard-eye":
					eye = corner_post + street * float(s[1]) + along * float(s[2])
				eye.y = world.ground_y(eye) + float(s[3])
				var target := corner_post
				target.y = world.ground_y(corner_post) + float(s[4])
				views.append([s[0], corner_post, 5.0, -30.0, 0.7])
				eyes[s[0]] = [eye, target]
		# a post whose band is half peeled (the posts' generators tell which:
		# Decor.piece_seed, BuildingFittings.bollard_band), from where the torn
		# edge shows, the oldest such post first (those are on main too)
		var fittings = load("res://scripts/game/structures/building_fittings.gd")
		var decor_script = load("res://scripts/game/structures/decor.gd")
		if fittings.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "bollard_band"):
			for i in world.decor.size():
				var piece: Array = world.decor[i]
				if piece[0] != "bollard":
					continue
				var band_rng := RandomNumberGenerator.new()
				band_rng.seed = decor_script.piece_seed(i)
				var band: Array = fittings.bollard_band(band_rng)
				if not band[1]:
					continue
				# (the torn face is the band's BOLLARD_PEEL'th, turned by its start face and the post's yaw)
				var sides: int = fittings.BOLLARD_SIDES
				var torn: Vector3 = Basis(Vector3.UP, float(piece[2])) * Basis(Vector3.UP, TAU / sides * int(band[0])) * fittings._facet_out(fittings.BOLLARD_PEEL)
				var post: Vector3 = piece[1]
				var eye: Vector3 = post + torn * 1.1
				eye.y = world.ground_y(eye) + 1.0
				var target := post
				target.y = world.ground_y(post) + 0.7
				views.append(["bollard-peeled", post, 5.0, -30.0, 0.7])
				eyes["bollard-peeled"] = [eye, target]
				print("CAPTURE peeled bollard ", i, " at ", post, " eye ", eye, " target ", target)
				break
		# the parked car nearest the middle, from a squad's height and from the
		# pavement beside it: glossy paint in the shade of the street
		var parked = null
		var middle := Vector3(world.town_rect.get_center().x, 0, world.town_rect.get_center().y)
		for st in world.structures_near(middle, 80.0):
			if st.skind == "car" and (parked == null or st.position.distance_to(middle) < parked.position.distance_to(middle)):
				parked = st
		if parked != null:
			views.append(["parked", parked.position, 12.0, -38.0, parked.yaw + 0.9])
			var flank: Vector3 = Basis(Vector3.UP, parked.yaw) * Vector3(1, 0, 0)
			for parked_side in [1.0, -1.0]:
				var eye: Vector3 = parked.position + flank * 4.5 * parked_side + Basis(Vector3.UP, parked.yaw) * Vector3(0, 0, 1.5)
				eye.y = world.ground_y(eye) + 1.6
				var target: Vector3 = parked.position
				target.y = world.ground_y(parked.position) + 0.7
				var parked_view := "parked-eye" if parked_side > 0.0 else "parked-eye-far"
				views.append([parked_view, parked.position, 5.0, -30.0, 0.7])
				eyes[parked_view] = [eye, target]
	if "--capture-set=trench-fittings" in OS.get_cmdline_user_args():
		# one close view of each kind of fitting, found in the scenario's own lines
		var fittings = load("res://scripts/game/structures/trench_fittings.gd")
		var net = load(TRENCH_NET_PATH)
		var found := {}
		for st in world.structures:
			if st.gone or not st.built:
				continue
			var key := ""
			if st.skind == "trench" and fittings.fire_bay(st):
				if net.has_recess(st):
					key = ["dugout", "funk-hole", "shelf"][fittings.recess(st)]
				else:
					key = ["timber", "iron"][fittings.revetment(st)]
			elif st.skind in ["mg_nest", "hmg_nest"] and st.variant == 1:
				key = "mg-bay"
			if key != "" and not found.has(key):
				found[key] = st
		views = []
		for key in ["dugout", "funk-hole", "timber", "iron", "mg-bay"]:
			if found.has(key):
				var st = found[key]
				views.append([key, st.position + Vector3(0, -0.4, 0), 7.5, -34.0, 0.35])
				var b := Basis(Vector3.UP, st.yaw)
				if key == "dugout":
					var rear: float = -st._enemy_side()
					views.append(["dugout-eye", st.position, 5.0, -30.0, 0.35])
					eyes["dugout-eye"] = [st.position + b * Vector3(0.75, -0.2, -rear * 0.5), st.position + b * Vector3(0, -0.5, rear * 1.75)]
				if key == "mg-bay":
					views.append(["mg-front", st.position, 5.0, -30.0, 0.35])
					eyes["mg-front"] = [st.position + b * Vector3(1.6, 0.9, -7.0), st.position + b * Vector3(0, 0.3, -1.3)]
					views.append(["mg-trench", st.position, 5.0, -30.0, 0.35])
					eyes["mg-trench"] = [st.position + b * Vector3(2.4, -0.15, 0.25), st.position + b * Vector3(0, 0.1, -1.2)]
		views.append(["line", Vector3(-6, 0, -30), 20.0, -40.0, 0.35])
		print("CAPTURE fittings ", found.keys())
	if "--slope-review" in OS.get_cmdline_user_args():
		assert(not heights.is_empty(), "Slope review requires generated geology")
		var target := Vector3(-110, 0, -130)
		var best := INF
		for x in range(-180, -70, 10):
			for z in range(-180, -70, 10):
				var point := Vector3(x, 0, z)
				var grade: float = absf(world.terrain.landform.height(point + Vector3.RIGHT * 6.0) - world.terrain.landform.height(point - Vector3.RIGHT * 6.0)) / 12.0
				if grade > 0.08 and grade < 0.18 and point.distance_squared_to(Vector3(-110, 0, -130)) < best:
					target = point
					best = point.distance_squared_to(Vector3(-110, 0, -130))
		assert(best < INF, "Review seed must provide a useful moderate slope")
		# Clear only this review footprint so foliage cannot hide foundation gaps.
		for obstacle in world.structures.duplicate():
			var offset: Vector3 = obstacle.position - target - Vector3(0,0,4)
			if obstacle.skind == "tree" and Vector2(offset.x, offset.z).length() < 17.0:
				world.despawn(obstacle)
		target.y = world.terrain.landform.height(target)
		world.spawn("structure", {"skind": "trench", "team": 1, "pos": target, "yaw": 0.0, "built": true, "progress": 1.0})
		var bunker_pos := target + Vector3(0, 0, 9)
		bunker_pos.y = world.terrain.landform.height(bunker_pos)
		world.spawn("structure", {"skind": "bunker", "team": 1, "pos": bunker_pos, "yaw": 0.0, "built": true, "progress": 1.0})
		world.terrain.tick(1 << 30)
		world.atmo.trench_net.mark_dirty()
		world.atmo.trench_net.rebuild()
		views = [["earthwork", target, 18.0, -38.0, 0.5], ["cut", target + Vector3(0,-0.6,0), 6.0, -23.0, 0.5],
			["bunker", bunker_pos, 16.0, -32.0, -0.65], ["position", target, 45.0, -50.0, 0.35]]
		print("SLOPE_REVIEW ", target, " bunker=", bunker_pos)
	var settle_frames := 12 if "--capture-set=stonework" in OS.get_cmdline_user_args() else 90
	if "--capture-set=road-types" in OS.get_cmdline_user_args():
		world.rules.rebuild_network(0)
		views = [["gravel", Vector3(3, 0, 257), 12.0, -55.0, -0.8],
			["asphalt", Vector3(-55, 0, -4), 13.0, -65.0, 0.2],
			["transition", Vector3(world.town_rect.position.x, 0, 0), 28.0, -60.0, 0.2]]
		var longest := 0.0
		var track := Vector3.ZERO
		for road: PackedVector3Array in world.roads[0]:
			for i in range(1, road.size()):
				var length := road[i - 1].distance_to(road[i])
				if length > longest:
					longest = length
					track = road[i - 1].lerp(road[i], 0.5)
		if longest <= 0.0:
			push_error("Road review requires a real supply route")
			quit(1)
			return
		views.append(["track", track, 14.0, -60.0, 0.2])
		views.append(["track-command", track, 50.0, -50.0, 0.2])
		views.append(["track-light", track, 14.0, -60.0, 0.2])
		for piece: Array in world.decor:
			if piece[0] == "drive" and piece[3] is Vector3 and piece[3].x > 2.5 and piece[3].z > 3.0:
				views.append(["driveway", piece[1], 12.0, -65.0, float(piece[2]) + PI + 0.4])
				break
		for structure in world.structures:
			if structure.skind == "bridge" and structure.variant == 0:
				views.append(["bridge", structure.position, 45.0, -50.0, 0.7])
				break
	if "--capture-set=roads" in OS.get_cmdline_user_args():
		var road: PackedVector3Array = world.roads[2][0]
		var target := road[road.size() / 4]
		views = [["shoulder", target, 20.0, -38.0, 0.7],
			["surface", target, 8.0, -32.0, 0.7],
			["route", target, 65.0, -42.0, 0.7],
			["town", Vector3(-55, 0, -4), 15.0, -55.0, 0.7]]
	if "--capture-set=woodland" in OS.get_cmdline_user_args():
		if "--woodland-before" in OS.get_cmdline_user_args():
			world.atmo.grass.woodland = null
			world.atmo.grass.request_rebuild(0.01)
		var stand := Vector3(-28, 0, -20)
		if "--woodland-generated" in OS.get_cmdline_user_args():
			var density := 0
			for tree in world.structures:
				if tree.skind != "tree" or tree.gone or world.town_rect.grow(30.0).has_point(Vector2(tree.position.x, tree.position.z)):
					continue
				var count := 0
				for neighbor in world.structures_near(tree.position, 15.0):
					if neighbor.skind == "tree":
						count += 1
				if count > density:
					density = count
					stand = tree.position
			print("WOODLAND stand=", stand, " trees=", density)
		views = [["floor", stand, 12.0, -32.0, 0.6], ["stand", stand, 30.0, -42.0, 0.6], ["eye", stand, 12.0, -8.0, 0.6]]
		settle_frames = 180
	if "--capture-set=shoreline" in OS.get_cmdline_user_args():
		var shore: float = world.water.coast_x(0.0)
		views = [["town", Vector3(330, 0, 0), 90.0, -45.0, 0.7],
			["grains", Vector3(shore - 8.0, 0, -35), 18.0, -50.0, 0.7],
			["waterline", Vector3(shore, 0, -35), 38.0, -25.0, 0.7]]
		settle_frames = 90
	if "--capture-set=coast" in OS.get_cmdline_user_args():
		var shore: float = world.atmo.ground_mat.get_shader_parameter("sea_x")
		assert(shore < half, "The coast stage needs a map with a sea")
		views = [["coast", Vector3(shore + 100.0, 0, 0), 280.0, -14.0, PI * 0.5]]
		settle_frames = 90
	if "--capture-set=rain" in OS.get_cmdline_user_args():
		views = [["valley", Vector3.ZERO, 900.0, -22.0, 0.7],
			["town", Vector3.ZERO, 80.0, -45.0, 0.7],
			["close", Vector3(-110, 0, -130), 18.0, -25.0, 0.7],
			["slope", Vector3(-400, 0, -450), 35.0, -25.0, -0.2]]
		settle_frames = 150
	if "--capture-set=river-boundary" in OS.get_cmdline_user_args():
		views = [["close", Vector3(-232.6883, 0, -world.terrain.landform.half), 130.0, -40.0, 0.7],
			["forest", Vector3(-400, 0, -450), 350.0, -30.0, -0.2], ["panorama", Vector3.ZERO, 900.0, -22.0, 0.7]]
	if "--capture-set=meadow" in OS.get_cmdline_user_args():
		views = [
			["close", Vector3(-110, 0, -130), 18.0, -45.0, 0.7],
			["wide", Vector3(-110, 0, -130), 45.0, -35.0, 0.7],
			["low", Vector3(-110, 0, -130), 18.0, -15.0, 0.7],
		]
		settle_frames = 225
		world.atmo.grass.mat.set_shader_parameter("wind", 0.0)
		world.atmo.grass.bush_mat.set_shader_parameter("wind", 0.0)
	if "--capture-set=foliage" in OS.get_cmdline_user_args():
		var target := Vector3(-110, 0, -130)
		var nearest := INF
		for structure in world.structures:
			if structure.skind != "tree" or structure.variant == 2 or (structure.variant != 1 and (structure.eid * 2654435761) % 100 < 34):
				continue
			var distance: float = structure.position.distance_squared_to(Vector3(-110, 0, -130))
			if distance < nearest:
				nearest = distance
				target = structure.position
		views = [["tree", target, 18.0, -15.0, 0.7], ["reverse", target, 18.0, -15.0, -2.4],
			["stand", target, 65.0, -30.0, 0.7]]
		settle_frames = 90
		var materials = load("res://scripts/game/rendering/mats.gd")
		materials.foliage().shader.code = materials.foliage().shader.code.replace("uniform float wind = 1.0;", "uniform float wind = 0.0;")
		world.atmo.grass.mat.set_shader_parameter("wind", 0.0)
		world.atmo.grass.bush_mat.set_shader_parameter("wind", 0.0)
	if "--capture-set=clouds" in OS.get_cmdline_user_args():
		views = []
		for quality in [0, 1, 2, 3, 4, 0]:
			views.append(["clouds-%d-%d" % [quality, views.size()], Vector3(0, 80, 0), 1250.0, -10.0, 0.7, quality])
	if "--capture-set=cloud-weather" in OS.get_cmdline_user_args():
		world.cam.cam.fov = 55.0
		views = [["off", Vector3(0, 80, 0), 1250.0, -10.0, 0.7, 0, "day"]]
		for mood in ["day", "golden", "night", "rain"]:
			views.append([mood, Vector3(0, 80, 0), 1250.0, -10.0, 0.7, 3, mood])
		views.append(["boundary", Vector3.ZERO, 900.0, -14.0, 0.7, 3, "day"])
		views.append(["shore-join", Vector3(world.water.coast_x(MapDims.HALF), 0, MapDims.HALF), 180.0, -30.0, 0.7, 3, "day"])
	if "--capture-set=cloud-distance" in OS.get_cmdline_user_args():
		world.cam.cam.fov = 55.0
		views = [
			["close", Vector3(-110, 0, -130), 18.0, -18.0, 0.7, 3, "day"],
			["tactical", Vector3.ZERO, 180.0, -42.0, 0.7, 3, "day"],
			["panorama", Vector3(0, 80, 0), 1250.0, -10.0, 0.7, 3, "day"],
			["reverse", Vector3.ZERO, 900.0, -14.0, -2.4, 3, "day"],
			["low", Vector3(0, 80, 0), 1250.0, -10.0, 0.7, 1, "day"],
			["ultra", Vector3(0, 80, 0), 1250.0, -10.0, 0.7, 4, "day"],
		]
	if "--capture-set=cloud-benchmark" in OS.get_cmdline_user_args():
		views = []
		for quality in [0, 3, 3, 0, 0, 1, 1, 0, 0, 4, 4, 0]:
			views.append(["sample-%d-q%d" % [views.size(), quality], Vector3(0, 80, 0), 1250.0, -10.0, 0.7, quality, "day"])
	if "--capture-set=cloud-boundary" in OS.get_cmdline_user_args():
		views = [["boundary", Vector3.ZERO, 900.0, -14.0, 0.7, 3, "day"]]
	if "--capture-set=coast-join" in OS.get_cmdline_user_args():
		views = [["shore-join", Vector3(world.water.coast_x(MapDims.HALF), 0, MapDims.HALF), 180.0, -30.0, 0.7, 3, "day"]]
	if "--weather-review" in OS.get_cmdline_user_args() and "--capture-set=fortifications" in OS.get_cmdline_user_args():
		var base_views := views.duplicate(true)
		views = []
		for mood in ["day", "overcast", "rain", "night"]:
			for index in [0, 1, 3]:
				var view: Array = base_views[index].duplicate()
				view[0] = String(view[0]) + "-" + mood
				view.append(3)
				view.append(mood)
				views.append(view)
		settle_frames = 120
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var records := []
	var roadside_label: Label
	if "--capture-set=hq-roadside" in OS.get_cmdline_user_args():
		var captions := CanvasLayer.new()
		root.add_child(captions)
		roadside_label = Label.new()
		roadside_label.position = Vector2(20, 16)
		roadside_label.add_theme_font_size_override("font_size", 25)
		roadside_label.add_theme_color_override("font_shadow_color", Color.BLACK)
		roadside_label.add_theme_constant_override("shadow_offset_y", 2)
		captions.add_child(roadside_label)
	for view in views:
		if not capture_views.is_empty() and view[0] not in capture_views:
			continue
		if roadside_label:
			roadside_label.text = "CURRENT · " + String(view[0]).replace("-", " ").to_upper()
		if view.size() > 6:
			world.atmo.apply_mood(view[6])
			if "--weather-review" in OS.get_cmdline_user_args():
				world.atmo.rain_wet = -1.0
				world.atmo._wet_tick(0.0)
		if view.size() > 5:
			get_root().get_node("Settings").v.mountain_clouds = view[5]
			world.atmo.mountain_clouds.apply_settings(world.atmo)
		if defer_draw:
			RenderingServer.set_render_loop_enabled(false)
		world.cam.cam.rotation = Vector3.ZERO
		world.cam.dist = view[2]
		world.cam.target_dist = view[2]
		world.cam.pitch_deg = view[3]
		world.cam.yaw = view[4]
		world.cam.focus_pos = view[1]
		world.cam._apply()
		if String(view[0]).begins_with("cut"):
			world.cam.position = view[1]
		if eyes.has(view[0]):
			world.cam.cam.global_position = eyes[view[0]][0]
			world.cam.cam.look_at(eyes[view[0]][1])
		if view[0] == "inside":
			world.cam.cam.global_position = Vector3(0.8, 0.02, -28.0)
			world.cam.cam.look_at(Vector3(4.8, -0.5, -28.3))
		if view[0] == "eye":
			var target: Vector3 = view[1] + Vector3(1.5, 0, 1.0)
			target.y = world.ground_y(target) + 2.0
			for angle in [0.6, 1.2, -0.6, -1.2]:
				var eye: Vector3 = view[1] + Vector3(sin(angle), 0, cos(angle)) * 12.0
				var clear := true
				for tree in world.structures_near(eye, 2.0):
					if tree.skind == "tree":
						clear = false
				if clear:
					eye.y = world.ground_y(eye) + 1.75
					world.cam.cam.global_position = eye
					world.cam.cam.look_at(target)
					break
		if String(view[0]).begins_with("research") and String(view[0]).ends_with("-glazing"):
			# a research post's glazed -x side from 9 m out at a man's eye, a
			# little toward its door end (the RTS camera keeps well above that)
			var b := Basis(Vector3.UP, float(view[4]))
			var target: Vector3 = view[1] + b * Vector3(-3.2, 0, -0.5)
			target.y = world.ground_y(target) + 2.0
			var eye: Vector3 = view[1] + b * Vector3(-9.5, 0, -3.0)
			eye.y = world.ground_y(eye) + 1.75
			world.cam.cam.global_position = eye
			world.cam.cam.look_at(target)
		if view[0] in ["house-kerb", "brick-kerb", "stone-kerb"]:
			# square on to the wall from 7 m out (its outside is its +z)
			var wall: Vector3 = view[1]
			var b := Basis(Vector3.UP, float(view[4]))
			var target := wall
			target.y = world.ground_y(target) + 1.5
			var eye := wall + b * Vector3(1.5, 0, 7.0)
			eye.y = world.ground_y(eye) + 1.75
			world.cam.cam.global_position = eye
			world.cam.cam.look_at(target)
		if view[0] == "shopfront-kerb":
			# from the far kerb, at a man's eye, a little along the street
			var wall: Vector3 = view[1]
			var b := Basis(Vector3.UP, float(view[4]))
			var target := wall
			target.y = world.ground_y(target) + 1.55
			var eye := wall + b * Vector3(2.2, 0, -7.5)
			eye.y = world.ground_y(eye) + 1.75
			world.cam.cam.global_position = eye
			world.cam.cam.look_at(target)
		if String(view[0]).begins_with("detail-"):
			var subject: Vector3 = view[1]
			subject.y = world.ground_y(subject) + (0.8 if view[0] == "detail-4" else 0.18)
			# Photo close-ups bypass the RTS camera's minimum ground clearance.
			var offset := Vector3(1.4, 1.0, 1.6)
			if view[0] == "detail-13":
				subject.y += 1.0
				offset = Vector3(2.7, 1.1, 3.0)
			elif view[0] == "detail-1":
				offset = Vector3(2.7, 2.4, -2.7)
			elif view[0] == "detail-4":
				offset = Vector3(1.0, 0.6, 1.0)
			world.cam.cam.global_position = subject + offset
			world.cam.cam.look_at(subject)
		if world.atmo.mood == "rain":
			world.atmo._bolt_t = 100.0
			world.atmo._flash = 0.0
		if defer_draw:
			# Build every newly visible scenery batch before paying for software-rendered warm-up frames.
			for frame in 2:
				await process_frame
			while world.structure_view != null and world.structure_view.warming():
				await process_frame
			RenderingServer.set_render_loop_enabled(true)
		if "--capture-fast" in OS.get_cmdline_user_args():
			settle_frames = 12
		for frame in (60 if String(view[0]).begins_with("detail-") else settle_frames):
			await process_frame
		while world.structure_view != null and world.structure_view.warming():
			await process_frame
		if "--capture-set=woodland" in OS.get_cmdline_user_args() and world.atmo.grass.woodland:
			var details := []
			details.resize(world.atmo.grass.woodland.meshes.size())
			details.fill(0)
			var subjects := {}
			for chunk: Array in world.atmo.grass._built.values():
				for node: MultiMeshInstance3D in chunk:
					var kind: int = world.atmo.grass.woodland.materials.find(node.material_override)
					if kind >= 0:
						details[kind] += node.multimesh.instance_count
						for i in node.multimesh.instance_count:
							var candidate := node.multimesh.get_instance_transform(i).origin
							if not subjects.has(kind) or candidate.distance_squared_to(view[1]) < (subjects[kind] as Vector3).distance_squared_to(view[1]):
								subjects[kind] = candidate
			print("WOODLAND instance counts by mesh: ", details)
			if view[0] == "floor":
				for kind in [0, 1, 3, 4, 6, 7, 9, 11, 13, 17]:
					if subjects.has(kind):
						views.append(["detail-%d" % kind, subjects[kind], 3.0, -28.0, 0.6])
		var frame_ms := 0.0
		var gpu_ms := 0.0
		if view.size() > 5 or "--capture-benchmark" in OS.get_cmdline_user_args():
			var started := Time.get_ticks_usec()
			for sample in 120:
				await process_frame
				gpu_ms += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			gpu_ms /= 120.0
			frame_ms = float(Time.get_ticks_usec() - started) / 120000.0
		await RenderingServer.frame_post_draw
		var filename: String = prefix + "-" + view[0] + ".png"
		assert(root.get_texture().get_image().save_png(filename) == OK)
		if String(view[0]) in clip.split(",") or clip == "all":
			# Launch with an explicit --fixed-fps; Godot consumes it before exposing arguments.
			var frames := prefix + "-" + String(view[0]) + "-frames"
			assert(DirAccess.make_dir_recursive_absolute(frames) == OK)
			for frame in clip_frames:
				if light_sweep and String(view[0]).ends_with("-light"):
					# Hold the sky/exposure while testing the same surface from opposing light directions.
					world.atmo.set_process(false)
					if "--capture-no-light-shadows" in OS.get_cmdline_user_args():
						world.atmo.sun.shadow_enabled = false
					var phase := (1.0 - cos(TAU * float(frame) / float(clip_frames - 1))) * 0.5
					world.atmo.sun.rotation_degrees = Vector3(-12.0, lerpf(45.0, 225.0, phase), 0)
				if "--capture-set=fortifications" in OS.get_cmdline_user_args() or "--capture-set=stonework" in OS.get_cmdline_user_args() or "--capture-orbit" in OS.get_cmdline_user_args():
					world.cam.yaw = float(view[4]) + 0.18 * sin(float(frame) * TAU / float(clip_frames))
					world.cam._apply()
				await process_frame
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(frames + "/%04d.png" % frame) == OK)
		records.append({"file": filename, "focus": str(view[1]), "zoom": view[2], "pitch": view[3], "yaw": view[4], "camera": str(world.cam.cam.global_transform), "camera_position": str(world.cam.cam.global_position), "camera_rotation": str(world.cam.cam.global_rotation), "time": world.time, "wetness": world.atmo.rain_wet, "mood": world.atmo.mood, "cloud_quality": get_root().get_node("Settings").v.mountain_clouds, "frame_ms": frame_ms, "gpu_ms": gpu_ms, "draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), "primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)})
		print("CAPTURE ", filename)
	assert(source_hashes == _source_hashes(), "Capture source changed during rendering; discard this take")
	var output := FileAccess.open(prefix + ".json", FileAccess.WRITE)
	assert(output != null)
	output.store_string(JSON.stringify({"light_sweep": light_sweep, "directional_shadows_disabled": "--capture-no-light-shadows" in OS.get_cmdline_user_args(), "seed": world.settings.get("seed", 1), "mood": world.atmo.mood, "renderer": RenderingServer.get_current_rendering_method(), "resolution": root.size, "source_sha256": source_hashes, "views": records}, "\t"))
	quit()


## Real builder orders at 30 Hz, sampled at 10 fps; no accelerated construction.
func _trench_build(world, prefix: String) -> void:
	var pos := Vector3(-90, 0, 80)
	var st = world.spawn("structure", {"skind": "trench", "team": 0, "pos": pos, "built": false, "progress": 0.0})
	var squad = world.rules.spawn_squad("engineer_team", 0, 1, pos + Vector3(0, 0, 3))
	squad.order_work(st)
	world.cam.dist = 13.0
	world.cam.target_dist = 13.0
	world.cam.pitch_deg = -38.0
	world.cam.yaw = 0.35
	world.cam.focus(pos)
	for frame in 90:
		await process_frame
	var frames := prefix + "-frames"
	assert(DirAccess.make_dir_recursive_absolute(frames) == OK)
	var records := []
	for frame in 300:
		if frame == 180:
			st.take_damage(st.max_hp * 0.9)
			squad.order_work(st)
		for tick in 3:
			world._simulate(1.0 / 30.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		assert(shot.save_png(frames + "/%04d.png" % frame) == OK)
		if frame in [10, 60, 150, 190, 299]:
			shot.save_png(prefix + "-%03d.png" % frame)
			records.append({"frame": frame, "progress": st.progress, "hp": st.hp, "built": st.built})
	print("TRENCH_CAPTURE ", JSON.stringify(records))
	var output := FileAccess.open(prefix + ".json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"fps": 10, "simulation_hz": 30, "damage_at": 18, "records": records}, "\t"))


## A squad holding the trench scenario's front line, shelled by mortars: down
## the dugout but for a sentry, then up again when it lifts. 10 frames a
## second, three real 30 Hz ticks apart, saved as JPEG for the encoder.
func _dugout_shelter(world, prefix: String) -> void:
	# let the defenders settle into the line first
	for tick in 300:
		world._simulate(1.0 / 30.0)
	var squad = null
	for sq in world.squads.values():
		if sq.team == 1 and sq.order == "defend" and Vector2(sq.centroid().x + 18.0, sq.centroid().z + 28.0).length() < 8.0:
			squad = sq
	assert(squad != null, "a squad holds the line at (-18, -28)")
	var c: Vector3 = squad.centroid()
	var st = TrenchSpots.dugout_for(world, c, 20.0)
	assert(st != null, "with a dugout at hand")
	var door: Vector3 = load(TRENCH_NET_PATH).dugout_door(st)
	world.cam.dist = 13.0
	world.cam.target_dist = 13.0
	world.cam.pitch_deg = -40.0
	world.cam.yaw = 0.3
	world.cam.focus(door + Vector3(2.5, 0, 2.5))
	for frame in 60:
		await process_frame
	var frames := prefix + "-frames"
	assert(DirAccess.make_dir_recursive_absolute(frames) == OK)
	var records := []
	for frame in 320:
		if frame == 20:
			world.rules.demo_support("mortars", c + Vector3(5, 0, -13), Vector3.RIGHT)
		for tick in 3:
			world._simulate(1.0 / 30.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		assert(shot.save_jpg(frames + "/%04d.jpg" % frame, 0.92) == OK)
		if frame % 20 == 0:
			var below := 0
			for m in squad.members:
				if m.hidden_reason == "dugout":
					below += 1
			records.append({"frame": frame, "time": snappedf(world.time, 0.1), "drill": squad.drill, "below": below, "inside": st.inside.size()})
			if frame in [0, 140, 300]:
				shot.save_png(prefix + "-%03d.png" % frame)
	print("DUGOUT_CAPTURE ", JSON.stringify(records))


func _source_hashes() -> Dictionary:
	var hashes := {}
	if "--capture-set=fortifications" in OS.get_cmdline_user_args():
		for path in ["scripts/game/structures/trench_net.gd", "scripts/game/structures/trench_earth.gdshaderinc", "scripts/game/structures/models/works_models.gd", "scripts/game/structures/structure.gd", "scripts/game/map/grass.gd", "scripts/game/structures/trench_vegetation.gdshaderinc", "scripts/game/weather/atmosphere.gd", "scripts/game/map/mapgen.gd", "scripts/game/rendering/mats.gd", "tests/fixtures/environment-views.gd"]:
			hashes[path] = FileAccess.get_sha256("res://" + path)
	return hashes


## Two matched gameplay views with simulation running: bank shape and fire response.
## Fixed 24 fps, 48 frames per view; capture is separate from performance measurement.
func _snow_bank(world, prefix: String) -> void:
	world.cam.set_process(false)
	world.cam.edge_pan = false
	var records := []
	var views := [["normal", 30.0, -35.0], ["low", 18.0, -12.0]]
	for view in views:
		world.cam.dist = view[1]
		world.cam.target_dist = view[1]
		world.cam.pitch_deg = view[2]
		world.cam.yaw = 0.0
		world.cam.focus_pos = Vector3(4, 0, -18)
		world.cam._apply()
		for warmup in 12:
			await process_frame
			await RenderingServer.frame_post_draw
		var directory: String = prefix + "-" + view[0]
		assert(DirAccess.make_dir_recursive_absolute(directory) == OK)
		var start: float = world.time
		for frame in 48:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(directory + "/%04d.png" % frame) == OK)
		records.append({"view": view[0], "zoom": view[1], "pitch": view[2], "camera": str(world.cam.cam.global_transform), "start": start, "end": world.time})
		print("SNOW_BANK_CAPTURE ", view[0], " ", start, " -> ", world.time)
	var output := FileAccess.open(prefix + ".json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"renderer": RenderingServer.get_current_rendering_method(), "seed": world.settings.get("seed", 3), "mood": world.atmo.mood, "fps": 24, "views": records, "drift_sha256": FileAccess.get_sha256("res://scripts/game/weather/snow_drift.gd"), "fixture_sha256": FileAccess.get_sha256("res://tests/fixtures/environment-views.gd")}, "\t"))
