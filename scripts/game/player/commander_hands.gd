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
var reflex := false  # a reflex sight, whose lit mark is drawn on the glass (CommanderHud)
var mark := "ring"  # what's lit in it: "ring" (and a dot), "dot", "chevron"
var kit := PackedInt32Array()  # what he took from the barracks (Loadout)
var weapon := "rifle"
var quiet := false  # a suppressor: no flame at the muzzle to speak of, more smoke
var flare := 1.0  # how big its flash is (a brake's is bigger)
var lamp: SpotLight3D  # the torch on the rifle, if he has one
var laser := false
var rig: Node3D
var gun: Node3D
var flash: MeshInstance3D
var light: OmniLight3D
var trigger_arm: FirstPersonArms  # the arm on the grip (null on the simple rifle)
var support: FirstPersonArms  # the arm on the handguard, that changes the magazine (null on the simple rifle)
var dressed := false  # his sleeves are his own uniform's, not just his side's
var magazine: Node3D  # and the magazine it changes
var bolt: Node3D  # the bolt behind the port and the trigger, on a rifle that has them to move
var trigger: Node3D
var trigger_at := ViewmodelRifle.M4_TRIGGER  # where it turns
var interval: float = Gunplay.M4[0]  # between this rifle's rounds (s)
var stays_open := true  # an empty magazine holds the bolt back (not on an AKM)
var pulled := false  # his finger on the trigger
var empty := false  # the last round gone: the bolt stays back till a new magazine is in
var _since := 9.0  # since the last round (s)
var _pull := 0.0
var _racks := false  # (this change of magazine) the old one was empty, on a rifle whose bolt he has to draw himself
var _grips: FirstPersonArms.Hold  # how his trigger hand is on this one's grip
var _ready_grip: FirstPersonArms.Hold  # and with his first finger along the receiver, off the trigger
var _on_trigger := 0.0  # how far that finger is from the one to the other
var _hooked := 0.0  # and how far his hand is hooked over the bolt's handle instead
var _let_go := 0.0  # and how open it is on its way there and back
var _opened: FirstPersonArms.Hold
var _on_magazine: FirstPersonArms.Hold  # and his other on its magazine
var _drawn := 0.0  # how far back his hand holds it (0 to 1)
var holds: FirstPersonArms.Hold  # how that hand is on this rifle's handguard, or the grip under it
## How much higher he takes a shorter magazine (m).
const MAG_UP := {"mag_short": 0.045}
## The rifle's own springs: how far it is off where he holds it (back into his
## shoulder in metres, climb and twist in radians), and how fast it's going.
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _rounds := 0
var _breath := 0.0
var _seated := false  # (this change of magazine) the new one has gone home
var _flash_t := 0.0
var lean := 0.0  # -1 .. 1, how he's stepping sideways (right is positive), as the view eases it
## The clear glass of his sight: where its middle is on the rifle, and its edge
## about that (`_outline`).
var _glass_at := Vector3.ZERO
var _glass_edge := PackedVector2Array()
var _mag_up := 0.0
## The burning gas at the muzzle as it looks from behind (on black, to be added
## to what's there), and the smoke after it (white, as thick as its alpha).
var _flames: Array[Texture2D] = []
var _smokes: Array[Texture2D] = []
const BRASS := 8
const WISPS := 6
const WISP_LIFE := 0.9
var _port := ViewmodelRifle.AKM_PORT  # where the empty cases leave this rifle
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
## one: his sleeves are printed in its camouflage. `taken`: what he hung on it in
## the barracks (Loadout). `simple`: the plain rifle the browser's build has.
static func make(team: int, held: String, look: SkinnedRifleman = null, taken := PackedInt32Array(), simple := false) -> CommanderHands:
	var h := CommanderHands.new()
	h.name = "CommanderHands"
	h.kit = Loadout.clean(held, taken)
	h.weapon = held
	h._build(team, look, not simple and FirstPersonArms.has() and ViewmodelRifle.has(ViewmodelRifle.of(held)))
	return h


func _build(team: int, look: SkinnedRifleman, modelled: bool) -> void:
	rig = Node3D.new()
	rig.scale = Vector3.ONE * SCALE
	_flames = [Pictures.of("res://assets/vfx/gun/flash_0.png"), Pictures.of("res://assets/vfx/gun/flash_1.png"), Pictures.of("res://assets/vfx/gun/flash_2.png")]
	_smokes = [Pictures.of("res://assets/vfx/gun/smoke_0.png"), Pictures.of("res://assets/vfx/gun/smoke_1.png")]
	add_child(rig)
	gun = Node3D.new()
	rig.add_child(gun)
	var dark := Color(0.1, 0.1, 0.1)
	var fore := -0.3
	if modelled:
		_real_arms(team, look)
		if weapon == "ak":
			_real_akm()
		else:
			_real_carbine()
	elif weapon == "ak":
		SoldierModel.akm(gun, dark, Color(0.3, 0.2, 0.12))
		sight_y = 0.064  # the notch of the rear sight and the tip of the front post
		_iron_sights(dark)
		optic = false
		muzzle = Vector3(0.0, 0.0, -0.565)
		fore = -0.25
	else:
		SoldierModel.m4(gun, dark, dark, false)
	if not modelled:
		# the hands on it, and his sleeves going back to where his arms are:
		# the right on the grip, the left round the handguard
		var sleeve := Color(0.4, 0.38, 0.28) if team == 0 else Color(0.33, 0.35, 0.26)
		var glove := Color(0.16, 0.15, 0.13) if team == 0 else Color(0.22, 0.19, 0.15)
		_hand(Vector3(0.0, -0.085, 0.065), Vector3(0.13, -0.27, 0.36), sleeve, glove)
		_hand(Vector3(-0.012, -0.035, fore), Vector3(-0.2, -0.22, 0.02), sleeve, glove)
	for m in rig.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the muzzle flash: burning gas at the muzzle for a frame or two
	flash = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	flash.mesh = q
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_color = Color(1.5, 1.35, 1.15)  # (brighter than white: it's fire, seen against daylight)
	fm.albedo_texture = _flames[0]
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
	# (well ahead of the muzzle: right by it, it gilds the back of the sight and his cuff at every round)
	light.position = Vector3(0.0, 0.05, -1.3)
	add_child(light)
	_make_brass(ViewmodelCarbine.CASE_762 if weapon == "ak" else ViewmodelCarbine.CASE_556)
	_make_smoke()


## His own arms, their hands closed on the grip and the handguard.
func _real_arms(team: int, look: SkinnedRifleman) -> void:
	dressed = look != null
	var gloves := "tactical" if team == 0 else "work"
	trigger_arm = FirstPersonArms.make(gloves, false, look)
	support = FirstPersonArms.make(gloves, true, look)
	gun.add_child(trigger_arm)
	gun.add_child(support)
	var rifle := ViewmodelRifle.of(weapon)
	_grips = FirstPersonArms.hold(rifle + " grip")
	_ready_grip = FirstPersonArms.hold(rifle + " ready")
	_opened = FirstPersonArms.hold("open").mirrored()
	holds = FirstPersonArms.hold(rifle + " guard")
	_on_magazine = FirstPersonArms.hold(rifle + " magazine")
	trigger_arm.take(_ready_grip)
	support.take(holds)


## Prints his sleeves like his own uniform. His character is built over some
## frames as he drops in, and may only be there after his hands are.
func dress(look: SkinnedRifleman) -> void:
	dressed = true
	for arm: FirstPersonArms in [trigger_arm, support]:
		if arm != null:
			arm.dress(look)


## What he hung on it in the barracks, on the modelled rifle `rifle`: the sight
## he looks through and where his eye goes for it, what's on the muzzle, the
## grip his other hand is round, the torch.
func _fit(rifle: String, sights: Dictionary, muzzles: Dictionary, lamp_at: Vector3) -> void:
	for fitting: Array in ViewmodelRifle.fittings(weapon, kit):
		ViewmodelRifle.fit(gun, rifle, fitting[1])
	var through: Dictionary = sights[Loadout.pick_id(weapon, kit, "sight")]
	sight_y = through.eye
	aim_z = through.aim_z
	optic = through.get("optic", false)
	reflex = through.has("mark")
	if reflex:
		mark = through.mark
		var half: Vector2 = through.glass
		_glass_at = Vector3(0.0, sight_y, float(through.at))
		ViewmodelRifle.glass(gun, _glass_at, half * 2.04, through.get("round", false))
		_glass_edge = _outline(half, through.get("round", false))
	var on := Loadout.pick(weapon, kit, "muzzle")
	muzzle.z = muzzles.get(String(on.id), muzzle.z)
	quiet = on.get("quiet", false)
	flare = float(on.get("flash", 1.0)) * (0.3 if quiet else 1.0)
	var grip := Loadout.pick_id(weapon, kit, "grip")
	if grip != "none":
		holds = FirstPersonArms.hold(rifle + " " + grip)
	_mag_up = MAG_UP.get(Loadout.pick_id(weapon, kit, "magazine"), 0.0)
	laser = Loadout.has(weapon, kit, "laser")
	if Loadout.has(weapon, kit, "light"):
		lamp = SpotLight3D.new()
		lamp.light_color = Color(1.0, 0.95, 0.86)
		lamp.light_energy = 14.0
		lamp.spot_range = 60.0
		lamp.spot_angle = 17.0
		lamp.spot_angle_attenuation = 1.6
		lamp.spot_attenuation = 0.7
		lamp.shadow_enabled = true
		lamp.light_volumetric_fog_energy = 0.6
		lamp.visible = false
		# (ahead of everything he holds, or his own barrel and hand stand in its beam)
		lamp.position = Vector3(lamp_at.x * SCALE, -0.06, -0.45)
		add_child(lamp)


## The edge of a sight's clear glass as the eye behind it sees it, about its
## middle: a round tube, or a window with its corners taken off.
static func _outline(half: Vector2, tube: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var d := Vector2(cos(a), sin(a))
		if tube:
			out.append(d * half.x)
			continue
		# (a circle at each corner: the square's own outline a quarter rounded)
		var r := half.y * 0.25
		out.append(Vector2(signf(d.x) * (half.x - r), signf(d.y) * (half.y - r)) + d * r)
	return out


## Torch on or off. False if he hasn't one.
func switch_lamp() -> bool:
	if lamp == null:
		return false
	lamp.visible = not lamp.visible
	return true


## The M4 as its owner sees it (ViewmodelRifle), its holographic sight at the
## height his eye comes to.
func _real_carbine() -> void:
	var parts := ViewmodelRifle.add(gun, "m4", Loadout.pick_id(weapon, kit, "magazine"))
	bolt = parts["bolt"]
	trigger = parts["trigger"]
	magazine = parts["magazine"]
	_port = ViewmodelRifle.M4_PORT
	muzzle = ViewmodelRifle.M4_MUZZLE
	_real_poses()
	_fit("m4", ViewmodelRifle.M4_SIGHTS, ViewmodelRifle.M4_MUZZLES, ViewmodelRifle.M4_LAMP)


## The AKM in the character's hands: its grip under the trigger hand, its lower
## handguard in the other.
func _real_akm() -> void:
	var parts := ViewmodelRifle.add(gun, "akm", Loadout.pick_id(weapon, kit, "magazine"))
	bolt = parts["bolt"]
	trigger = parts["trigger"]
	magazine = parts["magazine"]
	trigger_at = ViewmodelRifle.AKM_TRIGGER
	interval = Gunplay.AKM[0]
	stays_open = false
	muzzle = ViewmodelRifle.AKM_MUZZLE
	_real_poses()
	_fit("akm", ViewmodelRifle.AKM_SIGHTS, ViewmodelRifle.AKM_MUZZLES, ViewmodelRifle.AKM_LAMP)


## How the character's arms carry a rifle, kept so the cut ends of his sleeves
## (at the elbows) stay below the edge of the view: low at his right hip, turned
## in so the receiver shows its side and the muzzle is on the middle of the
## view; across him and low to run; brought up in front of him, muzzle high and
## the magazine toward his other hand, to change it; thrust out for a stroke with the butt.
func _real_poses() -> void:
	hip_pose = [Vector3(0.15, -0.31, -0.38), Vector3(0.05, 0.2, -0.06)]
	sprint_pose = [Vector3(0.21, -0.37, -0.40), Vector3(-0.3, 0.45, 0.25)]
	reload_dip = [Vector3(-0.07, 0.1, -0.05), Vector3(0.3, 0.12, -0.5)]
	jab_pose = [Vector3(0.03, -0.06, -0.12), Vector3(-0.05, 0.05, 0.15)]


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
func _make_brass(outline: Array) -> void:
	var case := ViewmodelCarbine.case(outline)
	var m := ViewmodelCarbine.brass()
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
	for i in WISPS:
		var mi := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.12, 0.12)
		mi.mesh = quad
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _smokes[i % _smokes.size()]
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
		_wisps[_wisp_i].rotation.z = _rounds * 2.1 + _wisp_i * 1.3
	for i in WISPS:
		if _wisp_t[i] > WISP_LIFE:
			_wisps[i].visible = false
			continue
		_wisp_t[i] += dt
		var u := _wisp_t[i] / WISP_LIFE
		_wisps[i].visible = u < 1.0
		_wisps[i].position += Vector3(sin(_breath * 3.0 + i) * 0.03, 0.16, -0.02) * dt
		_wisps[i].scale = Vector3.ONE * (0.35 + u * 1.3)
		(_wisps[i].material_override as StandardMaterial3D).albedo_color = Color(0.72, 0.72, 0.72, 0.2 * minf(u * 6.0, 1.0) * (1.0 - u))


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
	_since = 0.0
	var off := sin(float(_rounds) * 2.4)
	_kick_v += Vector3(1.5, 1.7 + 0.35 * sin(float(_rounds) * 4.1), off * 1.5) * jump
	_flash_t = 0.035
	_heat = minf(1.0, _heat + (0.16 if quiet else 0.09))
	flash.rotation.z = fmod(flash.rotation.z + 1.3, TAU)
	flash.scale = Vector3.ONE * (0.85 + 0.3 * absf(off)) * lerpf(1.0, 0.42, aim) * flare
	(flash.material_override as StandardMaterial3D).albedo_texture = _flames[_rounds % _flames.size()]
	_brass_i = (_brass_i + 1) % BRASS
	var out := _brass[_brass_i]
	out.transform = gun.transform * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _port)
	_brass_v[_brass_i] = gun.transform.basis * Vector3(2.3 + 0.3 * off, 1.3 + 0.25 * cos(float(_rounds) * 1.9), -3.0)
	_brass_t[_brass_i] = 0.55


## The rifle's weight in his arms: it lags as he sets off, carries on as he
## stops or steps the other way, floats at the top of a jump and sinks as he
## lands. A spring pulls it back to where he holds it.
const HEFT_SPRING := 150.0
const HEFT_DAMP := 15.0
const HEFT_SHARE := 0.14  # how much of a change of his speed it's left behind by
const HEFT_MOST := 0.045  # and the furthest it gets (m)
var _heft := Vector3.ZERO
var _heft_v := Vector3.ZERO
var _going := Vector3.INF
var _rough := Vector3.ZERO


## Tells it how he's going this frame, `v` in the way he's looking (right, up,
## back, m/s). Called before pose().
func weigh(dt: float, v: Vector3) -> void:
	if dt <= 0.0:
		return
	if _going == Vector3.INF:
		_going = v
		_rough = v
	# (his place moves on some frames and not on others, so his speed read off
	# it flickers: smoothed twice, or the rifle would shiver with it)
	var k := 1.0 - exp(-dt * 32.0)
	_rough = _rough.lerp(v, k)
	var now := _going.lerp(_rough, k)
	_heft_v -= (now - _going).limit_length(3.0) * Vector3(HEFT_SHARE, HEFT_SHARE * 1.7, HEFT_SHARE)  # (a jump throws it about most)
	_going = now
	var steps := ceili(dt / 0.008)
	for i in steps:
		var h := minf(dt, 0.1) / steps
		_heft_v += (-_heft * HEFT_SPRING - _heft_v * HEFT_DAMP) * h
		_heft += _heft_v * h
	_heft = _heft.limit_length(HEFT_MOST)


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
		# (while his other hand is down at his pouches the rifle isn't held
		# still for it: tipped up to see into the well, and settling back)
		var seek := smoothstep(0.22, 0.38, reload) * (1.0 - smoothstep(0.44, 0.62, reload))
		at += Vector3(-0.006, 0.014, 0.012) * seek
		rot += Vector3(0.07, 0.035, 0.11) * seek
		if _racks:
			var over := smoothstep(0.64, 0.74, reload) * (1.0 - smoothstep(0.89, 1.0, reload))
			# (what the magazine turned it by, it keeps till the bolt is home)
			at += reload_dip[0] * (over - dip) * over + RACK_ROLL[0] * over
			rot += reload_dip[1] * (over - dip) * over + RACK_ROLL[1] * over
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
	rot.x += _kick.y * (1.0 - aim * 0.4)
	rot.z += _kick.z * (1.0 - aim * 0.5)
	# its weight, as he sets off, stops, jumps and lands: hardly any of it at
	# his eye, where his cheek and shoulder hold it to him
	var loose := 1.0 - aim * 0.88
	at += _heft * loose
	rot += Vector3(_heft.y * 1.8, -_heft.x * 0.8, -_heft.x * 1.6) * loose
	# leaning into a side-step, his rifle with him
	rot.z -= lean * 0.045 * (1.0 - aim * 0.75)
	at.x -= lean * 0.008 * (1.0 - aim)
	gun.transform = Transform3D(Basis.from_euler(rot), at)
	var lit := _flash_t > 0.0  # (one frame of it at least, however slow the frames)
	_flash_t -= dt
	flash.visible = lit
	_work(dt, reload, aim)
	_loose(dt)
	light.light_energy = lerpf(2.2, 0.25, aim) * (0.0 if quiet else flare) if lit else 0.0


const ON_TRIGGER := 0.7  # how long after a round his finger stays there (s)


## The rifle's own works, this frame: the bolt thrown back by each round and
## held there by an empty magazine till the slap at its catch lets it go
## (`CHANGE`), and the trigger under his finger.
func _work(dt: float, reload: float, aim: float) -> void:
	_since += dt
	if bolt != null:
		var back := ViewmodelRifle.bolt_at(_since, interval)
		if empty and stays_open and reload < CATCH:
			back = maxf(back, smoothstep(0.0, 0.02, _since))
		bolt.position.z = maxf(back * ViewmodelRifle.BOLT_BACK, _drawn * RACK_BACK)
	if trigger != null:
		_pull = move_toward(_pull, 1.0 if pulled else 0.0, dt / 0.04)
		var turn := Basis(Vector3.RIGHT, -_pull * ViewmodelRifle.TRIGGER_PULL)
		trigger.transform = Transform3D(turn, trigger_at - turn * trigger_at)
		if trigger_arm != null:
			# (it stays on the trigger while he aims, and a moment after a burst)
			var wanted := reload < 0.0 and (pulled or aim > 0.4 or _since < ON_TRIGGER)
			_on_trigger = move_toward(_on_trigger, 1.0 if wanted else 0.0, dt / (0.05 if pulled else 0.16))
			var one := _ready_grip.toward(_grips, smoothstep(0.0, 1.0, _on_trigger))
			if _hooked > 0.0:
				one = one.toward(FirstPersonArms.hold("akm bolt"), _hooked)
			if _let_go > 0.0:
				one = one.toward(_opened, _let_go)
			trigger_arm.bend(one, _pull * _on_trigger)


## The edge of the sight's glass where the rifle is this frame, in the world.
func glass() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in _glass_edge:
		out.append(gun.global_transform * (_glass_at + Vector3(p.x, p.y, 0.0)))
	return out


## Its way through a change of magazine: [how far through, how far off the
## magazine's place, how much of the way there from the handguard, how open the
## hand is]. Down and away with the old one, up with the next, a push to seat
## it, a slap at the bolt catch above, and back.
const CHANGE := [
	[0.0, Vector3.ZERO, 0.0, 0.0],
	[0.09, Vector3(-0.03, -0.01, 0.0), 0.5, 0.85],
	[0.17, Vector3.ZERO, 1.0, 0.0],
	[0.22, Vector3(0.0, -0.07, -0.01), 1.0, 0.0],
	[0.36, Vector3(-0.1, -0.42, 0.06), 1.0, 0.0],
	[0.46, Vector3(-0.1, -0.44, 0.06), 1.0, 0.0],
	[0.6, Vector3(0.0, -0.09, -0.012), 1.0, 0.0],
	[0.67, Vector3.ZERO, 1.0, 0.0],
	[0.7, Vector3.ZERO, 1.0, 0.1],
	[0.79, Vector3(-0.025, 0.07, 0.02), 1.0, 0.9],
	[0.88, Vector3(-0.03, -0.01, 0.0), 0.6, 0.8],
	[1.0, Vector3.ZERO, 0.0, 0.0],
]
## And the end of it on a rifle with no catch to slap (the AKM): straight back
## to the handguard, to hold the rifle while the other hand draws the bolt.
const NO_CATCH := [
	[0.7, Vector3.ZERO, 1.0, 0.1],
	[0.74, Vector3(-0.03, -0.02, 0.0), 0.85, 0.85],
	[0.79, Vector3(-0.025, -0.02, 0.0), 0.25, 0.7],
	[0.83, Vector3.ZERO, 0.0, 0.0],
	[1.0, Vector3.ZERO, 0.0, 0.0],
]
const TAKEN := 0.17  # when he has hold of the old magazine
const HOME := 0.67  # and when the new one is in
const CATCH := 0.79  # and when he lets the bolt go on it


## His other hand and the magazine, `reload` of the way through changing it
## (-1: he isn't).
func _change_magazine(reload: float) -> void:
	if support == null:
		return
	magazine.transform = Transform3D.IDENTITY
	if not stays_open:
		_rack(reload)
	if reload < 0.0:
		support.take(holds)
		_seated = false
		return
	support.transform = _change_at(reload)
	support.bend(_fingers_at(reload))
	if reload > TAKEN and reload < HOME:
		magazine.transform = support.transform * _magazine_hand().affine_inverse()
	elif reload >= HOME and not _seated:
		# (the heel of his hand sends it home: the rifle jumps)
		_seated = true
		_kick_v += Vector3(0.0, 0.5, 0.35)


## The AKM's bolt doesn't wait for a new magazine as the M4's does: after an
## empty one the rifle is rolled over to show its right side, and his trigger
## hand opens, comes off the grip and round outside the rifle to the bolt's
## handle, draws it back, lets it fly and goes back the same way. [How far
## through, how far off its place on the handle, how much of the way there from
## the grip, how far his fingers are hooked for it, how far back the bolt is
## held, how open his hand is].
const RACK := [
	[0.65, Vector3.ZERO, 0.0, 0.0, 0.0, 0.0],
	[0.69, Vector3(0.045, -0.01, 0.035), 0.0, 0.0, 0.0, 1.0],
	[0.74, Vector3(0.075, 0.0, 0.03), 0.6, 0.6, 0.0, 0.5],
	[0.78, Vector3(0.012, 0.0, -0.022), 1.0, 0.9, 0.0, 0.1],
	[0.795, Vector3.ZERO, 1.0, 1.0, 0.0, 0.0],
	[0.805, Vector3.ZERO, 1.0, 1.0, 0.0, 0.0],
	[0.86, Vector3(0.0, 0.0, RACK_BACK), 1.0, 1.0, 1.0, 0.0],
	[0.875, Vector3(0.025, 0.004, RACK_BACK + 0.016), 1.0, 0.9, 0.0, 0.2],
	[0.92, Vector3(0.07, -0.01, 0.05), 0.35, 0.3, 0.0, 0.7],
	[0.955, Vector3(0.03, -0.005, 0.025), 0.0, 0.0, 0.0, 0.8],
	[0.985, Vector3.ZERO, 0.0, 0.0, 0.0, 0.0],
]
const RACK_BACK := 0.075
## How the rifle is turned for it, off where he holds it to change the
## magazine: [how far it's moved, how far it's turned].
const RACK_ROLL := [Vector3(-0.03, -0.03, 0.0), Vector3(-0.12, 0.12, 0.85)]


func _rack(reload: float) -> void:
	if reload < 0.0:
		_racks = false
	elif empty:
		_racks = true
	_drawn = 0.0
	_hooked = 0.0
	_let_go = 0.0
	trigger_arm.transform = _grips.at
	if not _racks or reload <= float(RACK[0][0]) or reload >= float(RACK[-1][0]):
		return
	var i := 1
	while reload > float(RACK[i][0]):
		i += 1
	var u := smoothstep(float(RACK[i - 1][0]), float(RACK[i][0]), reload)
	_drawn = lerpf(RACK[i - 1][4], RACK[i][4], u)
	_hooked = lerpf(RACK[i - 1][3], RACK[i][3], u)
	_let_go = lerpf(RACK[i - 1][5], RACK[i][5], u)
	var hook := FirstPersonArms.hold("akm bolt")
	trigger_arm.transform = _between(_grips.at, hook.at, lerpf(RACK[i - 1][2], RACK[i][2], u), (RACK[i - 1][1] as Vector3).lerp(RACK[i][1], u))


## A hand `much` of the way from one place to another, `off` it: the hollow of
## its palm goes straight there, the hand turning about it as it goes.
static func _between(from: Transform3D, to: Transform3D, much: float, off := Vector3.ZERO) -> Transform3D:
	var turn := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), much))
	var palm := (from * FirstPersonArms.PALM).lerp(to * FirstPersonArms.PALM, much) + off
	return Transform3D(turn, palm - turn * FirstPersonArms.PALM)


## The two steps of its way it's between that far through, and how far from the
## one to the other.
func _change_step(reload: float) -> Array:
	var way: Array = CHANGE
	if not stays_open and reload > float(NO_CATCH[0][0]):
		way = NO_CATCH
	var i := 1
	while i < way.size() - 1 and reload > float(way[i][0]):
		i += 1
	return [way[i - 1], way[i], smoothstep(float(way[i - 1][0]), float(way[i][0]), reload)]


## Where his other hand is that far through.
func _change_at(reload: float) -> Transform3D:
	var now := _change_step(reload)
	var u: float = now[2]
	return _between(holds.at, _magazine_hand(), lerpf(now[0][2], now[1][2], u), (now[0][1] as Vector3).lerp(now[1][1], u))


## And how its fingers are: they open as it leaves one thing and close on the next.
func _fingers_at(reload: float) -> FirstPersonArms.Hold:
	var now := _change_step(reload)
	var u: float = now[2]
	var one := holds.toward(_on_magazine, lerpf(now[0][2], now[1][2], u))
	return one.toward(FirstPersonArms.hold("open"), lerpf(now[0][3], now[1][3], u))


## Where his hand is on this rifle's magazine.
func _magazine_hand() -> Transform3D:
	return _on_magazine.at.translated(Vector3(0.0, _mag_up, 0.0))
