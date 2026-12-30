// What the front page says about the game. All of it comes from the game:
// the radio lines are what the missions really say over the net
// (scripts/game/missions/missions.gd, rules.gd), the names are from the vehicle and
// fire-support tables (vehicle_roster.gd, defs.gd), and the numbers are
// counted from them. Keep them true when those change: the website-footage
// skill's check_intel.py (.agents/skills/website-footage) compares all of it
// with the game, and its --fix rewrites COUNTS.

/** Counted from the game: Defs.VEHICLES plus the vehicle roster, Defs.SUPPORT, and the missions the menu lists. */
export const COUNTS = { vehicles: 129, support: 22, missions: 10 }

/** Radio traffic, word for word, from the missions. */
export const RADIO: [string, string][] = [
  [
    "Overlord",
    "Clear the village at C6, then seize the bridge. Keep your AT team alive: enemy armour is across the river.",
  ],
  ["Fire control", "Shot, over. 155 on C6, open sheaf. Time of flight 12."],
  ["Overlord", "Feet dry. The AA guns are just inland of the harbour, G4."],
  ["Neptune", "Two enemy boats coming out of the harbour. Engaging."],
  ["Overlord", "AA is down! Blackfoot and a Ghost Hawk with reinforcements inbound from the sea. A-10 on call."],
  ["Lookout", "They're moving! Four vehicles, a Hunter in front."],
  ["Cell leader", "In position. Wait for it... let the lead car into the bend."],
  ["Overlord", "BTR heading for the bridge. Get your AT up."],
  ["Wolf 2", "Outnumbered at C6, gone firm. Need fires or reinforcements!"],
  ["Kilo", "Two BTRs on the road! We need that Nyx now!"],
  ["Overlord", "Checkpoint down. The house is seventy metres up the street, doors barred. Breach it."],
  ["Fire control", "A-10C Thunderbolt inbound, gun run on G4. Danger close!"],
  ["Lancer 6", "On your position. Bridgehead secure. We'll take it from here."],
]

/** The first ticker: what you'll do. */
export const TICKER = [
  "Squads that think for themselves",
  `${COUNTS.vehicles} vehicles`,
  `${COUNTS.support} kinds of fire support`,
  "House-to-house fighting",
  "Fire that spreads with the wind",
  "Amphibious landings",
  "Armour on a helicopter's sling",
  "Co-op against the AI",
  "Head to head online",
  "Free and open source",
]

/** The second ticker: the hardware. */
export const HARDWARE = [
  "M2A1 Slammer",
  "T-140 Angara",
  "AH-99 Blackfoot",
  "Mi-48 Kajman",
  "A-10C Thunderbolt II",
  "AC-130U Spooky",
  "CH-49 Mohawk",
  "AMV-7 Marshall",
  "T-100X Futura railgun tank",
  "M5 Sandstorm MLRS",
  "UH-80 Ghost Hawk",
  "Mk VI patrol ship",
  "RHIB",
  "Gun Trawler",
  "MQ-4A Greyhawk",
  "155 mm artillery",
]

/** Counted from the game's tables. `from` is where the counter starts. */
export const STATS: { value: number; from: number; unit?: string; label: string; note: string }[] = [
  { value: COUNTS.vehicles, from: 0, label: "Vehicles", note: "Quad bikes to railgun tanks, gunships to gun trawlers" },
  {
    value: COUNTS.support,
    from: 0,
    label: "Fire-support assets",
    note: "Mortars, 155s, rocket barrages, A-10s and the AC-130",
  },
  { value: COUNTS.missions, from: 0, label: "Missions", note: "Played alone or in co-op, dawn to dead of night" },
  {
    value: 1,
    from: 0,
    unit: "km²",
    label: "Battlefield",
    note: "Of countryside: a town, villages, a river and the sea",
  },
  { value: 0, from: 999, label: "Imported assets", note: "Every model, texture and sound is made in code" },
]

export type Mission = {
  key: string
  title: string
  op: string
  time: string
  blurb: string
  force: string
}

/** The missions, as the game's menu lists them (scripts/game/missions/missions.gd). */
export const MISSIONS: Mission[] = [
  {
    key: "bridgehead",
    title: "Bridgehead",
    op: "Operation Broken Crossing",
    time: "Dawn",
    blurb: "Clear a riverside village, seize its bridge and hold it against the counterattack.",
    force: "Two rifle squads, an MG team, an AT team and an AMV-7 Marshall",
  },
  {
    key: "beachhead",
    title: "Beachhead",
    op: "Operation Iron Tide",
    time: "Golden hour",
    blurb: "Land from the sea, knock out the harbour's anti-aircraft guns and take the harbour.",
    force: "Three RHIBs and a Mk VI patrol ship",
  },
  {
    key: "skyhook",
    title: "Sky Hook",
    op: "Operation Long Lantern",
    time: "Overcast",
    blurb: "Fly a tank destroyer to a cut-off outpost on a helicopter's sling, then stop the armour coming for it.",
    force: "A CH-49 Mohawk, an AWC Nyx and the outpost's garrison",
  },
  {
    key: "ambush",
    title: "Ambush Alley",
    op: "Operation Black Harvest",
    time: "Dusk",
    blurb:
      "As the Rebels: ambush a Coalition convoy on a country lane, then vanish before their reaction force arrives.",
    force: "A fighter cell, two RPG teams, a PKM team and an IED",
  },
  {
    key: "kingpin",
    title: "Kingpin",
    op: "Operation Silent Gate",
    time: "Night",
    blurb: "A night raid into the town: break through a checkpoint, take down a Rebel commander and get out.",
    force: "Two rifle squads, an MG team and two Hunter HMGs",
  },
  {
    key: "holdout",
    title: "Holdout",
    op: "Operation Last Light",
    time: "Overcast",
    blurb: "Hold an HQ and three outposts against twelve waves of Rebels coming down the valley's lanes.",
    force: "Two rifle squads, an MG team, an AT team and engineers; a Barracks, and the supply you earn",
  },
  {
    key: "holdout_endless",
    title: "Holdout: Endless",
    op: "Operation Long Night",
    time: "Dusk",
    blurb: "The wave defence with no last wave: how long can Bastion stand?",
    force: "Two rifle squads, an MG team, an AT team and engineers; a Barracks, and the supply you earn",
  },
  {
    key: "trench_assault",
    title: "Trench Assault",
    op: "Operation Black Earth",
    time: "Overcast",
    blurb: "Drop into the trenches and take five dug-in positions, one at a time.",
    force: "An assault company already in the line, and the supply to call up guns, armour and artillery",
  },
  {
    key: "easting",
    title: "73 Easting",
    op: "Operation Desert Storm",
    time: "Sandstorm",
    blurb: "Lead a cavalry troop through a sandstorm into the front of a Republican Guard brigade.",
    force: "Eagle Troop: nine M1A1 Abrams and twelve M3A2 Bradleys",
  },
  {
    key: "mogadishu",
    title: "Mogadishu",
    op: "Operation Gothic Serpent",
    time: "Afternoon to dawn",
    blurb: "Rope into the middle of a hostile city to seize two men, then fight to a helicopter that never made it home.",
    force: "Four Ranger chalks, two assault teams, a convoy of seven vehicles, and the Little Birds overhead",
  },
]
