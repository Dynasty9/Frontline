class_name MissionList
extends RefCounted
## The missions on offer, and what the menu, the lobby and the loading screen
## say about each: its name, side, briefing and the seed of its map. What
## happens in them is Missions (missions.gd); this catalogue lives apart so the
## menu can list them without compiling the whole game they're played in.

const LIST := [
	# the tutorial: on a small hand-laid map of its own ("arena": its size; see
	# TutorialMission.ground), for one player ("solo"), and not to be lost ("safe")
	{"key": "tutorial", "title": "First Command", "op": "Operation First Light", "side": 0, "seed": 9, "mood": "day", "mins": 10,
		"solo": true, "safe": true, "arena": 512,
		"blurb": "New to Frontline? Take a rifle squad through its first fight, one order at a time.",
		"force": "A rifle squad, then a second, and a battery on call",
		"area": "A country lane: a wall, a farm, and the village of Aldern",
		"brief": "Your first command. Sergeant Mercer talks you through it: looking around, moving into cover, winning a firefight, flanking, calling artillery, taking a village and holding it. Nothing here can be lost, so take your time."},
	{"key": "bridgehead", "title": "Bridgehead", "op": "Operation Broken Crossing", "side": 0, "seed": 1, "mood": "dawn", "mins": 5,
		"blurb": "Clear a riverside village, seize its bridge and hold it against the counterattack.",
		"force": "Two rifle squads, an MG team, an AT team and an AMV-7 Marshall",
		"area": "A farming village on the river, and its bridge",
		"brief": "Dawn. Clear the riverside village, then seize the bridge under the Marshall's covering fire. Scouts will mark mortar observers on your flank: clear that position before taking the bridge, or keep the platoon together and endure their fire. After capture, you have twenty seconds to reorganise. Cover the crossing with AT and watch the ford; infantry and a BTR are coming. Hold until Lancer's tanks reach the cleared bridgehead. Two 155 mm fire missions are available, three minutes apart."},
	{"key": "beachhead", "title": "Beachhead", "op": "Operation Iron Tide", "side": 0, "seed": 2, "mood": "golden", "mins": 5,
		"blurb": "Land from the sea, knock out the harbour's anti-aircraft guns and take the harbour.",
		"force": "Three RHIBs (two rifle squads, an MG team and an AT team) and a Mk VI patrol ship",
		"area": "The coast and the fishing harbour",
		"brief": "Two AA trucks keep our helicopters offshore. Land south of the harbour and knock them out with the patrol ship, your AT team or your one artillery mission. That opens the coast to helicopter reinforcements and an A-10 strike. Clear the harbour, then turn inland: enemy reserves will advance from the town road. Hold the quay for ninety seconds and clear the remaining attackers. Keep Neptune afloat; its guns cover both the landing and the defence."},
	{"key": "skyhook", "title": "Sky Hook", "op": "Operation Long Lantern", "side": 0, "seed": 4, "mood": "overcast", "mins": 5,
		"blurb": "Fly a tank destroyer to a cut-off outpost on a helicopter's sling, then stop the armour coming for it.",
		"force": "A CH-49 Mohawk, an AWC Nyx anti-tank vehicle and the outpost's garrison",
		"area": "The river, and Outpost Kilo on the far bank",
		"brief": "Kilo is cut off across the river. Its defenders can stop infantry, but not the two BTRs forming to the north. The vanguard moves in eighty seconds. Select the Mohawk and right-click the Nyx to hook it, then right-click the ground at Kilo to deliver it. Put the Nyx in cover facing north. Use infantry to spot the armour and protect the launcher; pull the helicopter clear. Deliver the Nyx and destroy the technical and both BTRs to win. One artillery mission is available."},
	{"key": "ambush", "title": "Ambush Alley", "op": "Operation Black Harvest", "side": 1, "seed": 3, "mood": "dusk", "mins": 5,
		"blurb": "As the Rebels: ambush a Coalition convoy on a country lane, then vanish before their reaction force arrives.",
		"force": "A fighter cell, two RPG teams, a PKM team, and an IED in the lane",
		"area": "A country lane between a village and the main road",
		"brief": "A four-vehicle convoy leaves the village in one hundred seconds. Get into the woods above the lane, RPGs covering the bend and an IED already in place. Destroy three vehicles; if two escape, the ambush fails. First damage starts a forty-five-second reaction-force countdown. The fourth vehicle is an optional target: weigh the extra kill against getting out. Bring sixty percent of surviving fighters to the rally point within two and a half minutes of breaking the convoy."},
	{"key": "kingpin", "title": "Kingpin", "op": "Operation Silent Gate", "side": 0, "seed": 5, "mood": "night", "mins": 5,
		"blurb": "A night raid into the town: break through a checkpoint, take down a Rebel commander and get out.",
		"force": "Two rifle squads, an MG team and two Hunter HMGs",
		"area": "The town, at night",
		"brief": "Kassem is in a house behind the main-street checkpoint. Clear the RPG team on foot before bringing the Hunters forward. Then breach the house and kill or capture him. He may flee: sightings update his last known position, so cover the side streets. Greyhawk comes on station two minutes in. Once Kassem is down, break contact and bring three quarters of your surviving force back to the insertion point within two and a half minutes. Keep a Hunter intact to cover the withdrawal."},
	# the wave defence (Holdout): on a small hand-laid valley of its own; the
	# force being wiped out doesn't end it ("lasts": the Barracks can still
	# train), only the HQ falling does
	{"key": "holdout", "title": "Holdout", "op": "Operation Last Light", "side": 0, "seed": 11, "mood": "overcast", "mins": 40,
		"arena": 512, "lasts": true,
		"blurb": "Hold an HQ and three outposts against twelve waves of Rebels coming down the valley's lanes.",
		"force": "Two rifle squads, an MG team, an AT team and engineers; a Barracks, and the supply you earn",
		"area": "A valley: three lanes, an outpost on each, FOB Bastion at the end of them",
		"brief": "No ground to take: only ground to keep. Twelve waves come down three lanes, every one bigger than the last, and every third led by a named vehicle. Each outpost guns the lane, patches your men up and pays at every wave's end while it stands; lose one and take it back. Lose FOB Bastion and the run is over. Supply comes for every wave held, every enemy down and every drop brought in: spend it on squads, wire, mines and gun nests. Between waves pick one of three offers: men, kit, or fire support on call."},
	{"key": "holdout_endless", "title": "Holdout: Endless", "op": "Operation Long Night", "side": 0, "seed": 12, "mood": "dusk", "mins": 60,
		"arena": 512, "lasts": true, "endless": true,
		"blurb": "The wave defence with no last wave: how long can Bastion stand?",
		"force": "Two rifle squads, an MG team, an AT team and engineers; a Barracks, and the supply you earn",
		"area": "A valley: three lanes, an outpost on each, FOB Bastion at the end of them",
		"brief": "Holdout without an end. The waves keep coming, bigger each time, and the named vehicles come round again tougher than before. Hold as long as you can: the run ends when FOB Bastion falls."},
	# Holdout played as the Rebels: the same valley, the Redoubt in place of
	# Bastion, the Coalition coming down the lanes (picked by side in the
	# menu, not listed on their own)
	{"key": "holdout_r", "title": "Holdout", "op": "Operation Last Light", "side": 1, "seed": 13, "mood": "overcast", "mins": 40,
		"arena": 512, "lasts": true, "hidden": true,
		"blurb": "As the Rebels: hold the Redoubt and three outposts against twelve Coalition assaults.",
		"force": "Two fighter cells, a PKM team, an RPG team and diggers; a Barracks, and the supply you earn",
		"area": "A valley: three lanes, an outpost on each, the Redoubt at the end of them",
		"brief": "The Coalition means to clear the valley, and the Redoubt is all that stands in its way. Twelve assaults come down three lanes, rifle squads first, then Humvees, IFVs and tanks, every third led by a named vehicle. Each outpost guns its lane, patches your fighters up and pays at every wave's end while it stands. Lose the Redoubt and it's over."},
	{"key": "holdout_r_endless", "title": "Holdout: Endless", "op": "Operation Long Night", "side": 1, "seed": 14, "mood": "dusk", "mins": 60,
		"arena": 512, "lasts": true, "endless": true, "hidden": true,
		"blurb": "As the Rebels, with no last wave: how long can the Redoubt stand?",
		"force": "Two fighter cells, a PKM team, an RPG team and diggers; a Barracks, and the supply you earn",
		"area": "A valley: three lanes, an outpost on each, the Redoubt at the end of them",
		"brief": "Holdout without an end, from the Rebel side. The Coalition keeps coming, bigger each time, and its named vehicles come round again tougher than before. The run ends when the Redoubt falls."},
	# Trench Assault: a line of dug-in positions fought over one at a time, the
	# battle already under way and the player dropping into it on foot
	# (TrenchAssault, on ground of its own: TrenchMap); "biome": the country
	# it's fought over
	{"key": "trench_assault", "title": "Trench Assault", "op": "Operation Black Earth", "side": 0, "seed": 21, "mood": "overcast", "mins": 12,
		"arena": 512, "lasts": true, "biome": "steppe",
		"blurb": "Drop into the trenches and take five dug-in positions, one at a time.",
		"force": "An assault company already in the line, and the supply to call up guns, armour and artillery",
		"area": "Shelled steppe: a windbreak, two trench lines, a ruined farm and a command post",
		"brief": "The line is dug in five positions deep, and only one of them can be taken at a time. The trenches, the guns and the men are already there, and the battle goes on by itself: drop into it on foot, in the trench nearest the fight, as often as you like. Outnumber them on the position to take it, then push on to the next. Supply comes in all the while. Spend it on machine guns, snipers, armour, smoke and artillery. Every man lost comes off your reinforcements: run out and the attack is over."},
	# the same line held as the Rebels (picked by side in the menu)
	{"key": "trench_defend", "title": "Trench Assault", "op": "Operation Black Earth", "side": 1, "seed": 22, "mood": "overcast", "mins": 12,
		"arena": 512, "lasts": true, "hidden": true, "biome": "steppe",
		"blurb": "Drop into the trenches and hold five dug-in positions against a Coalition assault.",
		"force": "The garrison of the line, its guns, and the supply to call up more",
		"area": "Shelled steppe: a windbreak, two trench lines, a ruined farm and a command post",
		"brief": "The Coalition is coming for the line, and it can only take one position at a time. The trenches, the guns and the men are already there, and the battle goes on by itself: drop into it on foot, wherever the line is thin, as often as you like. Keep more men on the position than they do and it can't fall; lose it, and fall back to the next. Supply comes in all the while. Spend it on machine guns, drones, armour and mortars. They have only so many men: bleed them out before they reach the command post."},
	# The Battles campaign: famous battles of the last decades, each on its own
	# ground, in the order they were fought ("battle": the real day, for the
	# menu's date and the order; "place"; "biome": the country it lies in;
	# "armour": a force of vehicles, beaten only when the last of them is gone)
	{"key": "easting", "title": "73 Easting", "op": "Operation Desert Storm", "side": 0, "seed": 73, "mood": "sandstorm", "horizon": 0.1, "mins": 15,
		"battle": "1991-02-26", "date": "26 February 1991", "place": "Southern Iraq", "biome": "desert", "arena": 1024, "armour": true,
		"blurb": "Lead a cavalry troop through a sandstorm into the front of a Republican Guard brigade.",
		"force": "Eagle Troop: nine M1A1 Abrams and twelve M3A2 Bradleys",
		"area": "Open desert west of the Wadi al-Batin: a village on a track, and two low rises",
		"brief": "The ground war is two days old and nobody knows where the Republican Guard's Tawakalna Division has dug in. You are the troop sent to find it. The sandstorm has grounded the air cavalry, but your thermal sights see twice as far through it as anything the Guard has. Silence the village, put the tanks in front, and go over the rise. Then don't stop: their reserve is asleep a little way beyond, and every minute you give it is a minute it will use."},
	{"key": "mogadishu", "title": "Mogadishu", "op": "Operation Gothic Serpent", "side": 0, "seed": 93, "mood": "coast_day", "mins": 15,
		"battle": "1993-10-03", "date": "3 October 1993", "place": "Mogadishu, Somalia", "dress": "mogadishu", "biome": "desert", "arena": 512, "horizon": 0.06,
		"blurb": "Rope into the middle of a hostile city to seize two men, then fight to a helicopter that never made it home.",
		"force": "Four Ranger chalks, two assault teams, a convoy of seven vehicles, and the Little Birds overhead",
		"area": "The streets round the Olympic Hotel as they really lie: Hawlwadig Road, the alleys off Marehan Road, and National Street",
		"brief": "Two of the warlord's lieutenants are meeting in a house a block up from the Olympic Hotel on Hawlwadig Road. The assault teams go in by the front door, the Rangers rope down on the four corners of the block and let nobody through, and the convoy drives everyone home. Half an hour, in daylight, three miles from base. But the whole quarter is armed, it can hear helicopters coming, and it knows where to look for them. Get the prisoners out. If anything goes wrong, nobody is left behind."},
	{"key": "survey", "title": "Survey", "op": "Survey", "side": 0, "seed": 1, "mood": "day", "mins": 1, "hidden": true,
		"blurb": "", "force": "", "area": "", "brief": ""},
]


static func find(key: String) -> Dictionary:
	for m: Variant in LIST:
		if m.key == key:
			return m
	return LIST[LIST.size() - 1]


## The side of the hand-laid map a mission is played on, in metres (0: the
## ordinary generated battlefield).
static func arena(key: String) -> int:
	return int(find(key).get("arena", 0)) if key != "" else 0


## The mission as played from side `s`, for one the menu lists once and offers
## from either (Trench Assault); any other is itself.
static func as_side(key: String, s: int) -> String:
	if key in ["trench_assault", "trench_defend"]:
		return "trench_defend" if s == 1 else "trench_assault"
	return key


## The missions the menu offers.
static func playable() -> Array:
	return LIST.filter(func(m: Variant) -> bool: return not m.get("hidden", false))


## The Battles campaign, in the order the battles were fought.
static func battles() -> Array:
	var out := playable().filter(func(m: Variant) -> bool: return m.has("battle"))
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return String(a.battle) < String(b.battle))
	return out


## Those of them that can be hosted for friends (one marked "solo" is laid out
## for a single commander).
static func hostable() -> Array:
	return playable().filter(func(m: Variant) -> bool: return not m.get("solo", false))
