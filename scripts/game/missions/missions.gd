class_name Missions
extends RefCounted
## The missions: short operations with objectives, each built around something
## the game does well, played alone or in co-op. Most are set on the
## ordinary generated battlefield (a fixed seed, so the ground is always the
## same) and placed by its features - the river's bridges, the villages, the
## harbour - rather than by coordinates, so it still works if the map changes.
## MissionDirector runs them; this is the content: who is where, what the
## objectives are, and what happens as they're met. The catalogue, what the
## menu says about each, is MissionList.

## The map's features, for placing a mission: the town, the villages, the
## bridges over the river, the harbour, the coast and the river itself.
static func survey(world: World) -> Dictionary:
	var f := {"town": Vector3.ZERO, "villages": [], "bridges": [], "footbridges": [], "quay": [], "harbour": Vector3.INF, "fords": [], "ponds": []}
	for kp: Variant in world.key_points:
		match String(kp.kind):
			"town":
				f.town = kp.pos
			"village":
				f.villages.append(kp.pos)
			"harbour":
				f.harbour = kp.pos
	var w: WaterMap = world.water
	for br: Variant in w.bridges:
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		var d := {"a": a, "b": b, "c": (a + b) * 0.5, "dir": Defs.flat(b - a).normalized(), "len": Defs.flat(b - a).length()}
		if br.size() > 3 and br[3] == "quay":
			f.quay.append(d)
		elif br.size() > 3 and BridgeModels.is_foot(BridgeModels.variant_of(String(br[3]))):
			f.footbridges.append(d)  # (men only: no road, and nothing the armour can use)
		else:
			f.bridges.append(d)
	f.fords = w.fords.duplicate()
	for pd: Variant in w.ponds:
		f.ponds.append(pd.c)
	f["fobs"] = []
	for st in world.structures:
		if st.skind == StructureKind.FOB:
			f.fobs.append(st)
	if OS.has_environment("FL_DEBUG_MISSION"):
		print("SURVEY town=%s" % str(f.town.round()))
		print("SURVEY villages=%s" % str(f.villages.map(func(v: Variant) -> Variant: return v.round())))
		print("SURVEY bridges=%s" % str(f.bridges.map(func(b: Variant) -> Variant: return [b.c.round(), b.dir.snapped(Vector3.ONE * 0.01), roundf(b.len)])))
		print("SURVEY harbour=%s quay=%s" % [str(f.harbour.round()), str(f.quay.map(func(b: Variant) -> Variant: return b.c.round()))])
		if not w.coast.is_empty():
			print("SURVEY coast x: %s" % str([-300, -200, -100, 0, 100, 200, 300].map(func(z: Variant) -> Variant: return roundf(w.coast_x(z)))))
		print("SURVEY fords=%s ponds=%s" % [str(f.fords.map(func(v: Variant) -> Variant: return v.round())), str(f.ponds.map(func(v: Variant) -> Variant: return v.round()))])
	return f


## Lays out the ground of a mission that has a small map of its own
## (MissionList "arena") in place of the generated battlefield.
static func ground(key: String, mg: MapGen) -> void:
	match key:
		"tutorial":
			TutorialMission.ground(mg)
		"holdout", "holdout_endless", "holdout_r", "holdout_r_endless":
			Holdout.ground(mg, int(MissionList.find(key).side))
		"easting":
			EastingMap.ground(mg)
		"mogadishu":
			MogadishuMap.ground(mg)
		"trench_assault", "trench_defend":
			TrenchMap.lay(mg)


## (a client, its ground laid) What a mission's own ground has that the host
## doesn't send: the shell holes of the trench assault, the tracks and burnt
## ground of 73 Easting, the worn streets of Mogadishu.
static func shell(w: World) -> void:
	if String(w.settings.get("mission", "")) == "easting":
		EastingMap.scar(w)
	elif String(w.settings.get("mission", "")) == "mogadishu":
		MogadishuMap.scar(w)
	if String(w.settings.get("mission", "")) in ["trench_assault", "trench_defend"]:
		TrenchMap.dig(w)
		TrenchMap.scar(w)


## The burning oil wells round a mission's battlefield, for OilFires: [where,
## how tall the flame stands (m)].
static func wells(key: String) -> Array:
	return EastingMap.WELLS if key == "easting" else []


## The operations, each a MissionScript of its own.
static var OPS := {
	"bridgehead": BridgeheadMission,
	"beachhead": BeachheadMission,
	"skyhook": SkyhookMission,
	"ambush": AmbushMission,
	"kingpin": KingpinMission,
	"easting": EastingMission,
	"mogadishu": MogadishuMission,
}

var op: MissionScript  # the operation being played (null for the tutorial and the wave defence)
var tutorial: TutorialMission  # the tutorial keeps its own (a file of its own)
var holdout: Holdout  # and so does the wave defence
var trench: TrenchAssault  # and the assault on the trench line
## The mission's own state: its places and units.
var ctx: Dictionary:
	get:
		return op.ctx if op else {}


func setup(d: MissionDirector) -> void:
	# supply at the players' FOBs pays for the support on call, and nothing else
	for fb: Variant in d.feat.fobs:
		if fb.team == d.side:
			fb.supply = 0.0
	match d.key:
		"tutorial":
			tutorial = TutorialMission.new()
			tutorial.setup(d)
		"holdout", "holdout_endless", "holdout_r", "holdout_r_endless":
			holdout = Holdout.new()
			holdout.setup(d)
		"trench_assault", "trench_defend":
			trench = TrenchAssault.new()
			trench.setup(d)
		_ when OPS.has(d.key):
			op = (OPS[d.key] as GDScript).new()
			op.setup(d)
		_:
			d.focus = Vector3.ZERO
			d.add("look", "Look around", "timer", {"secs": 5.0})
			d.start("look", func() -> void: d.win("Survey done."))


## Gives the players' force its orders when nobody is commanding it (tests,
## or everyone has left): roughly what a player would do.
func drive(d: MissionDirector) -> void:
	match d.key:
		"tutorial":
			tutorial.drive(d)
		"holdout", "holdout_endless", "holdout_r", "holdout_r_endless":
			holdout.drive(d)
		"trench_assault", "trench_defend":
			trench.drive(d)
		_:
			if op:
				op._now = d.world.time
				op.drive(d)


## Every tick, whoever commands: a mission that runs itself (the wave defence's
## waves) does it here.
func tick(d: MissionDirector, dt: float) -> void:
	if holdout:
		holdout.tick(d, dt)
	elif op:
		op.tick(d)
	elif trench:
		trench.tick(d, dt)


## A player's word to the mission itself (the wave defence's picks, the trench
## assault's purchases and drops).
func command(d: MissionDirector, peer: int, cmd: Dictionary) -> void:
	if holdout:
		holdout.command(d, peer, cmd)
	elif trench:
		trench.command(d, peer, cmd)


## What else the HUD gets of the mission, beyond its objectives.
func info(d: MissionDirector) -> Dictionary:
	if op:
		return op.info(d)
	if trench:
		return {"trench": trench.info(d)}
	return {"hold": holdout.info(d)} if holdout else {}
