class_name ProjectileModels
extends RefCounted
## How a projectile is drawn: the round, bomb, grenade or aircraft model a
## projectile's view builds once, with its motor flame, streak and sounds.
## The parts the view moves each frame stay on the Projectile (_tumbler,
## _flame, _body, _fins...); its per-frame views are its own methods.

static var streak_mat: ShaderMaterial  # (shared by every shell's streak)
static var flame_mats: Array[ShaderMaterial] = []  # (motor flames, by look)


static func build(pr: Projectile) -> void:
	pr.model = Node3D.new()
	pr.add_child(pr.model)
	match pr.ptype:
		ProjectileKind.FRAG:
			grenade(pr, false)
		ProjectileKind.SMOKE:
			grenade(pr, true)
			if pr.world.fx and pr.world.fx.vfx:
				pr.smoke_fx = pr.world.fx.vfx.projectiles.make_smoke_screen()
				pr.smoke_fx.position = Vector3(0, 0.6, 0)
				pr.add_child(pr.smoke_fx)
		ProjectileKind.JET:
			pr._vm = VehicleModels.build(pr.mk if pr.mk != "" else "jet", pr.team if pr.team >= 0 else 0, pr.eid)
			pr.model.add_child(pr._vm.root)
			blur_props(pr._vm)
			if pr._vm.wheels.is_empty():
				var exhaust := Sfx.make_loop_player("jet_engine", 42.0, -1.0)
				exhaust.max_distance = 570.0
				exhaust.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
				pr.add_child(exhaust)
			else:
				pr.add_child(Sfx.make_loop_player("prop", 30.0, 2.0))  # a light plane droning over
		ProjectileKind.BOMB:
			Sfx.play("rack_release", pr.position, -1.0)
			var air := Sfx.make_loop_player("falling_air", 12.0, -6.0)
			air.max_distance = 115.0
			pr.add_child(air)
			bomb(pr)
		ProjectileKind.GRAD:
			grad(pr)
		ProjectileKind.MORTAR, ProjectileKind.MORTAR_SMOKE, ProjectileKind.MORTAR_ILLUM, ProjectileKind.ARTY, ProjectileKind.NAVAL:
			# drawn a little larger than life so the arc reads from the air;
			# neither a mortar bomb nor a shell leaves smoke behind it (a trail
			# at a shell's speed piles up into a thick white streak)
			if pr.ptype == ProjectileKind.ARTY or pr.ptype == ProjectileKind.NAVAL:
				shell(pr, 2.4 if pr.ptype == ProjectileKind.NAVAL else 1.7)
			else:
				mortar_bomb(pr, Color(0.2, 0.23, 0.15) if pr.ptype == ProjectileKind.MORTAR else Color(0.55, 0.58, 0.52))
		ProjectileKind.TORPEDO:
			torpedo(pr)
		ProjectileKind.NUKE:
			# the re-entry vehicle: a long cone, drawn big, glowing from the way down
			shell(pr, 5.0)
			if pr.world.fx and pr.world.fx.vfx:
				pr.trail = pr.world.fx.vfx.projectiles.make_shell_trail(true)
				pr.model.add_child(pr.trail)
			Sfx.play_far("jet", 2.0, 0.6)
		ProjectileKind.AC105:
			shell(pr, 1.5)
			if pr.world.fx and pr.world.fx.vfx:
				pr.trail = pr.world.fx.vfx.projectiles.make_shell_trail(true)
				pr.model.add_child(pr.trail)
		ProjectileKind.AC40, ProjectileKind.AC25:
			# tracer: a glowing streak raining down from the orbit
			var ln := 7.0 if pr.ptype == ProjectileKind.AC40 else 4.5
			var tm := StandardMaterial3D.new()
			tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			tm.albedo_color = Color(1.0, 0.45, 0.2) if pr.ptype == ProjectileKind.AC40 else Color(1.0, 0.75, 0.35)
			tm.emission_enabled = true
			tm.emission = tm.albedo_color
			tm.emission_energy_multiplier = 9.0
			Res.mi(pr.model, Res.cyl(0.07 if pr.ptype == ProjectileKind.AC40 else 0.05, 0.07 if pr.ptype == ProjectileKind.AC40 else 0.05, ln, 6), tm, Vector3(0, 0, ln * 0.5), Vector3(PI / 2, 0, 0), false)
		ProjectileKind.A10:
			pr._vm = VehicleModels.build(pr.mk if pr.mk != "" else "a10", pr.team if pr.team >= 0 else 0, pr.eid)
			pr.model.add_child(pr._vm.root)
			Sfx.play_far("jet", -2.0, 0.82)
			if pr.world.fx and pr.world.fx.vfx:
				pr._gun_smoke = pr.world.fx.vfx.projectiles.make_gun_smoke()
				pr.world.fx.vfx.add_child(pr._gun_smoke)
		ProjectileKind.AC130:
			pr._vm = VehicleModels.build(pr.mk if pr.mk != "" else "ac130", pr.team if pr.team >= 0 else 0, pr.eid)
			pr.model.add_child(pr._vm.root)
			blur_props(pr._vm)
			pr._drone = AudioStreamPlayer.new()
			pr._drone.bus = &"Effects"
			if Sfx.enabled:
				pr._drone.stream = Sfx.stream("prop")
				pr._drone.volume_db = -30.0
				pr._drone.autoplay = true
			pr.add_child(pr._drone)
		ProjectileKind.ROCKET, ProjectileKind.ATGM, ProjectileKind.RECOILLESS, ProjectileKind.SAM:
			rocket(pr)
			if pr.ptype == ProjectileKind.ATGM and pr.world.fx and pr.world.fx.vfx:
				pr._wire = GuideWire.new()
				pr.world.fx.vfx.add_child(pr._wire)
				pr._wire.start(pr.world, pr.position)


## A fragmentation grenade: the round steel body, the fuze screwed into the
## top of it, the stub of the striker housing. Or a smoke grenade: a can with
## its band of colour and the fuze on its lid.
static func grenade(pr: Projectile, smoke: bool) -> void:
	pr._tumbler = Node3D.new()
	pr.model.add_child(pr._tumbler)
	var steel := Res.mat(Color(0.2, 0.2, 0.19), 0.55)
	if smoke:
		var body := Res.mat(Color(0.36, 0.4, 0.33), 0.75)
		Res.mi(pr._tumbler, Res.cyl(0.03, 0.03, 0.115, 10), body, Vector3.ZERO, Vector3.ZERO, false)
		Res.mi(pr._tumbler, Res.cyl(0.0305, 0.0305, 0.016, 10), Res.mat(Color(0.82, 0.8, 0.72), 0.8), Vector3(0, 0.036, 0), Vector3.ZERO, false)
		Res.mi(pr._tumbler, Res.cyl(0.011, 0.013, 0.03, 8), steel, Vector3(0, 0.071, 0), Vector3.ZERO, false)
	else:
		var body := Res.mat(Color(0.19, 0.22, 0.14), 0.7)
		var rebels := pr.team == 1
		var egg := Res.mi(pr._tumbler, Res.sphere(0.032, 10), body, Vector3.ZERO, Vector3.ZERO, false)
		if rebels:
			# (an F1: an egg of cast iron, its ribs standing out round it)
			egg.scale = Vector3(0.84, 1.16, 0.84)
			for i in 3:
				var out := 0.0285 if i == 1 else 0.026
				Res.mi(pr._tumbler, Res.cyl(out, out, 0.009, 8), body, Vector3(0, (i - 1) * 0.0135, 0), Vector3.ZERO, false)
		# (an M67's seam round its middle, where the two halves of the body meet)
		if not rebels:
			Res.mi(pr._tumbler, Res.cyl(0.0326, 0.0326, 0.004, 12), Res.mat(Color(0.14, 0.16, 0.1), 0.7), Vector3.ZERO, Vector3.ZERO, false)
		Res.mi(pr._tumbler, Res.cyl(0.01, 0.012, 0.026, 8), steel, Vector3(0, 0.04, 0), Vector3.ZERO, false)
		Res.mi(pr._tumbler, Res.box(Vector3(0.012, 0.008, 0.016)), steel, Vector3(0, 0.056, 0.004), Vector3.ZERO, false)
	var h := float(pr.eid) * 12.9898
	pr._tumble_axis = Vector3(sin(h), sin(h * 1.7) * 0.4, cos(h)).normalized()
	pr._tumbler.basis = Basis(pr._tumble_axis, fposmod(h, TAU)).scaled(Vector3.ONE * Projectile.GRENADE_DRAWN)


## A grenade out of the player's own hand is the one he was holding, `like` it
## to the last rib, and the size of life till it's well away from him.
static func as_thrown(pr: Projectile, like: MeshInstance3D) -> void:
	for part in pr._tumbler.get_children():
		part.free()
	like.transform = Transform3D.IDENTITY
	like.visible = true
	pr._tumbler.add_child(like)
	pr._from_hand = 0.0


## The blur behind a falling shell (pointing down -Z): two crossed blades a
## metre long, drawn out by its speed (see _streak_view).
static func streak(pr: Projectile, width: float) -> void:
	if streak_mat == null:
		var sh := Shader.new()
		sh.code = Mats.code(Projectile.STREAK_SHADER)
		streak_mat = ShaderMaterial.new()
		streak_mat.shader = sh
	pr._streak = Node3D.new()
	pr.model.add_child(pr._streak)
	var blade := QuadMesh.new()
	blade.size = Vector2(width, 1.0)
	for i in 2:
		var mi := Res.mi(pr._streak, blade, streak_mat, Vector3(0, 0, 0.5), Vector3(PI / 2, 0, 0), false)
		mi.rotate_z(PI * 0.5 * i)
	pr._streak.visible = false


## A mortar bomb, nose down -Z: the fuze, the swelling body, the boat tail
## narrowing to the tail boom, and the ring of fins that keeps it nose-first.
static func mortar_bomb(pr: Projectile, paint: Color) -> void:
	var k := 1.6
	var body := Res.mat(paint, 0.65)
	var steel := Res.mat(Color(0.3, 0.3, 0.28), 0.45)
	var aft := Vector3(PI / 2, 0, 0)  # (a cylinder's +Y to +Z, aft)
	Res.mi(pr.model, Res.cyl(0.02 * k, 0.008 * k, 0.045 * k, 8), steel, Vector3(0, 0, -0.2 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.04 * k, 0.02 * k, 0.085 * k, 10), body, Vector3(0, 0, -0.135 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.04 * k, 0.04 * k, 0.07 * k, 10), body, Vector3(0, 0, -0.058 * k), aft, false)
	# (the gas-check band round its widest part)
	Res.mi(pr.model, Res.cyl(0.0412 * k, 0.0412 * k, 0.012 * k, 10), steel, Vector3(0, 0, -0.03 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.013 * k, 0.04 * k, 0.1 * k, 10), body, Vector3(0, 0, 0.027 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.012 * k, 0.012 * k, 0.11 * k, 8), steel, Vector3(0, 0, 0.13 * k), aft, false)
	for i in 3:
		var fin := Res.mi(pr.model, Res.box(Vector3(0.075 * k, 0.003 * k, 0.05 * k)), steel, Vector3(0, 0, 0.16 * k), Vector3.ZERO, false)
		fin.rotate_z(PI / 3.0 * i)
	streak(pr, 0.11)


## A heavyweight torpedo, nose -Z, drawn true to size (533 mm, 6 m): a
## dark-green steel tube, a round nose holding the seeker, the warhead's band,
## the tail cone, four control fins and the pump-jet shroud. It runs a couple
## of metres down, so what's seen is a dark shape under the surface and the
## track it leaves (_torpedo_view).
static func torpedo(pr: Projectile) -> void:
	var body := Res.mat(Color(0.14, 0.17, 0.15), 0.5)
	var nose := Res.mat(Color(0.32, 0.33, 0.3), 0.55)
	var band := Res.mat(Color(0.5, 0.42, 0.15), 0.5)
	var aft := Vector3(PI / 2, 0, 0)
	var r := 0.266
	Res.mi(pr.model, Res.sphere(r, 12), nose, Vector3(0, 0, -2.6), Vector3.ZERO, false)
	Res.mi(pr.model, Res.cyl(r, r, 1.2, 14), nose, Vector3(0, 0, -2.0), aft, false)
	Res.mi(pr.model, Res.cyl(r * 1.01, r * 1.01, 0.12, 14), band, Vector3(0, 0, -1.36), aft, false)
	Res.mi(pr.model, Res.cyl(r, r, 3.6, 14), body, Vector3(0, 0, 0.4), aft, false)
	Res.mi(pr.model, Res.cyl(r, r * 0.42, 0.8, 14), body, Vector3(0, 0, 2.6), aft, false)
	for a: float in [0.0, PI * 0.5]:
		Res.mi(pr.model, Res.box(Vector3(0.9, 0.02, 0.36)), body, Vector3(0, 0, 2.7), Vector3(0, 0, a), false)
	Res.mi(pr.model, Res.cyl(0.17, 0.17, 0.26, 14), body, Vector3(0, 0, 3.05), aft, false)


## A gun's shell, nose down -Z: the long ogive, the body, the copper driving
## band near its base.
static func shell(pr: Projectile, k: float) -> void:
	var body := Res.mat(Color(0.2, 0.22, 0.16), 0.6)
	var aft := Vector3(PI / 2, 0, 0)
	Res.mi(pr.model, Res.cyl(0.022 * k, 0.006 * k, 0.05 * k, 8), Res.mat(Color(0.32, 0.31, 0.28), 0.4), Vector3(0, 0, -0.335 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.052 * k, 0.022 * k, 0.2 * k, 10), body, Vector3(0, 0, -0.21 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.052 * k, 0.052 * k, 0.24 * k, 10), body, Vector3(0, 0, 0.01 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.054 * k, 0.054 * k, 0.022 * k, 10), Res.mat(Color(0.62, 0.36, 0.2), 0.4), Vector3(0, 0, 0.1 * k), aft, false)
	Res.mi(pr.model, Res.cyl(0.044 * k, 0.052 * k, 0.05 * k, 10), body, Vector3(0, 0, 0.155 * k), aft, false)
	streak(pr, 0.16)


static func flame_mat(i: int) -> ShaderMaterial:
	if flame_mats.is_empty():
		var sh := Shader.new()
		sh.code = Mats.code(Projectile.FLAME_SHADER)
		# the white-hot core, and the orange plume round it
		for c: Variant in [[Color(1.0, 0.82, 0.55), 9.0], [Color(1.0, 0.5, 0.16), 3.5]]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("col", c[0])
			m.set_shader_parameter("intensity", c[1])
			flame_mats.append(m)
	return flame_mats[i]


## The round (pointing down -Z, as look_at leaves it), each at its own shape:
## an infantryman's RPG grenade, a recoilless gun's rocket-assisted round, a
## helicopter's rocket off its pod, an anti-tank missile, an anti-aircraft
## missile; its flame where its motor's nozzles are, and its trail.
static func rocket(pr: Projectile) -> void:
	var sz: float = Projectile.ROCKET_SIZE.get(pr.ptype, 1.0)
	var nozzle := 0.43 * sz
	pr._body = Node3D.new()
	pr.model.add_child(pr._body)
	pr._rail = pr.ptype == ProjectileKind.ROCKET and pr.world != null and pr.world.entity(pr.thrower_id) is Vehicle
	var side := 0.0
	match pr.ptype:
		ProjectileKind.SAM:
			nozzle = missile(pr, AirDefence.missile(pr.mk))
			sz = pr._motor_sz
		ProjectileKind.ATGM:
			nozzle = atgm(pr)
			side = 0.075 * Projectile.ATGM_DRAWN
		ProjectileKind.ROCKET, ProjectileKind.RECOILLESS:
			if pr._rail:
				nozzle = rail_rocket(pr)
			else:
				nozzle = at_grenade(pr)
				pr._flame_len = 1.8
	pr._motor_sz = sz
	add_motor(pr, nozzle, sz, true, side)


## An RPG grenade (or, from a recoilless gun, its longer, slimmer round),
## nose down -Z: the fuze probe, the long ogive of the shaped-charge warhead
## and its body, the waist where the motor screws on, the motor with its
## ring of nozzles at the front, angled out so the jet clears the tail, and
## the tail boom with the fins that spring open as it leaves the tube.
## Returns where the nozzles are (m aft of the middle).
static func at_grenade(pr: Projectile) -> float:
	var k := Projectile.ROCKET_DRAWN
	var rr := pr.ptype == ProjectileKind.RECOILLESS
	var wr := (0.037 if rr else 0.047) * k  # (73 mm and 93 mm: the warheads' calibres)
	var probe := 0.06 * k
	var ogive := (0.2 if rr else 0.24) * k
	var head := (0.1 if rr else 0.12) * k
	var waist := 0.07 * k
	var motor := (0.36 if rr else 0.24) * k
	var mr := (0.024 if rr else 0.026) * k
	var boom := (0.22 if rr else 0.26) * k
	var length := probe + ogive + head + waist + motor + boom
	var down := Vector3(PI / 2, 0, 0)
	var drab := Res.mat(Color(0.33, 0.35, 0.27) if not rr else Color(0.28, 0.31, 0.29), 0.6)
	var steel := Res.mat(Color(0.2, 0.2, 0.19), 0.45)
	var z := -length * 0.5
	Res.mi(pr._body, Res.cyl(0.006 * k, 0.012 * k, probe, 6), steel, Vector3(0, 0, z + probe * 0.5), down, false)
	z += probe
	Res.mi(pr._body, Res.cyl(0.012 * k, wr, ogive, 12), drab, Vector3(0, 0, z + ogive * 0.5), down, false)
	z += ogive
	Res.mi(pr._body, Res.cyl(wr, wr, head, 12), drab, Vector3(0, 0, z + head * 0.5), down, false)
	z += head
	Res.mi(pr._body, Res.cyl(wr, mr * 1.1, waist, 12), drab, Vector3(0, 0, z + waist * 0.5), down, false)
	z += waist
	var nozzles := z + 0.01 * k
	Res.mi(pr._body, Res.cyl(mr * 1.25, mr * 1.25, 0.025 * k, 10), steel, Vector3(0, 0, z + 0.0125 * k), down, false)
	Res.mi(pr._body, Res.cyl(mr, mr, motor, 10), steel, Vector3(0, 0, z + motor * 0.5), down, false)
	z += motor
	Res.mi(pr._body, Res.cyl(mr * 0.55, mr * 0.55, boom, 8), steel, Vector3(0, 0, z + boom * 0.5), down, false)
	# its four fins, folded round the boom in the tube, spring out on their
	# hinges as it leaves
	var chord := boom * 0.45
	var span := wr * 1.3 - mr * 0.55
	for i in 4:
		var hinge := Node3D.new()
		pr._body.add_child(hinge)
		var a := PI * 0.25 + PI * 0.5 * i
		hinge.position = Vector3(cos(a) * mr * 0.55, sin(a) * mr * 0.55, z + boom - chord * 0.5)
		hinge.rotation.z = a + Projectile.FIN_FOLD
		Res.mi(hinge, Res.box(Vector3(span, 0.005 * k, chord)), steel, Vector3(span * 0.5, 0, 0), Vector3.ZERO, false)
		pr._fins.append(hinge)
	if rr:
		# (the tracer in its base, alight from the muzzle on)
		pr._beacon = Res.mi(pr._body, Res.sphere(1.0, 8), flame_mat(1), Vector3(0, 0, length * 0.5 + 0.01), Vector3.ZERO, false)
		pr._beacon_r = 0.035
	return nozzles


## A helicopter's rocket off its pod (a 70 or 80 mm folding-fin rocket), nose
## down -Z: the warhead's ogive, the long motor tube, the small curved fins
## round the nozzle. It is lit on the rail and leaves already burning.
static func rail_rocket(pr: Projectile) -> float:
	var k := Projectile.ROCKET_DRAWN
	var r := 0.037 * k
	var length := 1.45 * k
	var nose := 0.32 * k
	var down := Vector3(PI / 2, 0, 0)
	var drab := Res.mat(Color(0.3, 0.32, 0.25), 0.6)
	var steel := Res.mat(Color(0.2, 0.2, 0.19), 0.45)
	Res.mi(pr._body, Res.cyl(r * 0.18, r, nose, 12), drab, Vector3(0, 0, -length * 0.5 + nose * 0.5), down, false)
	Res.mi(pr._body, Res.cyl(r, r, length - nose, 10), steel, Vector3(0, 0, nose * 0.5), down, false)
	Res.mi(pr._body, Res.cyl(r * 1.04, r * 1.04, 0.03 * k, 10), Res.mat(Color(0.78, 0.66, 0.2), 0.6), Vector3(0, 0, -length * 0.5 + nose + 0.05 * k), down, false)
	for a: float in [PI * 0.25, PI * 0.75]:
		Res.mi(pr._body, Res.box(Vector3(r * 4.6, 0.005 * k, 0.12 * k)), steel, Vector3(0, 0, length * 0.5 - 0.07 * k), Vector3(0, 0, a), false)
	return length * 0.5 + 0.01


## A wire-guided anti-tank missile, nose down -Z: the stand-off probe that
## sets the charge off at the right distance from the armour, the fat body,
## four long wings amidships that spring out of the tube, the control fins at
## the tail, the two nozzles of the flight motor at its sides, angled out so
## the jet misses the wires; and the flare at its tail the launcher's sight
## follows, burning from the moment it leaves. It rolls slowly as it flies.
## Returns where the nozzles are (m aft of the middle).
static func atgm(pr: Projectile) -> float:
	var k := Projectile.ATGM_DRAWN
	var r := 0.075 * k
	var length := 1.16 * k
	var down := Vector3(PI / 2, 0, 0)
	var skin := Res.mat(Color(0.36, 0.37, 0.29), 0.6)
	var steel := Res.mat(Color(0.2, 0.21, 0.2), 0.45)
	var probe := 0.3 * k
	Res.mi(pr._body, Res.cyl(0.018 * k, 0.022 * k, probe, 8), steel, Vector3(0, 0, -length * 0.5 - probe * 0.5), down, false)
	Res.mi(pr._body, Res.cyl(r * 0.5, r, 0.12 * k, 12), skin, Vector3(0, 0, -length * 0.5 + 0.06 * k), down, false)
	Res.mi(pr._body, Res.cyl(r, r, length - 0.12 * k, 12), skin, Vector3(0, 0, 0.06 * k), down, false)
	var mid := -0.08 * k
	Res.mi(pr._body, Res.cyl(r * 1.06, r * 1.06, 0.05 * k, 12), steel, Vector3(0, 0, mid), down, false)
	for a: float in [PI * 0.25, PI * 0.75]:
		Res.mi(pr._body, Res.box(Vector3(r * 2.0 + 0.3 * k, 0.006 * k, 0.12 * k)), steel, Vector3(0, 0, 0.14 * k), Vector3(0, 0, a), false)
		Res.mi(pr._body, Res.box(Vector3(r * 2.0 + 0.1 * k, 0.006 * k, 0.08 * k)), steel, Vector3(0, 0, length * 0.5 - 0.05 * k), Vector3(0, 0, a + PI * 0.25), false)
	pr._beacon = Res.mi(pr._body, Res.sphere(1.0, 8), flame_mat(0), Vector3(0, 0, length * 0.5 + 0.02), Vector3.ZERO, false)
	pr._beacon_r = 0.045
	return mid


## The light a motor of size `sz` throws on the smoke round it (AirLights).
static func light_smoke(air: AirLights, flame: Node3D, fire_light: float, sz: float) -> void:
	air.motor(flame, Projectile.MOTOR_LIGHT, 2.2 * fire_light * sz, 7.0 * sz)


## The motor's flame at the nozzle (`nozzle` m aft of the middle), its light on
## its own smoke (AirLights) and, after dark, if `ground_light`, the small
## harsh light it throws on the ground near it.
static func add_motor(pr: Projectile, nozzle: float, sz: float, ground_light: bool, side := 0.0) -> void:
	pr._flame = Node3D.new()
	pr._flame.position = Vector3(0, 0, nozzle)
	(pr._body if pr._body else pr.model).add_child(pr._flame)
	var sph := Res.sphere(1.0, 8)
	# (one jet out of the tail; or, `side` m out from the axis, two, each
	# angled out from the body)
	var jets: Array[Transform3D] = [Transform3D.IDENTITY]
	if side > 0.0:
		jets = [Transform3D(Basis(Vector3.UP, 0.55), Vector3(side, 0, 0)), Transform3D(Basis(Vector3.UP, -0.55), Vector3(-side, 0, 0))]
	var js := sz if side <= 0.0 else sz * 0.6
	for tr_v in jets:
		var jet := Node3D.new()
		jet.transform = tr_v
		pr._flame.add_child(jet)
		var core := Res.mi(jet, sph, flame_mat(0), Vector3(0, 0, 0.06 * js), Vector3.ZERO, false)
		core.scale = Vector3(0.035, 0.035, 0.11) * js
		var plume := Res.mi(jet, sph, flame_mat(1), Vector3(0, 0, 0.2 * js), Vector3.ZERO, false)
		plume.scale = Vector3(0.075, 0.075, 0.3) * js
	if not (pr.world and pr.world.fx and pr.world.fx.vfx):
		return
	var vfx: Vfx = pr.world.fx.vfx
	if pr.world.fx.gunfx == null:
		pr.trail = vfx.projectiles.make_trail(maxf(pr.vel.length(), Projectile.ROCKET_TOP.get(pr.ptype, 60.0)), true)
		pr.trail.position = Vector3(0, 0, nozzle + 0.15)
		pr.model.add_child(pr.trail)
		return
	var dk: float = pr.world.fx.gunfx.darkness()
	var air: AirLights = pr.world.atmo.air.lights if pr.world.atmo and pr.world.atmo.air else null
	if air:
		light_smoke(air, pr._flame, vfx.fire_light, sz)
	if ground_light and not Vfx.gl and dk > 0.15:
		# (no lights in the browser build; by day it would only be a glint)
		pr._motor_light = OmniLight3D.new()
		pr._motor_light.light_color = Projectile.MOTOR_LIGHT
		pr._motor_light.omni_range = Projectile.MOTOR_REACH * sz
		pr._motor_light.omni_attenuation = 1.6  # (harsh: bright close in, gone a few metres off)
		pr._motor_light.shadow_enabled = false
		pr._motor_light.light_volumetric_fog_energy = 0.5
		pr._motor_light.position = Vector3(0, 0, 0.5 * sz)
		pr._motor_e = Projectile.MOTOR_ENERGY * dk * sz
		pr._motor_light.light_energy = pr._motor_e
		pr._flame.add_child(pr._motor_light)


## A retarded 500 lb bomb, nose down -Z: the drab body with the yellow band
## of a live filling, the fuze in its nose, the tail can; and behind it on
## its tether the air bag that tail lets out as it leaves the rack - a cloth
## balloon-parachute that snaps open, brakes the bomb and stands it on its
## nose, so it falls steeply and lands well behind the jet that dropped it
## (see _bomb_step). The bag fills in a moment and shakes in the airflow.
static func bomb(pr: Projectile) -> void:
	var down := Vector3(PI / 2, 0, 0)
	var drab := Res.mat(Color(0.29, 0.32, 0.24), 0.55)
	var steel := Res.mat(Color(0.22, 0.23, 0.22), 0.45)
	var r := 0.137
	Res.mi(pr.model, Res.cyl(r, r * 0.25, 0.55, 12), drab, Vector3(0, 0, -0.825), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.25, r * 0.1, 0.08, 8), steel, Vector3(0, 0, -1.14), down, false)
	Res.mi(pr.model, Res.cyl(r, r, 0.9, 12), drab, Vector3(0, 0, -0.1), down, false)
	Res.mi(pr.model, Res.cyl(r * 1.01, r * 1.01, 0.05, 12), Res.mat(Color(0.86, 0.7, 0.14), 0.6), Vector3(0, 0, -0.47), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.6, r, 0.4, 12), drab, Vector3(0, 0, 0.55), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.6, r * 0.6, 0.36, 10), steel, Vector3(0, 0, 0.93), down, false)
	pr._ballute = Node3D.new()
	pr._ballute.position = Vector3(0, 0, 1.11)
	pr.model.add_child(pr._ballute)
	var cloth := Res.mat(Color(0.62, 0.56, 0.4), 0.95)
	Res.mi(pr._ballute, Res.cyl(0.012, 0.012, 1.0, 4), Res.mat(Color(0.5, 0.48, 0.42), 0.9), Vector3(0, 0, 0.5), down, false)
	Res.mi(pr._ballute, Res.cyl(0.55, 0.1, 0.55, 12), cloth, Vector3(0, 0, 1.25), down, false)
	var bag := Res.mi(pr._ballute, Res.sphere(0.55, 12), cloth, Vector3(0, 0, 1.52), Vector3.ZERO, false)
	bag.scale = Vector3(1.0, 1.0, 0.55)
	pr._ballute.scale = Vector3(0.2, 0.2, 0.3)


## A Grad rocket, nose down -Z, at its own length and drawn a little fatter
## than life: the pointed nose and its fuze, the long drab tube of the motor,
## the four fins that spring open round the tail as it leaves its tube. The
## coalition's launchers (team 0) fire the bigger 227 mm rocket, nearly four
## metres of it; everyone else the 122 mm Grad. Its motor burns for the first
## GRAD_BURN seconds of the flight - the flame, a thick white trail and the
## motor's light on it - and then the rest of the way it coasts, dark, a
## streak against the sky (_grad_view).
static func grad(pr: Projectile) -> void:
	var big := pr.team == 0
	var length := 3.9 if big else 2.9
	var r := 0.12 if big else 0.075
	var nose := length * 0.145
	var down := Vector3(PI / 2, 0, 0)
	var skin := Res.mat(Color(0.27, 0.3, 0.23), 0.65)
	var steel := Res.mat(Color(0.2, 0.21, 0.2), 0.5)
	Res.mi(pr.model, Res.cyl(r, r, length - nose, 10), skin, Vector3(0, 0, nose * 0.5), down, false)
	Res.mi(pr.model, Res.cyl(r, r * 0.14, nose, 10), skin, Vector3(0, 0, -length * 0.5 + nose * 0.5), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.16, r * 0.06, 0.06, 6), steel, Vector3(0, 0, -length * 0.5 - 0.02), down, false)
	# (the joint where the warhead screws onto the motor, and the nozzle block)
	Res.mi(pr.model, Res.cyl(r * 1.04, r * 1.04, 0.04, 10), steel, Vector3(0, 0, -length * 0.5 + length * 0.28), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.82, r * 0.98, 0.07, 10), steel, Vector3(0, 0, length * 0.5 - 0.02), down, false)
	for a: float in [PI * 0.25, PI * 0.75]:
		Res.mi(pr.model, Res.box(Vector3(r * 2.0 + r * 3.0, 0.008, r * 2.6)), steel, Vector3(0, 0, length * 0.5 - r * 1.9), Vector3(0, 0, a), false)
	streak(pr, r * 1.9)
	pr._streak.position.z = length * 0.5 - 0.5
	pr._motor_sz = 2.5 if big else 1.9
	add_motor(pr, length * 0.5 + 0.02, pr._motor_sz, false)


## An anti-aircraft missile at its own size (AirDefence.MISSILES "len", "dia"):
## the pointed nose over the seeker, the long body, four fins at the tail in
## an X and, on the big radar missile, four wings amidships; pale grey for
## the Defender's, drab for the others. A round thinner than a hand's breadth
## is drawn a little fatter than life, or it would be a hair at any distance.
## Returns where its nozzle is (m aft of the middle).
static func missile(pr: Projectile, md: Dictionary) -> float:
	var length := float(md.len)
	var r := maxf(float(md.dia), 0.1) * 0.5
	var down := Vector3(PI / 2, 0, 0)
	var pale := pr.mk == "radar"
	var skin := Res.mat(Color(0.74, 0.75, 0.76) if pale else (Color(0.3, 0.33, 0.29) if pr.mk == "radar_cold" else Color(0.26, 0.28, 0.22)), 0.6)
	var steel := Res.mat(Color(0.2, 0.21, 0.2), 0.5)
	var nose := length * 0.16
	Res.mi(pr.model, Res.cyl(r, r, length - nose, 10), skin, Vector3(0, 0, nose * 0.5), down, false)
	Res.mi(pr.model, Res.cyl(r, r * 0.12, nose, 10), Res.mat(Color(0.86, 0.86, 0.84), 0.5) if pale else steel, Vector3(0, 0, -length * 0.5 + nose * 0.5), down, false)
	Res.mi(pr.model, Res.cyl(r * 0.8, r * 0.95, length * 0.03, 10), steel, Vector3(0, 0, length * 0.5), down, false)
	# (each pair of fins is one thin plate through the body, the two pairs crossed)
	var sets: Array = [[length * 0.5 - length * 0.07, r * 3.4, length * 0.1]]
	if md.get("wings", false):
		sets.append([length * 0.04, r * 3.0, length * 0.12])
	for f: Array in sets:
		for a: float in [PI * 0.25, PI * 0.75]:
			Res.mi(pr.model, Res.box(Vector3(float(f[1]) * 2.0, 0.012, float(f[2]))), steel if not pale else skin, Vector3(0, 0, float(f[0])), Vector3(0, 0, a), false)
	pr._motor_sz = maxf(float(md.dia), 0.07) / 0.084
	return length * 0.5


## (view) An aircraft's propellers turn at full speed the whole time it's in
## sight, faster than the frame rate can show a blade: each shows its blur
## disc alone, as the eye sees a running propeller (the blades would strobe).
static func blur_props(vm: VehicleModels) -> void:
	for pv: Variant in vm.wheels:
		var blades := (pv as Node3D).get_node_or_null("Blades") as Node3D
		if blades and (pv as Node3D).get_node_or_null("Blur") != null:
			blades.visible = false
