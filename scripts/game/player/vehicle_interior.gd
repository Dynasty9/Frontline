class_name VehicleInterior
extends Node3D
## The inside of a vehicle as the player in its seat sees it (PilotView's
## SEAT): the dashboard and window frames round him, dials that read what the
## vehicle is doing, and his own hands on the wheel, tiller or stick.
##
## There is one interior for each kind of cab rather than one a vehicle
## (`cab_of`). Each is a modelled front (assets/vehicles/cockpits), with the
## roof, doors, floor and back wall behind his shoulder built round it out of
## painted sheet, since he sees those only at a glance.
##
## Its frame is the player's own eye as he sits: -z is ahead, y up. The view
## puts it where his head is and turns it with the hull (`PilotView`), so the
## cab pitches and rolls round him while he looks where he likes.
##
## The dials are drawn by the vehicle's own instruments (`PilotHud.draw_panel`)
## on a small picture stood just in front of the blank panel of the model.

const PIECE := "res://assets/vehicles/cockpits/%s/%s"
const PANEL_EVERY := 1.0 / 20.0  # how often the dials are drawn afresh (s)
const PANEL_PX := 560  # how wide a panel's picture is
const SCREEN_PX := 400  # and a helicopter's screen's, half the size

## Each cab. seat: how far left of the hull's middle he sits (m). panels: the
## corners of its blank instrument panels (top left, top right, bottom right,
## bottom left). hold: the control in his hands ("wheel", "bar", "stick"), at
## its place, tipped `tip` radians away from him and `size` times its own.
## lift: how much higher the whole of it sits than it was modelled, so the
## dials are in the bottom of the view with his eyes on the road.
## sides: the modelled door or side wall (as wide as 1 m in its file, `size`
## times that here): the inner face of each wall across the cab (x), and the
## middle of it (y, z).
## walls: what closes it in behind the modelled front, [middle, size, paint
## (0 the cab's own, 1 trim)].
const CABS := {
	"truck": {"seat": 0.5, "lift": 0.05, "hold": "wheel", "at": Vector3(-0.13, -0.5, -0.4), "tip": 0.55, "size": 1.12,
		"paint": Color(0.36, 0.38, 0.25), "trim": Color(0.07, 0.07, 0.065),
		"panels": [[Vector3(-0.336, -0.245, -0.645), Vector3(0.086, -0.232, -0.652), Vector3(0.099, -0.522, -0.528), Vector3(-0.36, -0.516, -0.529)]],
		"sides": {"piece": "truck_door", "size": Vector3(1.6, 1.35, 1.1), "x": Vector2(-0.645, 1.685), "y": -0.75, "z": -0.18},
		"walls": [
			[Vector3(0.52, 0.57, 0.02), Vector3(2.36, 0.05, 1.3), 0], [Vector3(0.52, -1.3, -0.1), Vector3(2.3, 0.05, 1.6), 1],
			[Vector3(-0.69, -0.78, -0.25), Vector3(0.09, 1.0, 1.74), 0], [Vector3(1.73, -0.78, -0.25), Vector3(0.09, 1.0, 1.74), 0],
			[Vector3(-0.66, 0.15, 0.5), Vector3(0.08, 0.9, 0.2), 0], [Vector3(1.7, 0.15, 0.5), Vector3(0.08, 0.9, 0.2), 0],
			[Vector3(-0.66, 0.5, 0.0), Vector3(0.08, 0.12, 1.24), 0], [Vector3(1.7, 0.5, 0.0), Vector3(0.08, 0.12, 1.24), 0],
			[Vector3(-0.67, -0.27, -0.25), Vector3(0.05, 0.05, 1.7), 1], [Vector3(1.71, -0.27, -0.25), Vector3(0.05, 0.05, 1.7), 1],
			[Vector3(0.52, -0.75, 0.62), Vector3(2.36, 1.15, 0.06), 0], [Vector3(0.52, 0.42, 0.62), Vector3(2.36, 0.3, 0.06), 0],
			[Vector3(0.0, -0.55, 0.36), Vector3(0.5, 0.95, 0.12), 1], [Vector3(1.05, -0.55, 0.36), Vector3(0.5, 0.95, 0.12), 1],
			[Vector3(1.05, -0.98, 0.1), Vector3(0.52, 0.16, 0.5), 1], [Vector3(0.52, -0.95, 0.05), Vector3(0.4, 0.6, 0.9), 0],
			[Vector3(0.52, -0.85, -0.78), Vector3(2.3, 0.9, 0.05), 1]]},
	"car": {"seat": 0.36, "lift": 0.04, "hold": "wheel", "at": Vector3(0.0, -0.42, -0.47), "tip": 0.42, "size": 0.95,
		"paint": Color(0.3, 0.3, 0.285), "trim": Color(0.06, 0.06, 0.06),
		"panels": [[Vector3(-0.191, -0.197, -0.762), Vector3(0.191, -0.197, -0.762), Vector3(0.226, -0.308, -0.73), Vector3(-0.23, -0.308, -0.73)]],
		"sides": {"piece": "car_door", "size": Vector3(1.4, 1.15, 0.9), "x": Vector2(-0.45, 1.17), "y": -0.68, "z": -0.2},
		"walls": [
			[Vector3(0.36, 0.38, 0.1), Vector3(1.66, 0.05, 1.3), 0], [Vector3(0.36, -1.0, -0.3), Vector3(1.66, 0.05, 1.9), 1],
			[Vector3(-0.5, -0.66, -0.22), Vector3(0.1, 0.72, 1.84), 0], [Vector3(1.22, -0.66, -0.22), Vector3(0.1, 0.72, 1.84), 0],
			[Vector3(-0.45, 0.05, 0.42), Vector3(0.07, 0.72, 0.13), 0], [Vector3(1.17, 0.05, 0.42), Vector3(0.07, 0.72, 0.13), 0],
			[Vector3(-0.47, -0.29, -0.22), Vector3(0.06, 0.05, 1.8), 1], [Vector3(1.19, -0.29, -0.22), Vector3(0.06, 0.05, 1.8), 1],
			[Vector3(0.36, -0.62, 0.72), Vector3(1.66, 0.8, 0.06), 0], [Vector3(0.36, 0.3, 0.72), Vector3(1.66, 0.14, 0.06), 0],
			[Vector3(0.0, -0.5, 0.34), Vector3(0.48, 0.8, 0.14), 1], [Vector3(0.74, -0.5, 0.34), Vector3(0.48, 0.8, 0.14), 1],
			[Vector3(0.74, -0.8, 0.08), Vector3(0.5, 0.16, 0.5), 1], [Vector3(0.36, -0.82, -0.2), Vector3(0.22, 0.3, 1.1), 1],
			[Vector3(0.36, -0.75, -0.95), Vector3(1.5, 0.5, 0.06), 1]]},
	"tank": {"seat": 0.0, "lift": 0.04, "hold": "bar", "at": Vector3(0.0, -0.45, -0.27), "tip": 0.35, "size": 0.85,
		"paint": Color(0.36, 0.5, 0.4), "trim": Color(0.07, 0.07, 0.065),
		"panels": [[Vector3(-0.19, -0.31, -0.398), Vector3(0.188, -0.309, -0.397), Vector3(0.183, -0.577, -0.397), Vector3(-0.21, -0.577, -0.398)]],
		"sides": {"piece": "tank_side", "size": Vector3(1.36, 1.3, 1.0), "x": Vector2(-0.97, 0.97), "y": -0.26, "z": 0.05},
		"walls": [
			[Vector3(0.0, 0.42, -0.05), Vector3(2.04, 0.06, 1.6), 0], [Vector3(0.0, -0.95, 0.1), Vector3(2.0, 0.06, 1.4), 1],
			[Vector3(-1.0, -0.26, 0.1), Vector3(0.06, 1.4, 1.4), 0], [Vector3(1.0, -0.26, 0.1), Vector3(0.06, 1.4, 1.4), 0],
			[Vector3(0.0, -0.26, 0.72), Vector3(2.04, 1.4, 0.06), 0],
			[Vector3(0.0, -0.3, 0.4), Vector3(0.5, 0.9, 0.12), 1], [Vector3(0.0, -0.93, -0.55), Vector3(2.0, 0.06, 0.5), 1],
		]},
	"attack": {"seat": 0.0, "lift": 0.05, "hold": "stick", "at": Vector3(0.03, -0.52, -0.3), "tip": 0.0, "size": 1.0,
		"paint": Color(0.14, 0.14, 0.145), "trim": Color(0.07, 0.07, 0.07),
		"panels": [[Vector3(-0.281, -0.264, -0.524), Vector3(-0.079, -0.264, -0.524), Vector3(-0.077, -0.487, -0.471), Vector3(-0.273, -0.478, -0.473)],
			[Vector3(0.079, -0.264, -0.524), Vector3(0.282, -0.261, -0.525), Vector3(0.278, -0.481, -0.472), Vector3(0.081, -0.487, -0.471)]],
		"sides": {"piece": "heli_side", "size": Vector3(1.2, 1.1, 0.6), "x": Vector2(-0.49, 0.49), "y": -0.62, "z": 0.03},
		"walls": [
			[Vector3(-0.55, -0.62, -0.35), Vector3(0.12, 0.62, 2.0), 0], [Vector3(0.55, -0.62, -0.35), Vector3(0.12, 0.62, 2.0), 0],
			[Vector3(-0.52, -0.3, 0.05), Vector3(0.1, 0.05, 1.1), 1], [Vector3(0.52, -0.3, 0.05), Vector3(0.1, 0.05, 1.1), 1],
			[Vector3(0.0, -0.95, -0.4), Vector3(1.1, 0.05, 2.3), 1], [Vector3(0.0, -0.4, 0.48), Vector3(0.52, 1.1, 0.14), 1],
			[Vector3(0.0, -0.6, 0.62), Vector3(1.2, 0.7, 0.08), 0], [Vector3(0.0, 0.36, 0.3), Vector3(0.05, 0.05, 1.0), 0],
			[Vector3(-0.5, 0.05, 0.55), Vector3(0.05, 0.7, 0.06), 0], [Vector3(0.5, 0.05, 0.55), Vector3(0.05, 0.7, 0.06), 0],
			[Vector3(0.0, 0.38, 0.55), Vector3(1.04, 0.05, 0.06), 0]]},
	"lift": {"seat": 0.5, "lift": 0.03, "hold": "stick", "at": Vector3(0.0, -0.52, -0.36), "tip": 0.0, "size": 1.0,
		"paint": Color(0.2, 0.2, 0.2), "trim": Color(0.08, 0.08, 0.08),
		"panels": [[Vector3(-0.2, -0.201, -0.849), Vector3(0.078, -0.201, -0.849), Vector3(0.077, -0.448, -0.815), Vector3(-0.197, -0.448, -0.815)],
			[Vector3(0.155, -0.197, -0.848), Vector3(0.432, -0.197, -0.848), Vector3(0.433, -0.451, -0.815), Vector3(0.159, -0.451, -0.816)]],
		"sides": {"piece": "heli_side", "size": Vector3(1.6, 1.0, 0.8), "x": Vector2(-0.55, 1.55), "y": -0.74, "z": -0.1},
		"walls": [
			[Vector3(0.5, 0.5, 0.2), Vector3(2.1, 0.06, 1.2), 0], [Vector3(0.5, -1.08, -0.5), Vector3(2.1, 0.05, 2.6), 1],
			[Vector3(-0.6, -0.75, -0.3), Vector3(0.1, 0.66, 2.1), 0], [Vector3(1.6, -0.75, -0.3), Vector3(0.1, 0.66, 2.1), 0],
			[Vector3(-0.55, 0.05, 0.62), Vector3(0.08, 1.0, 0.16), 0], [Vector3(1.55, 0.05, 0.62), Vector3(0.08, 1.0, 0.16), 0],
			[Vector3(0.0, -0.45, 0.46), Vector3(0.54, 1.0, 0.14), 1], [Vector3(1.0, -0.45, 0.46), Vector3(0.54, 1.0, 0.14), 1],
			[Vector3(1.0, -0.86, 0.15), Vector3(0.54, 0.16, 0.55), 1]]},
	"boat": {"seat": 0.0, "lift": 0.12, "hold": "wheel", "at": Vector3(0.0, -0.58, -0.5), "tip": 0.35, "size": 0.95,
		"paint": Color(0.55, 0.6, 0.6), "trim": Color(0.06, 0.06, 0.06),
		"panels": [[Vector3(-0.222, -0.31, -0.685), Vector3(0.222, -0.31, -0.685), Vector3(0.219, -0.543, -0.583), Vector3(-0.223, -0.543, -0.583)]],
		"sides": {},
		"walls": []},
}

const WHEEL_TURN := 1.7  # how far round the wheel goes at full lock (rad)
const HAND_TURN := 0.75  # how far his hands go with it before they slide on the rim (rad)
const HOLD_AT := 0.65  # how far up the rim from its sides his hands hold it (rad): at ten and two, in sight as he looks ahead
const RIM := 0.2  # the wheel's rim from its middle (m)

static var _materials := {}

var cab := ""
var hud: PilotHud
var hold: Node3D  # the control he has hold of, on its pivot
var lever: Node3D  # the one at a helicopter pilot's left side (null in the other cabs)
var hands: Array[Node3D] = []  # right, left (empty in the browser, whose build has no gloves)
var screens: Array[SubViewport] = []
var _faces: Array[Control] = []
var _panel_wait := 0.0
var _steer := 0.0
var _push := 0.0
var _side := 0.0
var _elbows: Array[Vector3] = []  # where each forearm goes from the bar its fist is on
var _fists: Array[Transform3D] = []  # and where that hand is on it


## Which cab a vehicle's driver sits in: a key of CABS, or "" where he sits in
## the open or there's nobody aboard (and the view is as it was).
static func cab_of(v: Vehicle) -> String:
	if v.is_boat():
		return "boat" if v._hull_size().z < 12.0 else ""
	match v.base():
		"attack_heli":
			return "attack"
		"lift_heli":
			return "lift"
		"uav", "ugv":
			return ""
		"tank", "afv":
			return "tank"
	for open: String in OPEN:
		if v.vkind.begins_with(open):
			return ""
	if v.is_tracked():
		return "tank"
	if v.vdef.has("art") or v.base() in ["util", "supply"] or int(v.vdef.get("armor", 0)) >= 1:
		return "truck"
	return "car"


## Vehicles driven from an open seat, by the start of their names.
const OPEN: Array[String] = ["quadbike", "prowler", "qilin", "stomper"]


## The cab `v`'s driver sits in with his hands on the controls, its dials
## drawn by `hud`; null if he hasn't one. `look`: the character he wears on
## the field, for his sleeves.
static func make(v: Vehicle, instruments: PilotHud, look: SkinnedRifleman) -> VehicleInterior:
	var key := cab_of(v)
	if key == "" or not ResourceLoader.exists(PIECE % [key, "body.res"]):
		return null
	var it := VehicleInterior.new()
	it.name = "VehicleInterior"
	it.cab = key
	it.hud = instruments
	it._build(v.team, look)
	return it


## Starts reading a vehicle's cab off the disk, so that it's there by the time
## the player changes to the seat.
static func prepare(v: Vehicle) -> void:
	var key := cab_of(v)
	if key == "":
		return
	for piece: String in [key, String(CABS[key]["hold"]), String((CABS[key]["sides"] as Dictionary).get("piece", ""))]:
		for file: String in ["body.res", "color.jpg", "normal.jpg", "surface.jpg"]:
			if ResourceLoader.exists(PIECE % [piece, file]):
				ResourceLoader.load_threaded_request(PIECE % [piece, file])


func _build(team: int, look: SkinnedRifleman) -> void:
	var spec: Dictionary = CABS[cab]
	var shell := Node3D.new()
	shell.position.y = float(spec["lift"])
	add_child(shell)
	_piece(shell, cab)
	var sheet := [_sheet(spec["paint"]), _sheet(spec["trim"])]
	for wall: Array in spec["walls"]:
		Res.mi(shell, Res.box(wall[1]), sheet[int(wall[2])], wall[0])
	_sides(shell, spec["sides"])
	for corners: Array in spec["panels"]:
		_panel(shell, corners)
	hold = Node3D.new()
	hold.position = spec["at"]
	shell.add_child(hold)
	var control := _piece(hold, String(spec["hold"]))
	control.scale = Vector3.ONE * float(spec["size"])
	if spec["hold"] == "stick":
		lever = _collective(sheet[1])
		shell.add_child(lever)
	_arms(team, look)
	pose(0.0, 0.0, 0.0, 0.0)


const COLLECTIVE := Vector3(-0.36, -0.6, -0.16)  # where his fist is on the lever
const COLLECTIVE_LEAN := -0.95  # how far it's laid forward of upright (rad)
const COLLECTIVE_ELBOW := Vector3(-0.45, -0.38, 0.25)  # his arm comes down to it from the shoulder, clear of the door


## The lever at his left side that lifts her, y the way it runs, about where
## his fist is on it: the arm it turns on behind, a ribbed grip that's the
## throttle, and ahead of his hand the box of switches his thumb works.
static func _collective(paint: Material) -> Node3D:
	var it := Node3D.new()
	it.name = "Collective"
	Res.mi(it, Res.cyl(0.016, 0.02, 0.7, 12), paint, Vector3(0.0, -0.37, 0.0))
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.03, 0.03, 0.032)
	rubber.roughness = 0.75
	Res.mi(it, Res.cyl(0.0175, 0.0175, 0.13, 16), rubber, Vector3(0.0, 0.005, 0.0))
	# (the pleated boot it comes up through, down by his seat)
	for i in 5:
		var wide := 0.026 + i * 0.008
		Res.mi(it, Res.cyl(wide, wide + 0.01, 0.022, 20), rubber, Vector3(0.0, -0.34 - i * 0.02, 0.0))
	for i in 3:
		Res.mi(it, Res.cyl(0.021, 0.021, 0.004, 16), rubber, Vector3(0.0, 0.058 + i * 0.007, 0.0))
	Res.mi(it, Res.box(Vector3(0.056, 0.062, 0.046)), paint, Vector3(0.0, 0.108, 0.002))
	Res.mi(it, Res.box(Vector3(0.048, 0.006, 0.04)), rubber, Vector3(0.0, 0.142, 0.002))
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.55, 0.55, 0.56)
	metal.metallic = 0.9
	metal.roughness = 0.35
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.45, 0.03, 0.02)
	red.roughness = 0.5
	# (on the side that faces him: a hat under his thumb, two toggles and a guarded button)
	Res.mi(it, Res.cyl(0.007, 0.008, 0.01, 12), rubber, Vector3(0.012, 0.094, 0.029), Vector3(PI * 0.5, 0.0, 0.0))
	for x: float in [-0.015, 0.0]:
		Res.mi(it, Res.cyl(0.0018, 0.0026, 0.016, 8), metal, Vector3(x, 0.122, 0.031), Vector3(PI * 0.4, 0.0, 0.0))
	Res.mi(it, Res.cyl(0.006, 0.006, 0.007, 12), red, Vector3(0.016, 0.122, 0.027), Vector3(PI * 0.5, 0.0, 0.0))
	return it


## The doors (or side walls) either side of him, the right one the left one's
## mirror image.
func _sides(shell: Node3D, spec: Dictionary) -> void:
	if spec.is_empty() or not ResourceLoader.exists(PIECE % [spec["piece"], "body.res"]):
		return
	var size: Vector3 = spec["size"]
	var across: Vector2 = spec["x"]
	for left: bool in [true, false]:
		var door := _piece(shell, String(spec["piece"]))
		var deep := door.mesh.get_aabb().size.z * size.z * 0.5
		# (its face, +z in its own frame, turned in to him; the front of it ahead)
		door.basis = Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(size)
		if not left:
			door.basis = Basis.from_scale(Vector3(-1.0, 1.0, 1.0)) * door.basis
		door.position = Vector3(across.x + deep if left else across.y - deep, float(spec["y"]), float(spec["z"]))


## A modelled piece of the cab, in its own pictures.
func _piece(parent: Node3D, key: String) -> MeshInstance3D:
	if not _materials.has(key):
		var m := ORMMaterial3D.new()
		m.albedo_texture = load(PIECE % [key, "color.jpg"])
		m.orm_texture = load(PIECE % [key, "surface.jpg"])
		m.normal_enabled = true
		m.normal_texture = load(PIECE % [key, "normal.jpg"])
		m.ao_light_affect = 0.6
		_materials[key] = m
	var mi := MeshInstance3D.new()
	mi.name = key.capitalize()
	mi.mesh = load(PIECE % [key, "body.res"])
	mi.material_override = _materials[key]
	parent.add_child(mi)
	return mi


## Painted sheet for the walls: the vehicles' own worn coating.
static func _sheet(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.normal_enabled = true
		m.normal_texture = load("res://assets/vehicles/surfaces/coating_normal.png")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.0
		m.roughness = 0.75
		m.metallic_specular = 0.3
		_materials[key] = m
	return _materials[key]


## A picture of the vehicle's instruments on the blank panel with these
## `corners`, a touch in front of it.
func _panel(shell: Node3D, corners: Array) -> void:
	var tl: Vector3 = corners[0]
	var top_right: Vector3 = corners[1]
	var br: Vector3 = corners[2]
	var bl: Vector3 = corners[3]
	var out := (br - tl).cross(top_right - bl).normalized()
	if out.z < 0.0:
		out = -out
	var middle := (tl + top_right + br + bl) * 0.25
	var wide := tl.distance_to(top_right)
	var tall := (tl + top_right).distance_to(bl + br) * 0.5
	var vp := SubViewport.new()
	vp.disable_3d = true
	var px := SCREEN_PX if wide < 0.3 else PANEL_PX
	vp.size = Vector2i(px, int(px * tall / wide))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var face := Control.new()
	face.size = Vector2(vp.size)
	face.draw.connect(_draw_face.bind(screens.size()))
	vp.add_child(face)
	screens.append(vp)
	_faces.append(face)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(out)
	var at: Array[Vector3] = [tl, top_right, br, bl]
	var uv: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.add_vertex(middle + (at[i] - middle) * 0.97 + out * 0.006)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.02, 0.022)
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	m.emission_texture = vp.get_texture()
	m.emission_energy_multiplier = 1.0
	var mi := MeshInstance3D.new()
	mi.name = "Panel%d" % screens.size()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.add_child(mi)


func _draw_face(i: int) -> void:
	if is_instance_valid(hud) and is_instance_valid(hud.v):
		hud.draw_panel(_faces[i], _faces[i].size, i)


func _arms(team: int, look: SkinnedRifleman) -> void:
	if not FirstPersonArms.has():
		return
	var fist := FirstPersonArms.hold("bar")
	# (a helicopter's stick isn't round: his right hand has the one way of holding it)
	var right := FirstPersonArms.hold("stick") if String(CABS[cab]["hold"]) == "stick" else fist
	for one: FirstPersonArms.Hold in [right, fist.mirrored()]:
		var arm := FirstPersonArms.make("tactical" if team == 0 else "work", one != right, look)
		arm.take(one)
		NearLight.take(arm)
		add_child(arm)
		hands.append(arm)
		_fists.append(one.at)
		# the way his forearm leaves the grip
		_elbows.append(one.at * (Basis(one.bones[0]) * Vector3(0.0, 0.0, 0.3)))


## The controls and his hands where these put them (each -1 to 1): the wheel
## or tiller round and the stick over with `steer`, the stick forward with
## `push` and sideways with `slide`; `lift` the lever at his side.
func pose(steer: float, push: float, slide: float, lift: float) -> void:
	var spec: Dictionary = CABS[cab]
	var tip := Basis(Vector3.RIGHT, -float(spec["tip"]))
	var up := Vector3(0.0, float(spec["lift"]), 0.0)
	var grips: Array[Transform3D] = []  # the middle of each fist, y the way the grip runs
	match String(spec["hold"]):
		"wheel":
			hold.basis = tip * Basis(Vector3.BACK, -steer * WHEEL_TURN)
			var held := tip * Basis(Vector3.BACK, -clampf(steer * WHEEL_TURN, -HAND_TURN, HAND_TURN))
			for side: float in [1.0, -1.0]:
				var a := HOLD_AT * side
				var out := Vector3(cos(a) * side, sin(a) * side, 0.0) * RIM * float(spec["size"])
				grips.append(Transform3D(held * Basis(Vector3.BACK, a), hold.position + up + held * out))
		"bar":
			hold.basis = tip * Basis(Vector3.BACK, -steer * 0.45)
			for side: float in [1.0, -1.0]:
				grips.append(Transform3D(hold.basis * Basis(Vector3.BACK, side * PI * 0.5), hold.position + up + hold.basis * Vector3(side * 0.235 * float(spec["size"]), 0.0, 0.0)))
		"stick":
			hold.basis = Basis.from_euler(Vector3(-push * 0.16, 0.0, -(slide + steer) * 0.16))
			grips.append(Transform3D(hold.basis, hold.position + up + hold.basis * Vector3(0.0, -0.02, 0.0)))
			var head := COLLECTIVE + Vector3(0.0, lift * 0.05, 0.0)
			lever.transform = Transform3D(Basis(Vector3.RIGHT, COLLECTIVE_LEAN), head)
			grips.append(Transform3D(lever.basis, head + up))
	for i in hands.size():
		var side := 1.0 if i == 0 else -1.0
		if i == 0 and String(spec["hold"]) == "stick":
			hands[i].transform = grips[i] * _fists[i]
			continue
		var elbow := Vector3(side * 0.42, -0.62, 0.12) if lever == null else COLLECTIVE_ELBOW
		hands[i].transform = _arm_at(grips[i], elbow, _elbows[i]) * _fists[i]


## Where the bar a fist is closed on goes to lie along a grip, turned round it so
## that the forearm runs back toward `elbow`; `sleeve` is the end of the forearm
## from the middle of the bar.
static func _arm_at(grip: Transform3D, elbow: Vector3, sleeve: Vector3) -> Transform3D:
	var from := _frame(Vector3.UP, sleeve)
	var to := _frame(grip.basis.y, elbow - grip.origin)
	return Transform3D(to * from.transposed(), grip.origin)


## Axes with y along `run` and z leaning as near `lean` as that allows.
static func _frame(run: Vector3, lean: Vector3) -> Basis:
	var y := run.normalized()
	var x := y.cross(lean).normalized()
	return Basis(x, y, x.cross(y))


## His hands and the dials, this frame.
func tick(dt: float, controls: PilotInput) -> void:
	var ease_in := 1.0 - exp(-dt * 7.0)
	_steer = lerpf(_steer, controls.steer, ease_in)
	_push = lerpf(_push, controls.throttle, ease_in)
	_side = lerpf(_side, controls.strafe, ease_in)
	pose(_steer, _push, _side, controls.lift)
	_panel_wait -= dt
	if _panel_wait > 0.0:
		return
	_panel_wait = PANEL_EVERY
	for i in screens.size():
		_faces[i].queue_redraw()
		screens[i].render_target_update_mode = SubViewport.UPDATE_ONCE
