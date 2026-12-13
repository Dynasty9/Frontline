class_name SeaSpec
extends RefCounted
## Ship-local metres, Y at the waterline, +X starboard, -Z forward.
## Every pivot, shell origin and inspector surface uses this frame.

const AP := "AP"
const HE := "HE"
const SAP := "SAP"
const KNOT := 1852.0 / 3600.0
const TRAVEL := KNOT * 5.22
const BALLISTIC := 2.61
const STATIONS := [-0.5, -0.47, -0.41, -0.34, -0.26, -0.18, -0.1, 0, 0.15, 0.24, 0.32, 0.4, 0.46, 0.485, 0.5]
const BREADTH := [0.015, 0.14, 0.34, 0.59, 0.79, 0.93, 0.99, 1, 0.98, 0.927, 0.84, 0.685, 0.49, 0.34, 0.065]
enum Battery { MAIN, SECONDARY, TORPEDO, AA }

class Shell:
	var kind: String
	var caliber: float
	var damage: int
	var velocity: float
	var t12: float
	var pen12: float
	var chance: float
	var speed12: float
	var fuse: float
	var arm: float
	var glance: float
	var bounce: float
	var norm: float
	var fall12: float

	func _init(mm: float, angle12: float, a: Array) -> void:
		caliber = mm
		kind = a[0]
		damage = a[1]
		velocity = a[2]
		t12 = a[3]
		pen12 = a[4]
		chance = a[5] * 0.01
		fall12 = deg_to_rad(angle12)
		if a.size() > 6:
			speed12 = a[6]
			fuse = a[7] * 0.001
			arm = a[8]
			glance = a[9]
			bounce = a[10]
			norm = a[11]

	## Fit the published 12 km point and muzzle speed. Physical impact
	## velocity and fuse time stay uncompressed inside the armor.
	func flight(metres: float) -> float:
		var u := metres / 12000.0
		return metres / (velocity * BALLISTIC) + (t12 - 12000.0 / (velocity * BALLISTIC)) * u * u

	func impact(metres: float) -> float:
		return velocity / (1.0 + (velocity / maxf(1.0, speed12) - 1.0) * metres / 12000.0)

	func penetration(metres: float) -> float:
		if kind != AP:
			return pen12
		return pen12 * pow(impact(metres) / speed12, 1.43)

	func fall(metres: float) -> float:
		return minf(0.98, fall12 * pow(maxf(0.001, metres / 12000.0), 1.42))

	func overmatches(plate_mm: float) -> bool:
		return kind != HE and caliber > 14.3 * plate_mm


class Mount:
	var type: Battery
	var pos: Vector3
	var barrels: int
	var mm: float
	var radius: float
	var height: float
	var tube_length: float
	var low: float
	var high: float
	var rest: float
	var reload: float
	var shell: Shell
	var number: int
	var source_note := ""
	var model := ""
	var parent := -1
	var fire := PackedVector3Array()
	var pivot := Vector3.ZERO
	var arc := Vector2.ZERO
	var sectors := PackedVector2Array()
	var altitude := Vector2(-0.055, 0.84)
	var limits_by_yaw: Array[Vector4] = []
	var gyro := false
	var hidden := false

	## Z-39 carried a trainer's hood on the after quad. Both banks
	## retain the same bores, training limits and ammunition.
	func housing() -> String:
		return model+"/hood" if model.begins_with("GGT078") and pos.z > 0 else model

	func designation() -> String:
		if hidden:
			return "Fixed internal tube"
		if type == Battery.TORPEDO:
			match model.get_slice("_",0):
				"AGT004": return "Mark 14"
				"AGT005": return "Mark 15 · blast shield"
				"FGT042": return "Modèle 1928 T"
				"IGT054": return "Double-tier quadruple mount"
				"GGT084": return "Triple mount · enclosed"
				"GGT078": return "Quad mount · armored hood" if housing() != model else "Open quadruple mount"
				"WGT005": return "Mark X"
				"BGT023","BGT047","UGT2004": return "TR Mark IV"
				"BGT050","BGT051": return "QR Mark VII"
				"RGT010": return "39-U"
				"RGT054": return "1-N"
			if model.begins_with("J"):
				return "Type 93 torpedoes"
			return "Trainable deck mount"
		return model.substr(model.find("_")+1).replace("_"," ")

	## Arcs are clockwise relative to the hardpoint, before the Y
	## rotation that trains the gun. They can wrap and need not be symmetric.
	func source_angle(yaw: float, limits: Vector2) -> float:
		var mid := (limits.x + limits.y) * 0.5
		return mid + wrapf(rest - yaw - mid, -PI, PI)

	func covers(yaw: float) -> bool:
		for limits: Vector2 in sectors:
			var offset := source_angle(yaw,limits)
			if offset >= limits.x-0.00001 and offset <= limits.y+0.00001:
				return true
		return false

	## Smallest course change that would bring this bearing into arc.
	## Positive ship yaw is a turn to port.
	func open_arc(yaw: float) -> float:
		var best := INF
		for limits: Vector2 in sectors:
			var at := source_angle(yaw,limits)
			var turn := clampf(at,limits.x,limits.y)-at
			if absf(turn)<absf(best):
				best = turn
		return best

	## A turret may cross north but cannot take a shortcut through its bridge.
	func train(old: float, yaw: float, step: float) -> float:
		if arc.y-arc.x >= TAU-0.00001:
			return rotate_toward(old,yaw,step)
		var goal := clampf(source_angle(yaw,arc),arc.x,arc.y)
		return rest - move_toward(source_angle(old,arc),goal,step)

	## Some decks and neighboring gunhouses restrict elevation during traverse.
	func elevate(yaw: float, pitch: float) -> float:
		for limit: Vector4 in limits_by_yaw:
			var a := source_angle(yaw, Vector2(limit.x, limit.y))
			if limit.x - 0.00001 <= a and a <= limit.y + 0.00001:
				return clampf(pitch, limit.z, limit.w)
		return clampf(pitch, altitude.x, altitude.y)

	func cradle() -> Vector3:
		return pivot

	func trunnion(gun: int) -> Vector3:
		return fire[gun] if type == Battery.TORPEDO else Vector3(fire[gun].x,pivot.y,pivot.z)

	func tip(gun: int, elevation: float) -> Vector3:
		if type == Battery.TORPEDO:
			return fire[gun] + Vector3.FORWARD * tube_length
		return pivot + (fire[gun] - pivot).rotated(Vector3.RIGHT,elevation)

	func muzzle(gun: int, yaw: float, elevation: float) -> Vector3:
		var end := fire[gun] if type == Battery.TORPEDO else tip(gun,elevation)
		return pos + end.rotated(Vector3.UP,yaw)


var id: String
var title: String
var family: String
var navy: String
var role: String
var year: int
var tier: int
var length: float
var beam: float
var draft: float
var freeboard: float
var bridge: float
var stacks: Array[float] = []
var hp: int
var belt: int
var ends: int
var deck: int
var tds: float
var speed: float
var radius: float
var shift: float
var detect: float
var caliber: int
var reach: float
var reload: float
var traverse: float
var dispersion12: Vector2
var sigma: float
var secondary_range: float
var mass_kg: float
var shells: Array[Shell] = []
var mounts: Array[Mount] = []
var main_count := 0
var secondary_count := 0
var torpedo_start := 0
var torpedo: Array
var layout: Dictionary
## Light AA present in the chosen refit but without a verified socket.
var unplaced: Dictionary[Vector2i,int] = {}
var armor: SeaArmor
static var _cache: Dictionary[String, SeaSpec] = {}


static func of(key: String) -> SeaSpec:
	if not SeaRegister.SHIPS.has(key):
		key = SeaRegister.DEFAULT
	if not _cache.has(key):
		_cache[key] = SeaSpec.new(key)
	return _cache[key]


func _init(key: String) -> void:
	id = key
	var record: Array = SeaRegister.SHIPS[key]
	title = record[0]
	family = record[1]
	year = record[2]
	tier = record[3]
	var h: Array = record[4]
	length = h[0]
	beam = h[1]
	hp = h[2]
	belt = h[3]
	ends = h[4]
	deck = h[5]
	tds = h[6] * 0.01
	speed = h[7]
	radius = h[8]
	shift = h[9]
	detect = h[10] * 1000.0
	var g: Array = record[5]
	caliber = g[0]
	reach = g[1] * 1000.0
	reload = g[2]
	traverse = PI / float(g[3])
	dispersion12 = Vector2(g[4], g[5])
	sigma = g[6]
	secondary_range = g[7] * 1000.0
	mass_kg = g[8]
	for row: Array in SeaRegister.SHELLS[record[6]]:
		shells.append(Shell.new(caliber, g[9], row))
	torpedo = record[7]
	var design: Array = SeaRegister.LAYOUT[family]
	navy = "NZ" if key == "gambia" else str(design[0])
	role = design[1]
	var profile: Array = design[2]
	draft = profile[0]
	freeboard = profile[1]
	bridge = float(profile[2]) * length * 0.01
	for i: int in range(3, profile.size()):
		stacks.append(float(profile[i]) * length * 0.01)
	if id == "strasbourg":
		draft = 9.82
	layout = SeaLayout.ship(key)
	for site: Dictionary in layout.guns:
		var m := Mount.new()
		m.type = int(site.kind) as Battery
		m.mm = site.mm
		m.barrels = site.n
		match m.type:
			Battery.MAIN:
				assert(m.mm == caliber)
				main_count += 1
				m.reload = reload
			Battery.TORPEDO:
				assert(m.mm == torpedo[1] and m.barrels == torpedo[0])
				m.reload = torpedo[5]
			Battery.SECONDARY:
				secondary_count += 1
				_secondary(m,site.model)
		mounts.append(m)
	torpedo_start = main_count + secondary_count
	SeaLayout.equip(self)


func _secondary(m: Mount, weapon: String) -> void:
	for row: Array in SeaRegister.SECONDARIES.get(id,SeaRegister.SECONDARIES.get(family,[])):
		if m.mm != row[0] or m.barrels != row[1] or (row.size() > 6 and not weapon.begins_with(row[6])):
			continue
		m.shell = Shell.new(row[0],22.0,[HE,row[3],800,9.0,row[4],row[5]])
		m.reload = row[2]
		if id == "tirpitz":
			m.reload = 7.5 if m.mm == 150 else 3.4
		elif id == "massachusetts":
			m.reload = 4.0
		elif id in ["roma","littorio"] and m.mm == 152:
			m.reload = 12.0
		return
	push_error("Missing secondary battery for %s · %s" % [id,weapon])


func hull() -> SeaArmor:
	if armor == null:
		armor = SeaArmor.new(self)
	return armor


func barrel_count() -> int:
	var n := 0
	for i: int in main_count:
		n += mounts[i].barrels
	return n


func gun_text() -> String:
	var a := PackedStringArray()
	for i: int in main_count:
		a.append(str(mounts[i].barrels))
	return " · ".join(a)


func category() -> String:
	return SeaRegister.CA if role == SeaRegister.CL else role


func role_text() -> String:
	return "Battlecruiser" if id == "hood" else str(SeaRegister.ROLES[role])


func full_name() -> String:
	var prefix: String = {"US":"USS ", "UK":"HMS ", "AH":"SMS ", "NL":"HNLMS ",
		"PL":"ORP ", "NZ":"HMNZS ", "AU":"HMAS ", "CA":"HMCS "}.get(navy, "")
	return prefix + title


func matches_name(pattern: String) -> bool:
	var ts := TextServerManager.get_primary_interface()
	var names := "%s %s %s" % [id.replace("_"," "),full_name(),family]
	return ts.strip_diacritics(pattern).to_lower() in ts.strip_diacritics(names).to_lower()


func deck_y(z: float) -> float:
	if armor and not armor.outline.is_empty():
		return armor.sheer(z).y
	var bow := maxf(0, -z / length)
	return freeboard + pow(bow * 2.0, 2.8) * freeboard * 0.48


func half_width(z: float) -> float:
	if armor and not armor.outline.is_empty():
		return armor.sheer(z).x
	var station := clampf(z / length, -0.5, 0.5)
	for i: int in range(1, STATIONS.size()):
		if station <= float(STATIONS[i]):
			var t := inverse_lerp(STATIONS[i - 1], STATIONS[i], station)
			var width := lerpf(BREADTH[i - 1], BREADTH[i], t)
			if length / beam > 7.7 and station < 0.0:
				width = pow(width, 1.14)
			if station > 0.45 and (navy == "US" or family in ["King George V", "Richelieu"]):
				width = maxf(width, 0.34)
			return width * beam * 0.5
	return 0.0


func dispersion(metres: float) -> Vector2:
	var base := 0.33 if role == SeaRegister.BB else 0.18
	return dispersion12 * (base + (1.0 - base) * metres / 12000.0)
