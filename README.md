# Frontline

**A squad-level military strategy game where every soldier thinks for himself.**

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)](https://godotengine.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Check](https://github.com/Dynasty9/Frontline/actions/workflows/check.yml/badge.svg)](https://github.com/Dynasty9/Frontline/actions/workflows/check.yml)

<a href="web/public/media/vehicles.webm">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="web/public/media/vehicles.jpg">
    <img src="docs/screenshots/vehicle-circuit.webp" width="576" height="324" alt="A coastal drive through Frontline’s cars, tanks, helicopters, jets and boats">
  </picture>
</a>

[Watch the vehicle circuit in 720p (WebM, 19.5 seconds)](web/public/media/vehicles.webm)

![A firefight around a Coalition trench line](docs/screenshots/battle.jpg)

## What is it?

Frontline is a real-time strategy game about modern infantry combat. You command squads, not individual soldiers: you decide where they go, and they decide how to get there and how to fight.

Your soldiers take cover behind real walls and wrecks, keep their heads down under fire, drag their wounded to safety and throw enemy grenades back. Squads leapfrog forward one team at a time, clear houses room by room, set ambushes on the roads, and break and run when a fight goes badly. Tanks pop smoke when a missile is fired at them, the heaviest shoot rockets down a few metres from the hull, and gun trucks knock mortar bombs and shells out of the sky over a base until a big salvo swamps them. Gunships throw out flares to draw off the heat-seekers that anti-aircraft teams and missile trucks send up at them. Shellfire sets woods, hedgerows, roofs and cars alight, and the fire spreads with the wind and drives men out of their cover. Life goes on round the fighting: birds feed in the fields until the shooting sends them up, rats run along the walls in town, ducks paddle on the ponds and dolphins roll through the swell offshore. The towns look lived in: shops and flats line the high street in the middle of town, with curtains in the windows, flowers on the sills and pictures on the walls inside, and after dark lamps glow behind a third of the windows. Boats land raiding parties on the beach, torpedo boats slip spreads of torpedoes at cruisers, and a battleship's broadside flattens a stretch of shore. Helicopters carry vehicles to the front on a cable or hover while a squad slides down ropes into a yard too tight to land in. Helicopters fly like the real thing: the nose dips as they gather speed, they bank round turns, climb away from the pad and come down a glide path into a low hover, throwing up dust as they set down. Shot down, they spin in or autorotate to a crash.

Grenades tumble through the air trailing a thread of fuze smoke and burst in a flash, dark smoke and fast fragments; shells throw dense fans of earth, smoking debris and falling clods round a moment's ball of fire, and vehicle fuel burns in rolling fireballs. Animated smoke and dust catch the sun and spread across the ground. At night men see only a short way, and the mortars fire star shells: magnesium flares that drift down under parachutes, swinging, lighting the ground (and everyone on it, friend or foe) and throwing shadows that sway as they fall, while tracers streak across the fighting. The Cinematic graphics preset adds a sky worked out from how sunlight scatters in the air, cumulus clouds with depth (sunlit tops, dark bases, a silver lining against the sun, their shadows crossing the field beneath them), shadows thrown by fires and flares, sun shafts, lens flare, eye adaptation, a film look, heat haze shimmering over fires, wrecks and engines, motion blur on rotors and flying debris, and time that passes: the sun crosses the sky and golden hour fades through a blue dusk into moonlit night as the battle goes on (Settings > Lighting & Look > Time passes). In the rain, vehicles, buildings and gear turn dark and glossy with water. Snow falls past the camera and lies in wind-blown drifts over the ground, roofs and trees, banks up against walls and hedges, gathers on parked tanks and is shaken off moving ones, churns to mud wherever shells and tracks have been, and melts back to wet earth round fires and under idling engines.

You can play alone against the computer, team up with friends against it, or fight each other online. Desktop skirmishes offer 1,024, 2,048 and 3,072 metre square battlefields. Single-player simulation runs in its own local process so combat does not block drawing the battlefield. Seeded mountain belts, snowy peaks and mossy valleys surround towns, forests, roads and river crossings: stone arch, steel truss, timber, Bailey and pontoon bridges, and footbridges only infantry can use. Bridges can be bombed into the river, blown by engineers and mended by them, engineers can throw a field bridge across, and they can pave a ford with stone so vehicles cross it at nearly road speed. Slopes shape movement and construction, and ridges screen troops from observation and fire. Larger maps need more memory; see the measured workloads in [simulation scaling](docs/SIMULATION_SCALING.md).

The landscape and unit models are generated in code. Woodland trees, shrubs, ferns, deadwood and mossy stones use reduced CC0 scans, with leaf-covered soil and small butterflies beneath the canopy ([foliage credits](assets/foliage/LICENSE.md)). Sound effects were generated for the game with a text-to-sound model ([sound effect credits](assets/audio/sfx/LICENSE.md)), and the orchestral score with a music model ([music credits](assets/audio/music/LICENSE.md)). Tracked vehicles mix field recordings of heavy engines, running gear and gunfire ([sound credits](assets/audio/tracked/LICENSE.md)), and their paint carries photographed surface wear ([texture credit](assets/vehicles/LICENSE.md)). Explosions play original footage made for the game ([about it](assets/blast_films/LICENSE.md)); on Low effects and in the browser, and for bursts in the air, they use baked CC0 fluid simulations from JangaFX ([credits](assets/vfx/LICENSE.md)); moss, rock and town surfaces use bundled CC0 photographs from Poly Haven ([terrain credits](assets/terrain/LICENSE.md), [town material credits](assets/town/LICENSE.md)). Even the menus sit on a living topographic map, in your choice of five themes (Settings > Interface): Field Brass, Night Vision, Thermal, Arctic or Dusk.

## Screenshots

| | |
|---|---|
| ![A Mk VI patrol ship off the coast](docs/screenshots/patrol_ship.jpg) | ![A road bridge over the river by a village](docs/screenshots/river_bridge.jpg) |
| A patrol ship off the coast | A bridge over the river, by a village |
| ![A Humvee on a helicopter's sling](docs/screenshots/sling_load.jpg) | ![Armour fighting it out](docs/screenshots/armour.jpg) |
| A helicopter carrying a Humvee | A tank battle |
| ![The Field Manual](docs/screenshots/field_manual.jpg) | ![The main menu on its living map](docs/screenshots/main_menu.jpg) |
| The Field Manual: every unit, with its stats | The main menu, on a living map that shifts colour and follows your cursor |

## Quick start

The easiest way: download the latest build for Windows, macOS or Linux from **[the Frontline website](https://web-production-5a4c1.up.railway.app)** (or the [releases page](https://github.com/Dynasty9/Frontline/releases)). On Windows, run the installer (`Frontline-windows-setup.exe`: no administrator rights needed). On a Mac, open the disk image (`Frontline-macos.dmg`) and drag Frontline into Applications; it isn't notarized yet, so the first time, allow it under System Settings → Privacy & Security → Open Anyway. On Linux, or to run it without installing, unzip the zip and run it. It updates itself when a new version comes out; [the changelog](https://web-production-5a4c1.up.railway.app/changelog/) says what's in each. The website also lists the battles being hosted right now, with a **Join** button on each that opens the game and connects you.

To run it from source instead:

1. Download **Godot 4.8** (the standard version, not .NET) from [godotengine.org](https://godotengine.org/download).
2. Download this project: click **Code > Download ZIP** above, or run
   `git clone https://github.com/Dynasty9/Frontline.git`
3. Open Godot, click **Import**, choose the `project.godot` file in this folder, then press **F5** to play.

## Your first battle

The easiest way in is to watch first. Choose **Watch AI Battle** from the main menu: two computer commanders fight, and the camera follows the action on its own.

When you're ready, choose **Play vs AI**, pick a side and an opponent (**Recruit**, **Regular**, **Veteran**, or **Adaptive**, which eases off or presses harder to keep the fight close). You start at your base with a rifle squad and some engineers.

1. **Select a squad.** Left-click any of its soldiers, or drag a box around it.
2. **Move it.** Right-click the ground. Coloured dots show where each man will stand: green is good cover, yellow only hides him, red means he's out in the open.
3. **Attack.** Press **X** and click a spot. The squad advances in bounds, one team covering the other, and fights whatever it meets.
4. **Hold ground.** Press **B** and click an area. The squad spreads into the best cover there and stays put.
5. **Build.** Select your engineers and use the build menu at the bottom of the screen. Barracks train more squads, a factory builds vehicles, and new FOBs extend your reach. Trenches deepen as crews dig, retain unfinished work, and can be cleared after collapse. Dig in with trenches, sandbags, HESCO walls or barricades, wire, mines and tank traps; throw camouflage nets over your guns and push an ammo cache up behind the line.
6. **Take the towns.** The town and every village fly a flag by their supply dump. Right-click one with a squad selected: hold its ground with no enemy there and it's yours, and its trucks start bringing supply to your nearest FOB. The more you hold, the more you can build.
7. **Call support.** The buttons above the minimap call in mortars, artillery and air strikes, and a transport that drops a squad of paratroopers wherever you draw the line (keep it away from anti-aircraft guns).
8. **Grow your force.** A Research Post opens the **doctrine tree** (**Y**): land, air, sea and the infantry's kit, step by step from carriers to tanks and artillery, from transport helicopters to gunships and drones, from riverine boats to torpedo boats, cruisers and battleships. Every vehicle in the game is on it.
9. **Get eyes on.** Ground your side can't see right now is drawn darker, on the battlefield and the minimap. Watchtowers, drones from the helipad and recon flights (on the support panel) see further, and every aircraft you call in spots for you as it flies over. Whatever they spot stays on the map as a last-known position.

The screen stays quiet so you can watch the battle: an order shows for a moment as you give it and the squad answers over the radio, then it's out of sight. Rest the cursor on a squad (on the ground, its map symbol or its line in the order of battle) to see how it's doing and what it was told.

New to it? In **Play vs AI** an adviser suggests the nearest towns to take and what to build next, and says a quiet word if supply piles up or squads stand idle. Close it with its ×, or turn it off for good from the panel or in **Settings → Interface**.

Press **F1** at any time for help, and **F4** for the Field Manual. Hold **Tab** to see how the battle is going: kills, losses, supply and how well each commander is doing. When it's over, the **after-action report** shows both sides' figures, who fought best and why, every squad's record and how the battle swung.

## Missions

Want something shorter, with a story? **Missions** on the main menu has five-minute operations you can play alone or with friends:

- **First Command**: the tutorial. A rifle squad's first fight, one order at a time; offered on your first launch, single player, and it can't be lost.
- **Bridgehead**: clear a village, silence the mortar observers or brave their fire, then hold the bridge until Lancer's tanks reach you.
- **Beachhead**: land from the sea, knock out the anti-aircraft guns to bring in air support, then take the harbour and repel the inland counterattack.
- **Sky Hook**: carry a tank destroyer to a cut-off outpost under a helicopter, then stop the armour coming for it.
- **Ambush Alley**: play the Rebels, ambush a Coalition convoy and vanish before the reaction force arrives.
- **Kingpin**: raid the town at night, pursue a fleeing Rebel commander and withdraw before the road out closes.
- **Trench Assault**: drop into a battle that is already going on. One side attacks and the other defends five dug-in trench positions, one at a time, on shelled steppe. Fight from the trench on foot, come back as often as you fall, and spend the supply that comes in on machine guns, snipers, drones, armour and artillery. Play either side.
- **Holdout**: a longer one, about forty minutes. Hold FOB Bastion and three outposts against twelve ever-bigger waves coming down a valley's lanes, every third led by a named vehicle. Earn supply as you hold, spend it on squads, wire, mines and gun nests, and between waves pick one of three offers: men, kit or fire support. **Holdout: Endless** has no last wave. Play it as the Coalition or the Rebels, at one of five levels from Recruit to Nightmare, and spend the command points each run earns on three perk trees per side.

**Famous battles** is a campaign of real ones, in the order they were fought:

- **73 Easting** (Southern Iraq, 26 February 1991): lead a cavalry troop of Abrams and Bradleys through a sandstorm into the front of a Republican Guard brigade.

Objectives are marked on screen and on the map, and radio warnings announce major threats. Coalition missions also have optional goals for preserving key vehicles. Choose **Host Co-op** to play one with friends: it's listed in the server browser for them to join.

| | |
|---|---|
| ![Sky Hook: a Mohawk carries a Nyx over the river](docs/screenshots/mission_skyhook.jpg) | ![Kingpin: the checkpoint fight at night](docs/screenshots/mission_kingpin.jpg) |
| Sky Hook: the Nyx on its way to Outpost Kilo | Kingpin: the checkpoint, at night |

## Controls

Every key below is a default: change any of them in **Settings → Controls**. Actions are grouped by category, each takes two keys (Ctrl, Shift and Alt combinations and the mouse side buttons work too), and a key another action already has is moved over with a note and an Undo. There's a search box, a reset per action and a reset for everything. The hints on the command card, in the F1 help and on the loading screen follow your keys.

**Camera**

| Action | Keys |
|---|---|
| Move the camera | WASD, arrow keys, or push the mouse to the screen edge (hold Shift to go faster) |
| Grab and drag the map | Alt + drag with the middle mouse button |
| Zoom | Mouse wheel (zooms toward the cursor), or + / - |
| Turn | Q / E, or drag with the middle mouse button |
| Tilt | Page Up / Page Down, or drag the middle mouse button up and down |
| Square the view up again | Backspace, or click the compass on the minimap |
| Follow the selected units | Ctrl + F |
| Cycle cameras on one selected object / return to command | F10 / Esc |
| Save a view / go back to it | Ctrl + F5 to F8 / F5 to F8 |
| Look somewhere else | Click or drag on the minimap |
| Jump to your bases | Home |
| Jump to the latest alert or ping | Space |

Prefer the middle mouse to pan rather than turn? Swap them in **Settings → Interface**, where you'll also find the minimap's size and an option to turn it with the camera.

On a Mac's trackpad, scroll with two fingers to drag the map and pinch to zoom; hold Option to turn and tilt instead, and Shift to turn what you're placing. **Settings → Interface → Two-finger scroll** makes two fingers zoom instead (handy on a Magic Mouse).

No keyboard? You can play a whole battle on a Mac's trackpad alone. **Settings → Interface → Trackpad tools** (on from the start on a Mac) puts a column of buttons beside the map for what the keys do: back out and open the menu, a dial you drag to turn and tilt the view, Shift and Option held down for you until you click them off, kitting out your soldier and dropping him where you click next, and the order of battle and research. **Take controls** on a vehicle's orders puts you in its seat. Your control groups show as chips: click one to select it, click again to go there, two-finger click to set it, and **+** makes the selection a new group. At a vehicle's controls or on foot, slide two fingers up to drive or walk (the throttle stays open until you slide back down), sideways to steer, pinch to zoom the sight, and pinch in hard for everything else as buttons: back to the map, reload, jump, grenades, boarding, missiles, smoke, climbing.

**Selecting**

| Action | Keys |
|---|---|
| Select a squad | Left-click one of its soldiers |
| Select several squads | Drag a box |
| Select every unit of that type on screen | Double-click |
| Command one soldier on his own | Alt + click him |
| Save a group / recall it | Ctrl + 1-9 / 1-9 |
| Every unit in the air (or at sea, or on land) | Click its heading in the order of battle |

**Orders**

| Action | Keys |
|---|---|
| Move | Right-click (hold Shift to run; drag to set which way they face) |
| Attack a unit | Right-click it |
| Attack-move | X, then click (or Ctrl + right-click) |
| Defend an area | B, then click |
| Retreat to the nearest base | R |
| Hold position | H |
| Delegate to your XO (hold a sector, take an objective, screen, reserve, ambush) | I, pick the intent, then click |
| Take delegated units back | Shift + I (or give them any order) |
| Throw a grenade / smoke | G / T |
| Stance: auto, prone, crouch, stand | K (squads, or one soldier) |
| Fire discipline: fire at will, return fire, hold fire | J (squads, one soldier or vehicles) |
| Target priority: auto, armour, infantry | N (vehicles) |
| Pop a vehicle's smoke | T, with only vehicles selected |
| Dismount everyone / some of them | U / the command card (half, or one squad) |
| Mortar fire mission (mortar teams) | F |
| Board a vehicle or boat | Right-click it with a squad selected |
| Carry a vehicle by helicopter | Select a transport helicopter, right-click one of your vehicles, then right-click where to drop it |
| Fast-rope troops from a helicopter | Shift+U with a loaded transport helicopter selected, then click the spot |

**Building**

| Action | Keys |
|---|---|
| Place a building | Select engineers, pick from the build menu, left-click |
| Rotate it | R (90 degrees) or Shift + mouse wheel (45 degrees) |
| Lay a line of trenches, sandbags, walls or wire | Click and drag |
| Garrison a bunker | Right-click it with a squad |

**Screens**

| Action | Keys |
|---|---|
| Tactical map | Tab |
| Battle statistics (your side's so far) | Hold Tab |
| Order of battle (all your units) | O |
| Doctrine tree (research) | Y |
| Help | F1 |
| Hide the interface | F2 |
| Photo mode | F9 |
| Performance overlay | F3 |
| Field Manual | F4 |
| Console (fuzzy command dropdown, copy/paste, Ctrl+F output search) | ` or ~ |
| Chat (team chat) | Enter (Shift + Enter) |
| Message history | L |
| Menu and settings | Esc |

Select an Abrams or T-55A and press **F10** to cycle through its onboard and exterior views, including the turret periscope. Press **Esc** to return to the commander camera.

When watching an AI battle: **C** hands the camera back to the director, **V** picks whose view you see, **P** pauses, and **[** and **]** change the speed.

**Photo mode** (F9) holds a solo battle or a replay still (in multiplayer the fighting goes on), puts the interface away and lets the camera fly free: WASD fly the way the lens looks, E / Q go up and down, Z / C roll, and holding a mouse button and dragging looks round. Its panel sets the field of view, the focus and how soft the rest falls, exposure, the time of day, a colour grade, contrast, saturation, vignette and grain, and switches the camera-and-lens effects (flare, sun shafts, local exposure, eye adaptation, film look, heat haze) for the picture alone. Space takes the picture, at twice the resolution and scaled down for a cleaner edge, as a PNG in the game's `screenshots` folder; in a browser it's downloaded. F2 hides the panel, and F9 or Esc puts everything back as it was. None of it touches your settings.

## Playing with friends

The quickest way in is **Find Match**: it drops you into an open battle someone is hosting, or, if there isn't one, hosts a battle that the next player to press it will join.

To play with particular people:

1. One player chooses **Host a Battle** and picks what kind:
   - **Co-op vs AI:** everyone on one side, and the computer commands the other.
   - **Versus:** players pick sides; the computer can take a side nobody plays, or help either side.
   - **Mission:** one of the missions, played together.

   They also choose how many seats there are, the time of day, and who can join: **Public** (anyone, from the server browser), **Password** (listed with a padlock; only friends with the password get in) or **Unlisted** (players on your network, or with your address).
2. Everyone else opens the **Server Browser** and joins it: search for its name, or double-click it. Battles on your own network show up there too, marked **LAN**, with no internet needed. The host can also press **Copy invite link** in the lobby and paste it to a friend; the link opens the battle's page on the website, whose **Join** button starts the game and brings them in.
3. The lobby shows who's on which side, the seats still open, anyone connecting, and who's ready. Players press **Ready**; the host clicks **Start Battle** (and can change the settings, or remove a player, until then).

**Shared command.** Everyone on your side can select and command all allied troops, vehicles and individual soldiers. You do not need to recruit a unit to give it orders. A direct order to an AI-controlled unit brings it under human command so the AI does not immediately send it somewhere else. Enemies remain off limits; observers can inspect units but cannot order them.

**Command by intent.** You don't have to run every squad yourself. Select a few, press **I** and hand them to your XO with an intent: **hold** this sector, **take** that objective, **screen** this line, wait in **reserve** here, **ambush** that road. He places them, gives their orders, sends them in again when they're knocked back and reports over the radio, while you fight somewhere else. Give one of them an order yourself, or press **Shift + I**, and it's yours again.

**Seeing your co-commanders.** Every commander has a colour (shown next to your name in the lobby). On your side you can see what the others are doing as they do it: where each one is looking (a viewfinder on the ground and a wedge on the minimap), their cursor with their name and what they're up to, a ring round what they've selected, and the trench line, fire mission or attack they're lining up before they commit it. Selected units show the selecting commander’s initials, and the **Command Net** (top right) lists everyone with what they're doing right now and what they've just built, called in or set training, so you know where the supply went. The enemy never sees any of it.

![Two co-commanders at work: Viper aiming 155 mm artillery, Rook laying a trench line, their views, pings and the Command Net](docs/screenshots/co_commanders.jpg)

| Action | Keys |
|---|---|
| Ping (enemy spotted, watch this unit, look here) | Alt + click on the battlefield or the minimap |
| Ping wheel: attack, on my way, need support, danger, defend, look | Hold Alt + left button, let go on a choice |
| Draw on the map for your side | Alt + right-drag (on the minimap too) |
| Look where a teammate is looking | Click their name in the Command Net, or their marker at the screen edge |
| Watch a teammate's screen live | The screen button in the Command Net, or double-click their name |

The game connects players straight to the host, through most home routers, without anyone opening ports. A few networks (some mobile and campus ones) are too strict for that; the server browser and the lobby say so, and then the host needs UDP port **7777** open, or you can play over a LAN or a VPN such as Tailscale, ZeroTier or Hamachi (**Direct connect** in the server browser takes an address). Friends can also join a battle that's already running.

Dropped out of a battle (a lost connection, a crash, or you left by mistake)? The main menu offers **Rejoin** for as long as it lasts, even after a restart: you're back on your side with whatever of your force is still fighting. Your teammates, or the AI, command it while you're gone.

You can sign in with your GitHub account (top right of the main menu: it opens the website, and the first time makes your Frontline account). You don't need one to play. It keeps your callsign yours (no one else can register it, and battles you host show a tick), and it keeps a **service record**: every battle you fight goes on it, with your rating, kills and losses, and you can open any battle's after-action report again from **Service Record**. Battles fought before you sign in wait on your computer and go on the record when you do.

Signed in, every battle you fight earns XP (a win more), and you climb 50 ranks from Recruit to General of the Army. Every rank unlocks a new insignia, a military patch you wear beside your callsign: click it on the main menu to see your collection and pick one. You start with ten, and there are 160 in all, from rank patches to medals and Vietnam-era company patches still to be unlocked. The website shows the same collection, and you can pick your insignia there too.

## Learn more

- **[How it all works](docs/FEATURES.md)**: the soldier and squad AI, vehicles, the map, water, supply, the interface and the AI commander, in depth.
- **[Developer guide](docs/DEVELOPMENT.md)**: how the code is organised, and how to run the automated tests.
- **[Skinned rifleman evaluation](tests/mocap/SKINNED.md)**: local sample setup, animation/impact showcase and optional battlefield integration.
- **[Contributing](CONTRIBUTING.md)**: how to report bugs and send changes.
- **[AGENTS.md](AGENTS.md)**: notes for AI coding assistants working on the project.

## License

Frontline is free and open source under the [MIT License](LICENSE). © 2026 Alexander Dines.

Many vehicle names nod to the fictional vehicles of Bohemia Interactive's *Arma 3*. Frontline is an independent fan project. It is not affiliated with or endorsed by Bohemia Interactive, and its vehicle models are original, built in code from real-world references.

### Watch and replay

The host saves recordings that you can open from **Replays** in the desktop menu. Public battles can also be watched in the browser, with a delayed feed and a seekable timeline, when the website and matchmaker have [recording support enabled](docs/REPLAYS.md). Host recordings are not independently verified results.
