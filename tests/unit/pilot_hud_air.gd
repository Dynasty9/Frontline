extends UnitTest
## The instruments of an aircraft with a player at the controls: helicopters
## get the helmet display, drones the ground station's feed, and every view of
## each draws, in flight and banking as well as sat on the ground.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


const GLASS := Vector2(1600, 900)

var field: Field
var craft: Vehicle
var pilot: Pilot
var view: PilotView
var hud: PilotHud
var glass: Control
var draws := 0


func _board(kind: String) -> void:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	craft = Vehicle.new()
	craft.world = field
	craft.vkind = kind
	craft.vdef = Defs.VEHICLES[kind]
	if craft.base() in ["attack_heli", "lift_heli"]:
		craft.flight = HelicopterFlight.new()
	craft.rotor_rpm = 1.0
	pilot = Pilot.new()
	pilot.world = field
	view = PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = craft
	view.views = [PilotView.OUTSIDE, PilotView.SEAT]
	if PilotView.armed(craft):
		view.views.append(PilotView.SIGHT)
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


func _land() -> void:
	glass.queue_free()
	hud.queue_free()
	view.free()
	pilot.free()
	craft.free()
	field.queue_free()


func _every_view_draws(kind: String, how: String) -> void:
	for i in view.views.size():
		view.view_i = i
		for z in PilotView.SIGHT_FOV.size():
			view.zoom_i = z
			var before := draws
			glass.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			check(draws > before, "%s draws from %s (%s, zoom %d)" % [kind, view.view_name(), how, z])
			if view.view_name() != PilotView.SIGHT:
				break


func _check(kind: String, family: String) -> void:
	_board(kind)
	eq(PilotHud.family(craft), family, "%s is %s" % [kind, family])
	eq((hud.get_script() as GDScript).resource_path, "res://scripts/ui/hud/pilot/hud_%s.gd" % family, "%s has the %s instruments" % [kind, family])
	await _every_view_draws(kind, "on the ground")
	# in flight: nose down, banked right, sliding and sinking, hover hold off
	craft.position = Vector3(10.0, 30.0, -20.0)
	craft.rotation.y = 0.7
	craft.velocity = Vector3(8.0, -2.0, -14.0)
	craft.flight_pitch = -0.15
	craft.flight_roll = -0.35
	view.hover = false
	pilot.controls.aim_pitch = -0.4
	await _every_view_draws(kind, "banking")
	# low, slow and battered, with the hover hold on
	craft.position.y = 2.0
	craft.velocity = Vector3(0.5, -2.5, 0.2)
	craft.flight_roll = 0.2
	craft.rotor_rpm = 0.9
	craft.hp = craft.max_hp * 0.2
	view.hover = true
	await _every_view_draws(kind, "low and hit")
	_land()


func test_gunships_get_the_helmet_display() -> void:
	for kind: String in ["blackfoot", "kajman", "pawnee"]:
		await _check(kind, "heli")


func test_transports_get_it_without_weapons() -> void:
	for kind: String in ["mohawk", "huron"]:
		await _check(kind, "heli")


func test_drones_get_the_sensor_feed() -> void:
	for kind: String in ["falcon", "darter", "fenghuang_uav"]:
		await _check(kind, "uav")


func test_the_hover_figures_read_true() -> void:
	_board("blackfoot")
	craft.position = Vector3(0.0, 30.48, 0.0)
	craft.velocity = Vector3(0.0, 1.016, -10.0)
	near(float(hud.call("_ralt_ft")), 100.0, 0.05, "100 ft over the ground")
	near(float(hud.call("_fpm")), 200.0, 0.1, "climbing 200 ft a minute")
	near(float(hud.call("_knots")), 10.0 * 3.6 / 1.852, 0.01, "10 m/s is about 19.4 kt")
	var hover_q := float(hud.call("_torque"))
	craft.velocity = Vector3(0.0, 0.0, -float(craft.vdef.speed) * 0.5)
	check(float(hud.call("_torque")) < hover_q, "less torque at cruise than in a climbing hover")
	_land()
