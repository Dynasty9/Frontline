extends "res://scripts/main.gd"
## Wheeled vehicles sent to a spot 40 m behind them, in a walled street
## (14 m between the walls) and on a bridge (7.8 m, parapets either side).
## In the street a short wheelbase comes round in one sweep and a long one
## makes a three-point turn; on the bridge there's no room to turn at all,
## so they back along it. Either way they get there and don't grind
## against the walls.

const KINDS := ["humvee", "technical", "btr"]
var runs: Array = []  # [vehicle, destination, where, arrived at, hang-ups, metres reversed, was backing off]
var start_time := 0.0
var unstick0 := 0


func _process(dt: float) -> void:
	super._process(dt)
	if not world or not world.rules or world.time < 0.05:
		return
	if runs.is_empty():
		_setup()
		start_time = world.time
		unstick0 = int(world.stats.get("veh_unstick", 0))
	for r in runs:
		var backing: bool = r[0].driver.unstick_t > 0.0
		if backing and not r[6]:
			r[4] += 1
		r[6] = backing
		if r[0].speed < 0.0 and float(r[3]) < 0.0:
			r[5] += -r[0].speed * dt
		if float(r[3]) < 0.0 and Defs.flat(r[0].position - r[1]).length() < 4.0 and absf(r[0].speed) < 0.5:
			r[3] = world.time - start_time
	if world.time - start_time < 45.0:
		return
	set_process(false)
	var failed := 0
	for r in runs:
		var v = r[0]
		var t: float = r[3]
		print("  %s in the %s: %s, hung up %d times, reversed %.0f m" % [v.vkind, r[2], ("there at %.1f s" % t) if t >= 0.0 else ("%.1f m short" % Defs.flat(v.position - r[1]).length()), r[4], r[5]])
		if t < 0.0:
			failed += 1
	var unstuck := int(world.stats.get("veh_unstick", 0)) - unstick0
	print("  hung up %d times" % unstuck)
	assert(failed == 0, "every vehicle turns (or backs) round to the spot behind it")
	assert(unstuck <= 2, "and doesn't grind against the walls getting there")
	print("VEHICLE_TURNAROUND passed")
	get_tree().quit()


func _setup() -> void:
	var k := 0
	for kind in KINDS:
		for where in ["street", "bridge"]:
			var x := -420.0 + k * 50.0
			k += 1
			if where == "street":
				# two walls 16 m apart (narrow 2 m bridges: their parapets are
				# solid and nothing can knock them down), 90 m long
				for sx in [-8.0, 8.0]:
					world.spawn("structure", {"skind": "bridge", "pos": Vector3(x + sx, 0, 250), "yaw": 0.0, "size": Vector3(2.0, 0.5, 90)})
			else:
				world.spawn("structure", {"skind": "bridge", "pos": Vector3(x, 0, 250), "yaw": 0.0, "size": Vector3(7.8, 0.5, 90)})
			# facing north (yaw 0), sent 40 m south
			var v = world.spawn("vehicle", {"vkind": kind, "pos": Vector3(x, 0, 240), "yaw": 0.0, "team": 0, "owner": 1})
			v.scan_t = 60.0
			runs.append([v, Vector3(x, 0, 280), where, -1.0, 0, 0.0, false])
	world.get_tree().create_timer(0.5, true, true).timeout.connect(func():
		for r in runs:
			r[0].order_move(r[1]))
