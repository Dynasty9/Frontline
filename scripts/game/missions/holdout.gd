class_name Holdout
extends RefCounted
## Holdout: a defence against waves. One side holds an HQ at the south end of
## a small valley, and three outposts out on the lanes that run up to it; the
## other comes down those lanes in waves, each bigger than the last, until
## twelve have been beaten off (or, in the endless run, until the HQ falls).
## It is played from either side: as the Coalition, holding FOB Bastion
## against the Rebels' cells, technicals and old tanks; or as the Rebels,
## holding the Redoubt against the Coalition's rifle squads, IFVs and tanks.
## Each side brings its own men, walls, guns, fire support and offers.
##
## There is nothing to capture and no supply road: supply comes in for every
## wave held, for every enemy taken down and in the drops that come in
## mid-fight, and it pays for squads from the Barracks beside the HQ, for
## wire, mines, walls and gun nests, and for the fire support on call.
## Between waves the players pick one of three offers - men, kit, or a new
## kind of fire support - so every run builds a different force. Every third
## wave is led by a named enemy (a boss), and from the second on something
## happens on the battlefield besides: shelling, a drone swarm, a strafing
## run, paratroopers behind the outposts.
##
## A run is played at one of five levels (HoldoutPerks.LEVELS: how big the
## waves are, the supply, how tough the named enemies) and with the perks the
## host has bought between runs (HoldoutPerks.PERKS), both from the battle's
## settings. With more players on the side the waves grow to match.
##
## Losing an outpost costs what it gives (its gun, its first aid, its unit cap
## and its pay) but not the run, and it can be taken back; losing the HQ ends
## it. Run by MissionDirector like any mission, so it plays in co-op too: the
## players share the force and the supply, and any of them can make the pick.
##
## Its ground is laid by hand on the small arena (ground), so it loads in a
## moment.

const HQ := Vector3(0, 0, 190)
const BARRACKS := Vector3(-26, 0, 198)
const NORTH := Vector3(0, 0, -1)
## The lanes, enemy end first, each through its outpost to the HQ.
const LANES := [
	[Vector3(-170, 0, -250), Vector3(-182, 0, -150), Vector3(-166, 0, -60), Vector3(-150, 0, 20), Vector3(-132, 0, 96), Vector3(-72, 0, 156), Vector3(-14, 0, 184)],
	[Vector3(0, 0, -250), Vector3(8, 0, -160), Vector3(-4, 0, -60), Vector3(0, 0, 20), Vector3(4, 0, 110), Vector3(0, 0, 176)],
	[Vector3(170, 0, -250), Vector3(180, 0, -150), Vector3(166, 0, -60), Vector3(150, 0, 20), Vector3(132, 0, 96), Vector3(72, 0, 156), Vector3(14, 0, 184)],
]
const LANE_NAMES := ["West", "Centre", "East"]
## The premade place it's fought over (PremadeMap).
const MAP := "ostrevo_bend"
## The outposts, a little off each lane.
const OUTPOSTS := [Vector3(-134, 0, 40), Vector3(18, 0, 44), Vector3(134, 0, 40)]
const OUTPOST_LABELS := ["W", "C", "E"]
## Where each lane's waves come on (the north edge), and the points they march
## by on the way to its outpost (then the HQ).
const ENTRIES := [Vector3(-170, 0, -236), Vector3(0, 0, -236), Vector3(170, 0, -236)]
const MARCH := [[Vector3(-180, 0, -140), Vector3(-160, 0, -50)], [Vector3(6, 0, -150), Vector3(-2, 0, -40)], [Vector3(178, 0, -140), Vector3(160, 0, -50)]]

const WAVES := 12
const FIRST_BREAK := 75.0  # s to dig in before the first wave
const BREAK := 50.0  # s between waves
const WAVE_CAP := 240.0  # s a wave is fought before the next comes anyway (plus 5 s a wave)
const HEAL := 1.5  # hp a second for a man at a held outpost or the HQ, out of a fight
const ESCAPE_Z := -215.0  # a routed enemy who gets back this far has gone home
const COOP := 0.4  # each player on the side past the first: this much bigger a wave

## The defending side's way of doing it, by team: what its HQ and outposts are
## called, who speaks on the net, the force it starts with, its walls and its
## gunners, what the autopilot trains, the steps that clear its factory for
## carriers and tanks, and the fire support of the Fire Plan perk.
const SIDES := [
	{"hq": "FOB Bastion", "short": "Bastion", "outposts": ["Kestrel", "Anvil", "Harrow"], "voice": "Overlord", "enemy": "Rebels",
		"start": ["rifle_squad", "rifle_squad", "mg_team", "at_team"], "builders": "engineer_team", "extra": "rifle_squad",
		"wall": "hesco", "gunner": "mg_gunner", "train": ["rifle_squad", "at_team"], "mech": "c_mech", "fire_plan": "artillery"},
	{"hq": "the Redoubt", "short": "Redoubt", "outposts": ["Olive", "Cistern", "Saltpan"], "voice": "Watchman", "enemy": "Coalition",
		"start": ["fighter_cell", "fighter_cell", "pkm_team", "rpg_team"], "builders": "digger_team", "extra": "fighter_cell",
		"wall": "barricade", "gunner": "pkm", "train": ["fighter_cell", "rpg_team"], "mech": "r_advisers", "fire_plan": "barrage"},
]

## The attacking side, by team: what a wave is bought from (points, the first
## wave it comes in, what it is; a carrier comes with its section aboard),
## the squad that makes up the bulk of it, the named enemies who lead every
## third wave in turn (the endless run goes round again, tougher each time),
## and what it calls in on the battlefield besides.
const FOES := [
	{"infantry": "rifle_squad", "flank": ["engineer_team", "rifle_squad"], "drones": "",
		"buy": [
			{"k": "rifle_squad", "pts": 4, "from": 1},
			{"k": "mg_team", "pts": 2, "from": 1},
			{"k": "at_team", "pts": 2, "from": 2},
			{"k": "engineer_team", "pts": 2, "from": 3},
			{"k": "mortar_team", "pts": 3, "from": 4},
			{"k": "humvee", "pts": 5, "from": 3, "veh": true},
			{"k": "ifv", "pts": 9, "from": 5, "veh": true},
			{"k": "tank", "pts": 12, "from": 8, "veh": true},
		],
		"bosses": [
			{"name": "Reaper", "veh": "humvee", "hp": 4.0, "what": "the lead Humvee", "escort": ["humvee", "rifle_squad", "rifle_squad"],
				"radio": "A Humvee they call Reaper is leading a column down %s lane, up-armoured. Rockets on it before it reaches the wire."},
			{"name": "Juggernaut", "veh": "tank", "hp": 2.5, "what": "the tank", "escort": ["ifv", "rifle_squad", "at_team"],
				"radio": "Their tank, the one they call Juggernaut, is on %s lane with an IFV behind it. Every RPG you have."},
			{"name": "Hydra", "veh": "ifv", "hp": 3.0, "what": "the command IFV", "escort": ["humvee", "rifle_squad", "mg_team"], "drop": true,
				"radio": "Their command IFV, Hydra, is on %s lane, and there's a tiltrotor coming. Expect paratroopers."},
			{"name": "Steel Rain", "veh": "tank", "hp": 2.0, "what": "the armoured column", "pair": true, "escort": ["ifv", "ifv", "rifle_squad"],
				"radio": "This is the big one. Two tanks and their carriers, Steel Rain, on %s lane. Everything we have."},
		],
		"fires": {"shells": "artillery", "heavy": "gryphon", "strafe": "buzzard", "desant": "blackfish_drop", "drones": "greyhawk"}},
	{"infantry": "fighter_cell", "flank": ["digger_team", "fighter_cell"], "drones": "fpv_team",
		"buy": [
			{"k": "fighter_cell", "pts": 4, "from": 1},
			{"k": "pkm_team", "pts": 2, "from": 1},
			{"k": "rpg_team", "pts": 2, "from": 2},
			{"k": "digger_team", "pts": 2, "from": 3},
			{"k": "r_mortar_team", "pts": 3, "from": 4},
			{"k": "fpv_team", "pts": 4, "from": 5},
			{"k": "technical", "pts": 5, "from": 3, "veh": true},
			{"k": "btr", "pts": 9, "from": 5, "veh": true},
			{"k": "aa_tech", "pts": 6, "from": 6, "veh": true},
			{"k": "old_tank", "pts": 12, "from": 8, "veh": true},
		],
		"bosses": [
			{"name": "Hammer", "veh": "aa_tech", "hp": 3.0, "what": "the gun truck", "escort": ["technical", "fighter_cell", "fighter_cell"],
				"radio": "Their twin-23 they call Hammer is coming down %s lane with an escort. Kill it before it reaches the wire."},
			{"name": "Ox", "veh": "old_tank", "hp": 2.5, "what": "the tank", "escort": ["btr", "fighter_cell", "rpg_team"],
				"radio": "A tank they call the Ox, uparmoured, leading a BTR down %s lane. Get your AT teams on it."},
			{"name": "Grinder", "veh": "btr", "hp": 3.0, "what": "the command BTR", "escort": ["technical", "fighter_cell", "pkm_team"], "drop": true,
				"radio": "Their command BTR, Grinder, is on %s lane, and there's a transport inbound. Expect paratroopers."},
			{"name": "Iron Column", "veh": "old_tank", "hp": 2.0, "what": "the armoured column", "pair": true, "escort": ["btr", "btr", "fighter_cell"],
				"radio": "This is the big one. Two tanks and their carriers, the Iron Column, on %s lane. Everything you have."},
		],
		"fires": {"shells": "mortars", "heavy": "barrage", "strafe": "neophron", "desant": "xian_drop", "drones": ""}},
]

## The offers between waves, by the defending team. kind: unit (men or
## vehicles at the HQ), kit (a standing improvement), fires (a kind of
## support on call from now on, paid from supply each time) or supply. from:
## the first wave after which it can be offered; once: taken, it's not
## offered again; needs: another offer taken first; factory: a Factory goes
## up by the HQ, cleared for the side's carriers.
const CARDS := [
	[
		{"id": "rifles", "kind": "unit", "title": "Rifle Squad", "text": "Four riflemen and a medic report to the HQ.", "squads": ["rifle_squad"]},
		{"id": "guns", "kind": "unit", "title": "Gun Group", "text": "Two MG teams to pin the lanes.", "squads": ["mg_team", "mg_team"]},
		{"id": "hunters", "kind": "unit", "title": "Tank Hunters", "text": "Two AT teams with four rockets a man.", "squads": ["at_team", "at_team"], "from": 2},
		{"id": "pioneers", "kind": "unit", "title": "Pioneers", "text": "An engineer team, and 150 supply for their works.", "squads": ["engineer_team"], "supply": 150},
		{"id": "tubes", "kind": "unit", "title": "Mortar Section", "text": "Two mortar teams to shell the lanes.", "squads": ["mortar_team", "mortar_team"], "from": 2},
		{"id": "scout_car", "kind": "unit", "title": "Scout Car", "text": "A Humvee with a .50 cal on the roof.", "vehicles": ["humvee"], "from": 2},
		{"id": "mech", "kind": "unit", "title": "Mechanised Section", "text": "An IFV with its fire team aboard.", "vehicles": ["ifv"], "from": 4},
		{"id": "armour", "kind": "unit", "title": "Armour", "text": "A battle tank, crewed and ready.", "vehicles": ["tank"], "from": 6},
		{"id": "armor", "kind": "kit", "title": "Body Armor", "text": "+20% health for every soldier.", "upgrade": "armor", "once": true},
		{"id": "grenades", "kind": "kit", "title": "Grenade Pouches", "text": "+1 frag grenade for every soldier.", "upgrade": "grenades", "once": true},
		{"id": "medicine", "kind": "kit", "title": "Field Medicine", "text": "Patch up and bleed out 50% slower.", "upgrade": "medicine", "once": true, "needs": "armor"},
		{"id": "optics", "kind": "kit", "title": "Optics", "text": "+15% accuracy.", "upgrade": "optics", "once": true, "needs": "grenades"},
		{"id": "pay", "kind": "kit", "title": "Supply Line", "text": "+30% supply for every wave held.", "once": true},
		{"id": "bounty", "kind": "kit", "title": "Bounty", "text": "+3 supply for every enemy taken down.", "once": true},
		{"id": "aid", "kind": "kit", "title": "Aid Stations", "text": "Men heal twice as fast at the HQ and the outposts.", "once": true},
		{"id": "airbridge", "kind": "kit", "title": "Air Bridge", "text": "Two supply drops a wave instead of one.", "once": true, "from": 2},
		{"id": "motor_pool", "kind": "kit", "title": "Motor Pool", "text": "A factory goes up beside the HQ, cleared to build Humvees and IFVs.", "once": true, "from": 3, "factory": true},
		{"id": "heavy_armour", "kind": "kit", "title": "Armoured Warfare", "text": "The factory may build battle tanks.", "upgrade": "c_armour", "once": true, "needs": "motor_pool"},
		{"id": "artillery", "kind": "fires", "title": "155 mm Artillery", "text": "A battery on call: a heavy barrage on any spot.", "support": "artillery", "once": true},
		{"id": "buzzard", "kind": "fires", "title": "Strafing Run", "text": "An A-143 Buzzard strafes a line you draw.", "support": "buzzard", "once": true},
		{"id": "gryphon", "kind": "fires", "title": "Precision Strike", "text": "An A-149 Gryphon drops on a line you draw.", "support": "gryphon", "once": true, "from": 2},
		{"id": "a10", "kind": "fires", "title": "Gun Run", "text": "An A-10's cannon down a lane: death to armour.", "support": "a10", "once": true, "from": 4},
		{"id": "greyhawk", "kind": "fires", "title": "Armed Drone", "text": "An MQ-4A Greyhawk circles and fires on what it sees.", "support": "greyhawk", "once": true, "from": 3},
		{"id": "airborne", "kind": "fires", "title": "Airborne Drop", "text": "A Blackfish drops a section of paratroopers where you need them.", "support": "blackfish_drop", "once": true, "from": 5},
		{"id": "cache", "kind": "supply", "title": "Supply Cache", "text": "+300 supply now."},
	],
	[
		{"id": "fighters", "kind": "unit", "title": "Fighter Cell", "text": "Five fighters and a medic come up to the Redoubt.", "squads": ["fighter_cell"]},
		{"id": "guns", "kind": "unit", "title": "PKM Teams", "text": "Two machine-gun teams to sweep the lanes.", "squads": ["pkm_team", "pkm_team"]},
		{"id": "hunters", "kind": "unit", "title": "RPG Teams", "text": "Two RPG teams with four rockets a man.", "squads": ["rpg_team", "rpg_team"], "from": 2},
		{"id": "diggers", "kind": "unit", "title": "Diggers", "text": "A digger team, and 150 supply for their works.", "squads": ["digger_team"], "supply": 150},
		{"id": "tubes", "kind": "unit", "title": "Mortar Teams", "text": "Two mortar teams to shell the lanes.", "squads": ["r_mortar_team", "r_mortar_team"], "from": 2},
		{"id": "drones", "kind": "unit", "title": "Drone Teams", "text": "Two FPV teams: kamikaze drones into men and armour.", "squads": ["fpv_team", "fpv_team"], "from": 3},
		{"id": "technical", "kind": "unit", "title": "Technical", "text": "A pickup with a heavy machine gun in the bed.", "vehicles": ["technical"], "from": 2},
		{"id": "carrier", "kind": "unit", "title": "Armoured Carrier", "text": "A BTR with its cell aboard.", "vehicles": ["btr"], "from": 4},
		{"id": "old_tank", "kind": "unit", "title": "Old Tank", "text": "A tank off the low-loader, crewed and fuelled.", "vehicles": ["old_tank"], "from": 6},
		{"id": "armor", "kind": "kit", "title": "Body Armor", "text": "+20% health for every fighter.", "upgrade": "armor", "once": true},
		{"id": "grenades", "kind": "kit", "title": "Grenade Pouches", "text": "+1 frag grenade for every fighter.", "upgrade": "grenades", "once": true},
		{"id": "medicine", "kind": "kit", "title": "Field Medicine", "text": "Patch up and bleed out 50% slower.", "upgrade": "medicine", "once": true, "needs": "armor"},
		{"id": "optics", "kind": "kit", "title": "Optics", "text": "+15% accuracy.", "upgrade": "optics", "once": true, "needs": "grenades"},
		{"id": "warheads", "kind": "kit", "title": "FPV Warheads", "text": "+50% drone damage.", "upgrade": "warheads", "once": true, "needs": "optics"},
		{"id": "pay", "kind": "kit", "title": "Tithe", "text": "+30% supply for every wave held.", "once": true},
		{"id": "bounty", "kind": "kit", "title": "Spoils", "text": "+3 supply for every enemy taken down.", "once": true},
		{"id": "aid", "kind": "kit", "title": "Aid Posts", "text": "Men heal twice as fast at the Redoubt and the outposts.", "once": true},
		{"id": "airbridge", "kind": "kit", "title": "Second Smuggler", "text": "Two supply drops a wave instead of one.", "once": true, "from": 2},
		{"id": "motor_pool", "kind": "kit", "title": "Workshop", "text": "A workshop goes up beside the Redoubt, cleared to build technicals and BTRs.", "once": true, "from": 3, "factory": true},
		{"id": "heavy_armour", "kind": "kit", "title": "Armour Shipments", "text": "The workshop may build tanks.", "upgrade": "r_armour", "once": true, "needs": "motor_pool"},
		{"id": "mortars", "kind": "fires", "title": "Mortar Battery", "text": "Off-map mortars on call: twelve rounds on any spot.", "support": "mortars", "once": true},
		{"id": "barrage", "kind": "fires", "title": "Rocket Barrage", "text": "Sixteen rockets from launchers up the valley.", "support": "barrage", "once": true, "from": 2},
		{"id": "neophron", "kind": "fires", "title": "Strafing Run", "text": "A To-199 Neophron walks its 30 mm along a line you draw.", "support": "neophron", "once": true},
		{"id": "shikra", "kind": "fires", "title": "Bomb Run", "text": "A To-201 Shikra drops three bombs on a line you draw.", "support": "shikra", "once": true, "from": 3},
		{"id": "xian", "kind": "fires", "title": "Gunship", "text": "A Y-32 Xi'an circles and rakes the spot with cannon and rockets.", "support": "xian", "once": true, "from": 5},
		{"id": "desant", "kind": "fires", "title": "Desant Drop", "text": "A Xi'an drops a cell of parachutists where you need them.", "support": "xian_drop", "once": true, "from": 5},
		{"id": "cache", "kind": "supply", "title": "Arms Cache", "text": "+300 supply now."},
	],
]

var ctx := {}
var rng := RandomNumberGenerator.new()
var endless := false
var kit: Dictionary = SIDES[0]  # the defending side's (SIDES)
var atk: Dictionary = FOES[1]  # the attacking side's (FOES)
var level := HoldoutPerks.DEFAULT_LEVEL
var lv: Dictionary = HoldoutPerks.LEVELS[HoldoutPerks.DEFAULT_LEVEL]
var perks: Array = []  # the host's perks (HoldoutPerks)
var players := 1  # humans on the side
var wave := 0  # the wave being fought, or the last one fought (0 before the first)
var phase := "break"  # "break" (between waves) or "fight"
var phase_end := 0.0  # world time the break ends (or the wave runs out of time)
var phase_len := 0.0  # how long this break is (the HUD drains a bar over it)
var cards: Array = []  # the offers on the table (empty: none, or taken)
var taken := {}  # card id -> how often
var kills := 0
var bosses_down := 0
var redraws := 0  # redraws left this break (the Staff Work perk)
var hq: Structure
var outposts: Array = []  # [{"fob", "nests", "gunners", "name", "label", "lane", "held"}]
var _units: Array = []  # the enemy's units in the field: {"sq" or "v", "lane", "wp", "t", "issued"}
var _foes := {}  # eid -> true: every enemy man and vehicle the waves have sent (out of it: dead, taken, gone home)
var _pending := 0  # enemy groups still to come on this wave
var _drops: Array = []  # [objective id, until]
var _drop_n := 0
var _tick_t := 0.0
var _drive_t := 0.0
var _boss_n := 0
var _boss: Dictionary = {}  # the named enemy out now: {"name", "eids"}
var _next: Dictionary = {}  # the next wave, planned when the break begins (its intel shows)
var _lanes_now: Array = []  # the lanes this wave comes down (their names)
var _wave_t := 0.0  # when the wave began
var _ready_for := {}  # (autopilot) squad sid -> where it was sent to hold


## The ground, laid with the HQ and the outposts on the south end for the
## defending side `side`, the enemy's way in at the north.
static func ground(mg: MapGen, side: int) -> void:
	var w := mg.world
	var r := w.rules
	var h := MapDims.HALF
	var foe := 1 - side
	var kd: Dictionary = SIDES[side]
	var dd := mg._spawn("depot", Vector3(0, 0, h - 14.0), 0.0, side)
	var df := mg._spawn("depot", Vector3(0, 0, -(h - 14.0)), PI, foe)
	r.depots = [dd, df] if side == 0 else [df, dd]
	# the HQ, and the barracks beside it: the only base there is
	var f0 := mg._spawn("fob", HQ, 0.0, side, {"sname": String(kd.short), "supply": 0.0})
	r.register_start_fob(f0)
	f0.set_meta("hq", true)
	var f1 := mg._spawn("fob", Vector3(-200, 0, -(h - 34.0)), PI, foe, {"sname": r.next_fob_name(foe), "supply": 0.0})
	r.register_start_fob(f1)
	for st: Structure in [dd, df, f0, f1]:
		st.seen_mask = 3
	mg._spawn("barracks", BARRACKS, 0.0, side)
	# the lanes
	var roads := []
	for lane: Array in LANES:
		roads.append(mg._smooth(lane))
	w.roads[2] = roads
	w._rebuild_roads()
	# the place itself: Ostrevo Bend (maps/ostrevo_bend.json), its river across
	# the lanes between the outposts and the town, each lane over it on a
	# bridge of its own, and its hills and woods (PremadeGround.dress)
	var sites := [[HQ, 70.0], [Vector3(0, 0, h - 14.0), 40.0], [Vector3(0, 0, -(h - 14.0)), 40.0]]
	for c: Vector3 in OUTPOSTS:
		sites.append([c, 36.0])
	sites.append([Vector3(0, 0, -70), 44.0])
	PremadeGround.dress(mg, PremadeMap.find(MAP), ["arch", "bridge", "bailey"], sites)
	# the outposts: a small FOB each, a gun nest looking up the lane behind
	# the side's own walls, and a lookout tower
	var wall := String(kd.wall)
	for i: int in OUTPOSTS.size():
		var c: Vector3 = OUTPOSTS[i]
		var fb := mg._spawn("fob", c, 0.0, side, {"sname": String(kd.outposts[i]), "supply": 0.0})
		r.register_start_fob(fb)
		fb.seen_mask = 3
		mg._spawn("mg_nest", c + Vector3(0, 0, -14), Defs.yaw_of(NORTH), side)
		mg._spawn(wall, c + Vector3(-7, 0, -12), 0.0, side)
		mg._spawn(wall, c + Vector3(7, 0, -12), 0.0, side)
		mg._spawn("sandbags", c + Vector3(-11, 0, -9), PI * 0.25, side)
		mg._spawn("sandbags", c + Vector3(11, 0, -9), -PI * 0.25, side)
		mg._spawn("watchtower", c + Vector3(-10, 0, 9), 0.0, side)
	# a village astride the centre lane, a farm on the west lane and woods on
	# the east: cover for whoever's coming down them
	var vil := Vector3(0, 0, -70)
	for hp: Array in [[Vector3(-16, 0, -8), 0.0], [Vector3(16, 0, -12), PI * 0.5], [Vector3(-15, 0, 12), 0.0], [Vector3(16, 0, 10), PI * 0.5], [Vector3(-14, 0, -28), 0.0], [Vector3(15, 0, 30), 0.0]]:
		var at: Vector3 = hp[0]
		mg._house(vil + at, 8.0, 6.0, float(hp[1]), 1.0, false, 0.15)
	w.key_points.append({"pos": vil, "kind": "village"})
	mg._house(Vector3(-196, 0, -96), 9.0, 7.0, 0.0, 1.0, true, 0.2, [], true)
	mg._house(Vector3(-140, 0, -104), 8.0, 6.0, PI * 0.5, 1.0, false, 0.3)
	mg._spawn("low_wall", Vector3(-166, 0, -118), 0.0, -1, {"size": Vector3(26, 0.9, 0.5)})
	for wc: Vector3 in [Vector3(150, 0, -100), Vector3(200, 0, -30), Vector3(118, 0, -150), Vector3(-205, 0, 10)]:
		mg._woods(wc, 14)
	# field walls between the lanes, and two houses by the HQ to garrison
	for row: Array in [[Vector3(-80, 0, -30), 0.0], [Vector3(78, 0, -24), 0.0], [Vector3(-74, 0, 70), PI * 0.5], [Vector3(76, 0, 64), PI * 0.5], [Vector3(-40, 0, -150), 0.0], [Vector3(46, 0, -140), 0.0]]:
		var c2: Vector3 = row[0]
		var dir := Defs.dir_of(float(row[1]))
		for k: int in 5:
			mg._try("low_wall", c2 + dir * (k - 2) * 4.0, float(row[1]), -1, {"size": Vector3(4.0, 1.0, 0.5)})
	mg._house(Vector3(-52, 0, 142), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	mg._house(Vector3(54, 0, 140), 8.0, 6.0, 0.0, 1.0, false, 0.0)
	for i: int in 70:
		var p := Vector3(mg.rng.randf_range(-h + 20.0, h - 20.0), 0, mg.rng.randf_range(-h + 30.0, h - 40.0))
		if _near_lane(p, 16.0) or Defs.flat(p - HQ).length() < 60.0:
			continue
		mg._try("tree", p, mg.rng.randf_range(0.0, TAU), -1)
	# and the country round it farmed, last, round all of that
	PremadeGround.farm(mg, PremadeMap.find(MAP), sites)
	r.rebuild_network(0)
	r.rebuild_network(1)


static func _near_lane(p: Vector3, r: float) -> bool:
	for c: Vector3 in OUTPOSTS:
		if Defs.flat(p - c).length() < 30.0:
			return true
	for lane: Array in LANES:
		for i: int in lane.size() - 1:
			var a: Vector3 = lane[i]
			var b: Vector3 = lane[i + 1]
			var ab := Defs.flat(b - a)
			var t := clampf(Defs.flat(p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
			if Defs.flat(p - (a + ab * t)).length() < r:
				return true
	return false


# --- setting it up ----------------------------------------------------------------------

func setup(d: MissionDirector) -> void:
	var w := d.world
	endless = bool(d.def.get("endless", false))
	kit = SIDES[d.side]
	atk = FOES[d.foe]
	level = clampi(int(w.settings.get("holdout_level", HoldoutPerks.DEFAULT_LEVEL)), 0, HoldoutPerks.LEVELS.size() - 1)
	lv = HoldoutPerks.LEVELS[level]
	var pk: Variant = w.settings.get("holdout_perks", [])
	perks = (pk as Array).duplicate() if pk is Array else []
	players = maxi(1, d.owners.filter(func(o: int) -> bool: return o > 0).size())
	rng.seed = w.rng.randi()
	d.focus = HQ + NORTH * 40.0
	d.focus_yaw = Defs.yaw_of(NORTH)
	for st: Structure in w.structures:
		if st.team == d.side and st.skind == StructureKind.FOB and st.has_meta("hq"):
			hq = st
	hq.supply = float(lv.supply) + (150.0 if has_perk("supply") else 0.0)
	hq.net_dirty = true
	# the outposts, each with its gunner (the side's own: nobody need command
	# him) and the men who hold it till the players send their own
	for i: int in OUTPOSTS.size():
		var c: Vector3 = OUTPOSTS[i]
		var op := {"name": String(kit.outposts[i]), "label": OUTPOST_LABELS[i], "lane": i, "held": true, "fob": null, "nests": [], "gunners": []}
		for st: Structure in w.structures:
			if st.skind == StructureKind.FOB and Defs.flat(st.position - c).length() < 2.0:
				op.fob = st
			elif st.skind == StructureKind.MG_NEST and Defs.flat(st.position - (c + Vector3(0, 0, -14))).length() < 2.0:
				(op.nests as Array).append(st)
		outposts.append(op)
	_fortify(d)
	for op: Dictionary in outposts:
		_man_nests(d, op)
	# the force: the side's start, its builders by the HQ (and one more with
	# the perk)
	var force: Array = (kit.start as Array).duplicate()
	if has_perk("extra"):
		force.append(String(kit.extra))
	var at := HQ + NORTH * 22.0
	for k: int in force.size():
		var x := (k - (force.size() - 1) * 0.5) * 9.0
		var row := 0.0 if k % 2 == 0 else 8.0
		d.squad(String(force[k]), at + Vector3(x, 0, row), at + Vector3(x, 0, row - 6.0))
	d.squad(String(kit.builders), HQ + Vector3(18, 0, 6), HQ + Vector3(18, 0, 0))
	if has_perk("motor"):
		_factory(d)
	if has_perk("fire_plan"):
		_on_call(d, String(kit.fire_plan))
	# the objectives: the HQ, the outposts, and the wave
	d.add("hq", "Hold %s" % _hq_name(true), "do", {"pos": HQ, "r": 22.0, "label": "H"})
	for op: Dictionary in outposts:
		d.add("op_" + String(op.label), "Keep Outpost %s (%s lane)" % [op.name, LANE_NAMES[int(op.lane)]], "do",
			{"pos": (op.fob as Structure).position, "r": 20.0, "optional": true, "label": op.label, "ptext": "held"})
	d.start("hq")
	for op: Dictionary in outposts:
		d.start("op_" + String(op.label))
	ctx["hq"] = hq
	if d.side == 0:
		_say(d, "Bastion, Overlord. They're massing up the valley. Dig in: wire, mines and guns on the lanes. First wave in a little over a minute.", HQ)
		d.after(4.0, func() -> void: _say(d, "Three lanes, an outpost on each. Lose an outpost and you lose its gun and its pay. Lose Bastion and it's over."))
		d.after(9.0, func() -> void: _say(d, "Every wave you hold pays supply. Spend it: squads from the Barracks beside Bastion, wire, mines and gun nests from your engineers.", BARRACKS))
	else:
		_say(d, "Brothers, the Coalition is forming up at the head of the valley. Barricades, mines and guns on the lanes. They come in a little over a minute.", HQ)
		d.after(4.0, func() -> void: _say(d, "Three lanes, an outpost on each. An outpost lost is its gun and its pay lost. If the Redoubt falls, we all do."))
		d.after(9.0, func() -> void: _say(d, "Every wave we hold brings supply. Spend it: fighters from the barracks beside the Redoubt, barricades, mines and gun nests from the diggers.", BARRACKS))
	if level != HoldoutPerks.DEFAULT_LEVEL:
		w.send_msg(d.side, "info", "Difficulty: %s. %s" % [String(lv.name), String(lv.text)], null)
	# and a first pick before the first wave
	_begin_break(d, FIRST_BREAK, true)


func has_perk(id: String) -> bool:
	return id in perks


func _say(d: MissionDirector, text: String, ping: Variant = null) -> void:
	d.radio("%s: %s" % [String(kit.voice), text], ping)


## "FOB Bastion" or "the Redoubt" (capitalised to start a sentence).
func _hq_name(start := false) -> String:
	var n := String(kit.hq)
	return n.capitalize() if start and n.begins_with("the ") else n


## What the Fortification perks put round the outposts before the first wave:
## wire across the front of each and a minefield out on its lane; a heavy
## machine-gun nest beside the GPMG; and the bases themselves made tougher.
func _fortify(d: MissionDirector) -> void:
	for op: Dictionary in outposts:
		var c: Vector3 = OUTPOSTS[int(op.lane)]
		if has_perk("wire"):
			for k: int in 5:
				d.mg._try("wire", c + Vector3((k - 2) * 5.8, 0, -27.0), 0.0, d.side, {"built": true})
			var lane: Array = LANES[int(op.lane)]
			var mp := _lane_point(lane, c + NORTH * 46.0)
			d.mg._try("mines", mp, 0.0, d.side, {"built": true})
			d.mg._try("mines", mp + Vector3(4, 0, 0), 0.0, d.side, {"built": true})
		if has_perk("heavy_guns"):
			var hn := d.mg._try("hmg_nest", c + Vector3(16, 0, -3), Defs.yaw_of(NORTH), d.side, {"built": true})
			if hn != null:
				(op.nests as Array).append(hn)
		if has_perk("hardened"):
			var fb: Structure = op.fob
			fb.max_hp *= 1.5
			fb.hp = fb.max_hp
			fb.net_dirty = true
	if has_perk("hardened"):
		hq.max_hp *= 1.5
		hq.hp = hq.max_hp
		hq.net_dirty = true


## The point of a lane nearest `p`.
func _lane_point(lane: Array, p: Vector3) -> Vector3:
	var best := p
	var bd := 1e9
	for i: int in lane.size() - 1:
		var a: Vector3 = lane[i]
		var b: Vector3 = lane[i + 1]
		var ab := Defs.flat(b - a)
		var t := clampf(Defs.flat(p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var q := a + ab * t
		var dd := Defs.flat(p - q).length()
		if dd < bd:
			bd = dd
			best = q
	return best


## Each nest of an outpost crewed by the side's own gunner (nobody need
## command him), unless he's there already.
func _man_nests(d: MissionDirector, op: Dictionary) -> void:
	var nests: Array = op.nests
	var gunners: Array = op.gunners
	gunners.resize(nests.size())
	for i: int in nests.size():
		var nest: Structure = nests[i]
		if nest == null or not is_instance_valid(nest) or nest.gone or nest.wrecked:
			continue
		var g: Variant = gunners[i]
		if is_instance_valid(g) and g is Soldier and not (g as Soldier).gone and (g as Soldier).life == Soldier.Life.ALIVE:
			continue
		var s: Soldier = d.world.spawn("soldier", {"utype": String(kit.gunner), "team": d.side, "owner": d.ai_owner(d.side), "pos": nest.mount_pos() * Vector3(1, 0, 1), "yaw": nest.yaw})
		s.start_man(nest)
		gunners[i] = s


## A Factory beside the HQ, cleared for the side's carriers.
func _factory(d: MissionDirector) -> void:
	var w := d.world
	var p := w.nav.nearest_walkable(HQ + Vector3(30, 0, 8))
	var f: Structure = d.mg._spawn("factory", p, 0.0, d.side)
	f.seen_mask = 3
	if not w.rules.has_upgrade(d.side, String(kit.mech)):
		w.rules.apply_upgrade(d.side, String(kit.mech))
	taken["motor_pool"] = int(taken.get("motor_pool", 0)) + 1


## A kind of fire support on call from now on.
func _on_call(d: MissionDirector, kind: String) -> void:
	if not kind in d.support:
		d.support.append(kind)
	d.world.rules.support_ready[d.side][kind] = 0.0


# --- the waves ---------------------------------------------------------------------------

func _begin_break(d: MissionDirector, secs: float, offer: bool) -> void:
	phase = "break"
	phase_end = d.world.time + secs
	phase_len = secs
	redraws = 1 if has_perk("redraw") else 0
	if offer:
		_deal(d)
	# the next wave is known now: what's coming and down which lanes (the
	# intel the players see while they get ready)
	_next = _plan(wave + 1)
	var nid := "next_%d" % (wave + 1)
	d.add(nid, "Wave %d arrives" % (wave + 1) if (endless or wave + 1 < WAVES) else "The last wave arrives", "timer", {"secs": secs})
	d.start(nid)
	d.dirty = true


func _begin_wave(d: MissionDirector) -> void:
	# whatever wasn't picked in time is picked for them: the first offer
	if not cards.is_empty():
		var first: Dictionary = cards[0]
		_take(d, String(first.id), -1)
		d.world.send_msg(d.side, "info", "No pick was made in time: %s was taken for you." % String(first.title), null)
	var nid := "next_%d" % (wave + 1)
	var no := d.obj(nid)
	if not no.is_empty() and int(no.state) == MissionDirector.ACTIVE:
		no.state = MissionDirector.DONE
	wave += 1
	phase = "fight"
	phase_end = d.world.time + WAVE_CAP + wave * 5.0
	_wave_t = d.world.time
	d.world.stat("holdout_wave")
	var wid := "wave_%d" % wave
	var title := ("Beat off wave %d of %d" % [wave, WAVES]) if not endless else ("Beat off wave %d" % wave)
	d.add(wid, title, "do", {"ptext": "incoming"})
	d.start(wid)
	var plan := _next if int(_next.get("n", 0)) == wave else _plan(wave)
	_next = {}
	var lanes: Array = plan.lanes
	_lanes_now = lanes.map(func(l: int) -> String: return String(LANE_NAMES[l]))
	var where := " and ".join(_lanes_now) if lanes.size() <= 2 else "all three"
	var boss := int(plan.get("boss", -1)) >= 0
	if boss:
		_send_boss(d, plan)
	else:
		_say(d, "Wave %d moving. Contact on %s lane%s." % [wave, where, "s" if lanes.size() > 1 else ""], ENTRIES[int(lanes[0])])
	# the groups come on one after another, a few seconds apart, lane by lane
	var t := 2.0
	for g: Array in plan.groups:
		_pending += 1
		var kind: String = g[0]
		var lane: int = g[1]
		d.after(t, func() -> void: _pending -= 1; _send(d, kind, lane))
		t += rng.randf_range(5.0, 10.0) / sqrt(float(players))
	# something on the battlefield besides, from the second wave (more often
	# the harder the level)
	var ev := 0.65 * clampf(float(lv.pts), 0.8, 1.4)
	if wave >= 2 and (rng.randf() < ev or boss):
		d.after(rng.randf_range(35.0, 80.0), func() -> void: _event(d))
	if wave >= 8 - level and rng.randf() < 0.5:
		d.after(rng.randf_range(110.0, 160.0), func() -> void: _event(d))
	# and supply, dropped behind the outposts
	d.after(rng.randf_range(40.0, 70.0), func() -> void: _drop(d))
	if taken.has("airbridge"):
		d.after(rng.randf_range(130.0, 170.0), func() -> void: _drop(d))


## What wave `n` is: {"n", "lanes": the lanes it comes down, "groups":
## [[kind, lane]], "boss": which named enemy leads it (-1: none) and
## "boss_lane"}. Bought with points that grow faster than the wave count (and
## with the level and the players on the side), from what's on offer by then;
## spread over one lane on the first wave, two on the second, then all three.
func _plan(n: int) -> Dictionary:
	var pts := roundi((6 + 3 * n + (n * n) / 6.0) * float(lv.pts) * (1.0 + COOP * (players - 1)))
	var all := [0, 1, 2]
	var lanes := []
	var nl := 1 if n == 1 else (2 if n == 2 else 3)
	while lanes.size() < nl:
		var l: int = all[rng.randi() % all.size()]
		all.erase(l)
		lanes.append(l)
	var groups := []
	var buy: Array = atk.buy
	# a big wave keeps to a size the battlefield can carry: the rest of its
	# points go into vehicles
	var budget := pts
	var tries := 0
	var cap := 26 + 6 * (players - 1)
	while budget > 0 and tries < 200 and groups.size() < cap:
		tries += 1
		var opts := buy.filter(func(o: Dictionary) -> bool: return int(o.from) <= n and int(o.pts) <= budget)
		if opts.is_empty():
			break
		var b: Dictionary = opts[rng.randi() % opts.size()]
		# infantry is the bulk of it: a third of the time the main squad when it fits
		if rng.randf() < 0.35 and budget >= 4:
			b = buy[0]
		budget -= int(b.pts)
		groups.append([String(b.k), int(lanes[groups.size() % lanes.size()])])
	var plan := {"n": n, "lanes": lanes, "groups": groups, "boss": -1, "boss_lane": -1}
	if n % 3 == 0:
		plan.boss = _boss_n % (atk.bosses as Array).size()
		plan.boss_lane = int(lanes[rng.randi() % lanes.size()])
	return plan


## A wave's leader: the next of the named enemies (tougher each time round,
## and the harder the level), with his escort, down one lane.
func _send_boss(d: MissionDirector, plan: Dictionary) -> void:
	var b: Dictionary = (atk.bosses as Array)[int(plan.boss)]
	var round_n := _boss_n / (atk.bosses as Array).size()
	_boss_n += 1
	var lane: int = plan.boss_lane
	_say(d, String(b.radio) % LANE_NAMES[lane], ENTRIES[lane])
	var mult := float(b.hp) * (1.0 + 0.5 * round_n) * float(lv.boss) * (1.0 + 0.25 * (players - 1))
	var eids := []
	var pair: bool = b.get("pair", false)
	for k: int in (2 if pair else 1):
		var v := _send(d, String(b.veh), lane, Vector3((k * 2 - 1) * 8.0 if pair else 0.0, 0, -12.0))
		if v != null:
			v.max_hp *= mult
			v.hp = v.max_hp
			eids.append(v.eid)
	for e: String in b.escort:
		_pending += 1
		d.after(4.0 + rng.randf_range(0.0, 6.0), func() -> void: _pending -= 1; _send(d, e, lane))
	if b.get("drop", false):
		d.after(50.0, func() -> void: _event(d, "desant"))
	if eids.is_empty():
		return
	var id := "boss_%d" % wave
	var nm := String(b.name)
	_boss = {"name": nm, "eids": eids}
	d.world.send_msg(d.side, "alert", "%s is coming down %s lane." % [nm.to_upper(), String(LANE_NAMES[lane]).to_lower()], ENTRIES[lane])
	d.add(id, "Destroy %s \"%s\"" % [String(b.what), nm], "destroy", {"eids": eids, "track": true, "pos": ENTRIES[lane], "r": 16.0, "label": "!"})
	d.start(id, func() -> void:
		bosses_down += 1
		d.world.stat("holdout_boss_down")
		_boss = {}
		_pay(d, 150.0, "%s is finished" % nm))


## Sends one group down a lane: a squad on foot, or a vehicle (a carrier with
## its section aboard). Returns the vehicle, if it was one.
func _send(d: MissionDirector, kind: String, lane: int, off := Vector3.ZERO) -> Vehicle:
	if d.over != 0:
		return null
	var w := d.world
	var at: Vector3 = ENTRIES[lane] + off + Vector3(rng.randf_range(-10.0, 10.0), 0, rng.randf_range(-6.0, 6.0))
	var to := _waypoints(lane)[0] as Vector3
	if Defs.VEHICLES.has(kind):
		var v := d.vehicle(kind, w.nav.nearest_walkable(at), Defs.yaw_of(Defs.flat(to - at).normalized()), d.foe, d.ai_owner(d.foe))
		_foes[v.eid] = true
		var u := {"v": v, "lane": lane, "wp": 0, "t": -99.0, "issued": false}
		_units.append(u)
		if String(v.vdef.get("carry", "")) != "":
			v.embark_new_squad()
			var sq: Squad = null
			for s: Soldier in v.passengers:
				_foes[s.eid] = true
				sq = s.squad
			if sq != null:
				_units.append({"sq": sq, "lane": lane, "wp": 0, "t": -99.0, "issued": false, "aboard": v})
		return v
	var sq2 := d.enemy(kind, at)
	for s: Soldier in sq2.members:
		_foes[s.eid] = true
	_units.append({"sq": sq2, "lane": lane, "wp": 0, "t": -99.0, "issued": false})
	return null


## The points a lane's attackers make for, in turn: its march, its outpost, the HQ.
func _waypoints(lane: int) -> Array:
	return [MARCH[lane][0], MARCH[lane][1], OUTPOSTS[lane], HQ]


## The enemy's own orders: on down its lane, point by point. An outpost is a
## point to take, not to pass: they go on once it's theirs (or a vehicle has
## nothing left there to shoot).
func _drive_enemy(d: MissionDirector) -> void:
	var w := d.world
	var i := 0
	while i < _units.size():
		var u: Dictionary = _units[i]
		var sq: Squad = u.get("sq")
		var v: Vehicle = u.get("v")
		var pos := Vector3.INF
		if v != null:
			if not is_instance_valid(v) or v.gone or v.hp <= 0.0:
				_units.remove_at(i)
				continue
			pos = v.position
		else:
			if not is_instance_valid(sq) or sq.alive_members().is_empty():
				_units.remove_at(i)
				continue
			var ab: Variant = u.get("aboard")
			if ab != null:
				var car := ab as Vehicle
				if is_instance_valid(car) and not car.gone and car.hp > 0.0 and (sq.alive_members()[0] as Soldier).riding == car:
					i += 1
					continue
				u.erase("aboard")
				u.issued = false
			pos = sq.centroid()
			if sq.drill == SquadDrill.ROUT:
				# broken, and running for home: once there, they're out of it
				if pos.z < ESCAPE_Z:
					for m: Soldier in sq.members.duplicate():
						_foes.erase(m.eid)
						w.despawn(m)
					_units.remove_at(i)
					continue
				i += 1
				continue
		var wps := _waypoints(int(u.lane))
		var wp: int = u.wp
		while wp < wps.size() - 1 and _passed(d, int(u.lane), wp, pos, v != null):
			wp += 1
			u.issued = false
		u.wp = wp
		var target: Vector3 = wps[wp]
		var face := Defs.flat(target - pos).normalized()
		var dist := Defs.flat(target - pos).length()
		if v != null:
			if v.passengers.size() > 0 and dist < 110.0 and wp >= 2:
				v.dismount()
			if not u.issued or w.time - float(u.t) > 40.0:
				u.issued = true
				u.t = w.time
				v.order_assault(target)
		else:
			var busy := sq.drill != "" or w.time - sq.contact_t < 12.0
			if not u.issued or (not busy and w.time - float(u.t) > 45.0):
				u.issued = true
				u.t = w.time
				if dist > 110.0:
					sq.order_move(target, face)
				else:
					sq.order_assault(target, face, sq.alive_members().size() >= 4)
		i += 1


func _passed(d: MissionDirector, lane: int, wp: int, pos: Vector3, vehicle: bool) -> bool:
	var wps := _waypoints(lane)
	var target: Vector3 = wps[wp]
	var dist := Defs.flat(target - pos).length()
	if wp < 2:
		return dist < 30.0
	# the outpost
	var op: Dictionary = outposts[lane]
	var fb: Structure = op.fob
	if fb == null or not is_instance_valid(fb) or fb.gone or fb.team != d.side or fb.wrecked:
		return dist < 60.0 or wp == 2 and vehicle
	return vehicle and dist < 35.0 and d.ours_in(target, 40.0) == 0


# --- events, drops and pay ------------------------------------------------------------------

## Something on the battlefield besides the wave: picked from what this wave
## has reached, and called in as the attacking side calls such things in.
func _event(d: MissionDirector, kind := "") -> void:
	var w := d.world
	var fires: Dictionary = atk.fires
	if kind == "":
		var opts := ["shells", "smoke"]
		if wave >= 4:
			opts.append("drones")
		if wave >= 5:
			opts.append("heavy")
		if wave >= 6:
			opts.append("flank")
		if wave >= 7:
			opts.append("strafe")
		if wave >= 8:
			opts.append("desant")
		kind = opts[rng.randi() % opts.size()]
	var held := outposts.filter(func(o: Dictionary) -> bool: return bool(o.held))
	var op: Dictionary = held[rng.randi() % held.size()] if not held.is_empty() else {}
	var spot: Vector3 = (op.fob as Structure).position if not op.is_empty() else HQ + NORTH * 30.0
	var place := ("Outpost " + String(op.name)) if not op.is_empty() else String(kit.short)
	var coalition := d.foe == 0
	var own := d.ai_owner(d.foe)
	w.stat("holdout_event")
	match kind:
		"shells":
			_say(d, ("Incoming! Artillery on %s, take cover!" if coalition else "Mortars! Rounds inbound on %s.") % place, spot)
			w.rules._launch(String(fires.shells), d.foe, spot + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)), Vector3(0, 0, 1), own)
		"heavy":
			_say(d, ("Jet on the run in! Bombs on %s!" if coalition else "Rocket launch up the valley. Get your heads down at %s.") % place, spot)
			w.rules._launch(String(fires.heavy), d.foe, spot, Vector3(0, 0, 1), own)
		"smoke":
			var lane := rng.randi() % 3
			var p: Vector3 = (OUTPOSTS[lane] as Vector3) + NORTH * 60.0
			_say(d, "They're screening %s lane with smoke. Something's coming through it." % LANE_NAMES[lane], p)
			w.rules._launch("smoke", d.foe, p, Vector3(1, 0, 0), own)
			_send(d, String(atk.infantry), lane, NORTH * -150.0)
		"drones":
			var lane2 := rng.randi() % 3
			if String(atk.drones) != "":
				_say(d, "Drone teams on %s lane. FPVs will be on you in seconds." % LANE_NAMES[lane2], ENTRIES[lane2])
				_send(d, String(atk.drones), lane2, NORTH * -110.0)
				_send(d, String(atk.drones), lane2, NORTH * -110.0 + Vector3(12, 0, 0))
			else:
				_say(d, "Armed drone overhead, circling %s. Stay under cover." % place, spot)
				w.rules._launch(String(fires.drones), d.foe, spot, Vector3(0, 0, 1), own)
		"strafe":
			_say(d, "Enemy jet! Strafing run on %s." % place, spot)
			w.rules._launch(String(fires.strafe), d.foe, spot, Vector3(0, 0, 1), own)
		"flank":
			# a party round the side, between two lanes
			var x := -76.0 if rng.randf() < 0.5 else 76.0
			var lane3 := 0 if x < 0.0 else 2
			_say(d, "Movement in the fields between the lanes. They're trying to get round.", Vector3(x, 0, -60))
			var fl: Array = atk.flank
			_send(d, String(fl[0]), lane3, Vector3(x - (ENTRIES[lane3] as Vector3).x, 0, 130.0))
			_send(d, String(fl[1]), lane3, Vector3(x - (ENTRIES[lane3] as Vector3).x + 8.0, 0, 130.0))
		"desant":
			var p2 := Vector3(rng.randf_range(-110.0, 110.0), 0, rng.randf_range(80.0, 130.0))
			_say(d, "Transport aircraft, low! Paratroopers dropping behind the outposts.", p2)
			var before := {}
			for sq: Squad in w.squads.values():
				before[sq.sid] = true
			w.rules._launch(String(fires.desant), d.foe, p2, Vector3(1, 0, 0), own)
			# they land a while later: picked up as they do
			d.after(30.0, func() -> void: _adopt(d, before))


## Paratroopers on the ground: into the wave's count, and on for the HQ.
func _adopt(d: MissionDirector, before: Dictionary) -> void:
	for sq: Squad in d.world.squads.values():
		if sq.team != d.foe or before.has(sq.sid):
			continue
		var known := false
		for u: Dictionary in _units:
			if u.get("sq") == sq:
				known = true
		if known:
			continue
		for s: Soldier in sq.members:
			_foes[s.eid] = true
		var lane := 0
		var bd := 1e9
		var c: Vector3 = sq.centroid()
		for l: int in 3:
			var dd := Defs.flat((OUTPOSTS[l] as Vector3) - c).length()
			if dd < bd:
				bd = dd
				lane = l
		_units.append({"sq": sq, "lane": lane, "wp": 3, "t": -99.0, "issued": false})


## A supply drop: a crate under smoke somewhere behind the outposts. The first
## of ours to reach it brings it in (and it stays, an ammo cache).
func _drop(d: MissionDirector) -> void:
	var w := d.world
	var p := Vector3.ZERO
	for k: int in 20:
		p = Vector3(rng.randf_range(-170.0, 170.0), 0, rng.randf_range(-20.0, 160.0))
		if w.placement_error(d.side, "ammo_cache", p, 0.0, true) == "" or k == 19:
			break
	p = w.nav.nearest_walkable(p)
	var cache: Structure = d.mg._spawn("ammo_cache", p, rng.randf_range(0.0, TAU), d.side)
	cache.seen_mask = 3
	w.rules.demo_support("smoke", p + Vector3(3, 0, 0), Vector3(1, 0, 0))
	_drop_n += 1
	var id := "drop_%d" % _drop_n
	var amount := (100.0 + 12.0 * wave) * (1.5 if has_perk("heavy_drops") else 1.0)
	d.add(id, "Recover the supply drop (+%d)" % int(amount), "reach", {"pos": p, "r": 7.0, "need": 1, "optional": true, "label": "S"})
	d.start(id, func() -> void: _pay(d, amount, "Supply drop recovered"))
	_drops.append([id, w.time + 150.0])
	if d.side == 0:
		_say(d, "Supply drop going in under smoke. Send someone to bring it in.", p)
	else:
		_say(d, "A truck left a cache for us under smoke. Send someone to bring it in.", p)


## Supply to the HQ, said on the net.
func _pay(d: MissionDirector, amount: float, why: String) -> void:
	if hq == null or not is_instance_valid(hq) or hq.gone or hq.team != d.side:
		return
	hq.supply += amount
	hq.net_dirty = true
	d.world.send_msg(d.side, "info", "%s: +%d supply." % [why, int(amount)], null)


func _wave_held(d: MissionDirector) -> void:
	var w := d.world
	var o := d.obj("wave_%d" % wave)
	if not o.is_empty() and int(o.state) == MissionDirector.ACTIVE:
		o["did"] = true
		o["ptext"] = ""
	w.stat("holdout_wave_held")
	if not endless and wave >= WAVES:
		d.win("All %d waves beaten off. %s stands." % [WAVES, _hq_name(true)])
		return
	var held := outposts.filter(func(op: Dictionary) -> bool: return bool(op.held))
	var mult := (1.3 if taken.has("pay") else 1.0) * (1.2 if has_perk("convoys") else 1.0) * float(lv.pay)
	var pay := (120.0 + 15.0 * wave) * mult + 40.0 * held.size()
	_pay(d, pay, "Wave %d held (%d outpost%s)" % [wave, held.size(), "" if held.size() == 1 else "s"])
	# the outposts still ours get their guns manned again
	for op: Dictionary in held:
		_man_nests(d, op)
	if d.side == 0:
		_say(d, "Wave %d is broken. Good work, Bastion. Reorganise: you've %d seconds." % [wave, int(BREAK)])
	else:
		_say(d, "Wave %d is broken, they're pulling back! Reorganise, brothers: %d seconds." % [wave, int(BREAK)])
	_begin_break(d, BREAK, true)


# --- the offers ------------------------------------------------------------------------------

func _deal(d: MissionDirector) -> void:
	var pool := []
	for c: Dictionary in CARDS[d.side]:
		if int(c.get("from", 1)) > maxi(wave, 1):
			continue
		if c.get("once", false) and taken.has(String(c.id)):
			continue
		if c.has("needs") and not taken.has(String(c.needs)):
			continue
		if c.has("upgrade") and d.world.rules.has_upgrade(d.side, String(c.upgrade)):
			continue
		if c.has("support") and String(c.support) in d.support:
			continue
		pool.append(c)
	cards.clear()
	# one of each kind where it can (men, kit, fires), then anything
	var want := 4 if has_perk("four") else 3
	for kind: String in ["unit", "kit", "fires"]:
		var of := pool.filter(func(c: Dictionary) -> bool: return c.kind == kind)
		if not of.is_empty():
			var c: Dictionary = of[rng.randi() % of.size()]
			cards.append(c)
			pool.erase(c)
	while cards.size() < want and not pool.is_empty():
		var c2: Dictionary = pool[rng.randi() % pool.size()]
		cards.append(c2)
		pool.erase(c2)
	d.dirty = true


## A player's pick (or, if nobody picked in time, the first offer: peer -1).
func _take(d: MissionDirector, id: String, peer: int) -> void:
	var c := {}
	for k: Dictionary in cards:
		if String(k.id) == id:
			c = k
	if c.is_empty():
		return
	cards.clear()
	taken[id] = int(taken.get(id, 0)) + 1
	d.world.stat("holdout_pick")
	var w := d.world
	var who := String(kit.voice)
	if peer > 0 and Net.players.has(peer):
		who = String(Net.players[peer].name)
	w.send_msg(d.side, "info", "%s chose %s." % [who, String(c.title)], null)
	var by := HQ + NORTH * 16.0
	var n := 0
	for sk: String in c.get("squads", []):
		d.squad(sk, by + Vector3(-12.0 + n * 8.0, 0, 0), by + Vector3(-12.0 + n * 8.0, 0, -8))
		n += 1
	for vk: String in c.get("vehicles", []):
		var v := d.vehicle(vk, w.nav.nearest_walkable(HQ + Vector3(24.0 + n * 7.0, 0, -6)), Defs.yaw_of(NORTH), d.side, d.next_owner())
		v.embark_new_squad()
		n += 1
	if c.has("supply"):
		_pay(d, float(c.supply), String(c.title))
	if String(c.kind) == "supply":
		_pay(d, 300.0, String(c.title))
	if c.has("upgrade"):
		w.rules.apply_upgrade(d.side, String(c.upgrade))
	if c.has("support"):
		_on_call(d, String(c.support))
	if c.get("factory", false):
		_factory(d)
	d.dirty = true


## The players' word: a pick, a redraw (with the perk), or "ready" (bring the
## next wave on now).
func command(d: MissionDirector, peer: int, cmd: Dictionary) -> void:
	if d.over != 0:
		return
	if cmd.has("pick"):
		_take(d, String(cmd.pick), peer)
	if cmd.get("redraw", false) and redraws > 0 and not cards.is_empty():
		redraws -= 1
		d.world.stat("holdout_redraw")
		_deal(d)
	if cmd.get("ready", false) and phase == "break" and d.world.time < phase_end - 3.0:
		phase_end = d.world.time + 3.0
		var o := d.obj("next_%d" % (wave + 1))
		if not o.is_empty():
			o.secs = float(o.prog) + 3.0
		d.dirty = true


# --- running it ----------------------------------------------------------------------------------

func tick(d: MissionDirector, dt: float) -> void:
	if d.over != 0:
		return
	var w := d.world
	# the break's objective counts down to the same moment the wave comes
	# (its own count only runs while the director ticks; this is the truth)
	if phase == "break":
		var no := d.obj("next_%d" % (wave + 1))
		if not no.is_empty() and int(no.state) == MissionDirector.ACTIVE:
			no.secs = float(no.prog) + maxf(0.0, phase_end - w.time)
	_drive_t -= dt
	if _drive_t <= 0.0:
		_drive_t = 2.0
		_drive_enemy(d)
	_tick_t -= dt
	if _tick_t > 0.0:
		return
	_tick_t = 1.0
	# the HQ: taken, or shelled flat, and the run is over (knocked about, a
	# wreck, it still stands: engineers can put it right, as at any FOB)
	if hq == null or not is_instance_valid(hq) or hq.gone or hq.team != d.side:
		var held_n := held_waves()
		d.fail("%s has fallen. You held %d wave%s." % [_hq_name(true), held_n, "" if held_n == 1 else "s"])
		return
	_outposts(d)
	_count(d)
	if OS.has_environment("FL_DEBUG_HOLDOUT") and int(w.time) % 20 == 0:
		var where := []
		for id: int in _foes:
			var e: Entity = w.entities.get(id)
			if e != null:
				where.append("%s%s" % [e.position.round(), " rout" if e is Soldier and (e as Soldier).squad and (e as Soldier).squad.drill == SquadDrill.ROUT else ""])
		print("HOLDOUT t=%d wave=%d %s pending=%d foes=%d %s" % [int(w.time), wave, phase, _pending, _foes.size(), " ".join(where.slice(0, 8))])
	_heal(d)
	for i: int in range(_drops.size() - 1, -1, -1):
		var dr: Array = _drops[i]
		var o := d.obj(String(dr[0]))
		if o.is_empty() or int(o.state) != MissionDirector.ACTIVE:
			_drops.remove_at(i)
		elif w.time > float(dr[1]):
			o.state = MissionDirector.FAILED
			d.dirty = true
			_drops.remove_at(i)
	if not _boss.is_empty():
		d.dirty = true  # (its health bar)
	match phase:
		"break":
			if w.time >= phase_end:
				_begin_wave(d)
		"fight":
			# held once nothing's left of it but a few stragglers, or men
			# running for home (they're still about, and go on into the next)
			if _pending <= 0 and w.time - _wave_t > 60.0 and _fighting(d) <= 2:
				_wave_held(d)
			elif w.time >= phase_end and _pending <= 0:
				# the next wave doesn't wait for stragglers
				_say(d, "More of them coming. Wave %d is still out there with them." % wave)
				_wave_held(d)


## The waves beaten off so far.
func held_waves() -> int:
	return maxi(0, wave - 1 if phase == "fight" else wave)


## The enemy still in the fight: every man and vehicle the waves have sent
## that isn't broken and running.
func _fighting(d: MissionDirector) -> int:
	var n := 0
	for id: int in _foes:
		var e: Entity = d.world.entities.get(id)
		if e is Soldier:
			var sq: Squad = (e as Soldier).squad
			if sq != null and is_instance_valid(sq) and sq.drill == SquadDrill.ROUT:
				continue
		n += 1
	return n


## Outposts changing hands (a FOB is taken as any FOB is: by men on it with
## none of ours).
func _outposts(d: MissionDirector) -> void:
	for op: Dictionary in outposts:
		var fb: Structure = op.fob
		var ours: bool = fb != null and is_instance_valid(fb) and not fb.gone and fb.team == d.side and not fb.wrecked
		if ours == bool(op.held):
			continue
		op.held = ours
		var o := d.obj("op_" + String(op.label))
		if ours:
			_say(d, "Outpost %s is ours again." % op.name, fb.position)
			_man_nests(d, op)
			if not o.is_empty():
				o.state = MissionDirector.ACTIVE
				o.ptext = "held"
		else:
			var gone: bool = fb == null or not is_instance_valid(fb) or fb.gone
			var at: Variant = null  # (where to look: nowhere, once it's razed)
			if not gone:
				at = fb.position
			d.world.send_msg(d.side, "alert", ("Outpost %s has been razed." % op.name) if gone else ("Outpost %s has fallen. Take it back: it pays, heals and guards the %s lane." % [op.name, String(LANE_NAMES[int(op.lane)]).to_lower()]), at)
			if not o.is_empty():
				o.state = MissionDirector.FAILED
				o.ptext = "lost"
		d.dirty = true


## The enemy still in the field, and what the players have taken down.
func _count(d: MissionDirector) -> void:
	var down := 0
	for id: int in _foes.keys():
		if not d.alive(id):
			_foes.erase(id)
			down += 1
	if down > 0:
		kills += down
		var per := 2.0 + (3.0 if taken.has("bounty") else 0.0) + (1.0 if has_perk("heavy_drops") else 0.0)
		if hq != null and is_instance_valid(hq) and hq.team == d.side:
			hq.supply += per * down
			hq.net_dirty = true
	if phase == "fight":
		var o := d.obj("wave_%d" % wave)
		if not o.is_empty() and int(o.state) == MissionDirector.ACTIVE:
			var t := ("%d hostile%s" % [_foes.size(), "" if _foes.size() == 1 else "s"]) if _pending <= 0 else "%d+ hostiles" % _foes.size()
			if String(o.get("ptext", "")) != t:
				o.ptext = t
				d.dirty = true


## First aid at the HQ and every outpost still ours.
func _heal(d: MissionDirector) -> void:
	var rate := HEAL * (2.0 if taken.has("aid") else 1.0) * (2.0 if has_perk("hospital") else 1.0)
	var spots: Array[Structure] = [hq]
	for op: Dictionary in outposts:
		if op.held:
			spots.append(op.fob)
	for st: Structure in spots:
		for s: Soldier in d.world.soldiers_near(st.position, 28.0):
			if s.team == d.side and s.life == Soldier.Life.ALIVE and s.bleed <= 0.0 and s.hp < s.max_hp:
				s.hp = minf(s.max_hp, s.hp + rate)


## The named enemy's health, 0..1, over its vehicles still about (-1: none out).
func _boss_health(d: MissionDirector) -> float:
	if _boss.is_empty():
		return -1.0
	var hp := 0.0
	var top := 0.0
	for id: int in _boss.eids:
		var e: Entity = d.world.entities.get(id)
		if is_instance_valid(e) and e is Vehicle:
			var v := e as Vehicle
			hp += maxf(0.0, v.hp)
			top += v.max_hp
	return hp / top if top > 0.0 else 0.0


## An offer's figure, as the card's foot shows it: what it brings, in a code.
func _card_code(c: Dictionary) -> String:
	var sq: Array = c.get("squads", [])
	var vh: Array = c.get("vehicles", [])
	if not sq.is_empty():
		return "+%d SQUAD%s%s" % [sq.size(), "" if sq.size() == 1 else "S", (" · +%d SUP" % int(c.supply)) if c.has("supply") else ""]
	if not vh.is_empty():
		return "+%d VEH · CREWED" % vh.size()
	match String(c.kind):
		"fires":
			var sd: Dictionary = Defs.SUPPORT.get(String(c.get("support", "")), {})
			return "ON CALL · %d SUP" % int(sd.get("cost", 0)) if not sd.is_empty() else "ON CALL"
		"supply":
			return "+300 SUP"
	return "UPGRADE" if c.has("upgrade") else "STANDING ORDER"


## The kind of mark an offer's card wears: men, vehicles, kit, fires, supply.
func _card_glyph(c: Dictionary) -> String:
	if not (c.get("vehicles", []) as Array).is_empty():
		return "armour"
	if not (c.get("squads", []) as Array).is_empty():
		return "infantry"
	return String(c.kind)


## What the players' HUD shows of it (HudHoldout).
func info(d: MissionDirector) -> Dictionary:
	var cl := []
	for c: Dictionary in cards:
		cl.append([String(c.id), String(c.kind), String(c.title), String(c.text), _card_code(c), _card_glyph(c)])
	var out := {"wave": wave, "of": 0 if endless else WAVES, "phase": phase, "end": phase_end, "brk": phase_len, "left": _foes.size(), "cards": cl, "kills": kills,
		"held": held_waves(), "bosses": bosses_down, "level": level, "side": d.side, "endless": endless, "redraw": redraws > 0 and not cl.is_empty(),
		"lanes": _lanes_now, "hq": _hq_name(true)}
	if not _boss.is_empty():
		out["boss"] = [String(_boss.name), _boss_health(d)]
	if not _next.is_empty():
		# the intel on the next wave: its lanes, men and vehicles, its leader
		var foot := 0
		var veh := 0
		for g: Array in _next.groups:
			if Defs.VEHICLES.has(String(g[0])):
				veh += 1
			else:
				foot += 1
		var ln: Array = (_next.lanes as Array).map(func(l: int) -> String: return String(LANE_NAMES[l]))
		var bi := int(_next.boss)
		var bn := String(((atk.bosses as Array)[bi] as Dictionary).name) if bi >= 0 else ""
		var bl := String(LANE_NAMES[int(_next.boss_lane)]) if bi >= 0 else ""
		out["intel"] = [ln, foot, veh, bn, bl]
	return out


# --- (autopilot) playing it ------------------------------------------------------------------

## What a player would do: every squad onto an outpost (the HQ once they're
## gone), squads trained when there's supply for them, the drops brought in,
## the first offer taken and the next wave called on.
func drive(d: MissionDirector) -> void:
	var w := d.world
	if not cards.is_empty():
		var first: Dictionary = cards[0]
		_take(d, String(first.id), -1)
		d.world.send_msg(d.side, "info", "No pick was made in time: %s was taken for you." % String(first.title), null)
	if phase == "break" and w.time < phase_end - 12.0 and wave > 0:
		command(d, -1, {"ready": true})
	var held := outposts.filter(func(op: Dictionary) -> bool: return bool(op.held))
	var i := 0
	var mine: Array[Squad] = []
	for sq: Squad in w.squads.values():
		if sq.team == d.side and sq.owner in d.owners and not sq.alive_members().is_empty():
			mine.append(sq)
	mine.sort_custom(func(a: Squad, b: Squad) -> bool: return a.sid < b.sid)
	for sq: Squad in mine:
		var spot: Vector3 = HQ + NORTH * 24.0
		if sq.kind != String(kit.builders) and not held.is_empty():
			var op: Dictionary = held[i % held.size()]
			spot = (op.fob as Structure).position + NORTH * 8.0 + Vector3((i / held.size()) * 7.0 - 7.0, 0, 0)
		i += 1
		var was: Variant = _ready_for.get(sq.sid)
		if was is Vector3 and Defs.flat((was as Vector3) - spot).length() < 1.0:
			continue
		if sq.drill != "" or w.time - sq.contact_t < 10.0:
			continue
		_ready_for[sq.sid] = spot
		sq.order_defend(spot, NORTH)
	# the drops: the nearest squad goes for each
	for dr: Array in _drops:
		var o := d.obj(String(dr[0]))
		if o.is_empty() or o.get("sent", false):
			continue
		var best: Squad = null
		var bd := 1e9
		for sq: Squad in mine:
			var dd := Defs.flat(sq.centroid() - (o.pos as Vector3)).length()
			if dd < bd:
				bd = dd
				best = sq
		if best != null:
			o["sent"] = true
			best.order_move(o.pos, NORTH)
			_ready_for.erase(best.sid)
	# more men while there's supply
	if hq.supply >= 260.0:
		var train: Array = kit.train
		for st: Structure in w.structures:
			if st.team == d.side and st.skind == StructureKind.BARRACKS and st.queue.size() < 2:
				st.queue_item(d.owners[0], String(train[wave % 2]))
	# fire support on the thickest of them
	if not d.support.is_empty() and phase == "fight":
		var best_p := Vector3.INF
		var bn := 0
		for u: Dictionary in _units:
			var sq2: Squad = u.get("sq")
			if sq2 != null and is_instance_valid(sq2) and not sq2.alive_members().is_empty():
				var c: Vector3 = sq2.centroid()
				if c.z > -120.0 and sq2.alive_members().size() > bn and d.ours_in(c, 35.0) == 0:
					bn = sq2.alive_members().size()
					best_p = c
		if best_p != Vector3.INF:
			for k: String in d.support:
				if w.rules.support_left(d.side, k) <= 0.0 and hq.supply >= 400.0:
					w.rules.call_support(d.owners[0], d.side, k, best_p)
					break
