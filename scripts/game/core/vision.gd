class_name Vision
extends RefCounted
## What a side can see: every pair of eyes it has on the battlefield, as a
## height and range. Rules tests terrain occlusion for each contact; FogView
## draws a cached horizon sweep from the same observers.
##
## Men see 56 m (a man up a watchtower further), vehicles what their optics
## give them (Defs "sight"; recon cars and drones far more), a FOB its
## perimeter, a watchtower over the hedges and roofs - further with a lookout
## up it - and aircraft the ground round them as they fly (Projectile.add_eyes).

const DOWNED := 22.0  # a man down still sees what's round him
const VEHICLE := 50.0
const POST := 30.0  # a built position: its sentries
const BASE := 50.0  # a FOB or the HQ: its perimeter
const TOWER := 85.0  # a watchtower: the view over the hedges and roofs
const TOWER_MANNED := 115.0  # with a lookout up it, binoculars
const FPV := 40.0  # an FPV drone's camera on its way in
# a town or village sees its own ground (Structure.zone_r): the townsfolk tell
# whoever holds it who's about


## How far a side's building sees (0: it doesn't - wire, mines, sandbags).
static func structure_sight(st: Structure) -> float:
	match st.skind:
		StructureKind.FOB, StructureKind.DEPOT:
			return BASE
		StructureKind.WATCHTOWER:
			return TOWER_MANNED if st.manned else TOWER
		StructureKind.TOWN:
			return st.zone_r
		StructureKind.MINES, StructureKind.WIRE, StructureKind.TANK_TRAP, StructureKind.SANDBAGS, StructureKind.TRENCH, StructureKind.HESCO, StructureKind.BARRICADE, StructureKind.CONCRETE_WALL, StructureKind.CAMO_NET, StructureKind.AMMO_CACHE:
			return 0.0
	return POST


## Every eye a side has, as (x, y, z, radius). A recon flight's pictures (the
## strip it photographed a moment ago) come in as `marks`: (x, z, radius, until).
## `structures`: the side's own buildings, if the caller keeps a list of them
## (null: every structure on the map is looked through). `night`, if given,
## gets each eye's share of its sight that's left in the dark, in step with the
## eyes (Defs.NIGHT_SIGHT: men and posts, vehicles by their thermal sights;
## drones, aircraft and their photographs see by their sensors).
static func observers(w: World, team: int, marks: Array = [], structures: Variant = null, night: Variant = null) -> PackedVector4Array:
	var out := PackedVector4Array()
	var men: float = Defs.NIGHT_SIGHT[clampi(team, 0, 1)]
	for s in w.soldiers:
		if s.team != team or s.gone:
			continue
		if s.life == Soldier.Life.ALIVE:
			out.append(Vector4(s.position.x, s.position.y + 1.5, s.position.z, s.sight_range()))
		elif s.life == Soldier.Life.DOWNED:
			out.append(Vector4(s.position.x, s.position.y + 1.5, s.position.z, DOWNED))
		else:
			continue
		if night != null:
			night.append(men)
	for v in w.vehicles:
		if v.team == team and not v.gone:
			var share := 1.0 if v.is_air() else Defs.NIGHT_SIGHT_VEHICLE
			if v.piloted:
				for eye in piloted_eyes(v):
					out.append(eye)
					if night != null:
						night.append(share)
				continue
			out.append(Vector4(v.position.x, v.position.y + 2.0, v.position.z, float(v.vdef.get("sight", VEHICLE))))
			if night != null:
				night.append(share)
	for st: Variant in (w.owned_structures if structures == null else structures):
		if st.team != team or st.gone or not st.built:
			continue
		var r := structure_sight(st)
		if r > 0.0:
			var c: Vector3 = st.zone_c if st.skind == StructureKind.TOWN else st.position  # (a town: from the middle of its ground)
			out.append(Vector4(c.x, c.y + (5.5 if st.skind == StructureKind.WATCHTOWER else 2.0), c.z, r))
			if night != null:
				night.append(men)
	for d: Variant in w.drones:
		if d.team == team and not d.gone:
			out.append(Vector4(d.position.x, d.position.y, d.position.z, FPV))
			if night != null:
				night.append(1.0)
	for p in w.projectiles:
		if p.team == team and not p.gone:
			var air := PackedVector3Array()
			p.add_eyes(air)
			for eye in air:
				out.append(Vector4(eye.x, p.position.y, eye.y, eye.z))
				if night != null:
					night.append(1.0)
	for m: Variant in marks:
		out.append(Vector4(m.x, w.terrain.landform.peak + 100.0, m.y, m.z))
		if night != null:
			night.append(1.0)
	return out


## What a vehicle with a player at its controls sees. Left to itself a crew
## watches the ground round it (its `sight`); a player uses what the vehicle
## carries. Head out of the hatch with binoculars the commander sees
## PILOT_ROUND times as far all round, and the gunner's sight sees down the
## gun's line as far as it can lay a round (`piloted_reach`): a narrow field,
## made here of a few overlapping rounds of ground along that line.
const PILOT_ROUND := 3.0
const PILOT_FIELD := 0.26  # the sight's field: how wide the watched ground is for its distance out
const PILOT_REACH_MG := 1.6  # a gun without a cannon's sights: this much past its weapon's range

static func piloted_eyes(v: Vehicle) -> Array[Vector4]:
	var eyes_v: Array[Vector4] = []
	var at := Vector3(v.position.x, v.position.y + 2.0, v.position.z)
	var ring := float(v.vdef.get("sight", VEHICLE)) * PILOT_ROUND
	eyes_v.append(Vector4(at.x, at.y, at.z, ring))
	var reach := piloted_reach(v)
	if reach <= ring:
		return eyes_v
	var dir := Defs.flat(v.pilot_aim_dir())
	if dir.length_squared() < 0.0001:
		return eyes_v
	dir = dir.normalized()
	# each round of ground starts where the last one's far edge was
	var near := ring * 0.8
	while near < reach - 1.0:
		var r := minf((near * PILOT_FIELD + 12.0) / (1.0 - PILOT_FIELD), (reach - near) * 0.5)
		var c := at + dir * (near + r)
		eyes_v.append(Vector4(c.x, at.y, c.z, r))
		near += r * 1.7
	return eyes_v


## How far a piloted vehicle's own sights reach (m): a cannon's or a missile's
## fire control as far as its laser ranges, a machine gun's a way past what
## the gun does, and nothing more than the hatch's view for the unarmed.
static func piloted_reach(v: Vehicle) -> float:
	var d := v.vdef
	if bool(d.get("cannon", false)) or d.has("atgm") or d.has("sam") or d.has("art"):
		return 400.0
	var mg := String(d.get("mg", ""))
	if mg != "":
		return float(Defs.WEAPONS[mg].range) * PILOT_REACH_MG
	return 0.0


## How far a man of this side sees right now: by day his sight, by night the
## dark's share of it (Defs.NIGHT_SIGHT).
static func night_share(w: World, team: int, vehicle := false) -> float:
	if not w.dark:
		return 1.0
	return Defs.NIGHT_SIGHT_VEHICLE if vehicle else float(Defs.NIGHT_SIGHT[clampi(team, 0, 1)])


static func eyes(w: World, team: int, marks: Array = [], structures: Variant = null) -> PackedVector3Array:
	var out := PackedVector3Array()
	for eye in observers(w, team, marks, structures):
		out.append(Vector3(eye.x, eye.z, eye.w))
	return out
