extends UnitTest
## Air defence on its own classes: who a launcher picks, when a SAM truck may
## fire, what flares do to each seeker, and what happens to a support aircraft
## that is hit.

class OpenNav extends Nav:
	func vkind_at(_p: Vector3, _tracks := false) -> int:
		return Nav.FREE

	func nearest_walkable(p: Vector3, _vehicle := false, _tracks := false) -> Vector3:
		return p


class Field extends World:
	var events: Array = []
	var removed: Array = []

	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0

	func fx_event(ev: Array) -> void:
		events.append(ev[0])

	func send_msg(_team: int, _kind: String, _text: String, _ping = null) -> void:
		pass

	func push_props(_e: Entity, _props: Dictionary) -> void:
		pass

	func despawn(e: Entity) -> void:
		e.gone = true
		removed.append(e)


var field: Field
var ad: AirDefence
var _next_id := 1
var _made: Array = []


func before_each() -> void:
	super()
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	field.rules = Rules.new(field)
	field.nav = OpenNav.new()
	field.rng.seed = 7
	ad = AirDefence.of(field)
	_next_id = 1
	_made = []


func after_each() -> void:
	for e in _made:
		if is_instance_valid(e):
			e.free()
	field.free()
	super()


func _vehicle(kind: String, team: int, at: Vector3) -> Vehicle:
	var v := Vehicle.new()
	v.world = field
	v.srv = true
	v.team = team
	v.vkind = kind
	v.position = at
	v.eid = _next_id
	_next_id += 1
	field.add_child(v)
	v.on_spawned()
	v.set_process(false)
	v.scan_t = 10000.0
	field.entities[v.eid] = v
	if v not in field.vehicles:
		field.vehicles.append(v)
	_made.append(v)
	return v


func _missile(mk: String, team: int, tgt: Entity) -> Projectile:
	var m := Projectile.new()
	m.world = field
	m.srv = true
	m.ptype = "sam"
	m.mk = mk
	m.team = team
	m.tgt_id = tgt.eid
	m.position = Vector3(0, 2, 0)
	_made.append(m)
	return m


func _sortie(ptype: String, model: String, team: int) -> Projectile:
	var p := Projectile.new()
	p.world = field
	p.srv = true
	p.ptype = ptype
	p.mk = model
	p.team = team
	p.eid = _next_id
	_next_id += 1
	p.position = Vector3(0, 60, -80)
	field.entities[p.eid] = p
	_made.append(p)
	return p


func test_a_shoulder_fired_missile_is_for_aircraft_in_reach_and_nothing_else() -> void:
	var gunner := Soldier.new()
	gunner.team = 0
	gunner.position = Vector3.ZERO
	_made.append(gunner)
	var tank := _vehicle("varsuk", 1, Vector3(0, 0, -60))
	check(not AirDefence.flies(tank), "a tank isn't something that flies")
	check(ad.gunner_target(gunner) == null, "with only a tank in front of him he has nothing to fire at")
	var far := _vehicle("kajman", 1, Vector3(0, 20, -200))
	field.time += 1.0
	check(ad.gunner_target(gunner) == null, "a helicopter 200 m off is out of his reach")
	far.position = Vector3(0, 20, -90)
	field.time += 1.0
	check(ad.gunner_target(gunner) == far, "at 90 m he takes it")
	far.position = Vector3(0, 20, -8)
	field.time += 1.0
	check(ad.gunner_target(gunner) == null, "and not one right on top of him")
	far.position = Vector3(0, 20, -90)
	var own := _vehicle("blackfoot", 0, Vector3(10, 20, -40))
	field.time += 1.0
	check(ad.gunner_target(gunner) == far, "his own side's helicopter, nearer, is left alone")
	own.position = Vector3(0, 20, 500)
	far.position = Vector3(0, 0.5, -90)
	field.time += 1.0
	check(ad.gunner_target(gunner) == null, "a helicopter sitting on the ground isn't an air target")


func test_a_target_with_a_missile_on_its_way_is_left_to_it() -> void:
	var orca := _vehicle("orca", 1, Vector3(0, 20, -90))
	var from := Vector3(0, 1.7, 0)
	check(ad.pick(0, from, 18.0, 120.0) == orca, "the first launcher takes the helicopter")
	var m := _missile("ir", 0, orca)
	ad.missile_away(m)
	check(ad.pick(0, from, 18.0, 120.0) == null, "the next one holds its missile while that one flies")
	ad.missile_gone(m)
	check(ad.pick(0, from, 18.0, 120.0) == orca, "and may fire once it has missed")
	eq(int(field.stats.get("manpads_launch", 0)), 1, "the launch was counted")


func test_a_sam_truck_fires_only_set_up_at_a_target_in_its_envelope() -> void:
	var truck := _vehicle("hemtt_sam", 0, Vector3.ZERO)
	field.time = 100.0
	truck.halted_t = 99.0
	check(not AirDefence.may_launch(truck, 200.0, 0.0), "a second after stopping it isn't ready")
	truck.halted_t = 94.0
	check(AirDefence.may_launch(truck, 200.0, 0.0), "six seconds after, it is")
	check(not AirDefence.may_launch(truck, 40.0, 0.0), "not at something inside its minimum range")
	check(not AirDefence.may_launch(truck, 320.0, 0.0), "nor beyond its reach")
	check(not AirDefence.may_launch(truck, 200.0, 0.8), "nor before the launcher has come round")
	var cheetah := _vehicle("cheetah", 0, Vector3(30, 0, 0))
	cheetah.halted_t = field.time
	check(AirDefence.may_launch(cheetah, 100.0, 0.8), "a gun vehicle's missiles need no setting up")
	check(float(truck.vdef.sam_range) > float(cheetah.vdef.get("sam_range", 160.0)) + 100.0, "the truck far outranges it")


func test_a_missile_leaves_the_raised_pack_the_way_it_points() -> void:
	for kind: String in ["hemtt_sam", "tempest_sam"]:
		var truck := _vehicle(kind, 0, Vector3(10, 0, 20))
		truck.rotation.y = 0.7
		truck.turret_yaw = 1.9
		var rest := truck.weapon_muzzle("gun")
		var mouth := truck.pack_mouth()
		check(mouth.size() == 2, "%s has a pack" % kind)
		var at: Vector3 = mouth[0]
		var dir: Vector3 = mouth[1]
		check(at.y > rest.y + 1.0, "raised, its mouth is well above where it lies travelling")
		check(Defs.flat(at - truck.position).length() > 0.8, "and nowhere near the middle of the truck")
		check(dir.y > 0.5, "it points up at the sky")
		check(Defs.flat(dir).normalized().dot(Defs.dir_of(truck.rotation.y + truck.turret_yaw)) > 0.99, "the way the turntable faces")
	check(_vehicle("cheetah", 0, Vector3.ZERO).pack_mouth().is_empty(), "a gun vehicle has no pack")


func test_a_missile_thrown_out_cold_coasts_until_its_motor_lights() -> void:
	var heli := _vehicle("kajman", 1, Vector3(150, 60, 0))
	for mk: String in ["radar_cold", "ir"]:
		var md := AirDefence.missile(mk)
		check(float(md.ignite) > 0.0, "'%s' leaves its tube before its motor lights" % mk)
		var m := _missile(mk, 0, heli)
		m.position = Vector3(0, 30, 0)
		m.vel = Vector3(0, 0.7, -0.7).normalized() * float(md.eject)  # (thrown away from the target)
		var thrown := m.vel
		m.life_t = float(md.ignite) * 0.5
		m._sam(1.0 / 30.0)
		check(m.vel.length() <= thrown.length() + 0.01, "unlit, nothing pushes it")
		check(m.vel.y < thrown.y, "and it starts to fall")
		check(is_equal_approx(m.vel.x, thrown.x) and is_equal_approx(m.vel.z, thrown.z), "going where it was thrown, not at the target")
		m.life_t = float(md.ignite) + float(md.ramp) + 0.1
		var before := m.vel
		m._sam(1.0 / 30.0)
		check(m.vel.length() > before.length() + 1.0, "lit, it accelerates")
		check(m.vel.normalized().dot((heli.center_point() - m.position).normalized()) > before.normalized().dot((heli.center_point() - m.position).normalized()), "and comes round towards the target")


func test_a_hot_launch_builds_thrust_and_flies_straight_before_it_steers() -> void:
	var heli := _vehicle("kajman", 1, Vector3(150, 60, 0))
	var md := AirDefence.missile("radar")
	eq(float(md.ignite), 0.0, "the Defender's motor lights in the canister")
	var m := _missile("radar", 0, heli)
	m.position = Vector3(0, 30, 0)
	m.vel = Vector3(0, 0.7, -0.7).normalized() * float(md.eject)
	m.life_t = 0.02
	var out := m.vel
	m._sam(1.0 / 30.0)
	var early := m.vel.length() - out.length()
	var turned := out.normalized().angle_to(m.vel.normalized())
	check(early > 0.0 and early < float(md.accel) / 30.0 * 0.6, "barely alight, it has a fraction of its thrust (%.2f m/s gained)" % early)
	check(turned < float(md.turn) / 30.0 * 0.3, "and slow out of the tube, its fins hardly bite (%.3f rad)" % turned)
	m.life_t = float(md.ramp) + 0.5
	m.vel = m.vel.normalized() * float(md.speed) * 0.8
	var fast := m.vel
	m._sam(1.0 / 30.0)
	check(fast.normalized().angle_to(m.vel.normalized()) > turned * 3.0, "at speed it turns hard")
	for mk: String in AirDefence.MISSILES:
		var d: Dictionary = AirDefence.MISSILES[mk]
		check(float(d.len) > 1.0 and float(d.len) < 6.0 and float(d.dia) > 0.05 and float(d.dia) < 0.4, "'%s' is the size of a real round" % mk)
	eq(AirDefence.seeker("radar_cold"), "radar", "a cold-launched radar missile is a radar missile to flares and the tally")


func test_a_radar_shows_its_side_the_aircraft_and_picks_one_in_the_envelope() -> void:
	var truck := _vehicle("tempest_sam", 1, Vector3.ZERO)
	var nearby := _vehicle("blackfoot", 0, Vector3(0, 20, -30))
	var mid := _vehicle("blackfoot", 0, Vector3(0, 20, -250))
	var tank := _vehicle("slammer", 0, Vector3(0, 0, -120))
	var t: Entity = ad.radar_scan(truck)
	check(t == mid, "it engages the one 250 m out, not the one inside its minimum range")
	check(nearby.radar_mask == 2 and mid.radar_mask == 2, "both are on its side's picture")
	eq(tank.radar_mask, 0, "a tank isn't on anyone's radar")
	truck.sam_left = 0
	field.time += 1.0
	check(ad.radar_scan(truck) == null, "out of missiles it has nothing to engage with")


func test_flares_draw_off_heat_seekers_and_never_a_radar_missile() -> void:
	var heli := _vehicle("blackfoot", 1, Vector3(0, 20, -90))
	heli.velocity = Vector3(0, 0, 20)
	var load_v := heli.flares_left
	check(load_v >= 2, "the gunship carries flares (%d)" % load_v)
	var fooled := 0
	for i in 60:
		var m := _missile("ir", 0, heli)
		ad.missile_away(m)
		if m._lure != Vector3.INF:
			fooled += 1
			check(m._lure.z < heli.position.z and m._lure.y < heli.position.y, "the flares fall away behind and below it")
	eq(heli.flares_left, load_v - 1, "one salvo served every missile launched while it burned")
	eq(field.events.count(Fx.DECOYS), 1, "and was shown once")
	check(fooled >= 24 and fooled <= 48, "about six in ten heat-seekers went for it (%d of 60)" % fooled)
	eq(int(field.stats.get("flare_decoy", 0)), fooled, "each one counted")
	field.time += 10.0
	for i in 60:
		var m := _missile("radar", 0, heli)
		ad.missile_away(m)
		check(m._lure == Vector3.INF, "a radar-guided missile takes no notice")
	eq(heli.flares_left, load_v - 2, "(the crew popped them all the same)")
	for i in 6:
		field.time += 10.0
		ad.missile_away(_missile("ir", 0, heli))
	eq(heli.flares_left, 0, "the load runs out")
	var before := int(field.stats.get("flares_popped", 0))
	field.time += 10.0
	var last := _missile("ir", 0, heli)
	ad.missile_away(last)
	check(last._lure == Vector3.INF and int(field.stats.get("flares_popped", 0)) == before, "and then nothing stands between it and the missile")
	heli.rearm()
	eq(heli.flares_left, load_v, "an ammunition truck gives it a fresh load")


func test_an_aircraft_without_dispensers_has_no_answer() -> void:
	var lift := _vehicle("hummingbird", 1, Vector3(0, 20, -90))
	eq(lift.flares_left, 0, "the light helicopter carries none")
	for i in 30:
		var m := _missile("ir", 0, lift)
		ad.missile_away(m)
		check(m._lure == Vector3.INF, "nothing draws the missile off")
	eq(int(field.stats.get("flares_popped", 0)), 0, "no flares")


func test_the_same_seed_decoys_the_same_missiles() -> void:
	var runs: Array = []
	for run in 2:
		field.rng.seed = 41
		field.time += 20.0
		var heli := _vehicle("kajman", 1, Vector3(0, 20, -90))
		var took := ""
		for i in 24:
			var m := _missile("", 0, heli)
			ad.missile_away(m)
			took += "1" if m._lure != Vector3.INF else "0"
		runs.append(took)
	eq(runs[0], runs[1], "the decoyed missiles")
	check("1" in String(runs[0]) and "0" in String(runs[0]), "(some were, some weren't)")


func test_a_marked_support_aircraft_is_driven_off_and_then_shot_down() -> void:
	var jet := _sortie("jet", "buzzard", 1)
	check(not AirDefence.flies(jet), "until it's marked a support aircraft is nobody's target")
	jet.mark_air_target(400.0, 0, 0.6)
	check(AirDefence.flies(jet) and jet in ad.sorties, "marked, the air defence has it")
	check(ad.pick(0, Vector3(0, 2, 0), 0.0, 200.0) == jet, "and a launcher picks it")
	check(not jet.air_hit(200.0), "one shoulder-fired missile doesn't bring it down")
	check(jet.aborted(), "but the pilot breaks off")
	eq(int(field.stats.get("sortie_driven_off", 0)), 1, "driven off, counted")
	check(jet.air_hit(260.0), "a second hit does")
	check(jet in field.removed, "it's gone")
	eq(int(field.stats.get("sortie_shot_down", 0)), 1, "shot down, counted")
	field.time += 1.0
	check(ad.pick(0, Vector3(0, 2, 0), 0.0, 200.0) == null, "nothing left to shoot at")


func test_a_gunship_on_station_leaves_when_hit_hard_and_a_drone_presses_on() -> void:
	var gunship := _sortie("ac130", "ac130", 0)
	var d: Dictionary = AirDefence.sortie_def("ac130", "ac130")
	gunship.mark_air_target(float(d.hp), int(d.flares), float(d.abort))
	gunship.life_t = Projectile.AC_IN + 6.0
	gunship.stay = 40.0
	gunship.air_hit(420.0)
	check(not gunship.aborted(), "one SAM hurts it")
	gunship.air_hit(260.0)
	check(gunship.aborted(), "a second hit sends it home")
	near(gunship.stay, 6.0, 0.01, "its time on station ends there")
	var drone := _sortie("ac130", "greyhawk", 0)
	var dd: Dictionary = AirDefence.sortie_def("greyhawk", "ac130")
	drone.mark_air_target(float(dd.hp), int(dd.flares), float(dd.abort))
	drone.air_hit(200.0)
	check(not drone.aborted(), "nobody aboard a drone to think better of it")
	check(drone.air_hit(200.0), "it flies until it's shot down")
	var m := _missile("radar", 1, gunship)
	gunship.flare_t = -100.0
	ad.missile_away(m)
	eq(gunship.flares_left, int(d.flares) - 1, "the gunship pops flares at a launch too")


func test_only_a_marked_sortie_takes_hits() -> void:
	var plane := _sortie("jet", "jet", 0)
	check(not plane.air_hit(1000.0), "an unmarked aircraft can't be hit")
	check(not plane.gone, "and flies on")
	var client := _sortie("jet", "jet", 0)
	client.srv = false
	client.mark_air_target(400.0)
	check(client.air_hp == 0.0, "a client's copy is never a target: the host decides")


func test_a_freed_sortie_leaves_the_list_and_a_gun_vehicle_looks_past_it() -> void:
	var gun := _vehicle("cheetah", 0, Vector3.ZERO)
	var gone := _sortie("jet", "buzzard", 1)
	gone.mark_air_target(400.0, 0, 0.6)
	var other := _sortie("jet", "buzzard", 1)
	other.position = Vector3(0, 60, -60)
	other.mark_air_target(400.0, 0, 0.6)
	eq(ad.sorties.size(), 2, "both marked aircraft are listed")
	# (freed between the contact sweeps: shot down and cleared away, or home)
	gone.free()
	var seen := ad.sortie_for(gun)
	check(seen == other, "the gun vehicle finds the one still flying")
	eq(ad.sorties.size(), 1, "and the freed one is off the list")
