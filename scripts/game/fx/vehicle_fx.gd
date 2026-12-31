class_name VehicleFx
extends RefCounted
## The effects a vehicle throws up as it moves: dust off its wheels or tracks
## and the billow behind it, spray off a boat's bows and the sheets a bow
## throws when it slams into a wave, and a helicopter's rotor wash. Vehicles
## hold the emitters and turn them on and off; Vfx owns their materials.

## The effects these belong to: their materials and particle helpers.
var vfx: Vfx


func _init(owner: Vfx) -> void:
	vfx = owner


## Spray thrown off the bows of a boat going hard (continuous; emitting follows speed).
func make_spray(size: float) -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 70.0, 1.5, 3.5, Vector3(0, -9.8, 0), 0.35 * size, 0.8 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.9 * size, 0.05, 0.6)
	pm.scale_curve = vfx._curve([Vector2(0, 0.5), Vector2(1, 1.3)])
	pm.color_ramp = vfx._ramp([0.0, 0.1, 1.0], [Color(0.93, 0.95, 0.96, 0.0), Color(0.93, 0.95, 0.96, 0.6), Color(0.9, 0.92, 0.93, 0.0)])
	var d := vfx._sys(int(26 * size), 0.9, pm, vfx.spray_mat)
	d.one_shot = false
	d.explosiveness = 0.0
	d.emitting = false
	d.local_coords = false
	d.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(24, 8, 24))
	return Vfx.part(d)


## How hard a bow drives into the water coming at it (0 to 1): `dig` is how
## far (m) the sea stands above where she's holding her bow, `k` her speed as
## a share of her best. A light boat slaps into every wave; a ship shoulders
## most aside and plunges only into the big ones; none of them when dawdling.
static func bow_slam(dig: float, k: float, weight: int) -> float:
	var need := 0.03 if weight <= 0 else (0.045 if weight == 1 else 0.08)
	return clampf((dig - need) / need, 0.0, 1.0) * smoothstep(0.15, 0.45, k)


## The sheets of spray a bow throws out as it drives into a wave: two
## emitters, port and starboard, to hang at her stem (she faces -Z) and
## restart at each slam (see BoatView.tick).
func make_bow_sheets(size: float) -> Array:
	var out: Array = []
	var lift := sqrt(size)
	for s: float in [-1.0, 1.0]:
		var pm := vfx._pm(Vector3(s * 0.9, 0.8, -0.25).normalized(), 24.0, 3.5 * lift, 8.5 * lift, Vector3(0, -14.0, 0), 0.5 * size, 1.3 * size)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.15 * size, 0.1, 1.2 * size)
		pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(0.5, 1.0), Vector2(1, 1.5)])
		pm.color_ramp = vfx._ramp([0.0, 0.08, 0.55, 1.0], [Color(0.95, 0.97, 0.98, 0.0), Color(0.95, 0.97, 0.98, 0.85), Color(0.9, 0.93, 0.94, 0.45), Color(0.88, 0.91, 0.92, 0.0)])
		var d := vfx._sys(int(30 * size), 1.1, pm, vfx.spray_mat)
		d.explosiveness = 0.86
		d.visibility_aabb = AABB(Vector3(-14, -3, -14), Vector3(28, 12, 28))
		out.append(Vfx.part(d))
	return out


## Dust kicked up behind a moving vehicle (continuous; emitting follows speed):
## a low skirt of it thrown off the wheels or the tracks, on every setting.
func make_dust(size: float, track := false) -> GeometryInstance3D:
	var pm := vfx._pm(Vector3.UP, 50.0, 0.6, 1.4, Vector3(0, 0.1, 0) + Vfx.WIND * 0.4, 2.4 * size, 3.8 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.20, 0.07, 0.28) if track else Vector3(1.1 * size, 0.1, 0.4)
	pm.damping_min = 0.4
	pm.damping_max = 0.7
	pm.scale_curve = vfx._curve([Vector2(0, 0.65), Vector2(1, 1.4)])
	var a0 := 0.15 if track else 0.2
	# (wide, faint and slow to show, so the puffs run together: small and
	# thick, each was a pale disc of its own on the road, seen from above)
	pm.color_ramp = vfx._ramp([0.0, 0.35, 1.0], [Color(0.7, 0.6, 0.46, 0.0), Color(0.7, 0.6, 0.46, a0), Color(0.74, 0.65, 0.52, 0.0)])
	var d := vfx._sys(int(16 * size) if track else int(22 * size), 1.8 if track else 2.4, pm, vfx.dust_haze_mat)
	d.one_shot = false
	d.explosiveness = 0.0
	d.emitting = false
	d.visibility_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 12, 40))
	var near := Vfx.part(d)
	# The cloud a vehicle leaves over dry ground: thrown up hardest just
	# behind it, then slowing, spreading and thinning into a broad band of
	# haze that hangs along its route and drifts off downwind, seen from far
	# off. With volumetric fog the air itself carries it (DustTrails);
	# without (Low, the browser) this does. (Its lift must outlast its drag,
	# or it sits flat on the ground.)
	pm = vfx._pm(Vector3.UP, 25.0, 0.8, 1.5, Vector3(0, 0.04, 0) + Vfx.WIND * 0.6, 3.6 * size, 5.4 * size)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.4, 0.3, 0.6) if track else Vector3(1.2 * size, 0.3, 0.6)
	pm.damping_min = 0.2
	pm.damping_max = 0.3
	pm.scale_curve = vfx._curve([Vector2(0, 0.35), Vector2(0.3, 1.0), Vector2(1, 2.3)])
	pm.color_ramp = vfx._ramp([0.0, 0.1, 0.5, 1.0], [Color(0.72, 0.61, 0.46, 0.0), Color(0.72, 0.61, 0.46, 0.36), Color(0.75, 0.65, 0.51, 0.2), Color(0.78, 0.7, 0.57, 0.0)])
	# (many faint sprites overlapping into one band, not a few lumps)
	# (in a sandstorm the air is too full for a haze to show: the plume is
	# billows with a sunlit side and a dark one, low and rolling, or the column
	# drives through a flat brown sheet)
	var storm := in_sandstorm()
	if storm:
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_max = 10.0
		pm.scale_min = 3.6 * size
		pm.scale_max = 6.0 * size
		pm.scale_curve = vfx._curve([Vector2(0, 0.3), Vector2(0.3, 0.62), Vector2(1, 1.0)])
		pm.color_ramp = vfx._ramp([0.0, 0.18, 0.5, 1.0], [Color(0.74, 0.63, 0.48, 0.0), Color(0.74, 0.63, 0.48, 0.34), Color(0.76, 0.66, 0.51, 0.2), Color(0.78, 0.7, 0.57, 0.0)])
	var b := vfx._sys(int((40 if storm else 24) * size) if track else int((56 if storm else 36) * size), 4.5 if storm else 7.0, pm, vfx.dust_smoke_mat if storm else vfx.dust_haze_mat)
	if storm:
		Vfx.baked(b, Vfx.DUST_F0 + 10.0, Vfx.DUST_F1 + 6.0, 0.8)  # (from its wisps: a full cloud so small is a ball of cotton wool)
		near.set_meta(&"plume", true)
	b.one_shot = false
	b.explosiveness = 0.0
	b.randomness = 0.4
	b.emitting = false
	b.visibility_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 30, 120))
	b.name = "Billow"
	b.position.y = 0.4
	var billow := Vfx.part(b)
	near.add_child(billow)
	near.set_meta(&"billow", billow)
	return near


## Whether the battle is fought in blown sand (Atmosphere's sand moods).
func in_sandstorm() -> bool:
	var at: Atmosphere = vfx.world.atmo if vfx.world else null
	return at != null and at.mood in ["sandstorm", "sand_dusk"]


## Starts or stops a vehicle's dust (make_dust): the puffs at its wheels, and
## the billow behind it where the air doesn't carry the dust itself.
static func set_dust(d: GeometryInstance3D, on: bool) -> void:
	Vfx.set_emitting(d, on)
	# (get_meta with a null default still complains about a missing key)
	var b: GeometryInstance3D = d.get_meta(&"billow") if d.has_meta(&"billow") else null
	if b:
		Vfx.set_emitting(b, on and (d.has_meta(&"plume") or not (Settings.get_v("vol_fog") and not Vfx.gl)))


## The downwash of a helicopter low over the ground: dust blown out from
## under the rotor in a ring, rolling up as it spreads (over water, spray
## that falls back). A holder for both, sat on the ground under the aircraft;
## set_rotor_wash picks which and how much.
func make_rotor_wash(radius: float, sandy := false) -> Node3D:
	var h := Node3D.new()
	var k := clampf(radius / 5.0, 0.7, 1.6)
	for wet: bool in [false, true]:
		# low and outward: the air comes down, hits the ground and races out
		# along it, curling up a little at the edge
		var pm := vfx._pm(Vector3.UP, 25.0, 0.3, 1.2, Vector3(0, -0.6, 0) if not wet else Vector3(0, -3.0, 0), (0.8 if wet else 1.5) * k, (1.8 if wet else 3.4) * k)
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pm.emission_ring_axis = Vector3.UP
		pm.emission_ring_radius = radius * 0.8
		pm.emission_ring_inner_radius = radius * 0.2
		pm.emission_ring_height = 0.2
		pm.radial_accel_min = 9.0
		pm.radial_accel_max = 16.0
		pm.damping_min = 2.0
		pm.damping_max = 3.5
		pm.angular_velocity_min = -30.0
		pm.angular_velocity_max = 30.0
		pm.scale_curve = vfx._curve([Vector2(0, 0.4), Vector2(1, 1.0)])
		if wet:
			pm.color_ramp = vfx._ramp([0.0, 0.12, 1.0], [Color(0.92, 0.94, 0.95, 0.0), Color(0.92, 0.94, 0.95, 0.42), Color(0.9, 0.92, 0.93, 0.0)])
		else:
			pm.color_ramp = vfx._ramp([0.0, 0.15, 0.6, 1.0], [Color(0.6, 0.55, 0.45, 0.0), Color(0.6, 0.55, 0.45, 0.3), Color(0.62, 0.58, 0.5, 0.18), Color(0.64, 0.6, 0.52, 0.0)])
			if sandy:
				# (loose sand, ankle deep: it comes up in a wall that hides the street)
				pm.color_ramp = vfx._ramp([0.0, 0.12, 0.55, 1.0], [Color(0.7, 0.61, 0.47, 0.0), Color(0.7, 0.61, 0.47, 0.42), Color(0.72, 0.64, 0.51, 0.26), Color(0.74, 0.67, 0.55, 0.0)])
		# Dust leaves the rotor disc as a shallow sheet, then lifts and loses density.
		# Spray is heavier and falls back into the water.
		if not wet:
			pm.emission_ring_inner_radius = radius * 0.42
			pm.gravity = Vfx.WIND * 0.46 + Vector3.UP * 0.48
			pm.radial_accel_min = 11.0
			pm.radial_accel_max = 18.0
			pm.damping_min = 1.0
			pm.damping_max = 1.75
			pm.angle_min = -8.0
			pm.angle_max = 8.0
			pm.angular_velocity_min = -5.0
			pm.angular_velocity_max = 5.0
			pm.scale_curve = vfx._curve([Vector2(0, 0.28), Vector2(0.26, 0.9), Vector2(1, 1.8)])
			if sandy:
				# (billows, where a field gives up streaks)
				pm.scale_min = 3.2 * k
				pm.scale_max = 6.5 * k
				pm.gravity += Vector3.UP * 0.5
		var sheet: Mesh = null if wet else Res.quad(Vector2(2.6, 0.69) if not sandy else Vector2(1.7, 1.2))
		var d := vfx._sys(int((40 if wet else (120 if sandy else 64)) * k), 1.2 if wet else (3.6 if sandy else 2.4), pm, vfx.smoke_mat, sheet)
		d.one_shot = false
		d.explosiveness = 0.0
		d.emitting = false
		d.visibility_aabb = AABB(Vector3(-radius * 4.0, -2, -radius * 4.0), Vector3(radius * 8.0, 16, radius * 8.0))
		Mats.set_inst(d, &"density", 0.7)
		h.add_child(Vfx.part(d))
	return h


## How hard the downwash is blowing (0 to 1), over water or dry ground.
static func set_rotor_wash(h: Node3D, strength: float, wet: bool) -> void:
	var on := strength > 0.06
	for i in 2:
		var p := h.get_child(i) as GeometryInstance3D
		var want := on and wet == (i == 1)
		if want != Vfx.is_emitting(p):
			Vfx.set_emitting(p, want)
		if want:
			Vfx.set_ratio(p, clampf(strength, 0.2, 1.0))
