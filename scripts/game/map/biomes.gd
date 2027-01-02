class_name Biomes
extends RefCounted
## The kind of country a battle is fought over. Every battlefield is a river
## valley with a town in it, but the land round the town can be one of four:
##
## - VALLEY: farmland under the mountains, as every battle was before. Hedged
##   pastures, woods on the slopes, crags above.
## - MARSH: a wide fen, flat as a table. Meres and reed beds, sodden peat that
##   swallows a truck to its axles and slows a tank to a crawl, and the village
##   and its roads up on the only firm ground. Men hide in the reeds.
## - STEPPE: open grassland rolling away to the sky, dry and golden, with
##   trees only down in the gullies. You see a tank coming for a mile, and it
##   sees you.
## - FOREST: dark pine woods with the fields cut out of them, and the town in
##   its clearing. Sight lines of a few dozen metres, cover everywhere, and the
##   armour kept to the rides and the roads.
## - DESERT: sand and stony hills under a hard sky, a dry wadi where the river
##   would be and an oasis or two. Nothing grows tall enough to hide in: the
##   ground itself, its folds and its rocks, is all the cover there is.
##
## The kind is a battle setting ("biome"), like the time of day; missions and
## the test scenarios are fought on the ground they were written for (VALLEY,
## unless the mission names another: MissionList "biome").
## Each peer reads it from the settings and the seed, so the ground's colours
## and plants, which every player's game draws for itself, agree with the
## shapes the host laid out and sent.

const VALLEY := "valley"
const MARSH := "marsh"
const STEPPE := "steppe"
const FOREST := "forest"
const DESERT := "desert"
const RANDOM := "random"
const ALL: Array[String] = [VALLEY, MARSH, STEPPE, FOREST, DESERT]
## The menus' choices, in their order.
const ORDER: Array[String] = [VALLEY, MARSH, STEPPE, FOREST, DESERT, RANDOM]

## The menu's names and what each one is like.
const NAMES := {VALLEY: "Mountain valley", MARSH: "Marshland", STEPPE: "Steppe", FOREST: "Pine forest", DESERT: "Desert", RANDOM: "Random"}
const BLURBS := {
	VALLEY: "Hedged farmland under the mountains, woods on the slopes.",
	MARSH: "Flat fen of meres and reed beds. Vehicles bog down off the causeways; men hide in the reeds.",
	STEPPE: "Open golden grassland. Long sight lines, little cover, tank country.",
	FOREST: "Dense pine woods round a clearing. Short sight lines, cover everywhere, armour kept to the roads.",
	DESERT: "Sand and stony hills round an oasis town. No grass to hide in: the folds of the ground are the only cover.",
	RANDOM: "A different country each battle.",
}
## The loading screen's AREA line.
const AREA := {VALLEY: "Mountain valleys, rivers and towns", MARSH: "Marshland, meres and reed beds", STEPPE: "Open steppe, gullies and villages",
	FOREST: "Pine forest, rides and clearings", DESERT: "Desert, wadis and an oasis town"}

## How high the hills stand, against the valley's.
const RELIEF := {VALLEY: 1.0, MARSH: 0.0, STEPPE: 0.16, FOREST: 0.42, DESERT: 0.4}
## How much the low ground rolls, against the valley's few metres of swell.
const ROLL := {VALLEY: 1.0, MARSH: 0.3, STEPPE: 2.4, FOREST: 1.3, DESERT: 2.0}
## The countries with no mountains round them: lowland hills on the horizon,
## so far and so high (against a level field's).
const LOWLAND := {MARSH: 0.45, STEPPE: 0.7, FOREST: 1.15, DESERT: 1.25}
## How much of the country beyond the map is wooded, against the valley's.
const DISTANT_WOODS := {VALLEY: 1.0, MARSH: 0.45, STEPPE: 0.12, FOREST: 1.8, DESERT: 0.0}
## How many woods, hedgerows and fields there are, against the valley's.
const WOODS := {VALLEY: 1.0, MARSH: 0.3, STEPPE: 0.12, FOREST: 1.0, DESERT: 0.0}
const HEDGES := {VALLEY: 1.0, MARSH: 0.12, STEPPE: 0.25, FOREST: 0.5, DESERT: 0.0}
const FIELDS := {VALLEY: 1.0, MARSH: 0.25, STEPPE: 1.5, FOREST: 0.55, DESERT: 0.25}
## How dry the turf is: how far the ground shader's moisture is pushed (+ wetter,
## - drier), and the grass's own colours (blade base, middle, tip, cured).
## (The marsh is drier than its name: its wet is in the bogs and meres, and the
## firm ground between is tussocky fen meadow gone tawny, not lush pasture.)
const MOISTURE := {VALLEY: 0.0, MARSH: -0.12, STEPPE: -0.4, FOREST: 0.08, DESERT: -1.0}
const GRASS := {
	VALLEY: [Color(0.14, 0.19, 0.07), Color(0.24, 0.32, 0.14), Color(0.38, 0.45, 0.23), Color(0.55, 0.49, 0.3)],
	MARSH: [Color(0.13, 0.13, 0.06), Color(0.3, 0.27, 0.13), Color(0.5, 0.43, 0.24), Color(0.62, 0.5, 0.3)],
	STEPPE: [Color(0.19, 0.19, 0.1), Color(0.38, 0.36, 0.2), Color(0.5, 0.45, 0.28), Color(0.57, 0.5, 0.33)],
	FOREST: [Color(0.11, 0.16, 0.06), Color(0.2, 0.27, 0.11), Color(0.32, 0.37, 0.19), Color(0.5, 0.45, 0.28)],
	DESERT: [Color(0.24, 0.21, 0.12), Color(0.44, 0.39, 0.23), Color(0.62, 0.55, 0.36), Color(0.7, 0.62, 0.42)],
}
## How much more of the meadow is cured to straw (0 none, 1 all of it).
const STRAW := {VALLEY: 0.0, MARSH: 0.55, STEPPE: 0.6, FOREST: 0.3, DESERT: 1.0}
## How much of the ground is sand rather than turf (the ground shader).
const SAND := {DESERT: 1.0}
## How much grass grows at all, against the valley's: the desert's few dry tufts.
const GRASS_AMOUNT := {DESERT: 0.06}
## How thick the grass stands on its driest ground (0..1, the valley 0.55): the
## steppe's and the fen's own grasses don't need the damp a pasture does.
const GRASS_DRY := {MARSH: 0.75, STEPPE: 1.0}
## How tall the grass grows against the valley's pasture.
const GRASS_TALL := {VALLEY: 1.0, MARSH: 1.15, STEPPE: 1.35, FOREST: 0.9, DESERT: 0.7}
## Of the pine forest's trees, the share planted as tall forest spruces (of the rest, a
## third come out pines anyway, as everywhere).
const FOREST_PINES := 0.92
## Where no mud lies about the country (the biome map's wet patches dry out).
const DRY := {STEPPE: true, DESERT: true}
## How many shrubs dot the open grass against the valley's.
const SHRUBS := {MARSH: 0.5, STEPPE: 0.06, FOREST: 0.5, DESERT: 0.05}


## The country a battle with these settings is fought over: its "biome" setting,
## or one drawn from the seed for "random" (the same on every peer). Missions
## and scenarios keep the ground they were written for.
static func of(settings: Dictionary) -> String:
	var mission := String(settings.get("mission", ""))
	if mission != "":
		return String(MissionList.find(mission).get("biome", VALLEY))
	# (a premade battlefield is the country its maker drew)
	if String(settings.get("scenario", "")) != "" or String(settings.get("map", "")) != "":
		return VALLEY
	var want := String(settings.get("biome", VALLEY))
	if want == RANDOM:
		var s := int(settings.get("seed", 1))
		return ALL[posmod(s * 7 + 3, ALL.size())]
	return want if want in ALL else VALLEY


static func relief(biome: String) -> float:
	return float(RELIEF.get(biome, 1.0))


static func roll(biome: String) -> float:
	return float(ROLL.get(biome, 1.0))


## How many of something the valley would have `n` of, in this country.
static func scaled(table: Dictionary, biome: String, n: int) -> int:
	return n if biome == VALLEY else roundi(n * float(table.get(biome, 1.0)))


static func dry(biome: String) -> bool:
	return DRY.has(biome)


static func horizon(biome: String) -> float:
	return float(LOWLAND.get(biome, 1.0))


static func distant_woods(settings: Dictionary) -> float:
	return float(DISTANT_WOODS.get(of(settings), 1.0))
