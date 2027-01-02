class_name PremadeMap
extends RefCounted
## The premade battlefields: places laid out by hand (maps/<key>.json) rather
## than generated from a seed, each built round an idea of how it's fought.
## A map's file says where everything that shapes the fighting goes - the
## hills, the water, the roads and their bridges, the town's street grid, the
## villages, the woods, the hedges, the old trenches - and MapGen.premade
## builds it with the same pieces the generated maps use. What's left to
## chance (which house stands on which lot, a farm's orchard) draws on the
## map's own seed, so the place comes out the same every time.
##
## A battle map is fair by being the same for both sides: what the file marks
## "pair" gets a copy turned 180 degrees about the middle ("symmetry":
## "rotate", the default) or reflected across the line between the halves
## ("mirror": the sea stays on the same side), so each side's HQ has the same
## ground in front of it, in the same order.

const DIR := "res://maps/"

## The premade maps, in the order the menu offers them (maps/maps.json: the
## menu reads it too, and names no game class).
static func keys() -> Array:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "maps.json"))
	return data if data is Array else []

static var _cache := {}


## A map's definition, read from its file and its pairs filled in ({} if
## there's no such map).
static func find(key: String) -> Dictionary:
	if key == "":
		return {}
	if _cache.has(key):
		return _cache[key]
	var path := DIR + key + ".json"
	if not FileAccess.file_exists(path):
		push_error("PremadeMap: no map %s" % path)
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("PremadeMap: %s doesn't read as a map" % path)
		return {}
	var def := expand(data)
	def["key"] = key
	_cache[key] = def
	return def


## The menu's list: [key, name, concept, size] of each.
static func catalogue() -> Array:
	var out := []
	for k: Variant in keys():
		var d := find(String(k))
		if not d.is_empty():
			out.append([String(k), String(d.name), String(d.concept), int(d.size)])
	return out


## A map's size, in metres (0: no such map).
static func size_of(key: String) -> int:
	return int(find(key).get("size", 0))


## The other side's copy of p: turned half round the middle of the map, or
## (`mirror`) reflected across the line between the halves.
static func turned(p: Vector2, mirror := false) -> Vector2:
	return Vector2(p.x, -p.y) if mirror else -p


static func v2(a: Variant) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func v3(a: Variant) -> Vector3:
	return Vector3(float(a[0]), 0.0, float(a[1]))


static func line(pts: Variant) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Variant in pts:
		out.append(v2(p))
	return out


## The file's lists with their points made vectors and every "pair" entry
## followed by its turned copy (its "names"' second name, if it has names).
static func expand(raw: Dictionary) -> Dictionary:
	var d := raw.duplicate(true)
	var mirror := String(d.get("symmetry", "rotate")) == "mirror"
	d["mirror"] = mirror
	for list_key: String in ["towns", "villages", "roads", "woods", "hedges", "positions", "ponds", "fords", "relief", "radar", "quays", "footbridges", "cars", "wrecks", "crates", "houses", "patchwork", "stops"]:
		var src: Array = d.get(list_key, [])
		var out := []
		for e: Variant in src:
			var item: Dictionary = _vectors(e if e is Dictionary else {"c": e})
			out.append(item)
			if bool(item.get("pair", false)):
				var copy := _turn(item, mirror)
				# (the copy may differ in dress: a pontoon where its pair has a stone arch)
				copy.merge(item.get("pair_set", {}), true)
				if item.has("names"):
					copy["name"] = String(item.names[1])
					item["name"] = String(item.names[0])
				out.append(copy)
		d[list_key] = out
	if d.has("rivers"):
		var rivers := []
		for r: Dictionary in d.rivers:
			rivers.append({"pts": line(r.pts), "w": float(r.w)})
		d["rivers"] = rivers
	return d


static func _vectors(e: Dictionary) -> Dictionary:
	var out := e.duplicate(true)
	for k: String in ["c", "a", "b", "d"]:
		if out.has(k):
			out[k] = v2(out[k])
	if out.has("pts"):
		out["pts"] = line(out.pts)
	return out


static func _turn(e: Dictionary, mirror: bool) -> Dictionary:
	var out := e.duplicate(true)
	out.erase("pair")
	for k: String in ["c", "a", "b"]:
		if out.has(k):
			out[k] = turned(out[k], mirror)
	if out.has("d"):
		# (a direction: a village's street runs the same way, mirrored or not)
		var dv: Vector2 = out.d
		out["d"] = Vector2(dv.x, -dv.y) if mirror else -dv
	if out.has("pts"):
		var pts := PackedVector2Array()
		for p: Vector2 in out.pts:
			pts.append(turned(p, mirror))
		out["pts"] = pts
	if out.has("yaw"):
		out["yaw"] = -float(out.yaw) if mirror else float(out.yaw) + PI
	return out
