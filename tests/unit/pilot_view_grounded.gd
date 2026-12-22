extends "res://tests/lib/input_test.gd"
## A helicopter sitting on the ground with a player at its controls: the keys
## are the flying keys from the start, so the climb key lifts her. (Read as a
## car's until she was 3 m up, nothing could ever get her there.)

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


var field: Field
var heli: Vehicle
var pilot: Pilot
var view: PilotView


func _seat(kind: String) -> void:
	field = Field.new()
	add_child(field)
	heli = Vehicle.new()
	heli.world = field
	heli.vkind = kind
	heli.vdef = Defs.VEHICLES[kind]
	heli.position = Vector3(0, 0.15, 0)  # on her wheels
	pilot = Pilot.new()
	pilot.world = field
	view = PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = heli


func _leave() -> void:
	view.free()
	pilot.free()
	heli.free()
	field.queue_free()


func test_the_climb_key_lifts_a_helicopter_off_the_ground() -> void:
	for kind: String in ["mohawk", "gunship"]:
		_seat(kind)
		check(not heli.is_air(), "%s starts on the ground" % kind)
		var climb: int = Keys.get_bind("fly_up", 0)
		_key_ev(climb, true)
		view._read()
		_key_ev(climb, false)
		eq(pilot.controls.lift, 1.0, "%s: the climb key raises the collective on the ground" % kind)
		var keys := []
		var hud := PilotHud.make(view)
		for group: Array in hud.controls():
			for row: Array in group[1]:
				keys.append(row[0])
		hud.free()
		check("fly_up" in keys and not "drive_fwd" in keys, "%s: the controls card shows the flying keys" % kind)
		_leave()


func test_climb_follows_a_rebound_key_on_the_ground() -> void:
	_seat("gunship")
	Keys.binds["fly_up"] = [KEY_U, Keys.NONE]
	_key_ev(KEY_SPACE, true)
	view._read()
	_key_ev(KEY_SPACE, false)
	eq(pilot.controls.lift, 0.0, "the old climb key no longer raises the collective")
	_key_ev(KEY_U, true)
	view._read()
	_key_ev(KEY_U, false)
	eq(pilot.controls.lift, 1.0, "the new climb key raises the collective")
	_leave()
