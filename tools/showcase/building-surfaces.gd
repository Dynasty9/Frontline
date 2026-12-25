extends Node
## A fixed studio for buildings, built from the same preview models as the
## Field Manual. No world simulation, so the same subject renders identically
## on two revisions.
## godot --path . tools/showcase/building-surfaces.tscn -- --building-out=/tmp/buildings
## Add --building-kinds=house_pitched,barracks,... for a selection, --building-single
## for one large close-up per image, --building-rear for the back quarter, and
## --building-components for the shared construction parts on their own,
## --building-motion for a grazing-light and distance sweep at --fixed-fps 12.
## --building-night for the lamps lit and the sun down. Any
## structure kind can be named with its side (and variant): barricade:1:0.

const BUILDING_FARM_PATH := "res://scripts/game/structures/building_farm.gd"
const BUILDING_STREET_PATH := "res://scripts/game/structures/building_street.gd"
const STRUCTURE_PATH := "res://scripts/game/structures/structure.gd"

const SUBJECTS := ["house_pitched", "house_flat", "house_window", "house_door", "barracks", "factory",
	"research", "medic_tent", "bunker", "bunker_rebel", "fob", "town", "watchtower", "low_wall_stone",
	"low_wall_brick", "tall_wall", "bridge", "dock"]
const COMPONENTS := ["wall_plaster", "wall_brick", "wall_stone", "wall_timber", "wall_corrugated", "wall_precast",
	"roof_tile", "roof_sheet", "roof_flat", "roof_lean_to", "window", "window_shutters", "window_broken", "door_panelled",
	"door_ledged", "door_steel", "roller_door", "louvre", "gutter_downpipe", "chimney", "ac_unit", "water_tank",
	"dish", "mast", "drum", "crate", "pallet", "wire_cable", "wire_barbed", "wire_topping", "fence_picket", "fence_post_rail",
	"fence_railings", "fence_close_board", "fence_paling", "fence_chain_link", "fence_bow_top", "fence_security", "fence_panels", "fence_improvised"]

## The stage seed a stop sign is gouged below its word with (stop_sign_worn).
const WORN := 4
var output := "/tmp/building-surfaces"
var kinds: Array[String] = []
var single := false
var components := false
var view_direction := Vector3(1.0, 0.7, -1.35)
var night := false  # --building-night: the lamps on, the sun down
var motion := false
var review := false
var appearance_seed := 0
var stop_review := false
var orbit_review := false
var motion_cells := []
var cameras := {}  # subject -> [centre x, y, z, size, distance] as framed (in capture.json)
var framing := {}  # the same, read from an earlier run's capture.json (--building-match)


func _ready() -> void:
	TestRun.watch()
	if "--offscreen" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		# As main.gd does for render copies: restore the minimized window far off-screen.
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-12000, -12000))
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_position(Vector2i(-12000, -12000))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--building-out="):
			output = arg.trim_prefix("--building-out=")
		elif arg.begins_with("--building-kinds="):
			kinds.assign(arg.trim_prefix("--building-kinds=").split(","))
		elif arg == "--building-stop-review":
			stop_review = true
			motion = true
		elif arg == "--building-orbit-review":
			orbit_review = true
			motion = true
		elif arg == "--building-motion":
			motion = true
		elif arg == "--building-review":
			review = true
		elif arg.begins_with("--building-seed="):
			appearance_seed = int(arg.trim_prefix("--building-seed="))
		elif arg == "--building-single":
			single = true
		elif arg == "--building-rear":
			view_direction = Vector3(-1.0, 0.7, 1.35)
		elif arg == "--building-components":
			components = true
		elif arg == "--building-night":
			night = true
		elif arg.begins_with("--building-match="):
			# frame every subject as an earlier run did: a matched before and after
			var earlier = JSON.parse_string(FileAccess.get_file_as_string(arg.trim_prefix("--building-match=")))
			if earlier is Dictionary:
				framing = earlier.get("cameras", {})
	if kinds.is_empty():
		kinds.assign(COMPONENTS if components else SUBJECTS)
	RenderingServer.global_shader_parameter_set("window_glow", 1.0 if night else 0.0)
	DirAccess.make_dir_recursive_absolute(output)
	var manifest := {"renderer": RenderingServer.get_current_rendering_method(), "subjects": kinds, "single": single,
		"components": components, "view_direction": str(view_direction), "motion": motion, "orbit_review": orbit_review,
		"motion_frames": (144 if stop_review else 48) if motion else 0, "stop_review": stop_review, "motion_stage": ("Perspective native stop-sign fixture; matched pullback and approach" if stop_review else "Orthographic native component fixture; fixed exposure and lighting, camera orbit" if orbit_review else "Orthographic native component fixture; fixed exposure, grazing directional light") if motion else ""}
	FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE).store_string(JSON.stringify(manifest, "\t"))
	var per_page := 1 if single else (6 if components else 6)
	for start in range(0, kinds.size(), per_page):
		var grid := GridContainer.new()
		grid.columns = 1 if single else 3
		grid.add_theme_constant_override("h_separation", 0)
		grid.add_theme_constant_override("v_separation", 0)
		add_child(grid)
		for i in range(start, mini(start + per_page, kinds.size())):
			_cell(grid, kinds[i], Vector2i(1600, 900) if single else Vector2i(533, 450))
		for frame in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var nm := kinds[start] if single else "%s-%02d" % ["components" if components else "buildings", start / per_page]
		get_viewport().get_texture().get_image().save_png(output.path_join(nm + ".png"))
		print("BUILDING_CAPTURE " + nm)
		if review:
			await _review(nm)
		elif motion:
			await _motion(nm)
		motion_cells.clear()
		grid.free()
	manifest["cameras"] = cameras
	FileAccess.open(output.path_join("capture.json"), FileAccess.WRITE).store_string(JSON.stringify(manifest, "  "))
	print("BUILDING_AUDIT rendered=%d" % kinds.size())
	if Music._task >= 0:
		WorkerThreadPool.wait_for_task_completion(Music._task)
		Music._task = -1
	TestRun.quit(get_tree())


func _cell(grid: GridContainer, kind: String, size: Vector2i) -> void:
	var cell := Control.new()
	cell.custom_minimum_size = size
	grid.add_child(cell)
	var container := SubViewportContainer.new()
	container.size = size
	cell.add_child(container)
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	container.add_child(view)
	var stage := Node3D.new()
	view.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.19, 0.22)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.49, 0.63)
	sky_mat.sky_horizon_color = Color(0.82, 0.85, 0.88)
	sky_mat.ground_bottom_color = Color(0.17, 0.19, 0.21)
	sky_mat.ground_horizon_color = Color(0.66, 0.68, 0.7)
	if night:
		sky_mat.sky_top_color = Color(0.02, 0.03, 0.06)
		sky_mat.sky_horizon_color = Color(0.06, 0.08, 0.12)
		sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.015)
		sky_mat.ground_horizon_color = Color(0.05, 0.06, 0.08)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_energy = 0.12 if night else 0.6
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 1.3
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	stage.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -38, 0) if view_direction.z < 0 else Vector3(-42, 142, 0)
	sun.light_energy = 0.18 if night else 1.25
	if night:
		sun.light_color = Color(0.55, 0.66, 0.98)
		env.background_color = Color(0.03, 0.035, 0.05)
		env.glow_enabled = true
		env.glow_intensity = 0.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	stage.add_child(sun)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.33, 0.31, 0.27) if not night else Color(0.12, 0.12, 0.11)
	floor_mat.roughness = 0.95
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(300, 300)
	Res.mi(stage, floor_mesh, floor_mat, Vector3(0, -0.012, 0))
	var subject := _subject(kind)
	stage.add_child(subject)
	var bounds := _bounds(subject, Transform3D.IDENTITY)
	var center := bounds.get_center()
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var fit := bounds.size.length()
	camera.far = 2000
	camera.position = center + view_direction.normalized() * maxf(fit, 4.0) * 3.0
	camera.look_at(center)
	# Fit the subject's projected box, whichever way it is longer.
	var right := camera.global_basis.x
	var up := camera.global_basis.y
	var half := Vector2.ZERO
	for corner in 8:
		var p := bounds.get_endpoint(corner) - center
		half = Vector2(maxf(half.x, absf(p.dot(right))), maxf(half.y, absf(p.dot(up))))
	camera.size = maxf(maxf(half.y, half.x * float(size.y) / size.x) * 2.25, 1.2)
	if framing.has(kind):
		var m: Array = framing[kind]
		center = Vector3(float(m[0]), float(m[1]), float(m[2]))
		camera.size = float(m[3])
		camera.position = center + view_direction.normalized() * float(m[4])
		camera.look_at(center)
	if kind in ["kerbside_stop", "kerbside_lamp_joint"]:
		center = Vector3(0, 2.15, 0) if kind == "kerbside_stop" else Vector3(0.9, 6.24, 0)
		camera.size = 1.25 if kind == "kerbside_stop" else 1.8
		camera.position = center + Vector3(1.7, 0.65, -3.5)
		camera.look_at(center)
	if kind == "stop_sign_full":
		# the whole stop sign, top to foot, the face in its own shade: the
		# post, its splashed foot and the collar it's set in
		center = Vector3(0, 1.3, 0)
		camera.size = 2.8
		camera.position = center + Vector3(1.7, 0.65, -3.5)
		camera.look_at(center)
	if kind in ["stop_sign_face", "stop_sign_worn", "stop_sign_back", "stop_sign_edge", "parking_sign_face"]:
		# the stop sign close enough to read its lettering's shapes: its face
		# a little off square with the sun on it (one gouged low down), its bare back in the sun, or its edge seen along the
		# face (the folded rim, the clamps behind); the parking sign's face as
		# the stop sign's
		center = Vector3(0, 2.12 if kind == "parking_sign_face" else 2.15, 0)
		camera.size = 1.2 if kind == "parking_sign_face" else 1.0
		var eye := {"stop_sign_face": Vector3(0.9, 0.3, -3.5), "stop_sign_worn": Vector3(0.9, 0.3, -3.5), "stop_sign_back": Vector3(1.6, 0.8, 3.0), "stop_sign_edge": Vector3(3.3, 0.35, -0.9), "parking_sign_face": Vector3(0.9, 0.3, -3.5)}
		camera.position = center + (eye[kind] as Vector3)
		camera.look_at(center)
		# (the back with the sun on it, from above and to one side, so the
		# rails and clamps throw their shadows on the sheet)
		sun.rotation_degrees = Vector3(-38, 25, 0) if kind == "stop_sign_back" else Vector3(-35, 160, 0)
	cameras[kind] = [center.x, center.y, center.z, camera.size, camera.position.distance_to(center)]
	motion_cells.append({"camera": camera, "sun": sun, "environment": env, "center": center, "size": camera.size})
	var label := Label.new()
	label.text = "RESEARCH POST - NATIVE FIXTURE" if review else kind.replace("_", " ").to_upper()
	label.position = Vector2(14, 12)
	label.add_theme_font_size_override("font_size", 24 if single else 16)
	cell.add_child(label)


## A building as the map lays it out: a house is a floor, a ring of wall
## sections (each its own structure, its dressed face outwards) and a roof.
func _subject(kind: String) -> Node3D:
	match kind:
		"house_pitched":
			return _house(9.0, 7.6, 1, false)
		"house_flat":
			return _house(8.4, 7.4, 3, true)
		"house_yard", "house_yard_bare":
			# a house with what the town keeps round it (as TownGen places it),
			# or without, for a matched comparison
			var yard := _house(9.0, 7.6, 1, false)
			if kind == "house_yard" and ClassDB.class_exists("Node") and ResourceLoader.exists("res://scripts/game/structures/building_yards.gd"):
				_yard(yard, 9.0, 7.6)
			return yard
		"memorial", "memorial_obelisk":
			# the town square's war memorial (BuildingSquare), where it exists
			var mem := Node3D.new()
			if ResourceLoader.exists("res://scripts/game/structures/building_square.gd"):
				var mr := RandomNumberGenerator.new()
				mr.seed = 7
				var sq: GDScript = load("res://scripts/game/structures/building_square.gd")
				sq.call("memorial", BuildingKit.nodes(mem, mr), kind == "memorial_obelisk", mr)
				if kind == "memorial" and sq.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "stall"):
					# (and the market's stalls along one side)
					for i in 3:
						sq.call("stall", BuildingKit.nodes(mem, mr).at_point(Vector3(-3.2 + i * 3.2, 0, -4.2)), i, mr)
			return mem
		"church", "church_open":
			# the parish church as the town builds it (where Structure has one);
			# open, its roofs off, as when men are inside
			if not _church_api().is_empty():
				return _church(kind == "church")
			return Node3D.new()
		"roofscape":
			# four houses' roofs as the town draws them (their ids pick the
			# form and wear): a hipped roof mended with a tarp and with a
			# skylight, a steep gable with a hole in it, a gable with a skylight,
			# a pyramid over a square house
			var block := Node3D.new()
			for spec: Array in [[Vector3(-5.6, 0, -5.2), 9.0, 7.6, 95], [Vector3(5.6, 0, -5.2), 9.0, 7.6, 54],
					[Vector3(-5.6, 0, 5.2), 9.0, 7.6, 42], [Vector3(5.6, 0, 5.2), 8.0, 8.0, 4]]:
				var h := _house(spec[1], spec[2], 1, false, true, false, spec[3])
				h.position = spec[0]
				block.add_child(h)
			return block
		"house_war":
			# a house the war has been past, its walls picked (by id) to show
			# the marks: soot over the door, a shell hit and bullet strikes,
			# taped glass, boards, sandbags on a sill, rain under the sills
			return _house(9.0, 7.6, 1, false, true, false, 0, {0: 13, 1: 2, 2: 12, 30: 41, 31: 7, 32: 2})
		"shops":
			# a parade of shops as the town builds them, their fronts to the
			# street at -z: a greengrocer, a cafe and a newsagent, display
			# windows either side of each door
			var parade := Node3D.new()
			for i in 3:
				var shop := _house(7.4, 9.0, [1, 2, 3][i], true, true, false, 0, {}, {0: 3, 2: 3})
				shop.position.x = (i - 1) * 7.8
				parade.add_child(shop)
				_shop_front(shop, 7.4, 9.0, [0, 1, 4][i], i, [1, 2, 3][i])
			return parade
		"house_fixtures":
			# what's fixed to a house's walls, the walls picked (by id) to show
			# them: a meter box, the number, letterbox and mat at the door, an
			# air conditioner on brackets; round the side a dish, a tap with
			# its hose, an air conditioner on a pad
			return _house(9.0, 7.6, 0, false, true, false, 0, {0: 518, 1: 384, 2: 809, 30: 517, 31: 98, 32: 596}, {0: 0, 30: 0, 31: 0})
		"barn":
			# a farm's barn as the farmsteads build it (weatherboarded, where
			# the material exists; before it, a house of the colour it drew)
			return _house(13.0, 10.0, maxi(0, BuildingMaterials.HOUSE.find("timber")), false)
		"rubble":
			# rubble as a fallen wall leaves it, and a heap inside a ruin
			var heaps := Node3D.new()
			for spec: Array in [[Vector3(-1.9, 0, 0), Vector3(3.2, 0, 1.2), 301, 0.2], [Vector3(1.9, 0, 0.3), Vector3(2.2, 0, 1.4), 302, -0.5]]:
				var heap := Structure.preview_model("rubble", -1, 0, spec[1], false, spec[2])
				heap.position = spec[0]
				heap.rotation.y = spec[3]
				heaps.add_child(heap)
			return heaps
		"house_plans":
			# houses as the town now plans them (where it does: before, the
			# same houses as plain boxes on one floor): an L on two floors, a
			# T on one, a flat-roofed block on two, a farmhouse with its wing
			var street := Node3D.new()
			var planned := ResourceLoader.exists("res://scripts/game/structures/building_storeys.gd")
			for spec: Array in [[Vector3(-8.5, 0, -9.0), 11.2, 8.0, 1, false, 2, [0, 2, 4.4]], [Vector3(8.5, 0, -9.0), 11.2, 8.0, 2, false, 1, [1, 2, 4.0]],
					[Vector3(-8.5, 0, 9.0), 8.4, 9.0, 3, true, 2, []], [Vector3(8.5, 0, 9.0), 10.0, 8.0, 4, false, 2, [0, 2, 4.6]]]:
				var hs := _plan_house(spec[1], spec[2], spec[3], spec[4], spec[5] if planned else 1, spec[6] if planned else [])
				hs.position = spec[0]
				street.add_child(hs)
			return street
		"bollards":
			# a row of the square's cast-iron bollards on the paving
			var brow := Node3D.new()
			var bk := BuildingKit.nodes(brow)
			# Match the generated square: its paving top is 0.1 m above the post anchor.
			bk.box(Vector3(6.0, 0.1, 2.0), Vector3(0, 0.05, 0), "square_paving", Color(0.56, 0.535, 0.49))
			for i in 4:
				BuildingFittings.bollard(bk, Vector3(-2.4 + i * 1.6, 0, 0))
			return brow
		"street_kit":
			# the streets' new furniture on a stretch of pavement: a hoarding,
			# a telephone box, a post box, an advertising column, traffic
			# lights, a street name, what someone dropped running away
			var kit_root := Node3D.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			var k := BuildingKit.nodes(kit_root, rng)
			k.box(Vector3(17.0, 0.12, 6.0), Vector3(0, -0.06, 0), "pavement", Color(0.62, 0.6, 0.56))
			if ResourceLoader.exists("res://scripts/game/structures/building_street.gd"):
				var street: Variant = load(BUILDING_STREET_PATH)
				street.call("hoarding", k.at_point(Vector3(-5.0, 0, 2.0)), 5.6, rng)
				street.call("phone_box", k.at_point(Vector3(0.0, 0, 1.6)), Color(0.7, 0.1, 0.08), rng)
				street.call("post_box", k.at_point(Vector3(1.6, 0, 0.6)))
				street.call("ad_column", k.at_point(Vector3(4.0, 0, 1.4)), rng)
				street.call("traffic_light", k.at_point(Vector3(6.8, 0, 1.8)), 1.0, rng)
				street.call("street_name", k.at_point(Vector3(7.8, 0, -1.2)), rng)
				street.call("belongings", k.at_point(Vector3(-4.6, 0, -1.4)), rng)
				street.call("belongings", k.at_point(Vector3(-1.2, 0, -1.6)), rng)
			return kit_root
		"playground":
			# a playground's equipment on its soft surfacing (BuildingPlay, where it exists)
			var play := Node3D.new()
			if ResourceLoader.exists("res://scripts/game/structures/building_play.gd"):
				var bp: GDScript = load("res://scripts/game/structures/building_play.gd")
				var pr := RandomNumberGenerator.new()
				pr.seed = 2
				var pk := BuildingKit.nodes(play, pr)
				var cols := [Color(0.78, 0.2, 0.14), Color(0.2, 0.42, 0.75), Color(0.92, 0.72, 0.18), Color(0.25, 0.6, 0.3), Color(0.85, 0.42, 0.12)]
				if bp.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "surfacing"):
					# laid out on a lot as a town lays one out (TownGen.playground_layout),
					# on its rubber floor, the street and its gate towards -z
					var lot := Vector2(15.0, 14.5)
					var plan: Array = TownGen.playground_layout(lot.x, lot.y)
					bp.call("surfacing", pk, lot.x, lot.y, plan, 1.0, pr)
					var yaws := {"d": 0.0, "n": -PI * 0.5, "n_back": PI * 0.5, "": 0.0}
					var rider := 0
					for piece: Array in plan:
						var at: Vector2 = piece[1]
						var pp := pk.at_point(Vector3(at.x, 0, at.y), Vector3(0, yaws[piece[2]], 0))
						match String(piece[0]):
							"swing":
								bp.call("swings", pp, cols[3], true)
							"slide":
								bp.call("slide", pp, cols[0], cols[1])
							"climber":
								bp.call("climber", pp, cols[4])
							"sandbox":
								bp.call("sandpit", pp, pr)
							"seesaw":
								bp.call("seesaw", pp, cols[1])
							"roundabout":
								bp.call("roundabout", pp, [cols[0], cols[2]])
							"spring_rider":
								bp.call("spring_rider", pp, rider, pr)
								rider += 1
					return play
				pk.box(Vector3(14.0, 0.04, 10.0), Vector3(0, -0.02, 0), "rubber", Color(0.32, 0.36, 0.3))
				bp.call("swings", pk.at_point(Vector3(-4.0, 0, 2.8)), cols[1], true)
				bp.call("slide", pk.at_point(Vector3(3.2, 0, 2.6), Vector3(0, PI, 0)), cols[0], cols[2])
				bp.call("climber", pk.at_point(Vector3(3.6, 0, -2.4)), cols[3])
				bp.call("sandpit", pk.at_point(Vector3(-3.8, 0, -2.4)), pr)
				bp.call("seesaw", pk.at_point(Vector3(0, 0, 0.2), Vector3(0, PI * 0.5, 0)), cols[2])
				bp.call("roundabout", pk.at_point(Vector3(0.2, 0, -3.4)), cols)
				if bp.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "spring_rider"):
					# (and its spring riders, where it has them)
					bp.call("spring_rider", pk.at_point(Vector3(-1.3, 0, 3.6), Vector3(0, PI * 0.5, 0)), 0, pr)
					bp.call("spring_rider", pk.at_point(Vector3(-0.1, 0, 3.3), Vector3(0, PI * 0.5, 0)), 1, pr)
					bp.call("spring_rider", pk.at_point(Vector3(5.8, 0, -0.4), Vector3(0, PI * 0.5, 0)), 2, pr)
			return play
		"poles":
			# the overhead line along a verge: a plain pole, one carrying the
			# street's transformer, another plain, the wires strung between
			var line := Node3D.new()
			var lr := RandomNumberGenerator.new()
			lr.seed = 5
			var lk := BuildingKit.nodes(line, lr)
			if ResourceLoader.exists("res://scripts/game/structures/building_utility.gd"):
				var utility: Variant = load("res://scripts/game/structures/building_utility.gd")
				for i in 3:
					utility.call("pole", lk.at_point(Vector3(-9.0 + i * 9.0, 0, 0)), i == 1, lr)
			for i in 2:
				for z: float in [-0.8, 0.0, 0.8]:
					var pts := BuildingWire.catenary(Vector3(-9.0 + i * 9.0, 7.66, z), Vector3(i * 9.0, 7.66, z), 0.31, 12)
					for j in range(1, pts.size()):
						lk.rod(pts[j - 1], pts[j], 0.008, "metal_dark", Color(0.1, 0.1, 0.1))
			return line
		"shop_rooms":
			# two shops with their roofs off, as when men are inside (as they
			# were before, where shops had no fitting out of their own: a
			# room like a house's)
			var fitted := BuildingInteriors.new().has_method("shop")
			var shops := Node3D.new()
			for i in 2:
				var ids := {}
				var plain := {}
				for key in [10, 11, 12, 20, 21, 22]:
					ids[key] = 700 + i * 40 + key
					plain[key] = 0
				var hs := _house([9.0, 7.6][i], [10.0, 9.4][i], [3, 1][i], true, false, false, 0, ids, plain, 3 if fitted else 0, 30 + i)
				hs.position.x = (i - 0.5) * 11.0
				shops.add_child(hs)
			return shops
		"barn_rooms":
			# two barns with their roofs off, as when men are inside, their
			# back and left walls (the ones seen from inside) without windows:
			# what a farm keeps in its barn, the tools hung on its walls
			# (where it does: before, a bare floor strewn with straw)
			var barns := Node3D.new()
			for i in 2:
				var ids := {}
				var plain := {}
				for key in [10, 11, 12, 13, 14, 20, 21, 22]:
					ids[key] = 760 + i * 40 + key
					plain[key] = 0
				var bn := _house(13.0, 10.0, [5, 11][i] if BuildingMaterials.HOUSE.size() > 5 else 0, false, false, false, 0, ids, plain, 2, 40 + i * 6)
				bn.position.x = (i - 0.5) * 14.5
				barns.add_child(bn)
			return barns
		"farm_kit":
			# what a farm keeps round its yard (BuildingFarm, loaded by path so
			# the stage still runs where there's none): round bales of straw
			# and wrapped for silage, the tractor, a hen house and its run; a
			# water trough, a plough, a harrow, a churn stand, a wheelbarrow
			var yard := Node3D.new()
			if not ResourceLoader.exists("res://scripts/game/structures/building_farm.gd"):
				return yard
			var farm: GDScript = load(BUILDING_FARM_PATH)
			var r := RandomNumberGenerator.new()
			r.seed = 5
			var fk := BuildingKit.nodes(yard, r)
			farm.bales(fk.at_point(Vector3(-8.3, 0, 3.2)), 3, false, r)
			farm.bales(fk.at_point(Vector3(-4.6, 0, 3.4)), 2, true, r)
			var tractor := Structure.preview_model("car", -1, 5, Vector3.ZERO, false, 7)
			tractor.position = Vector3(0.6, 0, 3.0)
			tractor.rotation.y = PI * 0.5
			yard.add_child(tractor)
			farm.hen_house(fk.at_point(Vector3(6.2, 0, 3.0)), r)
			farm.trough(fk.at_point(Vector3(-7.6, 0, -1.8)), r)
			farm.plough(fk.at_point(Vector3(-4.2, 0, -1.8)), r)
			farm.harrow(fk.at_point(Vector3(-0.8, 0, -1.8)), r)
			farm.churn_stand(fk.at_point(Vector3(2.8, 0, -1.8)), r)
			farm.barrow(fk.at_point(Vector3(5.6, 0, -1.8), Vector3(0, 0.6, 0)), 0)
			return yard
		"street_pieces":
			# the square's fountain, a bus shelter, a planter, litter bins and the
			# town's name board, where BuildingStreet has them
			var pieces := Node3D.new()
			var prng := RandomNumberGenerator.new()
			prng.seed = 4
			var pk := BuildingKit.nodes(pieces, prng)
			pk.box(Vector3(17.0, 0.12, 8.0), Vector3(0, -0.06, 0), "pavement", Color(0.62, 0.6, 0.56))
			var bs: GDScript = load(BUILDING_STREET_PATH)
			if bs.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "fountain"):
				bs.call("fountain", pk.at_point(Vector3(-5.0, 0, 0.5)))
				bs.call("bus_shelter", pk.at_point(Vector3(2.0, 0, 1.8)), prng)
				bs.call("planter", pk.at_point(Vector3(1.0, 0, -2.0)), prng)
				bs.call("planter", pk.at_point(Vector3(3.2, 0, -2.2)), prng)
				bs.call("litter_bin", pk.at_point(Vector3(5.0, 0, -1.2)))
				bs.call("town_sign", pk.at_point(Vector3(6.8, 0, 1.0)), prng)
			return pieces
		"clutter":
			# what stands about streets and yards: wheelie bins, a hydrant, a
			# litter bin, a pram, a wheelbarrow, somebody's left luggage
			var street := Node3D.new()
			var line := Node3D.new()  # across the picture
			line.rotation.y = -0.637
			street.add_child(line)
			var crng := RandomNumberGenerator.new()
			crng.seed = 11
			var ck := BuildingKit.nodes(line, crng)
			ck.box(Vector3(8.2, 0.12, 2.4), Vector3(0, -0.06, 0), "pavement", Color(0.62, 0.6, 0.56))
			BuildingYards.bins(ck.at_point(Vector3(3.2, 0, 0), Vector3(0, PI - 0.4, 0)), 2, BuildingYards.BIN_COLS[0])
			BuildingKerbside.hydrant(ck.at_point(Vector3(1.95, 0, 0), Vector3(0, 0.5, 0)))
			BuildingStreet.litter_bin(ck.at_point(Vector3(1.1, 0, 0)))
			BuildingStreet.pram(ck.at_point(Vector3(0, 0, 0), Vector3(0, 1.2, 0)), Color(0.16, 0.22, 0.38))
			(load(BUILDING_FARM_PATH) as GDScript).call("barrow", ck.at_point(Vector3(-1.4, 0, 0), Vector3(0, 1.2, 0)), 3)
			BuildingStreet.belongings(ck.at_point(Vector3(-3.1, 0, 0)), crng)
			return street
		"bales":
			# round bales as a farm stacks them: straw, and silage in film
			var row := Node3D.new()
			if ResourceLoader.exists("res://scripts/game/structures/building_farm.gd"):
				var farm: GDScript = load(BUILDING_FARM_PATH)
				for i in 4:
					var br := RandomNumberGenerator.new()
					br.seed = 3 + i
					farm.call("bales", BuildingKit.nodes(row, br).at_point(Vector3(-4.5 + i * 3.0, 0, 0), Vector3(0, 0.3 * i, 0)), 3 - i % 2, i >= 2, br)
			return row
		"kerbside_stop", "kerbside_lamp_joint", "stop_sign_face", "stop_sign_worn", "stop_sign_back", "stop_sign_edge", "stop_sign_full", "parking_sign_face":
			var detail := Node3D.new()
			var rng := RandomNumberGenerator.new()
			# (seed WORN gives a sign gouges below its word)
			rng.seed = WORN if kind == "stop_sign_worn" else 5
			var kit := BuildingKit.nodes(detail, rng)
			if kind == "kerbside_lamp_joint": BuildingKerbside.column(kit)
			elif kind == "parking_sign_face": BuildingKerbside.parking_sign(kit)
			else: BuildingKerbside.stop_sign(kit, rng)
			return detail
		"kerbside":
			# street lamps, a lantern, a hydrant, a stop sign, a mailbox and the
			# electricity cabinet, where BuildingKerbside has them
			var kerb := Node3D.new()
			if ResourceLoader.exists("res://scripts/game/structures/building_kerbside.gd"):
				var kb: GDScript = load("res://scripts/game/structures/building_kerbside.gd")
				var kr := RandomNumberGenerator.new()
				kr.seed = 5
				var kk := BuildingKit.nodes(kerb, kr)
				kk.box(Vector3(14.0, 0.12, 5.0), Vector3(0, -0.06, 0), "pavement", Color(0.62, 0.6, 0.56))
				kb.call("column", kk.at_point(Vector3(-6.0, 0, 1.2)))
				kb.call("pole_lamp", kk.at_point(Vector3(-3.4, 0, 1.6)))
				kb.call("lantern_post", kk.at_point(Vector3(-0.8, 0, 1.0)))
				kb.call("hydrant", kk.at_point(Vector3(1.0, 0, -0.6)))
				kb.call("stop_sign", kk.at_point(Vector3(2.6, 0, -0.8), Vector3(0, -0.6, 0)), kr)
				kb.call("mailbox", kk.at_point(Vector3(4.2, 0, -0.6)), Color(0.15, 0.25, 0.45), true)
				kb.call("cabinet", kk.at_point(Vector3(6.0, 0, 0.6)))
			return kerb
		"water_tower":
			# the town's water tower (BuildingLandmarks, where it exists)
			var wt := Node3D.new()
			if ResourceLoader.exists("res://scripts/game/structures/building_landmarks.gd"):
				var wr := RandomNumberGenerator.new()
				wr.seed = 9
				var lm: GDScript = load("res://scripts/game/structures/building_landmarks.gd")
				lm.call("water_tower", BuildingKit.nodes(wt, wr), wr)
			return wt
		"house_rooms":
			# three houses with their roofs off, as when men are inside, their
			# back and left walls (the ones seen from inside) without windows:
			# what the people living there left in them
			var row := Node3D.new()
			for i in 3:
				var ids := {}
				var plain := {}
				for key in [10, 11, 12, 20, 21]:
					ids[key] = 500 + i * 40 + key
					plain[key] = 0
				var hs := _house(9.0, 7.6, [1, 2, 3][i], false, false, false, 0, ids, plain)
				hs.position.x = (i - 1) * 10.5
				row.add_child(hs)
			return row
		"house_open":
			# the roof hidden, as when men are inside: the room as they see it
			return _house(9.0, 7.6, 1, false, false)
		"house_brick":
			return _house(9.0, 7.6, 2, false)
		"roof_tarp":
			# a house with its roof mended under a tarpaulin, close up
			return _house(9.0, 7.6, 1, false, true, false, 95)
		"house_ruin":
			# a house that burned and fell in: no roof, the odd wall down
			return _house(9.0, 7.6, 4, false, false, true)
		"house_ruin_plaster":
			# (the same, rendered: its broken tops the brick under the render;
			# each ruin's floor its own, as every floor on a map is)
			return _house(9.0, 7.6, 3, false, false, true, 0, {}, {}, -1, 17)
		"house_ruin_brick":
			return _house(9.0, 7.6, 2, false, false, true, 0, {}, {}, -1, 27)
		"house_ruin_timber":
			# (a weatherboarded house: its frame burned through, the boards
			# hanging off it)
			return _house(9.0, 7.6, 6, false, false, true, 0, {}, {}, -1, 37)
		"house_stone":
			return _house(8.6, 7.4, 4, true)
		"house_window":
			return _rotated(Structure.preview_model("house_wall", -1, 1, Vector3(3.0, 0.0, 0.4)))
		"house_door":
			return _rotated(Structure.preview_model("house_wall", -1, 2, Vector3(3.0, 2.0, 0.4), true))
		"barracks":
			return Structure.preview_model("barracks", 0)
		"factory":
			return Structure.preview_model("factory", 0)
		"research":
			return Structure.preview_model("research", 0, 0, Vector3.ZERO, false, appearance_seed)
		"medic_tent":
			return Structure.preview_model("medic_tent", 0)
		"bunker":
			return Structure.preview_model("bunker", 0)
		"bunker_rebel":
			return Structure.preview_model("bunker", 1)
		"fob":
			return Structure.preview_model("fob", 0, 0, Vector3(13.0, 3.0, 13.0))
		"town":
			return Structure.preview_model("town", -1, 0, Vector3(3.6, 2.0, 2.4))
		"watchtower":
			return Structure.preview_model("watchtower", 0)
		"low_wall_stone":
			return Structure.preview_model("low_wall", -1, 0, Vector3(4.0, 1.0, 0.5))
		"low_wall_brick":
			return Structure.preview_model("low_wall", -1, 2, Vector3(4.0, 1.0, 0.5))
		"tall_wall":
			return Structure.preview_model("tall_wall", -1, 0, Vector3(4.0, 2.6, 0.5))
		"bridge":
			return Structure.preview_model("bridge", -1, 0, Vector3(8.0, 1.0, 14.0))
		"dock":
			return Structure.preview_model("dock", 0, 0, Vector3(16.0, 3.0, 12.0))
	if ":" in kind:
		# any structure kind, for a side: "barricade:1", "ammo_cache:0"
		var spec := kind.split(":")
		return Structure.preview_model(spec[0], int(spec[1]), int(spec[2]) if spec.size() > 2 else 0, Vector3.ZERO, false, appearance_seed)
	var holder := Node3D.new()
	var builder := "res://tools/showcase/building-components.gd"
	if components and ResourceLoader.exists(builder):
		load(builder).call("build", holder, kind)
	return _rotated(holder)


## House walls dress their local +z face; turn it towards the camera.
func _rotated(n: Node3D) -> Node3D:
	var holder := Node3D.new()
	n.rotation.y = PI
	holder.add_child(n)
	return holder


## The same layout as MapGen._house: the front (street) wall at -z with the
## door in it, windows in most other sections.
## A house wall's preview, its lamps out (`dark`: a ruin's) and fitted out
## as a shop's (`shop`) where Structure can build one so; before it could, as
## it was then.
func _wall(v: int, sz: Vector3, shut: bool, id: int, dark: bool, shop := false, ends := 0, at := Transform3D.IDENTITY) -> Node3D:
	var script: Script = load(STRUCTURE_PATH)
	for m: Dictionary in script.get_script_method_list():
		# (and where it will stand, where a build takes that: a ruin lays its
		# broken brick on the wall photograph's joints in the world)
		if m.name == "preview_model" and (m.args as Array).size() >= 10:
			return script.callv("preview_model", ["house_wall", -1, v, sz, shut, id, dark, shop, ends, at])
		if m.name == "preview_model" and (m.args as Array).size() >= 9:
			return script.callv("preview_model", ["house_wall", -1, v, sz, shut, id, dark, shop, ends])
		if m.name == "preview_model" and (m.args as Array).size() >= 8:
			return script.callv("preview_model", ["house_wall", -1, v, sz, shut, id, dark, shop])
		if m.name == "preview_model" and (m.args as Array).size() >= 7:
			return script.callv("preview_model", ["house_wall", -1, v, sz, shut, id, dark])
	return Structure.preview_model("house_wall", -1, v, sz, shut, id)


func _house(w: float, d: float, color: int, flat: bool, roofed := true, ruined := false, roof_id := 0, wall_ids := {}, variants := {}, floor_variant := -1, floor_id := 7) -> Node3D:
	var root := Node3D.new()
	var fv := floor_variant if floor_variant >= 0 else (1 if ruined else (2 if BuildingMaterials.house(color) == "timber" else 0))
	var floor_v := Structure.preview_model("floor", -1, fv, Vector3(w, 0.06, d), false, floor_id)
	root.add_child(floor_v)
	var sides := [[Vector3(0, 0, -d * 0.5), w, 0.0], [Vector3(0, 0, d * 0.5), w, 0.0],
		[Vector3(-w * 0.5, 0, 0), d - 0.4, PI * 0.5], [Vector3(w * 0.5, 0, 0), d - 0.4, PI * 0.5]]
	for si in 4:
		var s: Array = sides[si]
		var length: float = s[1]
		var segs := maxi(1, int(round(length / 2.8)))
		var seg_len := length / segs
		for k in segs:
			var off := (k + 0.5) * seg_len - length * 0.5
			var lp: Vector3 = s[0] + (Vector3(off, 0, 0) if s[2] == 0.0 else Vector3(0, 0, off))
			var yaw: float = s[2] + (PI if si == 0 or si == 2 else 0.0)
			var variant := 0
			if si == 0 and k == segs / 2:
				variant = 2
			elif seg_len > 2.0 and (k + si) % 3 != 2:
				variant = 1
			variant = variants.get(si * 10 + k, variant)
			if ruined and (si * 3 + k) % 4 == 1:
				# (of what the house was built of, as the map's heaps are: its
				# colour index one up in size.y)
				var heap := Structure.preview_model("rubble", -1, 0, Vector3(seg_len * 0.9, float(color) + 1.0, 1.2), false, 300 + si * 10 + k)
				heap.position = lp
				heap.rotation.y = yaw
				root.add_child(heap)
				continue
			# (the corners the long walls close, as MapGen marks them)
			var ends := 0
			if si < 2:
				if k == 0:
					ends |= 1 if si == 1 else 2
				if k == segs - 1:
					ends |= 2 if si == 1 else 1
			var wall := _wall(variant, Vector3(seg_len, float(color), 0.4), variant == 2, wall_ids.get(si * 10 + k, 100 + si * 10 + k), ruined, fv == 3, ends,
				Transform3D(Basis(Vector3.UP, yaw), lp))
			wall.position = lp
			wall.rotation.y = yaw
			root.add_child(wall)
	if roofed:
		var roof := Structure.preview_model("roof", -1, color * 2 + (1 if flat else 0), Vector3(w, 3.0, d), false, roof_id)
		root.add_child(roof)
	return root


## A house as MapGen._house plans it: `storeys` (a second drawn with the
## roof), and `wing` [first bay, bays, depth] out of the back, its far end the
## back wall's bays it spans, its sides, floor and roof its own.
func _plan_house(w: float, d: float, color: int, flat: bool, storeys: int, wing: Array) -> Node3D:
	var root := Node3D.new()
	root.add_child(Structure.preview_model("floor", -1, 0, Vector3(w, 0.06, d), false, 7))
	var bays := maxi(1, int(round(w / 2.8)))
	var bay := w / bays
	var k0: int = wing[0] if not wing.is_empty() else 0
	var n: int = wing[1] if not wing.is_empty() else 0
	var wd: float = wing[2] if not wing.is_empty() else 0.0
	var sides := [[Vector3(0, 0, -d * 0.5), w, 0.0], [Vector3(0, 0, d * 0.5), w, 0.0],
		[Vector3(-w * 0.5, 0, 0), d - 0.4, PI * 0.5], [Vector3(w * 0.5, 0, 0), d - 0.4, PI * 0.5]]
	var walls: Array = []  # [local position, yaw, length, variant]
	for si in 4:
		var s: Array = sides[si]
		var length: float = s[1]
		var segs := maxi(1, int(round(length / 2.8)))
		var seg_len := length / segs
		for k in segs:
			var off := (k + 0.5) * seg_len - length * 0.5
			var lp: Vector3 = s[0] + (Vector3(off, 0, 0) if s[2] == 0.0 else Vector3(0, 0, off))
			if si == 1 and k >= k0 and k < k0 + n:
				lp.z += wd
			var variant := 0
			if si == 0 and k == segs / 2:
				variant = 2
			elif seg_len > 2.0 and (k + si) % 3 != 2:
				variant = 1
			if si == 1 and n > 0 and k == k0 + (n >> 1):
				variant = 2  # (the wing's back door)
			# (the corners the long walls close, as MapGen marks them)
			var ends := 0
			if si == 1 and k >= k0 and k < k0 + n:
				if k == k0:
					ends |= 1
				if k == k0 + n - 1:
					ends |= 2
			elif si < 2:
				if k == 0:
					ends |= 1 if si == 1 else 2
				if k == segs - 1:
					ends |= 2 if si == 1 else 1
			walls.append([lp, s[2] + (PI if si == 0 or si == 2 else 0.0), seg_len, variant, ends])
	if n > 0:
		var x0 := -w * 0.5 + k0 * bay
		var x1 := x0 + n * bay
		for e in 2:
			var flush := (e == 0 and k0 == 0) or (e == 1 and k0 + n == bays)
			var z0 := d * 0.5 - 0.2 if flush else d * 0.5 + 0.2
			var length := d * 0.5 + wd - 0.2 - z0
			var segs := maxi(1, int(round(length / 2.8)))
			for k in segs:
				walls.append([Vector3(x0 if e == 0 else x1, 0, z0 + (k + 0.5) * length / segs), PI * 0.5 + (PI if e == 0 else 0.0), length / segs, 1 if (k + e) % 2 == 0 and length / segs > 2.0 else 0])
		var wc := Vector3((x0 + x1) * 0.5, 0, d * 0.5 + wd * 0.5)
		var wf := Structure.preview_model("floor", -1, 0, Vector3(x1 - x0, 0.06, wd), false, 8)
		wf.position = wc
		root.add_child(wf)
		# (its looks from the house's roof, as the map gives it them)
		var wr := Structure.preview_model("roof", -1, color * 2 + (1 if flat else 0), Vector3(x1 - x0, 3.0, wd), false, color)
		wr.position = wc
		root.add_child(wr)
	for i in walls.size():
		var wl: Array = walls[i]
		var wall := _wall(wl[3], Vector3(wl[2], float(color), 0.4), wl[3] == 2, 100 + i, false, false, wl[4] if wl.size() > 4 else 0)
		wall.position = wl[0]
		wall.rotation.y = wl[1]
		root.add_child(wall)
	var roof := Structure.preview_model("roof", -1, color * 2 + (1 if flat else 0), Vector3(w, 3.0 + (2.8 if storeys > 1 else 0.0), d), false, color)
	root.add_child(roof)
	return root


## A shop's front on a house `w` wide and `d` deep (its door in the middle of
## the front): BuildingShops' fascia, awning and wares where that exists, else
## what the town drew before it (a plain awning and a dark board), for a
## matched comparison.
func _shop_front(root: Node3D, w: float, d: float, kind: int, i: int, color := -1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + i
	var k := BuildingKit.nodes(root, rng).at_point(Vector3(0, 0, -d * 0.5))
	if ResourceLoader.exists("res://scripts/game/structures/building_shops.gd"):
		var shops: GDScript = load("res://scripts/game/structures/building_shops.gd")
		if (shops.get_script_method_list() as Array).any(func(m: Dictionary) -> bool: return m.name == "paint"):
			shops.call("front", k, w - 0.6, kind, rng, color)
		else:
			shops.call("front", k, w - 0.6, kind, rng)
		for x: float in [-(w * 0.5 - 1.1), w * 0.5 - 1.1]:
			shops.call("wares", k.at_point(Vector3(x, 0, 0)), kind, rng)
	else:
		var col: Color = Decor.CANVAS[kind % Decor.CANVAS.size()]
		k.box(Vector3(w - 0.6, 0.05, 1.3), Vector3(0, 2.45, -0.78), "fabric", col, Vector3(-0.3, 0, 0))
		k.box(Vector3(w - 0.6, 0.24, 0.02), Vector3(0, 2.15, -1.4), "fabric", col)
		k.box(Vector3((w - 0.6) * 0.6, 0.4, 0.05), Vector3(0, 2.78, -0.25), "paint", Color(0.15, 0.17, 0.2))
	Mats.merge_static(root)


## The yard dressing round a 9 x 7.6 house, front (the street) at -z: bins at
## a front corner, pots by the door, a bicycle on a side wall, a woodpile on the
## back wall, a garden set and a kennel behind.
func _yard(root: Node3D, w: float, d: float) -> void:
	var yards: GDScript = load("res://scripts/game/structures/building_yards.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var k := BuildingKit.nodes(root, rng)
	yards.call("bins", k.at_point(Vector3(w * 0.5 - 0.5, 0, -d * 0.5 - 0.95), Vector3(0, PI, 0)), 2, yards.get("BIN_COLS")[0])
	yards.call("pots", k.at_point(Vector3(-1.4, 0, -d * 0.5 - 0.82), Vector3(0, PI, 0)), 2, rng)
	yards.call("bicycle", k.at_point(Vector3(-w * 0.5 - 0.2, 0, -1.0), Vector3(0, -PI * 0.5, 0)), yards.get("BIKE_COLS")[1])
	yards.call("woodpile", k.at_point(Vector3(w * 0.5 - 1.5, 0, d * 0.5 + 0.41)), 1.8, rng)
	yards.call("garden_set", k.at_point(Vector3(-w * 0.22, 0, d * 0.5 + 1.9), Vector3(0, 0.4, 0)), rng, true)
	yards.call("kennel", k.at_point(Vector3(-w * 0.5 + 1.2, 0, d * 0.5 + 2.2), Vector3(0, PI + 0.3, 0)), Color(0.45, 0.32, 0.2))
	# (a shed and a trampoline, where the yards have them)
	if yards.get("SHEDS") != null:
		yards.call("shed", k.at_point(Vector3(w * 0.5 - 1.3, 0, d * 0.5 + 4.4), Vector3(0, PI, 0)), yards.get("SHEDS")[0], rng)
		yards.call("trampoline", k.at_point(Vector3(-1.2, 0, d * 0.5 + 5.4)), yards.get("PADS")[0])
	Mats.merge_static(root)


## Where the church's plan lives and what it's called there: ChurchModel's,
## or (an older checkout) Structure's; {} where there's none.
func _church_api() -> Dictionary:
	if ResourceLoader.exists("res://scripts/game/structures/models/church_model.gd"):
		return {"script": load("res://scripts/game/structures/models/church_model.gd"), "tower": "TOWER", "tower_h": "TOWER_H", "chancel": "CHANCEL",
			"porch_size": "PORCH", "walls": "walls", "porch": "porch_plan"}
	var old: Script = load(STRUCTURE_PATH)
	if old.get_script_method_list().any(func(m: Dictionary) -> bool: return m.name == "church_walls"):
		return {"script": old, "tower": "CHURCH_TOWER", "tower_h": "CHURCH_TOWER_H", "chancel": "CHURCH_CHANCEL",
			"porch_size": "CHURCH_PORCH", "walls": "church_walls", "porch": "church_porch"}
	return {}


## The parish church as MapGen._church lays it out (its tower to -z): the
## tower, then the nave and the chancel, each a floor, its walls and its roof,
## and the south porch's dwarf walls.
func _church(roofed := true) -> Node3D:
	var root := Node3D.new()
	var api := _church_api()
	var script: Script = api.script
	var consts := script.get_script_constant_map()
	var tw: float = consts[api.tower]
	var cl: float = consts[api.chancel]
	var ci := BuildingMaterials.HOUSE.find("church")
	var size := Vector3(8.0, 6.5, 23.0)
	var z0 := -size.z * 0.5
	var nl := size.z - tw - cl
	var tower := Structure.preview_model("church", -1, ci, Vector3(tw, consts[api.tower_h], tw), false, 1)
	tower.position.z = z0 + tw * 0.5
	root.add_child(tower)
	var id := 400
	for body: Array in [[z0 + tw + nl * 0.5, size.x, nl, size.y - 0.3, false], [size.z * 0.5 - cl * 0.5, size.x - 2.4, cl, size.y - 1.5, true]]:
		var bc := Vector3(0, 0, body[0])
		var fl := Structure.preview_model("floor", -1, 3, Vector3(body[1], 0.06, body[2]), false, id)
		fl.position = bc
		root.add_child(fl)
		for e: Array in script.call(api.walls, body[1], body[2], body[4]):
			id += 1
			var p: Vector2 = e[0]
			var wall := Structure.preview_model("house_wall", -1, e[3], Vector3(e[2], float(ci), 0.4), int(e[3]) == 2, id)
			wall.position = bc + Vector3(p.x, 0, p.y)
			wall.rotation.y = e[1]
			root.add_child(wall)
			var porch: Array = script.call(api.porch, e)
			if not porch.is_empty():
				var pd: Vector2 = consts[api.porch_size]
				for sx: float in [-1.0, 1.0]:
					var q: Vector2 = porch[0]
					var dwarf := Structure.preview_model("low_wall", -1, 0, Vector3(pd.y, 0.9, 0.5), false, id + 90 + int(sx))
					dwarf.position = bc + Vector3(q.x, 0, q.y) + Basis(Vector3.UP, float(porch[1])) * Vector3(sx * (pd.x * 0.5 - 0.25), 0, 0)
					dwarf.rotation.y = float(porch[1]) + PI * 0.5
					root.add_child(dwarf)
		if roofed:
			var roof := Structure.preview_model("roof", -1, ci * 2, Vector3(body[1], body[3], body[2]), false, id + 50)
			roof.position = bc
			root.add_child(roof)
	return root


func _bounds(node: Node3D, parent: Transform3D) -> AABB:
	var xf := parent * node.transform
	var box := AABB()
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh and mi.visibility_range_begin == 0 and mi.visible:
			box = xf * mi.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var cb := _bounds(child, xf)
			if cb.size != Vector3.ZERO:
				box = cb if box.size == Vector3.ZERO else box.merge(cb)
	return box


## Actual building materials under grazing light; orthographic fixture, not gameplay.
## --building-motion writes 48 frames for playback at --fixed-fps 12.
func _motion(kind: String) -> void:
	if stop_review:
		await _stop_motion(kind)
		return
	var folder := output.path_join(kind + "-frames")
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	for frame in 48:
		var phase := (1.0 - cos(TAU * float(frame) / 47.0)) * 0.5
		for cell: Dictionary in motion_cells:
			var camera: Camera3D = cell.camera
			var sun: DirectionalLight3D = cell.sun
			if orbit_review:
				var angle := lerpf(-0.65, 0.65, phase)
				camera.position = cell.center + Vector3(sin(angle) * 4.0, 0.65, -cos(angle) * 4.0)
				camera.look_at(cell.center)
			else:
				camera.size = float(cell.size) * lerpf(1.0, 3.5, phase)
				sun.rotation_degrees = Vector3(-12.0, lerpf(-38.0, 142.0, phase), 0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png(folder.path_join("%04d.png" % frame)) == OK)


## Fixed research-post inspection cameras, independent of changing model bounds.
## Native preview geometry only: no simulation, site layout or equipment behavior.
func _review(kind: String) -> void:
	assert(single and motion_cells.size() == 1 and kind.get_slice(":", 0) == "research", "Review requires one research post")
	var cell: Dictionary = motion_cells[0]
	var camera: Camera3D = cell.camera
	var sun: DirectionalLight3D = cell.sun
	var env: Environment = cell.environment
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 35.0
	var views := [
		["Command-distance silhouette", Vector3(0, 3.2, 0), 50.0, Vector3(1, 0.9, -1.35), Vector3(-32, -38, 0)],
		["Front close: surface joins", Vector3(0.5, 3.4, 0), 23.0, Vector3(1, 0.8, -1.35), Vector3(-32, -38, 0)],
		["Rear close: materials and contact", Vector3(0.8, 2.8, 0.4), 21.0, Vector3(1.15, 0.85, 1.35), Vector3(-22, 135, 0)],
	]
	var records := []
	for index in views.size():
		var spec: Array = views[index]
		var center: Vector3 = spec[1]
		var distance := float(spec[2])
		camera.position = center + (spec[3] as Vector3).normalized() * distance
		camera.look_at(center)
		sun.rotation_degrees = spec[4]
		for warmup in 12: await get_tree().process_frame
		var folder := output.path_join("view-%d" % index)
		assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
		var frames := []
		for frame in 36:
			var orbit := sin(TAU * float(frame) / 35.0) * 0.065
			camera.position = center + (spec[3] as Vector3).rotated(Vector3.UP, orbit).normalized() * distance
			camera.look_at(center)
			if index == 2: sun.rotation_degrees.y = 135.0 + sin(TAU * float(frame) / 35.0) * 12.0
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			assert(shot.save_png(folder.path_join("%04d.png" % frame)) == OK)
			if frame == 0: assert(shot.save_png(folder.path_join("checkpoint.png")) == OK)
			frames.append({"camera": str(camera.global_transform), "distance": distance, "fov": camera.fov, "sun": str(sun.global_transform)})
		records.append({"label": spec[0], "frames": frames})
		FileAccess.open(output.path_join("review-views.json"), FileAccess.WRITE).store_string(JSON.stringify(records, "\t"))
		print("BUILDING_REVIEW view=", index)
	var manifest := {"source_ref": OS.get_environment("FL_CAPTURE_REF"), "subject": kind, "appearance_entity_id": appearance_seed,
		"renderer": RenderingServer.get_current_rendering_method(), "resolution": str(get_viewport().size), "fps": 12,
		"exposure": env.tonemap_exposure, "tonemap": env.tonemap_mode, "msaa": "4x", "views": records,
		"stage": "Native perspective research-post fixture; fixed command-distance and close inspection, no gameplay simulation",
		"arguments": OS.get_cmdline_user_args()}
	FileAccess.open(output.path_join("review-capture.json"), FileAccess.WRITE).store_string(JSON.stringify(manifest, "\t"))

## Matched native stop-sign pullback. No simulation or model modifications.
func _stop_motion(kind: String) -> void:
	assert(single and kind == "stop_sign_face")
	var folder := output.path_join("stop-motion")
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var records: Array = []
	for frame in 144:
		var t := float(frame) / 12.0
		var pull := smoothstep(2.0, 6.0, t) * (1.0 - smoothstep(8.0, 11.5, t))
		var distance := exp(lerpf(log(2.2), log(55.0), pull))
		var pitch := lerpf(5.0, 44.0, pull)
		var yaw := 0.25 + sin(t * TAU / 12.0) * 0.08
		for cell: Dictionary in motion_cells:
			var camera: Camera3D = cell.camera
			camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			camera.fov = 48.0
			var direction := Vector3(sin(yaw) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)), -cos(yaw) * cos(deg_to_rad(pitch)))
			camera.position = cell.center + direction * distance
			camera.look_at(cell.center)
			records.append({"frame": frame, "distance": distance, "pitch": pitch, "yaw": yaw, "camera": str(camera.transform), "sun": str(cell.sun.transform)})
		if frame == 0:
			for warmup in 12:
				await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		assert(get_viewport().get_texture().get_image().save_png(folder.path_join("%04d.png" % frame)) == OK)
		if frame == 0:
			print("STOP_CHECKPOINT ", output)
	var record := {"source_ref": OS.get_environment("FL_CAPTURE_REF"), "renderer": RenderingServer.get_current_rendering_method(), "seed": 5, "fps": 12, "fov": 48, "resolution": [1600, 900], "frames": records, "stage": "Native scenery fixture; sign center targeted, default-distance 55m / pitch 44 degrees / FOV 48; no world simulation", "exposure": 1, "msaa": "4x"}
	FileAccess.open(output.path_join("motion-capture.json"), FileAccess.WRITE).store_string(JSON.stringify(record, "  "))
