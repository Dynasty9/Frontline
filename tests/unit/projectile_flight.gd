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
	# (Vehicle._fire_shell), a fire mission's at least 4.5 s (Rules)
	var shortest := 4.5
	for k: String in Defs.VEHICLES:
		var art: Dictionary = Defs.VEHICLES[k].get("art", {})
		if String(art.get("shell", "")) == "grad":
			shortest = minf(shortest, 2.6 + float(art.min) / 45.0)
	check(Projectile.GRAD_BURN < shortest - 1.0, "the motor is out a second before the first rocket lands (%.1f s of %.1f)" % [Projectile.GRAD_BURN, shortest])


func test_its_flame_goes_out_when_the_motor_has_burnt() -> void:
	var p := _round("grad", 1)
	p._build_grad()
	check(p._flame != null and p._flame.visible, "it leaves with its motor alight")
	p.life_t = Projectile.GRAD_BURN + 0.05
	p._grad_view()
	check(not p._flame.visible, "and coasts dark once it has burnt")
	p.free()


func test_the_coalition_fires_the_bigger_rocket() -> void:
	var lengths: Array[float] = []
	for team in 2:
		var p := _round("grad", team)
		p._build_grad()
		lengths.append(p._flame.position.z)
		p.free()
	check(lengths[0] > lengths[1] + 0.4, "the 227 mm rocket is the longer by half a metre (%.2f, %.2f)" % [lengths[0], lengths[1]])


func test_a_bombs_air_bag_fills_in_a_moment_and_then_holds() -> void:
	var p := _round("bomb", 0)
	p._build_bomb()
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
