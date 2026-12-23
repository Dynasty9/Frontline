extends UnitTest
## The instruments of cars, trucks and artillery: each gets its family's HUD,
## every view of it draws, and the figures on it follow the vehicle.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


var field: Field
var rig: RtsCamera
var pilot: Pilot
var view: PilotView
var hud: PilotHud
var drawn := 0


## A vehicle of `kind` with a player in its seat and its HUD on the screen.
func _seat(kind: String) -> Vehicle:
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	rig = RtsCamera.new()
	rig.cam = Camera3D.new()
	add_child(rig.cam)
	rig.cam.position = Vector3(0, 3, 8)
	field.cam = rig
	var v := Vehicle.new()
	v.world = field
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	field.add_child(v)
	pilot = Pilot.new()
	pilot.world = field
	view = PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = v
	view.views = [PilotView.OUTSIDE, PilotView.SEAT]
	if PilotView.armed(v):
		view.views.append(PilotView.SIGHT)
	view.views.append(PilotView.HATCH)
	hud = PilotHud.make(view)
	add_child(hud)
	drawn = 0
	hud.face.draw.connect(func() -> void: drawn += 1)
	return v


func _done() -> void:
	hud.queue_free()
	view.free()
	pilot.free()
	rig.cam.queue_free()
	rig.free()
	field.queue_free()


## What the host would report of her weapons (`Pilot.TELE`).
func _tele(values: Dictionary) -> void:
	var t := PackedFloat32Array()
	t.resize(Pilot.TELE.size())
	for i in Pilot.TELE.size():
		t[i] = float(values.get(Pilot.TELE[i], 0.0))
	pilot._tele = t


## Every view she has, drawn, at each magnification of the sight.
func _draw_every_view(what: String) -> void:
	for i in view.views.size():
		view.view_i = i
		for z in (PilotView.SIGHT_FOV.size() if view.view_name() == PilotView.SIGHT else 1):
			view.zoom_i = z
			var before := drawn
			for f in 2:
				await get_tree().process_frame
			check(drawn > before, "%s: the %s view draws" % [what, view.view_name()])


func test_cars_and_trucks_get_the_wheeled_instruments() -> void:
	var sights := {"hunter": "", "hemtt": "", "truck": "", "hunter_hmg": "station", "humvee": "ring", "qilin_mg": "reflex",
		"prowler_at": "launcher", "offroad_at": "telescope"}
	for kind: String in sights:
		var v := _seat(kind)
		eq(PilotHud.family(v), "wheeled", "%s's family" % kind)
		eq((hud.get_script() as Script).resource_path, "res://scripts/ui/hud/pilot/hud_wheeled.gd", "%s's HUD" % kind)
		eq(String(hud.call("sight_kind")), String(sights[kind]), "%s is aimed with" % kind)
		eq(bool(hud.call("plain")), kind in ["hemtt", "truck"], "%s has a lorry's plain panel" % kind)
		_tele({"mg": 1.0, "cannon": 1.0, "atgm": 6, "atgm_ready": 1.0, "hp": 1.0})
		await _draw_every_view(kind)
		# hurt, backing, the brake on and the trigger held
		v.speed = -2.0
		pilot.controls.throttle = -1.0
		pilot.controls.buttons = PilotInput.FIRE | PilotInput.BRAKE
		_tele({"mg": 0.0, "cannon": 0.3, "atgm": 0, "hp": 0.2})
		await _draw_every_view(kind + ", hurt")
		_done()


func test_the_dials_follow_the_car() -> void:
	var v := _seat("hunter")
	eq(int(hud.call("gear")), 0, "standing with the foot off, she's in neutral")
	pilot.controls.throttle = 1.0
	v.speed = float(v.vdef.speed) * 0.1
	eq(int(hud.call("gear")), 1, "pulling away, first")
	var low := float(hud.call("_rpm_wanted"))
	v.speed = float(v.vdef.speed) * 0.24
	check(float(hud.call("_rpm_wanted")) > low, "the engine climbs through the gear")
	v.speed = float(v.vdef.speed)
	eq(int(hud.call("gear")), 4, "flat out, top")
	check(float(hud.call("_rpm_wanted")) <= 4000.0, "and stays on the dial")
	v.speed = -1.5
	eq(int(hud.call("gear")), -1, "backing, reverse")
	_tele({"hp": 1.0})
	var cool := float(hud.call("_temp"))
	_tele({"hp": 0.2})
	check(float(hud.call("_temp")) > cool, "a hurt engine runs hotter")
	_done()


func test_guns_and_launchers_get_the_laying_panel() -> void:
	for kind: String in ["scorcher", "sochor", "sandstorm", "zamak_mrl"]:
		var v := _seat(kind)
		eq(PilotHud.family(v), "arty", "%s's family" % kind)
		eq((hud.get_script() as Script).resource_path, "res://scripts/ui/hud/pilot/hud_arty.gd", "%s's HUD" % kind)
		eq(bool(hud.call("rockets")), kind in ["sandstorm", "zamak_mrl"], "%s fires rockets" % kind)
		_tele({"arty": 1.0, "hp": 1.0})
		await _draw_every_view(kind)
		eq(String(hud.call("state")), "ready", "%s is ready" % kind)
		eq(int(hud.call("loaded")), int(v.vdef.art.salvo), "with a full salvo")
		# the mission goes in: she lays, fires the salvo off, then loads
		_tele({"arty": 0.0, "hp": 0.6})
		await _draw_every_view(kind + ", firing")
		check(String(hud.call("state")) in ["laying", "firing"], "%s is %s" % [kind, hud.call("state")])
		_tele({"arty": 0.5, "hp": 0.6})
		await _draw_every_view(kind + ", loading")
		eq(String(hud.call("state")), "loading", "%s loads" % kind)
		check(int(hud.call("loaded")) < int(v.vdef.art.salvo), "and isn't full till she's ready")
		_done()


func test_the_panel_reads_the_lay() -> void:
	var v := _seat("scorcher")
	_tele({"arty": 1.0, "hp": 1.0})
	var a: Dictionary = v.vdef.art
	v.pilot_pitch = -0.5
	near(float(hud.call("fall_range")), float(a.min), 0.01, "sight right down: her shortest range")
	eq(int(hud.call("charge")), 1, "on the smallest charge")
	var short_flight := float(hud.call("time_of_flight"))
	var low := float(hud.call("elevation"))
	v.pilot_pitch = 0.5
	near(float(hud.call("fall_range")), float(a.max), 0.01, "sight right up: her longest")
	eq(int(hud.call("charge")), 5, "on the largest")
	check(float(hud.call("time_of_flight")) > short_flight, "a longer flight")
	check(float(hud.call("elevation")) > low, "at a higher elevation")
	# east of north is a quarter of the circle, in each army's mils
	v.rotation.y = -PI * 0.5
	v.turret_yaw = 0.0
	near(float(hud.call("mils", float(hud.call("laid")))), 1600.0, 0.5, "a NATO gun laid east reads 1600")
	eq(String(hud.call("mil_text", 1600.0)), "1600", "written so")
	_done()
	v = _seat("sochor")
	v.rotation.y = -PI * 0.5
	near(float(hud.call("mils", float(hud.call("laid")))), 1500.0, 0.5, "an eastern gun reads 1500")
	eq(String(hud.call("mil_text", 1500.0)), "15-00", "written 15-00")
	_done()


func test_the_controls_card_lists_what_each_vehicle_answers_to() -> void:
	# one of each family: the help key's card draws over every view, and every
	# key on it is a real key
	for kind: String in ["hunter_hmg", "tank", "scorcher", "cheetah", "mohawk", "darter", "rhib"]:
		var v := _seat(kind)
		v.rotor_rpm = 0.4  # (a helicopter's rotor still coming up: the notice draws as well)
		_tele({"mg": 1.0, "cannon": 1.0, "hp": 1.0})
		view.card = true
		var groups: Array = hud.controls()
		var ids: Array[String] = []
		for g: Array in groups:
			for row: Array in g[1]:
				var id := String(row[0])
				ids.append(id)
				check(id.begins_with("@") or Keys.has(id), "%s's card: %s is a key" % [kind, id])
		check(("fly_up" in ids) == v.is_heli(), "%s's card: climb only for what flies, on the ground too" % kind)
		check(("drive_brake" in ids) == (not v.is_heli()), "%s's card: a brake only for what drives" % kind)
		check(("pilot_fire" in ids) == PilotView.armed(v) or kind == "hunter_hmg", "%s's card: a trigger if she's armed" % kind)
		check("help" in ids and "pilot_exit" in ids, "%s's card: how to close it and how to get out" % kind)
		await _draw_every_view(kind + " with the card up")
		_done()
