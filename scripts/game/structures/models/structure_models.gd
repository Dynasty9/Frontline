class_name StructureModels
extends RefCounted
## Every structure kind's model builder, by kind. Structure._build_model draws
## the plain parts, hands the rest to build() with a StructureModelJob, and
## then skins, bakes and merges what was built. A builder is a static function
## taking the job, kept with its family of models; a kind with no builder has
## only its parts.

static var BUILDERS := {
	# scenery
	StructureKind.STONE_FORD: SceneryModels.stone_ford,
	StructureKind.LOW_WALL: SceneryModels.low_wall,
	StructureKind.TALL_WALL: SceneryModels.tall_wall,
	StructureKind.RUBBLE: SceneryModels.rubble,
	StructureKind.FLOOR: SceneryModels.floor_slab,
	StructureKind.CRATES: SceneryModels.crates,
	StructureKind.CAR: SceneryModels.car,
	StructureKind.TREE: TreeModels.tree,
	StructureKind.WRECK: WreckModel.build_wreck,
	# buildings and landmarks
	StructureKind.HOUSE_WALL: HouseModel.walls,
	StructureKind.ROOF: HouseModel.roof,
	StructureKind.BLOCK_HOUSE: BuildingCoastTown.build,
	StructureKind.CHURCH: ChurchModel.build,
	StructureKind.CLOCKTOWER: LandmarkModels.clocktower,
	StructureKind.WATER_TOWER: LandmarkModels.water_tower,
	StructureKind.ROOF_LADDER: LandmarkModels.roof_ladder,
	StructureKind.RADAR: LandmarkModels.radar,
	StructureKind.BRIDGE: BridgeModels.build_bridge,
	StructureKind.DOCK: DockModel.dock,
	# a side's bases
	StructureKind.FOB: BaseModels.fob,
	StructureKind.TOWN: BaseModels.town,
	StructureKind.BARRACKS: BaseModels.barracks,
	StructureKind.FACTORY: BaseModels.factory,
	StructureKind.MEDIC_TENT: BaseModels.medic_tent,
	StructureKind.RESEARCH: BaseModels.research,
	StructureKind.DEPOT: BaseModels.depot,
	StructureKind.HELIPAD: BaseModels.helipad,
	# field works
	StructureKind.SANDBAGS: WorksModels.sandbags,
	StructureKind.CONCRETE_WALL: WorksModels.works,
	StructureKind.HESCO: WorksModels.works,
	StructureKind.BARRICADE: WorksModels.works,
	StructureKind.AMMO_CACHE: WorksModels.works,
	StructureKind.CAMO_NET: WorksModels.works,
	StructureKind.WIRE: WorksModels.works,
	StructureKind.MINES: WorksModels.works,
	StructureKind.TANK_TRAP: WorksModels.works,
	StructureKind.TRENCH: WorksModels.trench,
	StructureKind.MG_NEST: WorksModels.mg_nest,
	StructureKind.HMG_NEST: WorksModels.mg_nest,
	StructureKind.MORTAR_PIT: WorksModels.mortar_pit,
	StructureKind.AT_POST: WorksModels.at_post,
	StructureKind.BUNKER: WorksModels.bunker,
	StructureKind.WATCHTOWER: WorksModels.watchtower,
	StructureKind.TUNNEL: WorksModels.tunnel,
}


## Builds the job's structure's own model, if its kind has a builder.
static func build(job: StructureModelJob) -> void:
	var builder: Variant = BUILDERS.get(job.st.skind)
	if builder != null:
		(builder as Callable).call(job)
