extends UnitTest
## What helps a commander looking down on the field is put away while he sees
## it through someone's own eyes: the roofs that lift off a house with men in
## it, and the shapes of men behind walls and trees.


class Field extends World:
	var men: Array[Soldier] = []
	var houses: Array[Structure] = []

	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

	func soldiers_near(_at: Vector3, _reach: float) -> Array[Soldier]:
		return men

	func structures_near(_at: Vector3, _reach: float, _floors_only := false) -> Array:
		return houses


var field: Field
var man: Soldier
var view: CommanderView
var pilot: Pilot


func before_each() -> void:
	super()
	field = Field.new()
	field.has_view = false
	man = Soldier.new()
	man.world = field
	field.men.append(man)
	view = CommanderView.new()
	pilot = Pilot.new()
	pilot.cview = view
	field.pilot = pilot


func after_each() -> void:
	field.pilot = null
	pilot.cview = null
	view.free()
	pilot.free()
	man.free()
	field.free()
	super()


func test_a_house_keeps_its_roof_over_the_player_inside() -> void:
	var roof := Structure.new()
	roof.world = field
	roof.size = Vector3(8, 3, 6)
	roof.model = Node3D.new()
	roof._roof_view(1.0)
	check(not roof.model.visible, "from above it lifts off a house with men in it")
	view.s = man
	roof._roof_view(1.0)
	check(roof.model.visible, "on foot in the room he has it over his head")
	check(roof.men_under, "and the room's lamp still knows he's there")
	view.s = null
	roof._roof_view(1.0)
	check(not roof.model.visible, "back over the map it lifts off again")
	roof.model.free()
	roof.free()


func test_no_shapes_through_walls_in_someones_own_eyes() -> void:
	check(UnitSilhouette.shown(field), "seen from above, men behind a house show")
	view.s = man
	check(not UnitSilhouette.shown(field), "on foot nobody shines through a wall")


## His eyes open to a dim room and close to the daylight again, never for a
## commander looking in from above, nor under the eaves.
func test_eyes_open_in_a_room() -> void:
	var roof := Structure.new()
	roof.world = field
	roof.skind = StructureKind.ROOF
	roof.size = Vector3(8, 3, 6)
	roof.yaw = 0.5
	roof.radius = 5.0
	roof.position = Vector3(20, 1, 20)
	field.houses.append(roof)
	check(Atmosphere.in_room(field, Vector3(20, 2.7, 20)), "standing in the room")
	check(not Atmosphere.in_room(field, Vector3(20, 5.0, 20)), "not up on the roof")
	check(not Atmosphere.in_room(field, Vector3(20, 2.7, 24.5)), "not outside its walls")
	roof.free()


## The lens holds its level in a room, and takes the daylight in afresh as he
## comes out of it, for a moment.
func test_the_lens_meters_afresh_outside() -> void:
	var atmo := Atmosphere.new()
	check(atmo.metering() == 0.0, "as ever outside")
	atmo._roofed = true
	check(atmo.metering() == 1.0, "held in a room")
	atmo._roofed = false
	atmo._room_out = 1.0
	check(atmo.metering() == -1.0, "afresh as he steps out")
	atmo.free()


## From inside, a lit window hasn't the street's lamp glaring on its wall.
func test_no_street_lamp_in_his_room() -> void:
	# (a window a metre and a half up, looking out to the south)
	var window := [Transform3D(Basis.IDENTITY, Vector3(5, 0, 5)), [Vector3(0, 1.5, 0), Vector3.BACK, Vector2(1, 1)]]
	check(WindowLights.behind(window, Vector3(6, 1.7, 2)), "in the room behind it")
	check(not WindowLights.behind(window, Vector3(6, 1.7, 8)), "out in the street before it")
	check(not WindowLights.behind(window, Vector3(5, 1.7, -20)), "in another house")


## Every house a man can stand in has something over his head: a ceiling, the
## floor above or a barn's trusses, clear of a standing man's helmet.
func test_a_ceiling_over_every_kind_of_room() -> void:
	for form: Array in [[true, 2.95], [false, 2.79]]:
		var holder := Node3D.new()
		BuildingRoofs.ceiling(BuildingKit.nodes(holder), 8.0, 6.0, form[1], form[0])
		var boards := 0
		for n: Node in holder.get_children():
			var part := n as MeshInstance3D
			var box := part.transform * part.get_aabb()
			check(box.position.y > 2.4, "nothing hangs lower than a doorway (%.2f m)" % box.position.y)
			check(box.size.x <= 7.61 and box.size.z <= 5.61, "it stays between the walls (%s)" % box.size)
			if box.size.x > 7.0:
				boards += 1
		check(boards == (1 if form[0] else 0), "%d boards" % boards)
		check(holder.get_child_count() > 8, "beams across it")
		holder.free()
