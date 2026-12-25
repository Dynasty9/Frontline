extends Node3D
## Bakes the rooms seen through house windows (WindowRooms, the glass shader's
## interior mapping) into one picture. Since the rooms were repainted as
## photographs (tools/rooms/photo_atlas.py packs those into
## assets/rooms/rooms.jpg), this bake is their layout guide: the camera, walls
## and furniture each photograph was painted over. Each room is
## built here as a real room, its walls papered, its floor boarded, its
## furniture standing in it, and photographed once by day (the light coming in
## at the window) and once by night (its lamp lit), from just outside the
## missing front wall: a camera as far out as the room is deep, its view just
## filling the front opening, so the back wall fills the middle half of the
## picture. The glass shader projects a window's view ray into a box the same
## way, so a picture of a room serves as the room (after Ben Golus's single
## texture interior mapping, as Spider-Man's windows do it).
##
##   python tools/launch.py look --res 448x324 --scene res://tools/rooms/bake_rooms.tscn
##
## The picture: COLS rooms across, ROWS down by day, the same again below by
## night. Rooms 0-11 are a house's (parlours, kitchens, bedrooms, dining
## rooms, a study, a nursery), 12-13 rooms the war has been through, 14-15
## shops (shop windows draw from those).

const W := 3.6
const H := 2.6
const D := 3.8
const TILE := Vector2i(448, 324)
const COLS := 4
const ROWS := 4
const OUT := "res://build/rooms/layout.jpg"  # (the guide; the game reads the photographs, assets/rooms/rooms.jpg)

var _room: Node3D
var _sun: DirectionalLight3D
var _fill: OmniLight3D
var _lamps: Array[Light3D] = []
var _glows: Array[StandardMaterial3D] = []
var _env: Environment
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()


func _ready() -> void:
	get_window().size = TILE
	var cam := Camera3D.new()
	# as far out as the room is deep, its view just the front opening
	cam.position = Vector3(0, H * 0.5, D)
	cam.fov = rad_to_deg(2.0 * atan(H * 0.5 / D))
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.05
	add_child(cam)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.ssao_enabled = true
	_env.ssao_radius = 0.6
	_env.ssao_intensity = 2.5
	_env.ssil_enabled = true
	_env.ssil_intensity = 1.2
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	# the daylight in at the window: from the front, a little from above and aside
	_sun.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(14.0), 0.0)
	_sun.shadow_enabled = true
	_sun.light_angular_distance = 3.0
	add_child(_sun)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(0, 1.5, 0.4)
	_fill.omni_range = 9.0
	_fill.omni_attenuation = 1.6
	_fill.light_color = Color(0.92, 0.95, 1.0)
	_fill.light_specular = 0.0
	add_child(_fill)
	_noise.seed = 7
	_noise.frequency = 0.02
	var atlas := Image.create(TILE.x * COLS, TILE.y * ROWS * 2, false, Image.FORMAT_RGB8)
	for i in COLS * ROWS:
		_rng.seed = 1000 + i * 7919
		_build(i)
		for night in 2:
			_light(night == 1)
			for f in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			if shot.get_size() != TILE:
				shot.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
			var at := Vector2i((i % COLS) * TILE.x, (i / COLS + night * ROWS) * TILE.y)
			atlas.blit_rect(shot, Rect2i(Vector2i.ZERO, TILE), at)
		_room.free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	assert(atlas.save_jpg(OUT, 0.9) == OK)
	print("ROOMS baked %d rooms to %s" % [COLS * ROWS, OUT])
	get_tree().quit()


## Day: the window's light and the sky's; night: only the room's own lamps.
func _light(night: bool) -> void:
	_sun.visible = not night
	_fill.visible = not night
	_sun.light_energy = 0.9
	_fill.light_energy = 1.0
	_env.ambient_light_color = Color(0.62, 0.66, 0.72) if not night else Color(0.02, 0.022, 0.03)
	_env.ambient_light_energy = 0.4 if not night else 1.0
	for l in _lamps:
		l.visible = night
	for g in _glows:
		g.emission_enabled = night


# --- the rooms ---------------------------------------------------------------

func _build(i: int) -> void:
	_room = Node3D.new()
	add_child(_room)
	_lamps.clear()
	_glows.clear()
	var paper := _pick([Color(0.62, 0.55, 0.42), Color(0.45, 0.52, 0.5), Color(0.55, 0.42, 0.38), Color(0.68, 0.64, 0.55),
		Color(0.42, 0.46, 0.36), Color(0.5, 0.45, 0.55), Color(0.7, 0.62, 0.48), Color(0.36, 0.42, 0.5)])
	match i:
		0, 1, 2:  # parlours
			_shell(_paper(paper, i), _boards(Color(0.36, 0.22, 0.12)), true)
			_rug(Vector3(0.0, 0, -2.0), Vector2(2.2, 1.6), _pick([Color(0.45, 0.12, 0.1), Color(0.18, 0.22, 0.4), Color(0.3, 0.32, 0.18)]))
			_fireplace(Vector3(-0.2 if i != 1 else 0.6, 0, -D))
			_sofa(Vector3(0.9 if i != 1 else -0.9, 0, -1.4), _pick([Color(0.35, 0.18, 0.12), Color(0.22, 0.28, 0.2), Color(0.5, 0.42, 0.3)]), deg_to_rad(90.0 if i != 1 else -90.0))
			_armchair(Vector3(-1.2 if i != 1 else 1.2, 0, -2.6), Color(0.4, 0.2, 0.15), deg_to_rad(40.0 if i != 1 else -40.0))
			_table(Vector3(0.0, 0, -1.9), Vector3(0.9, 0.45, 0.5), Color(0.3, 0.17, 0.08))
			_pictures(i)
			_standard_lamp(Vector3(-1.5 if i != 1 else 1.5, 0, -3.4))
			if i == 2:
				_bookcase(Vector3(1.25, 0, -D + 0.2))
		3, 4:  # kitchens
			_shell(_tiles(Color(0.86, 0.85, 0.8), i == 4), _checker(), false)
			_counter(Vector3(-0.6, 0, -D + 0.32), 2.2)
			_range(Vector3(1.15, 0, -D + 0.35))
			_table(Vector3(0.2, 0, -1.8), Vector3(1.3, 0.76, 0.8), Color(0.55, 0.42, 0.28))
			_chair(Vector3(-0.55, 0, -1.8), deg_to_rad(90.0), Color(0.45, 0.3, 0.18))
			_chair(Vector3(0.95, 0, -1.8), deg_to_rad(-90.0), Color(0.45, 0.3, 0.18))
			_dresser(Vector3(-W * 0.5 + 0.25, 0, -1.6), deg_to_rad(90.0))
			_pendant(Vector3(0.2, H, -1.8))
		5, 6, 7:  # bedrooms
			_shell(_paper(paper, i), _boards(Color(0.42, 0.28, 0.16)), true)
			_bed(Vector3(0.3 if i != 6 else -0.3, 0, -D + 1.05), _pick([Color(0.75, 0.72, 0.62), Color(0.55, 0.2, 0.18), Color(0.3, 0.35, 0.5)]))
			_wardrobe(Vector3(-1.35 if i != 6 else 1.35, 0, -2.2), deg_to_rad(90.0 if i != 6 else -90.0))
			_chest(Vector3(1.3 if i != 6 else -1.3, 0, -1.2), deg_to_rad(-90.0 if i != 6 else 90.0))
			_rug(Vector3(0.3, 0, -1.4), Vector2(1.6, 0.8), Color(0.45, 0.35, 0.25))
			_pictures(i)
			_pendant(Vector3(0.0, H, -1.9))
			if i == 7:
				_chair(Vector3(-0.9, 0, -0.9), deg_to_rad(30.0), Color(0.35, 0.25, 0.15))
		8, 9:  # dining rooms
			_shell(_paper(paper, i), _boards(Color(0.3, 0.18, 0.1)), true)
			_table(Vector3(0.0, 0, -2.0), Vector3(1.8, 0.76, 0.95), Color(0.28, 0.15, 0.07))
			for s in [-0.55, 0.55]:
				_chair(Vector3(s, 0, -1.35), deg_to_rad(180.0), Color(0.3, 0.16, 0.08))
				_chair(Vector3(s, 0, -2.65), 0.0, Color(0.3, 0.16, 0.08))
			_sideboard(Vector3(0.0, 0, -D + 0.25))
			_pictures(i)
			_chandelier(Vector3(0.0, H, -2.0))
		10:  # a study
			_shell(_panelled(Color(0.32, 0.2, 0.12), paper), _boards(Color(0.3, 0.2, 0.12)), true)
			_bookcase(Vector3(-0.8, 0, -D + 0.2))
			_bookcase(Vector3(0.3, 0, -D + 0.2))
			_desk(Vector3(0.9, 0, -2.0))
			_chair(Vector3(0.9, 0, -1.5), deg_to_rad(180.0), Color(0.35, 0.15, 0.08))
			_rug(Vector3(0.0, 0, -1.8), Vector2(2.4, 1.6), Color(0.38, 0.1, 0.08))
			_table_lamp(Vector3(1.3, 0.78, -2.2))
		11:  # a nursery or a small back room
			_shell(_paper(Color(0.62, 0.66, 0.72), 3), _boards(Color(0.5, 0.36, 0.22)), true)
			_bed(Vector3(-0.8, 0, -D + 0.9), Color(0.8, 0.78, 0.7), 1.0)
			_chest(Vector3(1.2, 0, -D + 0.3), 0.0)
			_box(Vector3(0.6, 0.2, -1.2), Vector3(0.5, 0.4, 0.4), _mat(Color(0.6, 0.3, 0.2)))  # a toy box
			_rug(Vector3(0.0, 0, -1.8), Vector2(1.4, 1.0), Color(0.5, 0.55, 0.65))
			_pendant(Vector3(0.0, H, -1.9))
		12, 13:  # rooms the war has been through
			_shell(_paper(paper * 0.8, i, true), _boards(Color(0.3, 0.22, 0.15)), true)
			_table(Vector3(0.4, 0, -2.2), Vector3(1.2, 0.76, 0.7), Color(0.3, 0.2, 0.1), deg_to_rad(12.0))
			var c := _chair(Vector3(-0.6, 0.22, -1.6), 0.0, Color(0.3, 0.18, 0.1))
			c.rotation = Vector3(deg_to_rad(90.0), deg_to_rad(40.0), 0.0)  # knocked over
			_wardrobe(Vector3(1.35, 0, -2.8), deg_to_rad(-90.0))
			_debris(40 if i == 12 else 70)
			if i == 13:
				_crates()
			_pendant(Vector3(-0.3, H, -1.8), true)
			# the light gone, a lantern or a candle on the table instead
			_lantern(Vector3(0.4, 0.78, -2.2))
		14, 15:  # shops
			_shell(_paper(Color(0.8, 0.78, 0.7), 0), _checker() if i == 14 else _boards(Color(0.4, 0.3, 0.2)), false)
			_shop_shelves(Vector3(0.0, 0, -D + 0.22), W - 0.3)
			_shop_shelves(Vector3(-W * 0.5 + 0.22, 0, -2.0), 2.6, deg_to_rad(90.0))
			_counter(Vector3(0.5, 0, -1.4), 1.8, deg_to_rad(0.0), Color(0.4, 0.25, 0.12))
			_pendant(Vector3(-0.4, H, -1.6))
			_pendant(Vector3(0.8, H, -2.8))


## The walls, floor and ceiling (no front wall: that's where the camera is),
## a skirting, a cornice, and in some rooms a door in a side wall.
func _shell(wall: Material, floor_m: Material, door: bool) -> void:
	_box(Vector3(0, -0.05, -D * 0.5), Vector3(W, 0.1, D), floor_m)
	_box(Vector3(0, H + 0.05, -D * 0.5), Vector3(W, 0.1, D), _mat(Color(0.82, 0.8, 0.75), 0.95))
	_box(Vector3(0, H * 0.5, -D - 0.05), Vector3(W, H, 0.1), wall)
	var side_door := door and _rng.randf() < 0.7
	var dz := -D + 0.9 + _rng.randf() * 1.2
	for s in [-1.0, 1.0]:
		var sx: float = s * (W * 0.5 + 0.05)
		if side_door and s > 0.0:
			# the wall either side of a door, open a little on a dark hall
			_box(Vector3(sx, H * 0.5, (0.0 + dz + 0.45) * 0.5), Vector3(0.1, H, absf(dz + 0.45)), wall)
			_box(Vector3(sx, H * 0.5, (dz - 0.45 - D) * 0.5), Vector3(0.1, H, absf(D + dz - 0.45)), wall)
			_box(Vector3(sx, H - 0.28, dz), Vector3(0.1, 0.56, 0.9), wall)
			var leaf := _box(Vector3(0, 1.02, -0.42), Vector3(0.04, 2.04, 0.84), _mat(Color(0.42, 0.3, 0.2)))
			var hinge := Node3D.new()
			hinge.position = Vector3(sx - 0.05, 0, dz + 0.45)
			hinge.rotation.y = deg_to_rad(35.0)
			_room.add_child(hinge)
			leaf.reparent(hinge, false)
			_box(Vector3(sx + 0.6, H * 0.5, dz), Vector3(1.0, H, 1.4), _mat(Color(0.05, 0.05, 0.05)))  # the hall
			for z in [dz - 0.47, dz + 0.47]:
				_box(Vector3(sx - 0.06, 1.05, z), Vector3(0.04, 2.1, 0.06), _mat(Color(0.85, 0.82, 0.75)))
			_box(Vector3(sx - 0.06, 2.1, dz), Vector3(0.04, 0.06, 1.0), _mat(Color(0.85, 0.82, 0.75)))
			continue
		_box(Vector3(sx, H * 0.5, -D * 0.5), Vector3(0.1, H, D), wall)
	var trim := _mat(Color(0.85, 0.82, 0.76), 0.6)
	_box(Vector3(0, 0.07, -D + 0.01), Vector3(W, 0.14, 0.02), trim)
	_box(Vector3(0, H - 0.05, -D + 0.03), Vector3(W, 0.1, 0.06), trim)
	for s in [-1.0, 1.0]:
		_box(Vector3(s * (W * 0.5 - 0.01), 0.07, -D * 0.5), Vector3(0.02, 0.14, D), trim)
		_box(Vector3(s * (W * 0.5 - 0.03), H - 0.05, -D * 0.5), Vector3(0.06, 0.1, D), trim)


# --- furniture ---------------------------------------------------------------

func _sofa(at: Vector3, col: Color, yaw: float) -> void:
	var n := _group(at, yaw)
	var m := _mat(col, 0.9)
	_box(Vector3(0, 0.22, 0), Vector3(1.9, 0.44, 0.85), m, n)
	_box(Vector3(0, 0.6, -0.34), Vector3(1.9, 0.6, 0.18), m, n)
	for s in [-1.0, 1.0]:
		_box(Vector3(s * 0.87, 0.36, 0), Vector3(0.18, 0.72, 0.85), m, n)
	for s in [-0.45, 0.45]:
		_box(Vector3(s, 0.5, 0.02), Vector3(0.85, 0.12, 0.7), _mat(col * 1.12, 0.9), n)


func _armchair(at: Vector3, col: Color, yaw: float) -> void:
	var n := _group(at, yaw)
	var m := _mat(col, 0.9)
	_box(Vector3(0, 0.24, 0), Vector3(0.85, 0.48, 0.8), m, n)
	_box(Vector3(0, 0.7, -0.32), Vector3(0.85, 0.75, 0.16), m, n)
	for s in [-1.0, 1.0]:
		_box(Vector3(s * 0.36, 0.4, 0), Vector3(0.14, 0.8, 0.8), m, n)


func _table(at: Vector3, size: Vector3, col: Color, yaw := 0.0) -> void:
	var n := _group(at, yaw)
	var m := _mat(col, 0.5)
	_box(Vector3(0, size.y - 0.02, 0), Vector3(size.x, 0.04, size.z), m, n)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * (size.x * 0.5 - 0.05), (size.y - 0.04) * 0.5, sz * (size.z * 0.5 - 0.05)), Vector3(0.05, size.y - 0.04, 0.05), m, n)
	if size.y > 0.6 and _rng.randf() < 0.6:
		# a cloth, a bowl, a vase on it
		_box(Vector3(0, size.y + 0.002, 0), Vector3(size.x * 0.7, 0.005, size.z * 0.8), _mat(Color(0.85, 0.83, 0.78)), n)
		_cyl(Vector3(_rng.randf_range(-0.2, 0.2), size.y + 0.06, 0), 0.07, 0.12, _mat(_pick([Color(0.6, 0.65, 0.7), Color(0.7, 0.4, 0.2), Color(0.2, 0.3, 0.5)]), 0.3), n)


func _chair(at: Vector3, yaw: float, col: Color) -> Node3D:
	var n := _group(at, yaw)
	var m := _mat(col, 0.6)
	_box(Vector3(0, 0.45, 0), Vector3(0.42, 0.04, 0.42), m, n)
	_box(Vector3(0, 0.75, -0.19), Vector3(0.42, 0.55, 0.04), m, n)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(sx * 0.18, 0.22, sz * 0.18), Vector3(0.035, 0.45, 0.035), m, n)
	return n


func _fireplace(at: Vector3) -> void:
	var n := _group(at, 0.0)
	var stone := _mat(Color(0.72, 0.68, 0.6), 0.7)
	_box(Vector3(0, 0.55, 0.12), Vector3(1.3, 1.1, 0.24), stone, n)
	_box(Vector3(0, 0.4, 0.2), Vector3(0.62, 0.7, 0.2), _mat(Color(0.03, 0.025, 0.02)), n)
	_box(Vector3(0, 1.12, 0.17), Vector3(1.45, 0.06, 0.34), _mat(Color(0.3, 0.18, 0.1), 0.4), n)
	# a mirror over it, a clock and candlesticks on the mantel
	_box(Vector3(0, 1.62, 0.03), Vector3(0.8, 0.7, 0.03), _mat(Color(0.35, 0.25, 0.1), 0.4), n)
	# (an old glass, its silvering gone dull: it gives back the room, dimly)
	var glass := _mat(Color(0.55, 0.56, 0.55), 0.35)
	glass.metallic = 0.5
	_box(Vector3(0, 1.62, 0.05), Vector3(0.68, 0.58, 0.01), glass, n)
	_box(Vector3(0, 1.25, 0.2), Vector3(0.22, 0.2, 0.1), _mat(Color(0.25, 0.15, 0.08), 0.4), n)
	for s in [-0.5, 0.5]:
		_cyl(Vector3(s, 1.24, 0.2), 0.03, 0.18, _mat(Color(0.7, 0.55, 0.25), 0.3), n)
	# embers, glowing by night
	var ember := _mat(Color(0.2, 0.05, 0.0))
	ember.emission = Color(1.0, 0.35, 0.08)
	ember.emission_energy_multiplier = 3.0
	_glows.append(ember)
	_box(Vector3(0, 0.12, 0.2), Vector3(0.45, 0.1, 0.15), ember, n)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.3, 0.6)
	glow.light_color = Color(1.0, 0.45, 0.15)
	glow.light_energy = 1.2
	glow.omni_range = 3.0
	n.add_child(glow)
	_lamps.append(glow)


func _bookcase(at: Vector3) -> void:
	var n := _group(at, 0.0)
	var wood := _mat(Color(0.3, 0.18, 0.1), 0.6)
	_box(Vector3(0, 0.95, 0), Vector3(0.95, 1.9, 0.32), wood, n)
	for s in 5:
		var y := 0.12 + s * 0.36
		var x := -0.42
		while x < 0.4:
			var bw := _rng.randf_range(0.03, 0.07)
			var bh := _rng.randf_range(0.2, 0.3)
			_box(Vector3(x + bw * 0.5, y + bh * 0.5, 0.05), Vector3(bw, bh, 0.24), _mat(_pick([Color(0.4, 0.1, 0.08), Color(0.12, 0.2, 0.35), Color(0.15, 0.25, 0.12), Color(0.5, 0.4, 0.25), Color(0.2, 0.15, 0.1), Color(0.6, 0.55, 0.45)]), 0.8), n)
			x += bw + 0.004
			if _rng.randf() < 0.06:
				x += 0.1


func _pictures(i: int) -> void:
	# a picture or two on the back wall, and one on a side wall
	var spots: Array = [Vector3(_rng.randf_range(-1.1, 1.1), 1.65, -D + 0.03)]
	if _rng.randf() < 0.6:
		spots.append(Vector3(W * 0.5 - 0.03, 1.6, -_rng.randf_range(1.2, 2.6)))
	for p: Vector3 in spots:
		var size := Vector2(_rng.randf_range(0.35, 0.7), _rng.randf_range(0.3, 0.55))
		var side := absf(p.x) > W * 0.5 - 0.1
		var n := _group(p, deg_to_rad(-90.0) if side else 0.0)
		_box(Vector3(0, 0, 0), Vector3(size.x, size.y, 0.03), _mat(_pick([Color(0.4, 0.28, 0.1), Color(0.1, 0.07, 0.05), Color(0.6, 0.5, 0.25)]), 0.4), n)
		var art := StandardMaterial3D.new()
		art.albedo_texture = _landscape(i * 31 + spots.find(p))
		art.roughness = 0.6
		_box(Vector3(0, 0, 0.012), Vector3(size.x - 0.08, size.y - 0.08, 0.01), art, n)


func _standard_lamp(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_cyl(Vector3(0, 0.75, 0), 0.015, 1.5, _mat(Color(0.2, 0.15, 0.1)), n)
	_cyl(Vector3(0, 0.02, 0), 0.15, 0.04, _mat(Color(0.2, 0.15, 0.1)), n)
	_shade(Vector3(0, 1.5, 0), 0.22, n)


func _table_lamp(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_cyl(Vector3(0, 0.12, 0), 0.05, 0.24, _mat(Color(0.6, 0.5, 0.2), 0.3), n)
	_shade(Vector3(0, 0.3, 0), 0.14, n)


func _pendant(at: Vector3, broken := false) -> void:
	var n := _group(at, 0.0)
	_cyl(Vector3(0, -0.25, 0), 0.006, 0.5, _mat(Color(0.1, 0.1, 0.1)), n)
	if broken:
		return
	_shade(Vector3(0, -0.55, 0), 0.2, n)


func _lantern(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_cyl(Vector3(0, 0.08, 0), 0.05, 0.16, _mat(Color(0.2, 0.2, 0.18), 0.4), n)
	var flame := _mat(Color(0.3, 0.2, 0.1))
	flame.emission = Color(1.0, 0.6, 0.25)
	flame.emission_energy_multiplier = 4.0
	_glows.append(flame)
	_cyl(Vector3(0, 0.2, 0), 0.03, 0.08, flame, n)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.3, 0.1)
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 1.3
	l.omni_range = 4.5
	l.omni_attenuation = 1.6
	l.shadow_enabled = true
	n.add_child(l)
	_lamps.append(l)


func _chandelier(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_cyl(Vector3(0, -0.3, 0), 0.01, 0.6, _mat(Color(0.5, 0.4, 0.2), 0.3), n)
	for k in 5:
		var a := k * TAU / 5.0
		_shade(Vector3(cos(a) * 0.25, -0.65, sin(a) * 0.25), 0.07, n, 0.35)


## A lampshade, glowing by night, with the lamp's light under it.
func _shade(at: Vector3, r: float, parent: Node3D, energy := 1.0) -> void:
	var m := _mat(Color(0.85, 0.75, 0.55), 0.9)
	m.emission = Color(1.0, 0.78, 0.5)
	m.emission_energy_multiplier = 2.0
	_glows.append(m)
	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.55
	cm.bottom_radius = r
	cm.height = r * 0.9
	c.mesh = cm
	c.material_override = m
	c.position = at
	# (a shade lets its light through: it throws no shadow of its own)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(c)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0, -0.1, 0)
	l.light_color = Color(1.0, 0.8, 0.56)
	l.light_energy = 2.2 * energy
	l.omni_range = 6.0
	l.omni_attenuation = 1.4
	l.shadow_enabled = true
	parent.add_child(l)
	_lamps.append(l)


func _counter(at: Vector3, w: float, yaw := 0.0, col := Color(0.82, 0.8, 0.72)) -> void:
	var n := _group(at, yaw)
	_box(Vector3(0, 0.44, 0), Vector3(w, 0.88, 0.6), _mat(col, 0.6), n)
	_box(Vector3(0, 0.9, 0), Vector3(w + 0.04, 0.04, 0.64), _mat(Color(0.4, 0.3, 0.2), 0.4), n)
	for k in int(w / 0.5):
		_box(Vector3(-w * 0.5 + 0.25 + k * 0.5, 0.45, 0.305), Vector3(0.44, 0.75, 0.01), _mat(col * 0.92, 0.6), n)
	# jars, a kettle, a breadboard on it
	for k in 4:
		_cyl(Vector3(_rng.randf_range(-w * 0.45, w * 0.45), 1.0, _rng.randf_range(-0.2, 0.1)), _rng.randf_range(0.04, 0.08), _rng.randf_range(0.1, 0.22), _mat(_pick([Color(0.8, 0.8, 0.75), Color(0.5, 0.3, 0.15), Color(0.3, 0.4, 0.3), Color(0.7, 0.2, 0.1)]), 0.4), n)


func _range(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_box(Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.62), _mat(Color(0.1, 0.1, 0.1), 0.4), n)
	_box(Vector3(0, 0.4, 0.315), Vector3(0.5, 0.4, 0.01), _mat(Color(0.5, 0.5, 0.5), 0.3), n)
	_box(Vector3(0, 1.4, -0.2), Vector3(1.0, 1.0, 0.2), _mat(Color(0.75, 0.73, 0.68)), n)  # the chimney breast


func _dresser(at: Vector3, yaw: float) -> void:
	var n := _group(at, yaw)
	var wood := _mat(Color(0.42, 0.28, 0.15), 0.6)
	_box(Vector3(0, 0.45, 0), Vector3(1.2, 0.9, 0.45), wood, n)
	_box(Vector3(0, 1.45, -0.12), Vector3(1.2, 1.1, 0.2), wood, n)
	for s in 2:
		_box(Vector3(0, 1.2 + s * 0.4, -0.01), Vector3(1.15, 0.03, 0.22), wood, n)
		for k in 5:
			_cyl_flat(Vector3(-0.45 + k * 0.22, 1.33 + s * 0.4, -0.06), 0.09, _mat(_pick([Color(0.9, 0.9, 0.85), Color(0.55, 0.65, 0.8), Color(0.85, 0.85, 0.75)]), 0.3), n)


func _bed(at: Vector3, col: Color, factor := 1.4) -> void:
	var n := _group(at, 0.0)
	var wood := _mat(Color(0.35, 0.2, 0.1), 0.5)
	_box(Vector3(0, 0.25, 0), Vector3(factor, 0.3, 1.95), wood, n)
	_box(Vector3(0, 0.48, 0.05), Vector3(factor - 0.04, 0.18, 1.85), _mat(Color(0.88, 0.86, 0.8), 0.9), n)
	_box(Vector3(0, 0.59, 0.25), Vector3(factor + 0.06, 0.06, 1.4), _mat(col, 0.95), n)  # the blanket
	_box(Vector3(0, 0.62, -0.75), Vector3(factor - 0.3, 0.12, 0.35), _mat(Color(0.92, 0.9, 0.86), 0.9), n)
	_box(Vector3(0, 0.6, -0.97), Vector3(factor, 1.2, 0.06), wood, n)
	_box(Vector3(0, 0.4, 0.97), Vector3(factor, 0.8, 0.06), wood, n)


func _wardrobe(at: Vector3, yaw: float) -> void:
	var n := _group(at, yaw)
	var wood := _mat(Color(0.32, 0.2, 0.1), 0.5)
	_box(Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 0.55), wood, n)
	_box(Vector3(0, 1.0, 0.28), Vector3(0.01, 1.8, 0.01), _mat(Color(0.1, 0.06, 0.03)), n)
	_box(Vector3(0, 2.04, 0), Vector3(1.16, 0.08, 0.6), wood, n)


func _chest(at: Vector3, yaw: float) -> void:
	var n := _group(at, yaw)
	var wood := _mat(Color(0.38, 0.24, 0.12), 0.5)
	_box(Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.45), wood, n)
	for k in 3:
		_box(Vector3(0, 0.18 + k * 0.28, 0.23), Vector3(0.82, 0.24, 0.01), _mat(Color(0.34, 0.21, 0.1), 0.5), n)
	_cyl(Vector3(0.25, 1.0, 0), 0.06, 0.2, _mat(Color(0.7, 0.7, 0.75), 0.3), n)


func _sideboard(at: Vector3) -> void:
	var n := _group(at, 0.0)
	_box(Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 0.45), _mat(Color(0.25, 0.13, 0.06), 0.4), n)
	for k in 3:
		_cyl(Vector3(-0.5 + k * 0.5, 1.0, 0), 0.06, 0.2, _mat(_pick([Color(0.7, 0.7, 0.72), Color(0.6, 0.5, 0.2)]), 0.3), n)


func _desk(at: Vector3) -> void:
	var n := _group(at, 0.0)
	var wood := _mat(Color(0.28, 0.15, 0.07), 0.4)
	_box(Vector3(0, 0.76, 0), Vector3(1.2, 0.05, 0.65), wood, n)
	_box(Vector3(-0.42, 0.37, 0), Vector3(0.36, 0.74, 0.6), wood, n)
	_box(Vector3(0.42, 0.37, 0), Vector3(0.36, 0.74, 0.6), wood, n)
	_box(Vector3(-0.1, 0.8, 0.05), Vector3(0.4, 0.02, 0.3), _mat(Color(0.9, 0.88, 0.8)), n)  # papers


func _shop_shelves(at: Vector3, w: float, yaw := 0.0) -> void:
	var n := _group(at, yaw)
	var wood := _mat(Color(0.45, 0.32, 0.2), 0.6)
	_box(Vector3(0, 1.1, -0.02), Vector3(w, 2.2, 0.04), wood, n)
	for s in 5:
		var y := 0.3 + s * 0.42
		_box(Vector3(0, y, 0.15), Vector3(w, 0.03, 0.34), wood, n)
		var x := -w * 0.5 + 0.05
		while x < w * 0.5 - 0.1:
			var gw := _rng.randf_range(0.08, 0.2)
			var gh := _rng.randf_range(0.12, 0.3)
			var m := _mat(_pick([Color(0.8, 0.2, 0.1), Color(0.9, 0.8, 0.3), Color(0.2, 0.4, 0.7), Color(0.85, 0.85, 0.8), Color(0.3, 0.5, 0.2), Color(0.6, 0.35, 0.2)]), 0.6)
			if _rng.randf() < 0.5:
				_cyl(Vector3(x + gw * 0.5, y + gh * 0.5 + 0.015, 0.15), gw * 0.4, gh, m, n)
			else:
				_box(Vector3(x + gw * 0.5, y + gh * 0.5 + 0.015, 0.15), Vector3(gw, gh, 0.22), m, n)
			x += gw + _rng.randf_range(0.0, 0.05)


func _crates() -> void:
	for k in 4:
		var b := _box(Vector3(-1.2 + k * 0.35, 0.2 + (0.4 if k == 3 else 0.0), -D + 0.5 + (0.3 if k == 3 else 0.0)), Vector3(0.6, 0.4, 0.4), _mat(Color(0.35, 0.36, 0.22), 0.8))
		b.rotation.y = _rng.randf_range(-0.2, 0.2)


## Plaster down off the walls and the ceiling, broken things across the floor.
func _debris(n: int) -> void:
	for k in n:
		var s := _rng.randf_range(0.03, 0.18)
		var b := _box(Vector3(_rng.randf_range(-W * 0.48, W * 0.48), s * 0.25, -_rng.randf_range(0.2, D - 0.1)), Vector3(s, s * 0.5, s * _rng.randf_range(0.5, 1.5)),
			_mat(_pick([Color(0.75, 0.72, 0.65), Color(0.6, 0.58, 0.52), Color(0.35, 0.25, 0.15), Color(0.5, 0.3, 0.22)]), 0.95))
		b.rotation = Vector3(_rng.randf() * 0.6, _rng.randf() * TAU, _rng.randf() * 0.6)
	# lath showing where the ceiling's down
	_box(Vector3(0.4, H - 0.02, -1.8), Vector3(1.1, 0.03, 0.9), _mat(Color(0.12, 0.08, 0.05)))


func _rug(at: Vector3, size: Vector2, col: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _rug_tex(col)
	m.roughness = 1.0
	_box(at + Vector3(0, 0.006, 0), Vector3(size.x, 0.012, size.y), m)


# --- surfaces ----------------------------------------------------------------

## Wallpaper: stripes, a printed sprig, a damask, or plain distemper; old and
## faded, darker where it's been handled. `torn`: peeling, plaster showing.
func _paper(base: Color, i: int, torn := false) -> Material:
	var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
	var kind := i % 4
	var ink := base.darkened(0.25)
	if i % 3 == 1:
		ink = base.lightened(0.18)
	for y in 256:
		for x in 256:
			var c := base
			var u := x / 256.0
			var v := y / 256.0
			match kind:
				0:  # stripes
					if fmod(u * 4.0, 1.0) < 0.35:
						c = ink
				1:  # a sprig in a lattice
					var cu := fmod(u * 4.0 + (0.5 if fmod(floor(v * 4.0), 2.0) > 0.5 else 0.0), 1.0) - 0.5
					var cv := fmod(v * 4.0, 1.0) - 0.5
					if cu * cu + cv * cv < 0.03 or (absf(cu) < 0.03 and cv > -0.25 and cv < 0.1):
						c = ink
				2:  # damask: a motif of sines
					var m2 := sin(u * TAU * 2.0) * sin(v * TAU * 3.0) + 0.5 * sin(u * TAU * 4.0 + v * TAU * 2.0)
					if m2 > 0.55:
						c = ink
			var nz := _noise.get_noise_2d(x * 3.0 + i * 500.0, y * 3.0) * 0.08
			c = c * (1.0 + nz)
			img.set_pixel(x, y, c)
	if torn:
		for k in 6:
			var cx := _rng.randi_range(0, 255)
			var cy := _rng.randi_range(0, 255)
			var r := _rng.randi_range(12, 40)
			for y in range(maxi(cy - r, 0), mini(cy + r, 256)):
				for x in range(maxi(cx - r, 0), mini(cx + r, 256)):
					var d := Vector2(x - cx, y - cy).length() + _noise.get_noise_2d(x * 9.0, y * 9.0) * 12.0
					if d < r:
						img.set_pixel(x, y, Color(0.7, 0.68, 0.62) * (0.85 + _noise.get_noise_2d(x * 5.0, y * 5.0) * 0.2))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.4, 1.4, 1.4)
	m.roughness = 0.95
	return m


func _panelled(wood: Color, paper: Color) -> Material:
	var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var lower := y > 150
			var c := wood if lower else paper
			if lower and (x % 64 < 4 or y < 156 or y % 100 < 3):
				c = wood.darkened(0.3)
			c = c * (1.0 + _noise.get_noise_2d(x * 2.0, y * 8.0) * 0.12)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.0 / H, 1.0 / H, 1.0 / H)
	m.uv1_offset = Vector3(0, 0.0, 0)
	m.roughness = 0.7
	return m


func _tiles(c: Color, _half: bool) -> Material:
	var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var grout := x % 32 < 2 or y % 32 < 2
			var tc := c * (0.95 + 0.1 * fmod(floor(x / 32.0) * 0.37 + floor(y / 32.0) * 0.71, 1.0))
			img.set_pixel(x, y, Color(0.55, 0.53, 0.5) if grout else tc)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.6, 1.6, 1.6)
	m.roughness = 0.25
	return m


func _boards(c: Color) -> Material:
	var img := Image.create(256, 512, true, Image.FORMAT_RGB8)
	for x in 256:
		var board := x / 32
		var tone := 0.75 + 0.5 * fmod(board * 0.618 + 0.3, 1.0)
		var joint := (board * 131) % 512
		for y in 512:
			var g := _noise.get_noise_2d(x * 6.0, y * 0.4 + board * 300.0) * 0.18
			var col := c * (tone + g)
			if x % 32 < 1 or (y + joint) % 512 < 2:
				col = c * 0.35
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.9, 0.9, 0.45)
	m.roughness = 0.6
	return m


func _checker() -> Material:
	var img := Image.create(128, 128, true, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var dark := ((x / 32) + (y / 32)) % 2 == 0
			var c := Color(0.12, 0.11, 0.1) if dark else Color(0.75, 0.72, 0.65)
			img.set_pixel(x, y, c * (1.0 + _noise.get_noise_2d(x * 4.0, y * 4.0) * 0.1))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.7, 1.7, 1.7)
	m.roughness = 0.35
	return m


func _rug_tex(c: Color) -> ImageTexture:
	var img := Image.create(128, 96, false, Image.FORMAT_RGB8)
	for y in 96:
		for x in 128:
			var e := mini(mini(x, 127 - x), mini(y, 95 - y))
			var col := c
			if e < 8:
				col = c.darkened(0.4)
			elif e < 12:
				col = Color(0.75, 0.65, 0.4)
			elif (x + y) % 24 < 3 or (x - y + 96) % 24 < 3:
				col = c.lightened(0.15)
			img.set_pixel(x, y, col * (1.0 + _noise.get_noise_2d(x * 7.0, y * 7.0) * 0.15))
	return ImageTexture.create_from_image(img)


## A small dark oil painting: a sky over fields, or a dark portrait.
func _landscape(s: int) -> ImageTexture:
	var img := Image.create(64, 48, false, Image.FORMAT_RGB8)
	var portrait := s % 3 == 2
	var sky := _pick([Color(0.55, 0.6, 0.62), Color(0.7, 0.6, 0.4), Color(0.45, 0.5, 0.6)])
	var land := _pick([Color(0.2, 0.25, 0.12), Color(0.3, 0.22, 0.12), Color(0.15, 0.2, 0.18)])
	var hz := 20 + s % 10
	for y in 48:
		for x in 64:
			var c: Color
			if portrait:
				var d := Vector2((x - 32) / 14.0, (y - 20) / 18.0).length()
				c = Color(0.75, 0.6, 0.45) if d < 0.8 else (Color(0.1, 0.08, 0.06) if y > 30 else Color(0.18, 0.14, 0.1))
			else:
				var hl := hz + int(sin(x * 0.2 + s) * 3.0)
				c = sky.lerp(sky.darkened(0.3), y / 48.0) if y < hl else land * (0.8 + 0.3 * _noise.get_noise_2d(x * 20.0, y * 20.0 + s * 40.0))
			img.set_pixel(x, y, c * (1.0 + _noise.get_noise_2d(x * 30.0 + s * 9.0, y * 30.0) * 0.1))
	return ImageTexture.create_from_image(img)


# --- helpers -----------------------------------------------------------------

func _pick(a: Array) -> Color:
	return a[_rng.randi_range(0, a.size() - 1)]


func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _group(at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	_room.add_child(n)
	return n


func _box(at: Vector3, size: Vector3, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	b.mesh = bm
	b.material_override = m
	b.position = at
	(parent if parent != null else _room).add_child(b)
	return b


func _cyl(at: Vector3, r: float, h: float, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 16
	c.mesh = cm
	c.material_override = m
	c.position = at
	(parent if parent != null else _room).add_child(c)
	return c


## A plate stood up on a dresser's shelf.
func _cyl_flat(at: Vector3, r: float, m: Material, parent: Node3D) -> void:
	var c := _cyl(at, r, 0.015, m, parent)
	c.rotation.x = deg_to_rad(80.0)
