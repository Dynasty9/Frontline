extends UnitTest
## The instruments of the armoured and anti-aircraft vehicles: each gets its
## family's HUD, every view of it draws, the sight's pattern follows the
## vehicle's side, and the radar plots what flies and nothing else.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


var field: Field
var seat: Pilot
var made: Array[Vehicle] = []


func before_each() -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	seat = Pilot.new()
	seat.world = field
	field.add_child(seat)


func after_each() -> void:
	for v in made:
		v.free()
	made.clear()
	field.queue_free()


func _vehicle(kind: String, at := Vector3.ZERO, team := 0) -> Vehicle:
	var v := Vehicle.new()
	v.world = field
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.team = team
	v.position = at
	if v.base() in ["attack_heli", "lift_heli"]:
		v.flight = HelicopterFlight.new()
		v.rotor_rpm = 1.0
	field.vehicles.append(v)
	made.append(v)
	return v


## A player's view of `v` and the HUD it's given, with her weapons reporting.
func _hud(v: Vehicle) -> PilotHud:
	var view := PilotView.new()
	view.pilot = seat
	view.world = field
	view.v = v
	view.views = [PilotView.OUTSIDE, PilotView.SEAT, PilotView.SIGHT, PilotView.HATCH]
	add_child(view)
	seat.vehicle = v
	seat._tele = PackedFloat32Array([1.0, 1.0, 2.0, 1.0, 6.0, 1.0, -1.0, 2.0, -1.0, 0.4, 0.0])
	var hud := PilotHud.make(view)
	view.hud = hud
	view.add_child(hud)
	return hud


## Every view, at every magnification through the sight, drawn in a real
## draw pass (a script error in any of them fails the test).
func _draw_every_view(hud: PilotHud) -> void:
	var drawn := [0]
	hud.face.draw.connect(func() -> void: drawn[0] += 1)
	for i in hud.view.views.size():
		hud.view.view_i = i
		for z in (PilotView.SIGHT_FOV.size() if hud.view.view_name() == PilotView.SIGHT else 1):
			hud.view.zoom_i = z
			var before: int = drawn[0]
			hud.face.queue_redraw()
			for frame in 3:
				await get_tree().process_frame
			check(drawn[0] > before, "%s drew (%s, field %d)" % [hud.v.vkind, hud.view.view_name(), z])


func test_armour_gets_its_own_hud_and_every_view_draws() -> void:
	for kind: String in ["slammer", "varsuk", "panther", "kamysh", "nyx_at"]:
		var hud := _hud(_vehicle(kind))
		eq(String((hud.get_script() as GDScript).resource_path), "res://scripts/ui/hud/pilot/hud_armour.gd", "%s's HUD" % kind)
		await _draw_every_view(hud)
		hud.view.queue_free()


func test_the_sight_follows_the_vehicles_side() -> void:
	check(not bool(_hud(_vehicle("slammer")).call("eastern")), "a Coalition tank has the NATO sight")
	check(not bool(_hud(_vehicle("kuma")).call("eastern")), "so has the AAF's")
	check(bool(_hud(_vehicle("varsuk", Vector3.ZERO, 1)).call("eastern")), "a CSAT tank has the Soviet one")


func test_the_driver_reads_a_gear_and_revs() -> void:
	var v := _vehicle("slammer")
	var hud := _hud(v)
	hud.call("_engine", 1.0)
	eq(String(hud.get("gear")), "N", "standing")
	v.speed = float(v.vdef.speed) * 0.9
	seat.controls.throttle = 1.0
	hud.call("_engine", 5.0)
	eq(String(hud.get("gear")), "4", "near her best speed")
	check(float(hud.get("rpm")) > 1500.0, "the engine is working (%d rpm)" % int(hud.get("rpm")))
	v.speed = -1.0
	hud.call("_engine", 1.0)
	eq(String(hud.get("gear")), "R", "backing")


func test_the_laser_reads_the_ground_and_what_stands_on_the_line() -> void:
	var v := _vehicle("slammer")
	var hud := _hud(v)
	v.pilot_pitch = -0.1
	hud.call("_range", 1.0)
	var ground := float(hud.get("range_m"))
	check(ground > 15.0 and ground < 40.0, "down the gun to the ground (%.1f m)" % ground)
	v.pilot_pitch = 0.0
	hud.call("_range", 1.0)
	eq(float(hud.get("range_m")), -1.0, "nothing in reach on the level")
	var tank := _vehicle("varsuk", Vector3(0.0, 0.0, -120.0), 1)
	hud.call("_range", 1.0)
	eq(float(hud.get("range_m")), -1.0, "a tank nobody has seen gives no return")
	tank.vis_mask = 1
	hud.call("_range", 1.0)
	near(float(hud.get("range_m")), 120.0, 3.0, "a tank on the line")


func test_anti_air_gets_its_own_hud_and_every_view_draws() -> void:
	for kind: String in ["cheetah", "tigris", "nyx_aa", "aa_tech"]:
		var hud := _hud(_vehicle(kind))
		eq(String((hud.get_script() as GDScript).resource_path), "res://scripts/ui/hud/pilot/hud_aa.gd", "%s's HUD" % kind)
		# something for the scope to plot and the seeker to growl at
		var heli := _vehicle("gunship", Vector3(10.0, 30.0, -90.0), 1)
		await _draw_every_view(hud)
		hud.view.queue_free()
		field.vehicles.erase(heli)


func test_the_radar_plots_aircraft_this_side_can_see() -> void:
	var v := _vehicle("cheetah")
	var hud := _hud(v)
	var seen := _vehicle("gunship", Vector3(0.0, 30.0, -90.0), 1)
	seen.vis_mask = 1
	var unseen := _vehicle("gunship", Vector3(40.0, 30.0, -90.0), 1)
	var tank := _vehicle("varsuk", Vector3(20.0, 0.0, -60.0), 1)
	tank.vis_mask = 1
	var far := _vehicle("gunship", Vector3(0.0, 30.0, -900.0), 1)
	far.vis_mask = 1
	v.pilot_pitch = 0.3
	hud.set("t", hud.tele())
	hud.call("_scan", 1.0)
	var plot: Array = hud.get("contacts")
	check(seen in plot, "an aircraft in view is plotted")
	check(not unseen in plot, "one nobody has seen is not")
	check(not tank in plot, "nor a tank")
	check(not far in plot, "nor one beyond the scope")
	check(hud.get("seeker") == seen, "the seeker growls at the one near the sight line")
	v.pilot_pitch = -0.1
	hud.call("_scan", 1.0)
	check(hud.get("seeker") == null, "and falls silent when the sight is laid off it")
