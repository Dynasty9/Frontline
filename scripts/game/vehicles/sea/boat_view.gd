class_name BoatView
extends RefCounted

# (view) A boat afloat as the player sees her: riding the swell, heeling in
# her turns, her wake, and the spray off her bow.

var spray: GeometryInstance3D
var _sheets: Array = []  # the spray her bow throws out as it drives into a wave, port and starboard
var _slam_wait := 0.0
var _ride := Vector3.ZERO  # how the swell has her: heave, pitch, roll
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## (view) Afloat: sitting at her draft and riding the swell the player sees
## (see WaterView.height_at) - the bow lifting to each wave, rolling as it
## passes under - the bow coming up as she gets on the plane, heeling into her
## turns; a wake astern, spray off the bow when she's going hard.
func tick(dt: float) -> void:
	var v := _v
	var t := v.world.time + float(v.eid % 23) * 0.7
	var vmax := maxf(1.0, float(v.vdef.speed))
	var sp := v.velocity.length() if v.srv else (Defs.flat(v.position - v._last_pos).length() / maxf(dt, 0.001))
	var k := clampf(sp / vmax, 0.0, 1.0)
	var light := 1.0 if v.weight() == 0 else (0.6 if v.weight() == 1 else 0.25)
	var hs := v._hull_size()
	var fwd := Defs.dir_of(v.rotation.y)
	var side := fwd.cross(Vector3.UP)
	var wv: WaterView = v.world.atmo.water_view if v.world.atmo else null
	var ride := Vector3.ZERO
	var dig := 0.0  # how far the sea stands above where she's holding her bow
	if wv:
		var hb := wv.height_at(v.position + fwd * hs.z * 0.4)
		var ha := wv.height_at(v.position - fwd * hs.z * 0.4)
		var h_p := wv.height_at(v.position - side * hs.x * 0.45)
		var hsb := wv.height_at(v.position + side * hs.x * 0.45)
		ride = Vector3((hb + ha + h_p + hsb) * 0.25, atan2(hb - ha, hs.z * 0.8), atan2(hsb - h_p, hs.x * 0.9))
		dig = hb - (_ride.x + tan(_ride.y) * hs.z * 0.4)
	# (a heavy hull answers the waves slowly)
	_ride = _ride.lerp(ride, 1.0 - exp(-dt * (6.0 if v.weight() == 0 else (4.0 if v.weight() == 1 else 2.2))))
	var bob := 0.025 * sin(t * 1.25) * (1.6 - light * 0.6)  # (still water: the odd ripple)
	v.model.position.y = -float(v.vdef.get("draft", 0.4)) + _ride.x + bob + k * 0.12 * light
	v.model.rotation.x = lerpf(v.model.rotation.x, _ride.y + k * 0.08 * light + 0.01 * sin(t * 0.9), 1.0 - exp(-dt * 4.0))
	var yr := wrapf(v.rotation.y - v._last_yaw, -PI, PI) / maxf(dt, 0.001)
	v._last_yaw = v.rotation.y
	# a planing hull banks into a turn; a deep displacement hull heels out of it
	var heel := yr * k * 0.35 * light * (-0.6 if v.vdef.get("displacement", false) else 1.0)
	v.model.rotation.z = lerpf(v.model.rotation.z, _ride.z + clampf(heel, -0.25, 0.25) + 0.012 * sin(t * 0.7), 1.0 - exp(-dt * 3.0))
	if wv:
		var lv := Vector3(v.position.x, WaterMap.LEVEL, v.position.z)
		wv.wake(v.eid, lv - fwd * hs.z * 0.46, lv + fwd * hs.z * 0.42, hs.x * 0.5, sp, k, v.visible)
	# spray thrown off the bows of a light boat going hard
	if spray == null and v.weight() < 2 and v.world.fx and v.world.fx.vfx:
		spray = v.world.fx.vfx.vehicles.make_spray(clampf(hs.x / 2.6, 0.8, 1.4))
		spray.position = Vector3(0, -v.position.y + WaterMap.LEVEL + 0.15, -hs.z * 0.22)
		v.add_child(spray)
	if spray:
		var on := k > 0.45 and v.visible
		if on != Vfx.is_emitting(spray):
			Vfx.set_emitting(spray, on)
	# and whatever she is, a bow driven into a wave faster than she can lift to
	# it throws a sheet of spray out either side and leaves the water white
	_slam_wait -= dt
	if _slam_wait <= 0.0 and v.visible and wv and v.world.fx and v.world.fx.vfx:
		var hit := VehicleFx.bow_slam(dig, k, v.weight())
		if OS.has_environment("FL_DEBUG_SLAM"):
			hit = 1.0  # (every bow, as often as it may: to look at the sheets)
		if hit > 0.2:
			_slam_wait = lerpf(1.7, 0.8, hit) * (1.0 + 0.5 * v.weight())
			if _sheets.is_empty():
				_sheets = v.world.fx.vfx.vehicles.make_bow_sheets(clampf(hs.x / 2.6, 0.8, 2.4))
				for i in _sheets.size():
					# (at her shoulders, where the stem's flare turns the water out)
					var e: GeometryInstance3D = _sheets[i]
					e.position = Vector3((i * 2 - 1) * hs.x * 0.3, -v.position.y + WaterMap.LEVEL + 0.1, -hs.z * 0.34)
					v.add_child(e)
			for e: GeometryInstance3D in _sheets:
				Vfx.set_ratio(e, lerpf(0.5, 1.0, hit))
				Vfx.restart_particles(e)
				Vfx.set_emitting(e, true)
			var stem := Vector3(v.position.x, WaterMap.LEVEL, v.position.z) + fwd * hs.z * 0.4
			wv.foam(stem, hs.x * 0.5 + 0.8 * hit, 2.5 + 1.5 * hit, WaterView.BOIL)
			if OS.has_environment("FL_DEBUG_SPRAY"):
				print("SLAM %d t=%.2f dig=%.2f k=%.2f hit=%.2f at %s" % [v.eid, v.world.time, dig, k, hit, v.position])


## Sinking: her bow spray stops.
func sink() -> void:
	if spray:
		Vfx.set_emitting(spray, false)
