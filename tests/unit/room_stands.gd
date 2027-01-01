extends "res://tests/lib/input_test.gd"
## A room's furniture stops a man in person, where his players see it.


func _house(kind: String, size: Vector3, id: int, variant := 0) -> Structure:
	var st := Structure.new()
	st.skind = kind
	st.size = size
	st.variant = variant
	st.eid = id
	st.yaw = 0.7
	st.position = Vector3(12, 1, -5)
	return st


## Every floor's table stands inside its room, and he can walk round it.
func test_a_table_leaves_a_way_round() -> void:
	var tables := 0
	for id in range(1, 60):
		var st := _house(StructureKind.FLOOR, Vector3(7, 0.06, 5), id)
		for piece: Array in RoomStands.of(st):
			tables += 1
			var at: Transform3D = piece[0]
			check(absf((st.position - at.origin).length()) < 1.0, "in the middle of the room")
		st.free()
	check(tables > 25 and tables < 59, "most have one (%d of 59)" % tables)


## What's picked for a wall fits it, and never comes out past what its
## neighbours in the corner keep clear of.
func test_what_stands_against_a_wall() -> void:
	var kinds := {}
	for i in 200:
		var length := 1.8 + i * 0.01
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var piece := BuildingInteriors.choose(length, rng)
		kinds[piece.kind] = true
		check(absf(piece.x) + piece.w * 0.5 <= maxf(length * 0.5 - BuildingInteriors.REACH, piece.w * 0.5) + 0.001, "%s within a wall %.2f m long" % [piece.kind, length])
		check(piece.d <= BuildingInteriors.REACH, "%s no deeper than a corner allows" % piece.kind)
	check(kinds.size() == 6, "every kind turns up (%s)" % [kinds.keys()])


## Two walls of a shape have the same piece, wherever they stand, and it's on
## the room's side of them.
func test_a_wall_has_the_same_furniture_everywhere() -> void:
	var some := 0
	for i in 40:
		var size := Vector3(2.6 + i * 0.02, 0, 0.4)
		var a := _house(StructureKind.HOUSE_WALL, size, 5)
		var b := _house(StructureKind.HOUSE_WALL, size, 900)
		b.position = Vector3(40, 0, 40)
		var pa := RoomStands.of(a)
		var pb := RoomStands.of(b)
		check(pa.size() == pb.size(), "the same on both")
		if not pa.is_empty() and pa.size() == pb.size():
			some += 1
			check(pa[0][1] == pb[0][1], "the same size")
			var local: Vector3 = Basis(Vector3.UP, a.yaw).inverse() * ((pa[0][0] as Transform3D).origin - a.position)
			check(local.z < -0.3, "inside the house (%.2f)" % local.z)
		a.free()
		b.free()
	check(some > 20, "most plain walls have something (%d)" % some)


func test_he_stops_at_it_and_slides_along_it() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.0), Vector3.ZERO)
	var reach := Vector2(1.0, 0.6)
	var p := Vector3(0, 0, 2)
	for i in 60:
		p += RoomStands.past(p, Vector3(0.0, 0, -0.1), at, reach)
	near(p.z, 0.6, 0.001, "square on, he stops in front of it")
	p = Vector3(0, 0, 2)
	for i in 60:
		p += RoomStands.past(p, Vector3(0.1, 0, -0.1), at, reach)
	check(p.x > 4.0 and p.z < -2.0, "at a slant he slides along it and on past (%s)" % p)
	p = Vector3(0.2, 0, 0)
	for i in 30:
		p += RoomStands.past(p, Vector3(0.1, 0, 0), at, reach)
	check(p.x > 1.5, "stood in it, he can walk out (%.2f)" % p.x)


## Every piece that can be picked is one that gets built.
func test_every_piece_gets_built() -> void:
	for i in 40:
		var holder := Node3D.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		BuildingInteriors.against_wall(BuildingKit.nodes(holder, rng), 3.2, rng)
		check(holder.get_child_count() > 3, "piece %d stands there" % i)
		holder.free()
