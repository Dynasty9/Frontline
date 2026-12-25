extends UnitTest
## The rooms behind house windows (WindowRooms, the glass shader's interior
## mapping): the glass shader carries the room term and only house glass asks
## for it; a window's whole panes carry where on the window each point is, its
## size and the room's depth on their UVs, and keep them through merging; and
## the room a window shows is picked from where it is, the same every time.


func test_house_glass_shows_a_room_behind_it() -> void:
	var src: String = Mats.SURFACE_SHADER
	check(src.contains("uniform bool interior_rooms") and src.contains("interior_rooms && !vehicle_surface && UV.y >= 16.0"), "the glass shader has the room term")
	# (the shader's hash is WindowRooms.room_hash's, constant for constant)
	for k: String in ["1597334677u", "2654435761u", "3812015801u", "2246822519u", "3266489917u"]:
		check(src.contains(k), "the shader's room hash uses %s, as WindowRooms.room_hash" % k)
	check(ProjectSettings.has_setting("shader_globals/room_day"), "room_day is a registered shader global")
	check(Mats.get_mat("glass").get_shader_parameter("interior_rooms") == true, "house glass shows its room")
	check(Mats.get_mat("window_lit").get_shader_parameter("interior_rooms") == true, "lit glass shows its lamp-lit room")
	check(Mats.get_mat("armor_glass").get_shader_parameter("interior_rooms") != true, "a vehicle's ballistic glass has no room behind it")
	check(Mats.get_mat("glass_blind").get_shader_parameter("interior_rooms") != true, "closed blind glass keeps its slats, not an interior room")
	check(Mats.get_mat("glass_blind").get_shader_parameter("pattern") == MaterialPresets.WOOD, "blind glass retains its slat pattern")
	# the painted rooms: a picture of 16 rooms by day over the same by night,
	# given to house glass, drawn on desktops (the browser has no texture to spare)
	var atlas := load(WindowRooms.ATLAS) as Texture2D
	check(atlas != null and atlas.get_size() == Vector2(896 * 4, 648 * 8), "the rooms' picture is 4 rooms across, 8 down (%s)" % [atlas.get_size() if atlas else (null as Variant)])
	check(Mats.get_mat("glass").get_shader_parameter("room_atlas") == atlas, "house glass is given the painted rooms")
	check(src.contains("uniform sampler2D room_atlas") and src.contains("textureGrad(room_atlas"), "the glass shader draws the painted rooms")
	var at := src.find("uniform sampler2D room_atlas")
	check(src.substr(maxi(at - 60, 0), 60).contains("#if CURRENT_RENDERER != RENDERER_COMPATIBILITY"), "the browser's shader keeps within its textures: no painted rooms there")


func test_panes_carry_their_window_on_their_uvs() -> void:
	# round trip
	var uv := WindowRooms.pack(Vector2(-0.4, 0.3), Vector2(1.3, 1.0), 3.5)
	var back := WindowRooms.unpack(uv)
	check((back[0] as Vector2).distance_to(Vector2(-0.4, 0.3)) < 0.002, "the point comes back (%s)" % back[0])
	check((back[1] as Vector2).distance_to(Vector2(1.5, 1.0)) < 0.001, "the window's size comes back, its width to the half metre (%s)" % back[1])
	check(is_equal_approx(float(back[2]), 3.5), "the room's depth comes back (%s)" % back[2])
	# a window's whole panes: their outside faces carry the window, nothing else does
	var root := Node3D.new()
	var k := BuildingKit.nodes(root)
	BuildingOpenings.window(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), {"glazing": 1.0, "room": 4.0})
	var faces := 0
	for child in root.get_children():
		var mi := child as MeshInstance3D
		if Mats.base_of(mi.material_override) != Mats.get_mat("glass"):
			continue
		var arr := mi.mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in uvs.size():
			var out := ns[i].z > 0.9
			check((uvs[i].y >= WindowRooms.SPAN) == out, "only a pane's outside face carries its room (normal %s, uv %s)" % [ns[i], uvs[i]])
			if out:
				faces += 1
				var w := WindowRooms.unpack(uvs[i])
				# the point is where it is on the window: the pane's own place plus its offset
				var on_window: Vector3 = mi.position + vs[i] - Vector3(0, 1.5, -0.1)
				check((w[0] as Vector2).distance_to(Vector2(on_window.x, on_window.y)) < 0.005, "a pane's UV is its place on the window (%s, %s)" % [w[0], on_window])
				check(is_equal_approx(float(w[2]), 4.0), "the room is as deep as the builder said (%s)" % w[2])
	check(faces == 4 * 6, "four whole panes, each an outside face (%d corners)" % faces)
	# merged, as a town's houses are, the panes keep it
	Mats.merge_static(root)
	var kept := 0
	for child in root.get_children():
		var mi := child as MeshInstance3D
		# (merged, the glass is drawn by its vertex-coloured copy)
		if mi == null or not (mi.material_override is ShaderMaterial) or (mi.material_override as ShaderMaterial).get_shader_parameter("interior_rooms") != true:
			continue
		var uvs = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		if uvs != null:
			for u: Vector2 in uvs:
				if u.y >= WindowRooms.SPAN:
					kept += 1
	check(kept == 4 * 6, "merging keeps the rooms on the panes (%d)" % kept)
	root.free()
	# an upper storey's rooms reach halfway through the house
	var sk := BuildingKit.nodes(Node3D.new())
	BuildingStoreys.upper(sk, 9.0, 7.6, 3.0, 5.8, "plaster", Color(0.8, 0.75, 0.7), Color.WHITE, sk.rng)
	var depths := {}
	for child in sk.sink.root.get_children():
		var mi := child as MeshInstance3D
		if Mats.base_of(mi.material_override) not in [Mats.get_mat("glass"), Mats.get_mat("window_lit")]:
			continue
		var su: PackedVector2Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for u: Vector2 in su:
			if u.y >= WindowRooms.SPAN:
				depths[float(WindowRooms.unpack(u)[2])] = true
	check(depths.has(4.0) and depths.has(4.5), "front rooms reach 4 m in, end rooms 4.5 (%s)" % [depths.keys()])
	sk.sink.root.free()


func test_a_broken_pane_shows_its_room_through_the_hole() -> void:
	# the window's panes all blown in, shards left in the putty of each
	var root := Node3D.new()
	var k := BuildingKit.nodes(root)
	BuildingOpenings.window(k, Vector3(0, 1.5, 0), Vector2(1.3, 1.0), {"glazing": 0.0, "cracked": 1.0, "room": 4.0})
	var holes := 0
	var shards := 0
	for child in root.get_children():
		var mi := child as MeshInstance3D
		var base := Mats.base_of(mi.material_override)
		if base != Mats.get_mat("glass_open") and base != Mats.get_mat("glass"):
			continue
		var arr := mi.mesh.surface_get_arrays(0)
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var outside := 0
		for i in uvs.size():
			if ns[i].z > 0.9:
				check(uvs[i].y >= WindowRooms.SPAN and is_equal_approx(float(WindowRooms.unpack(uvs[i])[2]), 4.0), "what faces the street carries the room (%s)" % uvs[i])
				outside += 1
		check(outside > 0, "it faces the street")
		if base == Mats.get_mat("glass_open"):
			holes += 1
			check(uvs.size() == 6, "a hole is one face toward the street, none inward (%d corners)" % uvs.size())
		else:
			shards += 1
	check(holes == 4, "every gone pane has the room behind its hole (%d of 4)" % holes)
	check(shards == 4, "the shards left show the room as glass does (%d)" % shards)
	check(Mats.get_mat("glass_open").get_shader_parameter("room_open") == true and Mats.get_mat("glass").get_shader_parameter("room_open") != true, "a hole shows the room with no glass over it")
	check(Mats.get_mat("window_open_lit").get_shader_parameter("lit") == 1.0, "a lit room's lamp shows through its broken panes")
	check(Mats.SURFACE_SHADER.contains("room_open ? 1.0"), "the shader draws a hole's room with no glass sheen")
	root.free()


func test_a_window_keeps_its_room() -> void:
	var seen_walls := {}
	var seen_props := {}
	var curtained := 0
	for i in 200:
		var p := Vector3(-300.0 + i * 3.1, 1.5 + float(i % 3) * 2.8, 120.0 - i * 1.7)
		var a := WindowRooms.layout(p)
		check(a == WindowRooms.layout(p), "the same window, the same room")
		# every pane of one window finds the same middle, give or take float rounding
		check(a == WindowRooms.layout(p + Vector3(0.0001, -0.0001, 0.0001)), "a pane a hair off finds the same room")
		seen_walls[a.wall] = true
		seen_props[a.prop] = true
		if float(a.curtain) > 0.0:
			curtained += 1
		check(int(a.wall) < WindowRooms.WALLS and int(a.prop) < WindowRooms.PROPS and absf(float(a.shift)) <= 0.5, "a room is one the shader can draw")
	check(seen_walls.size() == WindowRooms.WALLS and seen_props.size() == WindowRooms.PROPS, "a street's rooms differ (%d walls, %d furnishings)" % [seen_walls.size(), seen_props.size()])
	check(curtained > 50 and curtained < 150, "about half have a curtain drawn part way (%d of 200)" % curtained)
	# the light the rooms take: a room by day, a dimmer warmer one at golden hour, dark at night
	var day := Atmosphere.room_daylight(Atmosphere.MOODS["day"])
	var golden := Atmosphere.room_daylight(Atmosphere.MOODS["golden"])
	var night := Atmosphere.room_daylight(Atmosphere.MOODS["night"])
	check(day.length() > night.length() * 10.0 and golden.x > golden.z and night.length() < 0.1, "daylight in the rooms follows the time of day (%s %s %s)" % [day, golden, night])
