extends UnitTest
## Exercise real flight and vehicle phases without map generation or rendering.

class FlightNav extends Nav:
	func vkind_at(_p: Vector3, _tracks := false) -> int:
		return Nav.FREE

	func nearest_walkable(p: Vector3, _vehicle := false, _tracks := false) -> Vector3:
		return p


class FlightRules extends Rules:
	var destinations: Array = []
	var delivered := 0

	func fobs(_team: int, _include_wrecked := true) -> Array:
		return destinations

	func note_income(_team: int, amount: int) -> void:
		delivered += amount


class Field extends World:
	var floor_height := 0.0

	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return floor_height

	func fx_event(_ev: Array) -> void:
		pass

	func send_msg(_team: int, _kind: String, _text: String, _ping = null) -> void:
		pass


var field: Field


func test_helicopters_fly_by_attitude_bank_into_turns_climb_out_glide_in() -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	field.rules = FlightRules.new(field)
	field.nav = FlightNav.new()
	for hz in [30, 60]:
		_dynamics(hz)
		_piloting(hz)
		_profile(hz)
		_phases(hz)
		_retask(hz)
	_replication()
	_crashes()
	var a := _trajectory(30)
	var b := _trajectory(60)
	var repeat := _trajectory(30)
	_check("identical inputs repeat exactly", a == repeat)
	_check("30/60 Hz position agrees within half a metre", a.distance_to(b) < 0.5)


func _check(label: String, ok: bool) -> void:
	check(ok, label)


func _vehicle(kind := "hummingbird", altitude := 16.0, host := false) -> Vehicle:
	var v := Vehicle.new()
	v.world = field
	v.srv = host
	v.team = 0
	v.vkind = kind
	v.position = Vector3(0, altitude, 0)
	field.add_child(v)
	v.on_spawned()
	v.set_process(false)
	v.scan_t = 10000.0
	return v


func _dynamics(hz: int) -> void:
	var dt := 1.0 / hz
	var v := _vehicle()
	_check("spawn creates helicopter controller", v.flight != null)
	var bounds := true
	for i in hz * 3:
		var old := v.velocity
		var yaw := v.rotation.y
		v.heli_pilot.fly_to(Vector3(0, 16, -500), dt)
		bounds = bounds and Defs.flat(v.velocity - old).length() <= 8.0 * dt + 0.0001
		bounds = bounds and absf(wrapf(v.rotation.y - yaw, -PI, PI)) <= 1.8 * dt + 0.0001
	_check("acceleration and yaw bounds", bounds)
	_check("forward acceleration pitches nose down", v.flight_pitch < -0.05)
	var before := v.velocity
	v.heli_pilot.fly_to(Vector3(0, 16, 500), dt)
	_check("reversal preserves forward momentum", v.velocity.dot(before) > 0.0)
	_check("reversal acceleration bounded", (v.velocity - before).length() <= 8.0 * dt + 0.0001)
	for i in hz * 3 / 2:
		v.heli_pilot.fly_to(v.position, dt, 0.0)
	_check("braking flares nose up", v.flight_pitch > 0.05)
	v.free()
	v = _vehicle()
	v.velocity = Vector3(0, 0, -15)
	before = v.velocity
	v.heli_pilot.fly_to(Vector3(100, 16, 0), dt)
	_check("side turn preserves momentum", v.velocity.z < -14.0)
	for i in hz:
		v.heli_pilot.fly_to(Vector3(100, 16, 0), dt, 0.0)
	_check("sideways acceleration banks", absf(v.flight_roll) > 0.05)
	v.free()
	v = _vehicle()
	var goal := v.position
	bounds = true
	var last_rate := 0.0
	for i in hz * 10:
		var yaw := v.rotation.y
		v.heli_pilot.fly_to(goal, dt, PI)
		bounds = bounds and absf(wrapf(v.rotation.y - yaw, -PI, PI)) <= 1.8 * dt + 0.0001
		bounds = bounds and absf(v.flight.yaw_rate - last_rate) <= 4.0 * dt + 0.0001
		last_rate = v.flight.yaw_rate
	_check("180 degree hover yaw has bounded rate and acceleration", bounds)
	_check("stationary hover has no orbit or drift", v.position == goal and v.velocity == Vector3.ZERO)
	_check("stationary yaw does not bank", is_zero_approx(v.flight_roll) and is_zero_approx(v.flight_pitch))
	var previous_yaw := v.rotation.y
	v.heli_pilot.fly_to(Vector3(999, 99, 999), 0.0)
	_check("zero time does not move helicopter", v.position == goal and v.rotation.y == previous_yaw)
	_check("stationary yaw reaches requested heading", absf(wrapf(v.rotation.y - PI, -PI, PI)) < 0.01)
	v.free()
	v = _vehicle("hummingbird", 0.15)
	bounds = true
	for i in hz * 12:
		var old := v.velocity.y
		v.heli_pilot.fly_to(Vector3(0, 16, 0), dt)
		bounds = bounds and absf(v.velocity.y - old) <= 4.0 * dt + 0.0001 and absf(v.velocity.y) <= 6.0001
	_check("climb acceleration and speed bounded", bounds)
	_check("climb settles without teleport", v.flight.settled(v, Vector3(0, 16, 0)))
	bounds = true
	var contact := 0.0
	for i in hz * 14:
		var old := v.velocity.y
		var airborne := v.position.y > 0.15001
		v.heli_pilot.fly_to(Vector3(0, 0.15, 0), dt)
		if airborne and v.position.y <= 0.15001:
			contact = maxf(contact, -old)
		elif airborne:
			bounds = bounds and absf(v.velocity.y - old) <= 4.0 * dt + 0.0001
		bounds = bounds and v.position.y >= 0.14999
	_check("descent acceleration bounded and no ground penetration", bounds)
	_check("touchdown is gentle", contact < 0.6)
	_check("touchdown settles", v.flight.settled(v, Vector3(0, 0.15, 0)))
	field.floor_height = -5.0
	for i in hz:
		v.heli_pilot.fly_to(Vector3(0, -5, 0), dt)
	_check("crater cannot pull helicopter below sea level", v.position.y >= 0.15)
	field.floor_height = 2.0
	v.position.y = 2.15
	v.velocity = Vector3.ZERO
	for i in hz:
		v.heli_pilot.fly_to(Vector3(0, 0, 0), dt)
	_check("raised landing ground respected", v.position.y >= 2.15)
	field.floor_height = 0.0
	v.free()
	var light := _vehicle()
	var loaded := _vehicle()
	var cargo := _vehicle("tank", 0.0)
	loaded.sling_cargo = cargo
	for i in hz * 2:
		light.heli_pilot.fly_to(Vector3(0, 16, -500), dt)
		loaded.heli_pilot.fly_to(Vector3(0, 16, -500), dt)
	_check("sling load reduces acceleration", loaded.speed < light.speed * 0.6)
	for i in hz * 15:
		light.heli_pilot.fly_to(Vector3(0, 16, -1000), dt)
		loaded.heli_pilot.fly_to(Vector3(0, 16, -1000), dt)
	_check("sling load reduces cruise speed", loaded.speed <= float(loaded.vdef.speed) * 0.65 + 0.05)
	light.free()
	loaded.free()
	cargo.free()


## How a pilot flies her: the attitude comes first and the acceleration
## follows it; in forward flight she banks into turns with her nose on the
## flight path; a heavy lifter answers more slowly than a scout.
func _piloting(hz: int) -> void:
	var dt := 1.0 / hz
	var v := _vehicle()
	v.heli_pilot.fly_to(Vector3(0, 16, -500), dt)
	_check("first tick tilts the disc rather than jumping to speed", Defs.flat(v.velocity).length() < 0.05)
	var dipped_at := -1.0
	var moving_at := -1.0
	for i in hz * 2:
		v.heli_pilot.fly_to(Vector3(0, 16, -500), dt)
		if dipped_at < 0.0 and v.flight_pitch < -0.05:
			dipped_at = i * dt
		if moving_at < 0.0 and Defs.flat(v.velocity).length() > 1.0:
			moving_at = i * dt
	_check("nose dips before she gathers speed", dipped_at >= 0.0 and moving_at > dipped_at)
	v.free()
	# a turn at cruise speed is a banked arc, not a skid
	v = _vehicle("ghosthawk")
	var vmax := float(v.vdef.speed)
	v.velocity = Vector3(0, 0, -vmax)
	var bank := 0.0
	var slowest := vmax
	var slip := 0.0
	for i in hz * 10:
		v.heli_pilot.fly_to(Vector3(260, 16, -160), dt)
		bank = minf(bank, v.flight_roll)
		var spd := Defs.flat(v.velocity).length()
		slowest = minf(slowest, spd)
		if spd > vmax * 0.6:
			slip = maxf(slip, absf(wrapf(v.rotation.y - Defs.yaw_of(v.velocity), -PI, PI)))
	_check("a right turn at speed banks right", bank < -0.2)
	_check("the nose stays on the flight path in forward flight", slip < 0.12)
	_check("a 60 degree turn at speed keeps most of its speed", slowest > vmax * 0.7)
	v.free()
	# coming round to a goal behind her, she turns rather than flies backwards
	v = _vehicle("ghosthawk")
	v.velocity = Vector3(0, 0, -vmax)
	var backwards := 0.0
	for i in hz * 12:
		v.heli_pilot.fly_to(Vector3(0, 16, 300), dt)
		backwards = maxf(backwards, -Defs.flat(v.velocity).dot(Defs.dir_of(v.rotation.y)))
	_check("a reversal at speed is flown as a turn", backwards < 3.0 and v.velocity.z > vmax * 0.8)
	v.free()
	var mohawk := _scratch("mohawk")
	var pawnee := _scratch("pawnee")
	var heavy := HelicopterFlight.spec(mohawk)
	var light := HelicopterFlight.spec(pawnee)
	_check("a heavy lifter answers the cyclic slower than a scout", float(heavy.cyclic) < float(light.cyclic) * 0.6)
	_check("a scout banks harder than a heavy lifter", float(light.bank) > float(heavy.bank))
	mohawk.free()
	pawnee.free()


## The flight profile: rotor wound up before lift-off, a hover check, a
## climbing departure, a glide path down to a low hover, a gentle landing.
func _profile(hz: int) -> void:
	var dt := 1.0 / hz
	var v := _vehicle("ghosthawk", 0.15)
	v.rotor_rpm = HeliPilot.ROTOR_IDLE
	v.heli_pilot.rotor_idle = 30.0
	v.lift_dest = Vector3(0, 0, -300)
	var t := 0.0
	var lifted := -1.0
	var rpm_at_lift := 0.0
	var spooling_flag := false
	var climb_out_ok := true
	var first_fast_agl := -1.0
	var glide_ok := false
	var slow_sink := 0.0
	var over_spot_agl := 99.0
	var tail_ok := true
	var tail := float(v.vdef.size.z) * 0.5
	while t < 60.0:
		v.sim(dt)
		t += dt
		var agl := v.position.y - 0.0
		var spd := Defs.flat(v.velocity).length()
		var d := Defs.flat(Vector3(0, 0, -300) - v.position).length()
		if lifted < 0.0:
			spooling_flag = spooling_flag or (v.flags & Vehicle.F_SPOOL) != 0
			if agl > 0.3:
				lifted = t
				rpm_at_lift = v.rotor_rpm
		if first_fast_agl < 0.0 and spd > 8.0:
			first_fast_agl = agl
		# leaving, never racing along just over the ground
		if d > 60.0 and agl < 3.0 and spd > 4.5:
			climb_out_ok = false
		# coming in, already descending while still moving along
		if d < 70.0 and d > 50.0 and agl < 15.0 and spd > 6.0:
			glide_ok = true
		if spd < 4.0 and agl > 3.0:
			slow_sink = maxf(slow_sink, -v.velocity.y)
		if d < 3.0 and over_spot_agl == 99.0:
			over_spot_agl = agl
		if agl < 6.0 and agl > 0.3:
			tail_ok = tail_ok and v.flight_pitch <= asin(clampf((agl - 0.6) / tail, 0.0, 1.0)) + 0.07
		if v.lift_phase == 0 and lifted > 0.0:
			break
	_check("rotor winds up before lift-off", spooling_flag and lifted > 1.5 and rpm_at_lift > 0.99)
	_check("climbs out while gathering speed, not straight up first", first_fast_agl > 3.0 and first_fast_agl < 14.0 and climb_out_ok)
	_check("comes down a glide path while still moving", glide_ok)
	_check("slow descents stay out of its own downwash", slow_sink < 2.4)
	_check("arrives over the spot in a low hover, not from cruise height", over_spot_agl < 4.0)
	_check("no tail-striking flare near the ground", tail_ok)
	_check("lands on the spot", v.lift_phase == 0 and Defs.flat(v.position - Vector3(0, 0, -300)).length() < 0.7)
	v.free()


func _scratch(kind: String) -> Vehicle:
	var v := Vehicle.new()
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	return v


func _phases(hz: int) -> void:
	var dt := 1.0 / hz
	var lift := _vehicle("hummingbird", 0.15)
	lift.lift_dest = Vector3(45, 0, -30)
	var visited := {}
	for i in hz * 60:
		visited[lift.lift_phase] = true
		lift.troop_lift.tick(dt)
	_check("lift completes climb cruise and landing", visited.has_all([0, 1, 2, 3]) and lift.lift_phase == 0)
	_check("lift lands at destination", lift.position.distance_to(Vector3(45, 0.15, -30)) < 0.2)
	lift.position.y = 16.0
	lift.velocity = Vector3(10, 0, 0)
	lift.order_stop()
	var hold := lift.flight_hold
	for i in hz * 20:
		lift.troop_lift.tick(dt)
	_check("stop order settles in hover", lift.lift_phase == 7 and lift.position.distance_to(hold) < 0.1 and lift.velocity.length() < 0.01)
	lift.free()
	var attack := _vehicle("pawnee", 22.0)
	attack.gunship.dest = Vector3(50, 0, 30)
	for i in hz * 30:
		attack.gunship.tick(dt)
	_check("attack helicopter reaches and holds destination", Defs.flat(attack.position - attack.gunship.dest).length() < 0.1 and attack.speed < 0.01)
	attack.free()
	var supply := _vehicle("huron", 0.15)
	var home := Structure.new()
	var fob := Structure.new()
	field.add_child(home)
	field.add_child(fob)
	home.team = 0
	fob.team = 0
	fob.position = Vector3(45, 0, 30)
	supply.heli_home = home
	var rules := field.rules as FlightRules
	rules.destinations = [fob]
	var initial_supply := fob.supply
	visited = {}
	for i in hz * 100:
		visited[supply.supply_heli.phase] = true
		supply.supply_heli.tick(dt)
		if visited.has(SupplyHeli.Phase.LAND_HOME) and supply.supply_heli.phase == SupplyHeli.Phase.ON_PAD:
			break
	_check("supply flies all eight mission phases", visited.has_all(SupplyHeli.Phase.values()))
	_check("supply delivers once and returns home", fob.supply == initial_supply + int(supply.vdef.get("load", 80)) and supply.supply_heli.phase == SupplyHeli.Phase.ON_PAD and supply.position.distance_to(Vector3(0, 0.15, 0)) < 0.7)
	# A blast can raise the lip under a pad after the descent was planned.
	supply.position = Vector3(9, 5, 0)
	supply.velocity = Vector3.ZERO
	supply.supply_heli.phase = SupplyHeli.Phase.LAND_OUT
	supply.flight_hold = Vector3(9, 0.15, 0)
	field.floor_height = 0.8
	for i in hz * 20:
		supply.supply_heli.tick(dt)
		if supply.supply_heli.phase == SupplyHeli.Phase.UNLOAD:
			break
	_check("supply landing adapts to newly raised ground", supply.supply_heli.phase == SupplyHeli.Phase.UNLOAD and supply.position.y >= 0.94999)
	field.floor_height = 0.0
	rules.destinations.clear()
	supply.free()
	home.free()
	fob.free()
	var tank := _vehicle("tank", 0.0)
	_check("ground vehicle never gets flight controller", tank.flight == null)
	tank.free()


## Shot down in the air she falls, she doesn't vanish: spinning in, or
## autorotating down to a heavy landing, and the wreck lies where she hit.
func _crashes() -> void:
	var dt := 1.0 / 30.0
	for mode: int in [HeliCrash.SPIN, HeliCrash.AUTOROTATE]:
		var v := _vehicle("ghosthawk", 16.0, true)
		v.eid = 900 + mode
		v.velocity = Vector3(0, 0, -15)
		v.crash_mode_next = mode
		var shot_at := v.position
		v.take_damage(v.max_hp * 2.0, null)
		_check("shot down in the air, she falls rather than vanishing (mode %d)" % mode, not v.gone and v.crashing == mode)
		var spin := 0.0
		var sink := 0.0
		var flare := -1.0
		var impact_sink := 0.0
		var last := v.position
		var t := 0.0
		while is_instance_valid(v) and not v.gone and t < 16.0:
			last = v.position
			impact_sink = -v.velocity.y
			v.sim(dt)
			t += dt
			if not is_instance_valid(v) or v.gone:
				break
			spin = maxf(spin, absf(v.yaw_rate))
			sink = maxf(sink, -v.velocity.y)
			if v.position.y < 6.0:
				flare = maxf(flare, v.flight_pitch)
			if (v.flags & Vehicle.F_CRASH) == 0:
				break
		var down := not is_instance_valid(v) or v.gone
		_check("she comes down within seconds (mode %d)" % mode, down and t > 1.0 and t < 8.0)
		_check("she carries her speed down with her (mode %d)" % mode, Defs.flat(last - shot_at).length() > 8.0)
		if mode == HeliCrash.SPIN:
			_check("with the tail gone she spins against the rotor's torque", spin > 3.0)
		else:
			_check("autorotating, she glides down steeply rather than dropping", sink < 9.5 and spin < 1.0)
			_check("and flares before she hits", flare > 0.2 and impact_sink < 4.5)
		var wreck: Structure = null
		for st in field.structures:
			if st.skind == "wreck" and st.vk == "ghosthawk" and Defs.flat(st.position - last).length() < 3.0:
				wreck = st
		_check("her wreck lies where she hit, not under where she was shot (mode %d)" % mode, wreck != null)
		if wreck:
			_check("a spin-in leaves her on her side, a heavy landing slumped upright (mode %d)" % mode, absf(wreck.tilt.y) > 1.1 if mode == HeliCrash.SPIN else absf(wreck.tilt.y) < 0.3)
			_check("her wreck keeps her paint, to burn and blacken (mode %d)" % mode, not wreck.wreck_finish.is_empty())
			_check("and the clients are sent it, to build her the same (mode %d)" % mode, wreck.get_props().get("wreck_finish", {}) == wreck.wreck_finish)
			field.despawn(wreck)
	# a wreck's rotor keeps each blade apart, so it can be broken up; a flying
	# helicopter's blades are one part
	var wreck_model := VehicleModels.build("ghosthawk", 0, 3, false, true)
	var flying_model := VehicleModels.build("ghosthawk", 0, 3)
	var apart := wreck_model.blades.get_children().filter(func(n): return n is Node3D and not n is MeshInstance3D).size()
	var together := flying_model.blades.get_children().filter(func(n): return n is Node3D and not n is MeshInstance3D).size()
	_check("a wreck's rotor blades are separate parts, a flying one's are not", apart == 4 and together == 0)
	wreck_model.root.free()
	flying_model.root.free()
	var low := _vehicle("ghosthawk", 0.15, true)
	low.eid = 950
	low.take_damage(low.max_hp * 2.0, null)
	_check("destroyed on the ground she burns where she sits", low.gone or not is_instance_valid(low))


func _replication() -> void:
	var v := _vehicle()
	var copy := _vehicle()
	v.flight_pitch = -0.32
	v.flight_roll = 0.43
	v.sling_eid = 12345
	v.flags = Vehicle.F_GROUND
	var b := StreamPeerBuffer.new()
	v.write_state(b)
	b.put_u32(0x12345678)
	b.seek(0)
	copy.read_state(b)
	_check("state roundtrip consumes complete packet", b.get_available_bytes() == 4 and b.get_u32() == 0x12345678)
	_check("signed pitch and roll survive replication", absf(copy.flight_pitch - v.flight_pitch) < 0.001 and absf(copy.flight_roll - v.flight_roll) < 0.001)
	_check("existing state fields survive replication", copy.sling_eid == v.sling_eid and copy.flags == v.flags and copy.team == v.team)
	v.free()
	copy.free()


func _trajectory(hz: int) -> Vector3:
	var v := _vehicle()
	for i in hz * 8:
		v.heli_pilot.fly_to(Vector3(70, 25, -80), 1.0 / hz)
	var result := v.position
	v.free()
	return result


func _retask(hz: int) -> void:
	var dt := 1.0 / hz
	var lift := _vehicle("ghosthawk", 6.0)
	lift.lift_phase = TroopLift.Phase.LAND
	lift.lift_dest = Vector3.ZERO
	lift.velocity = Vector3(0, -3, 0)
	var old := lift.velocity
	lift.order_move(Vector3(50, 0, 50))
	_check("new order cancels landing without changing momentum", lift.lift_phase == 2 and lift.velocity == old)
	lift.troop_lift.tick(dt)
	_check("landing retask climbs smoothly", absf(lift.velocity.y - old.y) <= 4.0 * dt + 0.0001)
	lift.free()
	lift = _vehicle("ghosthawk", 16.0)
	var cargo := _vehicle("technical", 0.0)
	cargo.eid = 77
	cargo.position = Vector3(15, 0, 15)
	lift.order_sling(cargo)
	var visited := {}
	for i in hz * 40:
		visited[lift.lift_phase] = true
		lift.troop_lift.tick(dt)
		if lift.sling_cargo == cargo and lift.position.y > 15.9:
			break
	_check("sling pickup approaches and hooks from hover", visited.has_all([5, 6]) and lift.sling_cargo == cargo and cargo.slung_by == lift)
	var swing := 0.0
	for i in hz * 3:
		lift.heli_pilot.fly_to(lift.position + Vector3(0, 0, -200), dt)
		lift.sling.tick(dt)
		swing = maxf(swing, lift.sling.swing.length())
	_check("the load lags behind on its cable as she accelerates", swing > 0.2 and lift.sling.swing.z > 0.0)
	lift.velocity = Vector3(5, 0, 0)
	lift.order_stop()
	var hold := lift.flight_hold
	for i in hz * 20:
		lift.troop_lift.tick(dt)
	_check("stop retains live sling cargo in stable hover", lift.sling_cargo == cargo and cargo.slung_by == lift and lift.position.distance_to(hold) < 0.1 and lift.velocity.length() < 0.01)
	lift.order_move(Vector3(50, 0, 50))
	var swing_at_release := 99.0
	for i in hz * 60:
		var before := lift.sling.swing.length()
		lift.troop_lift.tick(dt)
		if lift.sling_cargo == null:
			swing_at_release = before
			break
	_check("the load is set down once it has stopped swinging", swing_at_release < 0.45)
	_check("resume after pickup delivers sling cargo", lift.sling_cargo == null and cargo.slung_by == null and Defs.flat(cargo.position - Vector3(50, 0, 50)).length() < 0.8)
	lift.free()
	cargo.free()
