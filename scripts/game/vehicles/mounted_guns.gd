class_name MountedGuns
extends RefCounted
## (view) A vehicle's crew-served machine guns and the men on them. The crew
## lay each mount on what the vehicle is shooting at (Vehicle.aim_point), each
## round kicks it back with a little muzzle jump (kick, from Fx), a hot barrel
## smokes after a burst, and a gunner of the vehicle's side stands (kneels,
## crouches) at every gun with grips, his hands on them wherever it's laid.

## A standing gunner: his grips at his chest, his body this far behind them.
const GUNNER_CHEST := 1.3
const GUNNER_REACH := 0.32

var gunners: Array = []  # the man on each crew-served mount (a SoldierModel; true: not made yet), null where none
var _v: Vehicle
var _mg_lay := PackedVector2Array()  # each machine-gun mount's traverse and elevation
var _mg_rate := PackedVector2Array()  # and how fast each is moving
var _mg_recoil := 0.0  # how far the machine gun has run back on its cradle
var _mg_climb := 0.0  # how far its muzzle has jumped with the last rounds
var _gunner_fire := 0.0  # seconds since the mounted gun last fired, for its gunner
var _gunner_skip := 0  # frames since the gunners were last posed
var _mg_heat := 0.0  # how hot the mounted gun's barrel is from its last bursts
var _smoke_t := 0.0  # until its next wisp of barrel smoke
var _gunner_dt := 0.0


func _init(v: Vehicle) -> void:
	_v = v


## A round fired: the gun runs back along its axis by `k` with a little muzzle
## jump, its gunner's shoulders work and its barrel heats.
func kick(k: float) -> void:
	_mg_recoil = minf(_mg_recoil + k, k * 2.4)
	_mg_climb = minf(_mg_climb + k * randf_range(0.15, 0.6), 0.045)
	_gunner_fire = 0.0
	_mg_heat = minf(_mg_heat + k * 3.0, 2.0)


## The crew lay the machine gun (view): its cradle elevates to what the
## vehicle is shooting at - a pintle or door gun on no turret also swings to
## it, within its arc - at a gunner's or a remote station's pace, easing
## into the lay and settling, and goes back to its rest with nothing to
## shoot. AA guns climb steeply; a helicopter's guns depress well down. Each
## round's recoil and muzzle jump ride on top.
func tick(dt: float) -> void:
	var v := _v
	var mounts: Array[Node3D] = v._vm.mg_mounts
	if _mg_lay.size() != mounts.size():
		_mg_lay.resize(mounts.size())
		_mg_rate.resize(mounts.size())
		for i in mounts.size():
			_mg_lay[i] = Vector2(v._vm.mg_stow[i], v._vm.mg_rests[i].basis.get_euler().x)
	var aim := v.aim_point()
	var w: Dictionary = Defs.WEAPONS.get(String(v.vdef.mg), {})
	var high := 1.3 if w.get("aa", false) else 0.85
	var low := -1.1 if v.is_air() else -0.3
	if String(v.vdef.mg) == "coax":
		# (laid with the main gun, within its mantlet's travel)
		high = 0.31
		low = -0.16
	var arc := v._vm.mg_arc if v._vm.mg_free else 0.0
	if _mg_recoil > 0.0 or _mg_climb > 0.0:
		_mg_recoil = maxf(0.0, _mg_recoil * exp(-dt * 26.0) - dt * 0.004)
		_mg_climb = maxf(0.0, _mg_climb * exp(-dt * 9.0) - dt * 0.002)
	for i in mounts.size():
		var mount := mounts[i]
		var rest: Transform3D = v._vm.mg_rests[i]
		var want := Vector2(v._vm.mg_stow[i], rest.basis.get_euler().x)
		if aim.is_finite():
			var frame := (mount.get_parent() as Node3D).global_basis.orthonormalized()
			var local := frame.inverse() * (aim - mount.global_position)
			# a gun in a side door swings out of its own side, never back
			# across the cabin (positive yaw turns it to the left)
			if v._vm.mg_free:
				var side := signf(rest.origin.x) if absf(rest.origin.x) > 0.3 else 0.0
				want.x = clampf(atan2(-local.x, -local.z), -arc if side >= 0.0 else -0.15, arc if side <= 0.0 else 0.15)
			want.y = clampf(atan2(local.y, Vector2(local.x, local.z).length()), low, high)
		var lay := _mg_lay[i]
		var rate := _mg_rate[i]
		var yaw := VehicleMotion.slew(lay.x, rate.x, want.x, 1.5, 7.0, dt, false)
		var pitch := VehicleMotion.slew(lay.y, rate.y, want.y, 1.1, 6.0, dt, false)
		_mg_lay[i] = Vector2(yaw.x, pitch.x)
		_mg_rate[i] = Vector2(yaw.y, pitch.y)
		var pose := Basis.from_euler(Vector3(pitch.x + _mg_climb, yaw.x, 0.0))
		var xf := Transform3D(pose, rest.origin + pose.z * _mg_recoil)
		if mount.transform != xf:
			mount.transform = xf
	if not gunners.is_empty():
		_pose_gunners(dt)
	if _mg_heat > 0.02:
		_barrel_smoke(dt)


## A barrel hot from a burst smokes (view): once the firing stops, thin
## wisps of burnt propellant and oil curl up off the muzzle and drift away on
## the wind for a few seconds, thicker after a long burst and from a cannon.
func _barrel_smoke(dt: float) -> void:
	var v := _v
	_mg_heat *= exp(-dt / 4.5)
	_smoke_t -= dt
	if _gunner_fire < 0.18 or _smoke_t > 0.0 or v._vm.mg_tip == null or v.world.fx == null or v.world.fx.gunfx == null:
		return
	var heat := minf(_mg_heat, 1.5)
	_smoke_t = lerpf(0.42, 0.1, heat / 1.5)
	var camera := v.get_viewport().get_camera_3d()
	var muzzle := v._vm.mg_tip.global_position
	if camera == null or camera.global_position.distance_to(muzzle) > 140.0 or randf() > Settings.fx_mult():
		return
	var axis := -v._vm.mg_tip.global_basis.z
	var size := clampf(_mg_heat * 0.5, 0.25, 1.0)
	var at := muzzle - axis * randf_range(0.0, 0.25) + GunFx._jit(0.02)
	var col := Color(GunFx.SMOKE.r, GunFx.SMOKE.g, GunFx.SMOKE.b, 0.07 + 0.12 * minf(heat, 1.0))
	v.world.fx.gunfx.puff(at, Vector3(0, randf_range(0.25, 0.45), 0) + GunFx._jit(0.06), 0.015 * size + 0.01, (0.1 + 0.16 * size) * randf_range(0.8, 1.25), randf_range(1.6, 2.6), col, 1.6, 0.35, 0.0, 1.0)


## The crew on the crew-served guns (view): a man of the vehicle's side, in
## its kit, on each gun with grips - a technical's DShK, a Humvee's .50 in its
## turret, a door gun, a boat's bow gun - his hands on the grips wherever it's
## laid, standing behind it (kneeling at a boat's bow or crouched in a
## helicopter's door) and turning with it, his shoulders working when it fires.
## (Each is made the first time the vehicle comes near enough to see him, so
## one never seen costs nothing.)
func build_gunners() -> void:
	var v := _v
	gunners.clear()
	if v.team < 0 or v._vm.mg_mounts.is_empty() or v._vm.gunner_seated:
		return
	var any := false
	for i in v._vm.mg_mounts.size():
		var hands: Array = v._vm.mg_hands[i]
		gunners.append(true if hands.size() >= 2 else (null as Variant))
		any = any or hands.size() >= 2
	if not any:
		gunners.clear()


func _make_gunner(i: int) -> SoldierModel:
	var v := _v
	var g := SoldierModel.new()
	g.host_world = v.world
	v.model.add_child(g)
	g.build("rifleman" if v.team == 0 else "fighter", v.team, v.eid * 13 + i)
	g.crew = true
	gunners[i] = g
	return g


func _pose_gunners(dt: float) -> void:
	var v := _v
	_gunner_fire += dt
	# Close ones are posed every frame, distant ones every few; far off the
	# gun reads on its own and the man is left out.
	_gunner_dt += dt
	var camera := v.get_viewport().get_camera_3d()
	var cd := camera.global_position.distance_to(v.global_position) if camera else 0.0
	var shown := cd < 260.0
	for i in gunners.size():
		var g: Variant = gunners[i]
		if g is bool and shown:
			_make_gunner(i)
			_gunner_skip = 99  # (posed at once: never seen standing at the model's origin)
		elif g is SoldierModel and is_instance_valid(g) and (g as Node3D).visible != shown:
			(g as Node3D).visible = shown
	if not shown:
		return
	_gunner_skip += 1
	if _gunner_skip < (1 if cd < 60.0 else (2 if cd < 120.0 else 4)):
		return
	_gunner_skip = 0
	dt = _gunner_dt
	_gunner_dt = 0.0
	var low := v.is_heli() or v.is_boat()
	var posture: int = Soldier.Post.CROUCH if low else Soldier.Post.STAND
	var act: int = Soldier.Act.SHOOT if _gunner_fire < 0.6 else Soldier.Act.IDLE
	for i in gunners.size():
		if not gunners[i] is SoldierModel:
			continue
		var g: SoldierModel = gunners[i]
		if not is_instance_valid(g):
			continue
		var mount: Node3D = v._vm.mg_mounts[i]
		var hands: Array = v._vm.mg_hands[i]
		var xf := mount.global_transform
		var right: Vector3 = xf * (hands[0] as Vector3)
		var left: Vector3 = xf * (hands[1] as Vector3)
		var fwd := Defs.flat(-xf.basis.z)
		if fwd.length_squared() < 0.0001:
			continue
		fwd = fwd.normalized()
		var mid := (right + left) * 0.5
		# behind the grips at arm's length, the grips at his chest standing
		# (lower, kneeling or crouched), feet on whatever he stands on
		var feet := mid - fwd * (0.42 if not low else 0.38) - Vector3(0, GUNNER_CHEST if not low else 0.78, 0)
		if i == 0 and not v._vm.gunner_floor.is_empty():
			feet = _gunner_feet(v._vm.gunner_floor, mid, fwd)
		g.global_transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), feet)
		g.crew_r = right
		g.crew_l = left
		g.pose(dt, Soldier.Life.ALIVE, posture, act, 0.0, false, act == Soldier.Act.SHOOT)


## Where a standing gunner's feet go on the floor his builder gave him
## (VehicleModels.gunner_floor): in a hatch, on its one spot; in a bed, behind
## the grips at arm's length (`mid` their middle, `fwd` the gun's flat
## heading, both world), kept on the floor. Where the floor runs out behind
## the grips - the gun swung back over his spot - he steps round the receiver
## to its side instead of standing in front of the muzzle.
func _gunner_feet(st: Dictionary, mid: Vector3, fwd: Vector3) -> Vector3:
	var on: Node3D = st.on
	var xf := on.global_transform
	var area: Rect2 = st.area
	var y: float = st.y
	if area.size == Vector2.ZERO:
		return xf * Vector3(area.position.x, y, area.position.y)
	var grips := xf.affine_inverse() * mid
	var f3 := xf.basis.inverse() * fwd
	var f := Vector2(f3.x, f3.z)
	if f.length_squared() < 0.0001:
		return xf * Vector3(area.get_center().x, y, area.get_center().y)
	var at := gunner_spot(area, Vector2(grips.x, grips.z), f.normalized())
	return xf * Vector3(at.x, y, at.y)


## Where on the floor `area` a standing gunner goes, in its x and z: behind
## the grips `g` at arm's length along the gun's heading `f`, kept on the
## floor - or, where the floor runs out behind them, beside the receiver on
## the roomier side, out of the gun's line.
static func gunner_spot(area: Rect2, g: Vector2, f: Vector2) -> Vector2:
	var at := (g - f * GUNNER_REACH).clamp(area.position, area.end)
	if (at - g).dot(f) > -GUNNER_REACH * 0.6:
		var side := Vector2(-f.y, f.x)
		var room := (area.get_center() - g).dot(side)
		at = (g - f * 0.12 + side * (0.45 if room >= 0.0 else -0.45)).clamp(area.position, area.end)
	return at
