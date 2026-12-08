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
const NEAR := 0.02

## Poses in the camera's frame, at full size: [where the gun's grip is, its turn
## (pitch, yaw, roll)]. Forward is -z. The aimed pose is worked out from the
## height of the sight (`sight_y`), to put it on the line of the lens.
const HIP := [Vector3(0.2, -0.235, -0.56), Vector3(0.0, 0.06, 0.0)]
const SPRINT := [Vector3(0.08, -0.25, -0.34), Vector3(-0.42, 0.8, 0.3)]
const AIM_Z := -0.13  # the grip this far ahead of the eye when aimed: the stock in his shoulder
const RELOAD_DIP := [Vector3(-0.1, 0.1, 0.07), Vector3(0.22, 0.14, -0.34)]  # (up into sight and in toward him, canted to bring the well round to his left hand)
## The butt driven forward and round at a man in front of him.
const JAB := [Vector3(-0.1, 0.06, -0.2), Vector3(0.25, 0.9, -0.5)]
## Out of the way, dropped to his side, while his hand is busy with a grenade.
const LOWERED := [Vector3(0.12, -0.3, 0.12), Vector3(-0.7, 0.5, 0.4)]
## Looking it over: brought in and turned to show its right side (the ejection
## port, the selector), then rolled over to show its left and the top of the
## optic, and back to his hands' place (`inspect`).
const INSPECT_A := [Vector3(-0.14, 0.06, 0.14), Vector3(0.12, 0.95, -0.35)]
const INSPECT_B := [Vector3(-0.22, 0.05, 0.12), Vector3(0.1, -0.85, 0.2)]
## The hands' grip: half the thickness of the pistol grip, of the handguard.
const GRIP_R := 0.017
const FORE_R := 0.03
## Where his elbows are, in the camera's frame at full size: his forearms
## reach from his wrists toward them, off the bottom of the glass.
const ELBOW_R := Vector3(0.3, -0.55, 0.22)
const ELBOW_L := Vector3(-0.4, -0.62, -0.45)
## The magazine's way out of the well and back, at its farthest (below the
## glass), and how far it tips as it goes.
const MAG_OUT := Vector3(-0.06, -0.36, 0.1)
const MAG_TIP := 0.5

var sight_y := 0.115  # the sight line above the grip (m): the ACOG's
## A magnified optic (the M4's ACOG): looking through it the view is the
## scope's picture (`CommanderView.scoped`), not the back of its body.
var optic := true
var muzzle := Vector3(0.0, 0.02, -0.52)
var rig: Node3D
var gun: Node3D
var flash: MeshInstance3D
var light: OmniLight3D
var _kick := 0.0  # 1 as a round goes, dying away
var _flash_t := 0.0
var _sway := Vector2.ZERO  # the rifle lagging the turn of his head (rad)
var lowered := 0.0  # 0 .. 1, the rifle dropped out of the way (`LOWERED`), as the view eases it
var jab := 0.0  # 0 .. 1, how far into a stroke with the butt (`JAB`)
var inspect := -1.0  # 0 .. 1, how far through looking the rifle over (-1 not)
var tilt := 0.0  # leaning into a sidestep (-1 .. 1), as the view eases it
var dip := 0.0  # his knees taking a landing (0 .. 1)
var _idle_t := 0.0
var mag: Node3D  # the magazine, which comes out in his hand
var rhand: Node3D
var lhand: Node3D
var rarm: Node3D
var larm: Node3D
var _mag_seat := Vector3.ZERO
var _l_grip := Transform3D.IDENTITY  # the left hand on the handguard (gun space)
var _l_mag := Transform3D.IDENTITY  # and on the magazine (the magazine's space)
var _seated := false  # the new magazine home this reload (the slap of it, once)


## The hands for a commander of `team` carrying `weapon` (a unit's weapon key:
## "rifle" for the M4, "ak"), in the clothes his body wears (`SoldierModel.kit`:
## empty for his side's usual).
static func make(team: int, weapon: String, kit := {}) -> CommanderHands:
	var h := CommanderHands.new()
	h.name = "CommanderHands"
	h._build(team, weapon, kit)
	return h


func _build(team: int, weapon: String, kit: Dictionary) -> void:
	rig = Node3D.new()
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	gun = Node3D.new()
	rig.add_child(gun)
	var dark := Color(0.1, 0.1, 0.1)
	var steel := Color(0.15, 0.15, 0.15)
	var fore := -0.32
	if weapon == "ak":
		SoldierModel.akm(gun, dark, Color(0.3, 0.2, 0.12), steel)
		sight_y = 0.064  # the notch of the rear sight and the tip of the front post
		_iron_sights(dark)
		mag = ViewmodelKit.akm(gun, dark)
		optic = false
		muzzle = Vector3(0.0, 0.0, -0.565)
		fore = -0.25
	else:
		mag = ViewmodelKit.m4(gun)
	_mag_seat = mag.position
	# his hands on it, and his sleeves going back to where his arms are: the
	# right round the pistol grip, its first finger along the trigger guard,
	# the left round the handguard from underneath, thumb over the top. In
	# what the rest of him wears: the Coalition's slate suit and black gloves,
	# a rebel's own jacket and his bare hands or work gloves.
	var sleeve: Color = kit.get("top", Color(0.3, 0.33, 0.335) if team == 0 else Color(0.36, 0.33, 0.24))
	var sleeve_kind: String = kit.get("top_kind", "camo/slate" if team == 0 else "suit")
	var glove: Color = kit.get("glove", Color(0.1, 0.1, 0.1) if team == 0 else Color(0.14, 0.13, 0.11))
	var bare: bool = kit.get("glove_kind", "boot") == "skin"
	var pads := glove.darkened(0.35) if not bare else glove.darkened(0.08)
	rhand = ViewmodelKit.hand(-1.0, GRIP_R, glove, pads, true, bare)
	rhand.transform = Transform3D(Basis.from_euler(Vector3(-0.35, 0.0, 0.0)), Vector3(0.0, -0.084, 0.05))
	gun.add_child(rhand)
	lhand = ViewmodelKit.hand(1.0, FORE_R, glove, pads, false, bare)
	_l_grip = Transform3D(Basis(Vector3(1.0, 1.0, 0.0).normalized(), Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 1.0, 0.0).normalized()),
		Vector3(0.0, 0.03 if weapon != "ak" else 0.0, fore))
	# (on the magazine: the palm on its left face, the fingers round its front)
	_l_mag = Transform3D(Basis.from_euler(Vector3(0.2, 0.0, 0.0)), Vector3(0.019, -0.07, 0.0))
	lhand.transform = _l_grip
	gun.add_child(lhand)
	rarm = ViewmodelKit.forearm(sleeve, sleeve_kind, glove, bare, kit.get("rolled", false))
	larm = ViewmodelKit.forearm(sleeve, sleeve_kind, glove, bare, kit.get("rolled", false))
	rig.add_child(rarm)
	rig.add_child(larm)
	for m in rig.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the muzzle flash: a star of light at the muzzle for a frame or two
	flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.billboard_keep_scale = true  # (a billboard drops its parent's scale otherwise: four times too big at the rig's quarter size)
	fm.albedo_color = Color(1.0, 0.72, 0.38)
	fm.albedo_texture = _star()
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


## An AK's open sights as the eye behind them sees them: the rear leaf with
## its notch, and the front post between its protecting ears, the post's tip
## in the notch on the line of the eye. (The soldier's model has a solid block
## for the rear sight, right from across a field and a wall across the glass
## this close: it's hidden here.)
func _iron_sights(dark: Color) -> void:
	for m: Node in gun.get_children():
		var mi := m as MeshInstance3D
		if mi != null and absf(mi.position.z + 0.16) < 0.005 and mi.position.y > 0.04:
			mi.visible = false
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


## A soft four-pointed star, white on clear, for the flash.
static func _star() -> ImageTexture:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(n) * 2.0 - Vector2.ONE
			var core := clampf(1.0 - p.length() * 1.8, 0.0, 1.0)
			var spikes := clampf(1.0 - absf(p.x) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(p.y), 0.0, 1.0)
			spikes = maxf(spikes, clampf(1.0 - absf(p.y) * 9.0, 0.0, 1.0) * clampf(1.0 - absf(p.x), 0.0, 1.0))
			var a := clampf(core + spikes * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


## A round has gone: the kick, the flash.
func fired() -> void:
	_kick = 1.0
	_flash_t = 0.05
	flash.rotation.z = fmod(flash.rotation.z + 1.3, TAU)


## Where the rifle is this frame. `aim`: 0 at the hip to 1 at the eye; `sprint`
## 0 to 1; `reload` how far through changing the magazine (-1 not); `step` the
## stride's phase (rad) and `stride` how much of one he's taking (0 standing,
## 1 a walk, more at a run); `turn` how fast his head is turning (rad/s, left
## and up positive).
func pose(dt: float, aim: float, sprint: float, reload: float, step: float, stride: float, turn: Vector2) -> void:
	var at: Vector3 = HIP[0]
	var rot: Vector3 = HIP[1]
	var aimed := Vector3(0.0, -sight_y, AIM_Z)
	at = at.lerp(aimed, aim)
	rot = rot.lerp(Vector3.ZERO, aim)
	at = at.lerp(SPRINT[0], sprint)
	rot = rot.lerp(SPRINT[1], sprint)
	if reload >= 0.0:
		# down and rolled to bring the magazine well up to his other hand,
		# and back up as it seats
		var dip := sin(clampf(reload, 0.0, 1.0) * PI)
		at += RELOAD_DIP[0] * dip
		rot += RELOAD_DIP[1] * dip
	at = at.lerp(LOWERED[0], lowered)
	rot = rot.lerp(LOWERED[1], lowered)
	at += JAB[0] * jab
	rot += JAB[1] * jab
	if inspect >= 0.0:
		# in, turned one way, rolled over the other, and back again
		var held := smoothstep(0.0, 0.18, inspect) * (1.0 - smoothstep(0.82, 1.0, inspect))
		var over := smoothstep(0.42, 0.6, inspect)
		at += (INSPECT_A[0] as Vector3).lerp(INSPECT_B[0], over) * held
		rot += (INSPECT_A[1] as Vector3).lerp(INSPECT_B[1], over) * held
	# the stride: a figure of eight at the hip, almost nothing at the eye
	var bob := stride * (1.0 - aim * 0.85)
	at += Vector3(sin(step) * 0.011, -absf(cos(step)) * 0.013, 0.0) * bob
	rot.z += sin(step) * 0.02 * bob
	# rolled into a sidestep, jolted down by a landing, and his breathing
	rot.z += tilt * 0.07
	at.y -= dip * 0.035
	rot.x -= dip * 0.05
	_idle_t += dt
	var calm := (1.0 - aim * 0.9) * (1.0 - minf(stride, 1.0))
	at.y += sin(_idle_t * 1.6) * 0.0025 * calm
	rot.x += sin(_idle_t * 1.6 + 0.6) * 0.008 * calm
	# lagging the turn of his head, and springing back
	_sway = _sway.lerp(Vector2(clampf(turn.x * 0.02, -0.06, 0.06), clampf(turn.y * 0.02, -0.05, 0.05)) * (1.0 - aim * 0.7), 1.0 - exp(-dt * 10.0))
	rot.y += _sway.x
	rot.x += _sway.y
	# the kick: back into his shoulder and up, gone in a moment
	at.z += _kick * 0.03 * (1.0 - aim * 0.4)
	rot.x += _kick * 0.05 * (1.0 - aim * 0.5)
	_kick *= exp(-dt * 16.0)
	gun.transform = Transform3D(Basis.from_euler(rot), at)
	_change_mag(reload)
	ViewmodelKit.lay_arm(rarm, gun.transform * (rhand.transform * ViewmodelKit.wrist(-1.0, GRIP_R)), ELBOW_R)
	ViewmodelKit.lay_arm(larm, gun.transform * (lhand.transform * ViewmodelKit.wrist(1.0, FORE_R)), ELBOW_L)
	_flash_t -= dt
	flash.visible = _flash_t > 0.0
	light.light_energy = 2.5 if _flash_t > 0.0 else 0.0


## The magazine changed by his left hand, `u` of the way through (-1 not):
## off the handguard to the magazine, out of the well and down out of sight,
## a fresh one up from his pouch and pushed home with a slap, and back to the
## handguard.
func _change_mag(u: float) -> void:
	if u < 0.0:
		mag.transform = Transform3D(Basis.IDENTITY, _mag_seat)
		lhand.transform = _l_grip
		_seated = false
		return
	# the hand: on the magazine from 0.15 till 0.86
	var on := smoothstep(0.0, 0.15, u) * (1.0 - smoothstep(0.86, 1.0, u))
	# the magazine: out and down (0.12 .. 0.32), gone (to 0.58), up under
	# the well (to 0.76), and in (to 0.82)
	var d := 0.0
	if u < 0.32:
		d = smoothstep(0.12, 0.32, u)
	elif u < 0.58:
		d = 1.0
	elif u < 0.76:
		d = lerpf(1.0, 0.16, smoothstep(0.58, 0.76, u))
	elif u < 0.82:
		d = lerpf(0.16, 0.0, smoothstep(0.76, 0.82, u))
	# (straight down out of the well first, and only then away)
	var off := Vector3(MAG_OUT.x * d * d, MAG_OUT.y * d, MAG_OUT.z * d * d)
	var m := Transform3D(Basis.from_euler(Vector3(MAG_TIP * d * d, 0.0, 0.0)), _mag_seat + off)
	mag.transform = m
	lhand.transform = _l_grip.interpolate_with(m * _l_mag, on)
	if u >= 0.82 and not _seated:
		_seated = true
		_kick = maxf(_kick, 0.6)  # (the heel of his hand driving it home jolts the rifle)
