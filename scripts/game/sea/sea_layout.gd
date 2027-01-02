class_name SeaLayout
extends RefCounted
## Each hull or gun has a drawing of rated strips. Sister ships can share
## the dimensions while retaining different weapons and plate thicknesses.
const BOOK := "res://assets/sea/fleet.json"
## The first two registers differ only in labels. Both use the original
## layout ID so saved battles and connected captains remain compatible.
const RELABELED := "8eb9f2f4bf76f49fbbaa2be28b2b7743592d64b3a1ea45b044e1b50f1cd14c63"
const ORIGINAL := "405526aa3d3297d31ae0b3e6a0d134202046994be0d74905d9e7a44e4f4619f5"
static var _index: Dictionary = (preload("res://assets/sea/fleet.json") as JSON).data
static var _key := ""


static func key() -> String:
	if _key.is_empty():
		# The book includes a digest of the section tables. Painting a ship
		# has no bearing on its replay or on whether two peers can fight.
		var digest := FileAccess.get_sha256(BOOK)
		_key = "fl1-" + (ORIGINAL if digest == RELABELED else digest)
	return _key


static func ship(id: String) -> Dictionary:
	return _index.ships[id]


static func vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func equip(s: SeaSpec) -> void:
	var guns: Array = s.layout.guns
	assert(guns.size() == s.mounts.size() and s.layout.tier == s.tier)
	for i: int in guns.size():
		var m := s.mounts[i]
		var site: Dictionary = guns[i]
		assert(site.mm == m.mm and site.n == m.barrels and site.kind == m.type)
		m.number = i+1
		m.model = site.model
		m.source_note = str(site.get("datum",""))
		if site.has("donor") and m.source_note == "":
			m.source_note = "Weapon from " + str(site.donor)
		m.pos = vec(site.pos)
		m.rest = deg_to_rad(site.yaw)
		if is_equal_approx(m.rest, -PI):
			m.rest = PI
		var model: Dictionary = _index.models[m.model]
		m.pivot = vec(model.pivot)
		for node: Array in model.fire:
			m.fire.append(vec(node))
		m.radius = model.size[0]
		m.height = model.size[1]
		m.tube_length = m.pivot.z - m.fire[0].z
		if m.type == SeaSpec.Battery.TORPEDO:
			m.tube_length = m.fire[0].z + float(model.size[2])
			m.hidden = "Invisible" in m.model
		_arcs(m, site)
	for row: Array in SeaRegister.AA.get(s.id, SeaRegister.AA[s.family]):
		s.unplaced[Vector2i(row[0], row[1])] = int(row[2])
	for gun: Dictionary in s.layout.aa:
		gun.part = _index.models[gun.model]
		var pair := Vector2i(gun.mm, gun.n)
		s.unplaced[pair] -= 1
		if s.unplaced[pair] == 0:
			s.unplaced.erase(pair)


## Subtract firing exclusions without adding mechanical stops. A 0–0
## traverse arc means full rotation. Some tubes can steer beyond the stop.
static func _arcs(m: SeaSpec.Mount, site: Dictionary) -> void:
	var start := wrapf(site.sector[0], -180.0, 180.0)
	var span := fposmod(float(site.sector[1]) - float(site.sector[0]), 360.0)
	m.arc = Vector2(start, start + span) if span > 0 else Vector2(-180,180)
	var open := PackedVector2Array([m.arc])
	for zone: Array in site.get("dead",[]):
		for turn: int in range(-1, 2):
			var lo := wrapf(zone[0], -180.0, 180.0) + 360 * turn
			var hi := lo + fposmod(float(zone[1]) - float(zone[0]), 360)
			var left := PackedVector2Array()
			for seg: Vector2 in open:
				if lo > seg.x:
					left.append(Vector2(seg.x, minf(seg.y, lo)))
				if hi < seg.y:
					left.append(Vector2(maxf(hi, seg.x), seg.y))
			open = left
	m.altitude = Vector2(site.elevation[0], site.elevation[1]) * PI / 180
	for bound: Array in site.get("pitch",[]):
		var last := float(bound[0]) + fposmod(float(bound[1]) - float(bound[0]), 360.0)
		m.limits_by_yaw.append(Vector4(bound[0],last,bound[2],bound[3]) * PI / 180)
	m.arc *= PI / 180
	m.low = PI
	m.high = 0.0
	var gyro := Vector2(site.gyro[0], site.gyro[1]) if site.has("gyro") else Vector2.ZERO
	m.gyro = gyro != Vector2.ZERO
	for seg: Vector2 in open:
		var limits := (seg + gyro) * PI / 180.0
		m.sectors.append(limits)
		for a: float in [limits.x, limits.y]:
			var bearing := absf(wrapf(m.rest - a, -PI, PI))
			m.low = minf(m.low, bearing)
			m.high = maxf(m.high, bearing)
	assert(not m.sectors.is_empty())
	if m.covers(0):
		m.low = 0
	if m.covers(PI):
		m.high = PI


static func plates(s: SeaSpec, shape: SeaArmor) -> void:
	var info := s.layout
	_loft(info.drawing, _zones(info.ratings,info.barbettes), -1, shape.fixed)
	for i: int in s.mounts.size():
		var site: Dictionary = info.guns[i]
		var faces: Array = []
		if site.has("ratings"):
			_loft(_index.models[site.model].drawing, _zones(site.ratings,{}), i, faces)
		shape.turrets.append(faces)


## One signed axis and pairs of cross-section measurements in millimetres.
## Split twisted plating and the narrowing ends of a strake into triangles.
## This surface is shared by the section view, impact test and armor overlay.
static func _loft(drawing: String, zones: Dictionary, mount: int, out: Array) -> void:
	var plan := load("res://assets/sea/sections/" + drawing + ".json") as JSON
	for run: Array in plan.data:
		var zone: Array = zones[int(run[0])]
		var axis := absi(int(run[1])) - 1
		var u := 0 if axis == 2 else axis + 1
		var w := 3-axis-u
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for j: int in range(2,run.size(),5):
			var c := Vector3.ZERO
			c[axis] = float(run[j])*0.001
			var d := c
			c[u] = float(run[j+1])*0.001
			c[w] = float(run[j+2])*0.001
			d[u] = float(run[j+3])*0.001
			d[w] = float(run[j+4])*0.001
			if int(run[1]) < 0:
				var swap := c
				c = d
				d = swap
			if j > 2:
				if a == b:
					_face([a,c,d],zone,mount,out)
				elif c == d:
					_face([a,c,b],zone,mount,out)
				elif absf((c-a).cross(d-a).normalized().dot(b-a)) < 0.0003:
					_face([a,c,d,b],zone,mount,out)
				else:
					_face([a,c,d],zone,mount,out)
					_face([a,d,b],zone,mount,out)
			a = c
			b = d


static func _zones(ratings: Dictionary, barbettes: Dictionary) -> Dictionary:
	var zones := {}
	for code: String in ratings:
		var name: String = _index.tags[str(int(code) & 255)]
		var tag := _tag(name)
		zones[int(code)] = [tag[0], tag[1], int(ratings[code]), int(barbettes.get(code,-1)), name, "Cit" in name, int(code)]
	return zones


static func _face(v: PackedVector3Array, zone: Array, mount: int, out: Array) -> void:
	var p := SeaArmor.Plate.new(zone[0],zone[1],zone[2],v,zone[3])
	p.code = zone[6]
	if mount >= 0:
		p.mount = mount
		p.group = SeaArmor.GUNS
	p.tag = zone[4]
	p.citadel = zone[5]
	if p.tag == "Cas_Deck" and absf(p.normal.y) < 0.98:
		p.title = "Deck slope"
		p.group = SeaArmor.INSIDE
	elif p.tag == "TurretTop" and absf(p.normal.y) < 0.98:
		p.title = "Turret sloped roof"
	out.append(p)


## These are inspector labels, never replacement thicknesses.
static func _tag(name: String) -> Array:
	match name:
		"TurretFwd": return [SeaArmor.GUNS, "Turret face"]
		"TurretTop": return [SeaArmor.GUNS, "Turret roof"]
		"TurretSide", "AuTurretSide": return [SeaArmor.GUNS, "Turret side"]
		"TurretAft": return [SeaArmor.GUNS, "Turret rear"]
		"TurretDown": return [SeaArmor.GUNS, "Turret base"]
		"Belt": return [SeaArmor.HULL, "Belt"]
		"Bottom": return [SeaArmor.HULL, "Keel"]
		"Cas_Belt": return [SeaArmor.HULL, "Casemate belt"]
		"Bulge": return [SeaArmor.HULL, "Torpedo protection"]
	if name.begins_with("Tur") or name.begins_with("Art"):
		return [SeaArmor.INSIDE, "Barbette"]
	if "Bridge" in name:
		return [SeaArmor.WORKS, "Conning tower"]
	if name.begins_with("SS_") or name.begins_with("Dual_SS_SS"):
		return [SeaArmor.WORKS, "Superstructure"]
	if name.begins_with("Rudder"):
		return [SeaArmor.INSIDE, "Steering protection"]
	if "Trans" in name:
		return [SeaArmor.INSIDE, "Transverse bulkhead"]
	if "Cit" in name:
		if "Deck" in name:
			return [SeaArmor.INSIDE, "Armored deck"]
		if "Inclin" in name:
			return [SeaArmor.INSIDE, "Citadel slope"]
		return [SeaArmor.INSIDE, "Citadel " + name.get_slice("_",1).to_lower()]
	if "Inclin" in name:
		return [SeaArmor.INSIDE, "Deck slope"]
	if "Deck" in name:
		return [SeaArmor.DECK, "Bow deck" if "Bow" in name else ("Stern deck" if "St" in name else "Weather deck")]
	if "Bow" in name or "St" in name:
		return [SeaArmor.HULL, "Bow" if "Bow" in name else "Stern"]
	return [SeaArmor.HULL, "Hull"]
