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
const FOCUS := preload("res://scripts/shaders/near_focus.gdshader")
const NEAR := 0.01

## Poses in the camera's frame, at full size: [where the gun's grip is, its turn
## (pitch, yaw, roll)]. Forward is -z. The aimed pose is worked out from the
## height of the sight (`sight_y`), to put it on the line of the lens.
const HIP := [Vector3(0.2, -0.235, -0.56), Vector3(0.0, 0.06, 0.0)]
const SPRINT := [Vector3(0.08, -0.25, -0.34), Vector3(-0.42, 0.8, 0.3)]
const AIM_Z := -0.13  # the grip this far ahead of the eye when aimed: the stock in his shoulder
const RELOAD_DIP := [Vector3(-0.02, -0.08, 0.04), Vector3(0.45, -0.25, 0.55)]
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
var lowered_pose: Array = LOWERED
var gone_at := 0.64  # how far down (`lowered`) the last of it leaves the picture
## A magnified optic (the M4's ACOG): looking through it the view is the
## scope's picture (`CommanderView.scoped`), not the back of its body.
var optic := true
var magnified := 0.27  # how much of the view fills its eyepiece: 4x is about a quarter (the picture the scope makes)
var muzzle := Vector3(0.0, 0.02, -0.52)
var eyepiece := 0.0  # where the glass of its eyepiece is along the rifle (ScopeView)
var sight := {}  # the sight on it, as it's made (ViewmodelRifle.sights)
var reflex := false  # a reflex sight, whose lit mark is drawn on the glass (CommanderHud)
var mark := "ring"  # what's lit in it: "ring" (and a dot), "dot", "chevron"; or the wires of an optic: "acog", "pso", "mils"
var kit := PackedInt32Array()  # what he took from the barracks (Loadout)
var weapon := "rifle"  # his side's rifle, by which his kit is read
var carried := "rifle"  # and what he has in his hands
var pump: PumpGun  # the shotgun's works, if that's what it is
var change: RifleReload  # and how he changes a rifle's magazine (null on the simple rifle)
var pistol: PistolWorks  # the same, if it's his pistol: its slide too
var look_over: WeaponLook  # and a look at what he's carrying
var signals := HandSignal.new()  # and what he tells the others with his free hand
var first: FirstRaise  # and how it first comes up (null on the pistol)
var reload_time := 2.0  # how long the change he's at takes him (s)
var quiet := false  # a suppressor: no flame at the muzzle to speak of, more smoke
var flare := 1.0  # how big its flash is (a brake's is bigger)
var lamp: SpotLight3D  # the torch on the rifle, if he has one
var laser := false
var _focus: MeshInstance3D  # what puts it all out of focus at his eye
var rig: Node3D
var gun: Node3D
var flash: MuzzleBlast  # what comes out of it at each round, at the muzzle
var light: OmniLight3D
var trigger_arm: FirstPersonArms  # the arm on the grip (null on the simple rifle)
var support: FirstPersonArms  # the arm on the handguard, that changes the magazine (null on the simple rifle)
var dressed := false  # his sleeves are his own uniform's, not just his side's
var magazine: Node3D  # and the magazine it changes
var handle: Node3D  # the M4's charging handle
var bolt: Node3D  # the bolt behind the port and the trigger, on a rifle that has them to move
var trigger: Node3D
var trigger_at := ViewmodelRifle.M4_TRIGGER  # where it turns
var interval: float = Gunplay.M4[0]  # between this rifle's rounds (s)
var stays_open := true  # an empty magazine holds the bolt back (not on an AKM)
var pulled := false  # his finger on the trigger
var empty := false  # the last round gone: the bolt stays back till a new magazine is in
var _since := 9.0  # since the last round (s)
var _pull := 0.0
var _grips: FirstPersonArms.Hold  # how his trigger hand is on this one's grip
var _ready_grip: FirstPersonArms.Hold  # and with his first finger along the receiver, off the trigger
var _on_trigger := 0.0  # how far that finger is from the one to the other
var _opened: FirstPersonArms.Hold
var on_magazine: FirstPersonArms.Hold  # and his other on its magazine
var holds: FirstPersonArms.Hold  # how that hand is on this rifle's handguard, or the grip under it
## How much higher he takes a shorter magazine (m).
const MAG_UP := {"mag_short": 0.045}
const MAG_UP_M110 := {"mag_short": 0.03}
## The rifle's own springs: how far it is off where he holds it (back into his
## shoulder in metres, climb and twist in radians), and how fast it's going.
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _rounds := 0
var _breath := 0.0
var lean := 0.0  # -1 .. 1, how he's stepping sideways (right is positive), as the view eases it
## The clear glass of his sight: where its middle is on the rifle, and its edge
## about that (`_outline`).
var _glass_at := Vector3.ZERO
var _glass_edge := PackedVector2Array()
var _mag_up := 0.0
var _port := ViewmodelRifle.AKM_PORT  # where the empty cases leave this rifle
var _sway := Vector2.ZERO  # the rifle lagging the turn of his head (rad)
var lowered := 0.0  # 0 .. 1, the rifle dropped out of the way (`LOWERED`), as the view eases it
var strike := -1.0  # how long into a blow with it he is (s; -1: he isn't): ButtStroke
var crawling := 0.0  # 0 .. 1, hauling himself along on his elbows with it (WeaponSwing), as the view eases it
var sliding := 0.0  # and down on his hip in a slide
var cramped := 0.0  # 0 .. 1, how much too close he is to a wall to hold it out in front of him
var _levelled := 0.0  # 0 .. 1, pointing it all the same: he's firing or aiming
var _seated := false  # up at his eye and in his shoulder
var over := -1.0  # and into going over a wall with a hand on it (WallHand)


## The hands for a commander of `team` carrying `weapon` (a unit's weapon key:
## "rifle" for the M4, "ak"). `look`, his character on the field, if he wears
## one: his sleeves are printed in its camouflage. `taken`: what he hung on it in
## the barracks (Loadout). `simple`: the plain rifle the browser's build has.
static func make(team: int, held: String, look: SkinnedRifleman = null, taken := PackedInt32Array(), simple := false) -> CommanderHands:
	var h := CommanderHands.new()
	h.name = "CommanderHands"
	h.kit = Loadout.clean(held, taken)
	h.weapon = held
	h.carried = Loadout.carried(held, h.kit)
	h._build(team, look, not simple and FirstPersonArms.has() and ViewmodelRifle.has(ViewmodelRifle.of(h.carried)))
	return h


## His other pair: the same hands on the pistol from his hip (Sidearm).
static func make_sidearm(team: int, held: String, look: SkinnedRifleman = null) -> CommanderHands:
	var h := CommanderHands.new()
	h.name = "SidearmHands"
	h.kit = Loadout.issued()
	h.weapon = held
	h.carried = "pistol"
	h._build(team, look, FirstPersonArms.has() and ViewmodelRifle.has("pistol"))
	return h


func _build(team: int, look: SkinnedRifleman, modelled: bool) -> void:
	rig = Node3D.new()
	rig.scale = Vector3.ONE * SCALE
	add_child(rig)
	gun = Node3D.new()
	rig.add_child(gun)
	var dark := Color(0.1, 0.1, 0.1)
	var fore := -0.3
	if modelled:
		_real_arms(team, look)
		if carried == "shotgun":
			_real_shotgun()
		elif carried == "pistol":
			_real_pistol()
		elif like_ak():
			_real_akm()
		else:
			_real_carbine()
	elif carried == "pistol":
		_plain_pistol(dark)
		fore = 0.0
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
	NearLight.take(rig)
	# what comes out of it at each round: flame, smoke and the empty case
	flash = MuzzleBlast.new()
	flash.position = muzzle
	flash.quiet = quiet
	flash.flare = flare
	flash.slots = 3.0 if carried == "ak" or pump != null else 5.0
	gun.add_child(flash)
	var cases := ViewmodelCarbine.CASE_762 if weapon == "ak" else ViewmodelCarbine.CASE_556
	if carried in ["m110", "svd"]:
		cases = ViewmodelCarbine.CASE_LONG
	elif carried == "pistol":
		cases = ViewmodelCarbine.CASE_9
	elif pump != null:
		cases = ViewmodelCarbine.SLUG_12 if Loadout.pick_id(weapon, kit, "magazine") == "slug" else ViewmodelCarbine.BUCK_12
	flash.build(rig, cases)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.45)
	light.omni_range = 5.0
	light.light_energy = 0.0
	light.shadow_enabled = false
	# (well ahead of the muzzle: right by it, it gilds the back of the sight and his cuff at every round)
	light.position = Vector3(0.0, 0.05, -1.3)
	add_child(light)


## His own arms, their hands closed on the grip and the handguard.
func _real_arms(team: int, look: SkinnedRifleman) -> void:
	dressed = look != null
	var gloves := "tactical" if team == 0 else "work"
	trigger_arm = FirstPersonArms.make(gloves, false, look)
	support = FirstPersonArms.make(gloves, true, look)
	gun.add_child(trigger_arm)
	gun.add_child(support)
	var rifle := ViewmodelRifle.like(ViewmodelRifle.of(carried))
	_grips = FirstPersonArms.hold(rifle + " grip")
	_ready_grip = FirstPersonArms.hold(rifle + " ready")
	_opened = FirstPersonArms.hold("open").mirrored()
	holds = FirstPersonArms.hold(rifle + " guard")
	on_magazine = FirstPersonArms.hold("shell" if carried == "shotgun" else ViewmodelRifle.of(carried) + " magazine")
	trigger_arm.take(_ready_grip)
	support.take(holds)
	look_over = WeaponLook.new(self)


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
	reflex = through.has("glass")
	mark = through.get("mark", mark)
	magnified = through.get("zoom", magnified)
	sight = through
	eyepiece = float(through.at)
	if reflex:
		var half: Vector2 = through.glass
		_glass_at = Vector3(0.0, sight_y, float(through.at))
		ViewmodelRifle.glass(gun, _glass_at, half * 2.04, through.get("round", false))
		_glass_edge = _outline(half, through.get("round", false))
	var on := Loadout.pick(weapon, kit, "muzzle")
	muzzle.z = muzzles.get(String(on.id), muzzle.z)
	quiet = on.get("quiet", false)
	flare = float(on.get("flash", 1.0)) * (0.3 if quiet else 1.0)
	var grip := Loadout.pick_id(weapon, kit, "grip")
	if grip != "none" and pump == null and rifle != "shotgun":
		holds = FirstPersonArms.hold(ViewmodelRifle.like(rifle) + " " + grip)
	_mag_up = (MAG_UP_M110 if carried == "m110" else MAG_UP).get(Loadout.pick_id(weapon, kit, "magazine"), 0.0)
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


## Is it one of the AKM's kind: a handle on its bolt, a magazine that rocks in?
func like_ak() -> bool:
	return weapon == "ak"


## The M4 as its owner sees it (ViewmodelRifle), its holographic sight at the
## height his eye comes to; or the M110, its big brother.
func _real_carbine() -> void:
	var heavy := carried == "m110"
	var own := ViewmodelRifle.of(carried)
	var parts := ViewmodelRifle.add(gun, own, Loadout.pick_id(weapon, kit, "magazine"))
	bolt = parts["bolt"]
	trigger = parts["trigger"]
	magazine = parts["magazine"]
	handle = parts["handle"]
	_port = ViewmodelRifle.M110_PORT if heavy else ViewmodelRifle.M4_PORT
	muzzle = ViewmodelRifle.muzzle_of(carried)
	_real_poses()
	_fit(own, ViewmodelRifle.M4_SIGHTS, ViewmodelRifle.M110_MUZZLES if heavy else ViewmodelRifle.M4_MUZZLES, ViewmodelRifle.M4_LAMP)
	if heavy:
		_long_rifle(Gunplay.M110[0])
	change = RifleReload.new(self, false)
	first = FirstRaise.new(self)


## The AKM in the character's hands: its grip under the trigger hand, its lower
## handguard in the other; or the SVD, held the same.
func _real_akm() -> void:
	var heavy := carried == "svd"
	var own := ViewmodelRifle.of(carried)
	var parts := ViewmodelRifle.add(gun, own, Loadout.pick_id(weapon, kit, "magazine"))
	bolt = parts["bolt"]
	trigger = parts["trigger"]
	magazine = parts["magazine"]
	trigger_at = ViewmodelRifle.AKM_TRIGGER
	interval = Gunplay.AKM[0]
	stays_open = heavy  # (the SVD's bolt waits on an empty magazine; the AKM's never does)
	if heavy:
		_port = ViewmodelRifle.SVD_PORT
	muzzle = ViewmodelRifle.muzzle_of(carried)
	_real_poses()
	_fit(own, ViewmodelRifle.AKM_SIGHTS, ViewmodelRifle.SVD_MUZZLES if heavy else ViewmodelRifle.AKM_MUZZLES, ViewmodelRifle.AKM_LAMP)
	if heavy:
		_long_rifle(Gunplay.SVD[0])
	change = RifleReload.new(self, true)
	first = FirstRaise.new(self)


## A marksman's rifle: a round at a time, a bigger flash, and held in a little
## closer, as it's so much longer.
func _long_rifle(every: float) -> void:
	interval = every
	flare *= 1.2
	hip_pose = [Vector3(0.155, -0.305, -0.33), Vector3(0.05, 0.19, -0.07)]


## The pump shotgun: his other hand on the pump, a ring to look through.
func _real_shotgun() -> void:
	var parts := ViewmodelRifle.add(gun, "shotgun")
	bolt = parts["bolt"]
	trigger = parts["trigger"]
	trigger_at = ViewmodelRifle.SHOTGUN_TRIGGER
	interval = Gunplay.SHOTGUN[0]
	_port = ViewmodelRifle.SHOTGUN_PORT
	muzzle = ViewmodelRifle.SHOTGUN_MUZZLE
	_real_poses()
	_fit("shotgun", ViewmodelRifle.SHOTGUN_SIGHTS, {}, Vector3.ZERO)
	flare = 1.25
	# (a longer gun with nothing hung under it: held in closer, or it's all barrel)
	hip_pose = [Vector3(0.145, -0.285, -0.32), Vector3(0.05, 0.17, -0.08)]
	pump = PumpGun.new(self, parts, Loadout.pick_id(weapon, kit, "magazine") == "slug")
	first = FirstRaise.new(self)


## The pistol in both fists, out in front of him.
func _real_pistol() -> void:
	var parts := ViewmodelRifle.add(gun, "pistol")
	trigger = parts["trigger"]
	trigger_at = ViewmodelRifle.PISTOL_TRIGGER
	magazine = parts["magazine"]
	interval = Gunplay.PISTOL[0]
	_port = ViewmodelRifle.PISTOL_PORT
	muzzle = ViewmodelRifle.PISTOL_MUZZLE
	optic = false
	sight_y = ViewmodelRifle.PISTOL_SIGHT.y
	flare = 0.6
	_pistol_poses()
	pistol = PistolWorks.new(self, parts)
	change = pistol


func _pistol_poses() -> void:
	aim_z = -0.36
	hip_pose = [Vector3(0.082, -0.182, -0.4), Vector3(0.03, 0.07, -0.04)]
	sprint_pose = [Vector3(0.12, -0.23, -0.3), Vector3(0.75, 0.3, 0.12)]
	# (it comes out of its holster muzzle up and tipped over to his left, and levels off)
	lowered_pose = [Vector3(0.15, -0.34, -0.25), Vector3(1.25, 0.45, 0.5)]
	gone_at = 0.86


## And a plain one, for the build that leaves the modelled guns out.
func _plain_pistol(dark: Color) -> void:
	var steel := Res.mat(dark)
	Res.mi(gun, Res.box(Vector3(0.028, 0.024, 0.2)), steel, Vector3(0.0, 0.061, -0.05), Vector3.ZERO, false)
	Res.mi(gun, Res.box(Vector3(0.028, 0.1, 0.045)), steel, Vector3(0.0, 0.0, 0.03), Vector3(0.3, 0.0, 0.0), false)
	Res.mi(gun, Res.box(Vector3(0.003, 0.006, 0.006)), steel, Vector3(0.0, 0.076, -0.132), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		Res.mi(gun, Res.box(Vector3(0.007, 0.006, 0.006)), steel, Vector3(side * 0.0056, 0.076, 0.035), Vector3.ZERO, false)
	optic = false
	sight_y = 0.079
	muzzle = ViewmodelRifle.PISTOL_MUZZLE
	flare = 0.6
	_pistol_poses()


## How the character's arms carry a rifle, kept so the cut ends of his sleeves
## (at the elbows) stay below the edge of the view: low at his right hip, turned
## in so the receiver shows its side and the muzzle is on the middle of the
## view; up across his chest to run, muzzle high to his left (WeaponSwing
## swings it from there).
func _real_poses() -> void:
	hip_pose = [Vector3(0.15, -0.31, -0.38), Vector3(0.05, 0.2, -0.06)]
	sprint_pose = [Vector3(0.135, -0.245, -0.35), Vector3(0.2, 0.85, 0.14)]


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


## Stiff and nearly dead: the rifle snaps back and is home again before the
## next round, so a burst is a string of blows and not one long wobble.
const KICK_SPRING := Vector3(1150.0, 820.0, 560.0)
const KICK_DAMP := Vector3(44.0, 34.0, 27.0)
const HIP_KICK := 1.7  # held only by his hands it jumps this much more than with his cheek and shoulder to it


## A round has gone: the kick, the flash, the empty case out of the side. Each
## goes a little differently, or a burst would look like a machine shaking.
## `jump`: how hard this rifle kicks; `aim`: how far up to his eye it is.
func fired(jump := 1.0, aim := 0.0) -> void:
	_rounds += 1
	_since = 0.0
	var off := sin(float(_rounds) * 2.4)
	_kick_v += Vector3(1.5, 1.7 + 0.35 * sin(float(_rounds) * 4.1), off * 1.5) * jump * lerpf(HIP_KICK, 1.0, aim)
	flash.fired(aim, eye(), gun.transform)
	if pump != null:
		pump.fired()  # (its empty comes out as he hauls the pump back)
	else:
		throw_case()


## The empty out of the port, from the rifle as it is now.
func throw_case() -> void:
	flash.throw_case(eye(), gun.transform, _port, 0.62 if pump != null else 1.0)


## Its works begin a turn with no round gone (PumpGun.rack).
func worked() -> void:
	_since = 0.0


## A knock to the rifle from his own hands: back, up and round (m/s, rad/s).
func jolt(by: Vector3) -> void:
	_kick_v += by


## His eye in the world: the rifle's frame at full size, for what leaves the rifle.
func eye() -> Transform3D:
	return global_transform.orthonormalized() if is_inside_tree() else Transform3D.IDENTITY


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


## Too close to a wall to hold it out: [moved, turned].
const CRAMPED := [Vector3(0.015, -0.055, 0.15), Vector3(0.95, 0.12, 0.2)]


## How far out in front of his eyes the muzzle reaches when he holds it level (m).
func reach() -> float:
	return -hip_pose[0].z - muzzle.z


## How much a magazine change has the weapon to itself, 0 to 1.
static func _dip(reload: float) -> float:
	return 0.0 if reload < 0.0 else smoothstep(0.0, 0.12, reload) * (1.0 - smoothstep(0.88, 1.0, reload))


## Is his free hand free, to tell the others something with (HandSignal)?
func can_signal(aim: float, sprint: float, reload: float) -> bool:
	return support != null and reload < 0.0 and aim < 0.3 and sprint < 0.3 and lowered < 0.05 and strike < 0.0 and over < 0.0 and not pulled \
			and (pump == null or not pump.busy())


const SEATS := Vector3(0.09, -0.35, 0.3)  # the jolt of the stock coming home in his shoulder (as `_kick_v`)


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
	# (a blow is struck from the hip, wherever he had it)
	var blow := ButtStroke.much(strike)
	var free := 1.0 - blow
	aim *= 1.0 - blow
	sprint *= 1.0 - blow
	var aimed := Vector3(0.0, -sight_y, aim_z)
	at = at.lerp(aimed, aim)
	rot = rot.lerp(Vector3.ZERO, aim)
	at = at.lerp(sprint_pose[0], sprint)
	rot = rot.lerp(sprint_pose[1], sprint)
	if reload >= 0.0 and change == null:
		var dip := smoothstep(0.0, 0.18, reload) * (1.0 - smoothstep(0.76, 0.93, reload))
		at += reload_dip[0] * dip
		rot += reload_dip[1] * dip
	if pump != null:
		var turned := pump.turn(dt, aim)
		at += turned[0] * (1.0 - aim * 0.7)
		rot += turned[1] * (1.0 - aim * 0.7)
	elif change != null:
		var turned := change.turn(reload, dt)
		at += turned[0]
		rot += turned[1]
	if first != null:
		if reload >= 0.0 or aim > 0.05 or sprint > 0.1 or strike >= 0.0 or over >= 0.0 or pulled:
			first.stop()
		var up := first.turn(dt)
		at += up[0]
		rot += up[1]
	if look_over != null:
		if reload >= 0.0 or aim > 0.05 or sprint > 0.1 or lowered > 0.05 or strike >= 0.0 or over >= 0.0 or pulled or (pump != null and pump.busy()):
			look_over.stop()
		var seen := look_over.turn(dt)
		at += seen[0]
		rot += seen[1]
	if cramped > 0.0:
		# (up against a wall: muzzle up and the lot drawn in to his chest, or,
		# if he means to fire, straight back)
		_levelled = move_toward(_levelled, 1.0 if pulled or aim > 0.1 or _since < 0.7 else 0.0, dt * 9.0)
		var in_close := cramped * free * (1.0 - sprint) * (1.0 - _levelled) * (1.0 - _dip(reload))
		at += CRAMPED[0] * in_close + Vector3(0.0, 0.0, cramped * _levelled * lerpf(0.16, 0.05, aim))
		rot += CRAMPED[1] * in_close
	if not can_signal(aim, sprint if signals.what != "shove" else 0.0, reload):
		signals.stop()
	var told := signals.turn(dt)
	at += told[0]
	rot += told[1]
	at = at.lerp(lowered_pose[0], lowered)
	rot = rot.lerp(lowered_pose[1], lowered)
	var struck := ButtStroke.turn(strike, carried == "pistol")
	at += struck[0]
	rot += struck[1]
	var clear := WallHand.turn(over)
	at += clear[0]
	rot += clear[1]
	# what the rest of him is doing: running, bringing it up, crawling, sliding
	for moved: Array[Vector3] in [WeaponSwing.run(step, sprint * minf(stride, 1.0)), WeaponSwing.shouldered(aim),
			WeaponSwing.crawl(step, crawling * free * (1.0 - aim)), WeaponSwing.slide(_breath, sliding * free * (1.0 - aim))]:
		at += moved[0]
		rot += moved[1]
	# (home in his shoulder: a small jolt as it stops there)
	if aim > 0.93 and not _seated:
		_seated = true
		_kick_v += SEATS
	elif aim < 0.5:
		_seated = false
	# the stride: a figure of eight at the hip, almost nothing at the eye
	var bob := stride * (1.0 - aim * 0.85) * (1.0 - maxf(sprint, crawling))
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
	if change != null:
		change.work(reload, reload_time)
	if look_over != null and reload < 0.0:
		look_over.work()
	if first != null and reload < 0.0:
		first.work()
	if pistol != null and reload < 0.0 and look_over.much <= 0.0 and change.much <= 0.0:
		pistol.join(maxf(lowered, blow))  # (a blow with it is struck one-handed)
	_work(dt, reload, aim)
	WallHand.work(self, over)
	CrawlReach.work(self, step, crawling * free * (1.0 - aim))
	signals.work(self)
	flash.going = eye().basis * _going if _going != Vector3.INF else Vector3.ZERO
	flash.step(dt, eye(), gun.transform)
	_look_past(aim)
	light.light_energy = 0.0 if quiet else flash.brightness * lerpf(2.0, 0.4, aim)


## With the weapon at his eye (`aim` 1) and his eye on the target, what he holds
## goes out of focus. Only where the lens's own blur is on (High and up), and
## not behind a scope, whose picture sees to it (ScopeView).
func _look_past(aim: float) -> void:
	var much := smoothstep(0.35, 1.0, aim) if Settings.get_v("dof") else 0.0
	if much <= 0.0:
		if _focus != null:
			_focus.visible = false
		return
	if _focus == null:
		_focus = MeshInstance3D.new()
		_focus.name = "NearFocus"
		_focus.mesh = QuadMesh.new()
		_focus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_focus.extra_cull_margin = 1000.0
		var m := ShaderMaterial.new()
		m.shader = FOCUS
		m.set_shader_parameter("scaled", SCALE)
		# (before the glass of the sight and the flash, which lie over it)
		m.render_priority = Material.RENDER_PRIORITY_MIN
		_focus.material_override = m
		add_child(_focus)
	_focus.visible = true
	(_focus.material_override as ShaderMaterial).set_shader_parameter("much", much)


const THUMB: Array[int] = [13, 14, 15]  # its joints in a hold
const ON_TRIGGER := 0.7  # how long after a round his finger stays there (s)


## The rifle's own works, this frame: the bolt thrown back by each round and
## held there by an empty magazine till the slap at its catch lets it go
## (`CHANGE`), and the trigger under his finger.
func _work(dt: float, reload: float, aim: float) -> void:
	_since += dt
	if pump != null:
		pump.work(dt, _since, empty)
		bolt.position.z = pump.back * ViewmodelRifle.PUMP_BACK
	elif pistol != null:
		pistol.run(_since, empty)
	elif bolt != null:
		var back := ViewmodelRifle.bolt_at(_since, interval)
		if empty and stays_open and (change == null or change.bolt_waits()):
			back = maxf(back, smoothstep(0.0, 0.02, _since))
		bolt.position.z = maxf(back * ViewmodelRifle.BOLT_BACK, change.drawn * RifleReload.BOLT_DRAWN if change != null else 0.0)
	if handle != null:
		# (the bolt's own runs leave it where it is)
		handle.position.z = change.drawn * RifleReload.BOLT_DRAWN
	if trigger != null:
		_pull = move_toward(_pull, 1.0 if pulled else 0.0, dt / 0.04)
		var turn := Basis(Vector3.RIGHT, -_pull * ViewmodelRifle.TRIGGER_PULL)
		trigger.transform = Transform3D(turn, trigger_at - turn * trigger_at)
		if trigger_arm != null:
			# (it stays on the trigger while he aims, and a moment after a burst)
			var wanted := reload < 0.0 and (pump == null or not pump.busy()) and (pulled or aim > 0.4 or _since < ON_TRIGGER)
			_on_trigger = move_toward(_on_trigger, 1.0 if wanted else 0.0, dt / (0.05 if pulled else 0.16))
			var one := _ready_grip.toward(_grips, smoothstep(0.0, 1.0, _on_trigger))
			if change != null and change.hooked > 0.0:
				one = one.toward(FirstPersonArms.hold("akm bolt"), change.hooked)
			if change != null and change.let_go > 0.0:
				one = one.toward(_opened, change.let_go)
			if pump != null and pump.rolled > 0.0:
				# (the gun on its back hangs in this hand alone: his thumb shut over it)
				var shut := FirstPersonArms.hold("bar")
				var firm := one.toward(one, 0.0)
				for bone in THUMB:
					firm.bones[bone] = one.bones[bone].slerp(shut.bones[bone], pump.rolled * 0.7)
				one = firm
			trigger_arm.bend(one, _pull * _on_trigger)


## The edge of the sight's glass where the rifle is this frame, in the world.
func glass() -> PackedVector3Array:
	var out := PackedVector3Array()
	for p in _glass_edge:
		out.append(gun.global_transform * (_glass_at + Vector3(p.x, p.y, 0.0)))
	return out


## A hand `much` of the way from one place to another, `off` it: the hollow of
## its palm goes straight there, the hand turning about it as it goes.
static func between(from: Transform3D, to: Transform3D, much: float, off := Vector3.ZERO) -> Transform3D:
	var turn := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), much))
	var palm := (from * FirstPersonArms.PALM).lerp(to * FirstPersonArms.PALM, much) + off
	return Transform3D(turn, palm - turn * FirstPersonArms.PALM)


## Where his other hand is on this rifle's magazine.
func magazine_hand() -> Transform3D:
	return on_magazine.at.translated(Vector3(0.0, _mag_up, 0.0))


## And his trigger hand on its grip.
func grip_at() -> Transform3D:
	return _grips.at
