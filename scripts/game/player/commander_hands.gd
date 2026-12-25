class_name CommanderHands
extends Node3D
## The commander's rifle and hands in front of the lens when his player looks
## through his eyes, as a first-person game draws them: held ready at the hip,
## brought up to the eye to aim (the sight on the middle of the glass), swung
## down across him to sprint, dipped to change the magazine, kicked back by
## each round with a flash at the muzzle, swaying behind the turn of his head
## and rising and falling with his stride.
##
## The rig is built at full size and drawn a quarter as big a quarter as far
## away, which makes the same picture, so it sits nearer the lens than any wall
## he can stand against and never shows through one (`NEAR`: the camera's near
## plane comes in to suit). It's view only: what the rifle hits is the host's.

const SCALE := 0.25
const NEAR := 0.01

## Poses in the camera's frame, at full size: [where the gun's grip is, its turn
## (pitch, yaw, roll)]. Forward is -z. The aimed pose is worked out from the
## height of the sight (`sight_y`), to put it on the line of the lens.
const HIP := [Vector3(0.2, -0.235, -0.56), Vector3(0.0, 0.06, 0.0)]
const SPRINT := [Vector3(0.08, -0.25, -0.34), Vector3(-0.42, 0.8, 0.3)]
const AIM_Z := -0.13  # the grip this far ahead of the eye when aimed: the stock in his shoulder
const RELOAD_DIP := [Vector3(-0.02, -0.08, 0.04), Vector3(0.45, -0.25, 0.55)]
## The butt driven forward and round at a man in front of him.
const JAB := [Vector3(-0.1, 0.06, -0.2), Vector3(0.25, 0.9, -0.5)]
## Out of the way, dropped to his side, while his hand is busy with a grenade.
const LOWERED := [Vector3(0.12, -0.3, 0.12), Vector3(-0.7, 0.5, 0.4)]

var sight_y := 0.115  # the sight line above the grip (m): the ACOG's
## The poses this rifle is held in (`HIP`, `SPRINT`, `AIM_Z`): the character's
## carbine has a shorter stock behind its grip than the simple one, and is
## held further out so the butt stays clear of the lens.
var hip_pose: Array = HIP
var sprint_pose: Array = SPRINT
var aim_z := AIM_Z
var reload_dip: Array = RELOAD_DIP
var jab_pose: Array = JAB
## A magnified optic (the M4's ACOG): looking through it the view is the
## scope's picture (`CommanderView.scoped`), not the back of its body.
var optic := true
var muzzle := Vector3(0.0, 0.02, -0.52)
var reticle: MeshInstance3D  # the reflex sight's dot, when the rifle has one
var rig: Node3D
var gun: Node3D
var flash: MeshInstance3D
var light: OmniLight3D
var support: Node3D  # the arm on the handguard, that changes the magazine (null on the simple rifle)
var magazine: Node3D  # and the magazine it changes
var holds := Transform3D.IDENTITY  # where that arm is on this rifle's handguard
## The hands moved onto the carbine's own grip and handguard, and the trigger
## hand onto the AKM's: the flat of it to the right side, not through it.
const CARBINE_GRIP := Vector3(0.02, 0.035, -0.008)
const CARBINE_GUARD := Vector3(0.0, 0.026, 0.0)
const AKM_GRIP := Vector3(0.018, 0.0, 0.0)
## The rifle's own springs: how far it is off where he holds it (back into his
## shoulder in metres, climb and twist in radians), and how fast it's going.
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _rounds := 0
var _breath := 0.0
var _seated := false  # (this change of magazine) the new one has gone home
var _flash_t := 0.0
var lean := 0.0  # -1 .. 1, how he's stepping sideways (right is positive), as the view eases it
const WINDOW_Z := -0.12  # the reflex sight's window, along the rifle
const WINDOW_R := 0.017  # and half its width
const EJECT := Vector3(0.024, 0.055, -0.06)  # the port the empty cases leave by
const BRASS := 8
const WISPS := 6
const WISP_LIFE := 0.9
var _stars: Array[ImageTexture] = []
var _brass: Array[MeshInstance3D] = []
var _brass_v: Array[Vector3] = []
var _brass_t: Array[float] = []
var _brass_i := 0
var _wisps: Array[MeshInstance3D] = []
var _wisp_t: Array[float] = []
var _wisp_i := 0
var _wisp_in := 0.0
var _heat := 0.0  # how hot the barrel is from firing (0 to 1)
var _sway := Vector2.ZERO  # the rifle lagging the turn of his head (rad)
var lowered := 0.0  # 0 .. 1, the rifle dropped out of the way (`LOWERED`), as the view eases it
var jab := 0.0  # 0 .. 1, how far into a stroke with the butt (`JAB`)


## The hands for a commander of `team` carrying `weapon` (a unit's weapon key:
## "rifle" for the M4, "ak"). `look`, his character on the field, if he wears
## one: his sleeves are printed in its camouflage. `host`, a node in the scene
## tree, to pose the character's arms under once a game (FirstPersonArms).
static func make(team: int, weapon: String, look: SkinnedRifleman = null, host: Node = null) -> CommanderHands:
	var h := CommanderHands.new()
	h.name = "CommanderHands"
	h._build(team, weapon, look, host)
	return h


func _build(team: int, weapon: String, look: SkinnedRifleman, host: Node) -> void:
	rig = Node3D.new()
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	gun = Node3D.new()
	rig.add_child(gun)
	var dark := Color(0.1, 0.1, 0.1)
	var fore := -0.3
	var real: Dictionary = FirstPersonArms.baked(host) if host != null else {}
	if not real.is_empty():
		_real_arms(real, look)
		if weapon == "ak":
			_real_akm()
		else:
			_real_carbine(real)
	elif weapon == "ak":
		SoldierModel.akm(gun, dark, Color(0.3, 0.2, 0.12))
		sight_y = 0.064  # the notch of the rear sight and the tip of the front post
		_iron_sights(dark)
		optic = false
		muzzle = Vector3(0.0, 0.0, -0.565)
		fore = -0.25
	else:
		SoldierModel.m4(gun, dark, dark, false)
	if real.is_empty():
		# the hands on it, and his sleeves going back to where his arms are:
		# the right on the grip, the left round the handguard
		var sleeve := Color(0.4, 0.38, 0.28) if team == 0 else Color(0.33, 0.35, 0.26)
		var glove := Color(0.16, 0.15, 0.13) if team == 0 else Color(0.22, 0.19, 0.15)
		_hand(Vector3(0.0, -0.085, 0.065), Vector3(0.13, -0.27, 0.36), sleeve, glove)
		_hand(Vector3(-0.012, -0.035, fore), Vector3(-0.2, -0.22, 0.02), sleeve, glove)
	for m in rig.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the muzzle flash: a star of light at the muzzle for a frame or two
	flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.billboard_keep_scale = true  # (a billboard drops its parent's scale otherwise: four times too big at the rig's quarter size)
	fm.albedo_color = Color(1.0, 0.72, 0.38)
	_stars = [_star(5, 0.0), _star(6, 1.7), _star(4, 3.9)]
	fm.albedo_texture = _stars[0]
	flash.material_override = fm
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flash.position = muzzle + Vector3(0.0, 0.0, -0.05)
	flash.visible = false
	gun.add_child(flash)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.omni_range = 5.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position = Vector3(0.05, -0.05, -0.3)
	add_child(light)
	_make_brass()
	_make_smoke()


## The character's own forearms and gloved hands, posed on the grip and the
## handguard, in his uniform's camouflage where he wears one.
func _real_arms(real: Dictionary, look: SkinnedRifleman) -> void:
	for part: String in ["right_arm", "support_arm"]:
		var arm := MeshInstance3D.new()
		arm.name = part.to_pascal_case()
		arm.mesh = real[part]
		dress(arm, real["arm_mats"], look)
		gun.add_child(arm)
		if part == "support_arm":
			support = arm


## Puts the character's materials `mats` on a mesh of his arms, in the
## camouflage of the uniform `look` wears if it wears one.
static func dress(arms: MeshInstance3D, mats: Array, look: SkinnedRifleman) -> void:
	for i in mats.size():
		var original := mats[i] as StandardMaterial3D
		if original == null:
			continue
		if look != null and (look.camo_pattern != "" or look.camo_gear != null):
			arms.set_surface_override_material(i, Camo.swat_material(original, i, look.camo_pattern, look.camo_gear, look.side_key))
			if not Mats.per_material:
				arms.set_instance_shader_parameter(&"camo_seed", look.camo_seed)
		else:
			var m: StandardMaterial3D = original.duplicate()
			# (as the character on the field: FBX imports its normal maps flat)
			m.normal_scale = 1.0
			m.metallic = 0.0
			m.roughness = 0.85
			m.metallic_specular = 0.25
			arms.set_surface_override_material(i, m)


## The textured carbine the character carries, with its holographic sight.
func _real_carbine(real: Dictionary) -> void:
	for part: Array in real["rifle"]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		mi.material_override = part[2]
		gun.add_child(mi)
	# (the character carries it a little high in his hands, which shows close to)
	(gun.get_node(^"RightArm") as Node3D).position = CARBINE_GRIP
	holds = Transform3D(Basis.IDENTITY, CARBINE_GUARD)
	magazine = Node3D.new()
	magazine.name = "Magazine"
	gun.add_child(magazine)
	for part: Array in real["magazine"]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.transform = part[1]
		mi.material_override = part[2]
		magazine.add_child(mi)
	sight_y = (real["sight"] as Vector3).y
	muzzle = real["muzzle"]
	# a reflex sight: aimed through, the view stays the eye's own (no scope picture)
	optic = false
	_reticle()
	_real_poses()
	# aimed, his cheek on the stock with its short butt just behind the eye
	aim_z = -0.2


## The AKM in the character's hands: its grip under the trigger hand, its lower
## handguard in the other.
func _real_akm() -> void:
	(gun.get_node(^"RightArm") as Node3D).position = AKM_GRIP
	magazine = ViewmodelAkm.build(gun).get_node("Magazine")
	sight_y = ViewmodelAkm.SIGHT
	muzzle = ViewmodelAkm.MUZZLE
	optic = false
	_real_poses()
	aim_z = -0.2


## How the character's arms carry a rifle, kept so the cut ends of his sleeves
## (at the elbows) stay below the edge of the view: low at his right hip, turned
## in so the receiver shows its side and the muzzle is on the middle of the
## view; across him and low to run; brought up in front of him, muzzle high and
## the magazine toward his other hand, to change it; thrust out for a stroke with the butt.
func _real_poses() -> void:
	hip_pose = [Vector3(0.15, -0.31, -0.38), Vector3(0.05, 0.2, -0.06)]
	sprint_pose = [Vector3(0.16, -0.34, -0.44), Vector3(-0.3, 0.45, 0.25)]
	reload_dip = [Vector3(-0.07, 0.1, -0.05), Vector3(0.3, 0.12, -0.5)]
	jab_pose = [Vector3(0.03, -0.06, -0.12), Vector3(-0.05, 0.05, 0.15)]


## The holographic sight's reticle, a red dot in a ring, lit in its window:
## seen only along the line through the window (aimed).
func _reticle() -> void:
	reticle = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.022, 0.022)
	reticle.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.12, 0.08)
	m.albedo_texture = _ring_dot()
	m.no_depth_test = true
	reticle.material_override = m
	reticle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reticle.position = Vector3(0.0, sight_y, WINDOW_Z)
	reticle.visible = false
	gun.add_child(reticle)


## A dot in a ring, white on clear, for the holographic sight.
static func _ring_dot() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := ((Vector2(x, y) + Vector2(0.5, 0.5)) / float(n) * 2.0 - Vector2.ONE).length()
			var dot := clampf(1.0 - r / 0.07, 0.0, 1.0)
			var ring := clampf(1.0 - absf(r - 0.82) / 0.05, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(dot * 1.6 + ring, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## An AK's open sights as the eye behind them sees them: the rear leaf with
## its notch, and the front post between its protecting ears, the post's tip
## in the notch on the line of the eye.
func _iron_sights(dark: Color) -> void:
	var steel := Res.mat(dark)
	var top := sight_y
	# the leaf, solid to a few millimetres under the line, and two cheeks
	# either side of the notch above it (the notch a little wider than the
	# post looks from here, so light shows either side of it)
	var floor_y := top - 0.0028  # (deep enough to frame the tip, too shallow to show the handguard under it)
	Res.mi(gun, Res.box(Vector3(0.032, floor_y - 0.035, 0.006)), steel, Vector3(0.0, (floor_y + 0.035) * 0.5, -0.16), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		Res.mi(gun, Res.box(Vector3(0.0145, 0.0068, 0.006)), steel, Vector3(side * 0.00875, top + 0.0006, -0.16), Vector3.ZERO, false)
	# the front post, its tip on the line, and the ears round it
	Res.mi(gun, Res.box(Vector3(0.0042, top - 0.045, 0.004)), steel, Vector3(0.0, (top + 0.045) * 0.5, -0.48), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		Res.mi(gun, Res.box(Vector3(0.003, top + 0.006 - 0.045, 0.012)), steel,
			Vector3(side * 0.011, (top + 0.006 + 0.045) * 0.5, -0.48), Vector3.ZERO, false)


## A gloved hand at `at` on the gun, and the forearm back to `elbow`.
func _hand(at: Vector3, elbow: Vector3, sleeve: Color, glove: Color) -> void:
	Res.mi(gun, Res.box(Vector3(0.055, 0.085, 0.1)), Res.mat(glove), at, Vector3(0.25, 0.0, 0.0), false)
	_limb(at + (elbow - at).normalized() * 0.05, elbow, 0.038, 0.048, Res.mat(sleeve))
	# the cuff of the glove over the sleeve
	_limb(at + (elbow - at).normalized() * 0.03, at + (elbow - at).normalized() * 0.09, 0.041, 0.041, Res.mat(glove))


func _limb(a: Vector3, b: Vector3, r_a: float, r_b: float, m: Material) -> void:
	var mi := Res.mi(gun, Res.cyl(r_a, r_b, a.distance_to(b), 8), m, (a + b) * 0.5, Vector3.ZERO, false)
	# (a cylinder stands along y: turned to lie along a to b)
	var y := (a - b).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))


## The empty cases his rifle throws out to the right, a few in the air at once.
func _make_brass() -> void:
	var case := CylinderMesh.new()
	case.top_radius = 0.0036
	case.bottom_radius = 0.0048
	case.height = 0.042
	case.radial_segments = 8
	case.rings = 1
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.5, 0.2)
	m.metallic = 0.85
	m.roughness = 0.32
	for i in BRASS:
		var mi := MeshInstance3D.new()
		mi.mesh = case
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		rig.add_child(mi)
		_brass.append(mi)
		_brass_v.append(Vector3.ZERO)
		_brass_t.append(0.0)


## A thread of smoke off the muzzle after a burst: thin, and gone in a second,
## so it never stands between him and what he's shooting at.
func _make_smoke() -> void:
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.0)
	grad.width = 64
	grad.height = 64
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	grad.gradient = ramp
	for i in WISPS:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.09, 0.09)
		mi.mesh = quad
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.albedo_texture = grad
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		rig.add_child(mi)
		_wisps.append(mi)
		_wisp_t.append(9.0)


## The cases tumbling away and the smoke rising, this frame.
func _loose(dt: float) -> void:
	for i in BRASS:
		if _brass_t[i] <= 0.0:
			continue
		_brass_t[i] -= dt
		_brass[i].visible = _brass_t[i] > 0.0
		_brass_v[i].y -= 9.8 * dt
		_brass[i].position += _brass_v[i] * dt
		_brass[i].rotate(Vector3(0.6, 0.3, 0.74).normalized(), (16.0 + i * 1.7) * dt)
	_heat = maxf(0.0, _heat - dt * 0.7)
	_wisp_in -= dt
	if _heat > 0.35 and _flash_t < -0.05 and _wisp_in <= 0.0:
		_wisp_in = 0.09
		_wisp_i = (_wisp_i + 1) % WISPS
		_wisp_t[_wisp_i] = 0.0
		_wisps[_wisp_i].position = gun.transform * muzzle
	for i in WISPS:
		if _wisp_t[i] > WISP_LIFE:
			_wisps[i].visible = false
			continue
		_wisp_t[i] += dt
		var u := _wisp_t[i] / WISP_LIFE
		_wisps[i].visible = u < 1.0
		_wisps[i].position += Vector3(sin(_breath * 3.0 + i) * 0.03, 0.16, -0.02) * dt
		_wisps[i].scale = Vector3.ONE * (0.35 + u * 1.3)
		(_wisps[i].material_override as StandardMaterial3D).albedo_color = Color(0.72, 0.72, 0.72, 0.1 * minf(u * 6.0, 1.0) * (1.0 - u))


## A ragged star of burning gas, white on clear, for the flash: `points` arms
## of uneven length out of a hot middle.
static func _star(points: int, turn: float) -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(n) * 2.0 - Vector2.ONE
			var r := p.length()
			var way := p.angle() + turn
			var arm := pow(absf(cos(way * points * 0.5)), 9.0) * (0.62 + 0.3 * sin(way * 2.0 + turn * 3.0))
			var core := exp(-r * r * 26.0)
			var a := core + clampf(1.0 - r / maxf(arm, 0.02), 0.0, 1.0) * 0.85 + exp(-r * r * 7.0) * 0.22
			a *= clampf((1.0 - r) * 5.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Stiff and nearly dead: the rifle snaps back and is home again before the
## next round, so a burst is a string of blows and not one long wobble.
const KICK_SPRING := Vector3(1150.0, 820.0, 560.0)
const KICK_DAMP := Vector3(44.0, 34.0, 27.0)


## A round has gone: the kick, the flash, the empty case out of the side. Each
## goes a little differently, or a burst would look like a machine shaking.
## `jump`: how hard this rifle kicks; `aim`: how far up to his eye it is (the
## flash is smaller there: it mustn't hide what he's shooting at).
func fired(jump := 1.0, aim := 0.0) -> void:
	_rounds += 1
	var off := sin(float(_rounds) * 2.4)
	_kick_v += Vector3(1.5, 1.7 + 0.35 * sin(float(_rounds) * 4.1), off * 1.5) * jump
	_flash_t = 0.035
	_heat = minf(1.0, _heat + 0.09)
	flash.rotation.z = fmod(flash.rotation.z + 1.3, TAU)
	flash.scale = Vector3.ONE * (0.85 + 0.3 * absf(off)) * lerpf(1.0, 0.55, aim)
	(flash.material_override as StandardMaterial3D).albedo_texture = _stars[_rounds % _stars.size()]
	_brass_i = (_brass_i + 1) % BRASS
	var out := _brass[_brass_i]
	out.transform = gun.transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), EJECT)
	_brass_v[_brass_i] = gun.transform.basis * Vector3(1.7 + 0.35 * off, 1.15 + 0.2 * cos(float(_rounds) * 1.9), 0.55)
	_brass_t[_brass_i] = 0.55


## Where the rifle is this frame. `aim`: 0 at the hip to 1 at the eye; `sprint`
## 0 to 1; `reload` how far through changing the magazine (-1 not); `step` the
## stride's phase (rad) and `stride` how much of one he's taking (0 standing,
## 1 a walk, more at a run); `turn` how fast his head is turning (rad/s, left
## and up positive).
func pose(dt: float, aim: float, sprint: float, reload: float, step: float, stride: float, turn: Vector2) -> void:
	var at: Vector3 = hip_pose[0]
	var rot: Vector3 = hip_pose[1]
	var aimed := Vector3(0.0, -sight_y, aim_z)
	at = at.lerp(aimed, aim)
	rot = rot.lerp(Vector3.ZERO, aim)
	at = at.lerp(sprint_pose[0], sprint)
	rot = rot.lerp(sprint_pose[1], sprint)
	if reload >= 0.0:
		# rolled to bring the magazine well round to his other hand, held
		# there while it's changed, and back once it's home
		var dip := smoothstep(0.0, 0.18, reload) * (1.0 - smoothstep(0.76, 0.93, reload))
		at += reload_dip[0] * dip
		rot += reload_dip[1] * dip
	_change_magazine(reload)
	at = at.lerp(LOWERED[0], lowered)
	rot = rot.lerp(LOWERED[1], lowered)
	at += jab_pose[0] * jab
	rot += jab_pose[1] * jab
	# the stride: a figure of eight at the hip, almost nothing at the eye
	var bob := stride * (1.0 - aim * 0.85)
	at += Vector3(sin(step) * 0.011, -absf(cos(step)) * 0.013, 0.0) * bob
	rot.z += sin(step) * 0.02 * bob
	# his breath under it, slower and smaller than his stride; aimed, it's what
	# he has to shoot between
	_breath += dt
	var still := (1.0 - minf(stride, 1.0)) * lerpf(1.0, 0.3, aim)
	at += Vector3(sin(_breath * 0.8) * 0.0015, sin(_breath * 1.7) * 0.003, 0.0) * still
	rot += Vector3(sin(_breath * 1.7 - 0.6) * 0.004, sin(_breath * 0.9) * 0.003, 0.0) * still
	# lagging the turn of his head, and springing back
	_sway = _sway.lerp(Vector2(clampf(turn.x * 0.02, -0.06, 0.06), clampf(turn.y * 0.02, -0.05, 0.05)) * (1.0 - aim * 0.7), 1.0 - exp(-dt * 10.0))
	rot.y += _sway.x
	rot.x += _sway.y
	# the kick: back into his shoulder, up and a little round, and forward
	# again past where it was before it settles
	var steps := ceili(dt / 0.006)
	for i in steps:
		var h := minf(dt, 0.1) / steps
		_kick_v += (-_kick * KICK_SPRING - _kick_v * KICK_DAMP) * h
		_kick += _kick_v * h
	at.z += _kick.x * (1.0 - aim * 0.35)
	rot.x += _kick.y * (1.0 - aim * 0.55)
	rot.z += _kick.z * (1.0 - aim * 0.5)
	# leaning into a side-step, his rifle with him
	rot.z -= lean * 0.045 * (1.0 - aim * 0.75)
	at.x -= lean * 0.008 * (1.0 - aim)
	gun.transform = Transform3D(Basis.from_euler(rot), at)
	var lit := _flash_t > 0.0  # (one frame of it at least, however slow the frames)
	_flash_t -= dt
	flash.visible = lit
	if reticle != null:
		_lay_reticle(aim)
	_loose(dt)
	light.light_energy = lerpf(1.3, 0.6, aim) if lit else 0.0


## A reflex sight's dot is a light a long way off: however the window jumps
## about as the rifle kicks, the dot stays on what he's aiming at. So it's drawn
## where the line of his eye goes through the window, and gone when that's
## outside the glass.
func _lay_reticle(aim: float) -> void:
	var eye := gun.transform.affine_inverse()
	var ahead := eye.basis * Vector3.FORWARD
	if aim < 0.85 or absf(ahead.z) < 0.5:
		reticle.visible = false
		return
	var at := eye.origin + ahead * ((WINDOW_Z - eye.origin.z) / ahead.z)
	reticle.position = at
	reticle.visible = Vector2(at.x, at.y - sight_y).length() < WINDOW_R


## His other hand round the magazine, from where it is round the handguard: his
## palm flat to its left side, fingers round the front and his thumb behind,
## the forearm coming up from low on his left.
const ON_MAGAZINE := Transform3D(Basis(Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, -1.0, 0.0)), Vector3(-0.045, -0.335, -0.135))
const PALM := Vector3(0.0, 0.07, -0.305)  # the hollow of that hand, in its arm's own frame
## Its way through a change of magazine: [how far through, how far off the
## magazine's place, how much of the turn onto the magazine is made (0 as on the
## handguard)]. Down and away with the old one, up with the next, a push to
## seat it, a slap at the bolt catch above, and back.
const CHANGE := [
	[0.0, Vector3.ZERO, 0.0],
	[0.17, Vector3.ZERO, 1.0],
	[0.22, Vector3(0.0, -0.07, -0.01), 1.0],
	[0.36, Vector3(-0.1, -0.42, 0.06), 1.0],
	[0.46, Vector3(-0.1, -0.44, 0.06), 1.0],
	[0.6, Vector3(0.0, -0.09, -0.012), 1.0],
	[0.67, Vector3.ZERO, 1.0],
	[0.7, Vector3.ZERO, 1.0],
	[0.79, Vector3(-0.025, 0.07, 0.02), 1.0],
	[0.87, Vector3(-0.02, -0.02, 0.02), 0.9],
	[1.0, Vector3.ZERO, 0.0],
]
const TAKEN := 0.17  # when he has hold of the old magazine
const HOME := 0.67  # and when the new one is in


## His other hand and the magazine, `reload` of the way through changing it
## (-1: he isn't).
func _change_magazine(reload: float) -> void:
	if support == null:
		return
	magazine.transform = Transform3D.IDENTITY
	if reload < 0.0:
		support.transform = holds
		_seated = false
		return
	support.transform = _change_at(reload)
	if reload > TAKEN and reload < HOME:
		magazine.transform = support.transform * ON_MAGAZINE.affine_inverse()
	elif reload >= HOME and not _seated:
		# (the heel of his hand sends it home: the rifle jumps)
		_seated = true
		_kick_v += Vector3(0.0, 0.5, 0.35)


## Where the arm is that far through: the hollow of its hand moved from the
## handguard to the magazine and about with it, the hand turning as it goes.
func _change_at(reload: float) -> Transform3D:
	var i := 1
	while i < CHANGE.size() - 1 and reload > float(CHANGE[i][0]):
		i += 1
	var from := _palm_at(CHANGE[i - 1])
	var to := _palm_at(CHANGE[i])
	var u := smoothstep(float(CHANGE[i - 1][0]), float(CHANGE[i][0]), reload)
	return from.interpolate_with(to, u) * Transform3D(Basis.IDENTITY, -PALM)


## The hollow of his hand, and how the hand is turned, at one step of CHANGE.
func _palm_at(step: Array) -> Transform3D:
	var turned: float = step[2]
	var place := (holds * PALM).lerp(ON_MAGAZINE * PALM + (step[1] as Vector3), turned)
	return Transform3D(Basis(Quaternion.IDENTITY.slerp(ON_MAGAZINE.basis.get_rotation_quaternion(), turned)), place)
