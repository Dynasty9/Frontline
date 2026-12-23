extends UnitTest
## The instruments of a boat or a ship with a player at the wheel: every
## vessel gets the naval set, each of its views draws, and port is port.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


const GLASS := Vector2(1600, 900)

var field: Field
var boat: Vehicle
var pilot: Pilot
var view: PilotView
var hud: PilotHud
var glass: Control
var draws := 0


func _board(kind: String) -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	boat = Vehicle.new()
	boat.world = field
	boat.vkind = kind
	boat.vdef = Defs.VEHICLES[kind]
	pilot = Pilot.new()
	pilot.world = field
	view = PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = boat
	view.views = [PilotView.OUTSIDE, PilotView.SEAT]
	if PilotView.armed(boat):
		view.views.append(PilotView.SIGHT)
	view.views.append(PilotView.HATCH)
	hud = PilotHud.make(view)
	add_child(hud)
	glass = Control.new()
	glass.size = GLASS
	glass.draw.connect(_on_glass)
	add_child(glass)
	draws = 0


func _on_glass() -> void:
	hud.draw_hud(glass, GLASS)
	draws += 1  # (a script error in the drawing would never get here)


func _ashore() -> void:
	glass.queue_free()
	hud.queue_free()
	view.free()
	pilot.free()
	boat.free()
	field.queue_free()


## Under way and turning to port, the gun trained to starboard.
func _under_way() -> void:
	boat.speed = float(boat.vdef.speed) * 0.6
	boat.boat_hull.throttle = 0.7
	boat.boat_hull.rudder = 0.5
	boat.yaw_rate = 0.1
	boat.turret_yaw = -0.6
	pilot.controls.steer = -1.0
	pilot.controls.throttle = 1.0


func test_every_vessel_gets_the_naval_set_and_every_view_draws() -> void:
	for kind: String in ["rhib", "motorboat", "speedboat_minigun", "patrol_ship", "gun_trawler"]:
		_board(kind)
		eq(PilotHud.family(boat), "naval", "%s is naval" % kind)
		eq((hud.get_script() as GDScript).resource_path, "res://scripts/ui/hud/pilot/hud_naval.gd", "%s has the naval instruments" % kind)
		_under_way()
		for i in view.views.size():
			view.view_i = i
			var before := draws
			glass.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			check(draws > before, "%s draws from %s" % [kind, view.view_name()])
		# and going astern with the helm the other way, lying stopped
		boat.speed = -1.0
		boat.boat_hull.throttle = -0.5
		boat.boat_hull.rudder = -1.0
		var again := draws
		glass.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		check(draws > again, "%s draws going astern" % kind)
		_ashore()


func test_port_is_port() -> void:
	_board("patrol_ship")
	_under_way()
	check(float(hud.call("rudder_deg")) > 0.0, "rudder to the left reads to port (positive)")
	check(float(hud.call("helm_order")) > 0.0, "the wheel put to the left orders port helm")
	check(float(hud.call("rate_of_turn")) > 0.0, "turning left is turning to port")
	check(float(hud.call("gun_relative")) > 0.0, "a gun trained to the right bears green")
	near(float(hud.call("knots")), float(boat.vdef.speed) * 0.6 * 1.943844, 0.01, "the log reads knots")
	check(bool(hud.call("has_radar")), "a patrol ship has a radar")
	_ashore()
	_board("rhib")
	check(bool(hud.call("open_boat")) and not bool(hud.call("has_radar")), "an RHIB has an open console and no radar")
	_ashore()
