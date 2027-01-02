class_name BarracksRoom
extends Node3D
## The hut a player's soldier kits out in (`BarracksScreen` shows it): boards
## and a stove, bunks down one side, lockers down the other, and in the light
## of one lamp a bench with his rifle on it, he himself standing by. It's a
## world of its own, small and always the same, and nothing in it is the
## battle's.
##
## The rifle is the one he'll have in his hands (ViewmodelRifle), with
## everything on it that he's picked; `show_rifle` and `show_man` put them out
## again when he picks something else.

const OUTSIDE := "res://assets/sky/kloofendal_partly_cloudy_2k.hdr"
const LONG := 9.0  # the room, along z
const WIDE := 5.6
const HIGH := 2.7
const BENCH := Vector3(0.0, 0.94, 0.0)  # the middle of the bench's top
const RIFLE := Vector3(0.0, 1.215, 0.02)  # where the rifle rests, its middle
const MAN := Vector3(1.32, 0.0, -1.55)
## Where its two rests hold each weapon, and how low the metal is there: under
## the barrel ahead of anything hung on it, and under its stock behind the grip.
const RESTS := {
	"rifle": [[0.545, 0.1278], [-0.08, 0.1062]],
	"ak": [[0.545, 0.0649], [-0.12, 0.0284]],
	"shotgun": [[0.545, 0.0305], [-0.12, 0.0033]],
	"m110": [[0.45, 0.1075], [-0.08, 0.1038]],
	"svd": [[0.545, 0.075], [-0.12, -0.0611]],
}
## And how low the stocks he can put on it are there, instead of the one it came with.
const STOCKS := {"rifle": {"stock_heavy": 0.1038, "stock_light": 0.1106}, "ak": {"stock_heavy": 0.0298, "stock_light": 0.027}}
## The part of each slot the camera comes to: where on the rifle (forward -z
## of the grip), how far off, and how far round to the front of it (rad).
const LOOKS := {
	"": [Vector3(0.0, 0.09, -0.2), 1.02, 0.0],
	"weapon": [Vector3(0.0, 0.09, -0.2), 1.02, 0.0],
	"sight": [Vector3(0.0, 0.17, -0.12), 0.84, 0.36],
	"muzzle": [Vector3(0.0, 0.11, -0.60), 0.76, -0.42],
	"grip": [Vector3(0.0, 0.05, -0.33), 0.84, -0.2],
	"magazine": [Vector3(0.0, 0.03, -0.16), 0.92, 0.12],
	"rail": [Vector3(0.0, 0.11, -0.42), 0.76, -0.5],
	"stock": [Vector3(0.0, 0.08, 0.13), 0.78, 0.34],
}
## What of the room each light falls on: he and his rifle are lit apart from
## it, he so his face is seen and the rifle no brighter than it is in the field.
const ROOM := 1
const ARMS := 2
const HIM := 4
## How he stands: the end of a captured stretch, his arms down and his weight
## on one leg. Which part of it (s), and how much of it he drifts through.
const STANCE := "mixamo_activities__Arm_Stretching"
const STANCE_AT := 6.0
const STANCE_DRIFT := 0.12

var world: World  # the battle he's going to (his character is lent its clips by it)
var team := 0
var rifle: Node3D
var _rests: Node3D
var man: SoldierModel
var camera: Camera3D
var _look := ""
var _at := Transform3D.IDENTITY
var _focus := 1.0
var _clock := 0.0
var _armour := ""
var _points: Dictionary[String, Vector3] = {}  # the middle of what's in each slot, on the rifle
var _lamp: SpotLight3D
static var _mats: Dictionary[String, StandardMaterial3D] = {}


func _ready() -> void:
	_air()
	_shell()
	_bench()
	for i in 3:
		_bunk(Vector3(-WIDE * 0.5 + 0.55, 0.0, -3.4 + i * 2.15))
	for i in 5:
		_locker(Vector3(WIDE * 0.5 - 0.27, 0.0, -3.9 + i * 0.46), i)
	_shelf(Vector3(0.35, 0.0, -LONG * 0.5 + 0.24))
	_stove(Vector3(-0.95, 0.0, -LONG * 0.5 + 0.55))
	_lights()
	camera = Camera3D.new()
	camera.near = 0.03
	camera.far = 40.0
	camera.fov = 34.0
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = true
	lens.dof_blur_far_transition = 1.6
	lens.dof_blur_amount = 0.07
	camera.attributes = lens
	add_child(camera)
	_at = _aim_for("")
	camera.transform = _at


func _process(dt: float) -> void:
	_clock += dt
	var want := _aim_for(_look)
	var k := 1.0 - exp(-minf(dt, 0.1) * 5.5)
	_at = Transform3D(_at.basis.slerp(want.basis, k).orthonormalized(), _at.origin.lerp(want.origin, k))
	# (a man leaning over a bench is never quite still)
	var sway := Vector3(sin(_clock * 0.6) * 0.004, sin(_clock * 0.83) * 0.003, 0.0)
	camera.transform = _at.translated_local(sway)
	var far := camera.position.distance_to(MAN + Vector3.UP * 1.4 if _look == "man" else RIFLE)
	_focus = lerpf(_focus, far, k)
	(camera.attributes as CameraAttributesPractical).dof_blur_far_distance = _focus + (0.7 if _look == "man" else 0.3)
	if man != null:
		_stand_easy(dt)


## Him standing by with nothing in his hands (his rifle is on the bench), his
## face to whoever's looking.
func _stand_easy(dt: float) -> void:
	var it := man.skinned
	if it == null or it.native_clips == null or not it.native_clips.has_animation(STANCE):
		man.pose(dt, Soldier.Life.ALIVE, Soldier.Post.STAND, Soldier.Act.IDLE_LOOK, 0.0, false, false)
		return
	it._activity_clock = STANCE_AT + sin(_clock * 0.5) * STANCE_DRIFT - dt
	it.pose_activity(dt, STANCE)
	it.weapon.hide()
	# (his neck takes some of the turn and his head the rest, never further
	# round than a man looks)
	var to := camera.global_position + Vector3(sin(_clock * 0.37) * 0.10, sin(_clock * 0.29) * 0.03, 0.0)
	for turn: Array in [["Neck", 0.4], ["Head", 1.0]]:
		var head := it.joint("Head")
		var face := head.basis.z.normalized()
		var want := (to - head.origin).normalized()
		var about := face.cross(want)
		if about.length() < 0.001:
			return
		var by := minf(face.angle_to(want) * float(turn[1]), 0.6)
		var j := it.joint(turn[0])
		it.set_world(int(it.bones[turn[0]]), Transform3D(Basis(about.normalized(), by) * j.basis, j.origin))


## Turns the camera to `slot` of Loadout.SLOTS ("": the whole rifle).
func look_at_slot(slot: String) -> void:
	_look = "man" if Loadout.GEAR.has(slot) else slot


func _aim_for(slot: String) -> Transform3D:
	var to: Vector3
	var from: Vector3
	if slot == "man":
		# (from past the bench, so his rifle isn't across the picture)
		to = MAN + Vector3(0.02, 1.24, 0.0)
		from = to + Vector3(-0.62, 0.20, 2.05)
	else:
		var look: Array = LOOKS.get(slot, LOOKS[""])
		to = to_local_rifle(look[0])
		var turned: float = look[2]
		var off := Vector3(sin(turned) * 0.9, 0.26, cos(turned)).normalized() * float(look[1])
		from = to + off
	return Transform3D(Basis.IDENTITY, from).looking_at(to, Vector3.UP)


## A place on the rifle (as it's held: forward -z) in the room: it lies along
## the bench with its left side to whoever stands at it.
static func to_local_rifle(p: Vector3) -> Vector3:
	return _rifle_at() * p


static func _rifle_at() -> Transform3D:
	# (muzzle to the left; its middle, a hand ahead of the grip, over the middle of the bench)
	var turn := Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, 0.05)
	return Transform3D(turn, RIFLE - turn * Vector3(0.0, 0.05, -0.18))


## Where `slot` is on the picture (in the camera's pixels), for the line drawn to it.
func point_of(slot: String) -> Vector2:
	var p := MAN + Vector3(-0.06, 1.34 if slot == "armour" else 1.06, 0.14) if Loadout.GEAR.has(slot) else to_local_rifle(_points.get(slot, (LOOKS[slot] as Array)[0]))
	return camera.unproject_position(p)


## His rifle on the bench as `kit` makes it.
func show_rifle(side: int, kit: PackedInt32Array) -> void:
	team = side
	if rifle != null:
		rifle.queue_free()
	rifle = Node3D.new()
	rifle.transform = _rifle_at()
	add_child(rifle)
	var key := Loadout.rifle_of(side)
	var held := Loadout.carried(key, kit)
	_stand(held, Loadout.pick_id(key, kit, "stock"))
	var name_of := ViewmodelRifle.of(held)
	if not ViewmodelRifle.has(name_of):
		# (the browser's build leaves the close-up rifles out: the one he carries on the field)
		var steel := Color(0.12, 0.125, 0.13)
		if key == "ak":
			SoldierModel.akm(rifle, steel, Color(0.36, 0.17, 0.07))
		else:
			SoldierModel.m4(rifle, steel, Color(0.40, 0.33, 0.23), false)
		return
	var parts := ViewmodelRifle.add(rifle, name_of, Loadout.pick_id(key, kit, "magazine"))
	_points.clear()
	if held == "shotgun":
		_show_shells(parts, Loadout.pick_id(key, kit, "magazine") == "slug")
	_points["muzzle"] = ViewmodelRifle.muzzle_of(held) + Vector3(0.0, 0.0, 0.022)
	if parts.has("magazine"):
		_points["magazine"] = (parts.magazine as MeshInstance3D).get_aabb().get_center()
	for fitting: Array in ViewmodelRifle.fittings(key, kit):
		var hung := ViewmodelRifle.fit(rifle, name_of, fitting[1])
		if hung != null:
			_points[fitting[0]] = hung.get_aabb().get_center()
	var through: Dictionary = ViewmodelRifle.sights(held)[Loadout.pick_id(key, kit, "sight")]
	# (where he looks through it, not the middle of it: a side mount reaches down
	# the receiver, and iron sights are a forearm apart)
	var along: float = (_points.sight as Vector3).z if through.has("optic") and _points.has("sight") else float(through.at)
	_points["sight"] = Vector3(0.0, float(through.eye) - 0.004, along)
	if through.has("glass"):
		ViewmodelRifle.glass(rifle, Vector3(0.0, through.eye, through.at), (through.glass as Vector2) * 2.04, through.get("round", false))
	_lit_as(rifle, ARMS)


## The shotgun's shells stand in a row on the bench before it, of the kind he's
## taking.
func _show_shells(parts: Dictionary[String, Node3D], slugs: bool) -> void:
	var one := parts["slug" if slugs else "shell"] as MeshInstance3D
	(parts["shell" if slugs else "slug"] as MeshInstance3D).hide()
	_points["grip"] = (parts.pump as MeshInstance3D).get_aabb().get_center()
	# (on its brass, the floor of it at the bench's top)
	var stand := rifle.global_transform.affine_inverse() * global_transform if rifle.is_inside_tree() else rifle.transform.affine_inverse()
	for i in 8:
		var shell := one if i == 0 else one.duplicate() as MeshInstance3D
		if i > 0:
			rifle.add_child(shell)
		var at := Vector3(RIFLE.x + 0.02 + i * 0.028 + 0.004 * sin(i * 7.0), BENCH.y + 0.0395, RIFLE.z + 0.03 + 0.006 * cos(i * 5.0))
		if i == 3:
			_points["magazine"] = stand * at
		shell.transform = stand * Transform3D(Basis(Vector3.UP, i * 1.9) * Basis(Vector3.RIGHT, PI * 0.5), at)


## `on` and all that's in it, lit as `what` (ROOM, ARMS or HIM).
static func _lit_as(on: Node, what: int) -> void:
	for it: Node in on.find_children("*", "VisualInstance3D", true, false):
		(it as VisualInstance3D).layers = what


## The two forked rests on the bench that hold up the weapon `held`, with `stock` on it.
func _stand(held: String, stock: String) -> void:
	if _rests != null:
		_rests.queue_free()
	_rests = Node3D.new()
	add_child(_rests)
	var steel := _made_of("", Color(0.16, 0.17, 0.17), 1.0, 0.7, 0.5)
	var felt := _made_of("tent_canvas", Color(0.36, 0.12, 0.09), 0.2)
	for rest: Array in RESTS[held]:
		var low: float = rest[1]
		if float(rest[0]) < 0.0:
			low = (STOCKS.get(held, {}) as Dictionary).get(stock, low)
		var at := to_local_rifle(Vector3(0.0, low, -float(rest[0])))
		var foot := Vector3(at.x, BENCH.y + 0.006, at.z)
		_box(Vector3(0.07, 0.014, 0.15), steel, foot + Vector3.UP * 0.007, Vector3.ZERO, _rests, 0.003)
		_tube(foot, Vector3(at.x, at.y - 0.016, at.z), 0.007, steel, _rests)
		_box(Vector3(0.022, 0.010, 0.058), steel, at - Vector3.UP * 0.011, Vector3.ZERO, _rests, 0.002)
		_box(Vector3(0.024, 0.006, 0.050), felt, at - Vector3.UP * 0.003, Vector3.ZERO, _rests, 0.001)
		for z: float in [-0.027, 0.027]:
			_box(Vector3(0.022, 0.034, 0.005), steel, at + Vector3(0.0, 0.004, z), Vector3.ZERO, _rests, 0.0015)


## Him, in the armour he's picked.
func show_man(side: int, kit: PackedInt32Array) -> void:
	var armour := Loadout.pick_id(Loadout.rifle_of(side), kit, "armour") + str(side)
	if armour == _armour:
		return
	_armour = armour
	if man != null:
		man.queue_free()
	man = SoldierModel.new()
	man.armour = armour.trim_suffix(str(side))
	man.host_world = world
	man.position = MAN
	man.rotation.y = PI - 0.12  # (facing whoever's looking, a little toward the bench)
	add_child(man)  # (first: he only wears the animated character in a world)
	man.build("commander" if side == 0 else "r_commander", side, 7)
	_lit_as(man, HIM)
	for i in 6:
		_stand_easy(0.3)


# --- the room -----------------------------------------------------------------

func _air() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.011, 0.012)
	var sky := PanoramaSkyMaterial.new()
	sky.panorama = load(OUTSIDE)
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.5
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 2.2
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.04
	env.background_energy_multiplier = 0.35
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## A surface photographed for the town, on a thing of any size.
static func _made_of(tile: String, tint := Color.WHITE, each := 1.0, metal := 0.0, rough := 1.0) -> StandardMaterial3D:
	var key := "%s %s %s %s %s" % [tile, tint.to_html(), each, metal, rough]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough
	if tile != "":
		m.albedo_texture = load("res://assets/town/%s_color.jpg" % tile)
		var surface: Texture2D = load("res://assets/town/%s_surface.png" % tile)
		m.normal_enabled = true
		m.normal_texture = surface
		m.ao_enabled = true
		m.ao_texture = surface
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.roughness_texture = surface
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / each
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[key] = m
	return m


func _box(size: Vector3, m: Material, at: Vector3, turn := Vector3.ZERO, on: Node3D = self, edge := 0.006) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BevelMesh.make(size, minf(edge, minf(size.x, minf(size.y, size.z)) * 0.3)) if edge > 0.0 else Res.box(size)
	mi.material_override = m
	mi.position = at
	mi.rotation = turn
	on.add_child(mi)
	return mi


func _tube(a: Vector3, b: Vector3, r: float, m: Material, on: Node3D = self) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Res.cyl(r, r, a.distance_to(b), 14)
	mi.material_override = m
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	on.add_child(mi)


func _shell() -> void:
	var boards := _made_of("painted_timber", Color(0.40, 0.29, 0.19), 0.9, 0.0, 0.8)
	var wall := _made_of("painted_timber", Color(0.52, 0.56, 0.46), 1.3)
	var beam := _made_of("painted_timber", Color(0.30, 0.22, 0.15), 0.7)
	_box(Vector3(WIDE, 0.1, LONG + 2.0), boards, Vector3(0, -0.05, 1.0), Vector3.ZERO, self, 0.0)
	_box(Vector3(WIDE, 0.1, LONG + 2.0), _made_of("corrugated_sheet", Color(0.5, 0.52, 0.5), 1.4, 0.3, 0.8), Vector3(0, HIGH + 0.25, 1.0), Vector3.ZERO, self, 0.0)
	_box(Vector3(0.1, HIGH + 0.3, LONG + 2.0), wall, Vector3(WIDE * 0.5 + 0.05, HIGH * 0.5, 1.0), Vector3.ZERO, self, 0.0)
	_box(Vector3(WIDE, HIGH + 0.3, 0.1), wall, Vector3(0, HIGH * 0.5, LONG * 0.5 + 2.0), Vector3.ZERO, self, 0.0)
	# the end wall with its window, the left wall with two
	_wall_with_window(Vector3(0, 0, -LONG * 0.5 - 0.05), 0.0, WIDE, [1.45], wall)
	_wall_with_window(Vector3(-WIDE * 0.5 - 0.05, 0, 0.0), PI * 0.5, LONG, [-0.9, 1.75], wall)
	# (the wall's battens and the roof's beams)
	for i in 5:
		_box(Vector3(WIDE, 0.16, 0.1), beam, Vector3(0, HIGH + 0.05, -LONG * 0.5 + 0.8 + i * 1.8))
	for i in 4:
		_box(Vector3(0.05, HIGH, 0.09), beam, Vector3(WIDE * 0.5 - 0.02, HIGH * 0.5, -3.9 + i * 2.6))
	for y: float in [0.06, 1.05]:
		_box(Vector3(0.03, 0.09, LONG), beam, Vector3(WIDE * 0.5 - 0.015, y, 0))
		_box(Vector3(WIDE, 0.09, 0.03), beam, Vector3(0, y, -LONG * 0.5 + 0.015))


## A wall `long` across, with a window at each of `at` along it.
func _wall_with_window(mid: Vector3, turn: float, long: float, at: Array, m: Material) -> void:
	var wall := Node3D.new()
	wall.position = mid
	wall.rotation.y = turn
	add_child(wall)
	var frame := _made_of("painted_timber", Color(0.62, 0.60, 0.52), 0.8)
	var from := -long * 0.5
	for x: float in at:
		_box(Vector3(x - 0.55 - from, HIGH + 0.3, 0.1), m, Vector3((from + x - 0.55) * 0.5, HIGH * 0.5, 0), Vector3.ZERO, wall, 0.0)
		_box(Vector3(1.1, 1.05, 0.1), m, Vector3(x, 0.375, 0), Vector3.ZERO, wall, 0.0)
		_box(Vector3(1.1, 0.7, 0.1), m, Vector3(x, 2.4, 0), Vector3.ZERO, wall, 0.0)
		# (the day outside: a strip of the sky's own photograph, trees and all,
		# a different one behind each window)
		var day := StandardMaterial3D.new()
		day.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		day.albedo_texture = load(OUTSIDE)
		day.albedo_color = Color(0.62, 0.66, 0.70)
		day.uv1_scale = Vector3(0.13, 0.24, 1.0)
		day.uv1_offset = Vector3(0.36 + x * 0.11, 0.31, 0.0)
		var pane := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, 1.15)
		pane.mesh = quad
		pane.material_override = day
		pane.position = Vector3(x, 1.475, -0.04)
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.add_child(pane)
		for bar: Array in [[Vector3(1.18, 0.07, 0.13), Vector3(x, 0.9, 0.01)], [Vector3(1.18, 0.07, 0.13), Vector3(x, 2.05, 0.01)], [Vector3(0.07, 1.2, 0.13), Vector3(x - 0.555, 1.475, 0.01)],
				[Vector3(0.07, 1.2, 0.13), Vector3(x + 0.555, 1.475, 0.01)], [Vector3(0.035, 1.12, 0.05), Vector3(x, 1.475, 0.0)], [Vector3(1.08, 0.035, 0.05), Vector3(x, 1.5, 0.0)]]:
			_box(bar[0], frame, bar[1], Vector3.ZERO, wall)
		from = x + 0.55
	_box(Vector3(long * 0.5 - from, HIGH + 0.3, 0.1), m, Vector3((long * 0.5 + from) * 0.5, HIGH * 0.5, 0), Vector3.ZERO, wall, 0.0)


func _bench() -> void:
	var plank := _made_of("painted_timber", Color(0.46, 0.33, 0.21), 0.6, 0.0, 0.75)
	var steel := _made_of("", Color(0.16, 0.17, 0.17), 1.0, 0.7, 0.5)
	for i in 4:
		_box(Vector3(2.3, 0.05, 0.176), plank, BENCH + Vector3(0, -0.025, -0.27 + i * 0.18), Vector3.ZERO, self, 0.004)
	for x: float in [-1.05, 1.05]:
		for z: float in [-0.28, 0.28]:
			_box(Vector3(0.08, 0.86, 0.08), plank, BENCH + Vector3(x, -0.48, z))
		_box(Vector3(0.06, 0.1, 0.6), plank, BENCH + Vector3(x, -0.12, 0))
	_box(Vector3(2.1, 0.12, 0.04), plank, BENCH + Vector3(0, -0.12, 0.3))
	# the mat he works on
	var mat := _made_of("tent_canvas", Color(0.42, 0.46, 0.38), 0.35)
	_box(Vector3(1.24, 0.006, 0.42), mat, BENCH + Vector3(0.0, 0.003, 0.04), Vector3.ZERO, self, 0.002)
	# rounds stood on end, a box of them, a rag, a tin of oil, a driver
	var brass := ViewmodelCarbine.brass()
	var case := ViewmodelCarbine.case(ViewmodelCarbine.CASE_556)
	for i in 9:
		var mi := MeshInstance3D.new()
		mi.mesh = case
		mi.material_override = brass
		mi.position = BENCH + Vector3(0.50 + (i % 3) * 0.018 + (i / 3) * 0.004, 0.028, 0.16 + (i / 3) * 0.019)
		add_child(mi)
	_carton(BENCH + Vector3(0.72, 0.0, 0.02), 0.3)
	_carton(BENCH + Vector3(0.71, 0.062, 0.015), 0.14)
	_tube(BENCH + Vector3(-0.70, 0.0, -0.10), BENCH + Vector3(-0.70, 0.13, -0.10), 0.034, _made_of("", Color(0.12, 0.20, 0.13), 1.0, 0.4, 0.4))
	_tube(BENCH + Vector3(-0.70, 0.13, -0.10), BENCH + Vector3(-0.70, 0.17, -0.10), 0.009, steel)
	_tube(BENCH + Vector3(-0.60, 0.014, 0.19), BENCH + Vector3(-0.50, 0.014, 0.22), 0.012, _made_of("", Color(0.45, 0.08, 0.05), 1.0, 0.0, 0.4))
	_tube(BENCH + Vector3(-0.50, 0.014, 0.22), BENCH + Vector3(-0.39, 0.014, 0.253), 0.0032, _made_of("", Color(0.6, 0.6, 0.6), 1.0, 1.0, 0.25))
	_can(BENCH + Vector3(-0.93, 0.0, -0.14), 0.25)
	_can(BENCH + Vector3(0.96, 0.0, -0.16), -0.2)


## A card box of rounds: a flap a hair proud of it, taped shut, its label on
## the side toward the bench.
func _carton(at: Vector3, turn: float) -> void:
	var box := Node3D.new()
	box.position = at
	box.rotation.y = turn
	add_child(box)
	var card := _made_of("tent_canvas", Color(0.50, 0.38, 0.25), 0.9, 0.0, 0.95)
	_box(Vector3(0.13, 0.058, 0.085), card, Vector3(0, 0.029, 0), Vector3.ZERO, box, 0.0015)
	_box(Vector3(0.131, 0.0022, 0.043), card, Vector3(0, 0.0591, 0.0215), Vector3.ZERO, box, 0.0006)
	var tape := _made_of("", Color(0.34, 0.25, 0.13), 1.0, 0.0, 0.35)
	_box(Vector3(0.1316, 0.0005, 0.020), tape, Vector3(0, 0.0604, 0.0), Vector3.ZERO, box, 0.0)
	for x: float in [-0.0653, 0.0653]:
		_box(Vector3(0.0005, 0.022, 0.020), tape, Vector3(x, 0.049, 0.0), Vector3.ZERO, box, 0.0)
	_box(Vector3(0.088, 0.036, 0.0005), _made_of("", Color(0.66, 0.62, 0.52), 1.0, 0.0, 0.9), Vector3(-0.004, 0.030, 0.0428), Vector3.ZERO, box, 0.0)
	# (its print, too small to read: a heading and two lines)
	var ink := _made_of("", Color(0.10, 0.10, 0.09), 1.0, 0.0, 0.9)
	for line: Array in [[0.040, 0.0060, 0.060], [0.029, 0.0032, 0.072], [0.021, 0.0032, 0.046]]:
		_box(Vector3(line[2], line[1], 0.0003), ink, Vector3(-0.004 + (float(line[2]) - 0.076) * 0.5, line[0], 0.0432), Vector3.ZERO, box, 0.0)


## A steel ammunition box.
func _can(at: Vector3, turn: float) -> void:
	var can := Node3D.new()
	can.position = at
	can.rotation.y = turn
	add_child(can)
	var green := _made_of("corrugated_sheet", Color(0.20, 0.23, 0.15), 3.0, 0.2, 0.75)
	_box(Vector3(0.15, 0.17, 0.28), green, Vector3(0, 0.085, 0), Vector3.ZERO, can, 0.006)
	_box(Vector3(0.158, 0.022, 0.288), green, Vector3(0, 0.178, 0), Vector3.ZERO, can, 0.006)
	_box(Vector3(0.05, 0.07, 0.012), green, Vector3(0, 0.135, 0.146), Vector3.ZERO, can, 0.003)
	_tube(Vector3(0, 0.205, -0.05), Vector3(0, 0.205, 0.05), 0.006, green, can)
	for z: float in [-0.05, 0.05]:
		_tube(Vector3(0, 0.188, z), Vector3(0, 0.205, z), 0.005, green, can)
	_box(Vector3(0.002, 0.035, 0.14), _made_of("", Color(0.65, 0.58, 0.22), 1.0, 0.0, 0.8), Vector3(-0.0762, 0.10, 0), Vector3.ZERO, can, 0.0)


## Two bunks one over the other, blankets drawn tight, a locker at the foot.
func _bunk(at: Vector3) -> void:
	var bunk := Node3D.new()
	bunk.position = at
	add_child(bunk)
	var tube := _made_of("", Color(0.17, 0.19, 0.16), 1.0, 0.4, 0.5)
	var sheet := _made_of("tent_canvas", Color(0.95, 0.93, 0.86), 0.5)
	var blanket := _made_of("tent_canvas", Color(0.42, 0.45, 0.34), 0.4)
	for x: float in [-0.42, 0.42]:
		for z: float in [-0.95, 0.95]:
			_tube(Vector3(x, 0, z), Vector3(x, 1.72, z), 0.021, tube, bunk)
	for y: float in [0.42, 1.32]:
		for z: float in [-0.95, 0.95]:
			_tube(Vector3(-0.42, y, z), Vector3(0.42, y, z), 0.018, tube, bunk)
			_tube(Vector3(-0.42, y + 0.32, z), Vector3(0.42, y + 0.32, z), 0.016, tube, bunk)
		for x: float in [-0.42, 0.42]:
			_tube(Vector3(x, y, -0.95), Vector3(x, y, 0.95), 0.02, tube, bunk)
		_box(Vector3(0.80, 0.13, 1.84), sheet, Vector3(0, y + 0.075, 0), Vector3.ZERO, bunk, 0.035)
		_box(Vector3(0.83, 0.12, 1.28), blanket, Vector3(0, y + 0.087, 0.27), Vector3.ZERO, bunk, 0.035)
		_box(Vector3(0.56, 0.10, 0.34), sheet, Vector3(0, y + 0.18, -0.70), Vector3(0.05, 0.0, 0.0), bunk, 0.045)
	var chest := _made_of("painted_timber", Color(0.24, 0.27, 0.18), 0.5)
	_box(Vector3(0.44, 0.34, 0.76), chest, Vector3(0.80, 0.17, 0.35), Vector3(0, 0.03, 0), bunk, 0.01)
	_box(Vector3(0.46, 0.04, 0.78), chest, Vector3(0.80, 0.36, 0.35), Vector3(0, 0.03, 0), bunk, 0.01)


## A steel locker, slatted at the top of its door.
func _locker(at: Vector3, i: int) -> void:
	var grey := _made_of("corrugated_sheet", Color(0.37, 0.41, 0.38), 6.0, 0.25, 0.7)
	var dark := _made_of("", Color(0.03, 0.03, 0.03), 1.0, 0.0, 0.9)
	_box(Vector3(0.48, 1.85, 0.44), grey, at + Vector3(0, 0.98, 0), Vector3.ZERO, self, 0.006)
	_box(Vector3(0.016, 1.72, 0.39), grey, at + Vector3(-0.246, 0.98, 0), Vector3.ZERO, self, 0.005)
	for k in 5:
		_box(Vector3(0.004, 0.012, 0.22), dark, at + Vector3(-0.2555, 1.66 - k * 0.03, 0), Vector3.ZERO, self, 0.0)
	_box(Vector3(0.02, 0.09, 0.022), dark, at + Vector3(-0.262, 1.02, 0.14))
	if i % 2 == 0:
		_box(Vector3(0.34, 0.16, 0.30), _made_of("tent_canvas", Color(0.5, 0.52, 0.4), 0.4), at + Vector3(0, 1.99, 0), Vector3(0, 0.1 * i, 0), self, 0.05)


## Rough shelves on the end wall: boxes, tins, a folded blanket or two.
func _shelf(at: Vector3) -> void:
	var plank := _made_of("painted_timber", Color(0.42, 0.31, 0.2), 0.7)
	var canvas := _made_of("tent_canvas", Color(0.46, 0.48, 0.36), 0.4)
	for y: float in [0.45, 0.95, 1.45]:
		_box(Vector3(1.2, 0.035, 0.36), plank, at + Vector3(0, y, 0))
	for x: float in [-0.6, 0.6]:
		_box(Vector3(0.04, 1.75, 0.36), plank, at + Vector3(x, 0.875, 0))
	for x: float in [-0.42, -0.2, 0.30]:
		_can(at + Vector3(x, 0.97, 0.0), 0.05)
	_can(at + Vector3(0.05, 0.47, 0.0), 0.0)
	_can(at + Vector3(0.27, 0.47, 0.0), 0.08)
	for i in 3:
		_box(Vector3(0.42, 0.07, 0.30), canvas, at + Vector3(-0.32, 0.505 + i * 0.07, 0), Vector3(0, 0.03 * i, 0), self, 0.028)
		_box(Vector3(0.40, 0.07, 0.28), canvas, at + Vector3(0.32, 1.505 + i * 0.07, 0), Vector3(0, -0.04 * i, 0), self, 0.028)
	_box(Vector3(0.36, 0.22, 0.28), _made_of("painted_timber", Color(0.3, 0.33, 0.22), 0.5), at + Vector3(-0.3, 1.58, 0), Vector3(0, 0.1, 0))


func _stove(at: Vector3) -> void:
	var iron := _made_of("cast_concrete", Color(0.12, 0.12, 0.12), 0.5, 0.6, 0.8)
	_tube(at + Vector3(0, 0.12, 0), at + Vector3(0, 0.78, 0), 0.2, iron)
	_tube(at + Vector3(0, 0.78, 0), at + Vector3(0, 0.81, 0), 0.225, iron)
	_tube(at + Vector3(0, 0.8, 0), at + Vector3(0, HIGH + 0.3, 0), 0.055, iron)
	for a in 3:
		var d := Vector3(cos(TAU * a / 3.0), 0, sin(TAU * a / 3.0)) * 0.15
		_tube(at + d, at + d + Vector3.UP * 0.14, 0.018, iron)
	_box(Vector3(0.17, 0.15, 0.03), iron, at + Vector3(0, 0.36, 0.195))


func _lights() -> void:
	# the lamp over the bench: a tin shade on a wire, a warm bulb
	var hang := BENCH + Vector3(0.12, 1.12, 0.16)
	var tin := _made_of("", Color(0.09, 0.13, 0.10), 1.0, 0.3, 0.45)
	tin.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tube(hang + Vector3.UP * 0.1, Vector3(hang.x, HIGH + 0.2, hang.z), 0.004, _made_of("", Color(0.03, 0.03, 0.03)))
	var shade := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.045
	cone.bottom_radius = 0.19
	cone.height = 0.12
	cone.cap_bottom = false
	cone.radial_segments = 40
	shade.mesh = cone
	shade.material_override = tin
	shade.position = hang + Vector3.UP * 0.05
	add_child(shade)
	_lamp = SpotLight3D.new()
	_lamp.position = hang
	_lamp.rotation.x = -PI * 0.5
	_lamp.light_color = Color(1.0, 0.80, 0.56)
	_lamp.light_energy = 4.6
	_lamp.light_size = 0.06
	_lamp.spot_range = 3.2
	_lamp.spot_angle = 62.0
	_lamp.spot_angle_attenuation = 0.6
	_lamp.shadow_enabled = true
	_lamp.shadow_bias = 0.02
	add_child(_lamp)
	# the day through the windows, low and cool, along the rifle's side and
	# round the edge of him; an open door behind whoever's looking, the near
	# side of everything; and the bench's light thrown up on his face
	for beam: Array in [
			[Vector3(-2.7, 1.7, 0.9), Vector3(0.0, 1.2, 0.05), Color(0.74, 0.86, 1.0), 11.0, 32.0, ROOM | HIM],
			[Vector3(-2.7, 1.7, 0.9), Vector3(0.0, 1.2, 0.05), Color(0.74, 0.86, 1.0), 4.2, 32.0, ARMS],
			[Vector3(-0.4, 2.3, -3.9), MAN + Vector3.UP * 1.45, Color(0.76, 0.88, 1.0), 10.0, 24.0, HIM],
			[Vector3(2.4, 2.2, -3.0), MAN + Vector3.UP * 1.4, Color(0.80, 0.90, 1.0), 4.5, 26.0, HIM],
			[Vector3(1.5, 2.1, 4.2), Vector3(0.1, 1.15, -0.4), Color(0.92, 0.95, 1.0), 6.0, 40.0, ROOM],
			[Vector3(1.5, 2.1, 4.2), Vector3(0.1, 1.15, -0.4), Color(0.92, 0.95, 1.0), 2.4, 40.0, ARMS],
			[Vector3(0.25, 1.95, 0.7), MAN + Vector3.UP * 1.45, Color(1.0, 0.88, 0.74), 3.2, 30.0, HIM]]:
		var day := SpotLight3D.new()
		day.light_color = beam[2]
		day.light_energy = beam[3]
		day.light_size = 0.5
		day.spot_range = 9.0
		day.spot_angle = beam[4]
		day.spot_angle_attenuation = 0.6
		day.light_cull_mask = beam[5]
		day.shadow_enabled = true
		add_child(day)
		day.look_at_from_position(beam[0], beam[1])
	# (what the walls throw back)
	for fill: Array in [[Vector3(-1.2, 1.9, 2.4), Color(0.8, 0.88, 1.0), 0.55], [Vector3(1.6, 1.8, -3.4), Color(1.0, 0.85, 0.66), 0.5]]:
		var o := OmniLight3D.new()
		o.position = fill[0]
		o.light_color = fill[1]
		o.light_energy = fill[2]
		o.omni_range = 5.5
		o.light_specular = 0.4
		add_child(o)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 1.4, 0)
	probe.size = Vector3(WIDE + 0.4, HIGH + 0.8, LONG + 4.4)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)
