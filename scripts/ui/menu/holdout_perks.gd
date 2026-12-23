class_name HoldoutPerks
extends RefCounted
## Holdout's progression, kept on this computer between runs: for each side,
## the command points its runs have earned, the perks bought with them and
## the furthest it has held. A run pays points for every wave held, every
## named enemy destroyed and a win, more the harder the level it was played
## at; they're spent here, in the menu, on three branches of four perks a
## side, each perk needing the one before it in its branch. A reset hands
## every point back, to spend another way.
##
## Also the difficulty levels, and which side and level the player last
## chose. The host's perks and level go into the battle's settings
## ("holdout_level", "holdout_perks"), where Holdout reads them; nothing here
## names a game class, so the menu can use it before the game is compiled.

static var path := "user://holdout.cfg"  # (a test points it elsewhere)

## The levels: how many more points a wave is bought with, the supply to
## start with, how much a wave held pays, how much tougher the named enemies
## are, and how many command points a run earns (times).
const LEVELS := [
	{"name": "Recruit", "text": "Smaller waves, more supply. For learning the lanes.", "pts": 0.7, "supply": 900.0, "pay": 1.2, "boss": 0.8, "perk": 0.6},
	{"name": "Regular", "text": "The waves as they were meant to come.", "pts": 1.0, "supply": 700.0, "pay": 1.0, "boss": 1.0, "perk": 1.0},
	{"name": "Veteran", "text": "Bigger waves, tougher leaders, thinner pay.", "pts": 1.3, "supply": 600.0, "pay": 0.9, "boss": 1.25, "perk": 1.4},
	{"name": "Elite", "text": "Half again the enemy, and every supply crate counts.", "pts": 1.65, "supply": 500.0, "pay": 0.8, "boss": 1.5, "perk": 1.8},
	{"name": "Nightmare", "text": "Twice the enemy. Nobody holds twelve.", "pts": 2.1, "supply": 450.0, "pay": 0.7, "boss": 1.8, "perk": 2.4},
]
const DEFAULT_LEVEL := 1

## The three branches, each side's names for them.
const BRANCHES := [
	[["log", "Logistics"], ["fort", "Fortification"], ["cmd", "Command"]],
	[["log", "Smuggling Routes"], ["fort", "Earthworks"], ["cmd", "Cell Leaders"]],
]

## The perks: branch, place in it (0 first), cost, and each side's name and
## what it does for that side.
const PERKS := [
	{"id": "supply", "branch": "log", "tier": 0, "cost": 10, "title": ["Forward Stocks", "Hidden Caches"],
		"text": ["+150 supply at the start of a run.", "+150 supply at the start of a run."]},
	{"id": "convoys", "branch": "log", "tier": 1, "cost": 20, "title": ["Priority Convoys", "Border Trade"],
		"text": ["+20% supply for every wave held.", "+20% supply for every wave held."]},
	{"id": "heavy_drops", "branch": "log", "tier": 2, "cost": 30, "title": ["Heavy Drops", "Fat Caches"],
		"text": ["Supply drops bring half as much again, and every enemy taken down pays 1 more.", "Supply drops bring half as much again, and every enemy taken down pays 1 more."]},
	{"id": "motor", "branch": "log", "tier": 3, "cost": 40, "title": ["Motor Pool", "Chop Shop"],
		"text": ["Start with a Factory by the HQ, cleared for Humvees and IFVs.", "Start with a Factory by the HQ, cleared for technicals and BTRs."]},
	{"id": "wire", "branch": "fort", "tier": 0, "cost": 10, "title": ["Wire and Mines", "Wire and Mines"],
		"text": ["Every outpost starts behind barbed wire, with a minefield out on its lane.", "Every outpost starts behind barbed wire, with a minefield out on its lane."]},
	{"id": "heavy_guns", "branch": "fort", "tier": 1, "cost": 20, "title": [".50 Cal Nests", "DShK Nests"],
		"text": ["Every outpost gets a crewed heavy machine-gun nest beside its GPMG.", "Every outpost gets a crewed heavy machine-gun nest beside its PKM."]},
	{"id": "hardened", "branch": "fort", "tier": 2, "cost": 30, "title": ["Hardened Bases", "Deep Bunkers"],
		"text": ["The HQ and the outposts take half as much again before they're wrecked.", "The HQ and the outposts take half as much again before they're wrecked."]},
	{"id": "hospital", "branch": "fort", "tier": 3, "cost": 40, "title": ["Field Hospital", "Village Doctors"],
		"text": ["Men heal twice as fast at the HQ and the outposts.", "Men heal twice as fast at the HQ and the outposts."]},
	{"id": "extra", "branch": "cmd", "tier": 0, "cost": 10, "title": ["Extra Squad", "Extra Cell"],
		"text": ["One more rifle squad at the start.", "One more fighter cell at the start."]},
	{"id": "four", "branch": "cmd", "tier": 1, "cost": 20, "title": ["Wider Choice", "Wider Choice"],
		"text": ["Four offers between waves instead of three.", "Four offers between waves instead of three."]},
	{"id": "redraw", "branch": "cmd", "tier": 2, "cost": 30, "title": ["Staff Work", "Old Contacts"],
		"text": ["Once a break, turn the offers down and draw new ones.", "Once a break, turn the offers down and draw new ones."]},
	{"id": "fire_plan", "branch": "cmd", "tier": 3, "cost": 40, "title": ["Fire Plan", "Rocket Battery"],
		"text": ["155 mm artillery on call from the first wave.", "A rocket barrage on call from the first wave."]},
]

## The points a run earns: for each wave held, each named enemy destroyed,
## and for winning.
const PER_WAVE := 5
const PER_BOSS := 10
const FOR_WIN := 25


static func _load() -> ConfigFile:
	var c := ConfigFile.new()
	c.load(path)  # (none yet: empty)
	return c


static func _save(c: ConfigFile) -> void:
	c.save(path)


static func _sec(team: int) -> String:
	return "side_%d" % clampi(team, 0, 1)


static func perk(id: String) -> Dictionary:
	for p: Dictionary in PERKS:
		if String(p.id) == id:
			return p
	return {}


static func title(id: String, team: int) -> String:
	var p := perk(id)
	return String((p.title as Array)[clampi(team, 0, 1)]) if not p.is_empty() else id


static func text(id: String, team: int) -> String:
	var p := perk(id)
	return String((p.text as Array)[clampi(team, 0, 1)]) if not p.is_empty() else ""


static func points(team: int) -> int:
	return int(_load().get_value(_sec(team), "points", 0))


static func owned(team: int) -> Array:
	var got: Variant = _load().get_value(_sec(team), "owned", [])
	return (got as Array).duplicate() if got is Array else []


## The furthest a side has held: [waves held, on what level], for the normal
## run and the endless one.
static func best(team: int, endless: bool) -> Array:
	var got: Variant = _load().get_value(_sec(team), "best_endless" if endless else "best", [0, 0])
	return got if got is Array and (got as Array).size() == 2 else [0, 0]


## Why a perk can't be bought now ("" if it can).
static func cannot(team: int, id: String) -> String:
	var p := perk(id)
	if p.is_empty():
		return "No such perk."
	var have := owned(team)
	if id in have:
		return "Owned."
	var tier := int(p.tier)
	if tier > 0:
		for q: Dictionary in PERKS:
			if String(q.branch) == String(p.branch) and int(q.tier) == tier - 1 and not String(q.id) in have:
				return "Needs %s first." % title(String(q.id), team)
	if points(team) < int(p.cost):
		return "Needs %d points." % int(p.cost)
	return ""


static func buy(team: int, id: String) -> bool:
	if cannot(team, id) != "":
		return false
	var c := _load()
	var have := owned(team)
	have.append(id)
	c.set_value(_sec(team), "owned", have)
	c.set_value(_sec(team), "points", points(team) - int(perk(id).cost))
	_save(c)
	return true


## Every perk handed back for its points.
static func reset(team: int) -> void:
	var back := 0
	for id: String in owned(team):
		back += int(perk(id).get("cost", 0))
	var c := _load()
	c.set_value(_sec(team), "owned", [])
	c.set_value(_sec(team), "points", points(team) + back)
	_save(c)


## What a run earned: points for the waves held, the named enemies destroyed
## and a win, times the level's.
static func earned(held: int, bosses: int, won: bool, at_level: int) -> int:
	var lv: Dictionary = LEVELS[clampi(at_level, 0, LEVELS.size() - 1)]
	return roundi((PER_WAVE * held + PER_BOSS * bosses + (FOR_WIN if won else 0)) * float(lv.perk))


## A run over: its points banked, and the best kept. Returns whether it was
## a new best.
static func bank(team: int, pts: int, held: int, at_level: int, endless: bool) -> bool:
	var c := _load()
	c.set_value(_sec(team), "points", points(team) + pts)
	var b := best(team, endless)
	var better := held > int(b[0]) or (held == int(b[0]) and at_level > int(b[1]))
	if better:
		c.set_value(_sec(team), "best_endless" if endless else "best", [held, at_level])
	_save(c)
	return better and held > 0


static func level() -> int:
	return clampi(int(_load().get_value("choice", "level", DEFAULT_LEVEL)), 0, LEVELS.size() - 1)


static func set_level(l: int) -> void:
	var c := _load()
	c.set_value("choice", "level", clampi(l, 0, LEVELS.size() - 1))
	_save(c)


## The side last chosen to play it as (0 the Coalition, 1 the Rebels).
static func side() -> int:
	return clampi(int(_load().get_value("choice", "side", 0)), 0, 1)


static func set_side(s: int) -> void:
	var c := _load()
	c.set_value("choice", "side", clampi(s, 0, 1))
	_save(c)


## Whether a mission is one of the Holdout runs (either side, either length).
static func is_holdout(key: String) -> bool:
	return key in ["holdout", "holdout_endless", "holdout_r", "holdout_r_endless"]


## The run to start: the one the menu lists (`key`), played as `s`.
static func key_for(key: String, s: int) -> String:
	var endless := key.ends_with("endless")
	if s == 1:
		return "holdout_r_endless" if endless else "holdout_r"
	return "holdout_endless" if endless else "holdout"


## What the battle is started with besides the mission: the level and the
## perks of the side it's played as.
static func settings(s: int) -> Dictionary:
	return {"holdout_level": level(), "holdout_perks": owned(s)}
