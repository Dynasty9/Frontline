extends Node
## Global constants and data tables shared by the server and every client.

const ARMY := 0
const REBELS := 1
const TEAM_NAMES := ["Coalition", "Rebels"]
const TEAM_COLORS := [Color(0.35, 0.62, 1.0), Color(1.0, 0.36, 0.28)]
var MAP_HALF := 512.0
const GRID_N := 256

# physics layers (bit values)
const L_COVER := 2
const L_VEHICLE := 4

const CAP_PER_FOB := 20
const BASE_CAP := 6
const FOB_RADIUS := 16.0
## Damage a wrecked FOB takes, after it's wrecked, before it's razed to the
## ground and gone for good (half a dozen tank shells; a long while for rifles).
const FOB_RAZE_HP := 1000.0
## A headquarters' yard: enemy men within this of it, with none of its own
## side's, take it (Structure._hq_tick), at HQ_PACE of a FOB's pace - half a
## minute for a full squad, a minute for a pair - and that wins the battle.
const HQ_RADIUS := 22.0
const HQ_PACE := 0.2
const BUILD_RADIUS := 70.0
## Field defences: what engineers dig, fill or string out with what they carry,
## so they go up anywhere, not only round a FOB (still paid for out of the
## side's supply). Bunkers, nests, walls and the rest need a FOB's stores.
const FIELD_DEFENCES := ["trench", "sandbags", "wire", "barricade", "tank_trap", "mines", "camo_net"]
const FOB_EXPAND_RADIUS := 130.0
const FOB_MIN_SPACING := 45.0
const SUPPLY_PER_TRUCK := [115, 130]  # a lorry load from HQ: the Rebels' Zamak carries a little more than the HEMTT (both sides can also fly supply in: the Coalition's supply helicopters, the Rebels' Taru)
const START_SUPPLY := 500
const HQ_TRUCK_EVERY := 60.0  # s: HQ sends each FOB a lorry this often, however near it stands (a long road can only make it later)
## Comeback pressure. HQ_PRIORITY: how much bigger HQ's loads are for each
## town or village a side is behind the enemy by (up to HQ_PRIORITY_MAX of
## them). CAPTURE_KEEP: the share of a dump the taker gets (the rest burnt by
## the holders as it falls). RESERVE_ODDS: outnumbered this many to one, HQ
## sends reserves (see Rules._reserves).
const HQ_PRIORITY := 0.25
const HQ_PRIORITY_MAX := 3
const CAPTURE_KEEP := 0.5
const RESERVE_ODDS := 3
## How good the AI commander is (the lobby's "ai_difficulty"). "skill" places
## it between a green recruit (0) and a veteran (2): how quickly it reacts,
## how often and how hard it attacks, whether it flanks, lays ambushes, calls
## in fire and scouts, and whether it pulls battered squads out (see
## CommanderAI._apply_skill). "supply" scales the loads its own side's lorries
## deliver, at the extremes only, and only for a side no player commands: the
## menu says so. Adaptive starts as a regular and eases off or presses harder
## as the battle goes (CommanderAI._adapt).
const AI_LEVEL_KEYS := ["recruit", "regular", "veteran", "adaptive"]
const AI_LEVELS := {
	"recruit": {"name": "Recruit", "skill": 0.0, "supply": 0.85,
		"blurb": "Slow to react, attacks piecemeal and head-on, no ambushes or fire support. Its lorries carry 15% less."},
	"regular": {"name": "Regular", "skill": 1.0, "supply": 1.0,
		"blurb": "A sound commander: flanks, ambushes, calls in fire and pulls out battered squads."},
	"veteran": {"name": "Veteran", "skill": 2.0, "supply": 1.15,
		"blurb": "Quick, concentrated and patient: bigger attacks, more fire, more scouting. Its lorries carry 15% more."},
	"adaptive": {"name": "Adaptive", "skill": 1.0, "supply": 1.0,
		"blurb": "Starts as a regular, eases off when you're losing badly and presses harder when you're cruising."},
}


## A difficulty key as the lobby gives it, or "regular" for anything else.
func ai_level(key: Variant) -> String:
	var k := String(key) if key is String else "regular"
	return k if AI_LEVELS.has(k) else "regular"


## The difficulty of a side's AI commander in a battle's settings: the lobby's
## "ai_difficulty", unless "ai_difficulty_teams" ([side 0's, side 1's], from
## --ai-difficulty=0:recruit,1:veteran) gives that side one of its own.
func ai_level_of(settings: Dictionary, team: int) -> String:
	var per: Variant = settings.get("ai_difficulty_teams", [])
	if per is Array and team >= 0 and team < (per as Array).size() and String(per[team]) != "":
		return ai_level(per[team])
	return ai_level(settings.get("ai_difficulty", "regular"))

## Towns and villages (index: 0 a village, 1 the town). Whoever holds one
## draws on it - food, fuel, lorries, labour - and trucks it to their nearest
## FOB: supply a minute with every house standing (a town shelled to ruins is
## worth about a third of that), the most its dump holds, the load a truck
## waits for, the ground you must hold to take it, and how quickly a squad
## takes it (a village in about half a minute, the town in nearer a minute).
const TOWN_YIELD := [24.0, 60.0]
const TOWN_STOCK := [180, 420]
const TOWN_LOAD := [60, 120]
const TOWN_RADIUS := [30.0, 42.0]
const TOWN_PACE := [1.0, 0.6]
const TOWN_KINDS := ["Village", "Town"]
const TOWN_NAMES := [
	["Brask", "Ostel", "Kirnov", "Lesna", "Dunholt", "Pelka", "Vrany", "Tolsk", "Hadley Cross", "Sovka", "Garin", "Ruvel",
	"Ilmen", "Zarech", "Kopane", "Belvar", "Strelna", "Morva", "Ashby", "Tervo", "Lusk", "Okrin", "Vesna", "Marrow End"],
	["Velgrad", "Sarovo", "Kastelin", "Merith", "Dravik", "Halmen", "Port Ilan", "Ostrevo"],
]

const FOB_NAMES := [
	["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India", "Juliet", "Kilo", "Lima"],
	["Viper", "Cobra", "Jackal", "Falcon", "Wolf", "Hyena", "Scorpion", "Raven", "Mamba", "Lynx", "Kestrel", "Adder"],
]

const NAMES := [
	["Miller", "Garcia", "Novak", "Reyes", "Hughes", "Brooks", "Turner", "Price", "Walsh", "Hayes", "Ortiz", "Fischer",
	"Larsen", "Duval", "Okafor", "Silva", "Park", "Murphy", "Cohen", "Patel", "Becker", "Rossi", "Dubois", "Nakamura",
	"Kowalski", "Byrne", "Lindqvist", "Moreau", "Haddad", "Santos", "Kim", "Wright", "Foster", "Grant", "Doyle", "Vance"],
	["Karim", "Yusuf", "Tariq", "Omar", "Dmitri", "Bogdan", "Rami", "Sami", "Farid", "Hakim", "Nikolai", "Zoran",
	"Jamal", "Idris", "Malik", "Anton", "Viktor", "Emir", "Rustam", "Kadir", "Ilya", "Goran", "Nabil", "Aziz",
	"Faisal", "Lev", "Marek", "Hamza", "Bilal", "Ruslan", "Selim", "Taras", "Yaro", "Zaid", "Oleg", "Darius"],
]

var WEAPONS := {
	"rifle": {"name": "Rifle", "dmg": 30.0, "range": 60.0, "interval": 0.12, "burst": Vector2i(2, 4), "acc": 0.6, "mag": 30, "ammo": 210, "reload": 2.2, "supp": 11.0, "cart": "5.56", "snd": "rifle"},
	"ak": {"name": "AK", "dmg": 32.0, "range": 55.0, "interval": 0.11, "burst": Vector2i(2, 5), "acc": 0.535, "mag": 30, "ammo": 210, "reload": 2.4, "supp": 12.0, "cart": "7.62x39", "snd": "rifle"},
	# a pump shotgun, only in a player's own hands (Loadout): `dmg` is the whole charge's, shared among its pellets, `spread` how wide they
	# go (rad), and it's loaded a shell at a time (`shells`, ShellLoad)
	"shotgun": {"name": "Shotgun", "dmg": 162.0, "pellets": 9, "spread": 0.03, "range": 40.0, "interval": 0.82, "burst": Vector2i(1, 1), "acc": 0.6, "mag": 8, "ammo": 48, "reload": 0.56, "shells": true, "supp": 14.0, "cart": "12 gauge", "snd": "shotgun"},
	# the marksmen's rifles, only in a player's own hands (Loadout): a heavy round for each pull of the trigger (`semi`)
	"m110": {"name": "M110", "dmg": 58.0, "range": 110.0, "interval": 0.17, "burst": Vector2i(1, 2), "acc": 0.8, "mag": 20, "ammo": 120, "reload": 2.5, "semi": true, "supp": 18.0, "cart": "7.62x51", "snd": "sniper"},
	"svd": {"name": "SVD", "dmg": 66.0, "range": 110.0, "interval": 0.2, "burst": Vector2i(1, 2), "acc": 0.78, "mag": 10, "ammo": 90, "reload": 2.7, "semi": true, "supp": 20.0, "cart": "7.62x54R", "snd": "sniper"},
	# the pistol on a player's own hip (Sidearm): one round for each pull of the trigger (`semi`)
	"sidearm": {"name": "9 mm pistol", "dmg": 25.0, "range": 35.0, "interval": 0.12, "burst": Vector2i(1, 1), "acc": 0.45, "mag": 15, "ammo": 75, "reload": 1.75, "semi": true, "supp": 5.0, "cart": "9x19 pistol", "snd": "pistol"},
	"smg": {"name": "SMG", "dmg": 21.0, "range": 38.0, "interval": 0.08, "burst": Vector2i(3, 6), "acc": 0.55, "mag": 30, "ammo": 180, "reload": 2.0, "supp": 8.0, "cart": "9mm", "snd": "smg"},
	"lmg": {"name": "LMG", "dmg": 26.0, "range": 72.0, "interval": 0.075, "burst": Vector2i(6, 12), "acc": 0.42, "mag": 100, "ammo": 500, "reload": 4.5, "supp": 22.0, "cart": "5.56", "snd": "mg"},
	# a section's general-purpose machine gun on its tripod (M240B / PKM): it fires only once it's set up (deploy, s), sends long
	# bursts through a beaten zone, and its rounds crack past wider than a rifle's (supp_r, m either side of the line)
	"gpmg": {"name": "GPMG", "dmg": 30.0, "range": 88.0, "interval": 0.075, "burst": Vector2i(9, 18), "acc": 0.44, "mag": 100, "ammo": 900, "reload": 5.0, "supp": 38.0, "supp_r": 5.0, "deploy": 2.5, "cart": "7.62", "snd": "mg"},
	# a sniper's rifle (M2010 .300 Win Mag / SVD): one aimed round (aim, s, on a new mark) that kills; heard but hard to place
	# (reveal: how near an enemy must be to place him by the shot)
	"sniper_rifle": {"name": "Sniper Rifle", "dmg": 120.0, "range": 150.0, "interval": 1.9, "burst": Vector2i(1, 1), "acc": 0.9, "mag": 5, "ammo": 60, "reload": 3.6, "supp": 24.0, "aim": 1.6, "reveal": 28.0, "cart": ".300", "snd": "sniper"},
	"pistol": {"name": "Pistol", "dmg": 16.0, "range": 25.0, "interval": 0.45, "burst": Vector2i(1, 2), "acc": 0.35, "mag": 12, "ammo": 9999, "reload": 1.6, "supp": 4.0, "cart": "pistol", "snd": "pistol"},
	"hmg": {"name": "HMG", "dmg": 38.0, "range": 82.0, "interval": 0.09, "burst": Vector2i(6, 14), "acc": 0.45, "mag": 150, "ammo": 99999, "reload": 4.0, "supp": 30.0, "cart": "12.7", "snd": "mg"},
	"mmg": {"name": "GPMG", "dmg": 30.0, "range": 80.0, "interval": 0.08, "burst": Vector2i(6, 12), "acc": 0.45, "mag": 200, "ammo": 99999, "reload": 3.5, "supp": 26.0, "cart": "7.62", "snd": "mg"},
	"m2": {"name": ".50 cal", "dmg": 55.0, "range": 100.0, "interval": 0.12, "burst": Vector2i(4, 9), "acc": 0.5, "mag": 100, "ammo": 99999, "reload": 4.0, "supp": 38.0, "cart": "12.7", "snd": "hmg", "ap": true},
	"chaingun": {"name": "30 mm chain gun", "dmg": 30.0, "range": 115.0, "interval": 0.16, "burst": Vector2i(5, 9), "acc": 0.55, "mag": 300, "ammo": 99999, "reload": 4.0, "supp": 45.0, "snd": "hmg", "look": "ac", "ap": true, "he": 2.2},
	"zu23": {"name": "Twin 23 mm", "dmg": 15.0, "range": 110.0, "interval": 0.08, "burst": Vector2i(8, 14), "acc": 0.5, "mag": 200, "ammo": 99999, "reload": 4.0, "supp": 40.0, "snd": "hmg", "look": "ac", "ap": true, "he": 1.2, "aa": true},
	"bushmaster": {"name": "25 mm Bushmaster", "dmg": 32.0, "range": 115.0, "interval": 0.28, "burst": Vector2i(3, 6), "acc": 0.6, "mag": 300, "ammo": 99999, "reload": 4.0, "supp": 42.0, "snd": "hmg", "look": "ac", "ap": true, "he": 1.9, "airburst": true},
	"kpvt": {"name": "14.5 mm KPVT", "dmg": 62.0, "range": 105.0, "interval": 0.14, "burst": Vector2i(4, 8), "acc": 0.5, "mag": 100, "ammo": 99999, "reload": 4.0, "supp": 40.0, "cart": "14.5", "snd": "hmg", "ap": true},
	"coax": {"name": "Coax MG", "dmg": 26.0, "range": 70.0, "interval": 0.08, "burst": Vector2i(5, 10), "acc": 0.45, "mag": 200, "ammo": 99999, "reload": 3.0, "supp": 22.0, "cart": "7.62", "snd": "mg"},
	"gmg": {"name": "40 mm GMG", "dmg": 20.0, "range": 95.0, "interval": 0.17, "burst": Vector2i(3, 6), "acc": 0.42, "mag": 96, "ammo": 99999, "reload": 4.0, "supp": 34.0, "snd": "gmg", "he": 1.7},
	"ac20": {"name": "20 mm autocannon", "dmg": 24.0, "range": 105.0, "interval": 0.12, "burst": Vector2i(3, 6), "acc": 0.55, "mag": 160, "ammo": 99999, "reload": 4.0, "supp": 34.0, "snd": "ac", "ap": true, "he": 1.2},
	"ac30": {"name": "30 mm CTWS", "dmg": 30.0, "range": 115.0, "interval": 0.22, "burst": Vector2i(3, 5), "acc": 0.58, "mag": 140, "ammo": 99999, "reload": 4.0, "supp": 42.0, "snd": "ac", "ap": true, "he": 2.0},
	"ac40": {"name": "40 mm cannon", "dmg": 38.0, "range": 120.0, "interval": 0.3, "burst": Vector2i(2, 4), "acc": 0.6, "mag": 100, "ammo": 99999, "reload": 4.0, "supp": 46.0, "snd": "ac", "ap": true, "he": 2.4},
	"twin35": {"name": "Twin 35 mm", "dmg": 20.0, "range": 130.0, "interval": 0.06, "burst": Vector2i(8, 14), "acc": 0.5, "mag": 300, "ammo": 99999, "reload": 4.0, "supp": 40.0, "snd": "ac", "ap": true, "he": 1.2, "aa": true},
	"minigun": {"name": "Minigun", "dmg": 19.0, "range": 85.0, "interval": 0.035, "burst": Vector2i(14, 26), "acc": 0.3, "mag": 2000, "ammo": 99999, "reload": 3.0, "supp": 30.0, "cart": "7.62", "snd": "minigun"},
	"m197": {"name": "20 mm chin gun", "dmg": 26.0, "range": 110.0, "interval": 0.1, "burst": Vector2i(5, 9), "acc": 0.52, "mag": 400, "ammo": 99999, "reload": 4.0, "supp": 40.0, "snd": "ac", "ap": true, "he": 1.3},
	# the counter-rocket, artillery and mortar guns (MissileDefence): what they fire at aircraft and at the ground between rounds
	"cram20": {"name": "20 mm rotary cannon", "dmg": 20.0, "range": 120.0, "interval": 0.04, "burst": Vector2i(14, 22), "acc": 0.45, "mag": 1500, "ammo": 99999, "reload": 4.0, "supp": 40.0, "snd": "minigun", "ap": true, "he": 1.0, "aa": true},
	"cram30": {"name": "Twin 30 mm rotary cannon", "dmg": 22.0, "range": 125.0, "interval": 0.05, "burst": Vector2i(10, 16), "acc": 0.48, "mag": 1000, "ammo": 99999, "reload": 4.0, "supp": 42.0, "snd": "ac", "ap": true, "he": 1.3, "aa": true},
}

# hp, weapon and kit per soldier type
var UNITS := {
	"rifleman": {"name": "Rifleman", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 2, "smokes": 1, "build": 1.0, "heal": 1.0},
	"medic": {"name": "Medic", "team": 0, "weapon": "smg", "hp": 100.0, "frags": 0, "smokes": 2, "build": 1.0, "heal": 2.0, "medic": true},
	"engineer": {"name": "Engineer", "team": 0, "weapon": "smg", "hp": 100.0, "frags": 1, "smokes": 1, "build": 2.0, "heal": 1.0, "engineer": true},
	"mg_gunner": {"name": "MG Gunner", "team": 0, "weapon": "lmg", "hp": 110.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "mg": true},
	"at_soldier": {"name": "AT Specialist", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "rockets": 4},
	"fighter": {"name": "Fighter", "team": 1, "weapon": "ak", "hp": 100.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0},
	"r_medic": {"name": "Medic", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 0, "smokes": 2, "build": 1.0, "heal": 2.0, "medic": true},
	"digger": {"name": "Digger", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 1, "smokes": 0, "build": 2.0, "heal": 1.0, "engineer": true},
	"pkm": {"name": "PKM Gunner", "team": 1, "weapon": "lmg", "hp": 105.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "mg": true},
	"rpg": {"name": "RPG Gunner", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "rockets": 4},
	"fpv_op": {"name": "FPV Operator", "team": 1, "weapon": "pistol", "hp": 90.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "drones": 4},
	# the machine-gun sections (mg: works the section's gun; ag: the assistant gunner, who carries the spare belts and takes the gun over)
	"gpmg_gunner": {"name": "Machine Gunner", "team": 0, "weapon": "gpmg", "hp": 110.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "sight": 85.0, "mg": true},
	"gpmg_ag": {"name": "Assistant Gunner", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "ag": true, "belts": 400},
	"pk_gunner": {"name": "PK Gunner", "team": 1, "weapon": "gpmg", "hp": 105.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "sight": 85.0, "mg": true},
	"pk_ag": {"name": "Assistant Gunner", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "ag": true, "belts": 400},
	# the sniper pairs (sight: how far they see, m - a rifle scope, a spotting scope; ghillie: hard to make out lying still)
	"sniper": {"name": "Sniper", "team": 0, "weapon": "sniper_rifle", "hp": 95.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "sight": 125.0, "ghillie": true},
	"spotter": {"name": "Spotter", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "sight": 140.0, "ghillie": true, "spotter": true},
	"r_sniper": {"name": "Sniper", "team": 1, "weapon": "sniper_rifle", "hp": 95.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "sight": 115.0, "ghillie": true},
	"r_spotter": {"name": "Spotter", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "sight": 130.0, "ghillie": true, "spotter": true},
	"mortar_gunner": {"name": "Mortarman", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "mortar": 16},
	"r_mortar": {"name": "Mortarman", "team": 1, "weapon": "ak", "hp": 100.0, "frags": 1, "smokes": 1, "build": 1.0, "heal": 1.0, "mortar": 16},
	"crewman": {"name": "Crewman", "team": 0, "weapon": "smg", "hp": 90.0, "frags": 0, "smokes": 1, "build": 1.0, "heal": 1.0, "crew": true},
	"r_crewman": {"name": "Crewman", "team": 1, "weapon": "smg", "hp": 90.0, "frags": 0, "smokes": 0, "build": 1.0, "heal": 1.0, "crew": true},
	# the anti-aircraft missile gunners (manpads: missiles carried; see AirDefence)
	"aa_soldier": {"name": "AA Specialist", "team": 0, "weapon": "rifle", "hp": 100.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "manpads": 3},
	"igla": {"name": "Igla Gunner", "team": 1, "weapon": "ak", "hp": 95.0, "frags": 1, "smokes": 0, "build": 1.0, "heal": 1.0, "manpads": 3},
	"bearer": {"name": "Stretcher Bearer", "team": -1, "weapon": "", "hp": 100.0, "frags": 0, "smokes": 0, "build": 0.0, "heal": 1.5, "bearer": true},
	# the player himself on the field (Pilot): one a player, dropped by parachute; in no squad, and never recruited
	"commander": {"name": "Commander", "team": 0, "weapon": "rifle", "hp": 130.0, "frags": 2, "smokes": 0, "build": 1.0, "heal": 1.0, "commander": true},
	"r_commander": {"name": "Commander", "team": 1, "weapon": "ak", "hp": 130.0, "frags": 2, "smokes": 0, "build": 1.0, "heal": 1.0, "commander": true},
}

var SQUADS := {
	"rifle_squad": {"name": "Rifle Squad", "team": 0, "cost": 100, "time": 12.0, "members": ["rifleman", "rifleman", "rifleman", "rifleman", "medic"], "desc": "Four riflemen and a medic."},
	"engineer_team": {"name": "Engineers", "team": 0, "cost": 70, "time": 9.0, "members": ["engineer", "engineer", "engineer"], "desc": "Build twice as fast, repair tracks and buildings, blow bridges."},
	"mg_team": {"name": "MG Team", "team": 0, "cost": 80, "time": 10.0, "members": ["mg_gunner", "rifleman"], "desc": "Machine gun that pins enemies down."},
	"at_team": {"name": "AT Team", "team": 0, "cost": 90, "time": 11.0, "members": ["at_soldier", "at_soldier"], "desc": "Rocket launchers against vehicles."},
	"mortar_team": {"name": "Mortar Team", "team": 0, "cost": 100, "time": 12.0, "members": ["mortar_gunner", "rifleman"], "desc": "Mobile mortar. Shells enemies your side has spotted, even behind cover. F = fire mission."},
	"fighter_cell": {"name": "Fighter Cell", "team": 1, "cost": 85, "time": 10.0, "members": ["fighter", "fighter", "fighter", "fighter", "fighter", "r_medic"], "desc": "Five fighters and a medic."},
	"digger_team": {"name": "Diggers", "team": 1, "cost": 60, "time": 8.0, "members": ["digger", "digger", "digger"], "desc": "Build fast, dig tunnels and blow bridges."},
	"pkm_team": {"name": "PKM Team", "team": 1, "cost": 70, "time": 9.0, "members": ["pkm", "fighter"], "desc": "Machine gun that pins enemies down."},
	"rpg_team": {"name": "RPG Team", "team": 1, "cost": 80, "time": 10.0, "members": ["rpg", "rpg"], "desc": "RPGs against vehicles."},
	"r_mortar_team": {"name": "Mortar Team", "team": 1, "cost": 90, "time": 11.0, "members": ["r_mortar", "fighter"], "desc": "Mobile mortar. Shells enemies your side has spotted, even behind cover. F = fire mission."},
	"aa_team": {"name": "AA Team", "team": 0, "cost": 90, "time": 11.0, "members": ["aa_soldier", "rifleman"], "desc": "A Titan AA launcher and three heat-seeking missiles: brings down helicopters and drones within 120 m. Flares can fool it."},
	"igla_team": {"name": "Igla Team", "team": 1, "cost": 80, "time": 10.0, "members": ["igla", "fighter"], "desc": "A shoulder-fired Igla and three heat-seeking missiles: brings down helicopters and drones within 120 m. Flares can fool it."},
	"mech_team": {"name": "Mech Infantry", "team": 0, "cost": 0, "time": 0.0, "members": ["rifleman", "rifleman", "mg_gunner", "at_soldier"], "desc": "Rides in an IFV."},
	"mech_cell": {"name": "Mech Cell", "team": 1, "cost": 0, "time": 0.0, "members": ["fighter", "fighter", "pkm", "rpg"], "desc": "Rides in a BTR."},
	"crew": {"name": "Tank Crew", "team": 0, "cost": 0, "time": 0.0, "members": ["crewman", "crewman", "crewman"], "desc": "Bailed out of a knocked-out vehicle: they make for the nearest FOB, to crew another."},
	"r_crew": {"name": "Tank Crew", "team": 1, "cost": 0, "time": 0.0, "members": ["r_crewman", "r_crewman", "r_crewman"], "desc": "Bailed out of a knocked-out vehicle: they make for the nearest FOB, to crew another."},
	"mg_section": {"name": "MG Section", "team": 0, "cost": 110, "time": 13.0, "members": ["gpmg_gunner", "gpmg_ag", "rifleman"], "desc": "An M240 on its tripod, its gunner, the assistant with the spare belts and a rifleman. Sets up in a few seconds at a halt, then sweeps long bursts through a beaten zone: everything in it goes to ground. F = suppress an area."},
	"r_mg_section": {"name": "PK Crew", "team": 1, "cost": 95, "time": 12.0, "members": ["pk_gunner", "pk_ag", "fighter"], "desc": "A PKM on its tripod, its gunner, the assistant with the spare belts and a fighter. Sets up in a few seconds at a halt, then sweeps long bursts through a beaten zone: everything in it goes to ground. F = suppress an area."},
	"sniper_team": {"name": "Sniper Team", "team": 0, "cost": 120, "time": 14.0, "members": ["sniper", "spotter"], "desc": "A sniper with an M2010 and his spotter, both in ghillie suits: they see 140 m, kill with one round out to 150 m, and pick the gunners, leaders and AT men first. Lying still they're spotted at half the range; a shot gives them away only to men close by."},
	"r_sniper_team": {"name": "Sniper Pair", "team": 1, "cost": 100, "time": 13.0, "members": ["r_sniper", "r_spotter"], "desc": "A Dragunov marksman and his spotter in ghillie suits: they see 130 m, kill with one round out to 150 m, and pick the gunners, leaders and RPG men first. Lying still they're spotted at half the range; a shot gives them away only to men close by."},
	"fpv_team": {"name": "FPV Team", "team": 1, "cost": 100, "time": 12.0, "members": ["fpv_op", "fighter"], "desc": "Flies kamikaze drones into soldiers and tanks."},
	# airborne: they come by parachute (the paradrop supports), not from the Barracks
	"para_section": {"name": "Airborne Section", "team": 0, "cost": 0, "time": 0.0, "members": ["rifleman", "rifleman", "rifleman", "mg_gunner", "at_soldier", "medic"], "desc": "Paratroopers: three riflemen, a machine gunner, an AT man and a medic. Dropped by the V-44X Blackfish."},
	"para_cell": {"name": "Desant Cell", "team": 1, "cost": 0, "time": 0.0, "members": ["fighter", "fighter", "fighter", "pkm", "rpg", "r_medic"], "desc": "CSAT-trained parachutists: three fighters, a PKM, an RPG and a medic. Dropped by the Y-32 Xi'an."},
}

## Every vehicle says what it is as well as what it's called. base: how it
## behaves - "tank" (main gun), "afv" (autocannon / heavy MG, may carry troops),
## "car" (light vehicle with a roof gun), "spaa", "attack_heli", "lift_heli",
## "supply" (the road convoy). size: the hull's box (collision, selection);
## weight: 0 light, 1 medium, 2 heavy (how blasts move it, how it rides);
## gun_h: where its guns sit; auto: runs itself (supply), not commanded.
var VEHICLES := {
	"tank": {"name": "Battle Tank", "tier": 2, "team": 0, "cost": 300, "time": 30.0, "hp": 1400.0, "armor": 2, "speed": 6.5, "turn": 1.1, "cannon": true, "mg": "coax", "cap": 4, "tracked": true,
		"base": "tank", "size": Vector3(3.4, 2.2, 6.4), "weight": 2, "gun_h": 2.2, "desc": "Smashes walls. Small arms bounce off."},
	"old_tank": {"name": "Old Tank", "tier": 2, "team": 1, "cost": 240, "time": 28.0, "hp": 1000.0, "armor": 2, "speed": 5.5, "turn": 0.9, "cannon": true, "mg": "coax", "cap": 4, "tracked": true,
		"base": "tank", "size": Vector3(3.4, 2.2, 6.4), "weight": 2, "gun_h": 2.2, "desc": "Smashes walls. Small arms bounce off."},
	"technical": {"name": "Technical", "team": 1, "cost": 130, "time": 16.0, "hp": 360.0, "armor": 0, "speed": 11.0, "turn": 1.8, "cannon": false, "mg": "m2", "cap": 2,
		"base": "car", "size": Vector3(2.0, 1.8, 4.6), "weight": 0, "gun_h": 2.0, "desc": "Fast pickup with a heavy machine gun."},
	"ifv": {"name": "IFV", "tier": 2, "team": 0, "cost": 230, "time": 26.0, "hp": 820.0, "armor": 1, "speed": 8.5, "turn": 1.4, "cannon": false, "mg": "bushmaster", "cap": 3, "carry": "mech_team", "tracked": true,
		"base": "afv", "size": Vector3(2.3, 2.6, 6.0), "weight": 1, "gun_h": 2.2, "desc": "Tracked infantry fighting vehicle. Carries a fire team into the fight; its 25 mm airburst rounds burst right over trenches."},
	"btr": {"name": "BTR", "tier": 2, "team": 1, "cost": 170, "time": 20.0, "hp": 620.0, "armor": 1, "speed": 10.5, "turn": 1.6, "cannon": false, "mg": "kpvt", "cap": 3, "carry": "mech_cell",
		"base": "afv", "size": Vector3(2.3, 2.6, 6.0), "weight": 1, "gun_h": 2.2, "desc": "Eight-wheeled APC with a 14.5 mm gun. Carries a fighter cell."},
	"humvee": {"name": "Humvee", "team": 0, "cost": 120, "time": 15.0, "hp": 460.0, "armor": 1, "speed": 12.0, "turn": 1.9, "cannon": false, "mg": "m2", "cap": 2,
		"base": "car", "size": Vector3(2.2, 2.0, 4.8), "weight": 0, "gun_h": 2.0, "desc": "Fast armoured car with a roof .50 cal. Scouts, hunts technicals, shreds soft targets."},
	"gunship": {"name": "Attack Helicopter", "tier": 2, "team": 0, "cost": 380, "time": 35.0, "hp": 1100.0, "armor": 1, "speed": 22.0, "turn": 2.2, "cannon": false, "mg": "chaingun", "cap": 4, "air": true, "fcr": 300.0, "flares": 2,
		"base": "attack_heli", "size": Vector3(2.0, 2.2, 6.5), "weight": 0, "gun_h": 0.8, "desc": "Circles its target firing a 30 mm chain gun and rocket salvos. Dreads .50 cals and AA technicals."},
	"aa_tech": {"name": "AA Technical", "tier": 1, "team": 1, "cost": 150, "time": 18.0, "hp": 380.0, "armor": 0, "speed": 10.5, "turn": 1.8, "cannon": false, "mg": "zu23", "cap": 2, "aa": true,
		"base": "spaa", "size": Vector3(2.0, 1.9, 4.6), "weight": 0, "gun_h": 2.0, "desc": "Twin 23 mm cannon on a pickup. Tears helicopters, drones and anything soft apart."},
	"heli": {"name": "Supply Helicopter", "team": 0, "cost": 150, "time": 20.0, "hp": 320.0, "armor": 1, "speed": 20.0, "turn": 2.5, "cannon": false, "mg": "", "cap": 0, "air": true, "auto": true, "supply": true,
		"base": "lift_heli", "size": Vector3(2.2, 2.0, 6.0), "weight": 0, "gun_h": 1.0, "desc": "Keeps flying supply straight to your neediest FOB, ignoring roads. Can be shot down."},
	"truck": {"name": "Supply Truck", "team": -1, "cost": 0, "time": 0.0, "hp": 240.0, "armor": 0, "speed": 9.0, "turn": 2.0, "cannon": false, "mg": "", "cap": 0, "auto": true,
		"base": "supply", "size": Vector3(2.4, 2.6, 6.9), "weight": 1, "gun_h": 2.2, "desc": "Drives supply down the road."},
}

## Off-map support, called on a spot (Z). One per side, with a cooldown.
## Off-map support. shape: how the call is aimed (line / strafe runs take a
## direction, dragged out when calling it in), r: radius drawn on the map.
## fly: how it's flown - "jet" (a bomb run), "a10" (a strafing run), "orbit"
## (circles the spot firing its guns); model: the aircraft; bombs: how many;
## guns: an orbit's weapons (Projectile.GUNSETS); quiet: no warning to the enemy.
## Reconnaissance (recon: true): fly "recon" is a pass along the line (speed,
## alt, leg: how far out it starts and flies on), "watch" an unarmed orbit for
## `stay` seconds; sight: how far its camera sees. from: when in the battle it
## is first on call (s; the rest from minute five).
var SUPPORT := {
	"airstrike": {"name": "F/A-181 Black Wasp II Strike", "team": 0, "cost": 220, "cooldown": 120.0, "shape": "line", "r": 4.0, "fly": "jet", "model": "blackwasp", "bombs": 4,
		"pattern": "F/A-181 Black Wasp II (Super Hornet / F-22 hybrid), four 500 lb bombs",
		"desc": "A stealth fighter runs in and drops a stick of four bombs across the spot. Devastating in the open. Drag to set the run-in direction."},
	"a10": {"name": "A-10C Thunderbolt II Gun Run", "team": 0, "cost": 260, "cooldown": 150.0, "shape": "strafe", "r": 20.0, "fly": "a10", "model": "a10",
		"pattern": "Fairchild Republic A-10C Thunderbolt II, 30 mm GAU-8/A Avenger",
		"desc": "The Warthog comes in low and walks a burst of 30 mm through the spot: the impacts first, then the BRRRT. Drag to set the strafing line."},
	"wipeout": {"name": "A-164 Wipeout Gun Run", "team": 0, "cost": 250, "cooldown": 140.0, "shape": "strafe", "r": 20.0, "fly": "a10", "model": "wipeout",
		"pattern": "A-164 Wipeout (Arma's A-10 successor), 30 mm GAU-8 Avenger",
		"desc": "The Wipeout walks a burst of 30 mm through the spot. You'll see it, and the impacts, before you hear it. Drag to set the strafing line."},
	"ac130": {"name": "AC-130U Spooky Gunship", "team": 0, "cost": 420, "cooldown": 240.0, "shape": "orbit", "r": 38.0, "fly": "orbit", "model": "ac130", "guns": "ac130",
		"pattern": "Lockheed AC-130U Spooky II: 105 mm M102 howitzer, 40 mm Bofors, 25 mm GAU-12 Equalizer",
		"desc": "Spooky orbits overhead for 25 seconds, port wing down, hunting anything in the circle with its side-firing 105, 40 and 25 mm. You hear the guns, then the rounds arrive."},
	"blackfish": {"name": "V-44X Blackfish Gunship", "team": 0, "cost": 380, "cooldown": 220.0, "shape": "orbit", "r": 34.0, "fly": "orbit", "model": "blackfish_armed", "guns": "blackfish",
		"pattern": "V-44X Blackfish (enlarged V-22 / V-280 tiltrotor), 105 mm howitzer, 40 mm and 20 mm cannon",
		"desc": "The tiltrotor gunship orbits overhead for 25 seconds hunting anything in the circle with 105 mm, 40 mm and 20 mm - fewer heavy rounds than Spooky, and cheaper."},
	"buzzard": {"name": "A-143 Buzzard Strafe", "team": 0, "cost": 170, "cooldown": 110.0, "shape": "strafe", "r": 16.0, "fly": "a10", "model": "buzzard",
		"pattern": "A-143 Buzzard (Aero L-159 ALCA), twin 20 mm gun pod", "desc": "The allied light attack jet strafes the line with its 20 mm gun pod. Cheaper and lighter than the Wipeout. Drag to set the strafing line."},
	"gryphon": {"name": "A-149 Gryphon Precision Strike", "team": 0, "cost": 200, "cooldown": 130.0, "shape": "line", "r": 4.0, "fly": "jet", "model": "gryphon", "bombs": 2,
		"pattern": "A-149 Gryphon (Saab JAS 39 Gripen), two laser-guided bombs", "desc": "Two guided bombs, close together, exactly on the spot. Drag to set the run-in direction."},
	"greyhawk": {"name": "MQ-4A Greyhawk Drone", "team": 0, "cost": 240, "cooldown": 160.0, "shape": "orbit", "r": 30.0, "fly": "orbit", "model": "greyhawk", "guns": "greyhawk",
		"pattern": "MQ-4A Greyhawk (MQ-9 Reaper layout), six Skalpel missiles", "desc": "An armed drone circles the spot for 25 seconds firing guided missiles at whatever it finds there."},
	"sentinel": {"name": "UCAV Sentinel Strike", "team": 0, "cost": 260, "cooldown": 170.0, "shape": "line", "r": 4.0, "fly": "jet", "model": "sentinel", "bombs": 2, "quiet": true,
		"pattern": "UCAV Sentinel (Northrop Grumman X-47B), two GBU-12", "desc": "A stealth drone drops two bombs on the spot. The enemy gets no warning. Drag to set the run-in direction."},
	"neophron": {"name": "To-199 Neophron Strafe", "team": 1, "cost": 190, "cooldown": 120.0, "shape": "strafe", "r": 18.0, "fly": "a10", "model": "neophron",
		"pattern": "To-199 Neophron (Yakovlev Yak-130), 30 mm cannon", "desc": "CSAT's light attack jet walks its 30 mm cannon along the line. Drag to set the strafing line."},
	"shikra": {"name": "To-201 Shikra Bomb Run", "team": 1, "cost": 250, "cooldown": 150.0, "shape": "line", "r": 4.0, "fly": "jet", "model": "shikra", "bombs": 3,
		"pattern": "To-201 Shikra (Sukhoi Su-57 / Su-35), three KAB-250 bombs", "desc": "A CSAT stealth fighter drops three bombs across the spot. Drag to set the run-in direction."},
	"xian": {"name": "Y-32 Xi'an Gunship", "team": 1, "cost": 360, "cooldown": 220.0, "shape": "orbit", "r": 32.0, "fly": "orbit", "model": "xian", "guns": "xian",
		"pattern": "Y-32 Xi'an VTOL gunship, 30 mm cannon and Skyfire rockets", "desc": "A CSAT VTOL gunship circles the spot for 25 seconds raking it with 30 mm and rockets."},
	"artillery": {"name": "155 mm Artillery", "team": 0, "cost": 300, "cooldown": 180.0, "shape": "circle", "r": 22.0,
		"desc": "Eight heavy howitzer shells. Brings down buildings and digs out trenches."},
	"barrage": {"name": "Rocket Barrage", "team": 1, "cost": 180, "cooldown": 90.0, "shape": "circle", "r": 20.0,
		"desc": "Off-map launchers saturate the area with sixteen rockets. Inaccurate, but nobody likes being under it."},
	"mortars": {"name": "Mortar Barrage", "team": 1, "cost": 110, "cooldown": 60.0, "shape": "circle", "r": 15.0,
		"desc": "Off-map mortars drop twelve rounds on the spot."},
	"illum": {"name": "M853A1 Illumination", "team": 0, "cost": 25, "cooldown": 50.0, "from": 0.0, "shape": "circle", "r": 60.0, "illum": true, "rounds": 2,
		"pattern": "81 mm M853A1 illuminating cartridge, off-map mortar section",
		"desc": "Two star shells burst high over the spot: each hangs a magnesium flare under a parachute that burns for about forty seconds as it drifts down on the wind. At night everyone in its light is seen as far as by day, your own men too."},
	# the strategic weapon brought down to a battlefield: unlocked by the doctrine
	# tree's last land step (Nuke has what it does when it gets there)
	"nuke": {"name": "Tactical Nuclear Strike", "team": 0, "cost": 900, "cooldown": 900.0, "from": 0.0, "shape": "circle", "r": 75.0, "fly": "nuke",
		"pattern": "Precision-guided ballistic missile, low-yield (0.3 kt) nuclear warhead",
		"desc": "A ballistic missile with a low-yield warhead: ten seconds after the call it bursts over the spot. Nothing in the open within 30 m lives; men are thrown down and buildings flattened out to 75 m. The ground stays poisoned for two and a half minutes. Both sides are warned the moment it launches."},
	"csat_nuke": {"name": "CSAT Tactical Nuclear Strike", "team": 1, "cost": 900, "cooldown": 900.0, "from": 0.0, "shape": "circle", "r": 75.0, "fly": "nuke",
		"pattern": "CSAT short-range ballistic missile, low-yield (0.3 kt) nuclear warhead",
		"desc": "CSAT's special weapons officers fire a short-range missile with a low-yield warhead: ten seconds later it bursts over the spot. Nothing in the open within 30 m lives; men are thrown down and buildings flattened out to 75 m. The ground stays poisoned for two and a half minutes. Both sides are warned the moment it launches."},
	"r_illum": {"name": "82 mm Illumination", "team": 1, "cost": 20, "cooldown": 50.0, "from": 0.0, "shape": "circle", "r": 60.0, "illum": true, "rounds": 2,
		"pattern": "82 mm S-832S illuminating bomb, off-map mortar battery",
		"desc": "Two illuminating bombs burst high over the spot, each a magnesium flare under a parachute burning for about forty seconds. At night everyone under it is seen as far as by day, your own fighters too."},
	"smoke": {"name": "Smoke Screen", "team": -1, "cost": 0, "cooldown": 0.0, "shape": "circle", "r": 14.0,
		"desc": "Mortar smoke rounds screen the area (observer demo)."},
	# reconnaissance
	"gryphon_recon": {"name": "A-149 Gryphon Recon Pass", "team": 0, "cost": 70, "cooldown": 80.0, "from": 120.0, "recon": true, "shape": "sweep", "r": 100.0, "sight": 100.0,
		"fly": "recon", "model": "gryphon", "speed": 100.0, "alt": 70.0, "leg": 480.0,
		"pattern": "A-149 Gryphon (Saab JAS 39 Gripen) carrying a reconnaissance pod",
		"desc": "A Gripen with a recce pod runs along the line at height: everything within 100 m either side of its track shows up for your side as it goes over, the strip stays lit a few seconds while the pictures are read, and what it saw stays on the map as intelligence. Drag to set the line."},
	"greyhawk_watch": {"name": "MQ-4A Greyhawk Overwatch", "team": 0, "cost": 130, "cooldown": 150.0, "from": 240.0, "recon": true, "shape": "watch", "r": 85.0, "sight": 85.0,
		"fly": "watch", "model": "greyhawk", "stay": 60.0,
		"pattern": "MQ-4A Greyhawk (MQ-9 Reaper layout), unarmed, sensor turret",
		"desc": "An unarmed Greyhawk circles high over the spot for a minute, its camera turret on it: your side sees everything within 85 m of it until it goes home."},
	"caesar_spotter": {"name": "Caesar BTT Spotter Flight", "team": 1, "cost": 50, "cooldown": 70.0, "from": 120.0, "recon": true, "shape": "sweep", "r": 80.0, "sight": 80.0,
		"fly": "recon", "model": "caesar", "speed": 48.0, "alt": 45.0, "leg": 400.0,
		"pattern": "Caesar BTT (Cessna TTx), a smuggler's light plane, a spotter with binoculars in the right seat",
		"desc": "A smuggler's light plane droning low along the line, a man with binoculars at the window: slow, so what's under it shows for longer, everything within 80 m either side of its track. Cheap. Drag to set the line."},
	"fenghuang_watch": {"name": "KH-3A Fenghuang Overwatch", "team": 1, "cost": 120, "cooldown": 150.0, "from": 240.0, "recon": true, "shape": "watch", "r": 80.0, "sight": 80.0,
		"fly": "watch", "model": "fenghuang", "stay": 55.0,
		"pattern": "KH-3A Fenghuang (CASC CH-3A Rainbow), its missiles left off for fuel",
		"desc": "CSAT lends a Fenghuang: it circles the spot for most of a minute and shows your side everything within 80 m of it."},
	# airborne drops (drop: the squad that jumps; see Paradrop)
	"blackfish_drop": {"name": "V-44X Blackfish Airborne Drop", "team": 0, "cost": 260, "cooldown": 210.0, "shape": "line", "r": 30.0, "fly": "drop", "model": "blackfish", "drop": "para_section",
		"pattern": "V-44X Blackfish (enlarged V-22 / V-280 tiltrotor), a stick of six paratroopers on static lines",
		"desc": "A Blackfish runs in along the line at 75 m and an Airborne Section goes out of the door one after another: six men under canopies, a quarter of a minute coming down, drifting on the wind. They can be shot as they hang and can't shoot back; on the ground they shed their harness and form up on the spot. Anti-aircraft guns and missiles can bring the aircraft down, and whoever hasn't jumped goes with it. Drag to set the run-in."},
	"xian_drop": {"name": "Y-32 Xi'an Desant Drop", "team": 1, "cost": 230, "cooldown": 210.0, "shape": "line", "r": 30.0, "fly": "drop", "model": "xian", "drop": "para_cell",
		"pattern": "Y-32 Xi'an VTOL, a stick of six parachutists",
		"desc": "A Xi'an crosses the line at 75 m and a Desant Cell jumps: six parachutists coming down for a quarter of a minute, helpless in the air, a squad behind the enemy once they land. Keep it away from anti-aircraft guns: a transport shot down takes the men still aboard with it. Drag to set the run-in."},
}
## A parachute drop (Paradrop). The transport runs in at `alt` metres over the
## spot at `speed` m/s and takes `hp` damage before it goes down; the men leave
## the door `gap` metres apart, fall free for `open` seconds, then come down
## at `fall` m/s under the canopy, carried downwind at `drift` times the wind
## (Fires.WIND) and steering up to `steer` m/s for a clear place to land,
## scattered up to `scatter` metres from the line. `harness`: seconds on the
## ground getting out of it. The chances of a man hurting himself coming down
## in the trees (`woods`), on a roof or a wall (`hard`) or in the open (`open_ground`).
const PARA := {"alt": 75.0, "speed": 52.0, "hp": 400.0, "gap": 9.0, "open": 1.0, "fall": 5.2, "drift": 1.2, "steer": 3.0, "scatter": 7.0, "harness": 1.6,
	"woods": 0.3, "hard": 0.5, "open_ground": 0.04}
## An illumination flare (Flares): bursts this high over its target (m), falls
## at this rate under its chute (m/s), burns [min, max] seconds, drifts on the
## wind at this multiple of it, hangs its charge this far below the chute (m),
## swings it this far (radians) and lights the ground this far round (m).
const FLARE := {"burst": 70.0, "fall": 1.45, "life": [34.0, 44.0], "drift": 1.3, "line": 4.0, "swing": 0.3, "lit_r": 85.0}
## How far a side sees by night, as a share of its sight by day: men (the
## Coalition's night sights and goggles against the Rebels' few), vehicles
## (thermal sights). Anything lit (Flares) or that has just fired (its muzzle
## flash) is seen as far as by day; aircraft and drones see by their sensors.
const NIGHT_SIGHT := [0.6, 0.45]
const NIGHT_SIGHT_VEHICLE := 0.8
## A muzzle flash gives a man (or a gun) away in the dark for this long (s).
const NIGHT_FLASH := 1.2
const DEMO_SUPPORT := ["a10", "wipeout", "ac130", "blackfish", "airstrike", "buzzard", "gryphon", "greyhawk", "sentinel", "neophron", "shikra", "xian", "artillery", "barrage", "mortars", "smoke"]


## The Arma 3 roster joins the original vehicles; the Factory and the Helipad
## build them (air at the Helipad, everything else at the Factory).
func _init() -> void:
	var roster := VehicleRoster.table()
	VEHICLES.merge(roster)
	for k: Variant in roster:
		var d: Dictionary = roster[k]
		var team := int(d.team)
		if team < 0 or team > 1 or d.get("campaign", false):
			continue
		var b := "helipad" if d.get("air", false) else ("dock" if String(d.get("base", "")) == "boat" else "factory")
		(BUILDINGS[b].produces[team] as Array).append(k)


## When a support is first on call in a battle (world time, s).
func support_from(kind: String) -> float:
	return float(SUPPORT.get(kind, {}).get("from", 300.0))


## The supports `team` may call now, given what it has researched (`have`,
## upgrade keys): those on call from the start, and those the tree has unlocked.
func supports_open(team: int, have: Array) -> Array:
	return supports_for(team).filter(func(k: String) -> bool: return locked_by(team, k, have) == "")


func supports_for(team: int) -> Array:
	var out := []
	for k: Variant in SUPPORT:
		if int(SUPPORT[k].team) == team and team >= 0:
			out.append(k)
	return out


## How far round a helipad's pad nothing else may stand (a building's "clear":
## World.placement_error keeps it whichever goes up first). Its windsock, flag
## and fuel pit stand up to some 4.5 m off the pad's edges, and a landing
## site's edge is kept free of anything a rotor's sweep or its downwash could
## catch. The widest ring any building keeps.
const PAD_CLEAR := 5.0


## The ring a kind of building keeps clear round its footprint (0 for most).
func clear_of(kind: String) -> float:
	return float(BUILDINGS[kind].get("clear", 0.0)) if BUILDINGS.has(kind) else 0.0
var BUILDINGS := {
	"fob": {"name": "FOB", "cost": 250, "time": 70.0, "hp": 2500.0, "size": Vector2(14, 14), "teams": [0, 1], "desc": "Forward base: +20 unit cap, ammo, lays a supply road."},
	"barracks": {"name": "Barracks", "cost": 150, "time": 35.0, "hp": 1500.0, "size": Vector2(9, 6), "teams": [0, 1], "desc": "Trains infantry squads.", "produces": [["rifle_squad", "engineer_team", "mg_team", "mg_section", "sniper_team", "at_team", "aa_team", "mortar_team"], ["fighter_cell", "digger_team", "pkm_team", "r_mg_section", "r_sniper_team", "rpg_team", "igla_team", "fpv_team", "r_mortar_team"]]},
	"factory": {"name": "Factory", "cost": 250, "time": 45.0, "hp": 2200.0, "size": Vector2(11, 10), "teams": [0, 1], "desc": "Builds vehicles.", "produces": [["tank", "ifv", "humvee"], ["technical", "btr", "old_tank", "aa_tech"]]},
	"helipad": {"name": "Helipad", "cost": 180, "time": 30.0, "hp": 1000.0, "size": Vector2(10, 10), "clear": PAD_CLEAR, "teams": [0, 1], "desc": "Builds helicopters and drones. Supply helicopters fly over cut roads straight to your FOBs.", "produces": [["heli", "gunship"], []]},
	"dock": {"name": "Boat Dock", "cost": 170, "time": 32.0, "hp": 1300.0, "size": Vector2(14, 12), "teams": [0, 1], "desc": "Builds boats. On the shore of the sea or the river, facing open water, on your own half of the map.", "produces": [[], []]},
	"medic_tent": {"name": "Medic Tent", "cost": 120, "time": 25.0, "hp": 900.0, "size": Vector2(7, 5), "teams": [0, 1], "desc": "Stretcher bearers bring back the wounded and the dead."},
	"research": {"name": "Research Post", "cost": 200, "time": 40.0, "hp": 1200.0, "size": Vector2(7, 7), "teams": [0, 1], "desc": "Unlocks upgrades."},
	"sandbags": {"name": "Sandbags", "cost": 15, "time": 5.0, "hp": 450.0, "size": Vector2(4, 0.9), "teams": [0, 1], "desc": "Low cover. Crouch and pop up to shoot."},
	"concrete_wall": {"name": "T-Wall", "cost": 40, "time": 10.0, "hp": 1600.0, "size": Vector2(4, 0.6), "teams": [0], "desc": "Precast concrete slabs, too tall to see over: complete protection behind them. Soldiers lean around the ends. Light vehicles can't push through."},
	"hesco": {"name": "HESCO Barrier", "cost": 30, "time": 8.0, "hp": 2400.0, "size": Vector2(4.4, 1.1), "teams": [0], "desc": "Earth-filled cells, chest high and a metre thick: stand and fire over it. Stops even a .50 cal, and blocks vehicles."},
	"barricade": {"name": "Barricade", "cost": 15, "time": 6.0, "hp": 700.0, "size": Vector2(4, 1.0), "teams": [1], "desc": "Oil drums, tyres, rubble and scrap, chest high: stand and fire over it. Tanks shove it aside, and the tyres burn."},
	"trench": {"name": "Trench", "cost": 20, "time": 60.0, "hp": 3000.0, "size": Vector2(6, 3.2), "teams": [0, 1], "desc": "Drag to excavate a connected line. Shallow digs give partial cover; completed trenches are revetted and sandbagged, with fire steps and rear bays. Squads shelter from shelling in their dugouts. Repair collapsed sections to clear them."},
	"wire": {"name": "Barbed Wire", "cost": 10, "time": 4.0, "hp": 160.0, "size": Vector2(5, 1.2), "teams": [0, 1], "desc": "Slows infantry to a crawl."},
	"mines": {"name": "Minefield", "cost": 30, "time": 6.0, "hp": 60.0, "size": Vector2(3, 3), "teams": [0, 1], "desc": "Hidden. Blows up vehicles and infantry."},
	"tank_trap": {"name": "Tank Trap", "cost": 20, "time": 5.0, "hp": 900.0, "size": Vector2(2, 2), "teams": [0, 1], "desc": "A Czech hedgehog of welded steel. Blocks vehicles (and supply trucks)."},
	"camo_net": {"name": "Camouflage Net", "cost": 20, "time": 6.0, "hp": 120.0, "size": Vector2(7, 7), "teams": [0, 1], "desc": "Pitch it over a gun pit, a mortar or a parked vehicle: anything under it is spotted at half the range, from the ground or the air. It stops nothing."},
	"ammo_cache": {"name": "Ammo Cache", "cost": 50, "time": 10.0, "hp": 400.0, "size": Vector2(3.2, 2.4), "teams": [0, 1], "desc": "Forward stores: men within 7 m top up their rounds, grenades and rockets till it runs dry, and men out of ammunition fall back to it. Cooks off if it's hit hard."},
	"mg_nest": {"name": "MG Nest", "cost": 70, "time": 15.0, "hp": 900.0, "size": Vector2(4.2, 4.2), "teams": [0, 1], "desc": "Sandbagged GPMG. A nearby soldier crews it and pins down infantry."},
	"hmg_nest": {"name": ".50 Cal Nest", "cost": 110, "time": 18.0, "hp": 1100.0, "size": Vector2(4.6, 4.6), "teams": [0, 1], "desc": "Heavy machine gun: 100 m range, crushing suppression, shreds trucks, technicals, helicopters and drones."},
	"mortar_pit": {"name": "Mortar Pit", "cost": 130, "time": 22.0, "hp": 900.0, "size": Vector2(5, 5), "teams": [0, 1], "desc": "Crewed mortar. Shells enemies your side can see, even behind cover (30-160 m). Select it for fire missions."},
	"bunker": {"name": "Bunker", "cost": 160, "time": 30.0, "hp": 2600.0, "size": Vector2(5.6, 5.6), "teams": [0, 1], "desc": "Pillbox with firing slits and a roof that stops shrapnel. Right-click it with a squad to garrison."},
	"at_post": {"name": "AT Post", "cost": 150, "time": 24.0, "hp": 900.0, "size": Vector2(4, 4), "teams": [0, 1], "desc": "Crewed anti-tank launcher (guided missile / recoilless rifle). Kills vehicles out to 130 m."},
	"watchtower": {"name": "Watchtower", "cost": 50, "time": 14.0, "hp": 500.0, "size": Vector2(3, 3), "teams": [0, 1], "desc": "Sees 85 m over the hedges and roofs, 115 m with a lookout up it (any idle soldier beside it climbs up). Shoots over walls."},
	"field_bridge": {"name": "Field Bridge", "cost": 180, "time": 60.0, "hp": 2800.0, "size": Vector2(7, 30), "teams": [0, 1], "desc": "A bridge thrown across a river or a lake from bank to bank: click on the water where it's to cross (it lies square across). Coalition engineers launch a Bailey panel bridge, the Rebels' float a pontoon bridge. Up to 60 m. Anybody can cross it, and it can be brought down like any bridge (engineers of either side mend a fallen one)."},
	"stone_ford": {"name": "Stone Ford", "cost": 90, "time": 80.0, "hp": 5000.0, "size": Vector2(7, 24), "teams": [0, 1], "desc": "Quarry stone tipped into a ford until it stands clear of the water and graded into a firm bed, with an apron up each bank: click on a ford. Vehicles cross it at nearly their pace on the road, men faster than wading. Anybody can use it, and no shell or charge can take it away."},
	"tunnel": {"name": "Tunnel Entrance", "cost": 60, "time": 18.0, "hp": 700.0, "size": Vector2(3, 3), "teams": [1], "desc": "Move squads through the tunnel network. Prisoners are interrogated here."},
}

const BUILD_MENU := [
	["fob", "barracks", "factory", "medic_tent", "research", "helipad", "dock", "sandbags", "hesco", "concrete_wall", "trench", "wire", "mines", "tank_trap", "camo_net", "ammo_cache", "field_bridge", "stone_ford", "mg_nest", "hmg_nest", "mortar_pit", "bunker", "at_post", "watchtower"],
	["fob", "barracks", "factory", "medic_tent", "research", "helipad", "dock", "tunnel", "sandbags", "barricade", "trench", "wire", "mines", "tank_trap", "camo_net", "ammo_cache", "field_bridge", "stone_ford", "mg_nest", "hmg_nest", "mortar_pit", "bunker", "at_post", "watchtower"],
]

## Research: the doctrine tree (the Research Post). Four branches - the
## infantry's kit, and the three domains a commander fights in: land, air and
## sea - each a few steps deep. A step needs the ones before it (requires) and
## unlocks the vehicles it lists (unlocks): everything the Factory, the
## Helipad and the Boat Dock can build is either there from the start or
## unlocked by exactly one step of its side's tree. col: how deep in its
## branch the step sits (where the tree draws it); tier: how far into a
## battle the AI commander gets round to it.
const BRANCHES := [["land", "Land"], ["air", "Air"], ["sea", "Sea"], ["inf", "Infantry"]]

var UPGRADES := {
	# ---------------------------------------------------------------- the infantry's kit
	"armor": {"name": "Body Armor", "cost": 150, "time": 40.0, "teams": [0, 1], "branch": "inf", "col": 0, "desc": "+20% soldier health."},
	"grenades": {"name": "Grenade Pouches", "cost": 100, "time": 30.0, "teams": [0, 1], "branch": "inf", "col": 0, "desc": "+1 frag grenade for every soldier."},
	"medicine": {"name": "Field Medicine", "cost": 120, "time": 30.0, "teams": [0, 1], "branch": "inf", "col": 1, "requires": "armor", "desc": "Patch up and bleed out 50% slower."},
	"optics": {"name": "Optics", "cost": 150, "time": 40.0, "teams": [0, 1], "branch": "inf", "col": 1, "requires": "grenades", "desc": "+15% accuracy."},
	"warheads": {"name": "FPV Warheads", "cost": 150, "time": 35.0, "teams": [1], "branch": "inf", "col": 2, "requires": "optics", "desc": "+50% drone damage."},
	"deep_tunnels": {"name": "Deep Tunnels", "cost": 100, "time": 30.0, "teams": [1], "branch": "inf", "col": 2, "requires": "medicine", "desc": "Tunnel travel twice as fast."},
	# ---------------------------------------------------------------- Coalition: land
	"c_mech": {"name": "Mechanised Infantry", "cost": 160, "time": 40.0, "teams": [0], "branch": "land", "col": 0, "tier": 2,
		"unlocks": ["ifv", "marshall", "gorgon", "mora", "panther", "nyx_ac", "nyx_recon", "prowler_at", "bobcat", "stryker", "stryker_dragoon"],
		"desc": "Infantry fighting vehicles and armoured carriers: the rifle squads ride to the fight under armour, with a cannon to cover them out."},
	"c_armour": {"name": "Armoured Warfare", "cost": 220, "time": 50.0, "teams": [0], "branch": "land", "col": 1, "tier": 2, "requires": "c_mech",
		"unlocks": ["tank", "slammer", "kuma", "rhino", "nyx_at"],
		"desc": "Main battle tanks and tank destroyers: the guns that break a defence and stop an armoured attack."},
	"c_air_defence": {"name": "Air Defence", "cost": 150, "time": 35.0, "teams": [0], "branch": "land", "col": 1, "tier": 2, "requires": "c_mech",
		"unlocks": ["cheetah", "nyx_aa"],
		"desc": "Radar-laid guns and missiles on tracks: an umbrella over the armour against helicopters and drones."},
	"c_area_defence": {"name": "Area Air Defence", "cost": 200, "time": 45.0, "teams": [0], "branch": "land", "col": 2, "tier": 3, "requires": "c_air_defence",
		"unlocks": ["hemtt_sam"],
		"desc": "A radar-guided missile battery on a truck: it reaches three times as far as the guns, and no flare fools it. Jets and gunships overhead are in its envelope too."},
	"c_fires": {"name": "Fire Support", "cost": 240, "time": 55.0, "teams": [0], "branch": "land", "col": 2, "tier": 3, "requires": "c_armour",
		"unlocks": ["scorcher", "sandstorm", "hemtt_cram"],
		"desc": "Self-propelled howitzers and rocket launchers of your own, firing on anything your side has spotted - and the Praetorian gun truck, which shoots the enemy's shells and rockets out of the air."},
	"c_urban": {"name": "Urban Armour Packages", "cost": 180, "time": 45.0, "teams": [0], "branch": "land", "col": 2, "tier": 3, "requires": "c_armour",
		"unlocks": ["slammer_up", "rhino_up", "m1a2_sepv3"],
		"desc": "Reactive armour, slat cages and remote guns for fighting tanks in towns, where every window can hide an RPG - and on the Slammer and the M1A2 SEPv3 Abrams, an active protection system that shoots the RPG down."},
	"c_robotics": {"name": "Unmanned Ground Vehicles", "cost": 140, "time": 40.0, "teams": [0], "branch": "land", "col": 2, "tier": 3, "requires": "c_air_defence",
		"unlocks": ["stomper"],
		"desc": "Robot gun carriers: slow and tough, and nobody inside to lose."},
	# ---------------------------------------------------------------- Coalition: air
	"c_aviation": {"name": "Army Aviation", "cost": 160, "time": 40.0, "teams": [0], "branch": "air", "col": 0, "tier": 2,
		"unlocks": ["pawnee", "ghosthawk", "hellcat"],
		"desc": "Armed scouts and utility helicopters: lift a squad over the front and give it fire when it lands."},
	"c_attack_aviation": {"name": "Attack Aviation", "cost": 260, "time": 55.0, "teams": [0], "branch": "air", "col": 1, "tier": 2, "requires": "c_aviation",
		"unlocks": ["gunship", "blackfoot", "ghosthawk_stub"],
		"desc": "Attack helicopters: cannon, rockets and missiles for armour caught in the open."},
	"c_uav": {"name": "Unmanned Aircraft", "cost": 160, "time": 40.0, "teams": [0], "branch": "air", "col": 1, "tier": 3, "requires": "c_aviation",
		"unlocks": ["falcon"],
		"desc": "An armed rotary drone that hunts on its own over the battlefield."},
	# ---------------------------------------------------------------- Coalition: sea
	"c_riverine": {"name": "Riverine Squadron", "cost": 120, "time": 30.0, "teams": [0], "branch": "sea", "col": 0, "tier": 2,
		"unlocks": ["speedboat_minigun"],
		"desc": "Armoured riverine craft: a grenade machine gun in the bow and room for a squad, put ashore under its own fire."},
	"c_coastal": {"name": "Coastal Patrol", "cost": 220, "time": 50.0, "teams": [0], "branch": "sea", "col": 1, "tier": 3, "requires": "c_riverine",
		"unlocks": ["patrol_ship"],
		"desc": "A patrol ship with a stabilised cannon: it owns the coast and shoots up anything on the shore."},
	"c_torpedo": {"name": "Torpedo Boats", "cost": 200, "time": 45.0, "teams": [0], "branch": "sea", "col": 1, "tier": 2, "requires": "c_riverine",
		"unlocks": ["torpedo_boat"],
		"desc": "Fast attack craft with four heavyweight torpedoes: one hit sinks a patrol ship, three a cruiser."},
	"c_cruisers": {"name": "Surface Fleet", "cost": 320, "time": 70.0, "teams": [0], "branch": "sea", "col": 2, "tier": 3, "requires": "c_coastal",
		"unlocks": ["cruiser"],
		"desc": "A guided-missile cruiser: 5-inch guns that shell the shore, missiles for anything flying, a Phalanx and torpedoes."},
	"c_battleships": {"name": "Battleship", "cost": 480, "time": 100.0, "teams": [0], "branch": "sea", "col": 2, "tier": 4, "requires": "c_cruisers",
		"unlocks": ["battleship"],
		"desc": "A modernised battleship brought out of reserve: nine 16-inch guns that flatten anything spotted 380 m inland."},
	# ---------------------------------------------------------------- Rebels: land
	"r_advisers": {"name": "Foreign Advisers", "cost": 150, "time": 40.0, "teams": [1], "branch": "land", "col": 0, "tier": 2,
		"unlocks": ["btr", "marid", "kamysh", "qilin_at", "btr82a", "bmp3"],
		"desc": "CSAT and Russian advisers bring armoured carriers - BTR-82As, BMP-3s - and missile buggies, and teach the fighters to use them."},
	"r_rockets": {"name": "Workshop Rockets", "cost": 140, "time": 35.0, "teams": [1], "branch": "land", "col": 0, "tier": 2,
		"unlocks": ["zamak_mrl"],
		"desc": "A rocket launcher welded onto a lorry: inaccurate, terrifying and cheap."},
	"r_armour": {"name": "Armour Shipments", "cost": 220, "time": 50.0, "teams": [1], "branch": "land", "col": 1, "tier": 2, "requires": "r_advisers",
		"unlocks": ["old_tank", "varsuk", "t72b3"],
		"desc": "Tanks come over the border on low-loaders: old ones first, then CSAT's own and the Russian Army's T-72B3s."},
	"r_air_defence": {"name": "Air Defence", "cost": 150, "time": 35.0, "teams": [1], "branch": "land", "col": 1, "tier": 2, "requires": "r_advisers",
		"unlocks": ["tigris"],
		"desc": "A CSAT twin 35 mm gun and missile carrier under its own radar."},
	"r_area_defence": {"name": "Area Air Defence", "cost": 200, "time": 45.0, "teams": [1], "branch": "land", "col": 2, "tier": 3, "requires": "r_air_defence",
		"unlocks": ["tempest_sam"],
		"desc": "CSAT lends a radar-guided missile launcher on a truck: it reaches three times as far as the guns, and no flare fools it. Jets and gunships overhead are in its envelope too."},
	"r_corps": {"name": "Expeditionary Corps", "cost": 300, "time": 65.0, "teams": [1], "branch": "land", "col": 2, "tier": 3, "requires": "r_armour",
		"unlocks": ["angara", "angara_k", "futura", "sochor", "tempest_cram", "t90m"],
		"desc": "A CSAT expeditionary corps: the T-140 with its active protection, the railgun Futura, self-propelled artillery, the Kashtan gun truck that shoots shells and rockets out of the air - and alongside it the Russian Army's T-90Ms."},
	# ---------------------------------------------------------------- Rebels: air
	"r_aviation": {"name": "Armed Helicopters", "cost": 160, "time": 40.0, "teams": [1], "branch": "air", "col": 0, "tier": 2,
		"unlocks": ["orca_armed"],
		"desc": "Utility helicopters with a minigun in the door and rockets on the skids."},
	"r_attack_aviation": {"name": "CSAT Attack Aviation", "cost": 280, "time": 55.0, "teams": [1], "branch": "air", "col": 1, "tier": 2, "requires": "r_aviation",
		"unlocks": ["kajman"],
		"desc": "CSAT's heavy attack helicopter, flown by its own crews."},
	"r_uav": {"name": "Drone Programme", "cost": 160, "time": 40.0, "teams": [1], "branch": "air", "col": 1, "tier": 3, "requires": "r_aviation",
		"unlocks": ["fenghuang_uav"],
		"desc": "Armed drones from CSAT's factories, flown from a shed behind the lines."},
	# ---------------------------------------------------------------- Rebels: sea
	"r_gunboats": {"name": "Gunboats", "cost": 120, "time": 30.0, "teams": [1], "branch": "sea", "col": 0, "tier": 2,
		"unlocks": ["gun_trawler"],
		"desc": "Fishing boats with anti-aircraft cannon bolted to the deck."},
	"r_navy": {"name": "CSAT Riverine Craft", "cost": 200, "time": 45.0, "teams": [1], "branch": "sea", "col": 1, "tier": 3, "requires": "r_gunboats",
		"unlocks": ["speedboat_hmg"],
		"desc": "CSAT's armoured riverine craft: a grenade launcher, a heavy machine gun and a squad aboard."},
	"r_torpedo": {"name": "CSAT Torpedo Boats", "cost": 200, "time": 45.0, "teams": [1], "branch": "sea", "col": 1, "tier": 2, "requires": "r_gunboats",
		"unlocks": ["torpedo_boat_csat"],
		"desc": "CSAT's fast torpedo boats, four torpedoes each: one hit sinks a patrol ship, three a cruiser."},
	"r_cruisers": {"name": "CSAT Surface Fleet", "cost": 320, "time": 70.0, "teams": [1], "branch": "sea", "col": 2, "tier": 3, "requires": "r_navy",
		"unlocks": ["cruiser_csat"],
		"desc": "A CSAT missile cruiser: twin 130 mm guns that shell the shore, missiles for anything flying, 30 mm guns against rockets, and torpedoes."},
	"r_battleships": {"name": "CSAT Battleship", "cost": 480, "time": 100.0, "teams": [1], "branch": "sea", "col": 2, "tier": 4, "requires": "r_cruisers",
		"unlocks": ["battleship_csat"],
		"desc": "CSAT's battleship: nine 406 mm guns that flatten anything spotted 380 m inland."},
	# ---------------------------------------------------------------- the last step: special weapons
	"c_nuke": {"name": "Nuclear Release", "cost": 600, "time": 120.0, "teams": [0], "branch": "land", "col": 2, "tier": 4, "requires": "c_armour",
		"unlocks": ["nuke"],
		"desc": "Release authority for one low-yield nuclear warhead at a time: a tactical strike called like any other, at a price, every fifteen minutes."},
	"r_nuke": {"name": "CSAT Special Weapons", "cost": 600, "time": 120.0, "teams": [1], "branch": "land", "col": 2, "tier": 4, "requires": "r_armour",
		"unlocks": ["csat_nuke"],
		"desc": "CSAT sends a special weapons detachment with a low-yield warhead: a tactical nuclear strike on call, at a price, every fifteen minutes."},
}

## team -> {item: the step of the tree that unlocks it}; filled on first use.
var _unlocks := [{}, {}]


## The research that unlocks `item` for `team` ("" if it's there from the start).
func unlocked_by(team: int, item: String) -> String:
	if team < 0 or team > 1:
		return ""
	if (_unlocks[0] as Dictionary).is_empty() and (_unlocks[1] as Dictionary).is_empty():
		for k: Variant in UPGRADES:
			for t: Variant in UPGRADES[k].teams:
				for it: Variant in UPGRADES[k].get("unlocks", []):
					_unlocks[int(t)][String(it)] = k
	return String((_unlocks[team] as Dictionary).get(item, ""))


## What a step of the tree needs researched first ([] if nothing).
func requires_of(key: String) -> Array:
	var r: Variant = UPGRADES.get(key, {}).get("requires", [])
	if r is String:
		return [r]
	return r as Array


## The name of what `team` must still research before it may build `item`
## ("" if it may), given what it has researched (`have`, upgrade keys).
func locked_by(team: int, item: String, have: Array) -> String:
	var k := unlocked_by(team, item)
	if k == "" or k in have:
		return ""
	return String(UPGRADES[k].name)


func yaw_of(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func dir_of(yaw: float) -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## The middle value of a list of numbers (an Array or a packed float array),
## 0 for none: the upper middle when there are two.
func median(a: Variant) -> float:
	if a.is_empty():
		return 0.0
	var s: Variant = a.duplicate()
	s.sort()
	return float(s[s.size() >> 1])


func grid_ref(p: Vector3) -> String:
	var col := clampi(int((p.x + MAP_HALF) / MapDims.CELL), 0, MapDims.GRID - 1)
	var row := clampi(int((p.z + MAP_HALF) / MapDims.CELL), 0, MapDims.GRID - 1)
	return "%s%d" % ["ABCDEFGHIJKLMNOP"[col], row + 1]


func compass(from: Vector3, to: Vector3) -> String:
	var d := to - from
	var a := rad_to_deg(atan2(d.x, -d.z))
	var dirs := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return dirs[posmod(int(round(a / 45.0)), 8)]


func _axes(r: float) -> Array:
	return [Vector2(cos(r), -sin(r)), Vector2(sin(r), cos(r))]


## Separating-axis test for two oriented rectangles on the ground plane (x,z).
func obb_overlap(c1: Vector2, h1: Vector2, r1: float, c2: Vector2, h2: Vector2, r2: float) -> bool:
	var a1 := _axes(r1)
	var a2 := _axes(r2)
	var d := c2 - c1
	for ax: Variant in [a1[0], a1[1], a2[0], a2[1]]:
		var p1: float = h1.x * absf(a1[0].dot(ax)) + h1.y * absf(a1[1].dot(ax))
		var p2: float = h2.x * absf(a2[0].dot(ax)) + h2.y * absf(a2[1].dot(ax))
		if absf(d.dot(ax)) > p1 + p2:
			return false
	return true


## How far two oriented rectangles overlap: the least they'd have to move
## apart along any of their axes to come clear (0 or less: they don't touch).
func obb_depth(c1: Vector2, h1: Vector2, r1: float, c2: Vector2, h2: Vector2, r2: float) -> float:
	var a1 := _axes(r1)
	var a2 := _axes(r2)
	var d := c2 - c1
	var least := INF
	for ax: Vector2 in [a1[0], a1[1], a2[0], a2[1]]:
		var p1: float = h1.x * absf(a1[0].dot(ax)) + h1.y * absf(a1[1].dot(ax))
		var p2: float = h2.x * absf(a2[0].dot(ax)) + h2.y * absf(a2[1].dot(ax))
		least = minf(least, p1 + p2 - absf(d.dot(ax)))
	return least


func point_in_obb(p: Vector2, c: Vector2, h: Vector2, r: float) -> bool:
	var a := _axes(r)
	var d := p - c
	return absf(d.dot(a[0])) <= h.x and absf(d.dot(a[1])) <= h.y


func in_map(p: Vector3, margin := 4.0) -> bool:
	return absf(p.x) < MAP_HALF - margin and absf(p.z) < MAP_HALF - margin


func dist_point_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func seg_sphere(a: Vector3, b: Vector3, c: Vector3, r: float) -> bool:
	return dist_point_segment(c, a, b) < r


func item_name(key: String) -> String:
	if SQUADS.has(key):
		return SQUADS[key].name
	if VEHICLES.has(key):
		return VEHICLES[key].name
	if BUILDINGS.has(key):
		return BUILDINGS[key].name
	if UPGRADES.has(key):
		return UPGRADES[key].name
	if SUPPORT.has(key):
		return SUPPORT[key].name
	return key
