extends UnitTest
## An attack helicopter's targeting on its own classes: what her fire-control
## radar finds and shows her side (HeliRadar), the picture her crew fly with,
## ranked as her fire-control computer would engage it (HeliPicture), and the
## helmet display and radar page drawing it in every view.

class Field extends World:
	func _ready() -> void:
		has_view = false
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0

	func push_props(_e: Entity, _props: Dictionary) -> void:
		pass


const GLASS := Vector2(1600, 900)

var field: Field
var _next_id := 1
var _made: Array[Vehicle] = []


func before_each() -> void:
	super()
	field = Field.new()
	add_child(field)
	field.terrain = TerrainMap.new(field)
	_next_id = 1
	_made = []


func after_each() -> void:
	for e: Vehicle in _made:
		if is_instance_valid(e):
			e.free()
	field.free()
	super()


func _vehicle(kind: String, team: int, at: Vector3) -> Vehicle:
	var v := Vehicle.new()
	v.world = field
	v.team = team
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.position = at
	v.eid = _next_id
	_next_id += 1
	field.add_child(v)
	v.set_process(false)
	field.entities[v.eid] = v
	field.vehicles.append(v)
	_made.append(v)
	return v


## A gunship with a radar hovering 40 m up at the middle, nose to the north (-Z).
func _gunship() -> Vehicle:
	return _vehicle("gunship", 0, Vector3(0, 40, 0))


func _held(e: Vehicle) -> bool:
	return field.time < e.radar_t and ((e.radar_mask >> 0) & 1) == 1


func test_the_radar_finds_what_moves_ahead_of_the_nose() -> void:
	var heli := _gunship()
	var reach := HeliRadar.reach(heli)
	check(reach > 0.0, "the attack helicopter carries a fire-control radar")
	var ahead := _vehicle("btr", 1, Vector3(20, 0, -reach * 0.9))
	ahead.speed = 4.0
	var parked_far := _vehicle("btr", 1, Vector3(-20, 0, -reach * 0.9))
	var parked_near := _vehicle("old_tank", 1, Vector3(0, 0, -reach * 0.4))
	var behind := _vehicle("btr", 1, Vector3(0, 0, reach * 0.5))
	behind.speed = 4.0
	var beside := _vehicle("btr", 1, Vector3(reach * 0.5, 0, -reach * 0.1))
	beside.speed = 4.0
	var ours := _vehicle("ifv", 0, Vector3(0, 0, -reach * 0.5))
	ours.speed = 4.0
	var enemy_heli := _vehicle("kajman", 1, Vector3(0, 30, reach * 0.6))
	var too_far := _vehicle("btr", 1, Vector3(0, 0, -reach * 1.2))
	too_far.speed = 4.0
	var found := HeliRadar.sweep(heli)
	check(_held(ahead), "a moving hull ahead, near the radar's reach, is found")
	check(_held(parked_near), "a parked hull nearer in is found")
	check(not _held(parked_far), "a parked hull far out is lost in the ground's clutter")
	check(not _held(behind), "nothing on the ground behind her: the ground mode looks ahead")
	check(not _held(beside), "nor off to the side, outside its sector")
	check(_held(enemy_heli), "an aircraft is found all the way round")
	check(not _held(too_far), "nothing past its reach")
	eq(ours.radar_mask, 0, "her own side's vehicles aren't marked")
	eq(found, 3, "three found in the sweep")


func test_the_radar_sweeps_only_in_the_air() -> void:
	var heli := _vehicle("gunship", 0, Vector3(0, 0, 0))
	var ahead := _vehicle("btr", 1, Vector3(0, 0, -100))
	ahead.speed = 4.0
	eq(HeliRadar.sweep(heli), 0, "sat on the ground she doesn't sweep")
	check(not _held(ahead), "and shows her side nothing")
	var light := _vehicle("pawnee", 0, Vector3(0, 40, 0))
	eq(HeliRadar.reach(light), 0.0, "a light helicopter has no radar")
	eq(HeliRadar.sweep(light), 0, "and finds nothing")


func test_the_picture_ranks_air_defence_first() -> void:
	var heli := _gunship()
	var tank := _vehicle("old_tank", 1, Vector3(0, 0, -60))
	var aa := _vehicle("aa_tech", 1, Vector3(0, 0, -200))
	var truck := _vehicle("offroad", 1, Vector3(10, 0, -40))
	_vehicle("ifv", 0, Vector3(-10, 0, -30))
	var hidden := _vehicle("btr", 1, Vector3(0, 0, -20))
	for e: Vehicle in [tank, aa, truck]:
		e.vis_mask = 1 << 0  # (her side can see them)
	hidden.vis_mask = 0
	var pic := HeliPicture.new()
	pic.refresh(heli)
	eq(pic.hostiles, 3, "three enemies in the picture: the one nobody sees isn't")
	eq(pic.friends, 1, "and the friend over the data link")
	eq(int(pic.nts.get("id", -1)), aa.eid, "the AA gun is next to shoot, though it is furthest")
	eq(int(pic.nts.kind), HeliPicture.Kind.AIR_DEFENCE, "and is an air-defence unit")
	var order: Array[int] = []
	for c: Dictionary in pic.contacts:
		if c.hostile:
			order.append(int(c.id))
		else:
			eq(int(c.pri), 0, "a friend has no place in the firing order")
	eq(order, [aa.eid, tank.eid, truck.eid] as Array[int], "air defence, then armour, then the soft-skinned")
	eq(HeliPicture.kind_of(tank), HeliPicture.Kind.TRACKED, "a tank is tracked")
	eq(HeliPicture.kind_of(truck), HeliPicture.Kind.WHEELED, "a pickup is wheeled")
	eq(HeliPicture.kind_of(_vehicle("kajman", 1, Vector3(0, 30, 300))), HeliPicture.Kind.HELO, "a gunship is a helicopter")


func test_the_helmet_display_and_radar_page_draw_in_every_view() -> void:
	var heli := _gunship()
	for i in 4:
		var e := _vehicle(["old_tank", "aa_tech", "btr", "offroad"][i], 1, Vector3(-60 + i * 40, 0, -150))
		e.vis_mask = 1
		e.speed = 3.0
	_vehicle("ifv", 0, Vector3(0, 0, -60))
	var rig := RtsCamera.new()
	rig.cam = Camera3D.new()
	add_child(rig.cam)
	rig.cam.position = Vector3(0, 41, 0)
	field.cam = rig
	var pilot := Pilot.new()
	pilot.world = field
	var view := PilotView.new()
	view.pilot = pilot
	view.world = field
	view.v = heli
	view.views = [PilotView.OUTSIDE, PilotView.SEAT, PilotView.SIGHT]
	var hud := PilotHud.make(view)
	add_child(hud)
	eq((hud.get_script() as GDScript).resource_path, "res://scripts/ui/hud/pilot/hud_heli.gd", "she has the helicopter's instruments")
	var pic: HeliPicture = hud.get("picture")
	pic.refresh(heli)
	eq(pic.hostiles, 4, "the four enemies she can see are in her picture")
	var glass := Control.new()
	glass.size = GLASS
	var draws := [0]
	glass.draw.connect(func() -> void:
		hud.draw_hud(glass, GLASS)
		draws[0] += 1)  # (a script error in the drawing never gets here)
	add_child(glass)
	for i in view.views.size():
		view.view_i = i
		for look: float in [0.0, 1.4]:  # (straight ahead, then the enemy well off to the side)
			rig.cam.rotation = Vector3(-0.2, look, 0.0)
			var before: int = draws[0]
			glass.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			check(int(draws[0]) > before, "draws from %s looking %.1f rad round" % [view.view_name(), look])
	glass.queue_free()
	hud.queue_free()
	view.free()
	pilot.free()
	rig.cam.queue_free()
	rig.free()
