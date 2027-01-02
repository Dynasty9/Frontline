extends UnitTest
## Rounds in the air (Projectile, the view of them): a Grad's motor burning out
## on the way up, the bomb's air bag filling behind it.


## A rocket built for the eye alone, with no world round it.
func _round(ptype: String, team: int) -> Projectile:
	var p := Projectile.new()
	p.ptype = ptype
	p.team = team
	p.model = Node3D.new()
	p.add_child(p.model)
	return p


func test_a_grad_burns_out_before_the_shortest_flight_lands() -> void:
	# a launcher's rockets are in the air 2.6 s plus a second for every 45 m
	# (VehicleArtillery._fire_shell), a fire mission's at least 4.5 s (Rules)
	var shortest := 4.5
	for k: String in Defs.VEHICLES:
		var art: Dictionary = Defs.VEHICLES[k].get("art", {})
		if String(art.get("shell", "")) == "grad":
			shortest = minf(shortest, 2.6 + float(art.min) / 45.0)
	check(Projectile.GRAD_BURN < shortest - 1.0, "the motor is out a second before the first rocket lands (%.1f s of %.1f)" % [Projectile.GRAD_BURN, shortest])


func test_its_flame_goes_out_when_the_motor_has_burnt() -> void:
	var p := _round("grad", 1)
	ProjectileModels.grad(p)
	check(p._flame != null and p._flame.visible, "it leaves with its motor alight")
	p.life_t = Projectile.GRAD_BURN + 0.05
	p._grad_view()
	check(not p._flame.visible, "and coasts dark once it has burnt")
	p.free()


func test_the_coalition_fires_the_bigger_rocket() -> void:
	var lengths: Array[float] = []
	for team in 2:
		var p := _round("grad", team)
		ProjectileModels.grad(p)
		lengths.append(p._flame.position.z)
		p.free()
	check(lengths[0] > lengths[1] + 0.4, "the 227 mm rocket is the longer by half a metre (%.2f, %.2f)" % [lengths[0], lengths[1]])


func test_a_bombs_air_bag_fills_in_a_moment_and_then_holds() -> void:
	var p := _round("bomb", 0)
	ProjectileModels.bomb(p)
	var packed := p._ballute.scale.x
	check(packed < 0.3, "it leaves the rack with the bag still packed")
	var t := 0.0
	while t < 0.5:
		p._ballute_view(1.0 / 30.0)
		t += 1.0 / 30.0
	near(p._ballute.scale.x, 1.0, 0.06, "it's full in half a second")
	for i in 60:
		p._ballute_view(1.0 / 30.0)
		check(p._ballute.scale.x > 0.9 and p._ballute.scale.x < 1.1, "and only shakes after that")
		check(absf(p._ballute.rotation.x) < 0.1 and absf(p._ballute.rotation.y) < 0.1, "a few degrees either way")
	p.free()


## Its flame, frame by frame for `secs` seconds: [shown at first, lit at, out at].
func _burn(p: Projectile, secs: float) -> Array:
	var lit := -1.0
	var out := -1.0
	var first := false
	var t := 0.0
	var i := 0
	while t < secs:
		var on := p._burning(1.0 / 30.0)
		t += 1.0 / 30.0
		if i == 0:
			first = on
		if on and lit < 0.0:
			lit = t
		if not on and lit >= 0.0 and out < 0.0:
			out = t
		i += 1
	return [first, lit, out]


func test_an_rpg_lights_its_motor_clear_of_the_firer_and_coasts_dark() -> void:
	for kind: String in ["rocket", "recoilless"]:
		var p := _round(kind, 1)
		ProjectileModels.rocket(p)
		p._unlit = p._ignite_after() > 0.0
		var b := _burn(p, 3.0)
		check(not b[0], "%s: kicked out of the tube dark" % kind)
		# (at 60 and 90 m/s: lit a dozen and twenty metres out)
		check(b[1] > 0.15 and b[1] < 0.3, "%s: its motor lights a few metres out (%.2f s)" % [kind, b[1]])
		check(b[2] > b[1] + 0.6 and b[2] < b[1] + 1.2, "%s: burns a second or so, then flies on dark (out at %.2f s)" % [kind, b[2]])
		check(not p._flame.visible, "%s: its flame is out" % kind)
		p.free()


func test_an_rpg_screws_through_the_air_but_goes_where_it_was_aimed() -> void:
	eq(Projectile.corkscrew(0.0, 2.0), Vector2.ZERO, "dead straight until its motor lights")
	var widest := 0.0
	var turned := 0.0
	var was := Projectile.corkscrew(0.3, 2.0)
	for i in 120:
		var off := Projectile.corkscrew(0.3 + i / 120.0, 2.0)
		widest = maxf(widest, off.length())
		turned += was.angle_to(off)
		was = off
	check(widest > 0.2 and widest <= Projectile.SCREW + 0.001, "a hand's breadth or two off its line, never more (%.2f m)" % widest)
	check(absf(turned) > TAU * 3.0, "going round several times a second (%.1f turns)" % (absf(turned) / TAU))
	for kind: String in ["rocket", "recoilless"]:
		check(_shoulder(kind, false), "%s: flies free" % kind)
	check(not _shoulder("rocket", true), "a helicopter's rocket doesn't")
	check(not _shoulder("atgm", false), "nor does a guided missile")


func _shoulder(kind: String, rail: bool) -> bool:
	var p := Projectile.new()
	p.ptype = kind
	p._rail = rail
	var free_flying := p._shouldered()
	p.free()
	return free_flying


func test_an_anti_tank_missile_burns_all_the_way_and_rolls() -> void:
	var p := _round("atgm", 0)
	ProjectileModels.rocket(p)
	p._unlit = p._ignite_after() > 0.0
	check(p._beacon != null, "it carries its tracking flare")
	var b := _burn(p, 6.0)
	check(not b[0] and b[1] > 0.2, "its flight motor lights once it's clear of the tube")
	check(b[2] < 0.0, "and burns until it's there")
	var r0 := p._body.rotation.z
	p._atgm_view(0.1)
	check(absf(p._body.rotation.z - r0) > 0.3, "it rolls as it flies")
	check(p._body.position.length() < 0.25, "weaving only a little off its line (%.2f m)" % p._body.position.length())
	p.free()


func test_a_shoulder_fired_missile_burns_out_and_coasts_on() -> void:
	var p := _round("sam", 0)
	p.mk = "ir"
	ProjectileModels.rocket(p)
	p._unlit = p._ignite_after() > 0.0
	var md := AirDefence.missile("ir")
	var b := _burn(p, float(md.life))
	near(b[1], float(md.ignite), 0.05, "its flight motor lights clear of the gunner")
	check(b[2] > 0.0 and b[2] < float(md.life) - 1.0, "and is spent with a long way still to coast (out at %.2f s)" % b[2])
	p.free()
	var big := _round("sam", 0)
	big.mk = "radar"
	ProjectileModels.rocket(big)
	check(_burn(big, 8.0)[2] < 0.0, "a big radar missile burns the whole way")
	big.free()


func test_an_rpgs_fins_spring_out_as_it_leaves_the_tube() -> void:
	for kind: String in ["rocket", "recoilless"]:
		var p := _round(kind, 1)
		ProjectileModels.rocket(p)
		check(p._fins.size() == 4, "%s: four fins" % kind)
		var square := PI * 0.25
		check(absf(p._fins[0].rotation.z - square) > 1.0, "%s: folded round the boom in the tube" % kind)
		var past := false
		for i in 6:
			p._air_t += 1.0 / 60.0
			p._fin_view(1.0 / 60.0)
			past = past or p._fins[0].rotation.z < square
		check(past, "%s: they flick a touch past square" % kind)
		p._air_t = 0.2
		var r0 := p._body.rotation.z
		p._fin_view(0.1)
		for i in 4:
			near(p._fins[i].rotation.z, PI * 0.25 + PI * 0.5 * i, 0.01, "%s: and stand out square a few metres on" % kind)
		check(absf(p._body.rotation.z - r0) > 0.5, "%s: then it spins on its canted fins" % kind)
		p.free()


func test_a_grenade_machine_guns_burst_waits_for_its_grenade() -> void:
	var w: Dictionary = Defs.WEAPONS.gmg
	near(GunFx.flight_time("gmg", float(w.range)), 0.4, 0.05, "at full range its grenade is in the air four tenths of a second")
	check(GunFx.flight_time("gmg", 20.0) < 0.1, "a close one bursts almost as it's fired")
	check(GunFx.flight_time("ac", 100.0) < 0.12, "a cannon shell is there in a tenth of a second")


func test_a_decoy_flare_is_stopped_by_the_air_and_sinks_as_it_burns() -> void:
	# kicked out down and to the side of a jet at 110 m/s
	var v0 := Vector3(110, 0, 0) + Vector3(0, -0.8, 0.6).normalized() * 32.0
	var o := Vector3(0, 60, 0)
	var v := GunFx.drag_vel(v0, GunFx.DECOY_DRAG, 1.5)
	check(Vector2(v.x, v.z).length() < 12.0, "the air has all but stopped it in a second and a half (%.1f m/s)" % Vector2(v.x, v.z).length())
	var end := GunFx.drag_at(o, v0, GunFx.DECOY_DRAG, 3.5)
	check(end.x < 70.0, "it falls behind the jet, not far along its path (%.0f m on)" % end.x)
	check(o.y - end.y > 15.0, "and sinks as it burns (%.0f m down)" % (o.y - end.y))
	check(GunFx.drag_at(o, v0, GunFx.DECOY_DRAG, 0.0).is_equal_approx(o), "the smoke starts where the pellet leaves")
	v = GunFx.drag_vel(v0, GunFx.DECOY_DRAG, 3.5)
	check(absf(v.y + 9.8 / GunFx.DECOY_DRAG) < 0.5 and Vector2(v.x, v.z).length() < 0.2, "falling at its own slow pace by the time it burns out")


func test_a_motor_lights_its_own_smoke() -> void:
	var air := AirLights.new()
	var flame := Node3D.new()
	ProjectileModels.light_smoke(air, flame, 1.0, 1.6)
	check(air._motors.size() == 1 and air._motors[0][0] == flame, "the missile's flame is among the lights in the air")
	flame.free()
	air.free()
