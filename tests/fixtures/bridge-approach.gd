extends "res://scripts/main.gd"
## Vehicles waiting beside the end of a bridge's parapet, nosed every which
## way, are sent onto the deck. In battle they turned for the deck, caught the
## parapet's end with a corner of the hull, and stopped there for good (or
## scraped along the outside of it, wedged with the road on the far side).

const KINDS := ["tank", "ifv", "btr", "humvee"]
const HEADINGS := [0.0, PI * 0.5, -PI * 0.5]  # down the bridge beside it, towards the parapet, away from it
var runs: Array = []  # [vehicle, destination, heading]
var start_time := 0.0


func _process(dt: float) -> void:
	super._process(dt)
	if not world or not world.rules or world.time < 0.05:
		return
	if runs.is_empty():
		_setup()
		start_time = world.time
	if world.time - start_time < 60.0:
		return
	set_process(false)
	var failed := 0
	for r in runs:
		var v = r[0]
		var left := Defs.flat(v.position - r[1]).length()
		if left > 4.0:
			failed += 1
			print("  %s heading %.2f stopped at %s, %.1f m short" % [v.vkind, r[2], v.position, left])
	assert(failed == 0, "every vehicle gets round the parapet's end and onto the deck")
	print("BRIDGE_APPROACH passed: %d vehicles" % runs.size())
	get_tree().quit()


func _setup() -> void:
	var k := 0
	for kind in KINDS:
		for heading in HEADINGS:
			var x := -420.0 + k * 30.0
			k += 1
			# a road bridge 7.8 m wide (as the map lays them) and 30 long, north
			# to south; its parapets run 0.5 m short of each end
			world.spawn("structure", {"skind": "bridge", "pos": Vector3(x, 0, 250), "yaw": 0.0, "size": Vector3(7.8, 0.5, 30)})
			# beside the east parapet's north end, just past it
			var start := Vector3(x + 7.6, 0, 250 + 16.0)
			var v = world.spawn("vehicle", {"vkind": kind, "pos": start, "yaw": heading, "team": 0, "owner": 1})
			v.scan_t = 60.0
			runs.append([v, Vector3(x, 0, 250 - 4.0), heading])
	# (once the parapets are on the routing graphs)
	world.get_tree().create_timer(0.5, true, true).timeout.connect(func():
		for r in runs:
			r[0].order_move(r[1]))
