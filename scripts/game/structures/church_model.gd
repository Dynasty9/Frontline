class_name ChurchModel
## The village church (Structure kind "church"): nave, chancel and west
## tower with its spire, the porch, the buttressed walls with their dressed
## stone, glass and quoins, the slate roofs and the floor inside. Built for
## a Structure `s`, into its kit, from its size and variant.


## A parish church's west tower (`size`: its side, its height to the
## battlements; `variant` the church's colour index): coursed stone over a
## chamfered plinth, dressed quoins long and short up its corners, string
## courses between its three stages - the west door under a pointed arch and
## a hood mould, a tall traceried window over it, a clock on its north and
## south faces, two louvred lancets in each face of the belfry - and over
## them a cornice, battlements, a pinnacle at each corner and a slate spire
## with a gilded cross. Its ground stage is the west porch: the doorway
## stands open, its oak doors folded back against the walls inside, and at
## the far side of it is the nave's west door (ChurchModel.walls).
## Above that it is solid: men take cover against it.
static func build(job: StructureModelJob) -> void:
	var church := job.st
	var rng := job.rng
	var k := church._kit(rng)
	k.sink.cast_all = true
	var tw := church.size.x
	var th := church.size.y
	var hw := tw * 0.5
	var wt := TOWER_WALL
	var dw := WEST_DOOR
	var st := STAGE
	var wall := BuildingMaterials.house_color(church.variant, DRESS)
	var dress := DRESS
	# the ground stage: its north and south walls, its west wall either side
	# of the doorway and over it; the flags on its floor, the boards of the
	# ringing chamber's floor over it
	var pw := hw - wt - dw * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(wt, st, tw), Vector3(sx * (hw - wt * 0.5), st * 0.5, 0), "church_stone", wall)
		k.box(Vector3(pw, st, wt), Vector3(sx * (dw * 0.5 + pw * 0.5), st * 0.5, -hw + wt * 0.5), "church_stone", wall)
	k.box(Vector3(dw, st - DOOR_H, wt), Vector3(0, (st + DOOR_H) * 0.5, -hw + wt * 0.5), "church_stone", wall)
	k.plate(Vector3(tw - wt * 2.0, 0.05, tw - wt), Vector3(0, 0.03, wt * 0.5), "stone", dress.darkened(0.3))
	k.plate(Vector3(tw - wt * 2.0, 0.04, tw - wt), Vector3(0, st - 0.02, wt * 0.5), "wood_dark", Color(0.2, 0.14, 0.09))
	k.plate(Vector3(0.05, st - 0.2, tw - wt - 0.1), Vector3(hw - wt - 0.02, st * 0.5, wt * 0.5), "plaster", Color(0.84, 0.82, 0.76))
	k.plate(Vector3(0.05, st - 0.2, tw - wt - 0.1), Vector3(-hw + wt + 0.02, st * 0.5, wt * 0.5), "plaster", Color(0.84, 0.82, 0.76))
	# above it, solid to the battlements
	k.box(Vector3(tw, th - st, tw), Vector3(0, st + (th - st) * 0.5, 0), "church_stone", wall)
	# the plinth and its weathering, open across the doorway; string courses
	course(k, tw, -0.3, 1.3, 0.15, dw, dress.darkened(0.2))
	course(k, tw, 0.25, 0.5, 0.07, dw, dress.darkened(0.12))
	for y: float in [5.2, 10.4]:
		course(k, tw, y, 0.18, 0.08, 0.0, dress)
	# quoins, long and short in turn up each corner
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var y := 0.5
			var i := 0
			while y < th - 0.35:
				var long := i % 2 == 0
				var s := Vector3(0.62, 0.3, 0.32) if long else Vector3(0.32, 0.3, 0.62)
				k.box(s, Vector3(cx * (hw - s.x * 0.5 + 0.025), y + 0.15, cz * (hw - s.z * 0.5 + 0.025)), "stone", dress.darkened(rng.randf_range(0.0, 0.08)), Vector3.ZERO, false)
				y += 0.32
				i += 1
	var faces := []
	for f in 4:
		var a := f * PI * 0.5
		faces.append(k.at_point(Vector3(sin(a) * hw, 0, cos(a) * hw), Vector3(0, a, 0)))
	# the west door (the face at -z): dressed jambs, a pointed arch of two
	# orders, the dark of the porch under it, a hood mould, a step
	var west: BuildingKit = faces[2]
	var spring := 2.2
	west.prism(Vector3(dw, 0.85, 0.02), Vector3(0, spring + 0.425, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	west.plate(Vector3(dw, DOOR_H - spring, 0.02), Vector3(0, (spring + DOOR_H) * 0.5, 0.006), "plain_dark", Color(0.03, 0.03, 0.03))
	for sx: float in [-1.0, 1.0]:
		west.box(Vector3(0.22, spring, 0.16), Vector3(sx * (dw * 0.5 + 0.11), spring * 0.5, 0.06), "stone", dress)
		west.box(Vector3(0.14, spring, 0.1), Vector3(sx * (dw * 0.5 + 0.3), spring * 0.5, 0.05), "stone", dress.darkened(0.06))
		west.bar(Vector3(sx * (dw * 0.5 + 0.11), spring, 0.06), Vector3(0, spring + 0.95, 0.06), 0.22, 0.16, "stone", dress)
		west.bar(Vector3(sx * (dw * 0.5 + 0.3), spring, 0.05), Vector3(0, spring + 1.15, 0.05), 0.14, 0.1, "stone", dress.darkened(0.06))
		west.bar(Vector3(sx * (dw * 0.5 + 0.48), spring - 0.05, 0.08), Vector3(0, spring + 1.33, 0.08), 0.08, 0.16, "stone", dress.lightened(0.05))
		west.box(Vector3(0.2, 0.16, 0.18), Vector3(sx * (dw * 0.5 + 0.5), spring - 0.12, 0.09), "stone", dress.lightened(0.05))
	west.box(Vector3(dw + 0.6, 0.14, 0.7), Vector3(0, 0.07, 0.35), "stone", dress.darkened(0.12))
	# the oak doors, folded back inside
	var oak := Color(0.26, 0.17, 0.1)
	for sx: float in [-1.0, 1.0]:
		BuildingOpenings.leaf(west.at_point(Vector3(sx * dw * 0.5, 0, -wt - 0.04), Vector3(0, PI, 0)), Vector2(minf(pw, dw * 0.5) - 0.04, spring), "ledged", oak, -sx)
	# the west window over it, between the string courses
	lights(west, 5.6, 7.0, rng)
	head(west, 7.0, rng)
	# the clock, on the north and south faces
	for ck: BuildingKit in [faces[1], faces[3]]:
		ck.cyl(0.74, 0.74, 0.06, Vector3(0, 8.5, 0.03), "paint", Color(0.9, 0.88, 0.82), Vector3(PI * 0.5, 0, 0), 20)
		ck.part(BuildingKit.ring(0.7, 0.82), "stone", Mats.place(Vector3(0, 8.5, 0.06), Vector3(PI * 0.5, 0, 0)), dress, false)
		for m in 12:
			var ma := TAU * m / 12.0
			ck.plate(Vector3(0.03, 0.1, 0.01), Vector3(sin(ma) * 0.6, 8.5 + cos(ma) * 0.6, 0.065), "metal_dark", Color(0.1, 0.1, 0.1), Vector3(0, 0, -ma))
		var hr := rng.randf() * TAU
		var mn := rng.randf() * TAU
		ck.bar(Vector3(0, 8.5, 0.08), Vector3(sin(hr) * 0.38, 8.5 + cos(hr) * 0.38, 0.08), 0.045, 0.015, "metal_dark", Color(0.08, 0.08, 0.08), false)
		ck.bar(Vector3(0, 8.5, 0.09), Vector3(sin(mn) * 0.58, 8.5 + cos(mn) * 0.58, 0.09), 0.03, 0.015, "metal_dark", Color(0.08, 0.08, 0.08), false)
	# the belfry: two louvred lancets in each face
	for bk: BuildingKit in faces:
		for sx: float in [-1.0, 1.0]:
			var x := sx * 0.62
			bk.box(Vector3(0.74, 2.1, 0.06), Vector3(x, 12.15, -0.02), "plain_dark", Color(0.06, 0.06, 0.06))
			BuildingOpenings.louvre(bk, Vector3(x, 12.15, 0.0), Vector2(0.64, 1.95), Color(0.3, 0.25, 0.2), "wood")
			bk.prism(Vector3(0.74, 0.45, 0.05), Vector3(x, 13.2 + 0.225, -0.02), "plain_dark", Color(0.06, 0.06, 0.06))
			for side: float in [-1.0, 1.0]:
				bk.box(Vector3(0.14, 2.1, 0.14), Vector3(x + side * 0.44, 12.15, 0.04), "stone", dress)
				bk.bar(Vector3(x + side * 0.44, 13.2, 0.04), Vector3(x, 13.75, 0.04), 0.13, 0.12, "stone", dress)
		bk.bar(Vector3(-1.3, 13.2, 0.07), Vector3(0, 14.25, 0.07), 0.08, 0.14, "stone", dress.lightened(0.05))
		bk.bar(Vector3(1.3, 13.2, 0.07), Vector3(0, 14.25, 0.07), 0.08, 0.14, "stone", dress.lightened(0.05))
	# the top: a cornice, battlements, a pinnacle at each corner, the spire
	k.box(Vector3(tw + 0.3, 0.3, tw + 0.3), Vector3(0, th + 0.15, 0), "stone", dress)
	for f in 4:
		var a := f * PI * 0.5
		var along := Vector3(cos(a), 0, -sin(a))
		var out := Vector3(sin(a), 0, cos(a))
		k.box(Vector3(tw + 0.3, 0.35, 0.3), Vector3(0, th + 0.47, 0) + out * (hw), "stone", dress, Vector3(0, a, 0))
		for i in 4:
			k.box(Vector3(0.5, 0.5, 0.3), Vector3(0, th + 0.9, 0) + out * (hw) + along * ((i - 1.5) * 1.15), "stone", dress, Vector3(0, a, 0))
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			var p := Vector3(cx * (hw + 0.02), th + 0.3, cz * (hw + 0.02))
			k.box(Vector3(0.44, 1.0, 0.44), p + Vector3(0, 0.5, 0), "stone", dress)
			k.cyl(0.0, 0.27, 1.4, p + Vector3(0, 1.0 + 0.7, 0), "stone", dress, Vector3(0, PI * 0.25, 0), 4)
	k.cyl(0.0, tw * 0.4, SPIRE, Vector3(0, th + 0.3 + SPIRE * 0.5, 0), "plain_dark", SLATE.darkened(0.05), Vector3(0, PI / 8.0, 0), 8)
	# lucarnes: a little gabled light on each cardinal face of the spire
	for f in 4:
		var a := f * PI * 0.5
		var lk := k.at_point(Vector3(sin(a), 0, cos(a)) * (tw * 0.4 * 0.72), Vector3(0, a, 0))
		var ly := th + 0.3 + SPIRE * 0.28
		lk.box(Vector3(0.5, 0.7, 0.5), Vector3(0, ly, 0), "stone", dress)
		lk.prism(Vector3(0.62, 0.42, 0.6), Vector3(0, ly + 0.56, 0), "plain_dark", SLATE.darkened(0.05))
		lk.box(Vector3(0.22, 0.42, 0.04), Vector3(0, ly - 0.02, 0.25), "plain_dark", Color(0.05, 0.05, 0.05))
	var tip := Vector3(0, th + 0.3 + SPIRE, 0)
	var gold := Color(0.72, 0.58, 0.26)
	k.part(Res.sphere(0.13, 8), "metal", Transform3D(Basis.IDENTITY, tip + Vector3(0, 0.08, 0)), gold, false)
	k.bar(tip, tip + Vector3(0, 1.3, 0), 0.07, 0.07, "metal", gold, false)
	k.bar(tip + Vector3(-0.35, 0.95, 0), tip + Vector3(0.35, 0.95, 0), 0.07, 0.07, "metal", gold, false)


## A course of stone round the tower (`tw` square) at height `y`, `h` deep
## and standing `out` proud of its faces, open across the west doorway (`gap`
## wide) when it has one.


## A course of stone round the tower (`tw` square) at height `y`, `h` deep
## and standing `out` proud of its faces, open across the west doorway (`gap`
## wide) when it has one.
static func course(k: BuildingKit, tw: float, y: float, h: float, out: float, gap: float, col: Color) -> void:
	var d := out + 0.1
	var s := tw + out * 2.0
	var r := tw * 0.5 + out - d * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(d, h, s), Vector3(sx * r, y, 0), "stone", col)
	k.box(Vector3(s, h, d), Vector3(0, y, r), "stone", col)
	if gap <= 0.0:
		k.box(Vector3(s, h, d), Vector3(0, y, -r), "stone", col)
		return
	var run := (s - gap) * 0.5
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(run, h, d), Vector3(sx * (gap * 0.5 + run * 0.5), y, -r), "stone", col)


## The walls of a church's nave (`W` wide, `L` long, its west end at -z) or
## of its chancel (`chancel`), in the body's own frame: [where the wall's
## middle is (x, z), its yaw (its +z out), its length, its variant (0 plain,
## 1 a lancet, 2 a door)]. The long sides in bays of about 2.8 m with a
## lancet in each, the south door (in the porch) in the south side's west
## bay; the nave's west end either side of the tower, and the west door
## between them, under the tower; its east end either side of the chancel
## arch; the chancel's east end, open to the nave at its west. MapGen lays
## the walls by this and the roof draws their upper parts by it.


## The walls of a church's nave (`W` wide, `L` long, its west end at -z) or
## of its chancel (`chancel`), in the body's own frame: [where the wall's
## middle is (x, z), its yaw (its +z out), its length, its variant (0 plain,
## 1 a lancet, 2 a door)]. The long sides in bays of about 2.8 m with a
## lancet in each, the south door (in the porch) in the south side's west
## bay; the nave's west end either side of the tower, and the west door
## between them, under the tower; its east end either side of the chancel
## arch; the chancel's east end, open to the nave at its west. MapGen lays
## the walls by this and the roof draws their upper parts by it.
static func walls(width: float, length: float, chancel: bool) -> Array:
	var out := []
	var segs := maxi(1, int(round(length / 2.8)))
	var seg := length / segs
	for side: float in [-1.0, 1.0]:
		for i in segs:
			var v := 2 if not chancel and side < 0.0 and i == 0 else 1
			out.append([Vector2(side * width * 0.5, -length * 0.5 + (i + 0.5) * seg), PI * 0.5 * side, seg, v])
	var e_len := width - 0.4
	if chancel:
		var n := maxi(1, int(round(e_len / 2.8)))
		for i in n:
			out.append([Vector2(-e_len * 0.5 + (i + 0.5) * e_len / n, length * 0.5), 0.0, e_len / n, 1])
	else:
		var west := (e_len - TOWER) * 0.5
		var east := (e_len - (width - 2.4)) * 0.5
		for sx: float in [-1.0, 1.0]:
			out.append([Vector2(sx * (TOWER * 0.5 + west * 0.5), -length * 0.5), PI, west, 0])
			out.append([Vector2(sx * ((width - 2.4) * 0.5 + east * 0.5), length * 0.5), 0.0, east, 0])
		out.append([Vector2(0, -length * 0.5), PI, TOWER, 2])
	return out


## Where the south porch stands in front of a church wall entry (`e`, from
## walls) and which way its side walls run: [the porch's middle (x,
## z), its yaw] in the body's frame, or [] if the wall isn't the south door.


## Where the south porch stands in front of a church wall entry (`e`, from
## walls) and which way its side walls run: [the porch's middle (x,
## z), its yaw] in the body's frame, or [] if the wall isn't the south door.
static func porch_plan(e: Array) -> Array:
	if int(e[3]) != 2 or absf(sin(float(e[1]))) < 0.5:
		return []
	var p: Vector2 = e[0]
	var n := Vector2(sin(float(e[1])), cos(float(e[1])))
	return [p + n * (0.2 + PORCH.y * 0.5), float(e[1])]


## The church's dressed stone (quoins, string courses, window surrounds), its
## slate, and the colours in its windows' glass.


## The church's dressed stone (quoins, string courses, window surrounds), its
## slate, and the colours in its windows' glass.
const DRESS := Color(0.74, 0.7, 0.62)


const SLATE := Color(0.31, 0.3, 0.29)


const GLASS := [Color(0.42, 0.09, 0.1), Color(0.1, 0.16, 0.42), Color(0.52, 0.38, 0.1), Color(0.12, 0.3, 0.16), Color(0.32, 0.12, 0.34)]


## A church's wall (the ground floor's part of it; the roof draws the rest
## up to the eaves): coursed stone over a dressed plinth, plastered and
## whitewashed inside; a window wall the lower part of a tall two-light
## lancet (its sill a man's chest high, so men inside fire from it), a door
## wall a door under a pointed stone arch, its oak doors hung to swing; the
## odd bullet strike.
static func wall_detail(church: Structure, rng: RandomNumberGenerator, length: float, _ci: int, wall: Color) -> void:
	var k := church._kit(rng).at_point(Vector3(0, 0, 0.2))
	var gaps: Array = []
	if church.variant == 1:
		gaps = [Rect2(-0.65, 1.0, 1.3, 1.0)]
	elif church.variant == 2:
		gaps = [Rect2(-0.95, 0.0, 1.9, 2.2)]
	BuildingWalls.face(k, length, 3.0, "church", wall, gaps, {"plinth": 0.45})
	k.box(Vector3(length, 0.5, 0.42), Vector3(0, -0.25, -0.2), "stone", DRESS.darkened(0.2))
	var room := church._kit(rng).at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0))
	BuildingFurnishings.lining(room, length, 3.0, gaps, Color(0.86, 0.84, 0.78))
	var war := RandomNumberGenerator.new()
	war.seed = rng.seed ^ 0x3b0a7c55
	if war.randf() < 0.22:
		BuildingWeathering.pocks(k, Vector2(war.randf_range(-length * 0.35, length * 0.35), war.randf_range(1.0, 2.6)), war.randf_range(0.5, 1.1), war.randi_range(8, 20),
			wall.lightened(0.18).lerp(Color(0.72, 0.7, 0.66), 0.5), war, gaps, length * 0.5)
	match church.variant:
		1:
			lights(k, 1.0, 3.0, rng)
			lights(room, 2.0, 3.0, rng, false)
		2:
			var w := 1.9
			BuildingOpenings.doorway(k, Vector3.ZERO, Vector2(w, 2.2), {"material": "church", "wall": wall, "frame": DRESS, "surround": false})
			# the pointed arch over it, the tympanum dark in it
			k.prism(Vector3(w, 0.7, 0.04), Vector3(0, 2.2 + 0.35, -0.04), "plain_dark", Color(0.12, 0.1, 0.09))
			for sx: float in [-1.0, 1.0]:
				k.bar(Vector3(sx * (w * 0.5 + 0.12), 2.2, 0.05), Vector3(0, 3.0, 0.05), 0.22, 0.14, "stone", DRESS)
				k.box(Vector3(0.24, 2.2, 0.14), Vector3(sx * (w * 0.5 + 0.12), 1.1, 0.05), "stone", DRESS)
			var oak := Color(0.26, 0.17, 0.1)
			church._door_leaves = []
			for sx: float in [-1.0, 1.0]:
				var a: float = -sx * rng.randf_range(1.0, 1.55)
				var pv := Node3D.new()
				pv.position = Vector3(sx * (w * 0.5 - 0.09), 0, church.DOOR_Z)
				pv.rotation.y = 0.0 if church.door_shut else a
				church.model.add_child(pv)
				BuildingOpenings.leaf(BuildingKit.nodes(pv, rng), Vector2(0.88, 2.06), "ledged", oak, -sx)
				church._door_leaves.append([pv, a])


## A two-light window's straight part, from `y0` up to `y1`, in a face kit:
## two lights of leaded glass either side of a stone mullion, saddle bars
## across them and a coloured panel in each (the glass is stained), dressed
## jambs and a sill where it starts (`outer`: the outside face, which has the
## jambs and the sill).


## A two-light window's straight part, from `y0` up to `y1`, in a face kit:
## two lights of leaded glass either side of a stone mullion, saddle bars
## across them and a coloured panel in each (the glass is stained), dressed
## jambs and a sill where it starts (`outer`: the outside face, which has the
## jambs and the sill).
static func lights(k: BuildingKit, y0: float, y1: float, rng: RandomNumberGenerator, outer := true) -> void:
	var glass: Color = [Color(0.2, 0.24, 0.3), Color(0.27, 0.22, 0.25), Color(0.22, 0.26, 0.23), Color(0.24, 0.24, 0.27)][rng.randi() % 4]
	var w := 1.2
	var ym := (y0 + y1) * 0.5
	k.plate(Vector3(w, y1 - y0, 0.02), Vector3(0, ym, 0.012), "glass", glass)
	for sx: float in [-1.0, 1.0]:
		var jewel: Color = GLASS[rng.randi() % GLASS.size()]
		k.plate(Vector3(0.36, minf(0.62, (y1 - y0) * 0.55), 0.008), Vector3(sx * 0.3, ym, 0.024), "glass", jewel)
	k.plate(Vector3(0.08, y1 - y0, 0.06), Vector3(0, ym, 0.035), "stone", DRESS)
	var y := y0 + 0.45
	while y < y1 - 0.05:
		k.plate(Vector3(w, 0.02, 0.016), Vector3(0, y, 0.03), "metal_dark", Color(0.1, 0.1, 0.1))
		y += 0.45
	if outer:
		for sx: float in [-1.0, 1.0]:
			k.box(Vector3(0.16, y1 - y0, 0.12), Vector3(sx * (w * 0.5 + 0.08), ym, 0.05), "stone", DRESS)
		if y0 < 1.5 or y0 > 5.0:
			k.box(Vector3(w + 0.4, 0.12, 0.22), Vector3(0, y0 - 0.06, 0.09), "stone", DRESS)


## A two-light window's head over `top`, in a face kit: the two lights'
## pointed heads, a round light in the tracery over them, all glazed, under
## a pointed arch of dressed stone and a hood mould.


## A two-light window's head over `top`, in a face kit: the two lights'
## pointed heads, a round light in the tracery over them, all glazed, under
## a pointed arch of dressed stone and a hood mould.
static func head(k: BuildingKit, top: float, rng: RandomNumberGenerator) -> void:
	var dress := DRESS
	k.prism(Vector3(1.2, 0.8, 0.02), Vector3(0, top + 0.4, 0.012), "glass", GLASS[rng.randi() % GLASS.size()].darkened(0.3))
	for sx: float in [-1.0, 1.0]:
		k.bar(Vector3(sx * 0.6, top, 0.03), Vector3(sx * 0.3, top + 0.4, 0.03), 0.06, 0.05, "stone", dress)
		k.bar(Vector3(0, top, 0.03), Vector3(sx * 0.3, top + 0.4, 0.03), 0.06, 0.05, "stone", dress)
		k.bar(Vector3(sx * 0.68, top, 0.05), Vector3(0, top + 0.82, 0.05), 0.16, 0.12, "stone", dress)
		k.bar(Vector3(sx * 0.84, top - 0.1, 0.09), Vector3(0, top + 0.98, 0.09), 0.07, 0.14, "stone", dress.lightened(0.05))
		k.box(Vector3(0.14, 0.12, 0.16), Vector3(sx * 0.86, top - 0.12, 0.09), "stone", dress.lightened(0.05))
	k.part(BuildingKit.ring(0.1, 0.14), "stone", Mats.place(Vector3(0, top + 0.53, 0.03), Vector3(PI * 0.5, 0, 0)), dress, false)


## A church's roof (`size`: its body's width, its eaves' height, its length
## along z, the west end at -z; its body a nave, or a chancel if short): the
## walls above the ground floor's up to the eaves (the rest of each window:
## its lights, its traceried head), a stone string course where they start,
## quoins up the corners, stepped buttresses between the nave's bays, the
## south porch's timber frame and roof on its dwarf walls, and a steep slate
## roof with lead flashings, a gable wall at each end (the nave's over the
## chancel and against the tower). All of it lifts off when men go in, as a
## house's roof does.


## A church's roof (`size`: its body's width, its eaves' height, its length
## along z, the west end at -z; its body a nave, or a chancel if short): the
## walls above the ground floor's up to the eaves (the rest of each window:
## its lights, its traceried head), a stone string course where they start,
## quoins up the corners, stepped buttresses between the nave's bays, the
## south porch's timber frame and roof on its dwarf walls, and a steep slate
## roof with lead flashings, a gable wall at each end (the nave's over the
## chancel and against the tower). All of it lifts off when men go in, as a
## house's roof does.
static func roof(church: Structure, rng: RandomNumberGenerator, ci: int) -> void:
	var width := church.size.x
	var span := church.size.z
	var h := church.size.y
	var chancel := span < 6.0
	var wall := BuildingMaterials.house_color(ci, DRESS)
	var k := church._kit(rng)
	k.sink.cast_all = true
	var plan := walls(width, span, chancel)
	for e: Array in plan:
		var p: Vector2 = e[0]
		var length: float = e[2]
		var wk := k.at_point(Vector3(p.x, 0, p.y), Vector3(0, e[1], 0))
		# (the nave's ends are drawn whole, below)
		if chancel or absf(sin(float(e[1]))) > 0.5:
			wk.box(Vector3(length, h - 3.0, 0.4), Vector3(0, 3.0 + (h - 3.0) * 0.5, 0), "church_stone", wall)
			wk.box(Vector3(length, 0.14, 0.1), Vector3(0, 3.0, 0.23), "stone", DRESS)
		if int(e[3]) == 1:
			var fk := wk.at_point(Vector3(0, 0, 0.2))
			var top := minf(3.0 + 1.3, h - 1.3)
			lights(fk, 3.0, top, rng)
			lights(wk.at_point(Vector3(0, 0, -0.2), Vector3(0, PI, 0)), 3.0, top, rng, false)
			head(fk, top, rng)
		var plan_at := porch_plan(e)
		if not plan_at.is_empty():
			porch(wk.at_point(Vector3(0, 0, 0.2 + PORCH.y * 0.5)), rng)
	# the nave's end walls above the ground floor: over the chancel arch, and
	# against the tower
	if not chancel:
		for ez: float in [-1.0, 1.0]:
			k.box(Vector3(width - 0.4, h - 3.0, 0.4), Vector3(0, 3.0 + (h - 3.0) * 0.5, ez * span * 0.5), "church_stone", wall)
			k.box(Vector3(width - 0.4, 0.14, 0.1), Vector3(0, 3.0, ez * (span * 0.5 + 0.23)), "stone", DRESS)
		# stepped buttresses between the bays
		var segs := maxi(1, int(round(span / 2.8)))
		for i in range(1, segs):
			var z := -span * 0.5 + span * i / segs
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.55, h * 0.62, 0.7), Vector3(sx * (width * 0.5 + 0.47), h * 0.31, z), "stone", DRESS.darkened(0.06))
				k.box(Vector3(0.36, h * 0.24, 0.56), Vector3(sx * (width * 0.5 + 0.38), h * 0.74, z), "stone", DRESS.darkened(0.06))
				k.prism(Vector3(0.56, 0.36, 0.36), Vector3(sx * (width * 0.5 + 0.38), h * 0.86 + 0.18, z), "stone", DRESS, Vector3(0, PI * 0.5, 0))
	# quoins up the corners above the ground floor's (the floor has theirs)
	for c: Vector2 in corners(width, span, chancel):
		quoins(k, c, 3.0, h, rng)
	var rk := k.at_point(Vector3.ZERO, Vector3(0, PI * 0.5, 0))
	BuildingRoofs.gable(rk, span, width, h, 50.0, 0.35, "roof_tile", SLATE,
		{"gable_material": "church", "gable_col": wall, "trim": Color(0.2, 0.2, 0.21), "gable_inset": -0.07, "gutters": not chancel,
		"downpipes": [[span * 0.5 - 0.6, 1.0], [-(span * 0.5 - 0.6), -1.0]], "wall_face": width * 0.5 + 0.2, "wall_face_x": span * 0.5 + 0.2})
	# (its snow, SnowRoof: the lips along its eaves, as a house's; a church
	# isn't heated through the week, so no icicles hang from it)
	church._roof_form = {"L": span, "W": width, "h": h, "pitch": 50.0, "fx": span * 0.5 + 0.2, "fz": width * 0.5 + 0.2, "hipped": false, "barn": false,
		"cold": true, "ang": PI * 0.5}
	# a stone cross on the east gable of each
	var apex := Vector3(0, h + (width * 0.5) * tan(deg_to_rad(50.0)) + 0.05, span * 0.5 + 0.1)
	k.box(Vector3(0.12, 0.9, 0.12), apex + Vector3(0, 0.45, 0), "stone", DRESS)
	k.box(Vector3(0.5, 0.12, 0.12), apex + Vector3(0, 0.62, 0), "stone", DRESS)


## The outer corners of a church body's walls that show (the nave's four; a
## chancel's two at its east end), in its frame.


## The outer corners of a church body's walls that show (the nave's four; a
## chancel's two at its east end), in its frame.
static func corners(width: float, length: float, chancel: bool) -> Array:
	var out := []
	for sx: float in [-1.0, 1.0]:
		out.append(Vector2(sx * (width * 0.5 + 0.2), length * 0.5 + 0.2))
		if not chancel:
			out.append(Vector2(sx * (width * 0.5 + 0.2), -length * 0.5 - 0.2))
	return out


## Dressed quoins up a church's outer corner `c`, from `y0` to `y1`: long and
## short in turn, each one tight in the corner (and filling it: the walls
## meet short of their outer corner).


## Dressed quoins up a church's outer corner `c`, from `y0` to `y1`: long and
## short in turn, each one tight in the corner (and filling it: the walls
## meet short of their outer corner).
static func quoins(k: BuildingKit, c: Vector2, y0: float, y1: float, rng: RandomNumberGenerator) -> void:
	var sx := signf(c.x)
	var sz := signf(c.y)
	var y := y0
	var i := 0
	while y + 0.2 < y1:
		var hgt := minf(0.3, y1 - y)
		var s := Vector3(0.62, hgt, 0.42) if i % 2 == 0 else Vector3(0.42, hgt, 0.62)
		k.box(s, Vector3(c.x - sx * (s.x * 0.5 - 0.025), y + hgt * 0.5, c.y - sz * (s.z * 0.5 - 0.025)), "stone", DRESS.darkened(rng.randf_range(0.0, 0.08)), Vector3.ZERO, false)
		y += hgt + 0.02
		i += 1


## The south porch, in a frame at its middle (its +z out from the church):
## an oak frame on its stone dwarf walls (those are low walls of their own:
## MapGen._church) - posts, wall plates, a cambered tie beam and arch braces
## over its mouth, cusped barge boards - under a steep slate roof, a stone
## cross on its gable.


## The south porch, in a frame at its middle (its +z out from the church):
## an oak frame on its stone dwarf walls (those are low walls of their own:
## MapGen._church) - posts, wall plates, a cambered tie beam and arch braces
## over its mouth, cusped barge boards - under a steep slate roof, a stone
## cross on its gable.
static func porch(k: BuildingKit, rng: RandomNumberGenerator) -> void:
	var pw := PORCH.x
	var pd := PORCH.y
	var oak := Color(0.3, 0.21, 0.13)
	var low := 0.9
	var eaves := 2.65
	var sides := pw * 0.5 - 0.25
	for sx: float in [-1.0, 1.0]:
		var x := sx * sides
		for z: float in [-pd * 0.5 + 0.2, 0.0, pd * 0.5 - 0.12]:
			k.box(Vector3(0.16, eaves - low, 0.16), Vector3(x, (low + eaves) * 0.5, z), "wood_dark", oak.darkened(rng.randf_range(0.0, 0.1)))
		k.box(Vector3(0.18, 0.12, pd), Vector3(x, low + 0.06, 0), "wood_dark", oak)
		k.box(Vector3(0.2, 0.18, pd + 0.1), Vector3(x, eaves + 0.09, 0), "wood_dark", oak)
		# the arch brace in the mouth
		k.beam(Vector3(x, eaves - 0.7, pd * 0.5 - 0.12), Vector3(sx * 0.35, eaves, pd * 0.5 - 0.12), 0.12, 0.12, "wood_dark", oak)
	k.box(Vector3(pw - 0.3, 0.2, 0.18), Vector3(0, eaves + 0.1, pd * 0.5 - 0.12), "wood_dark", oak)
	# the roof: two slopes of slate over the frame, rafters' ends under them
	var run := pw * 0.5 + 0.2
	var rise := run * tan(deg_to_rad(50.0))
	var slope := run / cos(deg_to_rad(50.0)) + 0.06
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(slope, 0.08, pd + 0.35), Vector3(sx * run * 0.5, eaves + 0.2 + rise * 0.5, 0.15), "roof_tile", SLATE, Vector3(0, 0, -sx * deg_to_rad(50.0)))
		# the barge boards, and the gable's open triangle (the dark of the roof)
		k.beam(Vector3(sx * (run + 0.02), eaves + 0.12, pd * 0.5 + 0.3), Vector3(0, eaves + 0.2 + rise, pd * 0.5 + 0.3), 0.22, 0.05, "wood_dark", oak.darkened(0.1))
	k.prism(Vector3(pw - 0.1, rise - 0.05, 0.04), Vector3(0, eaves + 0.2 + (rise - 0.05) * 0.5, pd * 0.5 - 0.16), "wood_dark", oak.darkened(0.35))
	k.box(Vector3(0.24, 0.12, pd + 0.4), Vector3(0, eaves + 0.24 + rise, 0.15), "plain_dark", SLATE.darkened(0.2))
	var top := Vector3(0, eaves + 0.28 + rise, pd * 0.5 + 0.28)
	k.box(Vector3(0.1, 0.6, 0.1), top + Vector3(0, 0.3, 0), "stone", DRESS)
	k.box(Vector3(0.36, 0.1, 0.1), top + Vector3(0, 0.42, 0), "stone", DRESS)


## A church's floor: flagstones (their joints), quoins up its outer corners
## (the walls meet short of them), and in the nave pews either side of a
## red runner down the aisle, facing east, the font by the doors, the pulpit
## by the chancel arch on the north side and the lectern on the south; in
## the chancel a tiled floor, the choir stalls either side, the altar on its
## step, a frontal on it and a cross and candlesticks, the rail before it.
## Wood and stone below a man's head: men inside stand among them.


## A church's floor: flagstones (their joints), quoins up its outer corners
## (the walls meet short of them), and in the nave pews either side of a
## red runner down the aisle, facing east, the font by the doors, the pulpit
## by the chancel arch on the north side and the lectern on the south; in
## the chancel a tiled floor, the choir stalls either side, the altar on its
## step, a frontal on it and a cross and candlesticks, the rail before it.
## Wood and stone below a man's head: men inside stand among them.
static func nave_floor(church: Structure, rng: RandomNumberGenerator) -> void:
	var k := church._kit(rng)
	var top := 0.06
	var nave := church.size.z > 6.0
	var joint := Color(0.36, 0.34, 0.31)
	var x := -church.size.x * 0.5 + 0.7
	while x < church.size.x * 0.5 - 0.1:
		k.plate(Vector3(0.012, 0.003, church.size.z), Vector3(x, top + 0.002, 0), "plain_dark", joint)
		x += 0.7
	var z := -church.size.z * 0.5 + 0.55
	while z < church.size.z * 0.5 - 0.1:
		k.plate(Vector3(church.size.x - 0.02, 0.003, 0.012), Vector3(0, top + 0.002, z), "plain_dark", joint)
		z += 0.55
	for c: Vector2 in corners(church.size.x, church.size.z, not nave):
		quoins(k, c, 0.0, 3.0, rng)
	var oak := Color(0.32, 0.22, 0.14)
	var brass := Color(0.75, 0.6, 0.25)
	if nave:
		var aisle := 1.4
		var pew := (church.size.x - 0.8 - aisle) * 0.5 - 0.1
		k.plate(Vector3(0.9, 0.006, church.size.z - 1.2), Vector3(0, top + 0.004, 0.2), "canvas", Color(0.3, 0.08, 0.07))
		var pz := -church.size.z * 0.5 + 3.4
		while pz < church.size.z * 0.5 - 2.2:
			for side: float in [-1.0, 1.0]:
				var px := side * (aisle * 0.5 + pew * 0.5)
				k.box(Vector3(pew, 0.05, 0.42), Vector3(px, top + 0.45, pz), "wood_dark", oak)
				k.box(Vector3(pew, 0.42, 0.05), Vector3(px, top + 0.7, pz - 0.22), "wood_dark", oak)
				k.box(Vector3(pew - 0.1, 0.04, 0.12), Vector3(px, top + 0.06, pz + 0.3), "canvas", Color(0.36, 0.12, 0.1))
				for ex: float in [-1.0, 1.0]:
					k.box(Vector3(0.06, 0.95, 0.52), Vector3(px + ex * pew * 0.5, top + 0.475, pz - 0.02), "wood_dark", oak.darkened(0.1))
			pz += 1.0
		# the font by the doors (across from the south door, clear of the way
		# in from the west): a bowl on a shaft, an oak cover
		var fz := -church.size.z * 0.5 + 1.4
		var fx := church.size.x * 0.25
		k.box(Vector3(0.9, 0.15, 0.9), Vector3(fx, top + 0.075, fz), "stone", DRESS.darkened(0.08))
		k.cyl(0.2, 0.26, 0.6, Vector3(fx, top + 0.45, fz), "stone", DRESS, Vector3.ZERO, 8)
		k.cyl(0.42, 0.34, 0.3, Vector3(fx, top + 0.9, fz), "stone", DRESS, Vector3.ZERO, 8)
		k.cyl(0.0, 0.4, 0.35, Vector3(fx, top + 1.22, fz), "wood_dark", oak.darkened(0.15), Vector3.ZERO, 8)
		# the pulpit: an oak tub on a stone foot, steps up to it, a desk
		var pp := Vector3(church.size.x * 0.5 - 1.05, top, church.size.z * 0.5 - 1.1)
		k.cyl(0.2, 0.28, 0.9, pp + Vector3(0, 0.45, 0), "stone", DRESS, Vector3.ZERO, 6)
		k.cyl(0.58, 0.5, 1.0, pp + Vector3(0, 1.4, 0), "wood_dark", oak, Vector3.ZERO, 6)
		k.cyl(0.62, 0.62, 0.06, pp + Vector3(0, 1.93, 0), "wood_dark", oak.darkened(0.1), Vector3.ZERO, 6)
		k.box(Vector3(0.5, 0.04, 0.32), pp + Vector3(-0.3, 1.97, 0), "wood_dark", oak.darkened(0.1), Vector3(0, 0, 0.3))
		for i in 3:
			var sh := 0.3 * (3 - i)
			k.box(Vector3(0.3, sh, 0.55), pp + Vector3(-0.66 - i * 0.3, sh * 0.5, 0), "wood_dark", oak.darkened(0.05))
		# the lectern: a brass eagle on a turned stand, the Bible on its wings
		var lp := Vector3(-church.size.x * 0.5 + 1.2, top, church.size.z * 0.5 - 1.2)
		k.cyl(0.24, 0.3, 0.08, lp + Vector3(0, 0.04, 0), "metal", brass, Vector3.ZERO, 10)
		k.cyl(0.05, 0.07, 1.0, lp + Vector3(0, 0.55, 0), "metal", brass, Vector3.ZERO, 8)
		k.part(Res.sphere(0.13, 8), "metal", Transform3D(Basis.IDENTITY, lp + Vector3(0, 1.1, 0)), brass)
		k.box(Vector3(0.6, 0.04, 0.34), lp + Vector3(0, 1.24, 0.04), "metal", brass, Vector3(-0.45, 0, 0))
		k.box(Vector3(0.44, 0.06, 0.3), lp + Vector3(0, 1.29, 0.04), "canvas", Color(0.14, 0.08, 0.07), Vector3(-0.45, 0, 0))
	else:
		# encaustic tiles: red and buff in a band down the middle, black edges
		k.plate(Vector3(church.size.x - 0.5, 0.008, church.size.z - 0.6), Vector3(0, top + 0.004, 0), "paint", Color(0.42, 0.18, 0.12))
		var tz := -church.size.z * 0.5 + 0.6
		while tz < church.size.z * 0.5 - 0.6:
			k.plate(Vector3(church.size.x - 0.8, 0.01, 0.22), Vector3(0, top + 0.006, tz), "paint", Color(0.66, 0.56, 0.4))
			tz += 0.5
		# the choir stalls, a desk before each
		for sx: float in [-1.0, 1.0]:
			var cx := sx * (church.size.x * 0.5 - 0.55)
			k.box(Vector3(0.45, 0.45, 2.2), Vector3(cx, top + 0.225, -0.6), "wood_dark", oak.darkened(0.08))
			k.box(Vector3(0.06, 0.6, 2.2), Vector3(cx + sx * 0.22, top + 0.75, -0.6), "wood_dark", oak.darkened(0.12))
			k.box(Vector3(0.3, 0.9, 2.2), Vector3(cx - sx * 0.48, top + 0.45, -0.6), "wood_dark", oak)
			k.box(Vector3(0.38, 0.04, 2.24), Vector3(cx - sx * 0.48, top + 0.92, -0.6), "wood_dark", oak.darkened(0.1), Vector3(0, 0, sx * 0.2))
		var az := church.size.z * 0.5 - 0.75
		k.box(Vector3(church.size.x - 0.6, 0.15, 1.6), Vector3(0, top + 0.075, church.size.z * 0.5 - 1.0), "stone", DRESS.darkened(0.05))
		k.box(Vector3(1.8, 0.95, 0.75), Vector3(0, top + 0.15 + 0.475, az), "stone", DRESS)
		k.plate(Vector3(1.9, 0.02, 0.85), Vector3(0, top + 1.11, az), "canvas", Color(0.88, 0.86, 0.8))
		k.plate(Vector3(1.86, 0.7, 0.02), Vector3(0, top + 0.75, az - 0.39), "canvas", Color(0.36, 0.12, 0.3))
		k.plate(Vector3(0.1, 0.7, 0.024), Vector3(0, top + 0.75, az - 0.39), "canvas", brass)
		k.box(Vector3(0.06, 0.55, 0.06), Vector3(0, top + 1.4, az + 0.2), "metal", brass)
		k.box(Vector3(0.3, 0.06, 0.06), Vector3(0, top + 1.52, az + 0.2), "metal", brass)
		for sx: float in [-1.0, 1.0]:
			k.cyl(0.03, 0.04, 0.3, Vector3(sx * 0.6, top + 1.27, az + 0.15), "metal", brass, Vector3.ZERO, 6)
			k.cyl(0.012, 0.012, 0.16, Vector3(sx * 0.6, top + 1.5, az + 0.15), "paint", Color(0.92, 0.9, 0.84), Vector3.ZERO, 6)
		var rz := church.size.z * 0.5 - 2.2
		k.bar(Vector3(-church.size.x * 0.5 + 0.5, top + 0.75, rz), Vector3(church.size.x * 0.5 - 0.5, top + 0.75, rz), 0.08, 0.06, "wood_dark", oak)
		var px2 := -church.size.x * 0.5 + 0.5
		while px2 <= church.size.x * 0.5 - 0.45:
			if absf(px2) > 0.5:
				k.box(Vector3(0.05, 0.75, 0.05), Vector3(px2, top + 0.375, rz), "wood_dark", oak)
			px2 += 0.35


## Each part of a house wall's body as drawn: [its rect in the face (x, y),
## its tint], so a stain can fade into exactly the wall it lies on.


## A parish church's west tower (square, and how tall to its battlements),
## its chancel's length and its spire's height (see MapGen._church).
const TOWER := 4.6


const TOWER_H := 15.5


const CHANCEL := 4.4


const SPIRE := 9.0


## The tower's ground stage (the west porch: how tall to its ceiling, how
## thick its walls, how wide its west doorway and how tall, its head clear of
## a man), and the south porch (wide, deep).
const STAGE := 3.6


const TOWER_WALL := 0.6


const WEST_DOOR := 1.5


const DOOR_H := 2.6


const PORCH := Vector2(3.0, 2.4)
