class_name ChuteHands
extends Node3D
## The player's own hands on the way down under his canopy: a fist round each
## steering toggle, the lines running up out of sight and the harness's risers
## either side of his head. Pushed left or right he hauls that toggle down, and
## he hauls both down at the last to land softly.
##
## Built at full size and drawn small and near, as CommanderHands is. View only.

signal opened  # the canopy has filled over him

## Where his fists are in the view's frame, and how the toggles hang (his right;
## the left is its mirror image). Then with that one hauled down.
const UP := [Vector3(0.265, 0.075, -0.43), Vector3(0.1, 0.0, 0.12)]
const HAULED := [Vector3(0.235, -0.13, -0.36), Vector3(0.25, 0.0, 0.2)]
## Where each line and each riser comes from, over him.
const LINE_FROM := Vector3(0.34, 0.75, -0.36)
const RISER := [Vector3(0.335, 0.7, -0.4), Vector3(0.405, 0.1, -0.43), Vector3(0.28, -0.5, -0.26)]
const FLARE := 5.5  # how high he is as he begins to haul both down (m)
const OPENS := 0.75  # how long after he's out his hands go up for the toggles (s)
const REACH := 0.45  # and how long that takes him (s)

## Once his boots are down he lets go: his hands open and drop, the toggles fly up
## out of them and the risers go slack and fall away behind him to each side (s).
const LETS_GO := 0.38
const GONE := 0.28  # when the last of that is out of the picture (s)

const FILLS := 0.95  # when the canopy fills, and takes his weight (s)

const GRIP_R := 0.0145  # (what the hold "bar" is fitted to)
const WEB := 0.044  # how wide the risers' webbing is (m)

static var _webbing: Dictionary[int, StandardMaterial3D] = {}

var dressed := false
var age := 0.0  # how long he's been out (s)
var _arms: Array[FirstPersonArms] = []
var _grips: Array[Node3D] = []
var _held: Array[Transform3D] = []  # where each was as he let go of it
var _let_go := -1.0  # and how long since (s)
var _cords: Array[MeshInstance3D] = []
var _risers: Node3D
var _pull := [0.0, 0.0]  # how far each is hauled down, right and left


static func make(team: int, look: SkinnedRifleman = null) -> ChuteHands:
	var h := ChuteHands.new()
	h.name = "ChuteHands"
	h._build(team, look)
	return h


func _build(team: int, look: SkinnedRifleman) -> void:
	scale = Vector3.ONE * CommanderHands.SCALE
	dressed = look != null
	var fist := FirstPersonArms.hold("bar")
	var web := _web(team)
	var sewn := web.duplicate() as StandardMaterial3D
	sewn.uv1_scale = Vector3(4.0, 3.0, 1.0)
	sewn.albedo_color = Color(0.8, 0.8, 0.8)
	sewn.normal_scale = 0.6
	var braid := web.duplicate() as StandardMaterial3D
	braid.uv1_scale = Vector3(0.5, 40.0, 1.0)
	braid.albedo_color = Color(1.9, 1.85, 1.7)
	_risers = Node3D.new()
	add_child(_risers)
	for side: float in [1.0, -1.0]:
		var over := Vector3(side, 1.0, 1.0)
		var grip := Node3D.new()
		add_child(grip)
		_grips.append(grip)
		# the toggle: webbing sewn round into a handle, the line knotted into the top of it
		Res.mi(grip, _handle(), sewn, Vector3.ZERO, Vector3.ZERO, false)
		var cord := Res.mi(self, _cord(), braid, Vector3.ZERO, Vector3.ZERO, false)
		_cords.append(cord)
		var arm := FirstPersonArms.make("tactical" if team == 0 else "work", side < 0.0, look)
		grip.add_child(arm)
		arm.take(fist if side > 0.0 else fist.mirrored())
		_arms.append(arm)
		# the risers, two to a side, a steel link where the lines gather into each
		for pair: float in [0.0, 1.0]:
			var off := Vector3(0.055 * pair, 0.0, 0.03 * pair)
			var strap := MeshInstance3D.new()
			strap.mesh = _strap((RISER[0] + off) * over, (RISER[1] + off) * over, (RISER[2] + off * 0.3) * over)
			strap.material_override = web
			_risers.add_child(strap)
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func dress(look: SkinnedRifleman) -> void:
	dressed = true
	for arm in _arms:
		arm.dress(look)


## This frame, `dt` on: `steer` how he's pushing (-1 left to 1 right), `back`
## how far he's holding it back, `height` how high he is over the ground (m).
func pose(dt: float, steer: float, back: float, height: float) -> void:
	if age < FILLS and age + dt >= FILLS:
		opened.emit()
	age += dt
	_let_go = -1.0
	var up := smoothstep(OPENS, OPENS + REACH, age)
	visible = up > 0.0
	if not visible:
		return
	var land := 1.0 - smoothstep(FLARE * 0.35, FLARE, height)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var wanted := maxf(maxf(clampf(steer * side, 0.0, 1.0) * 0.8, clampf(back, 0.0, 1.0) * 0.55), land)
		_pull[i] = lerpf(_pull[i], wanted, 1.0 - exp(-dt * 7.0))
		var much: float = _pull[i]
		# (the canopy tugs at them all the while)
		var tug := Vector3(sin(age * 2.1 + i * 1.9) * 0.004, sin(age * 3.3 + i * 2.3) * 0.006 + sin(age * 7.9 + i) * 0.0015, 0.0)
		var at := (UP[0] as Vector3).lerp(HAULED[0], much) + tug + Vector3(0.0, -0.4, 0.1) * (1.0 - up)
		var turn := (UP[1] as Vector3).lerp(HAULED[1], much)
		_grips[i].transform = Transform3D(Basis.from_euler(turn * Vector3(1.0, side, -side)), at * Vector3(side, 1.0, 1.0))
		_hang(i, LINE_FROM * Vector3(side, 1.0, 1.0))
	# the whole of it swings a little about him
	_risers.rotation = Vector3(sin(age * 1.2) * 0.012, 0.0, sin(age * 1.5) * 0.02 - (_pull[0] - _pull[1]) * 0.05)
	_risers.position.y = (1.0 - smoothstep(OPENS, OPENS + 0.25, age)) * 0.6


## The line of toggle `i`, down to it from `from`.
func _hang(i: int, from: Vector3) -> void:
	var to := _grips[i].transform * Vector3(0.0, 0.075, 0.0)
	var along := from - to
	_cords[i].transform = Transform3D(Basis(Quaternion(Vector3.UP, along.normalized())).scaled_local(Vector3(1.0, along.length(), 1.0)), (from + to) * 0.5)


## His boots are down: `dt` on from there. False once there's no more of it to see.
func let_go(dt: float) -> bool:
	if not visible and _let_go < 0.0 or _let_go >= GONE:
		visible = false
		return false
	if _let_go < 0.0:
		_let_go = 0.0
		_held = [_grips[0].transform, _grips[1].transform]
	_let_go += dt
	visible = true
	var u := clampf(_let_go / LETS_GO, 0.0, 1.0)
	var opened_to := smoothstep(0.0, 0.35, u)
	var falls := maxf(0.0, u - 0.12) / 0.88
	falls *= falls
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var fist := FirstPersonArms.hold("bar") if i == 0 else FirstPersonArms.hold("bar").mirrored()
		var flat := FirstPersonArms.hold("open").mirrored() if i == 0 else FirstPersonArms.hold("open")
		var flies := Vector3(0.02 * side, 1.3, -0.05) * falls
		_grips[i].transform = _held[i].translated(flies)
		_hang(i, LINE_FROM * Vector3(side, 1.0, 1.0) + flies)
		var arm := _arms[i]
		arm.transform = _grips[i].transform.affine_inverse() * (_held[i] * fist.at).translated(Vector3(0.05 * side * u, -0.6 * falls - 0.03 * opened_to, 0.05 * u))
		arm.bend(fist.toward(flat, opened_to * 0.85))
	for i in _risers.get_child_count():
		(_risers.get_child(i) as Node3D).position = Vector3((0.6 if i < 2 else -0.6) * falls, -0.15 * falls, 0.1 * falls)
	return true


static func _handle() -> Mesh:
	var m := CapsuleMesh.new()
	m.radius = GRIP_R
	m.height = 0.15
	m.radial_segments = 20
	m.rings = 6
	return m


## A metre of the steering line.
static func _cord() -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0016
	m.bottom_radius = 0.0016
	m.height = 1.0
	m.radial_segments = 8
	m.rings = 1
	return m


## A strap of webbing down through three points, its flat to his eyes.
static func _strap(a: Vector3, b: Vector3, c: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var along := 0.0
	var last := a
	for r in rows + 1:
		var t := float(r) / rows
		var p := a.lerp(b, t).lerp(b.lerp(c, t), t)
		var way := (b - a).lerp(c - b, t).normalized()
		var flat := way.cross(p.normalized()).normalized()
		var out := flat.cross(way).normalized()
		if out.dot(p) > 0.0:
			out = -out  # (its face to his eyes)
		along += p.distance_to(last)
		last = p
		# (both faces and a rounded edge to each side: a closed band)
		for k in 5:
			var ring: Array = [[-0.5, 0.35], [-0.46, 1.0], [0.46, 1.0], [0.5, 0.35], [0.5, -1.0]][k]
			st.set_normal((out * float(ring[1]) + flat * (float(ring[0]) * 2.0 if k in [0, 3, 4] else 0.0)).normalized())
			st.set_tangent(Plane(flat.x, flat.y, flat.z, 1.0))
			st.set_uv(Vector2(float(ring[0]) + 0.5, along / WEB))
			st.add_vertex(p + flat * WEB * float(ring[0]) + out * 0.0016 * float(ring[1]))
	for r in rows:
		for k in 4:
			var i := r * 5 + k
			for corner: int in [i, i + 1, i + 5, i + 1, i + 6, i + 5]:
				st.add_index(corner)
	return st.commit()


## Nylon webbing in the side's colour, woven in ribs across, a row of stitches
## down each edge.
static func _web(team: int) -> StandardMaterial3D:
	if _webbing.has(team):
		return _webbing[team]
	const N := 64
	var heights := Image.create_empty(N, N, false, Image.FORMAT_L8)
	var colours := Image.create_empty(N, N, false, Image.FORMAT_RGB8)
	var base := Color(0.33, 0.31, 0.22) if team == 0 else Color(0.2, 0.22, 0.15)
	for y in N:
		for x in N:
			# (a chevron weave: ribs slanting one way and then the other)
			var u := float(x) / N
			var slant := absf(fposmod(u * 4.0, 1.0) - 0.5) * 2.0
			var rib := 0.5 + 0.5 * sin((float(y) / N * 10.0 + slant * 1.5) * TAU)
			var edge := minf(u, 1.0 - u)
			var stitch := edge > 0.1 and edge < 0.14 and fposmod(float(y) / N * 8.0, 1.0) < 0.62
			var h := lerpf(0.35, 0.7, rib) * smoothstep(0.0, 0.05, edge)
			heights.set_pixel(x, y, Color.WHITE * (0.95 if stitch else h))
			var c := base * lerpf(0.88, 1.02, rib)
			colours.set_pixel(x, y, base.lightened(0.32) if stitch else c)
	var m := StandardMaterial3D.new()
	heights.bump_map_to_normal_map(3.0)
	heights.generate_mipmaps()
	colours.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(colours)
	m.normal_enabled = true
	m.normal_texture = ImageTexture.create_from_image(heights)
	m.roughness = 0.82
	m.metallic_specular = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_webbing[team] = m
	return m
