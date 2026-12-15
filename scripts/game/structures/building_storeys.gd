class_name BuildingStoreys
extends RefCounted
## The floor a house has over its ground floor. The ground floor is its walls
## (Structure "house_wall", each a piece of cover men fight from); the storey
## above is looks only, drawn with the house's roof (Structure "roof", its
## eaves that much higher), so it lifts off with the roof when men go in, and
## comes down with it when a wall under it is knocked out (Structure
## _bring_down_floors). Work in the house's own frame: x by z centred on it,
## y up from the ground floor's foot.

## Floor to floor.
const STOREY := 2.8
## The ground floor's height: where a storey over it starts.
const GROUND := 3.0
## A window up there: its size, and its sill over the floor.
const WINDOW := Vector2(1.1, 1.25)
const SILL := 0.85
## Shutter paints up there (the ground floor's, by the house).
const SHUTTERS := [Color(0.24, 0.36, 0.27), Color(0.31, 0.39, 0.46), Color(0.36, 0.25, 0.16), Color(0.5, 0.22, 0.17)]


## The storey over a ground floor `L` by `W`, from `y0` up to `y1`, in the
## house's `material` and colour, its woodwork `trim`: the floor slab (the
## ceiling of the rooms under it), walls on the ground floor's lines with
## windows in most bays, a string course at the floor and a band under the
## eaves. Curtains as the house hangs them; a lamp on in some rooms, unless
## the house is dark (`lamps` false: hit, or a ruin). True if a lamp is lit.
## `party`: the ends it shares with the house next door in a terrace (1 the
## -x end, 2 the +x end), blind walls with no window in them.
static func upper(k: BuildingKit, span: float, width: float, y0: float, y1: float, material: String, col: Color, trim: Color, rng: RandomNumberGenerator, lamps := true, party := 0) -> bool:
	var h := y1 - y0
	k.box(Vector3(span - 0.4, 0.22, width - 0.4), Vector3(0, y0 - 0.1, 0), "plaster", Color(0.8, 0.78, 0.74))
	var lit := false
	var curtains: String = ["drapes", "drapes", "blind", "nets", ""][rng.randi() % 5]
	var fabric: Color = BuildingFurnishings.FABRICS[rng.randi() % BuildingFurnishings.FABRICS.size()]
	# how its windows are dressed outside (a stream of its own, so the rest is
	# as it was): shutters on some, in one paint and style for the house, and
	# on some an iron guard across the front windows
	var dress := RandomNumberGenerator.new()
	dress.seed = rng.seed ^ 0x5b0c1e
	var shutters: Variant = SHUTTERS[dress.randi() % SHUTTERS.size()] if dress.randf() < 0.4 else null
	var louvred := dress.randf() < 0.5
	var guards := dress.randf() < 0.3
	# (the long walls run across the corners, the ends fit between them, as
	# the walls under them are laid)
	var sides := [[Vector3(0, y0, -(width * 0.5 + 0.2)), PI, span], [Vector3(0, y0, width * 0.5 + 0.2), 0.0, span],
		[Vector3(-(span * 0.5 + 0.2), y0, 0), -PI * 0.5, width - 0.4], [Vector3(span * 0.5 + 0.2, y0, 0), PI * 0.5, width - 0.4]]
	for si in 4:
		var s: Array = sides[si]
		var fk := k.at_point(s[0], Vector3(0, s[1], 0))
		var length: float = s[2]
		var bays := maxi(1, int(round(length / 2.8)))
		var xs: Array[float] = []
		var blind := (si == 2 and (party & 1) != 0) or (si == 3 and (party & 2) != 0)
		for i in bays:
			# (every bay of the front and back has its window, most of the ends)
			if rng.randf() < (0.92 if si < 2 else 0.55) and not blind:
				xs.append((i + 0.5) * length / bays - length * 0.5)
		# (its grime from a stream of its own, so the windows stay as they were)
		var dirt := RandomNumberGenerator.new()
		dirt.seed = rng.seed ^ (0x51d1e5 + si)
		wall(fk, length, h, xs, material, col, dirt)
		if si < 2:
			# (the long walls close the corners and dress them, as the
			# ground floor's do; not where the house shares its end with the
			# next in a terrace. The front is turned round: its -x is the
			# house's +x.)
			for side: float in [-1.0, 1.0]:
				var end_bit := 1 if (side < 0.0) == (si == 1) else 2
				if (party & end_bit) == 0:
					BuildingWalls.corner(fk, length, side, h, material, col, 0.0, h - 0.1)
		for x in xs:
			var opts := {"material": material, "wall": col, "frame": trim, "curtains": curtains, "curtain": fabric}
			# (a room front or back reaches halfway through the house; one at
			# an end, halfway along it: what the glass shows of it, WindowRooms)
			opts["room"] = clampf((width if si < 2 else span) * 0.5, 2.5, 4.5)
			if rng.randf() < 0.3:
				opts["glazing"] = 0.85
				if lamps:
					opts["lit"] = true
					lit = true
			if shutters is Color and si < 2:
				opts["shutters"] = shutters
				opts["shutter"] = "louvred" if louvred else "boarded"
				opts["open"] = [dress.randf_range(0.0, 0.2), dress.randf_range(0.0, 0.2)]
			BuildingOpenings.window(fk, Vector3(x, SILL + WINDOW.y * 0.5, 0), WINDOW, opts)
			if guards and si < 2:
				BuildingOpenings.guard(fk, Vector3(x, SILL, 0), WINDOW.x)
	return lit


## A storey's wall `length` long and `h` tall in a face kit (its outer face
## at z = 0, 0.4 m deep behind it), a window at each of `xs`: the wall around
## them, a string course along the floor and a band under the eaves, and
## (given `dirt` to draw it from) the grime under the eaves
## (BuildingWeathering.grime).
static func wall(k: BuildingKit, length: float, h: float, xs: Array[float], material: String, col: Color, dirt: RandomNumberGenerator = null) -> void:
	var surf := BuildingMaterials.surface(material)
	var top := SILL + WINDOW.y
	var gaps: Array = []
	for x in xs:
		gaps.append(Rect2(x - WINDOW.x * 0.5, SILL, WINDOW.x, WINDOW.y))
	k.box(Vector3(length, SILL, 0.4), Vector3(0, SILL * 0.5, -0.2), surf, col)
	k.box(Vector3(length, h - top, 0.4), Vector3(0, top + (h - top) * 0.5, -0.2), surf, col)
	for run: Vector2 in BuildingWalls.runs(-length * 0.5, length * 0.5, SILL, top, gaps):
		if run.y - run.x > 0.02:
			k.box(Vector3(run.y - run.x, WINDOW.y, 0.4), Vector3((run.x + run.y) * 0.5, SILL + WINDOW.y * 0.5, -0.2), surf, col)
	BuildingWalls.face(k, length, h, material, col, gaps, {"plinth": 0.0, "band": h - 0.1})
	BuildingWalls.band(k, length, 0.07, material, col, [], 0.14, 0.05)
	var finish: String = BuildingMaterials.value(material, "finish", "render")
	if dirt != null and finish in ["render", "brick", "stone", "panels", "cast"]:
		var rects: Array = [Rect2(-length * 0.5, 0.0, length, SILL), Rect2(-length * 0.5, top, length, h - top)]
		for run: Vector2 in BuildingWalls.runs(-length * 0.5, length * 0.5, SILL, top, gaps):
			if run.y - run.x > 0.02:
				rects.append(Rect2(run.x, SILL, run.y - run.x, WINDOW.y))
		var tint := Mats.tint_for(surf, col)
		BuildingWeathering.grime(k, length, h - 0.1, rects, surf, func(_p: Vector2) -> Color: return tint,
			1.0 if finish == "render" else 0.55, dirt, false, 0.14)
